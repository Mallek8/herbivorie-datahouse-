-- ============================================================================
-- INTÉGRATION DES DONNÉES ÉQUIPE 65 - MÉTHODE 3
-- ============================================================================
-- Ce script transforme les données de l'équipe 65 depuis le schéma temporaire
-- vers le format standardisé, puis exécute l'ELT pour valider et intégrer
-- (données correctes → Production, incorrectes → Rejets)
--
-- PRÉREQUIS : 
--   1. Le schéma temporaire "Herbivorie_Temp" doit exister
--   2. Les tables temp_*_65 doivent être créées
--   3. Les données doivent être chargées dans ces tables temporaires
--
-- FLUX : Schéma temporaire → Herbivorie_Staging → Tables de production
--
-- NOTE IMPORTANTE : L'équipe 65 a une structure séparée :
--   - placette_core, placette_obstruction, placette_couvert, placette_dominant
--   - plant (séparé)
--   - obsdimension, obsetat, obsfloraison (séparés)
--   - obstemperature, obshumidite, etc. (séparés)
-- ============================================================================

\set ON_ERROR_STOP on

 SET search_path TO "Herbivorie";
\echo ============================================================================
\echo INTÉGRATION DES DONNÉES ÉQUIPE 65 - MÉTHODE 3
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
  FROM "Herbivorie_Temp".temp_meteo_temp_65
  WHERE date IS NOT NULL
);
\echo Dates supprimées.
\echo

-- 1.1 : CarnetPlacette
-- Combiner placette_core, placette_obstruction, placette_couvert, placette_dominant
INSERT INTO "Herbivorie_Staging".CarnetPlacette (
  site, zone, plac, peuplement, date,
  obs_F1, obs_F2, obs_C1, obs_C2, obs_T1, obs_T2,
  graminees, mousses, fougeres,
  arb_P1, arb_P2, arb_P3
)
SELECT DISTINCT ON (pc.id, pc.zone, pc.plac)
  UPPER(TRIM(pc.id)) AS site,
  -- Transformer les zones à 1 caractère en zones à 2 caractères
  CASE
    WHEN LENGTH(TRIM(UPPER(pc.zone))) = 1 THEN 'Z' || UPPER(TRIM(pc.zone))
    ELSE UPPER(TRIM(pc.zone))
  END AS zone,
  -- Garder le format original de la placette (zone originale + numero)
  UPPER(TRIM(pc.plac)) AS plac,
  -- Mapper les peuplements (peup peut être un code ou un ID)
  CASE
    WHEN UPPER(TRIM(pc.peup)) LIKE '%FEUI%' OR UPPER(TRIM(pc.peup)) LIKE '%FEUILLU%' THEN 'FEUI'
    WHEN UPPER(TRIM(pc.peup)) LIKE '%CONI%' OR UPPER(TRIM(pc.peup)) LIKE '%CONIF%' THEN 'CONI'
    WHEN UPPER(TRIM(pc.peup)) LIKE '%MIX%' THEN 'MIXT'
    ELSE 'MIXT'  -- Par défaut
  END AS peuplement,
  pc.date AS date,
  -- Obstructions depuis placette_obstruction
  -- Utiliser tcat directement (A, B, C, D, E) ou convertir tval si tcat est NULL
  MAX(CASE WHEN LOWER(po.nature) LIKE '%feuillu%' AND po.hauteur = '1m' THEN COALESCE(po.tcat,
    CASE
      WHEN CAST(po.tval AS INTEGER) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END)
  END) AS obs_F1,
  MAX(CASE WHEN LOWER(po.nature) LIKE '%feuillu%' AND po.hauteur = '2m' THEN COALESCE(po.tcat,
    CASE
      WHEN CAST(po.tval AS INTEGER) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END)
  END) AS obs_F2,
  MAX(CASE WHEN (LOWER(po.nature) LIKE '%conifere%' OR LOWER(po.nature) LIKE '%conif%') AND po.hauteur = '1m' THEN COALESCE(po.tcat,
    CASE
      WHEN CAST(po.tval AS INTEGER) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END)
  END) AS obs_C1,
  MAX(CASE WHEN (LOWER(po.nature) LIKE '%conifere%' OR LOWER(po.nature) LIKE '%conif%') AND po.hauteur = '2m' THEN COALESCE(po.tcat,
    CASE
      WHEN CAST(po.tval AS INTEGER) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END)
  END) AS obs_C2,
  MAX(CASE WHEN (LOWER(po.nature) LIKE '%totale%' OR LOWER(po.nature) LIKE '%total%') AND po.hauteur = '1m' THEN COALESCE(po.tcat,
    CASE
      WHEN CAST(po.tval AS INTEGER) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END)
  END) AS obs_T1,
  MAX(CASE WHEN (LOWER(po.nature) LIKE '%totale%' OR LOWER(po.nature) LIKE '%total%') AND po.hauteur = '2m' THEN COALESCE(po.tcat,
    CASE
      WHEN CAST(po.tval AS INTEGER) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(po.tval AS INTEGER) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END)
  END) AS obs_T2,
  -- Couvertures depuis placette_couvert
  -- Utiliser tcat directement ou convertir tval
  MAX(CASE WHEN LOWER(pcv.ctype) = 'graminees' THEN COALESCE(pcv.tcat,
    CASE
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END)
  END) AS graminees,
  MAX(CASE WHEN LOWER(pcv.ctype) = 'mousses' THEN COALESCE(pcv.tcat,
    CASE
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END)
  END) AS mousses,
  MAX(CASE WHEN LOWER(pcv.ctype) = 'fougeres' THEN COALESCE(pcv.tcat,
    CASE
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 0 AND 20 THEN 'A'
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 21 AND 40 THEN 'B'
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 41 AND 60 THEN 'C'
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 61 AND 80 THEN 'D'
      WHEN CAST(pcv.tval AS INTEGER) BETWEEN 81 AND 100 THEN 'E'
      ELSE NULL
    END)
  END) AS fougeres,
  -- Arbres dominants depuis placette_dominant
  MAX(CASE WHEN pd.rang = '1' THEN pd.arbre END) AS arb_P1,
  MAX(CASE WHEN pd.rang = '2' THEN pd.arbre END) AS arb_P2,
  MAX(CASE WHEN pd.rang = '3' THEN pd.arbre END) AS arb_P3
FROM "Herbivorie_Temp".temp_placette_core_65 pc
LEFT JOIN "Herbivorie_Temp".temp_placette_obstruction_65 po
  ON pc.id = po.id AND pc.zone = po.zone AND pc.plac = po.plac
LEFT JOIN "Herbivorie_Temp".temp_placette_couvert_65 pcv
  ON pc.id = pcv.id AND pc.zone = pcv.zone AND pc.plac = pcv.plac
LEFT JOIN "Herbivorie_Temp".temp_placette_dominant_65 pd
  ON pc.id = pd.id AND pc.zone = pd.zone AND pc.plac = pd.plac
WHERE pc.id IS NOT NULL
  AND pc.zone IS NOT NULL
  AND pc.plac IS NOT NULL
GROUP BY pc.id, pc.zone, pc.plac, pc.peup, pc.date
ON CONFLICT DO NOTHING;

--\echo Placettes transformées :
SELECT COUNT(*) FROM "Herbivorie_Staging".CarnetPlacette WHERE site IN (SELECT DISTINCT UPPER(TRIM(id)) FROM "Herbivorie_Temp".temp_placette_core_65);
\echo

-- 1.2 : CarnetPlant
INSERT INTO "Herbivorie_Staging".CarnetPlant (
  id, site, zone, placette, parcelle, date, note
)
SELECT DISTINCT ON (p.id)
  -- Transformer les identifiants MIA/MIB vers MMA/MMB pour respecter le format Plant_id
  CASE
    WHEN UPPER(TRIM(p.id)) LIKE 'MIA%' THEN 'MM' || SUBSTRING(UPPER(TRIM(p.id)), 3)
    WHEN UPPER(TRIM(p.id)) LIKE 'MIB%' THEN 'MM' || SUBSTRING(UPPER(TRIM(p.id)), 3)
    ELSE UPPER(TRIM(p.id))
  END AS id,
  UPPER(TRIM(p.s_id)) AS site,
  -- Transformer les zones à 1 caractère
  CASE
    WHEN LENGTH(TRIM(UPPER(p.zone))) = 1 THEN 'Z' || UPPER(TRIM(p.zone))
    ELSE UPPER(TRIM(p.zone))
  END AS zone,
  UPPER(TRIM(p.plac)) AS placette,
  '0' AS parcelle,  -- Par défaut, l'équipe 65 n'a pas de parcelle dans plant.csv
  p.date AS date,
  COALESCE(p.note, '') AS note
FROM "Herbivorie_Temp".temp_plant_65 p
WHERE p.id IS NOT NULL
  AND p.s_id IS NOT NULL
  AND p.zone IS NOT NULL
  AND p.plac IS NOT NULL
ON CONFLICT DO NOTHING;

--\echo Plants transformés :
SELECT COUNT(*) FROM "Herbivorie_Staging".CarnetPlant WHERE site IN (SELECT DISTINCT UPPER(TRIM(s_id)) FROM "Herbivorie_Temp".temp_plant_65);
\echo

-- 1.3 : CarnetObservations
-- Combiner obsdimension, obsetat, obsfloraison
-- IMPORTANT : Transformer les identifiants MIA/MIB vers MMA/MMB pour correspondre aux plants transformés
INSERT INTO "Herbivorie_Staging".CarnetObservations (
  id, type_obs, longueur, largeur, etat, date, note
)
-- Observations de dimension
SELECT DISTINCT
  -- Transformer MIA/MIB vers MMA/MMB
  CASE
    WHEN UPPER(TRIM(od.id)) LIKE 'MIA%' THEN 'MM' || SUBSTRING(UPPER(TRIM(od.id)), 3)
    WHEN UPPER(TRIM(od.id)) LIKE 'MIB%' THEN 'MM' || SUBSTRING(UPPER(TRIM(od.id)), 3)
    ELSE UPPER(TRIM(od.id))
  END AS id,
  'DIMENSION' AS type_obs,
  od.longueur AS longueur,
  od.largeur AS largeur,
  NULL AS etat,
  od.date AS date,
  COALESCE(od.note, '') AS note
FROM "Herbivorie_Temp".temp_obsdimension_65 od
WHERE od.id IS NOT NULL
  AND od.date IS NOT NULL
  AND od.longueur IS NOT NULL
  AND od.largeur IS NOT NULL
UNION ALL
-- Observations d'état
SELECT DISTINCT
  -- Transformer MIA/MIB vers MMA/MMB
  CASE
    WHEN UPPER(TRIM(oe.id)) LIKE 'MIA%' THEN 'MM' || SUBSTRING(UPPER(TRIM(oe.id)), 3)
    WHEN UPPER(TRIM(oe.id)) LIKE 'MIB%' THEN 'MM' || SUBSTRING(UPPER(TRIM(oe.id)), 3)
    ELSE UPPER(TRIM(oe.id))
  END AS id,
  'ETAT' AS type_obs,
  NULL AS longueur,
  NULL AS largeur,
  -- Mapper les états équipe 65 (O, B, C, etc.)
  CASE
    WHEN UPPER(TRIM(oe.etat)) = 'O' THEN 'A'  -- Vivante → Dormance
    WHEN UPPER(TRIM(oe.etat)) = 'B' THEN 'B'  -- Broutée → Croissance
    WHEN UPPER(TRIM(oe.etat)) = 'C' THEN 'C'  -- Cassée → Sénescent
    WHEN UPPER(TRIM(oe.etat)) IN ('A', 'B', 'C') THEN UPPER(TRIM(oe.etat))
    ELSE NULL
  END AS etat,
  oe.date AS date,
  COALESCE(oe.note, '') AS note
FROM "Herbivorie_Temp".temp_obsetat_65 oe
WHERE oe.id IS NOT NULL
  AND oe.date IS NOT NULL
  AND oe.etat IS NOT NULL
UNION ALL
-- Observations de floraison
SELECT DISTINCT
  -- Transformer MIA/MIB vers MMA/MMB
  CASE
    WHEN UPPER(TRIM(of.id)) LIKE 'MIA%' THEN 'MM' || SUBSTRING(UPPER(TRIM(of.id)), 3)
    WHEN UPPER(TRIM(of.id)) LIKE 'MIB%' THEN 'MM' || SUBSTRING(UPPER(TRIM(of.id)), 3)
    ELSE UPPER(TRIM(of.id))
  END AS id,
  'FLORAISON' AS type_obs,
  NULL AS longueur,
  NULL AS largeur,
  NULL AS etat,
  of.date AS date,
  COALESCE(of.note, '') AS note
FROM "Herbivorie_Temp".temp_obsfloraison_65 of
WHERE of.id IS NOT NULL
  AND of.date IS NOT NULL
ON CONFLICT DO NOTHING;

--\echo Observations transformées :
SELECT COUNT(*) FROM "Herbivorie_Staging".CarnetObservations 
WHERE id IN (SELECT DISTINCT UPPER(TRIM(id)) FROM "Herbivorie_Temp".temp_obsdimension_65 
             UNION SELECT DISTINCT UPPER(TRIM(id)) FROM "Herbivorie_Temp".temp_obsetat_65
             UNION SELECT DISTINCT UPPER(TRIM(id)) FROM "Herbivorie_Temp".temp_obsfloraison_65);
\echo

-- 1.4 : CarnetMeteo
-- Agréger les données météo par date (combiner température et humidité)
INSERT INTO "Herbivorie_Staging".CarnetMeteo (
  temp_min, temp_max, hum_min, hum_max, vent_min, vent_max, pres_min, pres_max, prec_tot, prec_nat, date, note
)
SELECT DISTINCT ON (COALESCE(tt.date, th.date))
  MIN(CASE WHEN tt.temp_min IS NOT NULL AND tt.temp_min != '' THEN CAST(tt.temp_min AS INTEGER) END)::TEXT AS temp_min,
  MAX(CASE WHEN tt.temp_max IS NOT NULL AND tt.temp_max != '' THEN CAST(tt.temp_max AS INTEGER) END)::TEXT AS temp_max,
  MIN(CASE WHEN th.hum_min IS NOT NULL AND th.hum_min != '' THEN CAST(th.hum_min AS INTEGER) END)::TEXT AS hum_min,
  MAX(CASE WHEN th.hum_max IS NOT NULL AND th.hum_max != '' THEN CAST(th.hum_max AS INTEGER) END)::TEXT AS hum_max,
  NULL::TEXT AS vent_min,
  NULL::TEXT AS vent_max,
  NULL::TEXT AS pres_min,
  NULL::TEXT AS pres_max,
  NULL::TEXT AS prec_tot,
  NULL::TEXT AS prec_nat,
  COALESCE(tt.date, th.date) AS date,
  string_agg(DISTINCT COALESCE(NULLIF(tt.note, ''), NULLIF(th.note, ''), ''), ' ; ') FILTER (WHERE COALESCE(tt.note, th.note) IS NOT NULL) AS note
FROM "Herbivorie_Temp".temp_meteo_temp_65 tt
FULL OUTER JOIN "Herbivorie_Temp".temp_meteo_hum_65 th 
  ON tt.id = th.id AND tt.zone = th.zone AND tt.date = th.date
WHERE COALESCE(tt.date, th.date) IS NOT NULL
GROUP BY COALESCE(tt.date, th.date)
ON CONFLICT DO NOTHING;

--\echo Données météo transformées :
SELECT COUNT(*) FROM "Herbivorie_Staging".CarnetMeteo 
WHERE date IN (SELECT DISTINCT date FROM "Herbivorie_Temp".temp_meteo_temp_65 WHERE date IS NOT NULL
               UNION SELECT DISTINCT date FROM "Herbivorie_Temp".temp_meteo_hum_65 WHERE date IS NOT NULL);
\echo

-- ============================================================================
-- ÉTAPE 2 : CRÉER LES RÉFÉRENTIELS MANQUANTS
-- ============================================================================

\echo
\echo === Étape 2 : Création des référentiels manquants ===
\echo

-- Déterminer le code du site (peut être MI, MF, S01, etc.)
-- Utiliser le site le plus fréquent dans les données
DO $$
DECLARE
  v_site_code TEXT;
  v_site_nom TEXT;
BEGIN
  -- Trouver le site le plus fréquent
  SELECT id INTO v_site_code
  FROM "Herbivorie_Temp".temp_placette_core_65
  WHERE id IS NOT NULL
  GROUP BY id
  ORDER BY COUNT(*) DESC
  LIMIT 1;
  
  IF v_site_code IS NULL THEN
    SELECT s_id INTO v_site_code
    FROM "Herbivorie_Temp".temp_plant_65
    WHERE s_id IS NOT NULL
    GROUP BY s_id
    ORDER BY COUNT(*) DESC
    LIMIT 1;
  END IF;
  
  IF v_site_code IS NULL THEN
    v_site_code := 'MI';  -- Par défaut
  END IF;
  
  v_site_code := UPPER(TRIM(v_site_code));
  
  -- Créer le site
  IF v_site_code = 'MF' THEN
    v_site_nom := 'Mont Joseph-Fortin';
  ELSIF v_site_code = 'MI' THEN
    v_site_nom := 'Mont Inconnu';
  ELSE
    v_site_nom := 'Site ' || v_site_code;
  END IF;
  
  INSERT INTO "Herbivorie".Site (site, nom, description, latitude, longitude)
  VALUES (
    v_site_code,
    v_site_nom,
    'Site d''observation de l''équipe 65. Étude de la migration des espèces végétales sous l''effet des changements climatiques.',
    45.5234,
    -71.3456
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
  UPPER(TRIM(pc.id)) AS site,
  CASE 
    WHEN LENGTH(TRIM(UPPER(pc.zone))) = 1 THEN 'Z' || UPPER(TRIM(pc.zone))
    ELSE UPPER(TRIM(pc.zone))
  END AS zone,
  CASE 
    WHEN LENGTH(TRIM(UPPER(pc.zone))) = 1 THEN 'Zone ' || UPPER(TRIM(pc.zone))
    ELSE UPPER(TRIM(pc.zone))
  END AS nom,
  'Zone du site ' || UPPER(TRIM(pc.id)) || ' (équipe 65)' AS description
FROM "Herbivorie_Temp".temp_placette_core_65 pc
WHERE pc.id IS NOT NULL AND pc.zone IS NOT NULL
ON CONFLICT (site, zone) DO UPDATE
SET 
  nom = EXCLUDED.nom,
  description = EXCLUDED.description;

\echo Zones créées/mises à jour.
\echo

-- Ajouter les arbres de l'équipe 65 dans le référentiel (si fichier arbre.csv existe)
-- Note : À adapter selon le contenu réel du fichier arbre.csv de l'équipe 65
INSERT INTO "Herbivorie".Arbre (arbre, description)
SELECT DISTINCT 
  UPPER(TRIM(pd.arbre)) AS arbre,
  'Arbre importé de l''équipe 65' AS description
FROM "Herbivorie_Temp".temp_placette_dominant_65 pd
WHERE pd.arbre IS NOT NULL 
  AND pd.arbre != ''
  AND UPPER(TRIM(pd.arbre)) != 'NA'
ON CONFLICT (arbre) DO UPDATE
SET description = EXCLUDED.description;

\echo Arbres de l'équipe 65 dans le référentiel :
SELECT COUNT(*) FROM "Herbivorie".Arbre 
WHERE arbre IN (SELECT DISTINCT UPPER(TRIM(arbre)) FROM "Herbivorie_Temp".temp_placette_dominant_65 WHERE arbre IS NOT NULL);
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
  SELECT DISTINCT UPPER(TRIM(id)) FROM "Herbivorie_Temp".temp_placette_core_65
  UNION
  SELECT DISTINCT UPPER(TRIM(s_id)) FROM "Herbivorie_Temp".temp_plant_65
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
  SELECT DISTINCT UPPER(TRIM(id))::TEXT FROM "Herbivorie_Temp".temp_placette_core_65
  UNION
  SELECT DISTINCT UPPER(TRIM(s_id))::TEXT FROM "Herbivorie_Temp".temp_plant_65
)
   OR ligne->>'id' IN (
     SELECT DISTINCT UPPER(TRIM(id))::TEXT FROM "Herbivorie_Temp".temp_plant_65
   )
GROUP BY flux
ORDER BY nb_rejets DESC;

\echo
\echo ============================================================================
\echo INTÉGRATION ÉQUIPE 65 TERMINÉE
\echo ============================================================================
\echo
\echo Résumé du flux :
\echo   CSV → Schéma temporaire → Herbivorie_Staging → Tables de production
\echo
\echo Le schéma temporaire standard "Herbivorie_Temp" peut être détruit si souhaité.
\echo Le script reste réutilisable pour intégrer d'autres équipes.
\echo ============================================================================

