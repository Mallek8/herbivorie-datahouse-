/*
===============================================================================
Herbivorie_access_control.sql (version DataGrip)
------------------------------------------------------------------------------
Met en place la stratégie d'accès requise pour le J3 :
  * Grant CONNECT aux rôles des autres équipes pour accéder à ige487_10db.
  * Révocation des droits publics sur le schéma "Herbivorie".
  * Attribution des privilèges complets au rôle de l'équipe (ige487_10).
  * Accès en lecture pour les autres équipes EXCLUSIVEMENT via les fonctions
    ÉMIR hébergées dans le schéma dédié "Herbivorie_EMIR_Lecture" :
    - Fonctions de recherche/analyse : Rechercher_Plants, Historique_Plant,
      Statistiques_Placette
    - Fonctions météo et statistiques : Consulter_Meteo_Periode,
      Liste_Plants_Floraison, Plants_Par_Etat
    - Fonctions d'évaluation principales : Plants_eva, ObsDimensions_eva,
      ObsEtats_eva, ObsFloraisons_eva, Localisations_eva, Placettes_eva,
      Sites_eva, Zones_eva, Etats_eva, Peuplements_eva, Arbres_eva
    - Fonctions d'évaluation météo : ObsTemperatures_eva, ObsHumidites_eva,
      ObsVents_eva, ObsPressions_eva, ObsPrecipitations_eva,
      TypePrecipitations_eva

Utilisation : exécuter tout le script dans une console DataGrip connectée à
ige487_10db (ou via psql).
IMPORTANT : Exécuter APRÈS avoir exécuté 30_emir_lecture.sql
------------------------------------------------------------------------------
*/
SET search_path TO "Herbivorie";



GRANT CONNECT ON DATABASE ige487_69db TO
  ige487_61, ige487_62, ige487_63, ige487_64, ige487_65,
  ige487_66, ige487_67, ige487_68, ige487_10, ige487_70;

REVOKE ALL ON SCHEMA "Herbivorie" FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA "Herbivorie" FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA "Herbivorie" FROM PUBLIC;

GRANT USAGE ON SCHEMA "Herbivorie" TO ige487_69;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA "Herbivorie" TO ige487_69;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA "Herbivorie" TO ige487_69;
ALTER DEFAULT PRIVILEGES IN SCHEMA "Herbivorie"
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO ige487_69;
ALTER DEFAULT PRIVILEGES IN SCHEMA "Herbivorie"
  GRANT USAGE, SELECT ON SEQUENCES TO ige487_69;

CREATE SCHEMA IF NOT EXISTS "Herbivorie_EMIR_Lecture";
REVOKE ALL ON SCHEMA "Herbivorie_EMIR_Lecture" FROM PUBLIC;

COMMENT ON SCHEMA "Herbivorie_EMIR_Lecture" IS
  'Schéma dédié aux fonctions ÉMIR de lecture (Évaluation). Contient les fonctions SECURITY DEFINER permettant aux équipes externes d''accéder en lecture seule aux données de la BDE via une interface machine-à-machine (IMM).';

CREATE SCHEMA IF NOT EXISTS "Herbivorie_EMIR_Ecriture";
REVOKE ALL ON SCHEMA "Herbivorie_EMIR_Ecriture" FROM PUBLIC;

COMMENT ON SCHEMA "Herbivorie_EMIR_Ecriture" IS
  'Schéma dédié aux procédures ÉMIR d''écriture (Modification, Insertion, Retrait). Contient les procédures permettant à l''équipe soumissionnaire de modifier, insérer et supprimer des données dans la BDE.';

CREATE SCHEMA IF NOT EXISTS "Herbivorie_METEO";
REVOKE ALL ON SCHEMA "Herbivorie_METEO" FROM PUBLIC;

COMMENT ON SCHEMA "Herbivorie_METEO" IS
  'Schéma dédié aux données météorologiques. Contient les tables d''observations météo (température, humidité, vents, pression, précipitations) et les fonctions associées.';

GRANT USAGE ON SCHEMA "Herbivorie_EMIR_Lecture" TO ige487_69;
GRANT USAGE ON SCHEMA "Herbivorie_EMIR_Ecriture" TO ige487_69;
GRANT USAGE ON SCHEMA "Herbivorie_METEO" TO ige487_69;

GRANT USAGE ON SCHEMA "Herbivorie_EMIR_Lecture"
  TO ige487_61, ige487_62, ige487_63, ige487_64, ige487_65,
     ige487_66, ige487_67, ige487_68, ige487_10, ige487_70;

-- ============================================================================
-- USAGE sur le schéma Herbivorie pour référencer les types de domaine
-- (nécessaire pour utiliser les types dans les appels de fonctions)
-- ============================================================================
GRANT USAGE ON SCHEMA "Herbivorie"
  TO ige487_61, ige487_62, ige487_63, ige487_64, ige487_65,
     ige487_66, ige487_67, ige487_68, ige487_10, ige487_70;

-- ============================================================================
-- Révocation des droits EXECUTE de PUBLIC sur les fonctions ÉMIR
-- ============================================================================
DO $$
DECLARE
  func_name text;
  func_oid oid;
  func_args text;
  -- Liste complète de toutes les fonctions ÉMIR de lecture
  func_names text[] := ARRAY[
    -- Fonctions de recherche/analyse
    'Rechercher_Plants', 'Historique_Plant', 'Statistiques_Placette',
    -- Fonctions météo et statistiques
    'Consulter_Meteo_Periode', 'Liste_Plants_Floraison', 'Plants_Par_Etat',
    -- Fonctions d'évaluation principales
    'Plants_eva', 'ObsDimensions_eva', 'ObsEtats_eva', 'ObsFloraisons_eva',
    'Localisations_eva', 'Placettes_eva', 'Sites_eva', 'Zones_eva',
    'Etats_eva', 'Peuplements_eva', 'Arbres_eva',
    -- Fonctions d'évaluation météo
    'ObsTemperatures_eva', 'ObsHumidites_eva', 'ObsVents_eva',
    'ObsPressions_eva', 'ObsPrecipitations_eva', 'TypePrecipitations_eva'
  ];
BEGIN
  FOREACH func_name IN ARRAY func_names LOOP
    -- Récupération de l'OID et des arguments
    -- Priorité au schéma Herbivorie_EMIR_Lecture
    SELECT p.oid, pg_get_function_arguments(p.oid)
    INTO func_oid, func_args
    FROM pg_proc p
    JOIN pg_namespace n ON p.pronamespace = n.oid
    WHERE LOWER(n.nspname) = 'herbivorie_emir_lecture'
      AND LOWER(p.proname) = LOWER(func_name)
    LIMIT 1;

    -- Révocation des droits EXECUTE de PUBLIC
    IF func_oid IS NOT NULL THEN
      EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC', func_oid::regprocedure);
      RAISE NOTICE 'Droits EXECUTE révoqués pour PUBLIC sur la fonction %', func_name;
    END IF;
  END LOOP;
END
$$;

-- ============================================================================
-- DIAGNOSTIC : Vérification de l'existence des fonctions ÉMIR
-- ============================================================================
-- Vérification de l'existence des fonctions (exécutez cette requête pour déboguer)
SELECT
  n.nspname as schema,
  p.proname as function_name,
  pg_get_function_arguments(p.oid) as arguments,
  p.oid as function_oid
FROM pg_proc p
JOIN pg_namespace n ON p.pronamespace = n.oid
WHERE LOWER(n.nspname) IN ('herbivorie_emir_lecture', 'herbivorie')
  AND LOWER(p.proname) IN (
    'rechercher_plants', 'historique_plant', 'statistiques_placette',
    'consulter_meteo_periode', 'liste_plants_floraison', 'plants_par_etat',
    'plants_eva', 'obsdimensions_eva', 'obsetats_eva', 'obsfloraisons_eva',
    'localisations_eva', 'placettes_eva', 'sites_eva', 'zones_eva',
    'etats_eva', 'peuplements_eva', 'arbres_eva',
    'obstemperatures_eva', 'obshumidites_eva', 'obsvents_eva',
    'obspressions_eva', 'obsprecipitations_eva', 'typeprecipitations_eva'
  )
ORDER BY n.nspname, p.proname;

-- Attribution des droits EXECUTE sur les fonctions ÉMIR de lecture
-- IMPORTANT : Ce script doit être exécuté APRÈS avoir exécuté 30_emir_lecture.sql
-- Utilisation de pg_get_function_arguments pour obtenir les types réels
DO $$
DECLARE
  r text;
  roles text[] := ARRAY['ige487_61','ige487_62','ige487_63','ige487_64','ige487_65',
                        'ige487_66','ige487_67','ige487_68','ige487_69','ige487_10','ige487_70'];
  func_name text;
  func_oid oid;
  func_args text;
  func_schema text;
  -- Liste complète de toutes les fonctions ÉMIR de lecture
  func_names text[] := ARRAY[
    -- Fonctions de recherche/analyse
    'Rechercher_Plants', 'Historique_Plant', 'Statistiques_Placette',
    -- Fonctions météo et statistiques
    'Consulter_Meteo_Periode', 'Liste_Plants_Floraison', 'Plants_Par_Etat',
    -- Fonctions d'évaluation principales
    'Plants_eva', 'ObsDimensions_eva', 'ObsEtats_eva', 'ObsFloraisons_eva',
    'Localisations_eva', 'Placettes_eva', 'Sites_eva', 'Zones_eva',
    'Etats_eva', 'Peuplements_eva', 'Arbres_eva',
    -- Fonctions d'évaluation météo
    'ObsTemperatures_eva', 'ObsHumidites_eva', 'ObsVents_eva',
    'ObsPressions_eva', 'ObsPrecipitations_eva', 'TypePrecipitations_eva'
  ];
BEGIN
  FOREACH r IN ARRAY roles LOOP
    FOREACH func_name IN ARRAY func_names LOOP
      -- Récupération de l'OID, des arguments et du schéma
      -- PRIORITÉ au schéma Herbivorie_EMIR_Lecture (cherche d'abord là)
      -- Utilisation de LOWER pour gérer la casse
      SELECT p.oid, pg_get_function_arguments(p.oid), n.nspname
      INTO func_oid, func_args, func_schema
      FROM pg_proc p
      JOIN pg_namespace n ON p.pronamespace = n.oid
      WHERE LOWER(n.nspname) IN ('herbivorie_emir_lecture', 'herbivorie')
        AND LOWER(p.proname) = LOWER(func_name)
      ORDER BY CASE WHEN LOWER(n.nspname) = 'herbivorie_emir_lecture' THEN 1 ELSE 2 END
      LIMIT 1;

      -- Vérification que la fonction existe
      IF func_oid IS NOT NULL THEN
        -- Utiliser l'OID directement (plus fiable, évite les problèmes de casse)
        EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO %I', func_oid::regprocedure, r);
        RAISE NOTICE 'Droit EXECUTE accordé sur % (schéma: %) à %', func_name, func_schema, r;
      ELSE
        RAISE WARNING 'Fonction % non trouvée dans les schémas Herbivorie_EMIR_Lecture ou Herbivorie. Schéma actuel: %, Fonction recherchée: %',
          func_name, current_schema(), func_name;
      END IF;
    END LOOP;
  END LOOP;
END
$$;

