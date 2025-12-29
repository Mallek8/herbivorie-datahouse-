/*
===============================================================================
Herbivorie_DWH - Chargement du modèle dimensionnel
-----------------------------------------------------------------------------
Ce script :
  1. Alimente les dimensions (dim_date, dim_site, dim_plant, dim_observation_type, dim_meteo).
  2. Recharge les faits (fait_observation, fait_floraison, fait_meteo_jour).
  3. Expose une procédure Load_DWH() à appeler après l'ELT opérationnel.
-----------------------------------------------------------------------------
*/
/*
===============================================================================
Herbivorie_DWH - Chargement du modèle dimensionnel
-----------------------------------------------------------------------------
Ce script :
  1. Alimente les dimensions (dim_date, dim_site, dim_plant, dim_observation_type, dim_meteo).
  2. Recharge les faits (fait_observation, fait_floraison, fait_meteo_jour).
  3. Expose une procédure Load_DWH() à appeler après l'ELT opérationnel.
-----------------------------------------------------------------------------
*/

CREATE OR REPLACE PROCEDURE "Herbivorie_DWH".Load_DWH()
LANGUAGE plpgsql AS
$$
DECLARE
  v_start TIMESTAMP := clock_timestamp();
  v_count INTEGER;
BEGIN
  RAISE NOTICE '=== DÉBUT DU CHARGEMENT DWH ===';
  -- DIM DATE
  INSERT INTO "Herbivorie_DWH".dim_date (date_value, annee, mois, jour, semaine, trimestre, saison)
  SELECT DISTINCT
    d::date,
    EXTRACT(YEAR FROM d)::int,
    EXTRACT(MONTH FROM d)::int,
    EXTRACT(DAY FROM d)::int,
    EXTRACT(WEEK FROM d)::int,
    EXTRACT(QUARTER FROM d)::int,
    CASE
      WHEN EXTRACT(MONTH FROM d) IN (12,1,2) THEN 'HIVER'
      WHEN EXTRACT(MONTH FROM d) IN (3,4,5) THEN 'PRINTEMPS'
      WHEN EXTRACT(MONTH FROM d) IN (6,7,8) THEN 'ETE'
      ELSE 'AUTOMNE'
    END
  FROM (
    SELECT date_identification AS d FROM "Herbivorie".Plant WHERE date_identification IS NOT NULL
    UNION SELECT date AS d FROM "Herbivorie".ObsDimension WHERE date IS NOT NULL
    UNION SELECT date AS d FROM "Herbivorie".ObsEtat WHERE date IS NOT NULL
    UNION SELECT date AS d FROM "Herbivorie".ObsFloraison WHERE date IS NOT NULL
    UNION SELECT date AS d FROM "Herbivorie_METEO".ObsTemperature WHERE date IS NOT NULL
    UNION SELECT date_debut AS d FROM "Herbivorie".Localisation WHERE date_debut IS NOT NULL
    UNION SELECT date AS d FROM "Herbivorie".Placette_Base WHERE date IS NOT NULL
  ) src
  WHERE d IS NOT NULL
  ON CONFLICT (date_value) DO NOTHING;
  SELECT COUNT(*) INTO v_count FROM "Herbivorie_DWH".dim_date;
  RAISE NOTICE 'dim_date: % dates chargées', v_count;

  -- DIM SITE
  INSERT INTO "Herbivorie_DWH".dim_site (site_code, zone_code, placette_code, peuplement, description)
  SELECT DISTINCT
    pb.site::text,
    pb.zone::text,
    pb.plac::text,
    pb.peuplement::text,
    COALESCE(p.description, 'Placette importée du modèle opérationnel')
  FROM "Herbivorie".Placette_Base pb
  LEFT JOIN "Herbivorie".Peuplement p ON pb.peuplement = p.peuplement
  ON CONFLICT (site_code, zone_code, placette_code) DO NOTHING;
  SELECT COUNT(*) INTO v_count FROM "Herbivorie_DWH".dim_site;
  RAISE NOTICE 'dim_site: % placettes chargées', v_count;

  -- DIM PLANT
  INSERT INTO "Herbivorie_DWH".dim_plant (plant_id, parcelle, date_identification, note)
  SELECT
    plant.id::text,
    pla.parcelle::text,
    plant.date_identification,
    COALESCE(pla.note_localisation, plant.note, '')
  FROM "Herbivorie".Plant plant
  LEFT JOIN "Herbivorie".Plant_Localisation_Actuelle pla ON plant.id = pla.id
  ON CONFLICT (plant_id) DO NOTHING;
  SELECT COUNT(*) INTO v_count FROM "Herbivorie_DWH".dim_plant;
  RAISE NOTICE 'dim_plant: % plants chargés', v_count;

  -- DIM TYPE OBS
  INSERT INTO "Herbivorie_DWH".dim_observation_type (code, description)
  VALUES
    ('DIMENSION', 'Mesure des feuilles'),
    ('FLORAISON', 'Observation de floraison'),
    ('ETAT', 'Evaluation de l''état du plant')
  ON CONFLICT (code) DO NOTHING;
  SELECT COUNT(*) INTO v_count FROM "Herbivorie_DWH".dim_observation_type;
  RAISE NOTICE 'dim_observation_type: % types chargés', v_count;

  -- DIM METEO
  INSERT INTO "Herbivorie_DWH".dim_meteo (station_code, note)
  VALUES ('HP_01', 'Station Mont Mégantic (simulation)')
  ON CONFLICT (station_code) DO NOTHING;
  SELECT COUNT(*) INTO v_count FROM "Herbivorie_DWH".dim_meteo;
  RAISE NOTICE 'dim_meteo: % stations chargées', v_count;

  -- Nettoyage des faits
  TRUNCATE TABLE "Herbivorie_DWH".fait_observation,
                    "Herbivorie_DWH".fait_floraison,
                    "Herbivorie_DWH".fait_meteo_jour;

  -- Fait Observation (DIMENSION + ETAT)
  INSERT INTO "Herbivorie_DWH".fait_observation
  (date_key, site_key, plant_key, observation_type_key, longueur_mm, largeur_mm, etat_code, note)
  SELECT
    dd.date_id,
    ds.site_id,
    dp.plant_key,
    dot.observation_type_key,
    obs.longueur,
    obs.largeur,
    obs.etat::text,
    obs.note
  FROM (
    SELECT id, date, longueur, largeur, NULL::Etat_id AS etat, note, 'DIMENSION' AS type_obs
    FROM "Herbivorie".ObsDimension
    UNION ALL
    SELECT id, date, NULL, NULL, etat, note, 'ETAT'
    FROM "Herbivorie".ObsEtat
  ) obs
  JOIN "Herbivorie_DWH".dim_date dd ON dd.date_value = obs.date
  JOIN "Herbivorie".Plant_Localisation_Actuelle pla ON pla.id = obs.id
    AND pla.site IS NOT NULL AND pla.zone IS NOT NULL AND pla.placette IS NOT NULL
  JOIN "Herbivorie_DWH".dim_site ds
    ON ds.site_code = pla.site::text AND ds.zone_code = pla.zone::text AND ds.placette_code = pla.placette::text
  JOIN "Herbivorie_DWH".dim_plant dp ON dp.plant_id = obs.id::text
  JOIN "Herbivorie_DWH".dim_observation_type dot ON dot.code = obs.type_obs;
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RAISE NOTICE 'fait_observation: % observations chargées', v_count;

  -- Fait Floraison
  INSERT INTO "Herbivorie_DWH".fait_floraison
  (date_key, site_key, plant_key, note)
  SELECT
    dd.date_id,
    ds.site_id,
    dp.plant_key,
    ofl.note
  FROM "Herbivorie".ObsFloraison ofl
  JOIN "Herbivorie_DWH".dim_date dd ON dd.date_value = ofl.date
  JOIN "Herbivorie".Plant_Localisation_Actuelle pla ON pla.id = ofl.id
    AND pla.site IS NOT NULL AND pla.zone IS NOT NULL AND pla.placette IS NOT NULL
  JOIN "Herbivorie_DWH".dim_site ds
    ON ds.site_code = pla.site::text AND ds.zone_code = pla.zone::text AND ds.placette_code = pla.placette::text
  JOIN "Herbivorie_DWH".dim_plant dp ON dp.plant_id = ofl.id::text;
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RAISE NOTICE 'fait_floraison: % floraisons chargées', v_count;

  -- Fait Météo
  INSERT INTO "Herbivorie_DWH".fait_meteo_jour
  (date_key, meteo_key, temp_min, temp_max, humidite_min, humidite_max,
   vent_min, vent_max, pres_min, pres_max, precipitations, note)
  SELECT
    dd.date_id,
    dm.meteo_key,
    ot.temp_min,
    ot.temp_max,
    oh.hum_min,
    oh.hum_max,
    ov.vent_min,
    ov.vent_max,
    opres.pres_min,
    opres.pres_max,
    COALESCE(
      string_agg(tp.libelle || ': ' || op.prec_tot::text || ' mm', ', ' ORDER BY tp.libelle),
      'Aucune précipitation'
    ),
    ot.note
  FROM "Herbivorie_METEO".ObsTemperature ot
  JOIN "Herbivorie_DWH".dim_date dd ON dd.date_value = ot.date
  CROSS JOIN "Herbivorie_DWH".dim_meteo dm
  LEFT JOIN "Herbivorie_METEO".ObsHumidite oh ON oh.date = ot.date
  LEFT JOIN "Herbivorie_METEO".ObsVents ov ON ov.date = ot.date
  LEFT JOIN "Herbivorie_METEO".ObsPression opres ON opres.date = ot.date
  LEFT JOIN "Herbivorie_METEO".ObsPrecipitations op ON op.date = ot.date
  LEFT JOIN "Herbivorie_METEO".TypePrecipitations tp ON tp.code = op.prec_nat
  GROUP BY dd.date_id, dm.meteo_key, ot.temp_min, ot.temp_max, ot.note,
           oh.hum_min, oh.hum_max, ov.vent_min, ov.vent_max,
           opres.pres_min, opres.pres_max;
  GET DIAGNOSTICS v_count = ROW_COUNT;
  RAISE NOTICE 'fait_meteo_jour: % jours météo chargés', v_count;

  RAISE NOTICE 'Herbivorie_DWH chargé (%.2f s).', EXTRACT(EPOCH FROM clock_timestamp() - v_start);
  RAISE NOTICE '=== FIN DU CHARGEMENT DWH ===';
EXCEPTION
  WHEN OTHERS THEN
    RAISE EXCEPTION 'Erreur lors du chargement DWH: % (SQLSTATE: %)', SQLERRM, SQLSTATE;
END;
$$;

COMMENT ON PROCEDURE "Herbivorie_DWH".Load_DWH() IS
  'Charge le modèle dimensionnel (DWH) depuis les tables de production. Alimente les dimensions (dim_date, dim_site, dim_plant, dim_observation_type, dim_meteo) et les faits (fait_observation, fait_floraison, fait_meteo_jour). À appeler après l''exécution de ELT_Global().';


CALL "Herbivorie_DWH".Load_DWH();

SELECT * FROM "Herbivorie_DWH".dim_meteo;