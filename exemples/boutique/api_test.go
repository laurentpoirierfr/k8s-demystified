package main

import (
	"context"
	"errors"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

// fauxStore : un catalogue en mémoire, et une base qui peut être « en panne ».
type fauxStore struct {
	produits map[int64]Produit
	panne    bool
}

func (f *fauxStore) Ping(context.Context) error {
	if f.panne {
		return errors.New("panne")
	}
	return nil
}

func (f *fauxStore) Produits(context.Context) ([]Produit, error) {
	return []Produit{f.produits[1]}, nil
}

func (f *fauxStore) Produit(_ context.Context, id int64) (Produit, error) {
	p, ok := f.produits[id]
	if !ok {
		return Produit{}, ErrIntrouvable
	}
	return p, nil
}

func (f *fauxStore) Commander(_ context.Context, id int64, q int) (Commande, error) {
	p, ok := f.produits[id]
	switch {
	case !ok:
		return Commande{}, ErrIntrouvable
	case p.Stock < q:
		return Commande{}, ErrStock
	}
	p.Stock -= q
	f.produits[id] = p
	return Commande{ID: 1, ProduitID: id, Quantite: q, TotalCentimes: p.PrixCentimes * int64(q)}, nil
}

func nouvelleAPI(t *testing.T) (*API, *fauxStore, *Etat) {
	t.Helper()
	s := &fauxStore{produits: map[int64]Produit{
		1: {ID: 1, Nom: "Moulin à café", PrixCentimes: 4990, Stock: 3},
	}}
	e := &Etat{}
	e.demarre.Store(true)
	return NewAPI(s, e, "test", "boutique-abc12", slog.New(slog.NewTextHandler(io.Discard, nil))), s, e
}

func appel(t *testing.T, h http.Handler, methode, chemin, corps string) (int, string) {
	t.Helper()
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, httptest.NewRequest(methode, chemin, strings.NewReader(corps)))
	return rec.Code, rec.Body.String()
}

func TestAPI(t *testing.T) {
	api, _, _ := nouvelleAPI(t)
	h := api.Routes()
	cas := []struct {
		nom, methode, chemin, corps string
		code                        int
		contient                    string
	}{
		{"accueil donne le pod", "GET", "/", "", 200, `"pod":"boutique-abc12"`},
		{"catalogue", "GET", "/produits", "", 200, `"prix_centimes":4990`},
		{"produit", "GET", "/produits/1", "", 200, `"nom":"Moulin à café"`},
		{"produit inconnu", "GET", "/produits/9", "", 404, "introuvable"},
		{"identifiant invalide", "GET", "/produits/abc", "", 400, "invalide"},
		{"commande", "POST", "/commandes", `{"produit_id":1,"quantite":2}`, 201, `"total_centimes":9980`},
		{"stock insuffisant", "POST", "/commandes", `{"produit_id":1,"quantite":2}`, 409, "stock"},
		{"quantité nulle", "POST", "/commandes", `{"produit_id":1,"quantite":0}`, 400, "attendu"},
		{"métriques", "GET", "/metrics", "", 200, "boutique_commandes_total 1"},
	}
	for _, c := range cas { // dans l'ordre : la 2e commande trouve le stock entamé
		t.Run(c.nom, func(t *testing.T) {
			code, corps := appel(t, h, c.methode, c.chemin, c.corps)
			if code != c.code || !strings.Contains(corps, c.contient) {
				t.Fatalf("%s %s = %d %s ; attendu %d et %q", c.methode, c.chemin, code, corps, c.code, c.contient)
			}
		})
	}
}

func TestPanne(t *testing.T) {
	api, _, etat := nouvelleAPI(t)
	if c, _ := appel(t, api.Routes(), "POST", "/panne", ""); c != http.StatusMethodNotAllowed && c != http.StatusNotFound {
		t.Fatalf("sans PANNES_SIMULEES : POST /panne = %d, attendu 404 ou 405", c)
	}
	etat.PannesSimulees = true
	srv := httptest.NewServer(api.Routes())
	defer srv.Close()
	client := &http.Client{Timeout: 200 * time.Millisecond}
	r, err := client.Post(srv.URL+"/panne", "application/json", nil)
	if err != nil || r.StatusCode != http.StatusAccepted {
		t.Fatalf("POST /panne : %v, %v", r, err)
	}
	r.Body.Close()
	if r, err := client.Get(srv.URL + "/healthz"); err == nil {
		r.Body.Close()
		t.Fatalf("après la panne, /healthz répond encore : %d", r.StatusCode)
	}
}

func TestCalculEtMemoire(t *testing.T) {
	api, _, etat := nouvelleAPI(t)
	if c, _ := appel(t, api.Routes(), "GET", "/calcul", ""); c == http.StatusOK {
		t.Fatal("sans PANNES_SIMULEES : GET /calcul répond 200")
	}
	etat.PannesSimulees = true
	h := api.Routes()
	if c, corps := appel(t, h, "GET", "/calcul?n=1000", ""); c != http.StatusOK || !strings.Contains(corps, `"tours":1000`) {
		t.Fatalf("GET /calcul?n=1000 : %d %s", c, corps)
	}
	if c, _ := appel(t, h, "GET", "/calcul?n=0", ""); c != http.StatusBadRequest {
		t.Fatalf("GET /calcul?n=0 : %d, attendu 400", c)
	}
	appel(t, h, "POST", "/memoire?mo=2", "")
	if c, corps := appel(t, h, "POST", "/memoire?mo=3", ""); c != http.StatusOK || !strings.Contains(corps, `"retenu_mo":5`) {
		t.Fatalf("POST /memoire : %d %s", c, corps)
	}
}

func TestSondes(t *testing.T) {
	api, store, etat := nouvelleAPI(t)
	h := api.Routes()
	verifie := func(nom string, healthz, readyz int) {
		t.Helper()
		if c, _ := appel(t, h, "GET", "/healthz", ""); c != healthz {
			t.Errorf("%s : /healthz = %d, attendu %d", nom, c, healthz)
		}
		if c, _ := appel(t, h, "GET", "/readyz", ""); c != readyz {
			t.Errorf("%s : /readyz = %d, attendu %d", nom, c, readyz)
		}
	}
	verifie("en service", 200, 200)

	store.panne = true // la base tombe : on ne reçoit plus de trafic, mais on vit
	verifie("base en panne", 200, 503)
	store.panne = false

	etat.arret.Store(true) // SIGTERM reçu
	verifie("arrêt en cours", 200, 503)

	etat.arret.Store(false)
	etat.demarre.Store(false) // initialisation pas terminée
	verifie("démarrage", 503, 503)
}
