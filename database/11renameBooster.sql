-- Migration unique, pour une base où 08, 09 et 10 ont déjà été lancés avec les anciens noms (pack).
-- Ensuite, lancer 09openBooster.sql et 10startBoosters.sql : ils recréent les fonctions avec les nouveaux noms.

DROP TRIGGER IF EXISTS start_packs ON player_wallet;
DROP FUNCTION IF EXISTS give_start_packs();
DROP FUNCTION IF EXISTS collect_pack();
DROP FUNCTION IF EXISTS open_pack(INT);

ALTER TABLE pack_type RENAME TO booster_type;
ALTER TABLE pack_rarity_odds RENAME TO booster_rarity_odds;
ALTER TABLE booster_rarity_odds RENAME COLUMN pack_type_id TO booster_type_id;
ALTER TABLE user_pack RENAME TO user_booster;
ALTER TABLE user_booster RENAME COLUMN pack_type_id TO booster_type_id;
ALTER TABLE pack_collect RENAME TO booster_collect;
