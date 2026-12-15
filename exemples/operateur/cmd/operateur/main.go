// Commande operateur : l'opérateur de la boutique (chapitre V.8).
package main

import (
	"flag"
	"os"

	"k8s.io/apimachinery/pkg/runtime"
	utilruntime "k8s.io/apimachinery/pkg/util/runtime"
	clientgoscheme "k8s.io/client-go/kubernetes/scheme"
	ctrl "sigs.k8s.io/controller-runtime"
	"sigs.k8s.io/controller-runtime/pkg/healthz"
	"sigs.k8s.io/controller-runtime/pkg/log/zap"
	metricsserver "sigs.k8s.io/controller-runtime/pkg/metrics/server"

	boutiquev1 "github.com/laurentpoirierfr/k8s-demystified/exemples/operateur/api/v1alpha1"
	"github.com/laurentpoirierfr/k8s-demystified/exemples/operateur/internal/controleur"
)

func main() {
	// -election=false : lancé hors de la grappe (go run, pour essayer), sans
	// bail à prendre ni autre copie à départager
	election := flag.Bool("election", true, "élection d'un chef parmi les copies (bail Lease)")
	flag.Parse()
	ctrl.SetLogger(zap.New())
	journal := ctrl.Log.WithName("operateur")

	// Le Scheme : les types que l'opérateur sait lire et écrire.
	scheme := runtime.NewScheme()
	utilruntime.Must(clientgoscheme.AddToScheme(scheme))
	utilruntime.Must(boutiquev1.AddToScheme(scheme))

	mgr, err := ctrl.NewManager(ctrl.GetConfigOrDie(), ctrl.Options{
		Scheme:                 scheme,
		Metrics:                metricsserver.Options{BindAddress: ":8080"},
		HealthProbeBindAddress: ":8081",
		// Deux copies de l'opérateur peuvent tourner : une seule agit, celle
		// qui tient le bail (un objet Lease).
		LeaderElection:   *election,
		LeaderElectionID: "boutique-operateur.demystified.laurentpoirierfr.github.io",
	})
	if err != nil {
		journal.Error(err, "gestionnaire")
		os.Exit(1)
	}
	if err := (&controleur.BoutiqueReconciler{
		Client:     mgr.GetClient(),
		Scheme:     mgr.GetScheme(),
		Evenements: mgr.GetEventRecorderFor("boutique-operateur"),
	}).SetupWithManager(mgr); err != nil {
		journal.Error(err, "contrôleur")
		os.Exit(1)
	}
	utilruntime.Must(mgr.AddHealthzCheck("healthz", healthz.Ping))
	utilruntime.Must(mgr.AddReadyzCheck("readyz", healthz.Ping))

	journal.Info("démarrage")
	if err := mgr.Start(ctrl.SetupSignalHandler()); err != nil {
		journal.Error(err, "arrêt sur erreur")
		os.Exit(1)
	}
}
