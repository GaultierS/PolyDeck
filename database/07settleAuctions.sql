-- Fin des offres. Lancée chaque minute par pg_cron (voir la fin du fichier).
-- Enchère avec mises : la carte va au meilleur enchérisseur, ses Stella vont au vendeur.
-- Sinon (enchère sans mise ou vente) : la carte reste au vendeur.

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
      -- Carte au gagnant
      UPDATE user_card SET quantity = quantity - 1
      WHERE user_id = item.seller_id AND card_id = item.card_id;
      DELETE FROM user_card
      WHERE user_id = item.seller_id AND card_id = item.card_id AND quantity = 0;

      INSERT INTO user_card (user_id, card_id, quantity) VALUES (winner.bidder_id, item.card_id, 1)
      ON CONFLICT (user_id, card_id) DO UPDATE SET quantity = user_card.quantity + 1;

      -- Stella au vendeur (déjà débitées au gagnant lors de sa mise)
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

-- Personne ne l'appelle depuis le site : seul pg_cron la lance.
REVOKE ALL ON FUNCTION settle_auctions() FROM PUBLIC;

-- À lancer une fois, après avoir activé l'extension pg_cron dans Supabase (Database > Extensions).
-- CREATE EXTENSION IF NOT EXISTS pg_cron;
-- SELECT cron.schedule('settle-auctions', '* * * * *', 'SELECT settle_auctions();');
