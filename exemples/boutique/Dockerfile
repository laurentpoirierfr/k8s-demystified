# Image de l'API boutique : compilée dans une image Go, livrée dans une image
# distroless sans shell, exécutée par un utilisateur non root.
FROM docker.io/library/golang:1.27 AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY *.go schema.sql ./
ARG VERSION=dev
RUN CGO_ENABLED=0 go build -trimpath -ldflags "-s -w -X main.version=${VERSION}" -o /boutique .

FROM gcr.io/distroless/static-debian12:nonroot
# Relie l'image publiée sur GHCR au dépôt (page du paquet, visibilité).
LABEL org.opencontainers.image.source="https://github.com/laurentpoirierfr/k8s-demystified" \
      org.opencontainers.image.description="API boutique, fil rouge du livre K8s Demystified" \
      org.opencontainers.image.licenses="MIT"
COPY --from=build /boutique /boutique
EXPOSE 8080
USER nonroot:nonroot
ENTRYPOINT ["/boutique"]
