-- Boosters de départ : 5 Booster classiques et 1 Booster Doyen (rare).

-- Nouveaux joueurs : leur solde est créé à la première connexion, les boosters sont donnés à ce moment
CREATE OR REPLACE FUNCTION give_start_boosters()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  INSERT INTO user_booster (user_id, booster_type_id, category)
  SELECT NEW.user_id, b.id, NULL FROM booster_type b CROSS JOIN generate_series(1, 5)
  WHERE b.name = 'Booster';

  INSERT INTO user_booster (user_id, booster_type_id, category)
  SELECT NEW.user_id, b.id, NULL FROM booster_type b
  WHERE b.name = 'Booster Doyen';

  RETURN NEW;
END;
$$;

CREATE TRIGGER start_boosters
AFTER INSERT ON player_wallet
FOR EACH ROW EXECUTE FUNCTION give_start_boosters();
