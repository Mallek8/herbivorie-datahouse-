-- ============================================================================
-- CRÉATION DU SCHÉMA TEMPORAIRE POUR INTÉGRATION MULTI-SITES
-- ============================================================================
-- Ce script crée un schéma temporaire réutilisable pour l'intégration des
-- données des équipes externes.
--
-- Le schéma temporaire peut être détruit après chaque intégration, mais
-- le script reste réutilisable pour de futures intégrations.
--
-- Usage : Schéma standard "Herbivorie_Temp" réutilisable pour toutes les équipes
-- ============================================================================

\set ON_ERROR_STOP on
SET search_path TO "Herbivorie";
\echo ============================================================================
\echo CRÉATION DU SCHÉMA TEMPORAIRE POUR INTÉGRATION
\echo ============================================================================
\echo
\echo Ce script crée un schéma temporaire pour l'intégration des données externes.
\echo Le schéma peut être détruit après l'intégration, mais le script reste réutilisable.
\echo
\echo ============================================================================

-- ============================================================================
-- SCHÉMA TEMPORAIRE STANDARD
-- ============================================================================
-- Nom standard réutilisable pour toutes les équipes externes
-- Peut être détruit et recréé pour chaque nouvelle intégration
-- ============================================================================

\echo
\echo Création du schéma temporaire standard : Herbivorie_Temp
\echo

-- ============================================================================
-- CRÉER LE SCHÉMA TEMPORAIRE STANDARD
-- ============================================================================

-- Détruire le schéma s'il existe déjà (pour réexécution propre)
DROP SCHEMA IF EXISTS "Herbivorie_Temp" CASCADE;

-- Créer le schéma temporaire standard (réutilisable pour toutes les équipes)
CREATE SCHEMA "Herbivorie_Temp";

COMMENT ON SCHEMA "Herbivorie_Temp" IS
  'Schéma temporaire standard pour l''intégration des données d''équipes externes. Réutilisable pour toutes les équipes (63, 65, 68, etc.). Peut être détruit après chaque intégration.';

\echo Schéma créé avec succès.
\echo

-- ============================================================================
-- CRÉER LES TABLES SPÉCIFIQUES ÉQUIPE 63
-- ============================================================================
-- Chaque équipe a son propre format, donc on crée des tables spécifiques
-- L'équipe 63 utilise un format combiné (plants + observations dans un fichier)
-- ============================================================================

\echo
\echo Création des tables spécifiques équipe 63...
\echo

-- Table temporaire pour données de placette équipe 63
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_placette_63 (
  site_id           TEXT,
  zone_id           TEXT,
  placette_numero   TEXT,
  peuplement_id     TEXT,
  date_placette     TEXT,
  hauteur           TEXT,
  obstruction_type  TEXT,
  taux_obstruction  TEXT,
  couverture_type   TEXT,
  taux_couverture   TEXT,
  rang_arbre        TEXT,
  arbre_id          TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_placette_63 IS
  'Table temporaire pour les données de placette de l''équipe 63 (format original).';

-- Table temporaire pour données de plant/observations équipe 63 (format combiné)
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_plant_obs_63 (
  plant_id            TEXT,
  date_identification  TEXT,
  note_plant           TEXT,
  site_id              TEXT,
  zone_id              TEXT,
  placette_numero      TEXT,
  parcelle             TEXT,
  date_debut_emplacement TEXT,
  date_fin_emplacement TEXT,
  est_actuel           TEXT,
  note_emplacement     TEXT,
  date_observation     TEXT,
  note_observation     TEXT,
  longueur             TEXT,
  largeur              TEXT,
  est_fruit            TEXT,
  etat_id              TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_plant_obs_63 IS
  'Table temporaire pour les données de plant et observations de l''équipe 63 (format original combiné).';

-- Table temporaire pour données météo équipe 63
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_meteo_63 (
  date            TEXT,
  site_id         TEXT,
  zone_id         TEXT,
  note            TEXT,
  temp_min        TEXT,
  temp_max        TEXT,
  hum_min         TEXT,
  hum_max         TEXT,
  vent_min        TEXT,
  vent_max        TEXT,
  pres_min        TEXT,
  pres_max        TEXT,
  prec_tot        TEXT,
  prec_nat        TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_meteo_63 IS
  'Table temporaire pour les données météorologiques de l''équipe 63 (format original).';

\echo Tables spécifiques équipe 63 créées avec succès.
\echo

-- ============================================================================
-- CRÉER LES TABLES SPÉCIFIQUES ÉQUIPE 65
-- ============================================================================
-- L'équipe 65 a une structure séparée (placette_core, placette_obstruction, etc.)
-- ============================================================================

\echo
\echo Création des tables spécifiques équipe 65...
\echo

-- Table temporaire pour données de placette (core)
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_placette_core_65 (
  id          TEXT,  -- site
  zone        TEXT,
  plac        TEXT,
  peup        TEXT,  -- peuplement
  date        TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_placette_core_65 IS
  'Table temporaire pour les données de base des placettes de l''équipe 65.';

-- Table temporaire pour obstructions
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_placette_obstruction_65 (
  id          TEXT,  -- site
  zone        TEXT,
  plac        TEXT,
  nature      TEXT,  -- nature (feuillu, conifere, totale)
  hauteur     TEXT,  -- 1m, 2m
  tcat        TEXT,  -- catégorie de taux (A, B, C, D, E)
  tval        TEXT   -- valeur du taux
);

COMMENT ON TABLE "Herbivorie_Temp".temp_placette_obstruction_65 IS
  'Table temporaire pour les obstructions des placettes de l''équipe 65.';

-- Table temporaire pour couvertures
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_placette_couvert_65 (
  id          TEXT,  -- site
  zone        TEXT,
  plac        TEXT,
  ctype       TEXT,  -- type de couverture (graminees, mousses, fougeres)
  tcat        TEXT,  -- catégorie de taux (A, B, C, D, E)
  tval        TEXT   -- valeur du taux
);

COMMENT ON TABLE "Herbivorie_Temp".temp_placette_couvert_65 IS
  'Table temporaire pour les couvertures des placettes de l''équipe 65.';

-- Table temporaire pour arbres dominants
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_placette_dominant_65 (
  id          TEXT,  -- site
  zone        TEXT,
  plac        TEXT,
  rang        TEXT,
  arbre       TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_placette_dominant_65 IS
  'Table temporaire pour les arbres dominants des placettes de l''équipe 65.';

-- Table temporaire pour plants
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_plant_65 (
  s_id        TEXT,  -- site
  zone        TEXT,
  id          TEXT,  -- plant_id
  plac        TEXT,
  date        TEXT,
  note        TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_plant_65 IS
  'Table temporaire pour les plants de l''équipe 65.';

-- Table temporaire pour observations dimension
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_obsdimension_65 (
  id          TEXT,  -- plant_id
  longueur    TEXT,
  largeur     TEXT,
  date        TEXT,
  unite_id    TEXT,
  note        TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_obsdimension_65 IS
  'Table temporaire pour les observations de dimension de l''équipe 65.';

-- Table temporaire pour observations état
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_obsetat_65 (
  id          TEXT,  -- plant_id
  etat        TEXT,
  date        TEXT,
  note        TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_obsetat_65 IS
  'Table temporaire pour les observations d''état de l''équipe 65.';

-- Table temporaire pour observations floraison
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_obsfloraison_65 (
  id          TEXT,  -- plant_id
  fleur       TEXT,  -- true/false (présence de fleur)
  date        TEXT,
  note        TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_obsfloraison_65 IS
  'Table temporaire pour les observations de floraison de l''équipe 65.';

-- Table temporaire pour météo température
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_meteo_temp_65 (
  id          TEXT,  -- site
  zone        TEXT,
  date        TEXT,
  temp_min    TEXT,
  temp_max    TEXT,
  note        TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_meteo_temp_65 IS
  'Table temporaire pour les données météo température de l''équipe 65.';

-- Table temporaire pour météo humidité
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_meteo_hum_65 (
  id          TEXT,  -- site
  zone        TEXT,
  date        TEXT,
  hum_min     TEXT,
  hum_max     TEXT,
  note        TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_meteo_hum_65 IS
  'Table temporaire pour les données météo humidité de l''équipe 65.';

--\echo Tables spécifiques équipe 65 créées avec succès.


-- ============================================================================
-- CRÉER LES TABLES SPÉCIFIQUES ÉQUIPE 68
-- ============================================================================
-- L'équipe 68 a une structure avec placetteid, obsplantlocalisation, etc.
-- ============================================================================


--\echo Création des tables spécifiques équipe 68...


-- Table temporaire pour sites
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_site_68 (
  siteid        TEXT,
  nom           TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_site_68 IS
  'Table temporaire pour les sites de l''équipe 68.';

-- Table temporaire pour placettes
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_placette_68 (
  placetteid    TEXT,  -- ID de la placette (A1, Z9, etc.)
  siteid        TEXT,
  zoneid        TEXT,
  peuplementid  TEXT,
  superficie    TEXT,
  coordonneesx  TEXT,
  coordonneesy  TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_placette_68 IS
  'Table temporaire pour les placettes de l''équipe 68.';

-- Table temporaire pour plants
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_plant_68 (
  plantid       TEXT   -- ID du plant
);

COMMENT ON TABLE "Herbivorie_Temp".temp_plant_68 IS
  'Table temporaire pour les plants de l''équipe 68.';

-- Table temporaire pour localisation des plants (contient site/zone/placette)
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_plant_localisation_68 (
  plantid       TEXT,
  date          TEXT,
  siteid        TEXT,
  zoneid        TEXT,
  placetteid    TEXT,
  parcelleid    TEXT,
  coordx        TEXT,
  coordy        TEXT,
  note          TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_plant_localisation_68 IS
  'Table temporaire pour les localisations des plants de l''équipe 68.';

-- Table temporaire pour observations dimension
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_obsdimension_68 (
  plantid       TEXT,
  date          TEXT,
  longueur      TEXT,
  largeur       TEXT,
  note          TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_obsdimension_68 IS
  'Table temporaire pour les observations de dimension de l''équipe 68.';

-- Table temporaire pour observations état
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_obsetat_68 (
  plantid       TEXT,
  date          TEXT,
  etat          TEXT,  -- code état
  note          TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_obsetat_68 IS
  'Table temporaire pour les observations d''état de l''équipe 68.';

-- Table temporaire pour observations floraison
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_obsfloraison_68 (
  plantid       TEXT,
  date          TEXT,
  typefloraison TEXT,  -- peut être présent
  note          TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_obsfloraison_68 IS
  'Table temporaire pour les observations de floraison de l''équipe 68.';

-- Table temporaire pour obstructions
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_obstruction_68 (
  siteid        TEXT,
  zoneid        TEXT,
  placetteid    TEXT,
  date          TEXT,
  hauteur       TEXT,  -- 1, 2
  tauxfeuillu   TEXT,
  tauxconifere  TEXT,
  note          TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_obstruction_68 IS
  'Table temporaire pour les obstructions des placettes de l''équipe 68.';

-- Table temporaire pour couvertures
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_couverture_68 (
  siteid        TEXT,
  zoneid        TEXT,
  placetteid    TEXT,
  date          TEXT,
  tauxmousses   TEXT,
  tauxgraminees  TEXT,
  tauxfougeres  TEXT,
  note          TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_couverture_68 IS
  'Table temporaire pour les couvertures des placettes de l''équipe 68.';

-- Table temporaire pour arbres dominants
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_arbredominants_68 (
  siteid        TEXT,
  zoneid        TEXT,
  placetteid    TEXT,
  arbreid       TEXT,
  date          TEXT,
  rang          TEXT,
  note          TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_arbredominants_68 IS
  'Table temporaire pour les arbres dominants des placettes de l''équipe 68.';

-- Table temporaire pour météo température
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_meteo_temp_68 (
  siteid        TEXT,
  zoneid        TEXT,
  date          TEXT,
  temperaturemin TEXT,
  temperaturemax TEXT,
  note          TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_meteo_temp_68 IS
  'Table temporaire pour les données météo température de l''équipe 68.';

-- Table temporaire pour météo humidité
CREATE TABLE IF NOT EXISTS "Herbivorie_Temp".temp_meteo_hum_68 (
  siteid        TEXT,
  zoneid        TEXT,
  date          TEXT,
  humiditemin   TEXT,
  humiditemax   TEXT,
  note          TEXT
);

COMMENT ON TABLE "Herbivorie_Temp".temp_meteo_hum_68 IS
  'Table temporaire pour les données météo humidité de l''équipe 68.';

--echo Tables spécifiques équipe 68 créées avec succès.



