package main

import (
	"context"
	"os"

	"go.opentelemetry.io/otel"
	"go.opentelemetry.io/otel/attribute"
	"go.opentelemetry.io/otel/exporters/otlp/otlptrace/otlptracehttp"
	"go.opentelemetry.io/otel/propagation"
	"go.opentelemetry.io/otel/sdk/resource"
	sdktrace "go.opentelemetry.io/otel/sdk/trace"
)

// traces met en place OpenTelemetry (chapitre IV.6) et rend la fonction qui
// vide et ferme l'exportateur à l'arrêt.
//
// Tout se règle par les variables standard d'OpenTelemetry, lues par le SDK :
//   - OTEL_EXPORTER_OTLP_ENDPOINT : où envoyer les spans, en OTLP sur HTTP
//     (par exemple http://otel-collector.monitoring:4318) ; sans elle, pas de
//     traces, et l'instrumentation ne coûte presque rien ;
//   - OTEL_TRACES_SAMPLER et OTEL_TRACES_SAMPLER_ARG : l'échantillonnage
//     (par défaut parentbased_always_on : tout, sauf si l'appelant a dit non) ;
//   - OTEL_SERVICE_NAME : le nom du service (ici « boutique » par défaut).
//
// La propagation suit W3C Trace Context : l'en-tête traceparent d'une requête
// entrante rattache ses spans à la trace de l'appelant.
func traces(ctx context.Context, version, pod string) (func(context.Context) error, error) {
	otel.SetTextMapPropagator(propagation.TraceContext{})
	if os.Getenv("OTEL_EXPORTER_OTLP_ENDPOINT") == "" {
		return func(context.Context) error { return nil }, nil
	}
	exp, err := otlptracehttp.New(ctx)
	if err != nil {
		return nil, err
	}
	if os.Getenv("OTEL_SERVICE_NAME") == "" {
		os.Setenv("OTEL_SERVICE_NAME", "boutique")
	}
	res, err := resource.Merge(resource.Default(), resource.NewSchemaless(
		attribute.String("service.version", version),
		attribute.String("k8s.pod.name", pod),
	))
	if err != nil {
		return nil, err
	}
	tp := sdktrace.NewTracerProvider(
		sdktrace.WithBatcher(exp),
		sdktrace.WithResource(res),
	)
	otel.SetTracerProvider(tp)
	return tp.Shutdown, nil
}
