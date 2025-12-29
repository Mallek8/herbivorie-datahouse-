SET search_path TO "Herbivorie";

/*
===============================================================================
Herbivorie_DWH - Vues analytiques
-----------------------------------------------------------------------------
*/

SET search_path TO "Herbivorie_DWH";

CREATE OR REPLACE VIEW v_observations_consolidees AS
SELECT
  fo.observation_id,
  dd.date_value,
  ds.site_code,
  ds.zone_code,
  ds.placette_code,
  dp.plant_id,
  dot.code AS type_observation,
  fo.longueur_mm,
  fo.largeur_mm,
  fo.etat_code,
  fo.note
FROM fait_observation fo
JOIN dim_date dd ON dd.date_id = fo.date_key
JOIN dim_site ds ON ds.site_id = fo.site_key
JOIN dim_plant dp ON dp.plant_key = fo.plant_key
JOIN dim_observation_type dot ON dot.observation_type_key = fo.observation_type_key;

CREATE OR REPLACE VIEW v_stats_meteo AS
SELECT
  dd.date_value,
  fm.temp_min,
  fm.temp_max,
  fm.humidite_min,
  fm.humidite_max,
  fm.vent_min,
  fm.vent_max,
  fm.pres_min,
  fm.pres_max,
  fm.precipitations
FROM fait_meteo_jour fm
JOIN dim_date dd ON dd.date_id = fm.date_key;

CREATE OR REPLACE VIEW v_stats_sites AS
SELECT
  ds.site_code,
  COUNT(DISTINCT dp.plant_id) AS nb_plants,
  COUNT(DISTINCT CASE WHEN dot.code = 'DIMENSION' THEN fo.observation_id END) AS obs_dimension,
  COUNT(DISTINCT CASE WHEN dot.code = 'ETAT' THEN fo.observation_id END) AS obs_etat,
  COUNT(DISTINCT ff.floraison_id) AS nb_floraisons
FROM dim_site ds
LEFT JOIN fait_observation fo ON fo.site_key = ds.site_id
LEFT JOIN dim_observation_type dot ON dot.observation_type_key = fo.observation_type_key
LEFT JOIN dim_plant dp ON dp.plant_key = fo.plant_key
LEFT JOIN fait_floraison ff ON ff.site_key = ds.site_id
GROUP BY ds.site_code;

