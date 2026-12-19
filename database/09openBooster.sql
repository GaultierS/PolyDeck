-- Collecte un booster toutes les 30 minutes. Le type est tiré au hasard, selon les poids.
CREATE OR REPLACE FUNCTION collect_booster()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  last_time TIMESTAMPTZ;
  chosen_type booster_type%ROWTYPE;
  chosen_category TEXT;
BEGIN
  SELECT last_collected_at INTO last_time FROM booster_collect WHERE user_id = auth.uid();
  IF last_time IS NOT NULL AND last_time > now() - interval '30 minutes' THEN
    RAISE EXCEPTION 'Booster pas encore disponible.';
  END IF;

  IF (SELECT count(*) FROM user_booster WHERE user_id = auth.uid()) >= 200 THEN
    RAISE EXCEPTION 'Stock plein : 200 boosters maximum.';
  END IF;

  -- Tirage du type : plus le poids est grand, plus il a de chances d'être le premier
  SELECT * INTO chosen_type FROM booster_type ORDER BY -ln(random()) / collect_weight LIMIT 1;

  -- Booster de classe : la catégorie est tirée selon le nombre de cartes de chaque catégorie
  IF chosen_type.by_class THEN
    SELECT category INTO chosen_category FROM card
    GROUP BY category ORDER BY -ln(random()) / count(*) LIMIT 1;
  END IF;

  INSERT INTO user_booster (user_id, booster_type_id, category) VALUES (auth.uid(), chosen_type.id, chosen_category);

  INSERT INTO booster_collect (user_id, last_collected_at) VALUES (auth.uid(), now())
  ON CONFLICT (user_id) DO UPDATE SET last_collected_at = now();
END;
$$;

-- Ouvre un booster : 3 cartes tirées selon les chances, sans doublon.
-- Renvoie les 3 cartes triées de la moins rare à la plus rare.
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

  FOR i IN 1..3 LOOP
    -- Rareté tirée selon les chances du type de booster
    SELECT rarity INTO chosen_rarity FROM booster_rarity_odds
    WHERE booster_type_id = booster.booster_type_id ORDER BY -ln(random()) / weight LIMIT 1;

    -- Carte tirée au hasard dans cette rareté (et la catégorie du booster), sans doublon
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
REVOKE ALL ON FUNCTION collect_booster() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION collect_booster() TO authenticated;
REVOKE ALL ON FUNCTION open_booster(INT) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION open_booster(INT) TO authenticated;
