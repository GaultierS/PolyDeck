-- Lie chaque joueur à ses cartes, avec la quantité.

CREATE TABLE user_card (
  user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  card_id INT REFERENCES card(id),
  quantity INT NOT NULL DEFAULT 1,
  PRIMARY KEY (user_id, card_id)
);

-- Sécurité. Chaque joueur ne voit que ses propres lignes
ALTER TABLE user_card ENABLE ROW LEVEL SECURITY;
CREATE POLICY own_cards_read ON user_card FOR SELECT USING (auth.uid() = user_id);

-- Droits de lecture pour les joueurs connectés
GRANT SELECT ON user_card TO authenticated;
