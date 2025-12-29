/*
-- ============================================================================
-- Herbivorie_test_performance.sql
-- ---------------------------------------------------------------------------
-- Mesures de performance des requêtes critiques (R1 → R6).
-- À exécuter AVANT et APRÈS la création des index pour comparer les plans.
--
-- Utilisation :
--   1. SET search_path TO "Herbivorie";
--   2. Exécuter ce script (pgAdmin, psql, DBeaver, ...).
--   3. Relever temps d'exécution, type de scan, buffers.
-- ============================================================================
*/

SET search_path TO "Herbivorie";

-- Activer les statistiques de temps si vous utilisez psql :
-- \timing on

SELECT 'R1 - Liste des plants d''une placette' AS info;
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    pla.id,
    pla.parcelle,
    pla.date_localisation,
    pla.note_identite
FROM Plant_Localisation_Actuelle pla
WHERE pla.placette = 'A0'
ORDER BY pla.parcelle, pla.id;

SELECT 'R2 - Historique complet d''un plant (dimensions + états)' AS info;
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    p.id,
    'Dimension' AS type_obs,
    d.date,
    d.longueur::TEXT AS valeur1,
    d.largeur::TEXT AS valeur2
FROM Plant p
LEFT JOIN ObsDimension d ON p.id = d.id
WHERE p.id = 'MMA0001'

UNION ALL

SELECT
    p.id,
    'Etat' AS type_obs,
    e.date,
    e.etat AS valeur1,
    NULL AS valeur2
FROM Plant p
LEFT JOIN ObsEtat e ON p.id = e.id
WHERE p.id = 'MMA0001'
ORDER BY date;

SELECT 'R3 - Conditions météo sur une période' AS info;
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    t.date,
    t.temp_min,
    t.temp_max,
    h.hum_min,
    h.hum_max
FROM ObsTemperature t
LEFT JOIN ObsHumidite h ON t.date = h.date
WHERE t.date BETWEEN DATE '2024-03-01' AND DATE '2024-08-31'
ORDER BY t.date;

SELECT 'R4 - Distribution des plants par peuplement' AS info;
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    peu.peuplement,
    peu.description,
    COUNT(pla.id) AS nb_plants
FROM Peuplement peu
JOIN Placette_Base pb ON peu.peuplement = pb.peuplement
JOIN Plant_Localisation_Actuelle pla
  ON pla.site = pb.site AND pla.zone = pb.zone AND pla.placette = pb.plac
GROUP BY peu.peuplement, peu.description
ORDER BY nb_plants DESC;

SELECT 'R5 - Plants sans observations récentes' AS info;
EXPLAIN (ANALYZE, BUFFERS)
WITH ref AS (SELECT DATE '2024-12-31' AS ref_date)
SELECT
    p.id,
    pla.placette,
    pla.parcelle,
    p.date_identification
FROM Plant p
JOIN Plant_Localisation_Actuelle pla ON p.id = pla.id,
ref
WHERE p.date_identification >= ref.ref_date - INTERVAL '90 days'
  AND NOT EXISTS (
      SELECT 1 FROM ObsDimension d
      WHERE d.id = p.id
        AND d.date >= ref.ref_date - INTERVAL '30 days'
  )
ORDER BY p.date_identification DESC
LIMIT 20;

SELECT 'R6 - Évolution des dimensions d''un plant' AS info;
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    d.id,
    d.date,
    d.longueur,
    d.largeur,
    (d.longueur * d.largeur) AS surface_approx
FROM ObsDimension d
WHERE d.id = 'MMA0001'
ORDER BY d.date;

-- \timing off

/*
Notes :

- Noter pour chaque requête : temps total, type de scan, utilisation des buffers.
- Réexécuter ce script après l'application des index pour comparer les plans.
*/

-- ============================================================================
-- Fin du script
-- ============================================================================

