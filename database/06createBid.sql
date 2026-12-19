-- Mises sur les enchères. Chaque mise doit dépasser la précédente de 15 %, arrondi au supérieur.
-- Les Stella sont débitées à la mise, et rendues au joueur dépassé.

CREATE TABLE bid (
  id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  listing_id INT NOT NULL REFERENCES listing(id) ON DELETE CASCADE,
  bidder_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  amount INT NOT NULL CHECK (amount > 0)
);

-- Sécurité. Tous les joueurs connectés voient les mises, personne ne les modifie directement.
ALTER TABLE bid ENABLE ROW LEVEL SECURITY;
CREATE POLICY bid_read ON bid FOR SELECT USING (true);
GRANT SELECT ON bid TO authenticated;

-- Montant minimum d'une nouvelle mise : le prix de départ, puis +15 % de la mise la plus haute.
CREATE OR REPLACE FUNCTION next_bid_amount(p_listing_id INT)
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  top_amount INT;
  start_price INT;
BEGIN
  SELECT max(amount) INTO top_amount FROM bid WHERE listing_id = p_listing_id;

  IF top_amount IS NULL THEN
    SELECT price INTO start_price FROM listing WHERE id = p_listing_id;
    RETURN start_price;
  END IF;

  RETURN CEIL(top_amount * 1.15)::INT;
END;
$$;

-- Place une mise : débite le joueur, puis rend la mise précédente à celui qui était dépassé.
CREATE OR REPLACE FUNCTION place_bid(p_listing_id INT, p_amount INT)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  item listing%ROWTYPE;
  buyer_stella INT;
  previous_bidder UUID;
  previous_amount INT;
  minimum INT;
BEGIN
  SELECT * INTO item FROM listing
  WHERE id = p_listing_id AND status = 'active' AND mode = 'auction' AND ends_at > now()
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Enchère introuvable.';
  END IF;
  IF item.seller_id = auth.uid() THEN
    RAISE EXCEPTION 'Tu ne peux pas enchérir sur ta propre carte.';
  END IF;

  -- Mise la plus haute actuelle
  SELECT bidder_id, amount INTO previous_bidder, previous_amount
  FROM bid WHERE listing_id = p_listing_id ORDER BY amount DESC LIMIT 1;

  IF previous_bidder = auth.uid() THEN
    RAISE EXCEPTION 'Tu as déjà la meilleure mise.';
  END IF;

  minimum := next_bid_amount(p_listing_id);
  IF p_amount < minimum THEN
    RAISE EXCEPTION 'Mise minimum : % Stella.', minimum;
  END IF;

  INSERT INTO player_wallet (user_id) VALUES (auth.uid())
  ON CONFLICT (user_id) DO NOTHING;

  SELECT stella INTO buyer_stella FROM player_wallet WHERE user_id = auth.uid() FOR UPDATE;
  IF buyer_stella < p_amount THEN
    RAISE EXCEPTION 'Stella insuffisantes.';
  END IF;

  -- Débit de la nouvelle mise
  UPDATE player_wallet SET stella = stella - p_amount WHERE user_id = auth.uid();

  -- Remboursement de la mise précédente
  IF previous_bidder IS NOT NULL THEN
    UPDATE player_wallet SET stella = stella + previous_amount WHERE user_id = previous_bidder;
  END IF;

  INSERT INTO bid (listing_id, bidder_id, amount) VALUES (p_listing_id, auth.uid(), p_amount);
END;
$$;

-- Seuls les joueurs connectés peuvent appeler ces fonctions.
REVOKE ALL ON FUNCTION next_bid_amount(INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION next_bid_amount(INT) TO authenticated;
REVOKE ALL ON FUNCTION place_bid(INT, INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION place_bid(INT, INT) TO authenticated;
