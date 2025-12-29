-- SYSTÈME ÉMIR (Extension Phase 2)
-- Évaluation, Modification, Insertion, Retrait
-- Fonctions minimales pour application de consultation et correction
-- ===========================================================================
--
SET search_path TO "Herbivorie";
CREATE SCHEMA IF NOT EXISTS "Herbivorie_EMIR_Lecture";
SET search_path TO "Herbivorie_EMIR_Lecture", "Herbivorie_METEO", "Herbivorie";

-- ===========================================================================
-- PARTIE 1 : ÉVALUATION (Consultation)
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- Fonction : Rechercher_Plants
-- Description : Recherche de plants selon divers critères
-- Retourne : Table de plants avec informations de localisation
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Rechercher_Plants(
  p_placette Placette_id DEFAULT NULL,
  p_parcelle_min Parcelle DEFAULT NULL,
  p_parcelle_max Parcelle DEFAULT NULL,
  p_date_debut Date_eco DEFAULT NULL,
  p_date_fin Date_eco DEFAULT NULL
)
RETURNS TABLE (
  plant_id Plant_id,
  placette Placette_id,
  parcelle Parcelle,
  date_identification Date_eco,
  note TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT
    id,
    placette,
    parcelle,
    date_localisation,
    COALESCE(note_localisation, note_identite) AS note
  FROM "Herbivorie".Plant_Localisation_Actuelle
  WHERE (p_placette IS NULL OR placette = p_placette)
    AND (p_parcelle_min IS NULL OR parcelle >= p_parcelle_min)
    AND (p_parcelle_max IS NULL OR parcelle <= p_parcelle_max)
    AND (p_date_debut IS NULL OR date_localisation >= p_date_debut)
    AND (p_date_fin IS NULL OR date_localisation <= p_date_fin)
  ORDER BY placette, parcelle, date_localisation;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Rechercher_Plants(Placette_id, Parcelle, Parcelle, Date_eco, Date_eco) IS
  'Recherche de plants selon divers critères (placette, parcelle, dates). Retourne une table de plants avec informations de localisation. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : Historique_Plant
-- Description : Historique complet d'un plant (dimensions, floraison, états)
-- Retourne : Vue consolidée de toutes les observations
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Historique_Plant(
  p_plant_id Plant_id
)
RETURNS TABLE (
  date_obs Date_eco,
  type_observation TEXT,
  details TEXT
)
LANGUAGE plpgsql
SECURITY DEFINER
AS
$$
BEGIN
  RETURN QUERY
  -- Observations de dimensions
  SELECT
    date as date_obs,
    'DIMENSION' as type_observation,
    'Longueur: ' || longueur::text || ' mm, Largeur: ' || largeur::text || ' mm - ' || note as details
  FROM "Herbivorie".ObsDimension
  WHERE id = p_plant_id

  UNION ALL

  -- Observation de floraison
  SELECT
    date as date_obs,
    'FLORAISON' as type_observation,
    'Première fleur/fruit observé(e) - ' || coalesce(note, 'Aucune note') as details
  FROM "Herbivorie".ObsFloraison
  WHERE id = p_plant_id

  UNION ALL

  -- Observations d'état
  SELECT
    oe.date as date_obs,
    'ETAT' as type_observation,
    'État: ' || e.description || ' - ' || oe.note as details
  FROM "Herbivorie".ObsEtat oe
  JOIN "Herbivorie".Etat e ON oe.etat = e.etat
  WHERE oe.id = p_plant_id

  ORDER BY date_obs;
END;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Historique_Plant(Plant_id) IS
  'Retourne l''historique complet d''un plant (dimensions, floraison, états) sous forme de vue consolidée de toutes les observations. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : Statistiques_Placette
-- Description : Statistiques d'une placette (nombre de plants, observations)
-- Retourne : Résumé statistique
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Statistiques_Placette(
  p_site Site_id,
  p_zone Zone_id,
  p_placette Placette_id
)
RETURNS TABLE (
  placette Placette_id,
  type_peuplement TEXT,
  date_caracterisation Date_eco,
  nombre_plants BIGINT,
  nombre_observations_dimension BIGINT,
  nombre_floraisons BIGINT,
  nombre_observations_etat BIGINT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT
    pb.plac as placette,
    p.description as type_peuplement,
    pb.date as date_caracterisation,
    COUNT(DISTINCT pl.id) as nombre_plants,
    COUNT(DISTINCT (od.id, od.date)) as nombre_observations_dimension,
    COUNT(DISTINCT of.id) as nombre_floraisons,
    COUNT(DISTINCT (oe.id, oe.date)) as nombre_observations_etat
  FROM "Herbivorie".Placette_Base pb
  JOIN "Herbivorie".Peuplement p ON pb.peuplement = p.peuplement
  LEFT JOIN "Herbivorie".Localisation loc
    ON loc.site = pb.site
   AND loc.zone = pb.zone
   AND loc.placette = pb.plac
   AND loc.date_fin IS NULL
  LEFT JOIN "Herbivorie".Plant pl ON pl.id = loc.plant_id
  LEFT JOIN "Herbivorie".ObsDimension od ON od.id = pl.id
  LEFT JOIN "Herbivorie".ObsFloraison of ON of.id = pl.id
  LEFT JOIN "Herbivorie".ObsEtat oe ON oe.id = pl.id
  WHERE pb.site = p_site
    AND pb.zone = p_zone
    AND pb.plac = p_placette
  GROUP BY pb.plac, p.description, pb.date;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Statistiques_Placette(Site_id, Zone_id, Placette_id) IS
  'Retourne les statistiques d''une placette (nombre de plants, observations). Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : Consulter_Meteo_Periode
-- Description : Conditions météorologiques pour une période donnée
-- Retourne : Vue météo complète avec précipitations
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Consulter_Meteo_Periode(
  p_date_debut Date_eco,
  p_date_fin Date_eco
)
RETURNS TABLE (
  date_observation Date_eco,
  temp_min Temperature,
  temp_max Temperature,
  humidite_min Humidite,
  humidite_max Humidite,
  vent_min Vitesse,
  vent_max Vitesse,
  pression_min Pression,
  pression_max Pression,
  precipitations TEXT,
  note TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT
    m.date,
    m.temp_min,
    m.temp_max,
    m.hum_min,
    m.hum_max,
    m.vent_min,
    m.vent_max,
    m.pres_min,
    m.pres_max,
    COALESCE(
      string_agg(
        tp.libelle || ': ' || op.prec_tot::text || ' mm',
        ', ' ORDER BY tp.libelle
      ),
      'Aucune précipitation'
    ) as precipitations,
    m.note
  FROM "Herbivorie_METEO".Meteo_HP m
  LEFT JOIN "Herbivorie_METEO".ObsPrecipitations op ON m.date = op.date
  LEFT JOIN "Herbivorie_METEO".TypePrecipitations tp ON op.prec_nat = tp.code
  WHERE m.date BETWEEN p_date_debut AND p_date_fin
  GROUP BY m.date, m.temp_min, m.temp_max, m.hum_min, m.hum_max,
           m.vent_min, m.vent_max, m.pres_min, m.pres_max, m.note
  ORDER BY m.date;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Consulter_Meteo_Periode(Date_eco, Date_eco) IS
  'Retourne les conditions météorologiques pour une période donnée avec précipitations. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : Liste_Plants_Floraison
-- Description : Liste des plants ayant fleuri dans une période
-- Retourne : Plants avec date de première floraison
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Liste_Plants_Floraison(
  p_date_debut Date_eco DEFAULT NULL,
  p_date_fin Date_eco DEFAULT NULL
)
RETURNS TABLE (
  plant_id Plant_id,
  placette Placette_id,
  parcelle Parcelle,
  date_floraison Date_eco,
  note TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT
    pla.id,
    pla.placette,
    pla.parcelle,
    of.date,
    of.note
  FROM "Herbivorie".Plant_Localisation_Actuelle pla
  JOIN "Herbivorie".ObsFloraison of ON pla.id = of.id
  WHERE (p_date_debut IS NULL OR of.date >= p_date_debut)
    AND (p_date_fin IS NULL OR of.date <= p_date_fin)
  ORDER BY of.date, pla.placette, pla.parcelle;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Liste_Plants_Floraison(Date_eco, Date_eco) IS
  'Retourne la liste des plants ayant fleuri dans une période donnée avec date de première floraison. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : Plants_Par_Etat
-- Description : Compte le nombre de plants par état à une date donnée
-- Retourne : Statistiques par état
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Plants_Par_Etat(
  p_date Date_eco DEFAULT CURRENT_DATE
)
RETURNS TABLE (
  code_etat Etat_id,
  description_etat TEXT,
  nombre_plants BIGINT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  WITH DernierEtat AS (
    SELECT DISTINCT ON (id)
      id,
      etat,
      date
    FROM "Herbivorie".ObsEtat
    WHERE date <= p_date
    ORDER BY id, date DESC
  )
  SELECT
    e.etat,
    e.description,
    COUNT(de.id) as nombre
  FROM "Herbivorie".Etat e
  LEFT JOIN DernierEtat de ON e.etat = de.etat
  GROUP BY e.etat, e.description
  ORDER BY e.etat;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Plants_Par_Etat(Date_eco) IS
  'Compte le nombre de plants par état à une date donnée. Retourne des statistiques par état. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ===========================================================================
-- FONCTIONS D'ÉVALUATION SIMPLES (Accès direct aux tables)
-- ===========================================================================
-- Ces fonctions permettent aux équipes externes d'accéder aux données
-- des tables principales via des fonctions simples
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- Fonction : Plants_eva
-- Description : Retourne tous les plants
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Plants_eva()
RETURNS TABLE (
  id Plant_id,
  date_identification Date_eco,
  note TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT id, date_identification, note
  FROM "Herbivorie".Plant
  ORDER BY id;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Plants_eva() IS
  'Retourne tous les plants. Fonction d''évaluation simple pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : ObsDimensions_eva
-- Description : Retourne toutes les observations de dimensions
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".ObsDimensions_eva()
RETURNS TABLE (
  id Plant_id,
  longueur INTEGER,
  largeur INTEGER,
  date Date_eco,
  note TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT id, longueur, largeur, date, note
  FROM "Herbivorie".ObsDimension
  ORDER BY id, date DESC;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".ObsDimensions_eva() IS
  'Retourne toutes les observations de dimensions. Fonction d''évaluation simple pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : ObsEtats_eva
-- Description : Retourne toutes les observations d'état
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".ObsEtats_eva()
RETURNS TABLE (
  id Plant_id,
  etat TEXT,
  date Date_eco,
  note TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT id, etat::TEXT, date, note
  FROM "Herbivorie".ObsEtat
  ORDER BY id, date DESC;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".ObsEtats_eva() IS
  'Retourne toutes les observations d''état. Fonction d''évaluation simple pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : ObsFloraisons_eva
-- Description : Retourne toutes les observations de floraison
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".ObsFloraisons_eva()
RETURNS TABLE (
  id Plant_id,
  date Date_eco,
  note TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT id, date, note
  FROM "Herbivorie".ObsFloraison
  ORDER BY id, date;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".ObsFloraisons_eva() IS
  'Retourne toutes les observations de floraison. Fonction d''évaluation simple pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : Localisations_eva
-- Description : Retourne toutes les localisations
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Localisations_eva()
RETURNS TABLE (
  plant_id Plant_id,
  site TEXT,
  zone TEXT,
  placette Placette_id,
  parcelle Parcelle,
  date_debut Date_eco,
  date_fin Date_eco,
  note TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT
    plant_id,
    site::TEXT,
    zone::TEXT,
    placette,
    parcelle,
    date_debut,
    date_fin,
    note
  FROM "Herbivorie".Localisation
  ORDER BY plant_id, date_debut DESC;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Localisations_eva() IS
  'Retourne toutes les localisations. Fonction d''évaluation simple pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : Placettes_eva
-- Description : Retourne toutes les placettes
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Placettes_eva()
RETURNS TABLE (
  site TEXT,
  zone TEXT,
  plac Placette_id,
  peuplement TEXT,
  date Date_eco
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT
    site::TEXT,
    zone::TEXT,
    plac,
    peuplement::TEXT,
    date
  FROM "Herbivorie".Placette_Base
  ORDER BY site, zone, plac;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Placettes_eva() IS
  'Retourne toutes les placettes. Fonction d''évaluation simple pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : Sites_eva
-- Description : Retourne tous les sites
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Sites_eva()
RETURNS TABLE (
  site TEXT,
  nom TEXT,
  description TEXT,
  latitude DECIMAL,
  longitude DECIMAL
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT
    site::TEXT,
    nom,
    description,
    latitude,
    longitude
  FROM "Herbivorie".Site
  ORDER BY site;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Sites_eva() IS
  'Retourne tous les sites. Fonction d''évaluation simple pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : Zones_eva
-- Description : Retourne toutes les zones
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Zones_eva()
RETURNS TABLE (
  site TEXT,
  zone TEXT,
  nom TEXT,
  description TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT
    site::TEXT,
    zone::TEXT,
    nom,
    description
  FROM "Herbivorie".Zone
  ORDER BY site, zone;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Zones_eva() IS
  'Retourne toutes les zones. Fonction d''évaluation simple pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : Etats_eva
-- Description : Retourne tous les états
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Etats_eva()
RETURNS TABLE (
  etat TEXT,
  description TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT etat::TEXT, description
  FROM "Herbivorie".Etat
  ORDER BY etat;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Etats_eva() IS
  'Retourne tous les états. Fonction d''évaluation simple pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : Peuplements_eva
-- Description : Retourne tous les peuplements
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Peuplements_eva()
RETURNS TABLE (
  peuplement TEXT,
  description TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT peuplement::TEXT, description
  FROM "Herbivorie".Peuplement
  ORDER BY peuplement;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Peuplements_eva() IS
  'Retourne tous les peuplements. Fonction d''évaluation simple pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : Arbres_eva
-- Description : Retourne tous les arbres
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".Arbres_eva()
RETURNS TABLE (
  arbre TEXT,
  description TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT arbre::TEXT, description
  FROM "Herbivorie".Arbre
  ORDER BY arbre;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".Arbres_eva() IS
  'Retourne tous les arbres. Fonction d''évaluation simple pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ===========================================================================
-- FONCTIONS D'ÉVALUATION MÉTÉO (Accès direct aux tables météo)
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- Fonction : ObsTemperatures_eva
-- Description : Retourne toutes les observations de température
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".ObsTemperatures_eva()
RETURNS TABLE (
  date Date_eco,
  temp_min INTEGER,
  temp_max INTEGER,
  note TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT date, temp_min::INTEGER, temp_max::INTEGER, note
  FROM "Herbivorie_METEO".ObsTemperature
  ORDER BY date DESC;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".ObsTemperatures_eva() IS
  'Retourne toutes les observations de température. Fonction d''évaluation météo pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : ObsHumidites_eva
-- Description : Retourne toutes les observations d'humidité
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".ObsHumidites_eva()
RETURNS TABLE (
  date Date_eco,
  hum_min INTEGER,
  hum_max INTEGER
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT date, hum_min::INTEGER, hum_max::INTEGER
  FROM "Herbivorie_METEO".ObsHumidite
  ORDER BY date DESC;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".ObsHumidites_eva() IS
  'Retourne toutes les observations d''humidité. Fonction d''évaluation météo pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : ObsVents_eva
-- Description : Retourne toutes les observations de vents
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".ObsVents_eva()
RETURNS TABLE (
  date Date_eco,
  vent_min INTEGER,
  vent_max INTEGER
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT date, vent_min::INTEGER, vent_max::INTEGER
  FROM "Herbivorie_METEO".ObsVents
  ORDER BY date DESC;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".ObsVents_eva() IS
  'Retourne toutes les observations de vents. Fonction d''évaluation météo pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : ObsPressions_eva
-- Description : Retourne toutes les observations de pression
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".ObsPressions_eva()
RETURNS TABLE (
  date Date_eco,
  pres_min INTEGER,
  pres_max INTEGER
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT date, pres_min::INTEGER, pres_max::INTEGER
  FROM "Herbivorie_METEO".ObsPression
  ORDER BY date DESC;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".ObsPressions_eva() IS
  'Retourne toutes les observations de pression. Fonction d''évaluation météo pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : ObsPrecipitations_eva
-- Description : Retourne toutes les observations de précipitations
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".ObsPrecipitations_eva()
RETURNS TABLE (
  date Date_eco,
  prec_nat TEXT,
  prec_tot INTEGER
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT date, prec_nat::TEXT, prec_tot::INTEGER
  FROM "Herbivorie_METEO".ObsPrecipitations
  ORDER BY date DESC;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".ObsPrecipitations_eva() IS
  'Retourne toutes les observations de précipitations. Fonction d''évaluation météo pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ---------------------------------------------------------------------------
-- Fonction : TypePrecipitations_eva
-- Description : Retourne tous les types de précipitations
-- ===========================================================================
CREATE OR REPLACE FUNCTION "Herbivorie_EMIR_Lecture".TypePrecipitations_eva()
RETURNS TABLE (
  code TEXT,
  libelle TEXT
)
LANGUAGE sql
SECURITY DEFINER
AS
$$
  SELECT code::TEXT, libelle
  FROM "Herbivorie_METEO".TypePrecipitations
  ORDER BY code;
$$;

COMMENT ON FUNCTION "Herbivorie_EMIR_Lecture".TypePrecipitations_eva() IS
  'Retourne tous les types de précipitations. Fonction d''évaluation météo pour accès direct aux données via ÉMIR. Fonction SECURITY DEFINER pour accès contrôlé.';

-- ===========================================================================

