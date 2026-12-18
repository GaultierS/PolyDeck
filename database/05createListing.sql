-- Mises en vente. Ventes ou enchères.

CREATE TABLE listing (
  id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  seller_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  card_id INT NOT NULL REFERENCES card(id),
  mode TEXT NOT NULL CHECK (mode IN ('sale', 'auction')),
  price INT NOT NULL CHECK (price > 0),
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'sold'))
);

-- Sécurité. Tous les joueurs connectés voient les offres, personne ne les modifie directement.
ALTER TABLE listing ENABLE ROW LEVEL SECURITY;
CREATE POLICY listing_read ON listing FOR SELECT USING (true);
GRANT SELECT ON listing TO authenticated;

-- Met une carte de la collection en vente.
CREATE OR REPLACE FUNCTION create_listing(p_card_id INT, p_mode TEXT, p_price INT)
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  owned INT;
  new_id INT;
BEGIN
  -- Cartes possédées, moins celles déjà en vente
  SELECT quantity INTO owned FROM user_card WHERE user_id = auth.uid() AND card_id = p_card_id;

  IF owned IS NULL OR owned - (
    SELECT count(*) FROM listing
    WHERE seller_id = auth.uid() AND card_id = p_card_id AND status = 'active'
  ) < 1 THEN
    RAISE EXCEPTION 'Carte non disponible.';
  END IF;

  INSERT INTO listing (seller_id, card_id, mode, price)
  VALUES (auth.uid(), p_card_id, p_mode, p_price)
  RETURNING id INTO new_id;

  RETURN new_id;
END;
$$;

-- Achète une offre en vente directe : paiement en Stella, puis transfert de la carte
CREATE OR REPLACE FUNCTION buy_listing(p_listing_id INT)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  item listing%ROWTYPE;
  buyer_stella INT;
BEGIN
  SELECT * INTO item FROM listing WHERE id = p_listing_id AND status = 'active' FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Offre introuvable.';
  END IF;
  IF item.mode <> 'sale' THEN
    RAISE EXCEPTION 'Cette carte est aux enchères.';
  END IF;
  IF item.seller_id = auth.uid() THEN
    RAISE EXCEPTION 'Tu ne peux pas acheter ta propre carte.';
  END IF;

  -- Crée le solde de l'acheteur et du vendeur s'ils n'existent pas encore
  INSERT INTO player_wallet (user_id) VALUES (auth.uid()), (item.seller_id)
  ON CONFLICT (user_id) DO NOTHING;

  SELECT stella INTO buyer_stella FROM player_wallet WHERE user_id = auth.uid() FOR UPDATE;
  IF buyer_stella < item.price THEN
    RAISE EXCEPTION 'Stella insuffisantes.';
  END IF;

  -- Paiement
  UPDATE player_wallet SET stella = stella - item.price WHERE user_id = auth.uid();
  UPDATE player_wallet SET stella = stella + item.price WHERE user_id = item.seller_id;

  -- Transfert de la carte
  UPDATE user_card SET quantity = quantity - 1
  WHERE user_id = item.seller_id AND card_id = item.card_id;
  DELETE FROM user_card
  WHERE user_id = item.seller_id AND card_id = item.card_id AND quantity = 0;

  INSERT INTO user_card (user_id, card_id, quantity) VALUES (auth.uid(), item.card_id, 1)
  ON CONFLICT (user_id, card_id) DO UPDATE SET quantity = user_card.quantity + 1;

  UPDATE listing SET status = 'sold' WHERE id = p_listing_id;
END;
$$;

-- Seuls les joueurs connectés peuvent appeler ces fonctions
REVOKE ALL ON FUNCTION create_listing(INT, TEXT, INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION create_listing(INT, TEXT, INT) TO authenticated;
REVOKE ALL ON FUNCTION buy_listing(INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION buy_listing(INT) TO authenticated;
