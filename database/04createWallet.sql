-- Solde de Stella de chaque joueur (50 au départ).

CREATE TABLE player_wallet (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  stella INT NOT NULL DEFAULT 50 CHECK (stella >= 0)
);

-- Sécurité. Chaque joueur ne voit que son propre solde
ALTER TABLE player_wallet ENABLE ROW LEVEL SECURITY;
CREATE POLICY own_wallet_read ON player_wallet FOR SELECT USING (auth.uid() = user_id);
GRANT SELECT ON player_wallet TO authenticated;

-- Crée le solde au premier appel, puis renvoie les Stella du joueur connecté
CREATE OR REPLACE FUNCTION get_my_stella()
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  current_stella INT;
BEGIN
  INSERT INTO player_wallet (user_id) VALUES (auth.uid())
  ON CONFLICT (user_id) DO NOTHING;

  SELECT stella INTO current_stella FROM player_wallet WHERE user_id = auth.uid();
  RETURN current_stella;
END;
$$;

-- Seuls les joueurs connectés peuvent appeler la fonction
REVOKE ALL ON FUNCTION get_my_stella() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION get_my_stella() TO authenticated;
