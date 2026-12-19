-- Mises sur les enchères. Chaque mise doit dépasser la précédente de 15 %, arrondi au supérieur.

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

-- Place une mise sur une enchère. Le solde n'est pas débité ici : seulement vérifié.
CREATE OR REPLACE FUNCTION place_bid(p_listing_id INT, p_amount INT)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  item listing%ROWTYPE;
  buyer_stella INT;
  committed INT;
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

  -- Pas de mise sur sa propre meilleure mise.
  IF (SELECT bidder_id FROM bid WHERE listing_id = p_listing_id ORDER BY amount DESC LIMIT 1) = auth.uid() THEN
    RAISE EXCEPTION 'Tu as déjà la meilleure mise.';
  END IF;

  minimum := next_bid_amount(p_listing_id);
  IF p_amount < minimum THEN
    RAISE EXCEPTION 'Mise minimum : % Stella.', minimum;
  END IF;

  INSERT INTO player_wallet (user_id) VALUES (auth.uid())
  ON CONFLICT (user_id) DO NOTHING;

  SELECT stella INTO buyer_stella FROM player_wallet WHERE user_id = auth.uid();

  -- Stella déjà engagées dans les enchères où le joueur est la meilleure mise.
  SELECT coalesce(sum(top.amount), 0) INTO committed FROM (
    SELECT DISTINCT ON (listing_id) listing_id, bidder_id, amount
    FROM bid ORDER BY listing_id, amount DESC
  ) top
  JOIN listing l ON l.id = top.listing_id
  WHERE top.bidder_id = auth.uid() AND l.status = 'active';

  IF buyer_stella - committed < p_amount THEN
    RAISE EXCEPTION 'Stella insuffisantes.';
  END IF;

  INSERT INTO bid (listing_id, bidder_id, amount) VALUES (p_listing_id, auth.uid(), p_amount);
END;
$$;

-- Seuls les joueurs connectés peuvent appeler ces fonctions.
REVOKE ALL ON FUNCTION next_bid_amount(INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION next_bid_amount(INT) TO authenticated;
REVOKE ALL ON FUNCTION place_bid(INT, INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION place_bid(INT, INT) TO authenticated;
