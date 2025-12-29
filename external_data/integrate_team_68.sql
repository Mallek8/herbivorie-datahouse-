-- ============================================================================
-- INTÉGRATION DES DONNÉES ÉQUIPE 68 - MÉTHODE 3
-- ============================================================================
-- Ce script transforme les données de l'équipe 68 depuis le schéma temporaire
-- vers le format standardisé, puis exécute l'ELT pour valider et intégrer
-- (données correctes → Production, incorrectes → Rejets)
--
-- PRÉREQUIS : 
--   1. Le schéma temporaire "Herbivorie_Temp" doit exister
--   2. Les tables temp_*_68 doivent être créées
--   3. Les données doivent être chargées dans ces tables temporaires
--
-- FLUX : Schéma temporaire → Herbivorie_Staging → Tables de production
--
-- NOTE IMPORTANTE : L'équipe 68 a une structure avec :
--   - placette (placetteid déjà au format attendu)
--   - plant (seulement ID, localisation dans obsplantlocalisation)
--   - obsplantlocalisation (contient site/zone/placette pour chaque plant/date)
--   - obsobstruction, obscouverture, obsarbredominants (par placette/date)
--   - obsdimension, obsetat, obsfloraison (par plant/date)
-- ============================================================================
 SET search_path TO "Herbivorie";
\set ON_ERROR_STOP on
 SET search_path TO "Herbivorie";
\echo ============================================================================
\echo INTÉGRATION DES DONNÉES ÉQUIPE 68 - MÉTHODE 3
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
--\echo Suppression des dates existantes qui seront réinsérées...
DELETE FROM "Herbivorie_Staging".CarnetMeteo
WHERE date IN (
  SELECT DISTINCT date
  FROM "Herbivorie_Temp".temp_meteo_temp_68
  WHERE date IS NOT NULL
);
\echo Dates supprimées.
\echo

-- 1.1 : CarnetPlacette
-- Combiner placette, obstruction, couverture, arbredominants
-- Prendre la première date disponible pour chaque placette
INSERT INTO "Herbivorie_Staging".CarnetPlacette (
  site, zone, plac, peuplement, date,
  obs_F1, obs_F2, obs_C1, obs_C2, obs_T1, obs_T2,
  graminees, mousses, fougeres,
  arb_P1, arb_P2, arb_P3
)
SELECT DISTINCT ON (p.placetteid)
  UPPER(TRIM(p.siteid)) AS site,
  -- Transformer les zones à 1 caractère en zones à 2 caractères
  CASE
    WHEN LENGTH(TRIM(UPPER(p.zoneid))) = 1 THEN 'Z' || UPPER(TRIM(p.zoneid))
    ELSE UPPER(TRIM(p.zoneid))
  END AS zone,
  -- Garder le format original de la placette (placetteid)
  UPPER(TRIM(p.placetteid)) AS plac,
  -- Mapper les peuplements
  CASE
    WHEN UPPER(TRIM(p.peuplementid)) LIKE '%FEUI%' OR UPPER(TRIM(p.peuplementid)) LIKE '%FEUILLU%' THEN 'FEUI'
    WHEN UPPER(TRIM(p.peuplementid)) LIKE '%CONI%' OR UPPER(TRIM(p.peuplementid)) LIKE '%CONIF%' THEN 'CONI'
    WHEN UPPER(TRIM(p.peuplementid)) LIKE '%MIX%' THEN 'MIXT'
    WHEN UPPER(TRIM(p.peuplementid)) = 'ERHE' THEN 'FEUI'  -- Érablière à hêtre
    WHEN UPPER(TRIM(p.peuplementid)) = 'ZZZZ' THEN 'MIXT'  -- Par défaut
    ELSE 'MIXT'  -- Par défaut
  END AS peuplement,
  -- Prendre la première date disponible (depuis obstruction ou couverture)
  COALESCE(
    (SELECT MIN(date) FROM "Herbivorie_Temp".temp_obstruction_68 WHERE siteid = p.siteid AND zoneid = p.zoneid AND placetteid = p.placetteid),
    (SELECT MIN(date) FROM "Herbivorie_Temp".temp_couverture_68 WHERE siteid = p.siteid AND zoneid = p.zoneid AND placetteid = p.placetteid),
    CURRENT_DATE::TEXT
  ) AS date,
  -- Obstructions depuis obsobstruction (tauxfeuillu, tauxconifere)
  -- Calculer taux total = tauxfeuillu + tauxconifere pour obs_T
  MAX(CASE WHEN obs.hauteur = '1' THEN
    CASE
      WHEN CAST(obs.tauxfeuillu AS NUMERIC) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(obs.tauxfeuillu AS NUMERIC) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(obs.tauxfeuillu AS NUMERIC) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(obs.tauxfeuillu AS NUMERIC) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(obs.tauxfeuillu AS NUMERIC) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END
  END) AS obs_F1,
  MAX(CASE WHEN obs.hauteur = '2' THEN
    CASE
      WHEN CAST(obs.tauxfeuillu AS NUMERIC) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(obs.tauxfeuillu AS NUMERIC) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(obs.tauxfeuillu AS NUMERIC) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(obs.tauxfeuillu AS NUMERIC) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(obs.tauxfeuillu AS NUMERIC) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END
  END) AS obs_F2,
  MAX(CASE WHEN obs.hauteur = '1' THEN
    CASE
      WHEN CAST(obs.tauxconifere AS NUMERIC) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(obs.tauxconifere AS NUMERIC) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(obs.tauxconifere AS NUMERIC) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(obs.tauxconifere AS NUMERIC) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(obs.tauxconifere AS NUMERIC) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END
  END) AS obs_C1,
  MAX(CASE WHEN obs.hauteur = '2' THEN
    CASE
      WHEN CAST(obs.tauxconifere AS NUMERIC) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(obs.tauxconifere AS NUMERIC) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(obs.tauxconifere AS NUMERIC) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(obs.tauxconifere AS NUMERIC) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(obs.tauxconifere AS NUMERIC) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END
  END) AS obs_C2,
  MAX(CASE WHEN obs.hauteur = '1' THEN
    CASE
      WHEN (CAST(COALESCE(obs.tauxfeuillu, '0') AS NUMERIC) + CAST(COALESCE(obs.tauxconifere, '0') AS NUMERIC)) BETWEEN 0 AND 20 THEN 'A'
      WHEN (CAST(COALESCE(obs.tauxfeuillu, '0') AS NUMERIC) + CAST(COALESCE(obs.tauxconifere, '0') AS NUMERIC)) BETWEEN 21 AND 40 THEN 'B'
      WHEN (CAST(COALESCE(obs.tauxfeuillu, '0') AS NUMERIC) + CAST(COALESCE(obs.tauxconifere, '0') AS NUMERIC)) BETWEEN 41 AND 60 THEN 'C'
      WHEN (CAST(COALESCE(obs.tauxfeuillu, '0') AS NUMERIC) + CAST(COALESCE(obs.tauxconifere, '0') AS NUMERIC)) BETWEEN 61 AND 80 THEN 'D'
      WHEN (CAST(COALESCE(obs.tauxfeuillu, '0') AS NUMERIC) + CAST(COALESCE(obs.tauxconifere, '0') AS NUMERIC)) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END
  END) AS obs_T1,
  MAX(CASE WHEN obs.hauteur = '2' THEN
    CASE
      WHEN (CAST(COALESCE(obs.tauxfeuillu, '0') AS NUMERIC) + CAST(COALESCE(obs.tauxconifere, '0') AS NUMERIC)) BETWEEN 0 AND 20 THEN 'A'
      WHEN (CAST(COALESCE(obs.tauxfeuillu, '0') AS NUMERIC) + CAST(COALESCE(obs.tauxconifere, '0') AS NUMERIC)) BETWEEN 21 AND 40 THEN 'B'
      WHEN (CAST(COALESCE(obs.tauxfeuillu, '0') AS NUMERIC) + CAST(COALESCE(obs.tauxconifere, '0') AS NUMERIC)) BETWEEN 41 AND 60 THEN 'C'
      WHEN (CAST(COALESCE(obs.tauxfeuillu, '0') AS NUMERIC) + CAST(COALESCE(obs.tauxconifere, '0') AS NUMERIC)) BETWEEN 61 AND 80 THEN 'D'
      WHEN (CAST(COALESCE(obs.tauxfeuillu, '0') AS NUMERIC) + CAST(COALESCE(obs.tauxconifere, '0') AS NUMERIC)) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END
  END) AS obs_T2,
  -- Couvertures depuis obscouverture (taux directs)
  MAX(CASE WHEN cov.tauxgraminees IS NOT NULL AND cov.tauxgraminees != '' THEN
    CASE
      WHEN CAST(cov.tauxgraminees AS NUMERIC) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(cov.tauxgraminees AS NUMERIC) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(cov.tauxgraminees AS NUMERIC) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(cov.tauxgraminees AS NUMERIC) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(cov.tauxgraminees AS NUMERIC) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END
  END) AS graminees,
  MAX(CASE WHEN cov.tauxmousses IS NOT NULL AND cov.tauxmousses != '' THEN
    CASE
      WHEN CAST(cov.tauxmousses AS NUMERIC) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(cov.tauxmousses AS NUMERIC) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(cov.tauxmousses AS NUMERIC) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(cov.tauxmousses AS NUMERIC) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(cov.tauxmousses AS NUMERIC) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END
  END) AS mousses,
  MAX(CASE WHEN cov.tauxfougeres IS NOT NULL AND cov.tauxfougeres != '' THEN
    CASE
      WHEN CAST(cov.tauxfougeres AS NUMERIC) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(cov.tauxfougeres AS NUMERIC) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(cov.tauxfougeres AS NUMERIC) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(cov.tauxfougeres AS NUMERIC) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(cov.tauxfougeres AS NUMERIC) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END
  END) AS fougeres,
  -- Arbres dominants depuis obsarbredominants
  MAX(CASE WHEN arb.rang = '1' THEN arb.arbreid END) AS arb_P1,
  MAX(CASE WHEN arb.rang = '2' THEN arb.arbreid END) AS arb_P2,
  MAX(CASE WHEN arb.rang = '3' THEN arb.arbreid END) AS arb_P3
FROM "Herbivorie_Temp".temp_placette_68 p
LEFT JOIN "Herbivorie_Temp".temp_obstruction_68 obs
  ON p.siteid = obs.siteid AND p.zoneid = obs.zoneid AND p.placetteid = obs.placetteid
LEFT JOIN "Herbivorie_Temp".temp_couverture_68 cov
  ON p.siteid = cov.siteid AND p.zoneid = cov.zoneid AND p.placetteid = cov.placetteid
LEFT JOIN "Herbivorie_Temp".temp_arbredominants_68 arb
  ON p.siteid = arb.siteid AND p.zoneid = arb.zoneid AND p.placetteid = arb.placetteid
WHERE p.siteid IS NOT NULL
  AND p.zoneid IS NOT NULL
  AND p.placetteid IS NOT NULL
GROUP BY p.siteid, p.zoneid, p.placetteid, p.peuplementid
ON CONFLICT DO NOTHING;

--\echo Placettes transformées :
SELECT COUNT(*) FROM "Herbivorie_Staging".CarnetPlacette WHERE site IN (SELECT DISTINCT UPPER(TRIM(siteid)) FROM "Herbivorie_Temp".temp_placette_68);


-- 1.2 : CarnetPlant
-- Utiliser obsplantlocalisation pour obtenir site/zone/placette pour chaque plant
-- Prendre la localisation la plus récente (date max) pour chaque plant
INSERT INTO "Herbivorie_Staging".CarnetPlant (
  id, site, zone, placette, parcelle, date, note
)
SELECT DISTINCT ON (pl.plantid)
  UPPER(TRIM(pl.plantid)) AS id,
  UPPER(TRIM(pl.siteid)) AS site,
  -- Transformer les zones à 1 caractère
  CASE
    WHEN LENGTH(TRIM(UPPER(pl.zoneid))) = 1 THEN 'Z' || UPPER(TRIM(pl.zoneid))
    ELSE UPPER(TRIM(pl.zoneid))
  END AS zone,
  UPPER(TRIM(pl.placetteid)) AS placette,
  COALESCE(pl.parcelleid, '0') AS parcelle,
  pl.date AS date,  -- Date la plus récente (via ORDER BY)
  COALESCE(pl.note, '') AS note
FROM "Herbivorie_Temp".temp_plant_localisation_68 pl
WHERE pl.plantid IS NOT NULL
  AND pl.siteid IS NOT NULL
  AND pl.zoneid IS NOT NULL
  AND pl.placetteid IS NOT NULL
ORDER BY pl.plantid, pl.date DESC NULLS LAST
ON CONFLICT DO NOTHING;

--\echo Plants transformés :
SELECT COUNT(*) FROM "Herbivorie_Staging".CarnetPlant WHERE site IN (SELECT DISTINCT UPPER(TRIM(siteid)) FROM "Herbivorie_Temp".temp_plant_localisation_68);


-- 1.3 : CarnetObservations
-- Combiner obsdimension, obsetat, obsfloraison
INSERT INTO "Herbivorie_Staging".CarnetObservations (
  id, type_obs, longueur, largeur, etat, date, note
)
-- Observations de dimension
SELECT DISTINCT
  UPPER(TRIM(od.plantid)) AS id,
  'DIMENSION' AS type_obs,
  od.longueur AS longueur,
  od.largeur AS largeur,
  NULL AS etat,
  od.date AS date,
  COALESCE(od.note, '') AS note
FROM "Herbivorie_Temp".temp_obsdimension_68 od
WHERE od.plantid IS NOT NULL
  AND od.date IS NOT NULL
  AND od.longueur IS NOT NULL
  AND od.largeur IS NOT NULL
UNION ALL
-- Observations d'état
SELECT DISTINCT
  UPPER(TRIM(oe.plantid)) AS id,
  'ETAT' AS type_obs,
  NULL AS longueur,
  NULL AS largeur,
  -- Mapper les états équipe 68 (O, B, C, etc.)
  CASE
    WHEN UPPER(TRIM(oe.etat)) = 'O' THEN 'A'  -- Vivante → Dormance
    WHEN UPPER(TRIM(oe.etat)) = 'B' THEN 'B'  -- Broutée → Croissance
    WHEN UPPER(TRIM(oe.etat)) = 'C' THEN 'C'  -- Cassée → Sénescent
    WHEN UPPER(TRIM(oe.etat)) IN ('A', 'B', 'C') THEN UPPER(TRIM(oe.etat))
    ELSE NULL
  END AS etat,
  oe.date AS date,
  COALESCE(oe.note, '') AS note
FROM "Herbivorie_Temp".temp_obsetat_68 oe
WHERE oe.plantid IS NOT NULL
  AND oe.date IS NOT NULL
  AND oe.etat IS NOT NULL
UNION ALL
-- Observations de floraison (seulement si typefloraison != 'NA')
SELECT DISTINCT
  UPPER(TRIM(of.plantid)) AS id,
  'FLORAISON' AS type_obs,
  NULL AS longueur,
  NULL AS largeur,
  NULL AS etat,
  of.date AS date,
  COALESCE(of.note, '') AS note
FROM "Herbivorie_Temp".temp_obsfloraison_68 of
WHERE of.plantid IS NOT NULL
  AND of.date IS NOT NULL
  AND (of.typefloraison IS NULL OR UPPER(TRIM(of.typefloraison)) != 'NA')
ON CONFLICT DO NOTHING;

--\echo Observations transformées :
SELECT COUNT(*) FROM "Herbivorie_Staging".CarnetObservations
WHERE id IN (SELECT DISTINCT UPPER(TRIM(plantid)) FROM "Herbivorie_Temp".temp_obsdimension_68
             UNION SELECT DISTINCT UPPER(TRIM(plantid)) FROM "Herbivorie_Temp".temp_obsetat_68
             UNION SELECT DISTINCT UPPER(TRIM(plantid)) FROM "Herbivorie_Temp".temp_obsfloraison_68);
\echo

-- 1.4 : CarnetMeteo
-- Agréger les données météo par date (combiner température et humidité)
-- NOTE : Les valeurs peuvent être décimales, on les arrondit vers l'entier le plus proche
INSERT INTO "Herbivorie_Staging".CarnetMeteo (
  temp_min, temp_max, hum_min, hum_max, vent_min, vent_max, pres_min, pres_max, prec_tot, prec_nat, date, note
)
SELECT DISTINCT ON (COALESCE(tt.date, th.date))
  MIN(CASE WHEN tt.temperaturemin IS NOT NULL AND tt.temperaturemin != '' THEN ROUND(CAST(tt.temperaturemin AS NUMERIC))::INTEGER END)::TEXT AS temp_min,
  MAX(CASE WHEN tt.temperaturemax IS NOT NULL AND tt.temperaturemax != '' THEN ROUND(CAST(tt.temperaturemax AS NUMERIC))::INTEGER END)::TEXT AS temp_max,
  MIN(CASE WHEN th.humiditemin IS NOT NULL AND th.humiditemin != '' THEN ROUND(CAST(th.humiditemin AS NUMERIC))::INTEGER END)::TEXT AS hum_min,
  MAX(CASE WHEN th.humiditemax IS NOT NULL AND th.humiditemax != '' THEN ROUND(CAST(th.humiditemax AS NUMERIC))::INTEGER END)::TEXT AS hum_max,
  NULL::TEXT AS vent_min,
  NULL::TEXT AS vent_max,
  NULL::TEXT AS pres_min,
  NULL::TEXT AS pres_max,
  NULL::TEXT AS prec_tot,
  NULL::TEXT AS prec_nat,
  COALESCE(tt.date, th.date) AS date,
  string_agg(DISTINCT COALESCE(NULLIF(tt.note, ''), NULLIF(th.note, ''), ''), ' ; ') FILTER (WHERE COALESCE(tt.note, th.note) IS NOT NULL) AS note
FROM "Herbivorie_Temp".temp_meteo_temp_68 tt
FULL OUTER JOIN "Herbivorie_Temp".temp_meteo_hum_68 th
  ON tt.siteid = th.siteid AND tt.zoneid = th.zoneid AND tt.date = th.date
WHERE COALESCE(tt.date, th.date) IS NOT NULL
GROUP BY COALESCE(tt.date, th.date)
ON CONFLICT DO NOTHING;

--\echo Données météo transformées :
SELECT COUNT(*) FROM "Herbivorie_Staging".CarnetMeteo
WHERE date IN (SELECT DISTINCT date FROM "Herbivorie_Temp".temp_meteo_temp_68 WHERE date IS NOT NULL
               UNION SELECT DISTINCT date FROM "Herbivorie_Temp".temp_meteo_hum_68 WHERE date IS NOT NULL);
\echo

-- ============================================================================
-- ÉTAPE 2 : CRÉER LES RÉFÉRENTIELS MANQUANTS
-- ============================================================================

\echo
\echo === Étape 2 : Création des référentiels manquants ===
\echo

-- Déterminer le code du site (peut être S01, S99, etc.)
DO $$
DECLARE
  v_site_code TEXT;
  v_site_nom TEXT;
BEGIN
  -- Trouver le site le plus fréquent (exclure S99 qui est virtuel)
  SELECT siteid INTO v_site_code
  FROM "Herbivorie_Temp".temp_placette_68
  WHERE siteid IS NOT NULL AND siteid != 'S99'
  GROUP BY siteid
  ORDER BY COUNT(*) DESC
  LIMIT 1;

  IF v_site_code IS NULL THEN
    SELECT siteid INTO v_site_code
    FROM "Herbivorie_Temp".temp_plant_localisation_68
    WHERE siteid IS NOT NULL AND siteid != 'S99'
    GROUP BY siteid
    ORDER BY COUNT(*) DESC
    LIMIT 1;
  END IF;

  IF v_site_code IS NULL THEN
    v_site_code := 'S01';  -- Par défaut
  END IF;

  v_site_code := UPPER(TRIM(v_site_code));

  -- Créer le site (utiliser le nom depuis site.csv si disponible)
  SELECT nom INTO v_site_nom
  FROM "Herbivorie_Temp".temp_site_68
  WHERE siteid = v_site_code
  LIMIT 1;

  IF v_site_nom IS NULL THEN
    IF v_site_code = 'S01' THEN
      v_site_nom := 'Mont du Lac Sérénité';
    ELSE
      v_site_nom := 'Site ' || v_site_code;
    END IF;
  END IF;

  INSERT INTO "Herbivorie".Site (site, nom, description, latitude, longitude)
  VALUES (
    v_site_code,
    v_site_nom,
    'Site d''observation de l''équipe 68. Étude de la migration des espèces végétales sous l''effet des changements climatiques.',
    45.6000,
    -71.4000
  )
  ON CONFLICT (site) DO UPDATE
  SET
    nom = EXCLUDED.nom,
    description = EXCLUDED.description,
    latitude = EXCLUDED.latitude,
    longitude = EXCLUDED.longitude;

  RAISE NOTICE 'Site % créé/mis à jour.', v_site_code;
END $$;

-- Créer les zones (transformer si nécessaire)
INSERT INTO "Herbivorie".Zone (site, zone, nom, description)
SELECT DISTINCT
  UPPER(TRIM(p.siteid)) AS site,
  CASE
    WHEN LENGTH(TRIM(UPPER(p.zoneid))) = 1 THEN 'Z' || UPPER(TRIM(p.zoneid))
    ELSE UPPER(TRIM(p.zoneid))
  END AS zone,
  CASE
    WHEN LENGTH(TRIM(UPPER(p.zoneid))) = 1 THEN 'Zone ' || UPPER(TRIM(p.zoneid))
    ELSE UPPER(TRIM(p.zoneid))
  END AS nom,
  'Zone du site ' || UPPER(TRIM(p.siteid)) || ' (équipe 68)' AS description
FROM "Herbivorie_Temp".temp_placette_68 p
WHERE p.siteid IS NOT NULL AND p.zoneid IS NOT NULL AND p.siteid != 'S99'
ON CONFLICT (site, zone) DO UPDATE
SET
  nom = EXCLUDED.nom,
  description = EXCLUDED.description;

\echo Zones créées/mises à jour.
\echo

-- Ajouter les arbres de l'équipe 68 dans le référentiel
INSERT INTO "Herbivorie".Arbre (arbre, description)
SELECT DISTINCT
  UPPER(TRIM(arb.arbreid)) AS arbre,
  'Arbre importé de l''équipe 68' AS description
FROM "Herbivorie_Temp".temp_arbredominants_68 arb
WHERE arb.arbreid IS NOT NULL
  AND arb.arbreid != ''
  AND UPPER(TRIM(arb.arbreid)) != 'NA'
ON CONFLICT (arbre) DO UPDATE
SET description = EXCLUDED.description;

\echo Arbres de l'équipe 68 dans le référentiel :
SELECT COUNT(*) FROM "Herbivorie".Arbre 
WHERE arbre IN (SELECT DISTINCT UPPER(TRIM(arbreid)) FROM "Herbivorie_Temp".temp_arbredominants_68 WHERE arbreid IS NOT NULL);
\echo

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
WHERE s.site IN (
  SELECT DISTINCT UPPER(TRIM(siteid)) FROM "Herbivorie_Temp".temp_placette_68 WHERE siteid != 'S99'
  UNION
  SELECT DISTINCT UPPER(TRIM(siteid)) FROM "Herbivorie_Temp".temp_plant_localisation_68 WHERE siteid != 'S99'
)
GROUP BY s.site, s.nom;

\echo
\echo Rejets (données invalides) :
SELECT 
  flux,
  COUNT(*) AS nb_rejets,
  string_agg(DISTINCT motif, ' ; ') AS motifs
FROM "Herbivorie_Staging".Rejets
WHERE ligne->>'site' IN (
  SELECT DISTINCT UPPER(TRIM(siteid))::TEXT FROM "Herbivorie_Temp".temp_placette_68 WHERE siteid != 'S99'
  UNION
  SELECT DISTINCT UPPER(TRIM(siteid))::TEXT FROM "Herbivorie_Temp".temp_plant_localisation_68 WHERE siteid != 'S99'
)
   OR ligne->>'id' IN (
     SELECT DISTINCT UPPER(TRIM(plantid))::TEXT FROM "Herbivorie_Temp".temp_plant_68
   )
GROUP BY flux
ORDER BY nb_rejets DESC;

\echo
\echo ============================================================================
\echo INTÉGRATION ÉQUIPE 68 TERMINÉE
\echo ============================================================================
\echo
\echo Résumé du flux :
\echo   CSV → Schéma temporaire → Herbivorie_Staging → Tables de production
\echo
\echo Le schéma temporaire standard "Herbivorie_Temp" peut être détruit si souhaité.
\echo Le script reste réutilisable pour intégrer d'autres équipes.
--\echo ============================================================================

