package main

import (
	"context"
	_ "embed"
	"errors"
	"fmt"

	"github.com/exaring/otelpgx"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

//go:embed schema.sql
var schemaSQL string

// Produit est un article du catalogue. Les montants sont en centimes.
type Produit struct {
	ID           int64  `json:"id"`
	Nom          string `json:"nom"`
	PrixCentimes int64  `json:"prix_centimes"`
	Stock        int    `json:"stock"`
}

// Commande est l'achat d'un produit en une certaine quantité.
type Commande struct {
	ID            int64 `json:"id"`
	ProduitID     int64 `json:"produit_id"`
	Quantite      int   `json:"quantite"`
	TotalCentimes int64 `json:"total_centimes"`
}

var (
	ErrIntrouvable = errors.New("produit introuvable")
	ErrStock       = errors.New("stock insuffisant")
)

// Store est ce dont l'API a besoin pour lire et écrire ses données.
type Store interface {
	Ping(ctx context.Context) error
	Produits(ctx context.Context) ([]Produit, error)
	Produit(ctx context.Context, id int64) (Produit, error)
	Commander(ctx context.Context, produitID int64, quantite int) (Commande, error)
}

// PGStore range les données dans PostgreSQL.
type PGStore struct{ pool *pgxpool.Pool }

// NewPGStore prépare le pool sans se connecter : la connexion se fait à la
// première requête. La configuration vient de DATABASE_URL, ou à défaut des
// variables standard PGHOST, PGPORT, PGUSER, PGPASSWORD, PGDATABASE.
func NewPGStore(ctx context.Context, url string) (*PGStore, error) {
	cfg, err := pgxpool.ParseConfig(url)
	if err != nil {
		return nil, fmt.Errorf("configuration PostgreSQL : %w", err)
	}
	// un span par requête SQL, rattaché à la requête HTTP qui l'a causée
	cfg.ConnConfig.Tracer = otelpgx.NewTracer(otelpgx.WithTrimSQLInSpanName())
	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		return nil, err
	}
	return &PGStore{pool: pool}, nil
}

func (s *PGStore) Close() { s.pool.Close() }

func (s *PGStore) Ping(ctx context.Context) error { return s.pool.Ping(ctx) }

// Migrer applique schema.sql. Plusieurs répliques démarrent en même temps :
// un verrou consultatif (advisory lock) les fait passer une par une.
func (s *PGStore) Migrer(ctx context.Context) error {
	return pgx.BeginFunc(ctx, s.pool, func(tx pgx.Tx) error {
		if _, err := tx.Exec(ctx, "SELECT pg_advisory_xact_lock(4242)"); err != nil {
			return err
		}
		_, err := tx.Exec(ctx, schemaSQL)
		return err
	})
}

func (s *PGStore) Produits(ctx context.Context) ([]Produit, error) {
	rows, err := s.pool.Query(ctx,
		"SELECT id, nom, prix_centimes, stock FROM produit ORDER BY id")
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowToStructByPos[Produit])
}

func (s *PGStore) Produit(ctx context.Context, id int64) (Produit, error) {
	rows, _ := s.pool.Query(ctx,
		"SELECT id, nom, prix_centimes, stock FROM produit WHERE id = $1", id)
	p, err := pgx.CollectExactlyOneRow(rows, pgx.RowToStructByPos[Produit])
	if errors.Is(err, pgx.ErrNoRows) {
		return Produit{}, ErrIntrouvable
	}
	return p, err
}

// Commander décrémente le stock et enregistre la commande dans la même
// transaction : le stock ne descend jamais sous zéro, même avec plusieurs
// répliques qui reçoivent des commandes en même temps.
func (s *PGStore) Commander(ctx context.Context, produitID int64, quantite int) (Commande, error) {
	c := Commande{ProduitID: produitID, Quantite: quantite}
	err := pgx.BeginFunc(ctx, s.pool, func(tx pgx.Tx) error {
		var prix int64
		err := tx.QueryRow(ctx, `
			UPDATE produit SET stock = stock - $2
			WHERE id = $1 AND stock >= $2
			RETURNING prix_centimes`, produitID, quantite).Scan(&prix)
		if errors.Is(err, pgx.ErrNoRows) {
			var existe bool
			if err := tx.QueryRow(ctx,
				"SELECT EXISTS (SELECT 1 FROM produit WHERE id = $1)", produitID).Scan(&existe); err != nil {
				return err
			}
			if !existe {
				return ErrIntrouvable
			}
			return ErrStock
		}
		if err != nil {
			return err
		}
		c.TotalCentimes = prix * int64(quantite)
		return tx.QueryRow(ctx,
			"INSERT INTO commande (produit_id, quantite) VALUES ($1, $2) RETURNING id",
			produitID, quantite).Scan(&c.ID)
	})
	return c, err
}
