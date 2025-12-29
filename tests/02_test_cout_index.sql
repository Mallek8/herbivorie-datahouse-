/*
-- ============================================================================
-- Herbivorie_test_cout_index.sql
-- ---------------------------------------------------------------------------
-- Mesure le coût (temps) des opérations d'insertion / mise à jour.
-- Peut être exécuté AVANT et APRÈS la création d'index pour comparer l'impact.
--
-- Le script insère temporairement des données de test, mesure le temps cumulé
-- et nettoie automatiquement les lignes ajoutées.
-- ============================================================================
*/

SET search_path TO "Herbivorie";

DO $$
DECLARE
  v_start TIMESTAMP;
  v_elapsed INTERVAL;
  v_ref_site Site_id;
  v_ref_zone Zone_id;
  v_ref_placette Placette_id;
BEGIN
  RAISE NOTICE '=== TEST COÛT INDEX - DÉBUT ===';

  -- Sélectionne une placette existante pour respecter les contraintes FK
  SELECT site, zone, plac
  INTO v_ref_site, v_ref_zone, v_ref_placette
  FROM Placette_Base
  ORDER BY site, zone, plac
  LIMIT 1;

  IF v_ref_site IS NULL THEN
    RAISE EXCEPTION 'Aucune placette disponible dans Placette_Base. Charger la BDE avant de lancer le test.';
  END IF;

  DROP TABLE IF EXISTS tmp_perf_plants;
  CREATE TEMP TABLE tmp_perf_plants(id TEXT PRIMARY KEY);

  -- ------------------------------------------------------------------------
  -- Insertion de 100 plants
  -- ------------------------------------------------------------------------
  v_start := clock_timestamp();
  WITH to_insert AS (
    SELECT
      format('MMA%04s', 9000 + seq) AS id,
      v_ref_site AS site,
      v_ref_zone AS zone,
      v_ref_placette AS placette,
      (seq % 100)::Parcelle AS parcelle,
      (DATE '2024-09-01' + seq) AS date_loc,
      format('Perf plant %s', seq) AS note_loc
    FROM generate_series(1, 100) AS seq
  ),
  ins_plants AS (
    INSERT INTO Plant (id, date_identification, note)
    SELECT id, date_loc, note_loc
    FROM to_insert
    RETURNING id
  ),
  ins_loc AS (
    INSERT INTO Localisation (plant_id, site, zone, placette, parcelle, date_debut, note)
    SELECT id, site, zone, placette, parcelle, date_loc, note_loc
    FROM to_insert
    RETURNING plant_id
  )
  INSERT INTO tmp_perf_plants(id)
  SELECT id FROM ins_plants;
  v_elapsed := clock_timestamp() - v_start;
  RAISE NOTICE 'INSERT Plant (100) : % ms', EXTRACT(MILLISECOND FROM v_elapsed);

  -- ------------------------------------------------------------------------
  -- Insertion de 200 observations de dimensions (2 par plant)
  -- ------------------------------------------------------------------------
  v_start := clock_timestamp();
  INSERT INTO ObsDimension (id, date, longueur, largeur, note)
  SELECT
    tp.id,
    DATE '2024-09-10' + (obs_idx * 5),
    30 + ((abs(hashtext(tp.id || obs_idx::text)) % 40)),
    20 + ((abs(hashtext(tp.id || 'L' || obs_idx::text)) % 30)),
    format('Perf dimension %s-%s', tp.id, obs_idx)
  FROM tmp_perf_plants tp
  CROSS JOIN generate_series(1, 2) AS obs_idx;
  v_elapsed := clock_timestamp() - v_start;
  RAISE NOTICE 'INSERT ObsDimension (200) : % ms', EXTRACT(MILLISECOND FROM v_elapsed);

  -- ------------------------------------------------------------------------
  -- Insertion de 100 observations d'état (1 par plant)
  -- ------------------------------------------------------------------------
  v_start := clock_timestamp();
  WITH etats AS (
    SELECT ARRAY_AGG(etat ORDER BY etat) AS arr
    FROM Etat
  )
  INSERT INTO ObsEtat (id, date, etat, note)
  SELECT
    tp.id,
    DATE '2024-09-20',
    et.arr[1 + (abs(hashtext(tp.id)) % GREATEST(1, array_length(et.arr, 1)))],
    format('Perf état %s', tp.id)
  FROM tmp_perf_plants tp
  CROSS JOIN etats et;
  v_elapsed := clock_timestamp() - v_start;
  RAISE NOTICE 'INSERT ObsEtat (100) : % ms', EXTRACT(MILLISECOND FROM v_elapsed);

  -- ------------------------------------------------------------------------
  -- Mise à jour de 50 plants
  -- ------------------------------------------------------------------------
  v_start := clock_timestamp();
  UPDATE Plant
  SET note = note || ' (maj)'
  WHERE id IN (
    SELECT id FROM tmp_perf_plants ORDER BY id LIMIT 50
  );
  v_elapsed := clock_timestamp() - v_start;
  RAISE NOTICE 'UPDATE Plant (50) : % ms', EXTRACT(MILLISECOND FROM v_elapsed);

  -- ------------------------------------------------------------------------
  -- Nettoyage (suppression des données de test)
  -- ------------------------------------------------------------------------
  DELETE FROM ObsEtat WHERE id IN (SELECT id FROM tmp_perf_plants);
  DELETE FROM ObsDimension WHERE id IN (SELECT id FROM tmp_perf_plants);
  DELETE FROM Localisation WHERE plant_id IN (SELECT id FROM tmp_perf_plants);
  DELETE FROM Plant WHERE id IN (SELECT id FROM tmp_perf_plants);

  RAISE NOTICE '=== TEST COÛT INDEX - FIN ===';
END;
$$;

-- ============================================================================
-- Fin du script
-- ============================================================================

