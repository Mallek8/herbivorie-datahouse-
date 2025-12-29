-- PARTIE 2 : MODIFICATION (Mise à jour)
-- ===========================================================================
SET search_path TO "Herbivorie";
CREATE SCHEMA IF NOT EXISTS "Herbivorie_EMIR_Ecriture";
SET search_path TO "Herbivorie_EMIR_Ecriture", "Herbivorie_METEO", "Herbivorie";

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Dimension_Plant
-- Description : Corriger les dimensions d'une observation
-- Paramètres : ID plant, date, nouvelles dimensions, nouvelle note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Dimension_Plant(
  p_plant_id Plant_id,
  p_date Date_eco,
  p_nouvelle_longueur Dim_mm,
  p_nouvelle_largeur Dim_mm,
  p_nouvelle_note TEXT DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
BEGIN
  UPDATE ObsDimension
  SET
    longueur = p_nouvelle_longueur,
    largeur = p_nouvelle_largeur,
    note = COALESCE(p_nouvelle_note, note)
  WHERE id = p_plant_id AND date = p_date;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation de dimension introuvable pour plant % à la date %',
      p_plant_id, p_date;
  END IF;

  RAISE NOTICE 'Dimensions mises à jour pour plant % (date %)', p_plant_id, p_date;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Dimension_Plant(Plant_id, Date_eco, Dim_mm, Dim_mm, TEXT) IS
  'Corrige les dimensions d''une observation de dimension pour un plant à une date donnée. Permet de modifier la longueur, la largeur et la note.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Etat_Plant
-- Description : Mettre à jour l'état d'un plant à une date donnée
-- Paramètres : ID plant, date, nouvel état, nouvelle note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Etat_Plant(
  p_plant_id Plant_id,
  p_date Date_eco,
  p_nouvel_etat Etat_id,
  p_nouvelle_note TEXT DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
BEGIN
  -- Vérifier que l'état existe
  IF NOT EXISTS (SELECT 1 FROM Etat WHERE etat = p_nouvel_etat) THEN
    RAISE EXCEPTION 'État % inconnu', p_nouvel_etat;
  END IF;

  UPDATE ObsEtat
  SET
    etat = p_nouvel_etat,
    note = COALESCE(p_nouvelle_note, note)
  WHERE id = p_plant_id AND date = p_date;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation d''état introuvable pour plant % à la date %',
      p_plant_id, p_date;
  END IF;

  RAISE NOTICE 'État mis à jour pour plant % (date %)', p_plant_id, p_date;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Etat_Plant(Plant_id, Date_eco, Etat_id, TEXT) IS
  'Met à jour l''état d''un plant à une date donnée. Vérifie que l''état existe avant la mise à jour.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Note_Plant
-- Description : Modifier la note d'identification d'un plant
-- Paramètres : ID plant, nouvelle note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Note_Plant(
  p_plant_id Plant_id,
  p_nouvelle_note TEXT
)
LANGUAGE plpgsql AS
$$
BEGIN
  UPDATE Plant
  SET note = p_nouvelle_note
  WHERE id = p_plant_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Plant % introuvable', p_plant_id;
  END IF;

  RAISE NOTICE 'Note mise à jour pour plant %', p_plant_id;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Note_Plant(Plant_id, TEXT) IS
  'Modifie la note d''identification d''un plant. Permet de corriger ou compléter les informations textuelles associées au plant.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Temperatures_Jour
-- Description : Corriger les températures d'une journée
-- Paramètres : Date, nouvelles températures min/max
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Temperatures_Jour(
  p_date Date_eco,
  p_nouvelle_temp_min Temperature,
  p_nouvelle_temp_max Temperature
)
LANGUAGE plpgsql AS
$$
BEGIN
  -- Vérifier la cohérence
  IF p_nouvelle_temp_min > p_nouvelle_temp_max THEN
    RAISE EXCEPTION 'Température min (%) > température max (%)',
      p_nouvelle_temp_min, p_nouvelle_temp_max;
  END IF;

  UPDATE ObsTemperature
  SET
    temp_min = p_nouvelle_temp_min,
    temp_max = p_nouvelle_temp_max
  WHERE date = p_date;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation de température introuvable pour la date %', p_date;
  END IF;

  RAISE NOTICE 'Températures mises à jour pour le %', p_date;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Temperatures_Jour(Date_eco, Temperature, Temperature) IS
  'Corrige les températures d''une journée. Vérifie la cohérence (temp_min <= temp_max) avant la mise à jour.';

-- ---------------------------------------------------------------------------
-- CORRECTION C04 : COMPLÉTION DU SYSTÈME ÉMIR
-- Ajout des procédures de modification manquantes
-- Référence : Commentaire ÉMIR du professeur (Commentaires_généraux_J1.txt)
-- ---------------------------------------------------------------------------

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Peuplement_Placette
-- Description : Modifier le type de peuplement d'une placette
-- Paramètres : Site, zone, placette, nouveau peuplement
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Peuplement_Placette(
  p_site Site_id,
  p_zone Zone_id,
  p_placette Placette_id,
  p_nouveau_peuplement Peuplement_id
)
LANGUAGE plpgsql AS
$$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM Peuplement WHERE peuplement = p_nouveau_peuplement) THEN
    RAISE EXCEPTION 'Peuplement % inconnu', p_nouveau_peuplement;
  END IF;

  UPDATE Placette_Base
  SET peuplement = p_nouveau_peuplement
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Placette %.%:% introuvable', p_site, p_zone, p_placette;
  END IF;

  RAISE NOTICE 'Peuplement mis à jour pour placette %.%:% : %',
    p_site, p_zone, p_placette, p_nouveau_peuplement;
END;
$$;

COMMENT ON PROCEDURE Modifier_Peuplement_Placette IS
  'Modifie le type de peuplement d''une placette identifiée par site.zone.plac. Vérifie l''existence du nouveau peuplement.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Date_Placette
-- Description : Modifier la date de caractérisation d'une placette
-- Paramètres : Site, zone, placette, nouvelle date
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Date_Placette(
  p_site Site_id,
  p_zone Zone_id,
  p_placette Placette_id,
  p_nouvelle_date Date_eco
)
LANGUAGE plpgsql AS
$$
BEGIN
  UPDATE Placette_Base
  SET date = p_nouvelle_date
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Placette %.%:% introuvable', p_site, p_zone, p_placette;
  END IF;

  RAISE NOTICE 'Date de caractérisation mise à jour pour placette %.%:% : %',
    p_site, p_zone, p_placette, p_nouvelle_date;
END;
$$;

COMMENT ON PROCEDURE Modifier_Date_Placette IS
  'Modifie la date de caractérisation d''une placette (site.zone.plac).';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Placette_Complete
-- Description : Routine n+1 pour mettre à jour peuplement et date d'une placette
-- Paramètres : Site, zone, placette, nouveau peuplement (optionnel), nouvelle date (optionnelle)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Placette_Complete(
  p_site Site_id,
  p_zone Zone_id,
  p_placette Placette_id,
  p_nouveau_peuplement Peuplement_id DEFAULT NULL,
  p_nouvelle_date Date_eco DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_peuplement_actuel Peuplement_id;
  v_date_actuelle Date_eco;
BEGIN
  SELECT peuplement, date
  INTO v_peuplement_actuel, v_date_actuelle
  FROM Placette_Base
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Placette %.%:% introuvable', p_site, p_zone, p_placette;
  END IF;

  p_nouveau_peuplement := COALESCE(p_nouveau_peuplement, v_peuplement_actuel);
  p_nouvelle_date := COALESCE(p_nouvelle_date, v_date_actuelle);

  IF NOT EXISTS (SELECT 1 FROM Peuplement WHERE peuplement = p_nouveau_peuplement) THEN
    RAISE EXCEPTION 'Peuplement % inconnu', p_nouveau_peuplement;
  END IF;

  UPDATE Placette_Base
  SET peuplement = p_nouveau_peuplement,
      date = p_nouvelle_date
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  RAISE NOTICE 'Placette %.%:% mise à jour (peuplement %, date %)',
    p_site, p_zone, p_placette, p_nouveau_peuplement, p_nouvelle_date;
END;
$$;

COMMENT ON PROCEDURE Modifier_Placette_Complete IS
  'Routine n+1 permettant de modifier en une fois le peuplement et/ou la date d''une placette. Les paramètres NULL conservent la valeur actuelle.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Obstructions_Placette
-- Description : Met à jour toutes les valeurs d'obstruction d'une placette
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Obstructions_Placette(
  p_site Site_id,
  p_zone Zone_id,
  p_placette Placette_id,
  p_obs_f1 Taux_id,
  p_obs_f2 Taux_id,
  p_obs_c1 Taux_id,
  p_obs_c2 Taux_id,
  p_obs_t1 Taux_id,
  p_obs_t2 Taux_id
)
LANGUAGE plpgsql AS
$$
BEGIN
  UPDATE Placette_Obstructions
  SET obs_F1 = p_obs_f1,
      obs_F2 = p_obs_f2,
      obs_C1 = p_obs_c1,
      obs_C2 = p_obs_c2,
      obs_T1 = p_obs_t1,
      obs_T2 = p_obs_t2
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Obstructions introuvables pour placette %.%:%', p_site, p_zone, p_placette;
  END IF;

  RAISE NOTICE 'Obstructions mises à jour pour placette %.%:%',
    p_site, p_zone, p_placette;
END;
$$;

COMMENT ON PROCEDURE Modifier_Obstructions_Placette IS
  'Met à jour l''ensemble des mesures d''obstruction d''une placette.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Obstructions_Placette_Complete
-- Description : Routine n+1 pour modifier sélectivement les obstructions
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Obstructions_Placette_Complete(
  p_site Site_id,
  p_zone Zone_id,
  p_placette Placette_id,
  p_obs_f1 Taux_id DEFAULT NULL,
  p_obs_f2 Taux_id DEFAULT NULL,
  p_obs_c1 Taux_id DEFAULT NULL,
  p_obs_c2 Taux_id DEFAULT NULL,
  p_obs_t1 Taux_id DEFAULT NULL,
  p_obs_t2 Taux_id DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_obs_f1 Taux_id;
  v_obs_f2 Taux_id;
  v_obs_c1 Taux_id;
  v_obs_c2 Taux_id;
  v_obs_t1 Taux_id;
  v_obs_t2 Taux_id;
BEGIN
  SELECT obs_F1, obs_F2, obs_C1, obs_C2, obs_T1, obs_T2
  INTO v_obs_f1, v_obs_f2, v_obs_c1, v_obs_c2, v_obs_t1, v_obs_t2
  FROM Placette_Obstructions
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Obstructions introuvables pour placette %.%:%', p_site, p_zone, p_placette;
  END IF;

  p_obs_f1 := COALESCE(p_obs_f1, v_obs_f1);
  p_obs_f2 := COALESCE(p_obs_f2, v_obs_f2);
  p_obs_c1 := COALESCE(p_obs_c1, v_obs_c1);
  p_obs_c2 := COALESCE(p_obs_c2, v_obs_c2);
  p_obs_t1 := COALESCE(p_obs_t1, v_obs_t1);
  p_obs_t2 := COALESCE(p_obs_t2, v_obs_t2);

  UPDATE Placette_Obstructions
  SET obs_F1 = p_obs_f1,
      obs_F2 = p_obs_f2,
      obs_C1 = p_obs_c1,
      obs_C2 = p_obs_c2,
      obs_T1 = p_obs_t1,
      obs_T2 = p_obs_t2
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  RAISE NOTICE 'Obstructions (routine complète) mises à jour pour placette %.%:%',
    p_site, p_zone, p_placette;
END;
$$;

COMMENT ON PROCEDURE Modifier_Obstructions_Placette_Complete IS
  'Routine n+1 permettant de modifier sélectivement les six mesures d''obstruction d''une placette.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Couverture_Placette
-- Description : Met à jour les couvertures au sol d'une placette
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Couverture_Placette(
  p_site Site_id,
  p_zone Zone_id,
  p_placette Placette_id,
  p_graminees Taux_id,
  p_mousses Taux_id,
  p_fougeres Taux_id
)
LANGUAGE plpgsql AS
$$
BEGIN
  UPDATE Placette_Couverture
  SET graminees = p_graminees,
      mousses = p_mousses,
      fougeres = p_fougeres
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Couverture introuvable pour placette %.%:%', p_site, p_zone, p_placette;
  END IF;

  RAISE NOTICE 'Couverture mise à jour pour placette %.%:%',
    p_site, p_zone, p_placette;
END;
$$;

COMMENT ON PROCEDURE Modifier_Couverture_Placette IS
  'Met à jour les taux de couverture (graminées, mousses, fougères) d''une placette.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Couverture_Placette_Complete
-- Description : Routine n+1 pour modifier sélectivement les couvertures
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Couverture_Placette_Complete(
  p_site Site_id,
  p_zone Zone_id,
  p_placette Placette_id,
  p_graminees Taux_id DEFAULT NULL,
  p_mousses Taux_id DEFAULT NULL,
  p_fougeres Taux_id DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_graminees Taux_id;
  v_mousses Taux_id;
  v_fougeres Taux_id;
BEGIN
  SELECT graminees, mousses, fougeres
  INTO v_graminees, v_mousses, v_fougeres
  FROM Placette_Couverture
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Couverture introuvable pour placette %.%:%', p_site, p_zone, p_placette;
  END IF;

  p_graminees := COALESCE(p_graminees, v_graminees);
  p_mousses := COALESCE(p_mousses, v_mousses);
  p_fougeres := COALESCE(p_fougeres, v_fougeres);

  UPDATE Placette_Couverture
  SET graminees = p_graminees,
      mousses = p_mousses,
      fougeres = p_fougeres
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  RAISE NOTICE 'Couverture (routine complète) mise à jour pour placette %.%:%',
    p_site, p_zone, p_placette;
END;
$$;

COMMENT ON PROCEDURE Modifier_Couverture_Placette_Complete IS
  'Routine n+1 permettant de modifier sélectivement les couvertures au sol d''une placette.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Arbres_Placette
-- Description : Met à jour les trois essences dominantes d'une placette
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Arbres_Placette(
  p_site Site_id,
  p_zone Zone_id,
  p_placette Placette_id,
  p_arb_p1 Arbre_id,
  p_arb_p2 Arbre_id,
  p_arb_p3 Arbre_id
)
LANGUAGE plpgsql AS
$$
BEGIN
  UPDATE Placette_Arbres
  SET arb_P1 = p_arb_p1,
      arb_P2 = p_arb_p2,
      arb_P3 = p_arb_p3
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Arbres dominants introuvables pour placette %.%:%', p_site, p_zone, p_placette;
  END IF;

  RAISE NOTICE 'Arbres dominants mis à jour pour placette %.%:%',
    p_site, p_zone, p_placette;
END;
$$;

COMMENT ON PROCEDURE Modifier_Arbres_Placette IS
  'Met à jour les trois essences dominantes d''une placette.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Arbres_Placette_Complete
-- Description : Routine n+1 pour modifier sélectivement les essences dominantes
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Arbres_Placette_Complete(
  p_site Site_id,
  p_zone Zone_id,
  p_placette Placette_id,
  p_arb_p1 Arbre_id DEFAULT NULL,
  p_arb_p2 Arbre_id DEFAULT NULL,
  p_arb_p3 Arbre_id DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_arb_p1 Arbre_id;
  v_arb_p2 Arbre_id;
  v_arb_p3 Arbre_id;
BEGIN
  SELECT arb_P1, arb_P2, arb_P3
  INTO v_arb_p1, v_arb_p2, v_arb_p3
  FROM Placette_Arbres
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Arbres dominants introuvables pour placette %.%:%', p_site, p_zone, p_placette;
  END IF;

  p_arb_p1 := COALESCE(p_arb_p1, v_arb_p1);
  p_arb_p2 := COALESCE(p_arb_p2, v_arb_p2);
  p_arb_p3 := COALESCE(p_arb_p3, v_arb_p3);

  UPDATE Placette_Arbres
  SET arb_P1 = p_arb_p1,
      arb_P2 = p_arb_p2,
      arb_P3 = p_arb_p3
  WHERE site = p_site
    AND zone = p_zone
    AND plac = p_placette;

  RAISE NOTICE 'Arbres dominants (routine complète) mis à jour pour placette %.%:%',
    p_site, p_zone, p_placette;
END;
$$;

COMMENT ON PROCEDURE Modifier_Arbres_Placette_Complete IS
  'Routine n+1 permettant de modifier sélectivement les arbres dominants d''une placette.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Localisation_Plant
-- Description : Modifier la localisation d'un plant (placette et parcelle)
-- Paramètres : ID plant, nouvelle placette, nouvelle parcelle
-- Note : Utile en cas de glissement de terrain ou d'erreur d'enregistrement
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Localisation_Plant(
  p_plant_id Plant_id,
  p_nouveau_site Site_id,
  p_nouvelle_zone Zone_id,
  p_nouvelle_placette Placette_id,
  p_nouvelle_parcelle Parcelle,
  p_date_effective Date_eco DEFAULT CURRENT_DATE,
  p_note_localisation TEXT DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_site Site_id;
  v_zone Zone_id;
  v_plac Placette_id;
  v_par Parcelle;
  v_date_debut Date_eco;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM Plant WHERE id = p_plant_id) THEN
    RAISE EXCEPTION 'Plant % inexistant', p_plant_id;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM Placette_Base
    WHERE site = p_nouveau_site
      AND zone = p_nouvelle_zone
      AND plac = p_nouvelle_placette
  ) THEN
    RAISE EXCEPTION 'Placette %.%:% inexistante', p_nouveau_site, p_nouvelle_zone, p_nouvelle_placette;
  END IF;

  SELECT site, zone, placette, parcelle, date_debut
  INTO v_site, v_zone, v_plac, v_par, v_date_debut
  FROM Localisation
  WHERE plant_id = p_plant_id
    AND date_fin IS NULL;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Aucune localisation active pour plant %', p_plant_id;
  END IF;

  IF p_date_effective < v_date_debut THEN
    RAISE EXCEPTION 'La date effective (%) ne peut être antérieure à la date de localisation actuelle (%)',
      p_date_effective, v_date_debut;
  END IF;

  IF v_site = p_nouveau_site
     AND v_zone = p_nouvelle_zone
     AND v_plac = p_nouvelle_placette THEN
    IF v_par <> p_nouvelle_parcelle OR p_note_localisation IS NOT NULL THEN
      UPDATE Localisation
      SET parcelle = p_nouvelle_parcelle,
          note = COALESCE(p_note_localisation, note)
      WHERE plant_id = p_plant_id
        AND date_fin IS NULL;
    END IF;
  ELSE
    UPDATE Localisation
    SET date_fin = p_date_effective
    WHERE plant_id = p_plant_id
      AND date_fin IS NULL;

    INSERT INTO Localisation (plant_id, site, zone, placette, parcelle, date_debut, note)
    VALUES (
      p_plant_id,
      p_nouveau_site,
      p_nouvelle_zone,
      p_nouvelle_placette,
      p_nouvelle_parcelle,
      p_date_effective,
      COALESCE(p_note_localisation, '')
    );
  END IF;

  RAISE NOTICE 'Localisation mise à jour pour plant % : site %, zone %, placette %, parcelle % (date %)',
    p_plant_id, p_nouveau_site, p_nouvelle_zone, p_nouvelle_placette, p_nouvelle_parcelle, p_date_effective;
END;
$$;

COMMENT ON PROCEDURE Modifier_Localisation_Plant IS
  'Modifie la localisation d''un plant (avec historique). Ferme la localisation courante et en ouvre une nouvelle à la date effective.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Date_Identification_Plant
-- Description : Corriger la date d'identification d'un plant
-- Paramètres : ID plant, nouvelle date
-- Note : La date doit être >= date de caractérisation de la placette
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Date_Identification_Plant(
  p_plant_id Plant_id,
  p_nouvelle_date Date_eco
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_site Site_id;
  v_zone Zone_id;
  v_placette Placette_id;
  v_date_placette Date_eco;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM Plant WHERE id = p_plant_id) THEN
    RAISE EXCEPTION 'Plant % inexistant', p_plant_id;
  END IF;

  SELECT site, zone, placette
  INTO v_site, v_zone, v_placette
  FROM Localisation
  WHERE plant_id = p_plant_id
    AND date_fin IS NULL;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Aucune localisation active pour plant %', p_plant_id;
  END IF;

  -- Vérifier que la date est >= date de caractérisation de la placette
  SELECT date INTO v_date_placette
  FROM Placette_Base
  WHERE site = v_site
    AND zone = v_zone
    AND plac = v_placette;

  IF p_nouvelle_date < v_date_placette THEN
    RAISE EXCEPTION 'La date d''identification (%) ne peut être antérieure à la date de caractérisation de la placette (%).',
      p_nouvelle_date, v_date_placette;
  END IF;

  -- Mettre à jour la date
  UPDATE Plant
  SET date_identification = p_nouvelle_date
  WHERE id = p_plant_id;

  RAISE NOTICE 'Date d''identification mise à jour pour plant % : %',
    p_plant_id, p_nouvelle_date;
END;
$$;

COMMENT ON PROCEDURE Modifier_Date_Identification_Plant IS
  'Corrige la date d''identification d''un plant. Vérifie que la date est postérieure ou égale à la date de caractérisation de la placette.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Plant_Complet
-- Description : Modifier tous les attributs non-clés d'un plant en un seul appel
-- Paramètres : ID plant, nouvelle placette, nouvelle parcelle, nouvelle date, nouvelle note
-- Note : Routine n+1 permettant de modifier tous les attributs en une seule transaction
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Plant_Complet(
  p_plant_id Plant_id,
  p_nouveau_site Site_id DEFAULT NULL,
  p_nouvelle_zone Zone_id DEFAULT NULL,
  p_nouvelle_placette Placette_id DEFAULT NULL,
  p_nouvelle_parcelle Parcelle DEFAULT NULL,
  p_nouvelle_date Date_eco DEFAULT NULL,
  p_nouvelle_note TEXT DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_site_actuel Site_id;
  v_zone_actuel Zone_id;
  v_placette_actuelle Placette_id;
  v_parcelle_actuelle Parcelle;
  v_date_identification Date_eco;
  v_note_actuelle TEXT;
  v_date_placette Date_eco;
BEGIN
  SELECT date_identification, note
  INTO v_date_identification, v_note_actuelle
  FROM Plant
  WHERE id = p_plant_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Plant % inexistant', p_plant_id;
  END IF;

  SELECT site, zone, placette, parcelle
  INTO v_site_actuel, v_zone_actuel, v_placette_actuelle, v_parcelle_actuelle
  FROM Localisation
  WHERE plant_id = p_plant_id
    AND date_fin IS NULL;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Aucune localisation active pour plant %', p_plant_id;
  END IF;

  -- Utiliser les valeurs actuelles si NULL
  p_nouveau_site := COALESCE(p_nouveau_site, v_site_actuel);
  p_nouvelle_zone := COALESCE(p_nouvelle_zone, v_zone_actuel);
  p_nouvelle_placette := COALESCE(p_nouvelle_placette, v_placette_actuelle);
  p_nouvelle_parcelle := COALESCE(p_nouvelle_parcelle, v_parcelle_actuelle);
  p_nouvelle_date := COALESCE(p_nouvelle_date, v_date_identification);
  p_nouvelle_note := COALESCE(p_nouvelle_note, v_note_actuelle);

  -- Vérifier que la nouvelle placette existe
  IF NOT EXISTS (
    SELECT 1 FROM Placette_Base
    WHERE site = p_nouveau_site
      AND zone = p_nouvelle_zone
      AND plac = p_nouvelle_placette
  ) THEN
    RAISE EXCEPTION 'Placette %.%:% inexistante', p_nouveau_site, p_nouvelle_zone, p_nouvelle_placette;
  END IF;

  -- Vérifier que la date est >= date de caractérisation de la placette
  SELECT date INTO v_date_placette
  FROM Placette_Base
  WHERE site = p_nouveau_site
    AND zone = p_nouvelle_zone
    AND plac = p_nouvelle_placette;

  IF p_nouvelle_date < v_date_placette THEN
    RAISE EXCEPTION 'La date d''identification (%) ne peut être antérieure à la date de caractérisation de la placette (%).',
      p_nouvelle_date, v_date_placette;
  END IF;

  -- Mettre à jour l'identité du plant
  UPDATE Plant
  SET
    date_identification = p_nouvelle_date,
    note = p_nouvelle_note
  WHERE id = p_plant_id;

  IF p_nouveau_site <> v_site_actuel
     OR p_nouvelle_zone <> v_zone_actuel
     OR p_nouvelle_placette <> v_placette_actuelle
     OR p_nouvelle_parcelle <> v_parcelle_actuelle THEN
    CALL Modifier_Localisation_Plant(
      p_plant_id,
      p_nouveau_site,
      p_nouvelle_zone,
      p_nouvelle_placette,
      p_nouvelle_parcelle,
      p_nouvelle_date,
      NULL
    );
  END IF;

  RAISE NOTICE 'Plant % mis à jour complètement : site %, zone %, placette %, parcelle %, date %, note modifiée',
    p_plant_id, p_nouveau_site, p_nouvelle_zone, p_nouvelle_placette, p_nouvelle_parcelle, p_nouvelle_date;
END;
$$;

COMMENT ON PROCEDURE Modifier_Plant_Complet IS
  'Modifie tous les attributs non-clés d''un plant en un seul appel (routine n+1). Les paramètres NULL conservent les valeurs actuelles.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Date_Floraison
-- Description : Corriger la date de première floraison d'un plant
-- Paramètres : ID plant, nouvelle date
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Date_Floraison(
  p_plant_id Plant_id,
  p_nouvelle_date Date_eco
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_date_identification Date_eco;
BEGIN
  -- Vérifier que l'observation existe
  IF NOT EXISTS (SELECT 1 FROM ObsFloraison WHERE id = p_plant_id) THEN
    RAISE EXCEPTION 'Observation de floraison introuvable pour plant %', p_plant_id;
  END IF;

  -- Vérifier que la date est >= date d'identification du plant
  SELECT date_identification INTO v_date_identification
  FROM Plant
  WHERE id = p_plant_id;

  IF p_nouvelle_date < v_date_identification THEN
    RAISE EXCEPTION 'La date de floraison (%) ne peut être antérieure à la date d''identification du plant (%).',
      p_nouvelle_date, v_date_identification;
  END IF;

  -- Mettre à jour la date
  UPDATE ObsFloraison
  SET date = p_nouvelle_date
  WHERE id = p_plant_id;

  RAISE NOTICE 'Date de floraison mise à jour pour plant % : %',
    p_plant_id, p_nouvelle_date;
END;
$$;

COMMENT ON PROCEDURE Modifier_Date_Floraison IS
  'Corrige la date de première floraison d''un plant. Vérifie que la date est postérieure ou égale à la date d''identification du plant.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Note_Floraison
-- Description : Modifier la note d'une observation de floraison
-- Paramètres : ID plant, nouvelle note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Note_Floraison(
  p_plant_id Plant_id,
  p_nouvelle_note TEXT
)
LANGUAGE plpgsql AS
$$
BEGIN
  -- Vérifier que l'observation existe
  IF NOT EXISTS (SELECT 1 FROM ObsFloraison WHERE id = p_plant_id) THEN
    RAISE EXCEPTION 'Observation de floraison introuvable pour plant %', p_plant_id;
  END IF;

  -- Mettre à jour la note
  UPDATE ObsFloraison
  SET note = p_nouvelle_note
  WHERE id = p_plant_id;

  RAISE NOTICE 'Note de floraison mise à jour pour plant %', p_plant_id;
END;
$$;

COMMENT ON PROCEDURE Modifier_Note_Floraison IS
  'Modifie la note d''une observation de floraison.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Observation_Floraison_Complete
-- Description : Modifier tous les attributs d'une observation de floraison
-- Paramètres : ID plant, nouvelle date, nouvelle note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Observation_Floraison_Complete(
  p_plant_id Plant_id,
  p_nouvelle_date Date_eco DEFAULT NULL,
  p_nouvelle_note TEXT DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_date_actuelle Date_eco;
  v_note_actuelle TEXT;
  v_date_identification Date_eco;
BEGIN
  -- Vérifier que l'observation existe et récupérer les valeurs actuelles
  SELECT date, note
  INTO v_date_actuelle, v_note_actuelle
  FROM ObsFloraison
  WHERE id = p_plant_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation de floraison introuvable pour plant %', p_plant_id;
  END IF;

  -- Utiliser les valeurs actuelles si NULL
  p_nouvelle_date := COALESCE(p_nouvelle_date, v_date_actuelle);
  p_nouvelle_note := COALESCE(p_nouvelle_note, v_note_actuelle);

  -- Vérifier que la date est >= date d'identification du plant
  SELECT date_identification INTO v_date_identification
  FROM Plant
  WHERE id = p_plant_id;

  IF p_nouvelle_date < v_date_identification THEN
    RAISE EXCEPTION 'La date de floraison (%) ne peut être antérieure à la date d''identification du plant (%).',
      p_nouvelle_date, v_date_identification;
  END IF;

  -- Mettre à jour tous les attributs
  UPDATE ObsFloraison
  SET
    date = p_nouvelle_date,
    note = p_nouvelle_note
  WHERE id = p_plant_id;

  RAISE NOTICE 'Observation de floraison mise à jour complètement pour plant % : date %, note modifiée',
    p_plant_id, p_nouvelle_date;
END;
$$;

COMMENT ON PROCEDURE Modifier_Observation_Floraison_Complete IS
  'Modifie tous les attributs d''une observation de floraison en un seul appel (routine n+1). Les paramètres NULL conservent les valeurs actuelles.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Humidite_Jour
-- Description : Modifier les observations d'humidité d'une journée
-- Paramètres : Date, nouvelle humidité min, nouvelle humidité max
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Humidite_Jour(
  p_date Date_eco,
  p_nouvelle_hum_min Humidite DEFAULT NULL,
  p_nouvelle_hum_max Humidite DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_hum_min_actuelle Humidite;
  v_hum_max_actuelle Humidite;
BEGIN
  -- Vérifier que l'observation existe et récupérer les valeurs actuelles
  SELECT hum_min, hum_max
  INTO v_hum_min_actuelle, v_hum_max_actuelle
  FROM ObsHumidite
  WHERE date = p_date;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation d''humidité introuvable pour la date %', p_date;
  END IF;

  -- Utiliser les valeurs actuelles si NULL
  p_nouvelle_hum_min := COALESCE(p_nouvelle_hum_min, v_hum_min_actuelle);
  p_nouvelle_hum_max := COALESCE(p_nouvelle_hum_max, v_hum_max_actuelle);

  -- Vérifier la cohérence min <= max
  IF p_nouvelle_hum_min IS NOT NULL AND p_nouvelle_hum_max IS NOT NULL
     AND p_nouvelle_hum_min > p_nouvelle_hum_max THEN
    RAISE EXCEPTION 'L''humidité minimale (%) ne peut être supérieure à l''humidité maximale (%)',
      p_nouvelle_hum_min, p_nouvelle_hum_max;
  END IF;

  -- Mettre à jour
  UPDATE ObsHumidite
  SET
    hum_min = p_nouvelle_hum_min,
    hum_max = p_nouvelle_hum_max
  WHERE date = p_date;

  RAISE NOTICE 'Humidité mise à jour pour le % : min %, max %',
    p_date, p_nouvelle_hum_min, p_nouvelle_hum_max;
END;
$$;

COMMENT ON PROCEDURE Modifier_Humidite_Jour IS
  'Modifie les observations d''humidité d''une journée. Vérifie que min <= max.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Vents_Jour
-- Description : Modifier les observations de vitesse des vents d'une journée
-- Paramètres : Date, nouvelle vitesse min, nouvelle vitesse max
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Vents_Jour(
  p_date Date_eco,
  p_nouvelle_vent_min Vitesse DEFAULT NULL,
  p_nouvelle_vent_max Vitesse DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_vent_min_actuelle Vitesse;
  v_vent_max_actuelle Vitesse;
BEGIN
  -- Vérifier que l'observation existe et récupérer les valeurs actuelles
  SELECT vent_min, vent_max
  INTO v_vent_min_actuelle, v_vent_max_actuelle
  FROM ObsVents
  WHERE date = p_date;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation de vents introuvable pour la date %', p_date;
  END IF;

  -- Utiliser les valeurs actuelles si NULL
  p_nouvelle_vent_min := COALESCE(p_nouvelle_vent_min, v_vent_min_actuelle);
  p_nouvelle_vent_max := COALESCE(p_nouvelle_vent_max, v_vent_max_actuelle);

  -- Vérifier la cohérence min <= max
  IF p_nouvelle_vent_min IS NOT NULL AND p_nouvelle_vent_max IS NOT NULL
     AND p_nouvelle_vent_min > p_nouvelle_vent_max THEN
    RAISE EXCEPTION 'La vitesse minimale des vents (%) ne peut être supérieure à la vitesse maximale (%)',
      p_nouvelle_vent_min, p_nouvelle_vent_max;
  END IF;

  -- Mettre à jour
  UPDATE ObsVents
  SET
    vent_min = p_nouvelle_vent_min,
    vent_max = p_nouvelle_vent_max
  WHERE date = p_date;

  RAISE NOTICE 'Vitesse des vents mise à jour pour le % : min % km/h, max % km/h',
    p_date, p_nouvelle_vent_min, p_nouvelle_vent_max;
END;
$$;

COMMENT ON PROCEDURE Modifier_Vents_Jour IS
  'Modifie les observations de vitesse des vents d''une journée. Vérifie que min <= max.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Pression_Jour
-- Description : Modifier les observations de pression atmosphérique d'une journée
-- Paramètres : Date, nouvelle pression min, nouvelle pression max
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Pression_Jour(
  p_date Date_eco,
  p_nouvelle_pres_min Pression DEFAULT NULL,
  p_nouvelle_pres_max Pression DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_pres_min_actuelle Pression;
  v_pres_max_actuelle Pression;
BEGIN
  -- Vérifier que l'observation existe et récupérer les valeurs actuelles
  SELECT pres_min, pres_max
  INTO v_pres_min_actuelle, v_pres_max_actuelle
  FROM ObsPression
  WHERE date = p_date;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation de pression introuvable pour la date %', p_date;
  END IF;

  -- Utiliser les valeurs actuelles si NULL
  p_nouvelle_pres_min := COALESCE(p_nouvelle_pres_min, v_pres_min_actuelle);
  p_nouvelle_pres_max := COALESCE(p_nouvelle_pres_max, v_pres_max_actuelle);

  -- Vérifier la cohérence min <= max
  IF p_nouvelle_pres_min IS NOT NULL AND p_nouvelle_pres_max IS NOT NULL
     AND p_nouvelle_pres_min > p_nouvelle_pres_max THEN
    RAISE EXCEPTION 'La pression minimale (%) ne peut être supérieure à la pression maximale (%)',
      p_nouvelle_pres_min, p_nouvelle_pres_max;
  END IF;

  -- Mettre à jour
  UPDATE ObsPression
  SET
    pres_min = p_nouvelle_pres_min,
    pres_max = p_nouvelle_pres_max
  WHERE date = p_date;

  RAISE NOTICE 'Pression atmosphérique mise à jour pour le % : min % hPa, max % hPa',
    p_date, p_nouvelle_pres_min, p_nouvelle_pres_max;
END;
$$;

COMMENT ON PROCEDURE Modifier_Pression_Jour IS
  'Modifie les observations de pression atmosphérique d''une journée. Vérifie que min <= max.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Precipitations_Jour
-- Description : Modifier une observation de précipitations pour une journée/type
-- Paramètres : Date, code de précipitation, nouveau total (optionnel), nouveau code (optionnel)
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Precipitations_Jour(
  p_date Date_eco,
  p_prec_nat Code_P,
  p_nouveau_prec_tot HNP DEFAULT NULL,
  p_nouveau_prec_nat Code_P DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_prec_tot_actuel HNP;
  v_prec_nat_actuel Code_P;
BEGIN
  SELECT prec_tot, prec_nat
  INTO v_prec_tot_actuel, v_prec_nat_actuel
  FROM ObsPrecipitations
  WHERE date = p_date
    AND prec_nat = p_prec_nat;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation de précipitations introuvable pour la date % et le code %',
      p_date, p_prec_nat;
  END IF;

  p_nouveau_prec_tot := COALESCE(p_nouveau_prec_tot, v_prec_tot_actuel);
  p_nouveau_prec_nat := COALESCE(p_nouveau_prec_nat, v_prec_nat_actuel);

  UPDATE ObsPrecipitations
  SET prec_tot = p_nouveau_prec_tot,
      prec_nat = p_nouveau_prec_nat
  WHERE date = p_date
    AND prec_nat = p_prec_nat;

  RAISE NOTICE 'Précipitations mises à jour pour le % (code % -> %, total % mm)',
    p_date, p_prec_nat, p_nouveau_prec_nat, p_nouveau_prec_tot;
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Une observation de précipitations existe déjà pour la date % et le code %',
      p_date, p_nouveau_prec_nat;
END;
$$;

COMMENT ON PROCEDURE Modifier_Precipitations_Jour IS
  'Modifie une observation de précipitations (date + code). Permet de changer le total et/ou le type.';

-- ---------------------------------------------------------------------------
-- PHASE 2 : PROCÉDURES COMPLÉMENTAIRES (Priorité 2)
-- Complétion des entités partiellement couvertes
-- ---------------------------------------------------------------------------

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Note_Observation_Dimension
-- Description : Modifier uniquement la note d'une observation de dimension
-- Paramètres : ID plant, date, nouvelle note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Note_Observation_Dimension(
  p_plant_id Plant_id,
  p_date Date_eco,
  p_nouvelle_note TEXT
)
LANGUAGE plpgsql AS
$$
BEGIN
  -- Vérifier que l'observation existe
  IF NOT EXISTS (SELECT 1 FROM ObsDimension WHERE id = p_plant_id AND date = p_date) THEN
    RAISE EXCEPTION 'Observation de dimension introuvable pour plant % à la date %',
      p_plant_id, p_date;
  END IF;

  -- Mettre à jour la note
  UPDATE ObsDimension
  SET note = p_nouvelle_note
  WHERE id = p_plant_id AND date = p_date;

  RAISE NOTICE 'Note de dimension mise à jour pour plant % (date %)',
    p_plant_id, p_date;
END;
$$;

COMMENT ON PROCEDURE Modifier_Note_Observation_Dimension IS
  'Modifie uniquement la note d''une observation de dimension.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Observation_Dimension_Complete
-- Description : Modifier tous les attributs d'une observation de dimension
-- Paramètres : ID plant, date, nouvelle longueur, nouvelle largeur, nouvelle note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Observation_Dimension_Complete(
  p_plant_id Plant_id,
  p_date Date_eco,
  p_nouvelle_longueur Dim_mm DEFAULT NULL,
  p_nouvelle_largeur Dim_mm DEFAULT NULL,
  p_nouvelle_note TEXT DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_longueur_actuelle Dim_mm;
  v_largeur_actuelle Dim_mm;
  v_note_actuelle TEXT;
BEGIN
  -- Vérifier que l'observation existe et récupérer les valeurs actuelles
  SELECT longueur, largeur, note
  INTO v_longueur_actuelle, v_largeur_actuelle, v_note_actuelle
  FROM ObsDimension
  WHERE id = p_plant_id AND date = p_date;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation de dimension introuvable pour plant % à la date %',
      p_plant_id, p_date;
  END IF;

  -- Utiliser les valeurs actuelles si NULL
  p_nouvelle_longueur := COALESCE(p_nouvelle_longueur, v_longueur_actuelle);
  p_nouvelle_largeur := COALESCE(p_nouvelle_largeur, v_largeur_actuelle);
  p_nouvelle_note := COALESCE(p_nouvelle_note, v_note_actuelle);

  -- Mettre à jour tous les attributs
  UPDATE ObsDimension
  SET
    longueur = p_nouvelle_longueur,
    largeur = p_nouvelle_largeur,
    note = p_nouvelle_note
  WHERE id = p_plant_id AND date = p_date;

  RAISE NOTICE 'Observation de dimension mise à jour complètement pour plant % (date %) : L=% mm, l=% mm, note modifiée',
    p_plant_id, p_date, p_nouvelle_longueur, p_nouvelle_largeur;
END;
$$;

COMMENT ON PROCEDURE Modifier_Observation_Dimension_Complete IS
  'Modifie tous les attributs d''une observation de dimension en un seul appel (routine n+1). Les paramètres NULL conservent les valeurs actuelles.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Note_Observation_Etat
-- Description : Modifier uniquement la note d'une observation d'état
-- Paramètres : ID plant, date, nouvelle note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Note_Observation_Etat(
  p_plant_id Plant_id,
  p_date Date_eco,
  p_nouvelle_note TEXT
)
LANGUAGE plpgsql AS
$$
BEGIN
  -- Vérifier que l'observation existe
  IF NOT EXISTS (SELECT 1 FROM ObsEtat WHERE id = p_plant_id AND date = p_date) THEN
    RAISE EXCEPTION 'Observation d''état introuvable pour plant % à la date %',
      p_plant_id, p_date;
  END IF;

  -- Mettre à jour la note
  UPDATE ObsEtat
  SET note = p_nouvelle_note
  WHERE id = p_plant_id AND date = p_date;

  RAISE NOTICE 'Note d''état mise à jour pour plant % (date %)',
    p_plant_id, p_date;
END;
$$;

COMMENT ON PROCEDURE Modifier_Note_Observation_Etat IS
  'Modifie uniquement la note d''une observation d''état.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Observation_Etat_Complete
-- Description : Modifier tous les attributs d'une observation d'état
-- Paramètres : ID plant, date, nouvel état, nouvelle note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Observation_Etat_Complete(
  p_plant_id Plant_id,
  p_date Date_eco,
  p_nouvel_etat Etat_id DEFAULT NULL,
  p_nouvelle_note TEXT DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_etat_actuel Etat_id;
  v_note_actuelle TEXT;
BEGIN
  -- Vérifier que l'observation existe et récupérer les valeurs actuelles
  SELECT etat, note
  INTO v_etat_actuel, v_note_actuelle
  FROM ObsEtat
  WHERE id = p_plant_id AND date = p_date;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation d''état introuvable pour plant % à la date %',
      p_plant_id, p_date;
  END IF;

  -- Utiliser les valeurs actuelles si NULL
  p_nouvel_etat := COALESCE(p_nouvel_etat, v_etat_actuel);
  p_nouvelle_note := COALESCE(p_nouvelle_note, v_note_actuelle);

  -- Vérifier que le nouvel état existe
  IF NOT EXISTS (SELECT 1 FROM Etat WHERE etat = p_nouvel_etat) THEN
    RAISE EXCEPTION 'État % inconnu', p_nouvel_etat;
  END IF;

  -- Mettre à jour tous les attributs
  UPDATE ObsEtat
  SET
    etat = p_nouvel_etat,
    note = p_nouvelle_note
  WHERE id = p_plant_id AND date = p_date;

  RAISE NOTICE 'Observation d''état mise à jour complètement pour plant % (date %) : état %, note modifiée',
    p_plant_id, p_date, p_nouvel_etat;
END;
$$;

COMMENT ON PROCEDURE Modifier_Observation_Etat_Complete IS
  'Modifie tous les attributs d''une observation d''état en un seul appel (routine n+1). Les paramètres NULL conservent les valeurs actuelles.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Note_Temperature
-- Description : Modifier uniquement la note d'une observation de température
-- Paramètres : Date, nouvelle note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Note_Temperature(
  p_date Date_eco,
  p_nouvelle_note TEXT
)
LANGUAGE plpgsql AS
$$
BEGIN
  -- Vérifier que l'observation existe
  IF NOT EXISTS (SELECT 1 FROM ObsTemperature WHERE date = p_date) THEN
    RAISE EXCEPTION 'Observation de température introuvable pour la date %', p_date;
  END IF;

  -- Mettre à jour la note
  UPDATE ObsTemperature
  SET note = p_nouvelle_note
  WHERE date = p_date;

  RAISE NOTICE 'Note de température mise à jour pour le %', p_date;
END;
$$;

COMMENT ON PROCEDURE Modifier_Note_Temperature IS
  'Modifie uniquement la note d''une observation de température.';

-- ---------------------------------------------------------------------------
-- Procédure : Modifier_Observation_Temperature_Complete
-- Description : Modifier tous les attributs d'une observation de température
-- Paramètres : Date, nouvelle temp min, nouvelle temp max, nouvelle note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Modifier_Observation_Temperature_Complete(
  p_date Date_eco,
  p_nouvelle_temp_min Temperature DEFAULT NULL,
  p_nouvelle_temp_max Temperature DEFAULT NULL,
  p_nouvelle_note TEXT DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_temp_min_actuelle Temperature;
  v_temp_max_actuelle Temperature;
  v_note_actuelle TEXT;
BEGIN
  -- Vérifier que l'observation existe et récupérer les valeurs actuelles
  SELECT temp_min, temp_max, note
  INTO v_temp_min_actuelle, v_temp_max_actuelle, v_note_actuelle
  FROM ObsTemperature
  WHERE date = p_date;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation de température introuvable pour la date %', p_date;
  END IF;

  -- Utiliser les valeurs actuelles si NULL
  p_nouvelle_temp_min := COALESCE(p_nouvelle_temp_min, v_temp_min_actuelle);
  p_nouvelle_temp_max := COALESCE(p_nouvelle_temp_max, v_temp_max_actuelle);
  p_nouvelle_note := COALESCE(p_nouvelle_note, v_note_actuelle);

  -- Vérifier la cohérence min <= max
  IF p_nouvelle_temp_min IS NOT NULL AND p_nouvelle_temp_max IS NOT NULL
     AND p_nouvelle_temp_min > p_nouvelle_temp_max THEN
    RAISE EXCEPTION 'La température minimale (%) ne peut être supérieure à la température maximale (%)',
      p_nouvelle_temp_min, p_nouvelle_temp_max;
  END IF;

  -- Mettre à jour tous les attributs
  UPDATE ObsTemperature
  SET
    temp_min = p_nouvelle_temp_min,
    temp_max = p_nouvelle_temp_max,
    note = p_nouvelle_note
  WHERE date = p_date;

  RAISE NOTICE 'Observation de température mise à jour complètement pour le % : min %°C, max %°C, note modifiée',
    p_date, p_nouvelle_temp_min, p_nouvelle_temp_max;
END;
$$;

COMMENT ON PROCEDURE Modifier_Observation_Temperature_Complete IS
  'Modifie tous les attributs d''une observation de température en un seul appel (routine n+1). Les paramètres NULL conservent les valeurs actuelles.';

-- ===========================================================================
-- PARTIE 3 : INSERTION (Ajout)
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- Procédure : Inserer_Plant
-- Description : Ajouter un nouveau plant avec validation complète
-- Paramètres : ID, placette, parcelle, date, note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Inserer_Plant(
  p_id Plant_id,
  p_site Site_id,
  p_zone Zone_id,
  p_placette Placette_id,
  p_parcelle Parcelle,
  p_date Date_eco,
  p_note TEXT DEFAULT ''
)
LANGUAGE plpgsql AS
$$
BEGIN
  -- Vérifier que la placette existe
  IF NOT EXISTS (
    SELECT 1 FROM Placette_Base
    WHERE site = p_site
      AND zone = p_zone
      AND plac = p_placette
  ) THEN
    RAISE EXCEPTION 'Placette %.%:% inexistante', p_site, p_zone, p_placette;
  END IF;

  -- Insérer l'identité du plant
  INSERT INTO Plant (id, date_identification, note)
  VALUES (p_id, p_date, p_note);

  -- Insérer la localisation initiale
  INSERT INTO Localisation (plant_id, site, zone, placette, parcelle, date_debut, note)
  VALUES (p_id, p_site, p_zone, p_placette, p_parcelle, p_date, p_note);

  RAISE NOTICE 'Plant % ajouté avec succès (site %, zone %, placette %, parcelle %)',
    p_id, p_site, p_zone, p_placette, p_parcelle;
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Plant % existe déjà', p_id;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Inserer_Plant(Plant_id, Site_id, Zone_id, Placette_id, Parcelle, Date_eco, TEXT) IS
  'Ajoute un nouveau plant avec validation complète. Vérifie que la placette existe et crée automatiquement la localisation initiale.';

-- ---------------------------------------------------------------------------
-- Procédure : Inserer_Observation_Dimension
-- Description : Ajouter une observation de dimension
-- Paramètres : ID plant, date, longueur, largeur, note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Inserer_Observation_Dimension(
  p_plant_id Plant_id,
  p_date Date_eco,
  p_longueur Dim_mm,
  p_largeur Dim_mm,
  p_note TEXT DEFAULT ''
)
LANGUAGE plpgsql AS
$$
BEGIN
  -- Vérifier que le plant existe
  IF NOT EXISTS (SELECT 1 FROM Plant WHERE id = p_plant_id) THEN
    RAISE EXCEPTION 'Plant % inexistant', p_plant_id;
  END IF;

  -- Insérer l'observation
  INSERT INTO ObsDimension (id, date, longueur, largeur, note)
  VALUES (p_plant_id, p_date, p_longueur, p_largeur, p_note);

  RAISE NOTICE 'Observation de dimension ajoutée pour plant % (date %)',
    p_plant_id, p_date;
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Observation déjà existante pour plant % à la date %',
      p_plant_id, p_date;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Inserer_Observation_Dimension(Plant_id, Date_eco, Dim_mm, Dim_mm, TEXT) IS
  'Ajoute une observation de dimension pour un plant. Vérifie que le plant existe avant l''insertion.';

-- ---------------------------------------------------------------------------
-- Procédure : Inserer_Observation_Floraison
-- Description : Enregistrer la première floraison d'un plant
-- Paramètres : ID plant, date, note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Inserer_Observation_Floraison(
  p_plant_id Plant_id,
  p_date Date_eco,
  p_note TEXT DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
BEGIN
  -- Vérifier que le plant existe
  IF NOT EXISTS (SELECT 1 FROM Plant WHERE id = p_plant_id) THEN
    RAISE EXCEPTION 'Plant % inexistant', p_plant_id;
  END IF;

  -- Insérer l'observation
  INSERT INTO ObsFloraison (id, date, note)
  VALUES (p_plant_id, p_date, p_note);

  RAISE NOTICE 'Première floraison enregistrée pour plant % (date %)',
    p_plant_id, p_date;
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Floraison déjà enregistrée pour plant %', p_plant_id;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Inserer_Observation_Floraison(Plant_id, Date_eco, TEXT) IS
  'Enregistre la première floraison d''un plant. Vérifie que le plant existe avant l''insertion.';

-- ---------------------------------------------------------------------------
-- Procédure : Inserer_Observation_Etat
-- Description : Ajouter une observation d'état
-- Paramètres : ID plant, date, état, note
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Inserer_Observation_Etat(
  p_plant_id Plant_id,
  p_date Date_eco,
  p_etat Etat_id,
  p_note TEXT DEFAULT ''
)
LANGUAGE plpgsql AS
$$
BEGIN
  -- Vérifier que le plant existe
  IF NOT EXISTS (SELECT 1 FROM Plant WHERE id = p_plant_id) THEN
    RAISE EXCEPTION 'Plant % inexistant', p_plant_id;
  END IF;

  -- Vérifier que l'état existe
  IF NOT EXISTS (SELECT 1 FROM Etat WHERE etat = p_etat) THEN
    RAISE EXCEPTION 'État % inconnu', p_etat;
  END IF;

  -- Insérer l'observation
  INSERT INTO ObsEtat (id, date, etat, note)
  VALUES (p_plant_id, p_date, p_etat, p_note);

  RAISE NOTICE 'Observation d''état ajoutée pour plant % (date %)',
    p_plant_id, p_date;
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Observation d''état déjà existante pour plant % à la date %',
      p_plant_id, p_date;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Inserer_Observation_Etat(Plant_id, Date_eco, Etat_id, TEXT) IS
  'Ajoute une observation d''état pour un plant. Vérifie que le plant et l''état existent avant l''insertion.';

-- ---------------------------------------------------------------------------
-- Procédure : Inserer_Observation_Meteo
-- Description : Enregistrer les conditions météo d'une journée
-- Paramètres : Date et toutes les mesures météorologiques
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Inserer_Observation_Meteo(
  p_date Date_eco,
  p_temp_min Temperature DEFAULT NULL,
  p_temp_max Temperature DEFAULT NULL,
  p_hum_min Humidite DEFAULT NULL,
  p_hum_max Humidite DEFAULT NULL,
  p_vent_min Vitesse DEFAULT NULL,
  p_vent_max Vitesse DEFAULT NULL,
  p_pres_min Pression DEFAULT NULL,
  p_pres_max Pression DEFAULT NULL,
  p_note TEXT DEFAULT NULL
)
LANGUAGE plpgsql AS
$$
BEGIN
  -- Insérer dans ObsTemperature
  INSERT INTO ObsTemperature (date, temp_min, temp_max, note)
  VALUES (p_date, p_temp_min, p_temp_max, p_note)
  ON CONFLICT (date) DO NOTHING;

  -- Insérer dans ObsHumidite
  INSERT INTO ObsHumidite (date, hum_min, hum_max)
  VALUES (p_date, p_hum_min, p_hum_max)
  ON CONFLICT (date) DO NOTHING;

  -- Insérer dans ObsVents
  INSERT INTO ObsVents (date, vent_min, vent_max)
  VALUES (p_date, p_vent_min, p_vent_max)
  ON CONFLICT (date) DO NOTHING;

  -- Insérer dans ObsPression
  INSERT INTO ObsPression (date, pres_min, pres_max)
  VALUES (p_date, p_pres_min, p_pres_max)
  ON CONFLICT (date) DO NOTHING;

  RAISE NOTICE 'Observation météo enregistrée pour le %', p_date;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Inserer_Observation_Meteo(Date_eco, Temperature, Temperature, Humidite, Humidite, Vitesse, Vitesse, Pression, Pression, TEXT) IS
  'Enregistre les conditions météo d''une journée. Insère dans toutes les tables météorologiques (température, humidité, vents, pression).';

-- ===========================================================================
-- PARTIE 4 : RETRAIT (Suppression)
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- Procédure : Supprimer_Observation_Dimension
-- Description : Supprimer une observation de dimension erronée
-- Paramètres : ID plant, date
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Supprimer_Observation_Dimension(
  p_plant_id Plant_id,
  p_date Date_eco
)
LANGUAGE plpgsql AS
$$
BEGIN
  DELETE FROM ObsDimension
  WHERE id = p_plant_id AND date = p_date;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation de dimension introuvable pour plant % à la date %',
      p_plant_id, p_date;
  END IF;

  RAISE NOTICE 'Observation de dimension supprimée pour plant % (date %)',
    p_plant_id, p_date;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Supprimer_Observation_Dimension(Plant_id, Date_eco) IS
  'Supprime une observation de dimension erronée. Vérifie que l''observation existe avant la suppression.';

-- ---------------------------------------------------------------------------
-- Procédure : Supprimer_Observation_Etat
-- Description : Supprimer une observation d'état erronée
-- Paramètres : ID plant, date
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Supprimer_Observation_Etat(
  p_plant_id Plant_id,
  p_date Date_eco
)
LANGUAGE plpgsql AS
$$
BEGIN
  DELETE FROM ObsEtat
  WHERE id = p_plant_id AND date = p_date;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation d''état introuvable pour plant % à la date %',
      p_plant_id, p_date;
  END IF;

  RAISE NOTICE 'Observation d''état supprimée pour plant % (date %)',
    p_plant_id, p_date;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Supprimer_Observation_Etat(Plant_id, Date_eco) IS
  'Supprime une observation d''état erronée. Vérifie que l''observation existe avant la suppression.';

-- ---------------------------------------------------------------------------
-- Procédure : Supprimer_Observation_Floraison
-- Description : Supprimer l'observation de floraison d'un plant
-- Paramètres : ID plant
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Supprimer_Observation_Floraison(
  p_plant_id Plant_id
)
LANGUAGE plpgsql AS
$$
BEGIN
  DELETE FROM ObsFloraison
  WHERE id = p_plant_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation de floraison introuvable pour plant %', p_plant_id;
  END IF;

  RAISE NOTICE 'Observation de floraison supprimée pour plant %', p_plant_id;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Supprimer_Observation_Floraison(Plant_id) IS
  'Supprime l''observation de floraison d''un plant. Vérifie que l''observation existe avant la suppression.';

-- ---------------------------------------------------------------------------
-- Procédure : Supprimer_Plant
-- Description : Supprimer un plant et toutes ses observations (CASCADE)
-- Paramètres : ID plant, confirmation
-- Note : Suppression en cascade de toutes les observations liées
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Supprimer_Plant(
  p_plant_id Plant_id,
  p_confirmer BOOLEAN DEFAULT FALSE
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_nb_dimensions INTEGER;
  v_nb_etats INTEGER;
  v_floraison BOOLEAN;
BEGIN
  -- Vérifier que le plant existe
  IF NOT EXISTS (SELECT 1 FROM Plant WHERE id = p_plant_id) THEN
    RAISE EXCEPTION 'Plant % inexistant', p_plant_id;
  END IF;

  -- Compter les observations liées
  SELECT COUNT(*) INTO v_nb_dimensions FROM ObsDimension WHERE id = p_plant_id;
  SELECT COUNT(*) INTO v_nb_etats FROM ObsEtat WHERE id = p_plant_id;
  SELECT EXISTS(SELECT 1 FROM ObsFloraison WHERE id = p_plant_id) INTO v_floraison;

  -- Avertissement si observations existantes
  IF (v_nb_dimensions > 0 OR v_nb_etats > 0 OR v_floraison) AND NOT p_confirmer THEN
    RAISE EXCEPTION 'Plant % possède des observations (% dimensions, % états, floraison: %). '
      'Utilisez p_confirmer := TRUE pour confirmer la suppression en cascade.',
      p_plant_id, v_nb_dimensions, v_nb_etats, v_floraison;
  END IF;

  -- Suppression en cascade (grâce aux FK ON DELETE CASCADE)
  DELETE FROM Plant WHERE id = p_plant_id;

  RAISE NOTICE 'Plant % et toutes ses observations supprimés (% dimensions, % états, floraison: %)',
    p_plant_id, v_nb_dimensions, v_nb_etats, v_floraison;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Supprimer_Plant(Plant_id, BOOLEAN) IS
  'Supprime un plant et toutes ses observations (CASCADE). Requiert une confirmation explicite si le plant possède des observations.';

-- ---------------------------------------------------------------------------
-- Procédure : Supprimer_Precipitation
-- Description : Supprimer une observation de précipitation (date + code)
-- Paramètres : Date, code de précipitation
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Supprimer_Precipitation(
  p_date Date_eco,
  p_prec_nat Code_P
)
LANGUAGE plpgsql AS
$$
BEGIN
  DELETE FROM ObsPrecipitations
  WHERE date = p_date
    AND prec_nat = p_prec_nat;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Observation de précipitations introuvable pour la date % et le code %',
      p_date, p_prec_nat;
  END IF;

  RAISE NOTICE 'Observation de précipitations supprimée (date %, code %)',
    p_date, p_prec_nat;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Supprimer_Precipitation(Date_eco, Code_P) IS
  'Supprime une observation de précipitation (date + code). Vérifie que l''observation existe avant la suppression.';

-- ---------------------------------------------------------------------------
-- Procédure : Supprimer_Observations_Meteo_Jour
-- Description : Supprimer toutes les observations météo d'une journée
-- Paramètres : Date
-- ---------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE "Herbivorie_EMIR_Ecriture".Supprimer_Observations_Meteo_Jour(
  p_date Date_eco
)
LANGUAGE plpgsql AS
$$
BEGIN
  DELETE FROM ObsTemperature WHERE date = p_date;
  DELETE FROM ObsHumidite WHERE date = p_date;
  DELETE FROM ObsVents WHERE date = p_date;
  DELETE FROM ObsPression WHERE date = p_date;
  DELETE FROM ObsPrecipitations WHERE date = p_date;

  RAISE NOTICE 'Toutes les observations météo du % supprimées', p_date;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_EMIR_Ecriture".Supprimer_Observations_Meteo_Jour(Date_eco) IS
  'Supprime toutes les observations météo d''une journée (température, humidité, vents, pression, précipitations).';

/*
-- =========================================================================== Z
////
.Contributeurs
* (DAL) diane.auberson-lavoie@usherbrooke.ca
* (LL01) luc.lavoie@usherbrooke.ca

.TODO 2025-05-07 LL01. La fusion de Herbivorie.def et Herbivorie.cred était-elle justifiée ?
* Revoir les différents modèles de modularisation.
* Évaluer l'impact pédagogique.

.Tâches projetées
* 2022-01-23 LL01. Compléter le schéma
  - Décomposer et temporaliser les observations relatives aux placettes
    (obstruction latérale, couverture au sol, espèces dominantes, etc.).
* 2017-09-19 LL01. Compléter le schéma
  - Compléter les contraintes, en particulier :
    *** la date d’observation d’un plan ne peut être antérieure à son identification ;
    *** la date d’identification d’un plant ne peut être antérieure à celui de sa placette ;
    *** les obstructions latérales observées d’une placette doivent être cohérentes ;
    *** les couvertures au sol observées d’une placette doivent être cohérentes.
* 2017-09-18 LL01. Renommer plus rigoureusement les concepts utilisés par le schéma
  - Plusieurs identificateurs sont inappropriés en regard des concepts véhiculés.
  - Certaines abréviations prêtent à confusion.
  - La constitution d’un dictionnaire de données et l’utilisation d’une terminologie
    rigoureuse sont fortement recommandées.
  - Entre autres exemples : obs -> obstruction latérale, taux -> pourcentage,
    arb -> variété d'arbres, peuplement, plac, etc.
  -- AMÉLIORATION TERMINOLOGIQUE : Ajout d'un dictionnaire de données pour clarifier les abréviations
  -- obs_F1/F2 -> obstruction latérale feuillue à 1m/2m
  -- obs_C1/C2 -> obstruction latérale coniférienne à 1m/2m
  -- obs_T1/T2 -> obstruction latérale totale à 1m/2m
  -- arb_P1/P2/P3 -> arbre dominant de rang 1/2/3
  -- plac -> placette d'observation

.Tâches réalisées
* 2025-02-03 LL01. Fusion des fichiers Herbivorie_def et Herbivorie_cre.
  - Pour mettre en évidence commentaire initial et simplifier la création.
* 2025-01-26 LL01. Adaptation au standard de programmation de CoFELI.
  - Mise en forme des commentaires externes en AsciiDoc.
* 2022-01-23 LL01. Épurer le schéma.
  - Déplacer les commentaires généraux dans Herbivorie_def.
  - Déplacer le carnet dans Herbi-ELT_def.
  - Remplacer les textes statiques (CHAR) par des textes dynamiques (TEXT).
  - Adapter les contraintes en conséquence.
  - Compléter certains prédicats.
  - Enrichir certains commentaires.
  - Capitaliser les types prédéfinis.
  - Corriger diverses coquilles.
* 2017-09-20 LL01. Compléter le schéma.
  - Décomposer Placette afin de permettre l’annulabilité de certaines colonnes.
  - Ne mettre que des attributs TEXT dans Carnet et parfaire les validations.
  - Introduire la table Arbre et les clés référentielles appropriées.
* 2017-09-17 LL01. Création
  - Création du schéma de base.
  - Validation minimale du carnet d’observations (voir test0).
  - Importation des observations intègres (voir ini).

.Références
* [EPP] {CoFELI}/Exemple/Herbivorie/pub/Herbivorie_EPP.pdf
* [SML] {CoFELI}/Exemple/Herbivorie/pub/Herbivorie_SML.pdf
////

.Adresse, droits d’auteur et copyright
  Groupe Metis
  Département d’informatique
  Faculté des sciences
  Université de Sherbrooke
  Sherbrooke (Québec)  J1K 2R1
  Canada
  http://info.usherbrooke.ca/llavoie/
  [CC-BY-NC-4.0 (http://creativecommons.org/licenses/by-nc/4.0)]

-- -----------------------------------------------------------------------------
-- fin de {CoFELI}/Exemple/Herbivorie/src/Herbivorie_cre.sql
-- =========================================================================== Z
*/
