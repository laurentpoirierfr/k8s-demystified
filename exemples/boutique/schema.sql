-- Schéma de la boutique, appliqué au démarrage par chaque réplique.
-- Toutes les instructions sont rejouables : IF NOT EXISTS, ON CONFLICT.

CREATE TABLE IF NOT EXISTS produit (
    id            BIGINT  GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nom           TEXT    NOT NULL UNIQUE,
    prix_centimes BIGINT  NOT NULL CHECK (prix_centimes >= 0),  -- jamais de float
    stock         INTEGER NOT NULL CHECK (stock >= 0)
);

CREATE TABLE IF NOT EXISTS commande (
    id         BIGINT      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    produit_id BIGINT      NOT NULL REFERENCES produit (id),
    quantite   INTEGER     NOT NULL CHECK (quantite > 0),
    creee_le   TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Catalogue de départ
INSERT INTO produit (nom, prix_centimes, stock) VALUES
    ('Moulin à café',     4990,  3),
    ('Théière en fonte',  3500, 10),
    ('Tasse expresso',     900, 50)
ON CONFLICT (nom) DO NOTHING;
