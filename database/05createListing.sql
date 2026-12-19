-- Mises en vente. Ventes ou enchères. Une offre a une date de fin.

CREATE TABLE listing (
  id INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  seller_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  card_id INT NOT NULL REFERENCES card(id),
  mode TEXT NOT NULL CHECK (mode IN ('sale', 'auction')),
  price INT NOT NULL CHECK (price > 0),
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'sold')),
  ends_at TIMESTAMPTZ NOT NULL DEFAULT now() + interval '2 days'
);

-- Sécurité. Tous les joueurs connectés voient les offres en cours, personne ne les modifie directement.
-- L'heure est celle du serveur (now()), donc elle ne peut pas être changée sur le PC d'un joueur.
ALTER TABLE listing ENABLE ROW LEVEL SECURITY;
CREATE POLICY listing_read ON listing FOR SELECT USING (status = 'active' AND ends_at > now());
GRANT SELECT ON listing TO authenticated;

-- Met une carte de la collection en vente. Une vente dure 2 jours, une enchère dure p_hours heures.
DROP FUNCTION IF EXISTS create_listing(INT, TEXT, INT);
CREATE OR REPLACE FUNCTION create_listing(p_card_id INT, p_mode TEXT, p_price INT, p_hours INT)
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  owned INT;
  new_id INT;
BEGIN
  -- Cartes possédées, moins celles déjà en vente et non expirées
  SELECT quantity INTO owned FROM user_card WHERE user_id = auth.uid() AND card_id = p_card_id;

  IF owned IS NULL OR owned - (
    SELECT count(*) FROM listing
    WHERE seller_id = auth.uid() AND card_id = p_card_id AND status = 'active' AND ends_at > now()
  ) < 1 THEN
    RAISE EXCEPTION 'Carte non disponible.';
  END IF;

  IF p_mode = 'auction' AND p_hours NOT IN (3, 6, 12, 24, 48) THEN
    RAISE EXCEPTION 'Durée invalide.';
  END IF;

  INSERT INTO listing (seller_id, card_id, mode, price, ends_at)
  VALUES (
    auth.uid(), p_card_id, p_mode, p_price,
    now() + make_interval(hours => CASE WHEN p_mode = 'sale' THEN 48 ELSE p_hours END)
  )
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
  SELECT * INTO item FROM listing WHERE id = p_listing_id AND status = 'active' AND ends_at > now() FOR UPDATE;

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
REVOKE ALL ON FUNCTION create_listing(INT, TEXT, INT, INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION create_listing(INT, TEXT, INT, INT) TO authenticated;
REVOKE ALL ON FUNCTION buy_listing(INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION buy_listing(INT) TO authenticated;
