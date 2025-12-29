-- ============================================================================
-- TESTS DE REQUÊTES DWH - HERBIVORIE
-- ============================================================================
-- Script de test pour vérifier les données du DWH et tester les vues analytiques
-- ============================================================================

-- ============================================================================
-- TESTS DE REQUÊTES DWH
-- ============================================================================

-- ============================================================================
-- 1. VÉRIFICATION DES DIMENSIONS
-- ============================================================================

-- === 1. Vérification des dimensions ===

-- Nombre de dates dans dim_date :
SELECT COUNT(*) AS nb_dates FROM "Herbivorie_DWH".dim_date;

-- Nombre de sites dans dim_site :
SELECT COUNT(*) AS nb_sites FROM "Herbivorie_DWH".dim_site;

-- Nombre de plants dans dim_plant :
SELECT COUNT(*) AS nb_plants FROM "Herbivorie_DWH".dim_plant;

-- Nombre de types d'observation dans dim_observation_type :
SELECT COUNT(*) AS nb_types FROM "Herbivorie_DWH".dim_observation_type;

-- Nombre de stations météo dans dim_meteo :
SELECT COUNT(*) AS nb_stations FROM "Herbivorie_DWH".dim_meteo;

-- Liste des sites avec leurs placettes :
SELECT
  site_code,
  zone_code,
  placette_code,
  peuplement,
  description
FROM "Herbivorie_DWH".dim_site
ORDER BY site_code, zone_code, placette_code
LIMIT 20;

-- ============================================================================
-- 2. STATISTIQUES PAR SITE
-- ============================================================================

-- === 2. Statistiques par site ===

-- Nombre d'observations par site :
SELECT
  ds.site_code,
  COUNT(DISTINCT fo.observation_id) AS nb_observations,
  COUNT(DISTINCT fo.plant_key) AS nb_plants_observes,
  MIN(dd.date_value) AS premiere_observation,
  MAX(dd.date_value) AS derniere_observation
FROM "Herbivorie_DWH".fait_observation fo
JOIN "Herbivorie_DWH".dim_site ds ON fo.site_key = ds.site_id
JOIN "Herbivorie_DWH".dim_date dd ON fo.date_key = dd.date_id
GROUP BY ds.site_code
ORDER BY ds.site_code;

-- Nombre de floraisons par site :
SELECT
  ds.site_code,
  COUNT(DISTINCT ff.floraison_id) AS nb_floraisons,
  COUNT(DISTINCT ff.plant_key) AS nb_plants_en_fleur
FROM "Herbivorie_DWH".fait_floraison ff
JOIN "Herbivorie_DWH".dim_site ds ON ff.site_key = ds.site_id
GROUP BY ds.site_code
ORDER BY ds.site_code;

-- ============================================================================
-- 3. STATISTIQUES PAR PLANT
-- ============================================================================

-- === 3. Statistiques par plant ===
 SET search_path TO "Herbivorie";
-- Top 10 des plants avec le plus d'observations :
SELECT
  dp.plant_id,
  ds.site_code,
  ds.zone_code,
  ds.placette_code,
  COUNT(fo.observation_id) AS nb_observations,
  MIN(dd.date_value) AS premiere_observation,
  MAX(dd.date_value) AS derniere_observation
FROM "Herbivorie_DWH".fait_observation fo
JOIN "Herbivorie_DWH".dim_plant dp ON fo.plant_key = dp.plant_key
JOIN "Herbivorie_DWH".dim_site ds ON fo.site_key = ds.site_id
JOIN "Herbivorie_DWH".dim_date dd ON fo.date_key = dd.date_id
GROUP BY dp.plant_id, ds.site_code, ds.zone_code, ds.placette_code
ORDER BY nb_observations DESC
LIMIT 10;

-- ============================================================================
-- 4. STATISTIQUES MÉTÉOROLOGIQUES
-- ============================================================================

-- === 4. Statistiques météorologiques ===

-- Statistiques météo par mois :
SELECT
  dd.annee,
  dd.mois,
  COUNT(DISTINCT fmj.meteo_id) AS nb_jours_meteo,
  AVG(fmj.temp_min) AS temp_min_moyenne,
  AVG(fmj.temp_max) AS temp_max_moyenne,
  AVG(fmj.humidite_min) AS hum_min_moyenne,
  AVG(fmj.humidite_max) AS hum_max_moyenne
FROM "Herbivorie_DWH".fait_meteo_jour fmj
JOIN "Herbivorie_DWH".dim_date dd ON fmj.date_key = dd.date_id
GROUP BY dd.annee, dd.mois
ORDER BY dd.annee, dd.mois;

-- ============================================================================
-- 5. UTILISATION DES VUES ANALYTIQUES
-- ============================================================================

-- === 5. Utilisation des vues analytiques ===

-- Vue v_observations_consolidees (échantillon) :
SELECT
  site_code,
  zone_code,
  placette_code,
  plant_id,
  date_observation,
  type_observation,
  longueur_mm,
  largeur_mm,
  etat_code
FROM "Herbivorie_DWH".v_observations_consolidees
ORDER BY date_observation DESC
LIMIT 10;

-- Vue v_stats_sites :
SELECT * FROM "Herbivorie_DWH".v_stats_sites
ORDER BY site_code;

-- Vue v_stats_meteo (échantillon) :
SELECT * FROM "Herbivorie_DWH".v_stats_meteo
ORDER BY date DESC
LIMIT 10;

-- ============================================================================
-- 6. ANALYSES CROISÉES
-- ============================================================================

-- === 6. Analyses croisées ===

-- Corrélation observations / météo (par mois) :
SELECT
  dd.annee,
  dd.mois,
  COUNT(DISTINCT fo.observation_id) AS nb_observations,
  AVG(fmj.temp_max) AS temp_max_moyenne,
  AVG(fmj.humidite_max) AS hum_max_moyenne
FROM "Herbivorie_DWH".fait_observation fo
JOIN "Herbivorie_DWH".dim_date dd ON fo.date_key = dd.date_id
LEFT JOIN "Herbivorie_DWH".fait_meteo_jour fmj ON fo.date_key = fmj.date_key
GROUP BY dd.annee, dd.mois
ORDER BY dd.annee, dd.mois;

-- Distribution des observations par type :
SELECT
  dot.code,
  dot.description,
  COUNT(fo.observation_id) AS nb_observations
FROM "Herbivorie_DWH".fait_observation fo
LEFT JOIN "Herbivorie_DWH".dim_observation_type dot ON fo.observation_type_key = dot.observation_type_key
GROUP BY dot.code, dot.description
ORDER BY nb_observations DESC;

-- ============================================================================
-- 7. REQUÊTES COMPLEXES
-- ============================================================================

-- === 7. Requêtes complexes ===

-- Plants avec floraison et leurs observations de dimension :
SELECT
  dp.plant_id,
  ds.site_code,
  COUNT(DISTINCT ff.floraison_id) AS nb_floraisons,
  COUNT(DISTINCT fo.observation_id) AS nb_observations_dimension,
  AVG(fo.longueur_mm) AS longueur_moyenne,
  AVG(fo.largeur_mm) AS largeur_moyenne
FROM "Herbivorie_DWH".dim_plant dp
LEFT JOIN "Herbivorie_DWH".fait_floraison ff ON dp.plant_key = ff.plant_key
LEFT JOIN "Herbivorie_DWH".fait_observation fo ON dp.plant_key = fo.plant_key
LEFT JOIN "Herbivorie_DWH".dim_site ds ON ff.site_key = ds.site_id
WHERE ff.floraison_id IS NOT NULL
GROUP BY dp.plant_id, ds.site_code
HAVING COUNT(DISTINCT ff.floraison_id) > 0
ORDER BY nb_floraisons DESC, nb_observations_dimension DESC
LIMIT 10;

-- Évolution des observations dans le temps (par semaine) :
SELECT
  dd.annee,
  dd.semaine,
  COUNT(DISTINCT fo.observation_id) AS nb_observations,
  COUNT(DISTINCT fo.plant_key) AS nb_plants_observes
FROM "Herbivorie_DWH".fait_observation fo
JOIN "Herbivorie_DWH".dim_date dd ON fo.date_key = dd.date_id
GROUP BY dd.annee, dd.semaine
ORDER BY dd.annee, dd.semaine;

-- ============================================================================
-- 8. VÉRIFICATIONS DE COHÉRENCE
-- ============================================================================

-- === 8. Vérifications de cohérence ===

-- Vérification : Observations sans plant correspondant :
SELECT COUNT(*) AS nb_observations_orphelines
FROM "Herbivorie_DWH".fait_observation fo
WHERE NOT EXISTS (
  SELECT 1 FROM "Herbivorie_DWH".dim_plant dp
  WHERE dp.plant_key = fo.plant_key
);

-- Vérification : Floraisons sans plant correspondant :
SELECT COUNT(*) AS nb_floraisons_orphelines
FROM "Herbivorie_DWH".fait_floraison ff
WHERE NOT EXISTS (
  SELECT 1 FROM "Herbivorie_DWH".dim_plant dp
  WHERE dp.plant_key = ff.plant_key
);

-- Vérification : Observations sans site correspondant :
SELECT COUNT(*) AS nb_observations_sans_site
FROM "Herbivorie_DWH".fait_observation fo
WHERE NOT EXISTS (
  SELECT 1 FROM "Herbivorie_DWH".dim_site ds
  WHERE ds.site_id = fo.site_key
);

-- ============================================================================
-- 9. RÉSUMÉ GLOBAL
-- ============================================================================

-- === 9. Résumé global ===

SELECT
  'Dimensions' AS categorie,
  (SELECT COUNT(*) FROM "Herbivorie_DWH".dim_date) AS dim_date,
  (SELECT COUNT(*) FROM "Herbivorie_DWH".dim_site) AS dim_site,
  (SELECT COUNT(*) FROM "Herbivorie_DWH".dim_plant) AS dim_plant,
  (SELECT COUNT(*) FROM "Herbivorie_DWH".dim_observation_type) AS dim_observation_type,
  (SELECT COUNT(*) FROM "Herbivorie_DWH".dim_meteo) AS dim_meteo
UNION ALL
SELECT
  'Faits' AS categorie,
  (SELECT COUNT(*) FROM "Herbivorie_DWH".fait_observation) AS fait_observation,
  (SELECT COUNT(*) FROM "Herbivorie_DWH".fait_floraison) AS fait_floraison,
  (SELECT COUNT(*) FROM "Herbivorie_DWH".fait_meteo_jour) AS fait_meteo_jour,
  NULL AS dim_observation_type,
  NULL AS dim_meteo;

-- ============================================================================
-- TESTS TERMINÉS
-- ============================================================================

