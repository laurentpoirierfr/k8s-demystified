// Boutique : l'API fil rouge du livre K8s Demystified.
//
// Une API HTTP (catalogue et commandes) adossée à PostgreSQL, écrite pour être
// déployée sur Kubernetes : configuration par variables d'environnement,
// journal JSON sur la sortie standard, sondes /healthz et /readyz, métriques
// Prometheus sur /metrics, traces OpenTelemetry, et arrêt propre sur SIGTERM.
package main

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"syscall"
	"time"
)

// version est remplacée à la construction : -ldflags "-X main.version=1.0.0".
var version = "dev"

func main() {
	log := slog.New(slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{Level: niveau()}))
	if err := run(log); err != nil {
		log.Error("arrêt sur erreur", "erreur", err)
		os.Exit(1)
	}
}

func run(log *slog.Logger) error {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	store, err := NewPGStore(ctx, os.Getenv("DATABASE_URL"))
	if err != nil {
		return err
	}
	defer store.Close()

	pod, _ := os.Hostname() // dans Kubernetes : le nom du pod
	fermeTraces, err := traces(ctx, version, pod)
	if err != nil {
		return err
	}
	defer func() {
		fin, annule := context.WithTimeout(context.Background(), 5*time.Second)
		defer annule()
		_ = fermeTraces(fin) // envoie les derniers spans avant de quitter
	}()
	etat := &Etat{PannesSimulees: env("PANNES_SIMULEES", "") == "oui"}
	api := NewAPI(store, etat, version, pod, log)
	srv := &http.Server{
		Addr:              ":" + env("PORT", "8080"),
		Handler:           api.Routes(),
		ReadHeaderTimeout: 5 * time.Second,
	}

	go initialiser(ctx, store, etat, log)

	erreurs := make(chan error, 1)
	go func() {
		log.Info("démarrage", "version", version, "pod", pod, "adresse", srv.Addr)
		erreurs <- srv.ListenAndServe()
	}()

	select {
	case err := <-erreurs:
		return err
	case <-ctx.Done():
	}

	// SIGTERM : Kubernetes retire le pod des Services, mais pas instantanément.
	// On se déclare « pas prêt » et on continue de servir pendant DELAI_ARRET,
	// le temps que plus aucune requête ne soit routée ici, puis on termine
	// les requêtes en cours.
	etat.arret.Store(true)
	delai := duree("DELAI_ARRET", 5*time.Second)
	log.Info("arrêt demandé", "delai_arret", delai.String())
	time.Sleep(delai)

	fin, annule := context.WithTimeout(context.Background(), 10*time.Second)
	defer annule()
	if err := srv.Shutdown(fin); err != nil {
		return err
	}
	if err := <-erreurs; !errors.Is(err, http.ErrServerClosed) {
		return err
	}
	log.Info("arrêt terminé")
	return nil
}

// initialiser applique le schéma, en réessayant tant que la base ne répond
// pas, puis attend DEMARRAGE_LENT (démarrage lent simulé, pour la sonde
// startup). L'instance n'est « démarrée » qu'ensuite.
func initialiser(ctx context.Context, store *PGStore, etat *Etat, log *slog.Logger) {
	for attente := time.Second; ; attente = min(2*attente, 15*time.Second) {
		err := store.Migrer(ctx)
		if err == nil {
			break
		}
		log.Warn("base indisponible, nouvelle tentative", "erreur", err, "dans", attente.String())
		select {
		case <-ctx.Done():
			return
		case <-time.After(attente):
		}
	}
	if d := duree("DEMARRAGE_LENT", 0); d > 0 {
		log.Info("démarrage lent simulé", "duree", d.String())
		select {
		case <-ctx.Done():
			return
		case <-time.After(d):
		}
	}
	etat.demarre.Store(true)
	log.Info("prêt")
}

func env(cle, defaut string) string {
	if v := os.Getenv(cle); v != "" {
		return v
	}
	return defaut
}

// duree lit une durée Go (« 30s », « 2m ») ou un nombre de secondes.
func duree(cle string, defaut time.Duration) time.Duration {
	v := os.Getenv(cle)
	if v == "" {
		return defaut
	}
	if d, err := time.ParseDuration(v); err == nil {
		return d
	}
	if s, err := strconv.Atoi(v); err == nil {
		return time.Duration(s) * time.Second
	}
	return defaut
}

func niveau() slog.Level {
	var l slog.Level
	if err := l.UnmarshalText([]byte(env("LOG_LEVEL", "INFO"))); err != nil {
		return slog.LevelInfo
	}
	return l
}
