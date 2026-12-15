# Image de l'opérateur de la boutique (chapitre V.8) : compilée dans une
# image Go, livrée dans une image distroless sans shell, non root.
FROM docker.io/library/golang:1.27 AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY api/ api/
COPY cmd/ cmd/
COPY internal/ internal/
RUN CGO_ENABLED=0 go build -trimpath -ldflags "-s -w" -o /operateur ./cmd/operateur

FROM gcr.io/distroless/static-debian12:nonroot
LABEL org.opencontainers.image.source="https://github.com/laurentpoirierfr/k8s-demystified" \
      org.opencontainers.image.description="Opérateur de la boutique, livre K8s Demystified" \
      org.opencontainers.image.licenses="MIT"
COPY --from=build /operateur /operateur
USER nonroot:nonroot
ENTRYPOINT ["/operateur"]
