-- ============================================================================
-- INTÉGRATION DES DONNÉES ÉQUIPE 63 - MÉTHODE 3
-- ============================================================================
-- Ce script transforme les données de l'équipe 63 depuis le schéma temporaire
-- vers le format standardisé, puis exécute l'ELT pour valider et intégrer
-- (données correctes → Production, incorrectes → Rejets)
--
-- PRÉREQUIS : 
--   1. Le schéma temporaire "Herbivorie_Temp" doit exister
--   2. Les tables temp_placette_63, temp_plant_obs_63, temp_meteo_63 doivent être créées
--   3. Les données doivent être chargées dans ces tables temporaires
--
-- FLUX : Schéma temporaire → Herbivorie_Staging → Tables de production
--
-- NOTE IMPORTANTE : L'équipe 63 a un format combiné où les observations
-- sont dans le même fichier que les plants (carnetplant.csv).
-- Donc on utilise temp_plant_obs_63 (plants + observations) au lieu de
-- temp_plant et temp_observations séparés.
-- ============================================================================
 SET search_path TO "Herbivorie";
\set ON_ERROR_STOP on

\echo ============================================================================
\echo INTÉGRATION DES DONNÉES ÉQUIPE 63 - MÉTHODE 3
\echo ============================================================================
\echo
\echo Flux d'intégration :
\echo   Schéma temporaire → Herbivorie_Staging → Tables de production
\echo
\echo Étapes :
\echo   1. Transformer/mapper vers Herbivorie_Staging
\echo   2. Créer les référentiels manquants
\echo   3. Exécuter l'ELT (validation automatique)
\echo   4. Vérifier les résultats
\echo
\echo ============================================================================

-- ============================================================================
-- ÉTAPE 1 : TRANSFORMER VERS HERBIVORIE_STAGING
-- ============================================================================
-- Transformation : Schéma temporaire → Herbivorie_Staging
-- ============================================================================

\echo
\echo === Étape 1 : Transformation vers Herbivorie_Staging ===
\echo

-- IMPORTANT : Supprimer les dates qui seront réinsérées dans CarnetMeteo
-- pour éviter les doublons lors de l'ELT
--\echo Suppression des dates existantes qui seront réinsérées...
DELETE FROM "Herbivorie_Staging".CarnetMeteo
WHERE date IN (
  SELECT DISTINCT date
  FROM "Herbivorie_Temp".temp_meteo_63
  WHERE date IS NOT NULL
);
\echo Dates supprimées.
\echo

-- 3.1 : CarnetPlacette
-- L'équipe 63 a plusieurs lignes par placette (une par combinaison obstruction/couverture/arbre)
-- On doit regrouper pour créer une seule ligne par placette
-- NOTE : Les peuplements et arbres de l'équipe 63 doivent être mappés ou créés dans les référentiels
INSERT INTO "Herbivorie_Staging".CarnetPlacette (
  site, zone, plac, peuplement, date,
  obs_F1, obs_F2, obs_C1, obs_C2, obs_T1, obs_T2,
  graminees, mousses, fougeres,
  arb_P1, arb_P2, arb_P3
)
SELECT DISTINCT ON (site_id, zone_id, placette_numero)
  UPPER(TRIM(site_id)) AS site,
  -- Transformer les zones à 1 caractère en zones à 2 caractères (ex: "A" → "ZA", "B" → "ZB")
  -- pour respecter le domaine Zone_id qui exige 2-15 caractères
  CASE
    WHEN LENGTH(TRIM(UPPER(zone_id))) = 1 THEN 'Z' || UPPER(TRIM(zone_id))
    ELSE UPPER(TRIM(zone_id))
  END AS zone,
  -- Convertir placette_numero (ex: "1") en format "A1" (zone originale + numero)
  -- IMPORTANT : La placette doit respecter [A-Z][0-9] (une lettre + un chiffre)
  -- Donc on garde la zone originale pour la placette, même si la zone dans la table Zone est transformée
  UPPER(TRIM(zone_id)) || TRIM(placette_numero) AS plac,
  -- Mapper les peuplements équipe 63 vers nos codes
  CASE UPPER(TRIM(peuplement_id))
    WHEN 'PEBO' THEN 'CONI'  -- Pessière à bouleau → Coniférien
    WHEN 'BEMI' THEN 'MIXT'  -- Bétulai à érable et sapin → Mixte
    WHEN 'ERHE' THEN 'FEUI'  -- Érablière à hêtre → Feuillu
    WHEN 'ERSA' THEN 'MIXT'  -- Érablière à sapin → Mixte
    WHEN 'SABO' THEN 'MIXT'  -- Sapinière à bouleau → Mixte
    WHEN 'SAPI' THEN 'CONI'  -- Sapinière pure → Coniférien
    ELSE 'MIXT'  -- Par défaut
  END AS peuplement,
  date_placette AS date,
  -- Obstructions : convertir taux_obstruction (TEXT) en code Taux_id (A-E)
  -- Taux 0-20% = A, 21-40% = B, 41-60% = C, 61-80% = D, 81-100% = E
  CASE
    WHEN MAX(CASE WHEN obstruction_type = 'F' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 0 AND 20 THEN 'A'
    WHEN MAX(CASE WHEN obstruction_type = 'F' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 21 AND 40 THEN 'B'
    WHEN MAX(CASE WHEN obstruction_type = 'F' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 41 AND 60 THEN 'C'
    WHEN MAX(CASE WHEN obstruction_type = 'F' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 61 AND 80 THEN 'D'
    WHEN MAX(CASE WHEN obstruction_type = 'F' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 81 AND 100 THEN 'E'
    ELSE NULL
  END AS obs_F1,
  CASE
    WHEN MAX(CASE WHEN obstruction_type = 'F' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 0 AND 20 THEN 'A'
    WHEN MAX(CASE WHEN obstruction_type = 'F' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 21 AND 40 THEN 'B'
    WHEN MAX(CASE WHEN obstruction_type = 'F' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 41 AND 60 THEN 'C'
    WHEN MAX(CASE WHEN obstruction_type = 'F' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 61 AND 80 THEN 'D'
    WHEN MAX(CASE WHEN obstruction_type = 'F' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 81 AND 100 THEN 'E'
    ELSE NULL
  END AS obs_F2,
  CASE
    WHEN MAX(CASE WHEN obstruction_type = 'C' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 0 AND 20 THEN 'A'
    WHEN MAX(CASE WHEN obstruction_type = 'C' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 21 AND 40 THEN 'B'
    WHEN MAX(CASE WHEN obstruction_type = 'C' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 41 AND 60 THEN 'C'
    WHEN MAX(CASE WHEN obstruction_type = 'C' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 61 AND 80 THEN 'D'
    WHEN MAX(CASE WHEN obstruction_type = 'C' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 81 AND 100 THEN 'E'
    ELSE NULL
  END AS obs_C1,
  CASE
    WHEN MAX(CASE WHEN obstruction_type = 'C' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 0 AND 20 THEN 'A'
    WHEN MAX(CASE WHEN obstruction_type = 'C' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 21 AND 40 THEN 'B'
    WHEN MAX(CASE WHEN obstruction_type = 'C' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 41 AND 60 THEN 'C'
    WHEN MAX(CASE WHEN obstruction_type = 'C' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 61 AND 80 THEN 'D'
    WHEN MAX(CASE WHEN obstruction_type = 'C' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 81 AND 100 THEN 'E'
    ELSE NULL
  END AS obs_C2,
  CASE
    WHEN MAX(CASE WHEN obstruction_type = 'T' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 0 AND 20 THEN 'A'
    WHEN MAX(CASE WHEN obstruction_type = 'T' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 21 AND 40 THEN 'B'
    WHEN MAX(CASE WHEN obstruction_type = 'T' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 41 AND 60 THEN 'C'
    WHEN MAX(CASE WHEN obstruction_type = 'T' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 61 AND 80 THEN 'D'
    WHEN MAX(CASE WHEN obstruction_type = 'T' AND hauteur = '1' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 81 AND 100 THEN 'E'
    ELSE NULL
  END AS obs_T1,
  CASE
    WHEN MAX(CASE WHEN obstruction_type = 'T' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 0 AND 20 THEN 'A'
    WHEN MAX(CASE WHEN obstruction_type = 'T' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 21 AND 40 THEN 'B'
    WHEN MAX(CASE WHEN obstruction_type = 'T' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 41 AND 60 THEN 'C'
    WHEN MAX(CASE WHEN obstruction_type = 'T' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 61 AND 80 THEN 'D'
    WHEN MAX(CASE WHEN obstruction_type = 'T' AND hauteur = '2' THEN CAST(taux_obstruction AS INTEGER) END) BETWEEN 81 AND 100 THEN 'E'
    ELSE NULL
  END AS obs_T2,
  -- Couvertures : convertir taux_couverture en code Taux_id
  CASE
    WHEN MAX(CASE WHEN couverture_type = 'graminees' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 0 AND 20 THEN 'A'
    WHEN MAX(CASE WHEN couverture_type = 'graminees' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 21 AND 40 THEN 'B'
    WHEN MAX(CASE WHEN couverture_type = 'graminees' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 41 AND 60 THEN 'C'
    WHEN MAX(CASE WHEN couverture_type = 'graminees' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 61 AND 80 THEN 'D'
    WHEN MAX(CASE WHEN couverture_type = 'graminees' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 81 AND 100 THEN 'E'
    ELSE NULL
  END AS graminees,
  CASE
    WHEN MAX(CASE WHEN couverture_type = 'mousses' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 0 AND 20 THEN 'A'
    WHEN MAX(CASE WHEN couverture_type = 'mousses' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 21 AND 40 THEN 'B'
    WHEN MAX(CASE WHEN couverture_type = 'mousses' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 41 AND 60 THEN 'C'
    WHEN MAX(CASE WHEN couverture_type = 'mousses' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 61 AND 80 THEN 'D'
    WHEN MAX(CASE WHEN couverture_type = 'mousses' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 81 AND 100 THEN 'E'
    ELSE NULL
  END AS mousses,
  CASE
    WHEN MAX(CASE WHEN couverture_type = 'fougeres' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 0 AND 20 THEN 'A'
    WHEN MAX(CASE WHEN couverture_type = 'fougeres' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 21 AND 40 THEN 'B'
    WHEN MAX(CASE WHEN couverture_type = 'fougeres' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 41 AND 60 THEN 'C'
    WHEN MAX(CASE WHEN couverture_type = 'fougeres' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 61 AND 80 THEN 'D'
    WHEN MAX(CASE WHEN couverture_type = 'fougeres' THEN CAST(taux_couverture AS INTEGER) END) BETWEEN 81 AND 100 THEN 'E'
    ELSE NULL
  END AS fougeres,
  -- Arbres : mapper les codes équipe 63 vers nos codes (ou créer les référentiels)
  -- Pour l'instant, on garde les codes originaux (il faudra les ajouter dans Arbre)
  MAX(CASE WHEN rang_arbre = '1' THEN arbre_id END) AS arb_P1,
  MAX(CASE WHEN rang_arbre = '2' THEN arbre_id END) AS arb_P2,
  MAX(CASE WHEN rang_arbre = '3' THEN arbre_id END) AS arb_P3
FROM "Herbivorie_Temp".temp_placette_63
WHERE site_id IS NOT NULL
  AND zone_id IS NOT NULL
  AND placette_numero IS NOT NULL
GROUP BY site_id, zone_id, placette_numero, peuplement_id, date_placette
ON CONFLICT DO NOTHING;

--\echo Placettes transformées :
SELECT COUNT(*) FROM "Herbivorie_Staging".CarnetPlacette WHERE site = 'MF';

-- 3.2 : CarnetPlant
-- Extraire les informations de plant (une ligne par plant unique)
INSERT INTO "Herbivorie_Staging".CarnetPlant (
  id, site, zone, placette, parcelle, date, note
)
SELECT DISTINCT ON (plant_id)
  -- Convertir plant_id (ex: "1001") en format "MMB1001" (ajouter préfixe)
  'MMB' || LPAD(TRIM(plant_id), 4, '0') AS id,
  UPPER(TRIM(site_id)) AS site,
  -- Transformer les zones à 1 caractère en zones à 2 caractères (ex: "A" → "ZA", "B" → "ZB")
  CASE
    WHEN LENGTH(TRIM(UPPER(zone_id))) = 1 THEN 'Z' || UPPER(TRIM(zone_id))
    ELSE UPPER(TRIM(zone_id))
  END AS zone,
  -- Convertir placette_numero en format "A1" (zone originale + numero)
  -- IMPORTANT : La placette doit respecter [A-Z][0-9] (une lettre + un chiffre)
  -- Donc on garde la zone originale pour la placette, même si la zone dans la table Zone est transformée
  UPPER(TRIM(zone_id)) || TRIM(placette_numero) AS placette,
  TRIM(parcelle) AS parcelle,
  date_identification AS date,
  COALESCE(note_plant, '') AS note
FROM "Herbivorie_Temp".temp_plant_obs_63
WHERE plant_id IS NOT NULL
  AND site_id IS NOT NULL
  AND zone_id IS NOT NULL
  AND placette_numero IS NOT NULL
  AND est_actuel = 'true'  -- Seulement les emplacements actuels
ON CONFLICT DO NOTHING;

--\echo Plants transformés :
SELECT COUNT(*) FROM "Herbivorie_Staging".CarnetPlant WHERE site = 'MF';

-- 3.3 : CarnetObservations
-- Transformer les observations (dimension, état, floraison)
INSERT INTO "Herbivorie_Staging".CarnetObservations (
  id, type_obs, longueur, largeur, etat, date, note
)
SELECT DISTINCT
  'MMB' || LPAD(TRIM(plant_id), 4, '0') AS id,
  CASE
    WHEN longueur IS NOT NULL AND longueur != '' AND largeur IS NOT NULL AND largeur != '' THEN 'DIMENSION'
    WHEN est_fruit = 'true' OR est_fruit = 'TRUE' OR est_fruit = '1' THEN 'FLORAISON'
    WHEN etat_id IS NOT NULL AND etat_id != '' THEN 'ETAT'
    ELSE 'DIMENSION'  -- Par défaut
  END AS type_obs,
  CASE WHEN longueur IS NOT NULL AND longueur != '' THEN longueur ELSE NULL END AS longueur,
  CASE WHEN largeur IS NOT NULL AND largeur != '' THEN largeur ELSE NULL END AS largeur,
  -- Mapper les états équipe 63 : O (vivante) → A (dormance), B (broutée) → B (croissance), C (cassée) → C (sénescent), D → C
  CASE
    WHEN etat_id = 'O' THEN 'A'  -- Vivante → Dormance
    WHEN etat_id = 'B' THEN 'B'  -- Broutée → Croissance
    WHEN etat_id = 'C' THEN 'C'  -- Cassée → Sénescent
    WHEN etat_id = 'D' THEN 'C'  -- Autre → Sénescent
    WHEN etat_id IS NOT NULL AND etat_id != '' THEN etat_id
    ELSE NULL
  END AS etat,
  date_observation AS date,
  COALESCE(note_observation, '') AS note
FROM "Herbivorie_Temp".temp_plant_obs_63
WHERE plant_id IS NOT NULL
  AND date_observation IS NOT NULL
  AND date_observation != ''
  AND (
    (longueur IS NOT NULL AND longueur != '' AND largeur IS NOT NULL AND largeur != '')
    OR (est_fruit IS NOT NULL AND est_fruit != '' AND (est_fruit = 'true' OR est_fruit = 'TRUE' OR est_fruit = '1'))
    OR (etat_id IS NOT NULL AND etat_id != '')
  )
ON CONFLICT DO NOTHING;

--\echo Observations transformées :
SELECT COUNT(*) FROM "Herbivorie_Staging".CarnetObservations
WHERE id LIKE 'MMB%';

-- 3.4 : CarnetMeteo
-- IMPORTANT : Supprimer d'abord les dates qui seront réinsérées pour éviter les doublons
DELETE FROM "Herbivorie_Staging".CarnetMeteo
WHERE date IN (
  SELECT DISTINCT date
  FROM "Herbivorie_Temp".temp_meteo_63
  WHERE date IS NOT NULL
);

-- Agréger les données par date (l'équipe 63 a plusieurs lignes par date, une par zone)
-- Prendre les min/max des valeurs pour chaque date
INSERT INTO "Herbivorie_Staging".CarnetMeteo (
  date, temp_min, temp_max, hum_min, hum_max,
  vent_min, vent_max, pres_min, pres_max, prec_tot, prec_nat, note
)
SELECT
  date,
  -- Prendre le minimum des temp_min et le maximum des temp_max
  MIN(CASE WHEN temp_min IS NOT NULL AND temp_min != '' THEN temp_min::INTEGER END)::TEXT AS temp_min,
  MAX(CASE WHEN temp_max IS NOT NULL AND temp_max != '' THEN temp_max::INTEGER END)::TEXT AS temp_max,
  -- Prendre le minimum des hum_min et le maximum des hum_max
  MIN(CASE WHEN hum_min IS NOT NULL AND hum_min != '' THEN hum_min::INTEGER END)::TEXT AS hum_min,
  MAX(CASE WHEN hum_max IS NOT NULL AND hum_max != '' THEN hum_max::INTEGER END)::TEXT AS hum_max,
  -- Prendre le minimum des vent_min et le maximum des vent_max
  MIN(CASE WHEN vent_min IS NOT NULL AND vent_min != '' THEN vent_min::INTEGER END)::TEXT AS vent_min,
  MAX(CASE WHEN vent_max IS NOT NULL AND vent_max != '' THEN vent_max::INTEGER END)::TEXT AS vent_max,
  -- Prendre le minimum des pres_min et le maximum des pres_max
  MIN(CASE WHEN pres_min IS NOT NULL AND pres_min != '' THEN pres_min::INTEGER END)::TEXT AS pres_min,
  MAX(CASE WHEN pres_max IS NOT NULL AND pres_max != '' THEN pres_max::INTEGER END)::TEXT AS pres_max,
  -- Somme des précipitations totales (si plusieurs zones)
  SUM(CASE WHEN prec_tot IS NOT NULL AND prec_tot != '' THEN prec_tot::INTEGER ELSE 0 END)::TEXT AS prec_tot,
  -- Prendre la première valeur non vide de prec_nat
  MAX(CASE WHEN prec_nat IS NOT NULL AND prec_nat != '' THEN prec_nat END) AS prec_nat,
  -- Concaténer les notes
  string_agg(DISTINCT COALESCE(NULLIF(note, ''), ''), ' ; ') FILTER (WHERE note IS NOT NULL AND note != '') AS note
FROM "Herbivorie_Temp".temp_meteo_63
WHERE date IS NOT NULL
GROUP BY date
ON CONFLICT DO NOTHING;

--\echo Données météo transformées :
SELECT COUNT(*) FROM "Herbivorie_Staging".CarnetMeteo
WHERE date >= '2024-05-01' AND date <= '2024-10-31';

-- ============================================================================
-- ÉTAPE 2 : CRÉER LES RÉFÉRENTIELS MANQUANTS (si nécessaire)
-- ============================================================================

\echo
\echo === Étape 2 : Création des référentiels manquants ===
\echo

-- Créer le site MF s'il n'existe pas déjà
-- Coordonnées : Mont Joseph-Fortin, région de l'Estrie, Québec
INSERT INTO "Herbivorie".Site (site, nom, description, latitude, longitude)
VALUES (
  'MF',
  'Mont Joseph-Fortin',
  'Site d''observation de l''équipe 63 sur le mont Joseph-Fortin. Étude de la migration des espèces végétales sous l''effet des changements climatiques.',
  45.5123,
  -71.2345
)
ON CONFLICT (site) DO UPDATE
SET
  nom = EXCLUDED.nom,
  description = EXCLUDED.description,
  latitude = EXCLUDED.latitude,
  longitude = EXCLUDED.longitude;

--\echo Site MF créé/mis à jour.

-- Créer les zones ZA et ZB pour le site MF (zones transformées depuis A et B)
INSERT INTO "Herbivorie".Zone (site, zone, nom, description)
VALUES
  ('MF', 'ZA', 'Zone A', 'Zone A du site Mont Joseph-Fortin (équipe 63)'),
  ('MF', 'ZB', 'Zone B', 'Zone B du site Mont Joseph-Fortin (équipe 63)')
ON CONFLICT (site, zone) DO UPDATE
SET
  nom = EXCLUDED.nom,
  description = EXCLUDED.description;

--\echo Zones ZA et ZB créées/mises à jour pour le site MF.

-- Ajouter les arbres de l'équipe 63 dans le référentiel
-- Utiliser les descriptions du fichier arbre.csv de l'équipe 63
INSERT INTO "Herbivorie".Arbre (arbre, description)
SELECT DISTINCT
  UPPER(TRIM(t63.arbre_id)) AS arbre,
  CASE UPPER(TRIM(t63.arbre_id))
    WHEN 'FAGGRA' THEN 'Fagus grandifolia'
    WHEN 'BETALL' THEN 'Betula alleghaniensis'
    WHEN 'ACESAC' THEN 'Acer saccharum'
    WHEN 'ABIBAL' THEN 'Abies balsamea'
    WHEN 'BETCOR' THEN 'Betula papyrifera var. cordifolia'
    WHEN 'BETPAP' THEN 'Betula papyrifera'
    WHEN 'PICMAR' THEN 'Picea mariana'
    WHEN 'SORSSP' THEN 'Sorbus sp.'
    ELSE 'Arbre importé de l''équipe 63'
  END AS description
FROM "Herbivorie_Temp".temp_placette_63 t63
WHERE t63.arbre_id IS NOT NULL
  AND t63.arbre_id != ''
  AND UPPER(TRIM(t63.arbre_id)) != 'NA'
ON CONFLICT (arbre) DO UPDATE
SET description = EXCLUDED.description;

\echo Arbres de l'équipe 63 dans le référentiel :
SELECT COUNT(*) FROM "Herbivorie".Arbre
WHERE arbre IN ('FAGGRA', 'BETALL', 'ACESAC', 'ABIBAL', 'BETCOR', 'BETPAP', 'PICMAR', 'SORSSP');

-- ============================================================================
-- ÉTAPE 3 : EXÉCUTER L'ELT (VALIDATION AUTOMATIQUE)
-- ============================================================================
-- ELT : Herbivorie_Staging → Tables de production (avec validation)
-- ============================================================================

\echo
\echo === Étape 3 : Exécution de l'ELT (validation) ===
\echo
\echo Transformation : Herbivorie_Staging → Tables de production
\echo

CALL "Herbivorie".ELT_Global();

-- ============================================================================
-- ÉTAPE 4 : VÉRIFIER LES RÉSULTATS
-- ============================================================================

\echo
\echo === Étape 4 : Vérification des résultats ===
\echo

\echo Statistiques par site :
SELECT
  s.site,
  s.nom,
  COUNT(DISTINCT pb.plac) AS nb_placettes,
  COUNT(DISTINCT p.id) AS nb_plants,
  COUNT(DISTINCT od.id) AS nb_obs_dimension,
  COUNT(DISTINCT oe.id) AS nb_obs_etat,
  COUNT(DISTINCT ofl.id) AS nb_obs_floraison
FROM "Herbivorie".Site s
LEFT JOIN "Herbivorie".Placette_Base pb ON pb.site = s.site
LEFT JOIN "Herbivorie".Plant p ON EXISTS (
  SELECT 1 FROM "Herbivorie".Localisation l
  WHERE l.plant_id = p.id AND l.site = s.site
)
LEFT JOIN "Herbivorie".ObsDimension od ON EXISTS (
  SELECT 1 FROM "Herbivorie".Localisation l
  WHERE l.plant_id = od.id AND l.site = s.site
)
LEFT JOIN "Herbivorie".ObsEtat oe ON EXISTS (
  SELECT 1 FROM "Herbivorie".Localisation l
  WHERE l.plant_id = oe.id AND l.site = s.site
)
LEFT JOIN "Herbivorie".ObsFloraison ofl ON EXISTS (
  SELECT 1 FROM "Herbivorie".Localisation l
  WHERE l.plant_id = ofl.id AND l.site = s.site
)
WHERE s.site = 'MF'
GROUP BY s.site, s.nom;

\echo
\echo Rejets (données invalides) :
SELECT
  flux,
  COUNT(*) AS nb_rejets,
  string_agg(DISTINCT motif, ' ; ') AS motifs
FROM "Herbivorie_Staging".Rejets
WHERE ligne->>'site' = 'MF' OR ligne->>'site_id' = 'MF'
GROUP BY flux
ORDER BY nb_rejets DESC;


\echo
\echo ============================================================================
\echo INTÉGRATION ÉQUIPE 63 TERMINÉE
\echo ============================================================================
\echo
\echo Résumé du flux :
\echo   CSV → Schéma temporaire → Herbivorie_Staging → Tables de production
\echo
\echo Le schéma temporaire standard "Herbivorie_Temp" peut être détruit si souhaité.
\echo Le script reste réutilisable pour intégrer d'autres équipes.
\echo ============================================================================

