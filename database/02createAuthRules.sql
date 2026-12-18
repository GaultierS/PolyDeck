-- Refus des inscriptions non UMONS.

-- Supprime l'ancienne règle, si elle existe
DROP TRIGGER IF EXISTS only_umons_email ON auth.users;

CREATE OR REPLACE FUNCTION check_umons_email()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
  -- Comptes de test (à supprimer avant la mise en ligne)
  IF lower(NEW.email) IN ('01@pd.test', '02@pd.test') THEN
    RETURN NEW;
  END IF;

  -- prenom.nom@student.umons.ac.be
  IF lower(NEW.email) ~ '^[^@]+@student\.umons\.ac\.be$' THEN
    RETURN NEW;
  END IF;

  -- 123456@umons.ac.be
  IF lower(NEW.email) ~ '^[0-9]{6}@umons\.ac\.be$' THEN
    RETURN NEW;
  END IF;

  RAISE EXCEPTION 'Adresse e-mail UMONS requise.';
END;
$$;

-- Lance la vérification à chaque nouvelle inscription
CREATE TRIGGER only_umons_email
  BEFORE INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION check_umons_email();
