-- ============================================================================
-- REQUÊTES FRÉQUENTES POUR LES BIOLOGISTES
-- ============================================================================
-- Ce fichier contient des requêtes SQL couramment utilisées par les
-- biologistes pour analyser les données d'observation des plants de trille.
--
-- Organisation :
--   1. Recherche et localisation de plants
--   2. Suivi temporel des observations
--   3. Analyses de croissance (dimensions)
--   4. Analyses d'état de santé
--   5. Analyses de floraison
--   6. Analyses par site/zone/placette
--   7. Corrélations avec données météorologiques
--   8. Statistiques et agrégations
--   9. Requêtes sur le Data Warehouse (DWH)
-- ============================================================================

SET search_path TO "Herbivorie", "Herbivorie_METEO", "Herbivorie_DWH";

-- ============================================================================
-- 1. RECHERCHE ET LOCALISATION DE PLANTS
-- ============================================================================

-- 1.1 Trouver un plant spécifique et sa localisation actuelle
-- Usage : Vérifier où se trouve un plant donné
SELECT 
    p.id AS plant_id,
    p.date_identification,
    p.note AS note_identification,
    l.site,
    l.zone,
    l.placette,
    l.parcelle,
    l.date_debut,
    l.date_fin,
    l.note AS note_localisation
FROM Plant p
LEFT JOIN Localisation l ON p.id = l.plant_id
WHERE p.id = 'MMA0001'  -- Remplacer par l'ID recherché
    AND (l.date_fin IS NULL OR l.date_fin > CURRENT_DATE)
ORDER BY l.date_debut DESC
LIMIT 1;

-- 1.2 Lister tous les plants d'une placette spécifique
-- Usage : Voir tous les plants observés dans une placette
SELECT DISTINCT
    p.id AS plant_id,
    p.date_identification,
    l.parcelle,
    l.date_debut,
    l.date_fin
FROM Plant p
JOIN Localisation l ON p.id = l.plant_id
WHERE l.site = 'MV'      -- Remplacer par le site
    AND l.zone = 'SUD'    -- Remplacer par la zone
    AND l.placette = 'A1'  -- Remplacer par la placette
    AND (l.date_fin IS NULL OR l.date_fin >= CURRENT_DATE)
ORDER BY p.id;

-- 1.3 Compter les plants par placette
-- Usage : Statistiques de densité par placette
SELECT 
    pb.site,
    pb.zone,
    pb.plac,
    COUNT(DISTINCT l.plant_id) AS nombre_plants
FROM Placette_Base pb
LEFT JOIN Localisation l ON pb.site = l.site 
    AND pb.zone = l.zone 
    AND pb.plac = l.placette
    AND (l.date_fin IS NULL OR l.date_fin >= CURRENT_DATE)
GROUP BY pb.site, pb.zone, pb.plac
ORDER BY pb.site, pb.zone, pb.plac;

-- 1.4 Historique complet des localisations d'un plant
-- Usage : Suivre les déplacements/migrations d'un plant
SELECT 
    plant_id,
    site,
    zone,
    placette,
    parcelle,
    date_debut,
    date_fin,
    note
FROM Localisation
WHERE plant_id = 'MMA0001'  -- Remplacer par l'ID recherché
ORDER BY date_debut;

-- ============================================================================
-- 2. SUIVI TEMPOREL DES OBSERVATIONS
-- ============================================================================

-- 2.1 Toutes les observations d'un plant (chronologique)
-- Usage : Voir l'évolution complète d'un plant dans le temps
SELECT 
    'DIMENSION' AS type_obs,
    od.date,
    od.longueur,
    od.largeur,
    NULL::TEXT AS etat,
    NULL::TEXT AS floraison,
    od.note
FROM ObsDimension od
WHERE od.id = 'MMA0001'  -- Remplacer par l'ID recherché

UNION ALL

SELECT 
    'ETAT' AS type_obs,
    oe.date,
    NULL::INTEGER AS longueur,
    NULL::INTEGER AS largeur,
    oe.etat::TEXT,
    NULL::TEXT AS floraison,
    oe.note
FROM ObsEtat oe
WHERE oe.id = 'MMA0001'

UNION ALL

SELECT 
    'FLORAISON' AS type_obs,
    of.date,
    NULL::INTEGER AS longueur,
    NULL::INTEGER AS largeur,
    NULL::TEXT AS etat,
    'OUI'::TEXT AS floraison,
    COALESCE(of.note, '') AS note
FROM ObsFloraison of
WHERE of.id = 'MMA0001'

ORDER BY date;

-- 2.2 Dernière observation de chaque type pour un plant
-- Usage : État actuel d'un plant
SELECT 
    'DIMENSION' AS type_obs,
    MAX(od.date) AS derniere_date,
    od.longueur,
    od.largeur
FROM ObsDimension od
WHERE od.id = 'MMA0001'
GROUP BY od.id, od.longueur, od.largeur
HAVING MAX(od.date) = (SELECT MAX(date) FROM ObsDimension WHERE id = 'MMA0001')

UNION ALL

SELECT 
    'ETAT' AS type_obs,
    MAX(oe.date) AS derniere_date,
    NULL::INTEGER AS longueur,
    NULL::INTEGER AS largeur
FROM ObsEtat oe
WHERE oe.id = 'MMA0001'
GROUP BY oe.id
HAVING MAX(oe.date) = (SELECT MAX(date) FROM ObsEtat WHERE id = 'MMA0001')

UNION ALL

SELECT 
    'FLORAISON' AS type_obs,
    MAX(of.date) AS derniere_date,
    NULL::INTEGER AS longueur,
    NULL::INTEGER AS largeur
FROM ObsFloraison of
WHERE of.id = 'MMA0001'
GROUP BY of.id
HAVING MAX(of.date) = (SELECT MAX(date) FROM ObsFloraison WHERE id = 'MMA0001');

-- ============================================================================
-- 3. ANALYSES DE CROISSANCE (DIMENSIONS)
-- ============================================================================

-- 3.1 Évolution des dimensions d'un plant dans le temps
-- Usage : Analyser la croissance d'un plant
SELECT 
    od.date,
    od.longueur,
    od.largeur,
    (od.longueur * od.largeur) AS surface_mm2,
    LAG(od.longueur) OVER (ORDER BY od.date) AS longueur_precedente,
    LAG(od.largeur) OVER (ORDER BY od.date) AS largeur_precedente,
    od.longueur - LAG(od.longueur) OVER (ORDER BY od.date) AS croissance_longueur,
    od.largeur - LAG(od.largeur) OVER (ORDER BY od.date) AS croissance_largeur
FROM ObsDimension od
WHERE od.id = 'MMA0001'  -- Remplacer par l'ID recherché
ORDER BY od.date;

-- 3.2 Statistiques de dimensions par placette
-- Usage : Comparer la taille moyenne des plants entre placettes
SELECT 
    l.site,
    l.zone,
    l.placette,
    COUNT(od.id) AS nombre_observations,
    ROUND(AVG(od.longueur)::NUMERIC, 2) AS longueur_moyenne_mm,
    ROUND(AVG(od.largeur)::NUMERIC, 2) AS largeur_moyenne_mm,
    ROUND(AVG(od.longueur * od.largeur)::NUMERIC, 2) AS surface_moyenne_mm2,
    MIN(od.longueur) AS longueur_min_mm,
    MAX(od.longueur) AS longueur_max_mm,
    MIN(od.largeur) AS largeur_min_mm,
    MAX(od.largeur) AS largeur_max_mm
FROM ObsDimension od
JOIN Localisation l ON od.id = l.plant_id
    AND od.date >= l.date_debut
    AND (l.date_fin IS NULL OR od.date <= l.date_fin)
GROUP BY l.site, l.zone, l.placette
ORDER BY l.site, l.zone, l.placette;

-- 3.3 Plants avec la plus forte croissance (augmentation de surface)
-- Usage : Identifier les plants les plus vigoureux
WITH dimensions_par_date AS (
    SELECT 
        od.id,
        od.date,
        (od.longueur * od.largeur) AS surface,
        LAG(od.date) OVER (PARTITION BY od.id ORDER BY od.date) AS date_precedente,
        LAG(od.longueur * od.largeur) OVER (PARTITION BY od.id ORDER BY od.date) AS surface_precedente
    FROM ObsDimension od
),
croissance AS (
    SELECT 
        id,
        date,
        surface,
        surface_precedente,
        (surface - surface_precedente) AS augmentation_surface,
        (date - date_precedente) AS jours_ecoules
    FROM dimensions_par_date
    WHERE surface_precedente IS NOT NULL
)
SELECT 
    c.id,
    c.date,
    c.surface,
    c.augmentation_surface,
    c.jours_ecoules,
    ROUND((c.augmentation_surface / NULLIF(c.jours_ecoules, 0))::NUMERIC, 2) AS croissance_journaliere_mm2
FROM croissance c
ORDER BY c.augmentation_surface DESC
LIMIT 20;

-- ============================================================================
-- 4. ANALYSES D'ÉTAT DE SANTÉ
-- ============================================================================

-- 4.1 Distribution des états par placette
-- Usage : Évaluer la santé des plants par zone
SELECT 
    l.site,
    l.zone,
    l.placette,
    oe.etat,
    COUNT(*) AS nombre_observations,
    COUNT(DISTINCT oe.id) AS nombre_plants
FROM ObsEtat oe
JOIN Localisation l ON oe.id = l.plant_id
    AND oe.date >= l.date_debut
    AND (l.date_fin IS NULL OR oe.date <= l.date_fin)
GROUP BY l.site, l.zone, l.placette, oe.etat
ORDER BY l.site, l.zone, l.placette, oe.etat;

-- 4.2 Plants avec problèmes de santé (états négatifs)
-- Usage : Identifier les plants nécessitant une attention
SELECT DISTINCT
    oe.id AS plant_id,
    oe.etat,
    oe.date AS derniere_observation,
    l.site,
    l.zone,
    l.placette,
    l.parcelle
FROM ObsEtat oe
JOIN Localisation l ON oe.id = l.plant_id
    AND oe.date >= l.date_debut
    AND (l.date_fin IS NULL OR oe.date <= l.date_fin)
WHERE oe.etat IN ('D', 'M')  -- Adapter selon les codes d'état (D=dégradé, M=mort, etc.)
    AND oe.date = (
        SELECT MAX(date) 
        FROM ObsEtat 
        WHERE id = oe.id
    )
ORDER BY oe.date DESC;

-- 4.3 Évolution de l'état d'un plant
-- Usage : Suivre la dégradation ou amélioration de l'état
SELECT 
    oe.date,
    oe.etat,
    oe.note,
    LAG(oe.etat) OVER (ORDER BY oe.date) AS etat_precedent
FROM ObsEtat oe
WHERE oe.id = 'MMA0001'  -- Remplacer par l'ID recherché
ORDER BY oe.date;

-- ============================================================================
-- 5. ANALYSES DE FLORAISON
-- ============================================================================

-- 5.1 Taux de floraison par placette
-- Usage : Comparer la floraison entre différentes placettes
SELECT 
    l.site,
    l.zone,
    l.placette,
    COUNT(DISTINCT l.plant_id) AS total_plants,
    COUNT(DISTINCT of.id) AS plants_fleuris,
    ROUND(
        (COUNT(DISTINCT of.id)::NUMERIC / NULLIF(COUNT(DISTINCT l.plant_id), 0) * 100)::NUMERIC, 
        2
    ) AS taux_floraison_pourcent
FROM Localisation l
LEFT JOIN ObsFloraison of ON l.plant_id = of.id
WHERE l.date_fin IS NULL OR l.date_fin >= CURRENT_DATE
GROUP BY l.site, l.zone, l.placette
ORDER BY l.site, l.zone, l.placette;

-- 5.2 Dates de floraison par année
-- Usage : Analyser les variations saisonnières de floraison
SELECT 
    EXTRACT(YEAR FROM of.date) AS annee,
    EXTRACT(MONTH FROM of.date) AS mois,
    COUNT(DISTINCT of.id) AS nombre_plants_fleuris,
    MIN(of.date) AS premiere_floraison,
    MAX(of.date) AS derniere_floraison
FROM ObsFloraison of
GROUP BY EXTRACT(YEAR FROM of.date), EXTRACT(MONTH FROM of.date)
ORDER BY annee, mois;

-- 5.3 Plants qui n'ont jamais fleuri
-- Usage : Identifier les plants sans floraison observée
SELECT 
    p.id,
    p.date_identification,
    l.site,
    l.zone,
    l.placette
FROM Plant p
JOIN Localisation l ON p.id = l.plant_id
    AND (l.date_fin IS NULL OR l.date_fin >= CURRENT_DATE)
LEFT JOIN ObsFloraison of ON p.id = of.id
WHERE of.id IS NULL
ORDER BY p.id;

-- ============================================================================
-- 6. ANALYSES PAR SITE/ZONE/PLACETTE
-- ============================================================================

-- 6.1 Vue d'ensemble par site
-- Usage : Statistiques globales par site
SELECT 
    s.site,
    s.nom AS nom_site,
    COUNT(DISTINCT z.zone) AS nombre_zones,
    COUNT(DISTINCT pb.plac) AS nombre_placettes,
    COUNT(DISTINCT l.plant_id) AS nombre_plants,
    COUNT(DISTINCT od.id) AS nombre_observations_dimension,
    COUNT(DISTINCT of.id) AS nombre_plants_fleuris
FROM Site s
LEFT JOIN Zone z ON s.site = z.site
LEFT JOIN Placette_Base pb ON z.site = pb.site AND z.zone = pb.zone
LEFT JOIN Localisation l ON pb.site = l.site 
    AND pb.zone = l.zone 
    AND pb.plac = l.placette
    AND (l.date_fin IS NULL OR l.date_fin >= CURRENT_DATE)
LEFT JOIN ObsDimension od ON l.plant_id = od.id
LEFT JOIN ObsFloraison of ON l.plant_id = of.id
GROUP BY s.site, s.nom
ORDER BY s.site;

-- 6.2 Caractéristiques des placettes (peuplement, obstructions, couverture)
-- Usage : Analyser l'environnement des placettes
SELECT 
    pb.site,
    pb.zone,
    pb.plac,
    p.description AS peuplement,
    po.obs_T1 AS obstruction_totale_1m,
    po.obs_T2 AS obstruction_totale_2m,
    pc.graminees,
    pc.mousses,
    pc.fougeres,
    pa.arb_P1 AS arbre_dominant_1,
    a1.description AS desc_arbre_1,
    COUNT(DISTINCT l.plant_id) AS nombre_plants
FROM Placette_Base pb
LEFT JOIN Peuplement p ON pb.peuplement = p.peuplement
LEFT JOIN Placette_Obstructions po ON pb.site = po.site 
    AND pb.zone = po.zone 
    AND pb.plac = po.plac
LEFT JOIN Placette_Couverture pc ON pb.site = pc.site 
    AND pb.zone = pc.zone 
    AND pb.plac = pc.plac
LEFT JOIN Placette_Arbres pa ON pb.site = pa.site 
    AND pb.zone = pa.zone 
    AND pb.plac = pa.plac
LEFT JOIN Arbre a1 ON pa.arb_P1 = a1.arbre
LEFT JOIN Localisation l ON pb.site = l.site 
    AND pb.zone = l.zone 
    AND pb.plac = l.placette
    AND (l.date_fin IS NULL OR l.date_fin >= CURRENT_DATE)
GROUP BY pb.site, pb.zone, pb.plac, p.description, 
    po.obs_T1, po.obs_T2, pc.graminees, pc.mousses, pc.fougeres,
    pa.arb_P1, a1.description
ORDER BY pb.site, pb.zone, pb.plac;

-- 6.3 Comparaison entre peuplements
-- Usage : Comparer les performances selon le type de peuplement
SELECT 
    p.peuplement,
    p.description,
    COUNT(DISTINCT pb.plac) AS nombre_placettes,
    COUNT(DISTINCT l.plant_id) AS nombre_plants,
    ROUND(AVG(od.longueur)::NUMERIC, 2) AS longueur_moyenne_mm,
    ROUND(AVG(od.largeur)::NUMERIC, 2) AS largeur_moyenne_mm,
    COUNT(DISTINCT of.id) AS nombre_plants_fleuris,
    ROUND(
        (COUNT(DISTINCT of.id)::NUMERIC / NULLIF(COUNT(DISTINCT l.plant_id), 0) * 100)::NUMERIC, 
        2
    ) AS taux_floraison_pourcent
FROM Peuplement p
LEFT JOIN Placette_Base pb ON p.peuplement = pb.peuplement
LEFT JOIN Localisation l ON pb.site = l.site 
    AND pb.zone = l.zone 
    AND pb.plac = l.placette
    AND (l.date_fin IS NULL OR l.date_fin >= CURRENT_DATE)
LEFT JOIN ObsDimension od ON l.plant_id = od.id
LEFT JOIN ObsFloraison of ON l.plant_id = of.id
GROUP BY p.peuplement, p.description
ORDER BY p.peuplement;

-- ============================================================================
-- 7. CORRÉLATIONS AVEC DONNÉES MÉTÉOROLOGIQUES
-- ============================================================================

-- 7.1 Observations avec conditions météorologiques du jour
-- Usage : Analyser l'impact de la météo sur les observations
SELECT 
    od.id AS plant_id,
    od.date,
    od.longueur,
    od.largeur,
    ot.temp_min,
    ot.temp_max,
    oh.hum_min,
    oh.hum_max,
    ov.vent_min,
    ov.vent_max
FROM ObsDimension od
LEFT JOIN "Herbivorie_METEO".ObsTemperature ot ON od.date = ot.date
LEFT JOIN "Herbivorie_METEO".ObsHumidite oh ON od.date = oh.date
LEFT JOIN "Herbivorie_METEO".ObsVents ov ON od.date = ov.date
WHERE od.id = 'MMA0001'  -- Remplacer par l'ID recherché
ORDER BY od.date;

-- 7.2 Floraisons et température moyenne
-- Usage : Corréler la floraison avec la température
SELECT 
    EXTRACT(YEAR FROM of.date) AS annee,
    EXTRACT(MONTH FROM of.date) AS mois,
    COUNT(DISTINCT of.id) AS nombre_floraisons,
    ROUND(AVG(ot.temp_min + ot.temp_max)::NUMERIC / 2, 2) AS temperature_moyenne_c
FROM ObsFloraison of
LEFT JOIN "Herbivorie_METEO".ObsTemperature ot ON of.date = ot.date
GROUP BY EXTRACT(YEAR FROM of.date), EXTRACT(MONTH FROM of.date)
ORDER BY annee, mois;

-- 7.3 Croissance et conditions météorologiques
-- Usage : Analyser l'impact de la météo sur la croissance
WITH croissance AS (
    SELECT 
        od.id,
        od.date,
        od.longueur,
        od.largeur,
        (od.longueur * od.largeur) AS surface,
        LAG(od.longueur * od.largeur) OVER (PARTITION BY od.id ORDER BY od.date) AS surface_precedente,
        od.date - LAG(od.date) OVER (PARTITION BY od.id ORDER BY od.date) AS jours_ecoules
    FROM ObsDimension od
)
SELECT 
    c.id,
    c.date,
    c.surface,
    (c.surface - c.surface_precedente) AS croissance_surface,
    c.jours_ecoules,
    ot.temp_min,
    ot.temp_max,
    oh.hum_min,
    oh.hum_max
FROM croissance c
LEFT JOIN "Herbivorie_METEO".ObsTemperature ot ON c.date = ot.date
LEFT JOIN "Herbivorie_METEO".ObsHumidite oh ON c.date = oh.date
WHERE c.surface_precedente IS NOT NULL
ORDER BY c.id, c.date;

-- ============================================================================
-- 8. STATISTIQUES ET AGRÉGATIONS
-- ============================================================================

-- 8.1 Statistiques globales de la base de données
-- Usage : Vue d'ensemble de toutes les données
SELECT 
    'Sites' AS categorie,
    COUNT(*)::TEXT AS valeur
FROM Site

UNION ALL

SELECT 
    'Zones' AS categorie,
    COUNT(*)::TEXT AS valeur
FROM Zone

UNION ALL

SELECT 
    'Placettes' AS categorie,
    COUNT(*)::TEXT AS valeur
FROM Placette_Base

UNION ALL

SELECT 
    'Plants' AS categorie,
    COUNT(*)::TEXT AS valeur
FROM Plant

UNION ALL

SELECT 
    'Observations dimension' AS categorie,
    COUNT(*)::TEXT AS valeur
FROM ObsDimension

UNION ALL

SELECT 
    'Observations état' AS categorie,
    COUNT(*)::TEXT AS valeur
FROM ObsEtat

UNION ALL

SELECT 
    'Floraisons' AS categorie,
    COUNT(*)::TEXT AS valeur
FROM ObsFloraison

UNION ALL

SELECT 
    'Jours météo' AS categorie,
    COUNT(*)::TEXT AS valeur
FROM "Herbivorie_METEO".ObsTemperature;

-- 8.2 Période d'observation couverte
-- Usage : Vérifier la couverture temporelle des données
SELECT 
    'Première observation' AS periode,
    MIN(od.date)::TEXT AS date
FROM ObsDimension od

UNION ALL

SELECT 
    'Dernière observation' AS periode,
    MAX(od.date)::TEXT AS date
FROM ObsDimension od

UNION ALL

SELECT 
    'Première floraison' AS periode,
    MIN(of.date)::TEXT AS date
FROM ObsFloraison of

UNION ALL

SELECT 
    'Dernière floraison' AS periode,
    MAX(of.date)::TEXT AS date
FROM ObsFloraison of;

-- 8.3 Plants les plus observés
-- Usage : Identifier les plants avec le plus de suivi
SELECT 
    od.id AS plant_id,
    COUNT(*) AS nombre_observations_dimension,
    MIN(od.date) AS premiere_observation,
    MAX(od.date) AS derniere_observation,
    (MAX(od.date) - MIN(od.date)) AS duree_suivi_jours
FROM ObsDimension od
GROUP BY od.id
ORDER BY nombre_observations_dimension DESC
LIMIT 20;

-- ============================================================================
-- 9. REQUÊTES SUR LE DATA WAREHOUSE (DWH)
-- ============================================================================

-- 9.1 Observations agrégées par site et mois (DWH)
-- Usage : Analyses temporelles simplifiées avec le DWH
SELECT 
    ds.site_code,
    ds.zone_code,
    ds.placette_code,
    dd.annee,
    dd.mois,
    dd.saison,
    COUNT(*) AS nombre_observations,
    ROUND(AVG(fo.longueur_mm)::NUMERIC, 2) AS longueur_moyenne,
    ROUND(AVG(fo.largeur_mm)::NUMERIC, 2) AS largeur_moyenne
FROM "Herbivorie_DWH".fait_observation fo
JOIN "Herbivorie_DWH".dim_date dd ON fo.date_key = dd.date_id
JOIN "Herbivorie_DWH".dim_site ds ON fo.site_key = ds.site_id
WHERE fo.longueur_mm IS NOT NULL
GROUP BY ds.site_code, ds.zone_code, ds.placette_code, dd.annee, dd.mois, dd.saison
ORDER BY ds.site_code, ds.zone_code, ds.placette_code, dd.annee, dd.mois;

-- 9.2 Floraisons par saison (DWH)
-- Usage : Analyser les patterns saisonniers de floraison
SELECT 
    dd.saison,
    dd.annee,
    COUNT(*) AS nombre_floraisons,
    COUNT(DISTINCT ff.plant_key) AS nombre_plants_fleuris
FROM "Herbivorie_DWH".fait_floraison ff
JOIN "Herbivorie_DWH".dim_date dd ON ff.date_key = dd.date_id
GROUP BY dd.saison, dd.annee
ORDER BY dd.annee, 
    CASE dd.saison
        WHEN 'Printemps' THEN 1
        WHEN 'Été' THEN 2
        WHEN 'Automne' THEN 3
        WHEN 'Hiver' THEN 4
    END;

-- 9.3 Corrélation météo-observations (DWH)
-- Usage : Analyser l'impact de la météo sur les observations
SELECT 
    dd.annee,
    dd.mois,
    COUNT(DISTINCT fo.observation_id) AS nombre_observations,
    ROUND(AVG(fmj.temp_min + fmj.temp_max)::NUMERIC / 2, 2) AS temp_moyenne,
    ROUND(AVG(fmj.humidite_min + fmj.humidite_max)::NUMERIC / 2, 2) AS hum_moyenne,
    ROUND(AVG(fo.longueur_mm)::NUMERIC, 2) AS longueur_moyenne
FROM "Herbivorie_DWH".fait_observation fo
JOIN "Herbivorie_DWH".dim_date dd ON fo.date_key = dd.date_id
LEFT JOIN "Herbivorie_DWH".fait_meteo_jour fmj ON fo.date_key = fmj.date_key
WHERE fo.longueur_mm IS NOT NULL
GROUP BY dd.annee, dd.mois
ORDER BY dd.annee, dd.mois;

-- ============================================================================
-- NOTES D'UTILISATION
-- ============================================================================
-- 
-- Pour utiliser ces requêtes :
-- 1. Remplacez les valeurs d'exemple (ex: 'MMA0001', 'MF', 'ZA', 'A1')
--    par les valeurs que vous souhaitez analyser
-- 2. Adaptez les filtres de date selon vos besoins
-- 3. Modifiez les codes d'état dans la requête 4.2 selon votre nomenclature
-- 4. Les requêtes DWH (section 9) sont optimisées pour les analyses
--    agrégées et peuvent être plus rapides pour les grandes quantités de données
--
-- ============================================================================

