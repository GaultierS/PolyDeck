-- Création de la table des cartes et autorisation de la lecture.

-- Création de la table card
CREATE TABLE card (
  id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  title TEXT NOT NULL,
  category TEXT NOT NULL,        -- campus, professors, campus_life, student_circle
  rarity TEXT NOT NULL DEFAULT 'common'
);

-- Sécurité activée. Seule la lecture est autorisée
ALTER TABLE card ENABLE ROW LEVEL SECURITY;
CREATE POLICY public_read_card ON card FOR SELECT USING (true);

-- Donne le droit de lire la table au rôle anon (clé publique) et aux joueurs connectés
GRANT SELECT ON card TO anon, authenticated;

-- Cartes de test
INSERT INTO card (title, category, rarity) VALUES
  ('Bâtiment principal', 'campus', 'common'),
  ('Cours de maths', 'professors', 'rare'),
  ('Soirée du cercle', 'student_circle', 'rare');
