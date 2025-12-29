-- SCHÉMA DE STAGING (CORRECTION C01 - Commentaires généraux J1)
-- ===========================================================================
-- Séparation des tables d'alimentation (staging) et des tables de production
-- Référence : Commentaire C02 du professeur
-- 
-- JUSTIFICATION :
-- - Les tables de staging sont dépourvues de contraintes pour permettre un
--   chargement complet des données brutes (y compris les données erronées)
-- - Les tables de production sont contraintes au plus juste pour garantir
--   la cohérence, la validité et l'efficacité du modèle
-- - Cette séparation facilite la maintenance, le débogage et l'évolutivité
-- ===========================================================================

DROP SCHEMA IF EXISTS "Herbivorie_Staging" CASCADE;
CREATE SCHEMA "Herbivorie_Staging";
SET search_path TO "Herbivorie", "Herbivorie_Staging";

--
-- Système ELT Placette (Extension Phase 2)
-- Tables et procédures pour l'alimentation des données de placettes
--

CREATE TABLE "Herbivorie_Staging".CarnetPlacette
-- Carnet de terrain contenant les données brutes des placettes
(
  site        text,   -- identifiant du site
  zone        text,   -- identifiant de la zone au sein du site
  plac        text,   -- identifiant de la placette
  peuplement  text,   -- type de peuplement
  obs_F1      text,   -- obstruction feuillue 1m
  obs_F2      text,   -- obstruction feuillue 2m
  obs_C1      text,   -- obstruction coniférienne 1m
  obs_C2      text,   -- obstruction coniférienne 2m
  obs_T1      text,   -- obstruction totale 1m
  obs_T2      text,   -- obstruction totale 2m
  graminees   text,   -- taux graminées
  mousses     text,   -- taux mousses
  fougeres    text,   -- taux fougères
  arb_P1      text,   -- arbre dominant rang 1
  arb_P2      text,   -- arbre dominant rang 2
  arb_P3      text,   -- arbre dominant rang 3
  date        text,   -- date de caractérisation
  note        text    -- notes supplémentaires
);

COMMENT ON TABLE "Herbivorie_Staging".CarnetPlacette IS
  'Carnet de terrain contenant les données brutes des placettes. Table de staging utilisée pour valider les données avant leur insertion dans le modèle de données via Placette_ELT().';

-- Fonctions de validation pour Placette
CREATE OR REPLACE FUNCTION Placette_id_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select argument similar to '[A-Z][0-9]';
$$;

COMMENT ON FUNCTION Placette_id_verif(text) IS
  'Vérifie qu''un identifiant de placette est valide (format attendu : une lettre majuscule suivie d''un chiffre, ex: A1, B2).';

CREATE OR REPLACE FUNCTION Placette_id_conv (argument text)
RETURNS Placette_id
LANGUAGE sql AS
$$
select CAST (argument AS Placette_id);
$$;

COMMENT ON FUNCTION Placette_id_conv(text) IS
  'Convertit une chaîne de caractères en type Placette_id.';

CREATE OR REPLACE FUNCTION Site_id_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select argument similar to '[A-Z0-9_]{2,15}';
$$;

COMMENT ON FUNCTION Site_id_verif(text) IS
  'Vérifie qu''un identifiant de site est valide (2 à 15 caractères alphanumériques ou underscore).';

CREATE OR REPLACE FUNCTION Site_id_conv (argument text)
RETURNS Site_id
LANGUAGE sql AS
$$
select CAST (argument AS Site_id);
$$;

COMMENT ON FUNCTION Site_id_conv(text) IS
  'Convertit une chaîne de caractères en type Site_id.';

CREATE OR REPLACE FUNCTION Zone_id_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select argument similar to '[A-Z0-9_]{2,15}';
$$;

COMMENT ON FUNCTION Zone_id_verif(text) IS
  'Vérifie qu''un identifiant de zone est valide (2 à 15 caractères alphanumériques ou underscore).';

CREATE OR REPLACE FUNCTION Zone_id_conv (argument text)
RETURNS Zone_id
LANGUAGE sql AS
$$
select CAST (argument AS Zone_id);
$$;

COMMENT ON FUNCTION Zone_id_conv(text) IS
  'Convertit une chaîne de caractères en type Zone_id.';

CREATE OR REPLACE FUNCTION Peuplement_id_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select argument similar to '[A-Z]{4}'
  AND EXISTS (SELECT 1 FROM Peuplement WHERE peuplement = argument);
$$;

COMMENT ON FUNCTION Peuplement_id_verif(text) IS
  'Vérifie qu''un identifiant de peuplement est valide (4 lettres majuscules) et existe dans la table Peuplement.';

CREATE OR REPLACE FUNCTION Arbre_id_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select char_length(argument) between 1 and 20
  AND EXISTS (SELECT 1 FROM Arbre WHERE arbre = argument);
$$;

COMMENT ON FUNCTION Arbre_id_verif(text) IS
  'Vérifie qu''un identifiant d''arbre est valide (1 à 20 caractères) et existe dans la table Arbre.';

CREATE OR REPLACE FUNCTION Taux_id_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select argument similar to '[A-Z]{1}'
  AND EXISTS (SELECT 1 FROM Taux_Max WHERE tCat = argument);
$$;

COMMENT ON FUNCTION Taux_id_verif(text) IS
  'Vérifie qu''un taux est valide (1 lettre majuscule) et existe dans la table Taux_Max.';

-- Procédure ELT pour Placette
CREATE OR REPLACE PROCEDURE Placette_ELT ()
LANGUAGE plpgsql AS
$$
BEGIN
  -- S'assurer que le search_path inclut Herbivorie pour trouver les fonctions de validation
  SET LOCAL search_path TO "Herbivorie", "Herbivorie_Staging";
  -- Enregistrer/mettre à jour les sites déclarés dans le carnet
  WITH src AS (
    SELECT
      COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD') AS site_code,
      COALESCE(Site_id_verif(COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD')), false) AS ok_site
    FROM "Herbivorie_Staging".CarnetPlacette cp
  )
  INSERT INTO "Herbivorie".Site (site, nom, description)
  SELECT DISTINCT
    Site_id_conv(site_code) AS site,
    site_code               AS nom,
    'Site créé automatiquement via Placette_ELT' AS description
  FROM src
  WHERE ok_site
  ON CONFLICT (site) DO NOTHING;

  -- Enregistrer/mettre à jour les zones déclarées dans le carnet
  WITH src AS (
    SELECT
      COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD') AS site_code,
      COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')   AS zone_code,
      COALESCE(Site_id_verif(COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD')), false) AS ok_site,
      COALESCE(Zone_id_verif(COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')), false)   AS ok_zone
    FROM "Herbivorie_Staging".CarnetPlacette cp
  )
  INSERT INTO "Herbivorie".Zone (site, zone, nom, description)
  SELECT DISTINCT
    Site_id_conv(site_code) AS site,
    Zone_id_conv(zone_code) AS zone,
    zone_code               AS nom,
    'Zone créée automatiquement via Placette_ELT' AS description
  FROM src
  WHERE ok_site AND ok_zone
  ON CONFLICT (site, zone) DO NOTHING;

  -- Insertion dans Placette_Base (données valides uniquement)
  WITH src AS (
    SELECT
      cp.*,
      to_jsonb(cp) AS ligne_raw,
      COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD') AS site_code,
      COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')   AS zone_code,
      COALESCE(Site_id_verif(COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD')), false) AS ok_site,
      COALESCE(Zone_id_verif(COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')), false)   AS ok_zone,
      COALESCE(Placette_id_verif(cp.plac), false)      AS ok_placette,
      COALESCE(Peuplement_id_verif(cp.peuplement), false) AS ok_peuplement,
      COALESCE("Herbivorie".Date_eco_verif(cp.date), false)         AS ok_date
    FROM "Herbivorie_Staging".CarnetPlacette cp
  )
  INSERT INTO "Herbivorie".Placette_Base (site, zone, plac, peuplement, date)
  SELECT
    Site_id_conv(site_code)   AS site,
    Zone_id_conv(zone_code)   AS zone,
    Placette_id_conv(plac)    AS plac,
    peuplement,
    "Herbivorie".Date_eco_conv(date)    AS date
  FROM src
  WHERE ok_site AND ok_zone AND ok_placette AND ok_peuplement AND ok_date
  ON CONFLICT (site, zone, plac) DO NOTHING;

  -- Journalisation des rejets Placette_Base
  WITH src AS (
    SELECT
      cp.*,
      to_jsonb(cp) AS ligne_raw,
      COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD') AS site_code,
      COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')   AS zone_code,
      COALESCE(Site_id_verif(COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD')), false) AS ok_site,
      COALESCE(Zone_id_verif(COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')), false)   AS ok_zone,
      COALESCE(Placette_id_verif(cp.plac), false)      AS ok_placette,
      COALESCE(Peuplement_id_verif(cp.peuplement), false) AS ok_peuplement,
      COALESCE("Herbivorie".Date_eco_verif(cp.date), false)         AS ok_date
    FROM "Herbivorie_Staging".CarnetPlacette cp
  )
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'PLACETTE_BASE',
    COALESCE(
      concat_ws(' ; ',
        CASE WHEN NOT ok_site THEN 'Identifiant de site invalide (3-15 caractères alphanumériques/_)' END,
        CASE WHEN NOT ok_zone THEN 'Identifiant de zone invalide (2-15 caractères alphanumériques/_)' END,
        CASE WHEN NOT ok_placette THEN 'Identifiant placette invalide (format attendu A0)' END,
        CASE WHEN NOT ok_peuplement THEN 'Peuplement inconnu ou non conforme à Peuplement_id' END,
        CASE WHEN NOT ok_date THEN 'Date écologique invalide (format AAAA-MM-JJ, 2016-2030)' END
      ),
      'Rejet sans motif identifié'
    ) AS motif,
    'Placette_ELT - Placette_Base',
    ligne_raw
  FROM src
  WHERE NOT (ok_site AND ok_zone AND ok_placette AND ok_peuplement AND ok_date);

  -- Insertion dans Placette_Obstructions (nécessite base valide + taux valides)
  WITH src AS (
    SELECT
      cp.*,
      to_jsonb(cp) AS ligne_raw,
      COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD') AS site_code,
      COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')   AS zone_code,
      COALESCE(Site_id_verif(COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD')), false) AS ok_site,
      COALESCE(Zone_id_verif(COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')), false)   AS ok_zone,
      COALESCE(Placette_id_verif(cp.plac), false)      AS ok_placette,
      COALESCE(Peuplement_id_verif(cp.peuplement), false) AS ok_peuplement,
      COALESCE("Herbivorie".Date_eco_verif(cp.date), false)         AS ok_date,
      COALESCE(Taux_id_verif(cp.obs_F1), false)        AS ok_obs_f1,
      COALESCE(Taux_id_verif(cp.obs_F2), false)        AS ok_obs_f2,
      COALESCE(Taux_id_verif(cp.obs_C1), false)        AS ok_obs_c1,
      COALESCE(Taux_id_verif(cp.obs_C2), false)        AS ok_obs_c2,
      COALESCE(Taux_id_verif(cp.obs_T1), false)        AS ok_obs_t1,
      COALESCE(Taux_id_verif(cp.obs_T2), false)        AS ok_obs_t2
    FROM "Herbivorie_Staging".CarnetPlacette cp
  ),
  enriched AS (
    SELECT *,
      (ok_site AND ok_zone AND ok_placette AND ok_peuplement AND ok_date) AS ok_base
    FROM src
  )
  INSERT INTO "Herbivorie".Placette_Obstructions (site, zone, plac, obs_F1, obs_F2, obs_C1, obs_C2, obs_T1, obs_T2)
  SELECT
    Site_id_conv(site_code) AS site,
    Zone_id_conv(zone_code) AS zone,
    Placette_id_conv(plac) AS plac,
    obs_F1, obs_F2, obs_C1, obs_C2, obs_T1, obs_T2
  FROM enriched
  WHERE ok_base
    AND ok_obs_f1 AND ok_obs_f2 AND ok_obs_c1
    AND ok_obs_c2 AND ok_obs_t1 AND ok_obs_t2
  ON CONFLICT (site, zone, plac) DO NOTHING;

  -- Journalisation des rejets Placette_Obstructions
  WITH src AS (
    SELECT
      cp.*,
      to_jsonb(cp) AS ligne_raw,
      COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD') AS site_code,
      COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')   AS zone_code,
      COALESCE(Site_id_verif(COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD')), false) AS ok_site,
      COALESCE(Zone_id_verif(COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')), false)   AS ok_zone,
      COALESCE(Placette_id_verif(cp.plac), false)      AS ok_placette,
      COALESCE(Peuplement_id_verif(cp.peuplement), false) AS ok_peuplement,
      COALESCE("Herbivorie".Date_eco_verif(cp.date), false)         AS ok_date,
      COALESCE(Taux_id_verif(cp.obs_F1), false)        AS ok_obs_f1,
      COALESCE(Taux_id_verif(cp.obs_F2), false)        AS ok_obs_f2,
      COALESCE(Taux_id_verif(cp.obs_C1), false)        AS ok_obs_c1,
      COALESCE(Taux_id_verif(cp.obs_C2), false)        AS ok_obs_c2,
      COALESCE(Taux_id_verif(cp.obs_T1), false)        AS ok_obs_t1,
      COALESCE(Taux_id_verif(cp.obs_T2), false)        AS ok_obs_t2
    FROM "Herbivorie_Staging".CarnetPlacette cp
  ),
  enriched AS (
    SELECT *,
      (ok_site AND ok_zone AND ok_placette AND ok_peuplement AND ok_date) AS ok_base
    FROM src
  )
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'PLACETTE_OBSTRUCTIONS',
    COALESCE(
      concat_ws(' ; ',
        CASE WHEN NOT ok_site THEN 'Identifiant de site invalide' END,
        CASE WHEN NOT ok_zone THEN 'Identifiant de zone invalide' END,
        CASE WHEN NOT ok_obs_f1 THEN 'Taux obs_F1 invalide' END,
        CASE WHEN NOT ok_obs_f2 THEN 'Taux obs_F2 invalide' END,
        CASE WHEN NOT ok_obs_c1 THEN 'Taux obs_C1 invalide' END,
        CASE WHEN NOT ok_obs_c2 THEN 'Taux obs_C2 invalide' END,
        CASE WHEN NOT ok_obs_t1 THEN 'Taux obs_T1 invalide' END,
        CASE WHEN NOT ok_obs_t2 THEN 'Taux obs_T2 invalide' END
      ),
      'Rejet sans motif identifié'
    ) AS motif,
    'Placette_ELT - Placette_Obstructions',
    ligne_raw
  FROM enriched
  WHERE ok_base
    AND NOT (ok_obs_f1 AND ok_obs_f2 AND ok_obs_c1 AND ok_obs_c2 AND ok_obs_t1 AND ok_obs_t2);

  -- Insertion dans Placette_Couverture
  WITH src AS (
    SELECT
      cp.*,
      to_jsonb(cp) AS ligne_raw,
      COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD') AS site_code,
      COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')   AS zone_code,
      COALESCE(Site_id_verif(COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD')), false) AS ok_site,
      COALESCE(Zone_id_verif(COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')), false)   AS ok_zone,
      COALESCE(Placette_id_verif(cp.plac), false)      AS ok_placette,
      COALESCE(Peuplement_id_verif(cp.peuplement), false) AS ok_peuplement,
      COALESCE("Herbivorie".Date_eco_verif(cp.date), false)         AS ok_date,
      COALESCE(Taux_id_verif(cp.graminees), false)     AS ok_graminees,
      COALESCE(Taux_id_verif(cp.mousses), false)       AS ok_mousses,
      COALESCE(Taux_id_verif(cp.fougeres), false)      AS ok_fougeres
    FROM "Herbivorie_Staging".CarnetPlacette cp
  ),
  enriched AS (
    SELECT *,
      (ok_site AND ok_zone AND ok_placette AND ok_peuplement AND ok_date) AS ok_base
    FROM src
  )
  INSERT INTO "Herbivorie".Placette_Couverture (site, zone, plac, graminees, mousses, fougeres)
  SELECT
    Site_id_conv(site_code) AS site,
    Zone_id_conv(zone_code) AS zone,
    Placette_id_conv(plac) AS plac,
    graminees, mousses, fougeres
  FROM enriched
  WHERE ok_base AND ok_graminees AND ok_mousses AND ok_fougeres
  ON CONFLICT (site, zone, plac) DO NOTHING;

  -- Journalisation des rejets Placette_Couverture
  WITH src AS (
    SELECT
      cp.*,
      to_jsonb(cp) AS ligne_raw,
      COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD') AS site_code,
      COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')   AS zone_code,
      COALESCE(Site_id_verif(COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD')), false) AS ok_site,
      COALESCE(Zone_id_verif(COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')), false)   AS ok_zone,
      COALESCE(Placette_id_verif(cp.plac), false)      AS ok_placette,
      COALESCE(Peuplement_id_verif(cp.peuplement), false) AS ok_peuplement,
      COALESCE("Herbivorie".Date_eco_verif(cp.date), false)         AS ok_date,
      COALESCE(Taux_id_verif(cp.graminees), false)     AS ok_graminees,
      COALESCE(Taux_id_verif(cp.mousses), false)       AS ok_mousses,
      COALESCE(Taux_id_verif(cp.fougeres), false)      AS ok_fougeres
    FROM "Herbivorie_Staging".CarnetPlacette cp
  ),
  enriched AS (
    SELECT *,
      (ok_site AND ok_zone AND ok_placette AND ok_peuplement AND ok_date) AS ok_base
    FROM src
  )
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'PLACETTE_COUVERTURE',
    COALESCE(
      concat_ws(' ; ',
        CASE WHEN NOT ok_site THEN 'Identifiant de site invalide' END,
        CASE WHEN NOT ok_zone THEN 'Identifiant de zone invalide' END,
        CASE WHEN NOT ok_graminees THEN 'Taux graminées invalide' END,
        CASE WHEN NOT ok_mousses THEN 'Taux mousses invalide' END,
        CASE WHEN NOT ok_fougeres THEN 'Taux fougères invalide' END
      ),
      'Rejet sans motif identifié'
    ) AS motif,
    'Placette_ELT - Placette_Couverture',
    ligne_raw
  FROM enriched
  WHERE ok_base AND NOT (ok_graminees AND ok_mousses AND ok_fougeres);

  -- Insertion dans Placette_Arbres
  WITH src AS (
    SELECT
      cp.*,
      to_jsonb(cp) AS ligne_raw,
      COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD') AS site_code,
      COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')   AS zone_code,
      COALESCE(Site_id_verif(COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD')), false) AS ok_site,
      COALESCE(Zone_id_verif(COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')), false)   AS ok_zone,
      COALESCE(Placette_id_verif(cp.plac), false)      AS ok_placette,
      COALESCE(Peuplement_id_verif(cp.peuplement), false) AS ok_peuplement,
      COALESCE("Herbivorie".Date_eco_verif(cp.date), false)         AS ok_date,
      COALESCE(Arbre_id_verif(cp.arb_P1), false)       AS ok_arb_p1,
      COALESCE(Arbre_id_verif(cp.arb_P2), false)       AS ok_arb_p2,
      COALESCE(Arbre_id_verif(cp.arb_P3), false)       AS ok_arb_p3
    FROM "Herbivorie_Staging".CarnetPlacette cp
  ),
  enriched AS (
    SELECT *,
      (ok_site AND ok_zone AND ok_placette AND ok_peuplement AND ok_date) AS ok_base
    FROM src
  )
  INSERT INTO "Herbivorie".Placette_Arbres (site, zone, plac, arb_P1, arb_P2, arb_P3)
  SELECT
    Site_id_conv(site_code) AS site,
    Zone_id_conv(zone_code) AS zone,
    Placette_id_conv(plac) AS plac,
    arb_P1, arb_P2, arb_P3
  FROM enriched
  WHERE ok_base AND ok_arb_p1 AND ok_arb_p2 AND ok_arb_p3
  ON CONFLICT (site, zone, plac) DO NOTHING;

  -- Journalisation des rejets Placette_Arbres
  WITH src AS (
    SELECT
      cp.*,
      to_jsonb(cp) AS ligne_raw,
      COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD') AS site_code,
      COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')   AS zone_code,
      COALESCE(Site_id_verif(COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD')), false) AS ok_site,
      COALESCE(Zone_id_verif(COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')), false)   AS ok_zone,
      COALESCE(Placette_id_verif(cp.plac), false)      AS ok_placette,
      COALESCE(Peuplement_id_verif(cp.peuplement), false) AS ok_peuplement,
      COALESCE("Herbivorie".Date_eco_verif(cp.date), false)         AS ok_date,
      COALESCE(Arbre_id_verif(cp.arb_P1), false)       AS ok_arb_p1,
      COALESCE(Arbre_id_verif(cp.arb_P2), false)       AS ok_arb_p2,
      COALESCE(Arbre_id_verif(cp.arb_P3), false)       AS ok_arb_p3
    FROM "Herbivorie_Staging".CarnetPlacette cp
  ),
  enriched AS (
    SELECT *,
      (ok_site AND ok_zone AND ok_placette AND ok_peuplement AND ok_date) AS ok_base
    FROM src
  )
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'PLACETTE_ARBRES',
    COALESCE(
      concat_ws(' ; ',
        CASE WHEN NOT ok_site THEN 'Identifiant de site invalide' END,
        CASE WHEN NOT ok_zone THEN 'Identifiant de zone invalide' END,
        CASE WHEN NOT ok_arb_p1 THEN 'Arbre dominant P1 invalide' END,
        CASE WHEN NOT ok_arb_p2 THEN 'Arbre dominant P2 invalide' END,
        CASE WHEN NOT ok_arb_p3 THEN 'Arbre dominant P3 invalide' END
      ),
      'Rejet sans motif identifié'
    ) AS motif,
    'Placette_ELT - Placette_Arbres',
    ligne_raw
  FROM enriched
  WHERE ok_base AND NOT (ok_arb_p1 AND ok_arb_p2 AND ok_arb_p3);

  RAISE NOTICE 'Alimentation des placettes effectuée depuis Herbivorie_Staging.CarnetPlacette (avec traçabilité des rejets).';
END;
$$;

COMMENT ON PROCEDURE Placette_ELT() IS
  'Procédure ELT pour l''alimentation des données de placettes depuis CarnetPlacette. Valide, convertit et insère les données dans les tables de production (Placette_Base, Placette_Obstructions, Placette_Couverture, Placette_Arbres). Crée automatiquement les sites et zones manquants. Enregistre les rejets dans la table Rejets.';

--
-- Système ELT Plant (Extension Phase 2)
-- Tables et procédures pour l'alimentation des données de plants
--

CREATE TABLE "Herbivorie_Staging".CarnetPlant
-- Carnet de terrain contenant les données brutes d'identification des plants
(
  id          text,   -- identifiant du plant
  site        text,   -- site associé (optionnel, défaut si vide)
  zone        text,   -- zone associée (optionnel, défaut si vide)
  placette    text,   -- placette du plant
  parcelle    text,   -- parcelle du plant
  date        text,   -- date d'identification
  note        text    -- notes supplémentaires
);

COMMENT ON TABLE "Herbivorie_Staging".CarnetPlant IS
  'Carnet de terrain contenant les données brutes d''identification des plants. Table de staging utilisée pour valider les données avant leur insertion dans le modèle de données via Plant_ELT().';

-- Fonctions de validation pour Plant
CREATE OR REPLACE FUNCTION Plant_id_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select argument similar to 'MM[A-C][0-9]{4}';
$$;

COMMENT ON FUNCTION Plant_id_verif(text) IS
  'Vérifie qu''un identifiant de plant est valide (format attendu : MM suivi d''une lettre A, B ou C, puis 4 chiffres, ex: MMMA0001).';

CREATE OR REPLACE FUNCTION Plant_id_conv (argument text)
RETURNS Plant_id
LANGUAGE sql AS
$$
select CAST (argument AS Plant_id);
$$;

COMMENT ON FUNCTION Plant_id_conv(text) IS
  'Convertit une chaîne de caractères en type Plant_id.';

CREATE OR REPLACE FUNCTION Parcelle_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select argument ~ '^[0-9]+$' AND CAST(argument AS INTEGER) BETWEEN 0 AND 99;
$$;

COMMENT ON FUNCTION Parcelle_verif(text) IS
  'Vérifie qu''un numéro de parcelle est valide (entier entre 0 et 99).';

CREATE OR REPLACE FUNCTION Parcelle_conv (argument text)
RETURNS Parcelle
LANGUAGE sql AS
$$
select CAST (argument AS Parcelle);
$$;

COMMENT ON FUNCTION Parcelle_conv(text) IS
  'Convertit une chaîne de caractères en type Parcelle.';

-- Procédure ELT pour Plant
CREATE OR REPLACE PROCEDURE Plant_ELT ()
LANGUAGE plpgsql AS
$$
DECLARE
  rec RECORD;
  v_site Site_id;
  v_zone Zone_id;
  v_plac Placette_id;
  v_par Parcelle;
  v_date_debut Date_eco;
BEGIN
  -- S'assurer que le search_path inclut Herbivorie pour trouver les fonctions de validation
  SET LOCAL search_path TO "Herbivorie", "Herbivorie_Staging";
  FOR rec IN
    WITH src AS (
      SELECT
        cp.*,
        to_jsonb(cp) AS ligne_raw,
        COALESCE(Plant_id_verif(cp.id), false)       AS ok_id,
        COALESCE(Placette_id_verif(cp.placette), false) AS ok_placette,
        COALESCE(Parcelle_verif(cp.parcelle), false) AS ok_parcelle,
        COALESCE("Herbivorie".Date_eco_verif(cp.date), false)     AS ok_date,
        COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD') AS site_code,
        COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')   AS zone_code,
        COALESCE(Site_id_verif(COALESCE(NULLIF(btrim(cp.site), ''), 'SITE_STD')), false) AS ok_site,
        COALESCE(Zone_id_verif(COALESCE(NULLIF(btrim(cp.zone), ''), 'ZONE_A')), false)   AS ok_zone
      FROM "Herbivorie_Staging".CarnetPlant cp
    ),
    enriched AS (
      SELECT
        src.*,
        CASE
          WHEN ok_site AND ok_zone AND ok_placette THEN EXISTS (
            SELECT 1
            FROM "Herbivorie".Placette_Base pb
            WHERE pb.site = Site_id_conv(src.site_code)
              AND pb.zone = Zone_id_conv(src.zone_code)
              AND pb.plac = Placette_id_conv(src.placette)
          )
          ELSE false
        END AS ok_placette_existante
      FROM src
    )
    SELECT
      id AS plant_id_raw,
      site_code,
      zone_code,
      placette AS placette_raw,
      parcelle AS parcelle_raw,
      date     AS date_raw,
      COALESCE(note, '') AS note_loc,
      ligne_raw,
      (ok_id AND ok_site AND ok_zone AND ok_placette AND ok_parcelle AND ok_date) AS validations_ok,
      ok_placette_existante
    FROM enriched
  LOOP
    IF rec.validations_ok AND rec.ok_placette_existante THEN
      DECLARE
        v_plant_id Plant_id := Plant_id_conv(rec.plant_id_raw);
        v_site_new Site_id := Site_id_conv(rec.site_code);
        v_zone_new Zone_id := Zone_id_conv(rec.zone_code);
        v_placette_new Placette_id := Placette_id_conv(rec.placette_raw);
        v_parcelle_new Parcelle := Parcelle_conv(rec.parcelle_raw);
        v_date_new Date_eco := "Herbivorie".Date_eco_conv(rec.date_raw);
      BEGIN
        INSERT INTO "Herbivorie".Plant (id, date_identification, note)
        VALUES (v_plant_id, v_date_new, rec.note_loc)
        ON CONFLICT (id) DO UPDATE
        SET
          date_identification = LEAST("Herbivorie".Plant.date_identification, EXCLUDED.date_identification),
          note = CASE
            WHEN EXCLUDED.note <> '' THEN EXCLUDED.note
            ELSE "Herbivorie".Plant.note
          END;

      SELECT site, zone, placette, parcelle, date_debut
      INTO v_site, v_zone, v_plac, v_par, v_date_debut
      FROM "Herbivorie".Localisation
      WHERE plant_id = v_plant_id
        AND date_fin IS NULL;

      IF NOT FOUND THEN
        INSERT INTO "Herbivorie".Localisation
          (plant_id, site, zone, placette, parcelle, date_debut, note)
        VALUES
          (v_plant_id, v_site_new, v_zone_new, v_placette_new, v_parcelle_new, v_date_new, rec.note_loc);
      ELSE
        IF v_site = v_site_new
           AND v_zone = v_zone_new
           AND v_plac = v_placette_new THEN
          IF v_par <> v_parcelle_new THEN
            UPDATE "Herbivorie".Localisation
            SET parcelle = v_parcelle_new
            WHERE plant_id = v_plant_id
              AND date_fin IS NULL;
          END IF;
        ELSE
          -- Fermer la localisation précédente
          -- IMPORTANT : date_fin doit être strictement supérieur à date_debut (contrainte localisation_coh)
          UPDATE "Herbivorie".Localisation
          SET date_fin = CASE
            WHEN v_date_new > v_date_debut THEN v_date_new
            ELSE v_date_debut + INTERVAL '1 day'
          END
          WHERE plant_id = v_plant_id
            AND date_fin IS NULL;

          INSERT INTO "Herbivorie".Localisation
            (plant_id, site, zone, placette, parcelle, date_debut, note)
          VALUES
            (v_plant_id, v_site_new, v_zone_new, v_placette_new, v_parcelle_new, v_date_new, rec.note_loc);
        END IF;
      END IF;
      END;
    ELSE
      INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
      VALUES (
        'PLANT',
        COALESCE(
          concat_ws(' ; ',
            CASE WHEN NOT rec.validations_ok THEN 'Identifiant/placette/parcelle/date invalides' END,
            CASE WHEN rec.validations_ok AND NOT rec.ok_placette_existante THEN 'Combinaison site/zone/placette inconnue dans Placette_Base' END
          ),
          'Rejet sans motif identifié'
        ),
        'Plant_ELT',
        rec.ligne_raw
      );
    END IF;
  END LOOP;

  RAISE NOTICE 'Alimentation des plants effectuée depuis Herbivorie_Staging.CarnetPlant (avec traçabilité des rejets).';
END;
$$;

COMMENT ON PROCEDURE Plant_ELT() IS
  'Procédure ELT pour l''alimentation des données de plants depuis CarnetPlant. Valide, convertit et insère les données dans les tables de production (Plant, Localisation). Vérifie que les placettes existent. Enregistre les rejets dans la table Rejets.';

--
-- Système ELT Observations (Extension Phase 2)
-- Tables et procédures pour l'alimentation des observations botaniques
--
CREATE TABLE "Herbivorie_Staging".CarnetObservations
-- Carnet de terrain contenant les observations de terrain multiples
(
  id          text,   -- identifiant du plant
  date        text,   -- date de l'observation
  type_obs    text,   -- type d'observation (DIMENSION, FLORAISON, ETAT)
  longueur    text,   -- longueur feuille (pour DIMENSION)
  largeur     text,   -- largeur feuille (pour DIMENSION)
  etat        text,   -- état du plant (pour ETAT)
  note        text    -- notes supplémentaires
);

COMMENT ON TABLE "Herbivorie_Staging".CarnetObservations IS
  'Carnet de terrain contenant les observations de terrain multiples (dimensions, floraison, état). Table de staging utilisée pour valider les données avant leur insertion dans le modèle de données via Observations_ELT().';

CREATE TABLE "Herbivorie_Staging".Rejets
-- Traçabilité des lignes rejetées lors de l'ELT (données invalides ou incohérentes)
(
  rejet_id    BIGSERIAL PRIMARY KEY,
  flux        TEXT        NOT NULL, -- identifiant du flux / entité ciblée (PLACETTE_BASE, OBS_DIMENSION, etc.)
  date_rejet  TIMESTAMP WITHOUT TIME ZONE
              DEFAULT CURRENT_TIMESTAMP
              NOT NULL,
  motif       TEXT        NOT NULL, -- description synthétique du motif de rejet
  details     TEXT,                 -- informations additionnelles (procédure, règle, etc.)
  ligne       JSONB       NOT NULL  -- copie brute de la ligne source pour inspection/correction
);

COMMENT ON TABLE "Herbivorie_Staging".Rejets IS
  'Historique des lignes rejetées lors des procédures ELT (données invalides ou incohérentes) avec justification et copie brute.';

COMMENT ON COLUMN "Herbivorie_Staging".Rejets.flux IS
  'Flux d''alimentation concerné par le rejet (ex. PLACETTE_BASE, PLANT, OBS_DIMENSION, METEO_TEMPERATURE).';

COMMENT ON COLUMN "Herbivorie_Staging".Rejets.date_rejet IS
  'Horodatage du rejet (UTC).';

COMMENT ON COLUMN "Herbivorie_Staging".Rejets.motif IS
  'Motif principal du rejet (description lisible).';

COMMENT ON COLUMN "Herbivorie_Staging".Rejets.details IS
  'Informations complémentaires (procédure ELT, règle de validation, etc.).';

COMMENT ON COLUMN "Herbivorie_Staging".Rejets.ligne IS
  'Copie brute (JSON) de la ligne rejetée pour faciliter sa correction et sa réintégration.';

CREATE OR REPLACE VIEW "Herbivorie_Staging".Rejets_Detail AS
-- Vue pratique pour consulter les rejets récents avec la ligne brute lisible
SELECT
  rejet_id,
  flux,
  date_rejet,
  motif,
  details,
  ligne,
  ligne::text AS ligne_text
FROM "Herbivorie_Staging".Rejets;

COMMENT ON VIEW "Herbivorie_Staging".Rejets_Detail IS
  'Vue détaillée listant chaque rejet avec le JSON brut converti en texte pour faciliter l''inspection.';

CREATE OR REPLACE VIEW "Herbivorie_Staging".Rejets_Synthese AS
-- Vue synthétique regroupant les rejets par flux pour un suivi rapide
SELECT
  flux,
  COUNT(*)        AS nb_rejets,
  MIN(date_rejet) AS premiere_occurrence,
  MAX(date_rejet) AS derniere_occurrence
FROM "Herbivorie_Staging".Rejets
GROUP BY flux
ORDER BY flux;

COMMENT ON VIEW "Herbivorie_Staging".Rejets_Synthese IS
  'Vue de synthèse comptabilisant les rejets par flux avec la première et la dernière occurrence.';

-- Fonctions de validation pour Observations
CREATE OR REPLACE FUNCTION Dim_mm_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select argument ~ '^[0-9]+$' AND CAST(argument AS INTEGER) BETWEEN 1 AND 999;
$$;

COMMENT ON FUNCTION Dim_mm_verif(text) IS
  'Vérifie qu''une dimension en millimètres est valide (entier entre 1 et 999 mm).';

CREATE OR REPLACE FUNCTION Dim_mm_conv (argument text)
RETURNS Dim_mm
LANGUAGE sql AS
$$
select CAST (argument AS Dim_mm);
$$;

COMMENT ON FUNCTION Dim_mm_conv(text) IS
  'Convertit une chaîne de caractères en type Dim_mm.';

CREATE OR REPLACE FUNCTION Etat_id_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select argument similar to '[A-Z]{1}'
  AND EXISTS (SELECT 1 FROM Etat WHERE etat = argument);
$$;

COMMENT ON FUNCTION Etat_id_verif(text) IS
  'Vérifie qu''un code d''état est valide (1 lettre majuscule) et existe dans la table Etat.';

-- Procédure ELT pour Observations
CREATE OR REPLACE PROCEDURE Observations_ELT ()
LANGUAGE plpgsql AS
$$
BEGIN
  -- S'assurer que le search_path inclut Herbivorie pour trouver les fonctions de validation
  SET LOCAL search_path TO "Herbivorie", "Herbivorie_Staging";
  WITH src AS (
    SELECT
      co.*,
      to_jsonb(co) AS ligne_raw,
      upper(trim(co.type_obs)) AS type_normalise,
      COALESCE(Plant_id_verif(co.id), false)      AS ok_id,
      COALESCE(Date_eco_verif(co.date), false)    AS ok_date,
      COALESCE(Dim_mm_verif(co.longueur), false)  AS ok_longueur,
      COALESCE(Dim_mm_verif(co.largeur), false)   AS ok_largeur,
      COALESCE(Etat_id_verif(co.etat), false)     AS ok_etat
    FROM "Herbivorie_Staging".CarnetObservations co
  ),
  enriched AS (
    SELECT
      src.*,
      CASE
        WHEN ok_id THEN EXISTS (
          SELECT 1
          FROM "Herbivorie".Plant p
          WHERE p.id = Plant_id_conv(src.id)
        )
        ELSE false
      END AS ok_plant_existe
    FROM src
  ),
  decision AS (
    SELECT
      enriched.*,
      (type_normalise = 'DIMENSION') AS is_dimension,
      (type_normalise = 'FLORAISON') AS is_floraison,
      (type_normalise = 'ETAT')      AS is_etat,
      ((type_normalise = 'DIMENSION')
       AND ok_id AND ok_date AND ok_longueur AND ok_largeur AND ok_plant_existe) AS ok_dimension,
      ((type_normalise = 'FLORAISON')
       AND ok_id AND ok_date AND ok_plant_existe) AS ok_floraison,
      ((type_normalise = 'ETAT')
       AND ok_id AND ok_date AND ok_etat AND ok_plant_existe) AS ok_etat_obs
    FROM enriched
  )
  INSERT INTO "Herbivorie".ObsDimension (id, date, longueur, largeur, note)
  SELECT
    Plant_id_conv(id)     AS id,
    "Herbivorie".Date_eco_conv(date)   AS date,
    Dim_mm_conv(longueur) AS longueur,
    Dim_mm_conv(largeur)  AS largeur,
    COALESCE(note, '')    AS note
  FROM decision
  WHERE ok_dimension
  ON CONFLICT (id, date) DO NOTHING;

  WITH src AS (
    SELECT
      co.*,
      to_jsonb(co) AS ligne_raw,
      upper(trim(co.type_obs)) AS type_normalise,
      COALESCE(Plant_id_verif(co.id), false)      AS ok_id,
      COALESCE(Date_eco_verif(co.date), false)    AS ok_date,
      COALESCE(Dim_mm_verif(co.longueur), false)  AS ok_longueur,
      COALESCE(Dim_mm_verif(co.largeur), false)   AS ok_largeur,
      COALESCE(Etat_id_verif(co.etat), false)     AS ok_etat
    FROM "Herbivorie_Staging".CarnetObservations co
  ),
  enriched AS (
    SELECT
      src.*,
      CASE
        WHEN ok_id THEN EXISTS (
          SELECT 1
          FROM "Herbivorie".Plant p
          WHERE p.id = Plant_id_conv(src.id)
        )
        ELSE false
      END AS ok_plant_existe
    FROM src
  ),
  decision AS (
    SELECT
      enriched.*,
      (type_normalise = 'DIMENSION') AS is_dimension,
      (type_normalise = 'FLORAISON') AS is_floraison,
      (type_normalise = 'ETAT')      AS is_etat,
      ((type_normalise = 'DIMENSION')
       AND ok_id AND ok_date AND ok_longueur AND ok_largeur AND ok_plant_existe) AS ok_dimension,
      ((type_normalise = 'FLORAISON')
       AND ok_id AND ok_date AND ok_plant_existe) AS ok_floraison,
      ((type_normalise = 'ETAT')
       AND ok_id AND ok_date AND ok_etat AND ok_plant_existe) AS ok_etat_obs
    FROM enriched
  )
  INSERT INTO "Herbivorie".ObsFloraison (id, date, note)
  SELECT
    Plant_id_conv(id)   AS id,
    "Herbivorie".Date_eco_conv(date) AS date,
    note
  FROM decision
  WHERE ok_floraison
  ON CONFLICT (id) DO NOTHING;

  WITH src AS (
    SELECT
      co.*,
      to_jsonb(co) AS ligne_raw,
      upper(trim(co.type_obs)) AS type_normalise,
      COALESCE(Plant_id_verif(co.id), false)      AS ok_id,
      COALESCE(Date_eco_verif(co.date), false)    AS ok_date,
      COALESCE(Dim_mm_verif(co.longueur), false)  AS ok_longueur,
      COALESCE(Dim_mm_verif(co.largeur), false)   AS ok_largeur,
      COALESCE(Etat_id_verif(co.etat), false)     AS ok_etat
    FROM "Herbivorie_Staging".CarnetObservations co
  ),
  enriched AS (
    SELECT
      src.*,
      CASE
        WHEN ok_id THEN EXISTS (
          SELECT 1
          FROM "Herbivorie".Plant p
          WHERE p.id = Plant_id_conv(src.id)
        )
        ELSE false
      END AS ok_plant_existe
    FROM src
  ),
  decision AS (
    SELECT
      enriched.*,
      (type_normalise = 'DIMENSION') AS is_dimension,
      (type_normalise = 'FLORAISON') AS is_floraison,
      (type_normalise = 'ETAT')      AS is_etat,
      ((type_normalise = 'DIMENSION')
       AND ok_id AND ok_date AND ok_longueur AND ok_largeur AND ok_plant_existe) AS ok_dimension,
      ((type_normalise = 'FLORAISON')
       AND ok_id AND ok_date AND ok_plant_existe) AS ok_floraison,
      ((type_normalise = 'ETAT')
       AND ok_id AND ok_date AND ok_etat AND ok_plant_existe) AS ok_etat_obs
    FROM enriched
  )
  INSERT INTO "Herbivorie".ObsEtat (id, date, etat, note)
  SELECT
    Plant_id_conv(id)   AS id,
    "Herbivorie".Date_eco_conv(date) AS date,
    etat,
    COALESCE(note, '')  AS note
  FROM decision
  WHERE ok_etat_obs
  ON CONFLICT (id, date) DO NOTHING;

  -- Rejets : observations de dimension invalides
  WITH src AS (
    SELECT
      co.*,
      to_jsonb(co) AS ligne_raw,
      upper(trim(co.type_obs)) AS type_normalise,
      COALESCE(Plant_id_verif(co.id), false)      AS ok_id,
      COALESCE(Date_eco_verif(co.date), false)    AS ok_date,
      COALESCE(Dim_mm_verif(co.longueur), false)  AS ok_longueur,
      COALESCE(Dim_mm_verif(co.largeur), false)   AS ok_largeur,
      COALESCE(Etat_id_verif(co.etat), false)     AS ok_etat
    FROM "Herbivorie_Staging".CarnetObservations co
  ),
  enriched AS (
    SELECT
      src.*,
      CASE
        WHEN ok_id THEN EXISTS (
          SELECT 1
          FROM "Herbivorie".Plant p
          WHERE p.id = Plant_id_conv(src.id)
        )
        ELSE false
      END AS ok_plant_existe
    FROM src
  ),
  decision AS (
    SELECT
      enriched.*,
      (type_normalise = 'DIMENSION') AS is_dimension,
      ((type_normalise = 'DIMENSION')
       AND ok_id AND ok_date AND ok_longueur AND ok_largeur AND ok_plant_existe) AS ok_dimension
    FROM enriched
  )
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'OBS_DIMENSION',
    COALESCE(
      concat_ws(' ; ',
        CASE WHEN NOT ok_id THEN 'Identifiant plant invalide' END,
        CASE WHEN NOT ok_date THEN 'Date invalide' END,
        CASE WHEN NOT ok_longueur THEN 'Longueur invalide (1-999 mm)' END,
        CASE WHEN NOT ok_largeur THEN 'Largeur invalide (1-999 mm)' END,
        CASE WHEN ok_id AND NOT ok_plant_existe THEN 'Plant introuvable dans Herbivorie.Plant' END
      ),
      'Rejet sans motif identifié'
    ),
    'Observations_ELT - ObsDimension',
    ligne_raw
  FROM decision
  WHERE is_dimension AND NOT ok_dimension;

  -- Rejets : observations de floraison invalides
  WITH src AS (
    SELECT
      co.*,
      to_jsonb(co) AS ligne_raw,
      upper(trim(co.type_obs)) AS type_normalise,
      COALESCE(Plant_id_verif(co.id), false)      AS ok_id,
      COALESCE(Date_eco_verif(co.date), false)    AS ok_date,
      COALESCE(Etat_id_verif(co.etat), false)     AS ok_etat
    FROM "Herbivorie_Staging".CarnetObservations co
  ),
  enriched AS (
    SELECT
      src.*,
      CASE
        WHEN ok_id THEN EXISTS (
          SELECT 1
          FROM "Herbivorie".Plant p
          WHERE p.id = Plant_id_conv(src.id)
        )
        ELSE false
      END AS ok_plant_existe
    FROM src
  ),
  decision AS (
    SELECT
      enriched.*,
      (type_normalise = 'FLORAISON') AS is_floraison,
      ((type_normalise = 'FLORAISON')
       AND ok_id AND ok_date AND ok_plant_existe) AS ok_floraison
    FROM enriched
  )
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'OBS_FLORAISON',
    COALESCE(
      concat_ws(' ; ',
        CASE WHEN NOT ok_id THEN 'Identifiant plant invalide' END,
        CASE WHEN NOT ok_date THEN 'Date invalide' END,
        CASE WHEN ok_id AND NOT ok_plant_existe THEN 'Plant introuvable dans Herbivorie.Plant' END
      ),
      'Rejet sans motif identifié'
    ),
    'Observations_ELT - ObsFloraison',
    ligne_raw
  FROM decision
  WHERE is_floraison AND NOT ok_floraison;

  -- Rejets : observations d'état invalides
  WITH src AS (
    SELECT
      co.*,
      to_jsonb(co) AS ligne_raw,
      upper(trim(co.type_obs)) AS type_normalise,
      COALESCE(Plant_id_verif(co.id), false)      AS ok_id,
      COALESCE(Date_eco_verif(co.date), false)    AS ok_date,
      COALESCE(Etat_id_verif(co.etat), false)     AS ok_etat
    FROM "Herbivorie_Staging".CarnetObservations co
  ),
  enriched AS (
    SELECT
      src.*,
      CASE
        WHEN ok_id THEN EXISTS (
          SELECT 1
          FROM "Herbivorie".Plant p
          WHERE p.id = Plant_id_conv(src.id)
        )
        ELSE false
      END AS ok_plant_existe
    FROM src
  ),
  decision AS (
    SELECT
      enriched.*,
      (type_normalise = 'ETAT') AS is_etat,
      ((type_normalise = 'ETAT')
       AND ok_id AND ok_date AND ok_etat AND ok_plant_existe) AS ok_etat_obs
    FROM enriched
  )
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'OBS_ETAT',
    COALESCE(
      concat_ws(' ; ',
        CASE WHEN NOT ok_id THEN 'Identifiant plant invalide' END,
        CASE WHEN NOT ok_date THEN 'Date invalide' END,
        CASE WHEN NOT ok_etat THEN 'Code d''état invalide' END,
        CASE WHEN ok_id AND NOT ok_plant_existe THEN 'Plant introuvable dans Herbivorie.Plant' END
      ),
      'Rejet sans motif identifié'
    ),
    'Observations_ELT - ObsEtat',
    ligne_raw
  FROM decision
  WHERE is_etat AND NOT ok_etat_obs;

  -- Rejets : type d'observation inconnu
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'OBS_TYPE_INCONNU',
    'Type d''observation inconnu : ' || COALESCE(type_obs, '<NULL>'),
    'Observations_ELT - Type non reconnu',
    to_jsonb(co)
  FROM "Herbivorie_Staging".CarnetObservations co
  WHERE COALESCE(upper(trim(co.type_obs)), '') NOT IN ('DIMENSION', 'FLORAISON', 'ETAT');

  RAISE NOTICE 'Alimentation des observations effectuée depuis Herbivorie_Staging.CarnetObservations (avec traçabilité des rejets).';
END;
$$;

COMMENT ON PROCEDURE Observations_ELT() IS
  'Procédure ELT pour l''alimentation des observations botaniques depuis CarnetObservations. Valide, convertit et insère les données dans les tables de production selon le type d''observation (ObsDimension, ObsFloraison, ObsEtat). Vérifie que les plants existent. Enregistre les rejets dans la table Rejets.';

--

