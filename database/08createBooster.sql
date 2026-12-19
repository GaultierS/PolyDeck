-- Boosters : raretés, types de boosters, chances, boosters des joueurs.

-- Raretés, du plus courant au plus rare
CREATE TABLE rarity (
  name TEXT PRIMARY KEY,
  rank INT NOT NULL UNIQUE
);
INSERT INTO rarity (name, rank) VALUES ('Bronze', 1), ('Argent', 2), ('Or', 3), ('Platine', 4);

-- Les cartes de test prennent les nouvelles raretés, puis la rareté devient obligatoire
UPDATE card SET rarity = 'Bronze' WHERE rarity = 'common';
UPDATE card SET rarity = 'Argent' WHERE rarity = 'rare';
ALTER TABLE card ALTER COLUMN rarity SET DEFAULT 'Bronze';
ALTER TABLE card ADD CONSTRAINT card_rarity_fkey FOREIGN KEY (rarity) REFERENCES rarity(name);

-- Types de boosters
-- by_class : la catégorie est choisie à la collecte, selon le nombre de cartes de chaque catégorie
-- sellable : peut être mis en vente aux enchères
-- collect_weight : poids du tirage à la collecte (le total fait 100)
CREATE TABLE booster_type (
  id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name TEXT NOT NULL,
  by_class BOOLEAN NOT NULL DEFAULT false,
  sellable BOOLEAN NOT NULL,
  collect_weight NUMERIC NOT NULL CHECK (collect_weight > 0)
);
INSERT INTO booster_type (name, by_class, sellable, collect_weight) VALUES
  ('Booster', false, false, 85),
  ('Booster de classe', true, true, 10),
  ('Booster Doyen', false, true, 4.8),
  ('Booster Recteur', false, true, 0.2);

-- Chances de chaque rareté, par type de booster (le total fait 100).
-- Le Doyen n'a que du Argent ou plus, le Recteur que du Or ou plus : c'est la garantie.
CREATE TABLE booster_rarity_odds (
  booster_type_id INT NOT NULL REFERENCES booster_type(id) ON DELETE CASCADE,
  rarity TEXT NOT NULL REFERENCES rarity(name),
  weight NUMERIC NOT NULL CHECK (weight > 0),
  PRIMARY KEY (booster_type_id, rarity)
);
INSERT INTO booster_rarity_odds (booster_type_id, rarity, weight)
SELECT b.id, o.rarity, o.weight FROM booster_type b
JOIN (VALUES
  ('Booster', 'Bronze', 81), ('Booster', 'Argent', 13.5), ('Booster', 'Or', 5), ('Booster', 'Platine', 0.5),
  ('Booster de classe', 'Bronze', 81), ('Booster de classe', 'Argent', 13.5), ('Booster de classe', 'Or', 5), ('Booster de classe', 'Platine', 0.5),
  ('Booster Doyen', 'Argent', 77), ('Booster Doyen', 'Or', 21), ('Booster Doyen', 'Platine', 2),
  ('Booster Recteur', 'Or', 92), ('Booster Recteur', 'Platine', 8)
) AS o(name, rarity, weight) ON b.name = o.name;

-- Boosters possédés. Une ligne = un booster. category n'est rempli que pour un booster de classe.
CREATE TABLE user_booster (
  id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  booster_type_id INT NOT NULL REFERENCES booster_type(id),
  category TEXT
);

-- Date de la dernière collecte, pour le délai de 30 minutes
CREATE TABLE booster_collect (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  last_collected_at TIMESTAMPTZ NOT NULL
);

-- Sécurité. Les règles et les chances sont publiques, mais chaque joueur ne voit que ses boosters.
ALTER TABLE rarity ENABLE ROW LEVEL SECURITY;
CREATE POLICY rarity_read ON rarity FOR SELECT USING (true);
GRANT SELECT ON rarity TO authenticated;

ALTER TABLE booster_type ENABLE ROW LEVEL SECURITY;
CREATE POLICY booster_type_read ON booster_type FOR SELECT USING (true);
GRANT SELECT ON booster_type TO authenticated;

ALTER TABLE booster_rarity_odds ENABLE ROW LEVEL SECURITY;
CREATE POLICY booster_rarity_odds_read ON booster_rarity_odds FOR SELECT USING (true);
GRANT SELECT ON booster_rarity_odds TO authenticated;

ALTER TABLE user_booster ENABLE ROW LEVEL SECURITY;
CREATE POLICY own_boosters_read ON user_booster FOR SELECT USING (user_id = auth.uid());
GRANT SELECT ON user_booster TO authenticated;

ALTER TABLE booster_collect ENABLE ROW LEVEL SECURITY;
CREATE POLICY own_collect_read ON booster_collect FOR SELECT USING (user_id = auth.uid());
GRANT SELECT ON booster_collect TO authenticated;
