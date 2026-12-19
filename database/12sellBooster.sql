-- Vente des boosters. Une offre contient soit une carte, soit un booster.
-- Migration à lancer une seule fois, après 09openBooster.sql.

ALTER TABLE listing ALTER COLUMN card_id DROP NOT NULL;
ALTER TABLE listing ADD COLUMN user_booster_id INT REFERENCES user_booster(id);
ALTER TABLE listing ADD CONSTRAINT listing_item_check CHECK ((card_id IS NULL) <> (user_booster_id IS NULL));

-- Met un booster en vente. Seuls les types vendables passent. Une vente dure 2 jours.
CREATE OR REPLACE FUNCTION create_booster_listing(p_booster_id INT, p_mode TEXT, p_price INT, p_hours INT)
RETURNS INT
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  sellable_type BOOLEAN;
  new_id INT;
BEGIN
  SELECT t.sellable INTO sellable_type FROM user_booster b
  JOIN booster_type t ON t.id = b.booster_type_id
  WHERE b.id = p_booster_id AND b.user_id = auth.uid();
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booster introuvable.';
  END IF;
  IF NOT sellable_type THEN
    RAISE EXCEPTION 'Ce booster ne se vend pas.';
  END IF;
  IF EXISTS (SELECT 1 FROM listing WHERE user_booster_id = p_booster_id AND status = 'active') THEN
    RAISE EXCEPTION 'Booster déjà en vente.';
  END IF;
  IF p_mode = 'auction' AND p_hours NOT IN (3, 6, 12, 24, 48) THEN
    RAISE EXCEPTION 'Durée invalide.';
  END IF;

  INSERT INTO listing (seller_id, user_booster_id, mode, price, ends_at)
  VALUES (
    auth.uid(), p_booster_id, p_mode, p_price,
    now() + make_interval(hours => CASE WHEN p_mode = 'sale' THEN 48 ELSE p_hours END)
  )
  RETURNING id INTO new_id;

  RETURN new_id;
END;
$$;

-- Donne l'objet d'une offre (carte ou booster) à un nouveau propriétaire
CREATE OR REPLACE FUNCTION move_listing_item(item listing, new_owner UUID)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF item.card_id IS NOT NULL THEN
    UPDATE user_card SET quantity = quantity - 1
    WHERE user_id = item.seller_id AND card_id = item.card_id;
    DELETE FROM user_card
    WHERE user_id = item.seller_id AND card_id = item.card_id AND quantity = 0;

    INSERT INTO user_card (user_id, card_id, quantity) VALUES (new_owner, item.card_id, 1)
    ON CONFLICT (user_id, card_id) DO UPDATE SET quantity = user_card.quantity + 1;
  ELSE
    UPDATE user_booster SET user_id = new_owner WHERE id = item.user_booster_id;
  END IF;
END;
$$;

-- Achète une offre en vente directe : paiement en Stella, puis transfert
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
    RAISE EXCEPTION 'Cette offre est aux enchères.';
  END IF;
  IF item.seller_id = auth.uid() THEN
    RAISE EXCEPTION 'Tu ne peux pas acheter ta propre offre.';
  END IF;

  INSERT INTO player_wallet (user_id) VALUES (auth.uid()), (item.seller_id)
  ON CONFLICT (user_id) DO NOTHING;

  SELECT stella INTO buyer_stella FROM player_wallet WHERE user_id = auth.uid() FOR UPDATE;
  IF buyer_stella < item.price THEN
    RAISE EXCEPTION 'Stella insuffisantes.';
  END IF;

  -- Paiement
  UPDATE player_wallet SET stella = stella - item.price WHERE user_id = auth.uid();
  UPDATE player_wallet SET stella = stella + item.price WHERE user_id = item.seller_id;

  -- Transfert de la carte ou du booster
  PERFORM move_listing_item(item, auth.uid());

  UPDATE listing SET status = 'sold' WHERE id = p_listing_id;
END;
$$;

-- Fin des offres (lancée par pg_cron). Meilleur enchérisseur : reçoit l'objet, le vendeur reçoit les Stella.
CREATE OR REPLACE FUNCTION settle_auctions()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  item listing%ROWTYPE;
  winner RECORD;
BEGIN
  FOR item IN SELECT * FROM listing WHERE status = 'active' AND ends_at <= now() FOR UPDATE LOOP
    SELECT bidder_id, amount INTO winner FROM bid
    WHERE listing_id = item.id ORDER BY amount DESC LIMIT 1;

    IF FOUND THEN
      PERFORM move_listing_item(item, winner.bidder_id);

      INSERT INTO player_wallet (user_id) VALUES (item.seller_id)
      ON CONFLICT (user_id) DO NOTHING;
      UPDATE player_wallet SET stella = stella + winner.amount WHERE user_id = item.seller_id;

      UPDATE listing SET status = 'sold' WHERE id = item.id;
    ELSE
      UPDATE listing SET status = 'expired' WHERE id = item.id;
    END IF;
  END LOOP;
END;
$$;

-- Ouvre un booster. Impossible s'il est en vente.
CREATE OR REPLACE FUNCTION open_booster(p_booster_id INT)
RETURNS SETOF card
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  booster user_booster%ROWTYPE;
  chosen_rarity TEXT;
  picked card%ROWTYPE;
  picked_ids INT[] := '{}';
  i INT;
BEGIN
  SELECT * INTO booster FROM user_booster WHERE id = p_booster_id AND user_id = auth.uid() FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Booster introuvable.';
  END IF;
  IF EXISTS (SELECT 1 FROM listing WHERE user_booster_id = p_booster_id AND status = 'active') THEN
    RAISE EXCEPTION 'Booster en vente, impossible à ouvrir.';
  END IF;

  FOR i IN 1..3 LOOP
    SELECT rarity INTO chosen_rarity FROM booster_rarity_odds
    WHERE booster_type_id = booster.booster_type_id ORDER BY -ln(random()) / weight LIMIT 1;

    SELECT * INTO picked FROM card
    WHERE rarity = chosen_rarity
      AND (booster.category IS NULL OR category = booster.category)
      AND NOT (id = ANY(picked_ids))
    ORDER BY random() LIMIT 1;
    IF NOT FOUND THEN
      RAISE EXCEPTION 'Pas assez de cartes pour ouvrir ce booster.';
    END IF;

    picked_ids := picked_ids || picked.id;
    INSERT INTO user_card (user_id, card_id, quantity) VALUES (auth.uid(), picked.id, 1)
    ON CONFLICT (user_id, card_id) DO UPDATE SET quantity = user_card.quantity + 1;
  END LOOP;

  DELETE FROM user_booster WHERE id = p_booster_id;

  RETURN QUERY
  SELECT c.* FROM card c JOIN rarity r ON r.name = c.rarity
  WHERE c.id = ANY(picked_ids)
  ORDER BY r.rank;
END;
$$;

-- Seuls les joueurs connectés peuvent appeler ces fonctions
REVOKE ALL ON FUNCTION create_booster_listing(INT, TEXT, INT, INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION create_booster_listing(INT, TEXT, INT, INT) TO authenticated;
REVOKE ALL ON FUNCTION buy_listing(INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION buy_listing(INT) TO authenticated;
REVOKE ALL ON FUNCTION open_booster(INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION open_booster(INT) TO authenticated;
REVOKE ALL ON FUNCTION move_listing_item(listing, UUID) FROM PUBLIC;
REVOKE ALL ON FUNCTION settle_auctions() FROM PUBLIC;
