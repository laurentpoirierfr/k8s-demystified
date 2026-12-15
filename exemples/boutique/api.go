package main

import (
	"context"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"strconv"
	"sync"
	"sync/atomic"
	"time"

	"go.opentelemetry.io/contrib/instrumentation/net/http/otelhttp"
	"go.opentelemetry.io/otel/attribute"
	"go.opentelemetry.io/otel/trace"

	"github.com/prometheus/client_golang/prometheus"
	"github.com/prometheus/client_golang/prometheus/promauto"
	"github.com/prometheus/client_golang/prometheus/promhttp"
)

// Etat dit où en est l'instance ; les sondes de Kubernetes le lisent.
type Etat struct {
	demarre atomic.Bool // initialisation terminée (sonde startup, liveness)
	arret   atomic.Bool // SIGTERM reçu : ne plus recevoir de trafic (readiness)
	bloque  atomic.Bool // panne simulée : plus aucune requête ne reçoit de réponse

	// PannesSimulees ouvre les routes de démonstration (PANNES_SIMULEES=oui) :
	// POST /panne (sonde liveness), GET /calcul et POST /memoire (requests,
	// limits, autoscaling). Jamais en production.
	PannesSimulees bool

	mu     sync.Mutex
	retenu [][]byte // mémoire retenue par POST /memoire
}

// API regroupe les dépendances des handlers HTTP.
type API struct {
	store   Store
	etat    *Etat
	version string
	pod     string
	log     *slog.Logger
	reg     *prometheus.Registry
	reqs    *prometheus.CounterVec
	duree   *prometheus.HistogramVec
	cmdes   prometheus.Counter
}

func NewAPI(store Store, etat *Etat, version, pod string, log *slog.Logger) *API {
	reg := prometheus.NewRegistry()
	f := promauto.With(reg)
	return &API{
		store: store, etat: etat, version: version, pod: pod, log: log, reg: reg,
		reqs: f.NewCounterVec(prometheus.CounterOpts{
			Name: "boutique_requetes_total", Help: "Requêtes HTTP reçues, par route et code.",
		}, []string{"route", "code"}),
		duree: f.NewHistogramVec(prometheus.HistogramOpts{
			Name: "boutique_requete_duree_secondes", Help: "Durée des requêtes HTTP.",
			Buckets: prometheus.DefBuckets,
		}, []string{"route"}),
		cmdes: f.NewCounter(prometheus.CounterOpts{
			Name: "boutique_commandes_total", Help: "Commandes enregistrées.",
		}),
	}
}

// Routes : l'API de la boutique, les sondes et les métriques.
func (a *API) Routes() http.Handler {
	mux := http.NewServeMux()
	a.route(mux, "GET /{$}", a.accueil)
	a.route(mux, "GET /produits", a.produits)
	a.route(mux, "GET /produits/{id}", a.produit)
	a.route(mux, "POST /commandes", a.commander)
	mux.HandleFunc("GET /healthz", a.healthz)
	mux.HandleFunc("GET /readyz", a.readyz)
	mux.Handle("GET /metrics", promhttp.HandlerFor(a.reg, promhttp.HandlerOpts{}))
	if a.etat.PannesSimulees {
		mux.HandleFunc("POST /panne", a.panne)
		mux.HandleFunc("GET /calcul", a.calcul)
		mux.HandleFunc("POST /memoire", a.memoire)
	}
	// une trace par requête, sauf pour les sondes et les métriques
	return otelhttp.NewHandler(a.bloquable(mux), "boutique",
		otelhttp.WithFilter(func(r *http.Request) bool {
			switch r.URL.Path {
			case "/healthz", "/readyz", "/metrics":
				return false
			}
			return true
		}))
}

// panne simule un interblocage : à partir de maintenant, plus aucune requête
// ne reçoit de réponse, sondes comprises. Seul un redémarrage en sort.
func (a *API) panne(w http.ResponseWriter, _ *http.Request) {
	a.log.Warn("panne simulée : plus aucune réponse")
	ecrire(w, http.StatusAccepted, map[string]string{"panne": "plus aucune réponse"})
	a.etat.bloque.Store(true)
}

// bloquable fait attendre chaque requête tant que la panne dure, jusqu'à ce
// que le client abandonne : le processus vit, mais ne répond plus.
func (a *API) bloquable(h http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if a.etat.bloque.Load() {
			<-r.Context().Done()
			return
		}
		h.ServeHTTP(w, r)
	})
}

// route enregistre un handler en mesurant ses requêtes.
func (a *API) route(mux *http.ServeMux, motif string, h http.HandlerFunc) {
	mux.HandleFunc(motif, func(w http.ResponseWriter, r *http.Request) {
		debut := time.Now()
		span := trace.SpanFromContext(r.Context())
		span.SetName(motif) // « POST /commandes » plutôt que « boutique »
		span.SetAttributes(attribute.String("http.route", motif))
		rw := &codeWriter{ResponseWriter: w, code: http.StatusOK}
		h(rw, r)
		a.reqs.WithLabelValues(motif, strconv.Itoa(rw.code)).Inc()
		a.duree.WithLabelValues(motif).Observe(time.Since(debut).Seconds())
		attrs := []any{"methode", r.Method, "chemin", r.URL.Path,
			"code", rw.code, "duree_ms", time.Since(debut).Milliseconds()}
		if sc := span.SpanContext(); sc.IsValid() {
			// le lien entre ce journal et sa trace (chapitre IV.6)
			attrs = append(attrs, "trace_id", sc.TraceID().String())
		}
		a.log.Info("requête", attrs...)
	})
}

// accueil dit quelle version répond, et depuis quel pod : on voit la
// répartition de charge entre les répliques.
func (a *API) accueil(w http.ResponseWriter, _ *http.Request) {
	ecrire(w, http.StatusOK, map[string]string{
		"service": "boutique", "version": a.version, "pod": a.pod,
	})
}

func (a *API) produits(w http.ResponseWriter, r *http.Request) {
	ps, err := a.store.Produits(r.Context())
	if err != nil {
		a.erreurInterne(w, err)
		return
	}
	ecrire(w, http.StatusOK, ps)
}

func (a *API) produit(w http.ResponseWriter, r *http.Request) {
	id, err := strconv.ParseInt(r.PathValue("id"), 10, 64)
	if err != nil {
		ecrireErreur(w, http.StatusBadRequest, "identifiant invalide")
		return
	}
	p, err := a.store.Produit(r.Context(), id)
	switch {
	case errors.Is(err, ErrIntrouvable):
		ecrireErreur(w, http.StatusNotFound, err.Error())
	case err != nil:
		a.erreurInterne(w, err)
	default:
		ecrire(w, http.StatusOK, p)
	}
}

func (a *API) commander(w http.ResponseWriter, r *http.Request) {
	var req struct {
		ProduitID int64 `json:"produit_id"`
		Quantite  int   `json:"quantite"`
	}
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || req.Quantite <= 0 {
		ecrireErreur(w, http.StatusBadRequest, "attendu : {\"produit_id\": N, \"quantite\": N > 0}")
		return
	}
	c, err := a.store.Commander(r.Context(), req.ProduitID, req.Quantite)
	switch {
	case errors.Is(err, ErrIntrouvable):
		ecrireErreur(w, http.StatusNotFound, err.Error())
	case errors.Is(err, ErrStock):
		ecrireErreur(w, http.StatusConflict, err.Error())
	case err != nil:
		a.erreurInterne(w, err)
	default:
		a.cmdes.Inc()
		ecrire(w, http.StatusCreated, c)
	}
}

// calcul simule une requête coûteuse en processeur : n tours de SHA-256
// (100 000 par défaut, au plus 100 millions), une quantité de travail fixe.
// Sous une limite de processeur, le même travail prend plus de temps.
func (a *API) calcul(w http.ResponseWriter, r *http.Request) {
	n := 100_000
	if v := r.URL.Query().Get("n"); v != "" {
		var err error
		if n, err = strconv.Atoi(v); err != nil || n < 1 || n > 100_000_000 {
			ecrireErreur(w, http.StatusBadRequest, "n : un entier de 1 à 100000000")
			return
		}
	}
	debut := time.Now()
	h := sha256.Sum256([]byte(a.pod))
	for range n {
		h = sha256.Sum256(h[:])
	}
	ecrire(w, http.StatusOK, map[string]any{
		"pod": a.pod, "tours": n, "duree_ms": time.Since(debut).Milliseconds(),
		"empreinte": strconv.FormatUint(uint64(h[0])<<8|uint64(h[1]), 16),
	})
}

// memoire retient mo Mio de plus (10 par défaut, au plus 1024 par appel),
// écrits pour qu'ils comptent vraiment, et dit le total retenu.
func (a *API) memoire(w http.ResponseWriter, r *http.Request) {
	mo := 10
	if v := r.URL.Query().Get("mo"); v != "" {
		var err error
		if mo, err = strconv.Atoi(v); err != nil || mo < 1 || mo > 1024 {
			ecrireErreur(w, http.StatusBadRequest, "mo : un entier de 1 à 1024")
			return
		}
	}
	b := make([]byte, mo<<20)
	for i := range b {
		b[i] = byte(i)
	}
	a.etat.mu.Lock()
	a.etat.retenu = append(a.etat.retenu, b)
	total := 0
	for _, x := range a.etat.retenu {
		total += len(x) >> 20
	}
	a.etat.mu.Unlock()
	a.log.Warn("mémoire retenue", "mo", total)
	ecrire(w, http.StatusOK, map[string]any{"pod": a.pod, "retenu_mo": total})
}

// healthz (liveness et startup) : le processus est-il en état de servir ?
// Elle ne consulte pas la base : une base en panne ne doit pas faire
// redémarrer tous les pods de l'API.
func (a *API) healthz(w http.ResponseWriter, _ *http.Request) {
	if !a.etat.demarre.Load() {
		ecrireErreur(w, http.StatusServiceUnavailable, "démarrage en cours")
		return
	}
	ecrire(w, http.StatusOK, map[string]string{"statut": "ok"})
}

// readyz (readiness) : peut-on envoyer du trafic à ce pod maintenant ?
func (a *API) readyz(w http.ResponseWriter, r *http.Request) {
	switch {
	case !a.etat.demarre.Load():
		ecrireErreur(w, http.StatusServiceUnavailable, "démarrage en cours")
	case a.etat.arret.Load():
		ecrireErreur(w, http.StatusServiceUnavailable, "arrêt en cours")
	default:
		ctx, cancel := context.WithTimeout(r.Context(), time.Second)
		defer cancel()
		if err := a.store.Ping(ctx); err != nil {
			ecrireErreur(w, http.StatusServiceUnavailable, "base de données injoignable")
			return
		}
		ecrire(w, http.StatusOK, map[string]string{"statut": "prêt"})
	}
}

func (a *API) erreurInterne(w http.ResponseWriter, err error) {
	a.log.Error("erreur interne", "erreur", err)
	ecrireErreur(w, http.StatusInternalServerError, "erreur interne")
}

func ecrire(w http.ResponseWriter, code int, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(code)
	_ = json.NewEncoder(w).Encode(v)
}

func ecrireErreur(w http.ResponseWriter, code int, msg string) {
	ecrire(w, code, map[string]string{"erreur": msg})
}

// codeWriter retient le code HTTP envoyé, pour les métriques et le journal.
type codeWriter struct {
	http.ResponseWriter
	code int
}

func (c *codeWriter) WriteHeader(code int) {
	c.code = code
	c.ResponseWriter.WriteHeader(code)
}
