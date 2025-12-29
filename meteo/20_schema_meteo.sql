-- Tables météorologiques (Y1)
-- Ajouter les types et les tables requises pour consigner les conditions météorologiques quotidiennes
--

CREATE SCHEMA IF NOT EXISTS "Herbivorie_METEO";

SET search_path TO "Herbivorie";

-- Domaines météorologiques
DO $$
BEGIN
  IF to_regtype('"Herbivorie".Temperature') IS NULL THEN
    EXECUTE $ddl$
      CREATE DOMAIN "Herbivorie".Temperature
  -- Température plausible de l'air ambiant dans le sud du Québec (en Celsius)
  SMALLINT
        CHECK (VALUE BETWEEN -50 AND 50)
    $ddl$;
  END IF;
END;
$$;

COMMENT ON DOMAIN "Herbivorie".Temperature IS
  'Température plausible de l''air ambiant dans le sud du Québec, en degrés Celsius. Valeur entre -50°C et +50°C.';

DO $$
BEGIN
  IF to_regtype('"Herbivorie".Humidite') IS NULL THEN
    EXECUTE $ddl$
      CREATE DOMAIN "Herbivorie".Humidite
  -- Taux d'humidité absolue de l'air ambiant (en pourcentage)
  SMALLINT
        CHECK (VALUE BETWEEN 0 AND 100)
    $ddl$;
  END IF;
END;
$$;

COMMENT ON DOMAIN "Herbivorie".Humidite IS
  'Taux d''humidité absolue de l''air ambiant, en pourcentage. Valeur entre 0% et 100%.';

DO $$
BEGIN
  IF to_regtype('"Herbivorie".Vitesse') IS NULL THEN
    EXECUTE $ddl$
      CREATE DOMAIN "Herbivorie".Vitesse
  -- Vitesse des vents (en km/h)
  SMALLINT
        CHECK (VALUE BETWEEN 0 AND 300)
    $ddl$;
  END IF;
END;
$$;

COMMENT ON DOMAIN "Herbivorie".Vitesse IS
  'Vitesse des vents, en kilomètres par heure (km/h). Valeur entre 0 et 300 km/h.';

DO $$
BEGIN
  IF to_regtype('"Herbivorie".Pression') IS NULL THEN
    EXECUTE $ddl$
      CREATE DOMAIN "Herbivorie".Pression
  -- Pression atmosphérique (en hPa)
  SMALLINT
        CHECK (VALUE BETWEEN 900 AND 1100)
    $ddl$;
  END IF;
END;
$$;

COMMENT ON DOMAIN "Herbivorie".Pression IS
  'Pression atmosphérique, en hectopascals (hPa). Valeur entre 900 et 1100 hPa.';

DO $$
BEGIN
  IF to_regtype('"Herbivorie".HNP') IS NULL THEN
    EXECUTE $ddl$
      CREATE DOMAIN "Herbivorie".HNP
  -- Hauteur normée de précipitations (en mm)
  SMALLINT
        CHECK (VALUE BETWEEN 0 AND 500)
    $ddl$;
  END IF;
END;
$$;

COMMENT ON DOMAIN "Herbivorie".HNP IS
  'Hauteur normée de précipitations, en millimètres (mm). Valeur entre 0 et 500 mm.';

DO $$
BEGIN
  IF to_regtype('"Herbivorie".Code_P') IS NULL THEN
    EXECUTE $ddl$
      CREATE DOMAIN "Herbivorie".Code_P
  -- Code de type de précipitations
  CHAR(1)
        CHECK (VALUE SIMILAR TO '[A-Z]')
    $ddl$;
  END IF;
END;
$$;

COMMENT ON DOMAIN "Herbivorie".Code_P IS
  'Code de type de précipitations. Format : 1 lettre majuscule (G=Grêle, N=Neige, P=Pluie).';

SET search_path TO "Herbivorie_METEO","Herbivorie";

-- Tables météorologiques avec gestion des informations manquantes
CREATE TABLE IF NOT EXISTS ObsTemperature
  -- Répertoire des observations de température.
  -- PRÉDICAT : Il a été observé en date du "date" que la variation de la température
  --            était comprise entre "temp_min" et "temp_max".
  --            À cette occasion, l'observateur a consigné le commentaire "note".
(
  date      Date_eco NOT NULL,
  temp_min  Temperature,
  temp_max  Temperature,
  note      TEXT,
  CONSTRAINT ObsTemperature_cc0 PRIMARY KEY (date),
  CONSTRAINT ObsTemperature_temp_coherent CHECK (temp_min IS NULL OR temp_max IS NULL OR temp_min <= temp_max)
);

COMMENT ON TABLE ObsTemperature IS
  'Répertoire des observations de température. PRÉDICAT : Il a été observé en date du "date" que la variation de la température était comprise entre "temp_min" et "temp_max". À cette occasion, l''observateur a consigné le commentaire "note".';

COMMENT ON COLUMN ObsTemperature.date IS
  'Date de l''observation météorologique (clé primaire).';

COMMENT ON COLUMN ObsTemperature.temp_min IS
  'Température minimale observée durant la journée, en degrés Celsius (optionnelle, -50°C à +50°C).';

COMMENT ON COLUMN ObsTemperature.temp_max IS
  'Température maximale observée durant la journée, en degrés Celsius (optionnelle, -50°C à +50°C).';

COMMENT ON COLUMN ObsTemperature.note IS
  'Note supplémentaire à propos des conditions de température (optionnelle).';

CREATE TABLE IF NOT EXISTS ObsHumidite
  -- Répertoire des observations de taux d'humidité.
  -- PRÉDICAT : Il a été observé en date du "date" que la variation de l'humidité absolue
  --            était comprise entre "hum_min" et "hum_max".
(
  date      Date_eco NOT NULL,
  hum_min   Humidite,
  hum_max   Humidite,
  CONSTRAINT ObsHumidite_cc0 PRIMARY KEY (date),
  CONSTRAINT ObsHumidite_hum_coherent CHECK (hum_min IS NULL OR hum_max IS NULL OR hum_min <= hum_max)
);

COMMENT ON TABLE ObsHumidite IS
  'Répertoire des observations de taux d''humidité. PRÉDICAT : Il a été observé en date du "date" que la variation de l''humidité absolue était comprise entre "hum_min" et "hum_max".';

COMMENT ON COLUMN ObsHumidite.date IS
  'Date de l''observation météorologique (clé primaire).';

COMMENT ON COLUMN ObsHumidite.hum_min IS
  'Taux d''humidité minimal observé durant la journée, en pourcentage (optionnel, 0% à 100%).';

COMMENT ON COLUMN ObsHumidite.hum_max IS
  'Taux d''humidité maximal observé durant la journée, en pourcentage (optionnel, 0% à 100%).';

CREATE TABLE IF NOT EXISTS ObsVents
  -- Répertoire des observations de vitesse des vents.
  -- PRÉDICAT : Il a été observé en date du "date" que la variation de la vitesse des vents
  --            était comprise entre "vent_min" et "vent_max".
(
  date      Date_eco NOT NULL,
  vent_min  Vitesse,
  vent_max  Vitesse,
  CONSTRAINT ObsVents_cc0 PRIMARY KEY (date),
  CONSTRAINT ObsVents_vent_coherent CHECK (vent_min IS NULL OR vent_max IS NULL OR vent_min <= vent_max)
);

COMMENT ON TABLE ObsVents IS
  'Répertoire des observations de vitesse des vents. PRÉDICAT : Il a été observé en date du "date" que la variation de la vitesse des vents était comprise entre "vent_min" et "vent_max".';

COMMENT ON COLUMN ObsVents.date IS
  'Date de l''observation météorologique (clé primaire).';

COMMENT ON COLUMN ObsVents.vent_min IS
  'Vitesse minimale des vents observée durant la journée, en km/h (optionnelle, 0 à 300 km/h).';

COMMENT ON COLUMN ObsVents.vent_max IS
  'Vitesse maximale des vents observée durant la journée, en km/h (optionnelle, 0 à 300 km/h).';

CREATE TABLE IF NOT EXISTS ObsPression
  -- Répertoire des observations de pression atmosphérique.
  -- PRÉDICAT : Il a été observé en date du "date" que la variation de la pression atmosphérique
  --            était comprise entre "pres_min" et "pres_max".
(
  date      Date_eco NOT NULL,
  pres_min  Pression,
  pres_max  Pression,
  CONSTRAINT ObsPression_cc0 PRIMARY KEY (date),
  CONSTRAINT ObsPression_pres_coherent CHECK (pres_min IS NULL OR pres_max IS NULL OR pres_min <= pres_max)
);

COMMENT ON TABLE ObsPression IS
  'Répertoire des observations de pression atmosphérique. PRÉDICAT : Il a été observé en date du "date" que la variation de la pression atmosphérique était comprise entre "pres_min" et "pres_max".';

COMMENT ON COLUMN ObsPression.date IS
  'Date de l''observation météorologique (clé primaire).';

COMMENT ON COLUMN ObsPression.pres_min IS
  'Pression atmosphérique minimale observée durant la journée, en hPa (optionnelle, 900 à 1100 hPa).';

COMMENT ON COLUMN ObsPression.pres_max IS
  'Pression atmosphérique maximale observée durant la journée, en hPa (optionnelle, 900 à 1100 hPa).';

CREATE TABLE IF NOT EXISTS TypePrecipitations
  -- Répertoire des types de précipitation.
(
  code      Code_P NOT NULL,
  libelle   TEXT NOT NULL,
  CONSTRAINT TypePrecipitations_cc0 PRIMARY KEY (code)
);

COMMENT ON TABLE TypePrecipitations IS
  'Répertoire des types de précipitation. Table de référence pour les codes de précipitations (G=Grêle, N=Neige, P=Pluie).';

COMMENT ON COLUMN TypePrecipitations.code IS
  'Code du type de précipitation (clé primaire). Format : 1 lettre majuscule.';

COMMENT ON COLUMN TypePrecipitations.libelle IS
  'Libellé descriptif du type de précipitation (ex: Grêle, Neige, Pluie).';

CREATE TABLE IF NOT EXISTS ObsPrecipitations
  -- Répertoire des observations de l'envergure des précipitations.
  -- PRÉDICAT : Il a été observé en date du "date" que la hauteur normée totale des précipitations
  --            de type "prec_nat" était de "prec_tot".
(
  date      Date_eco NOT NULL,
  prec_tot  HNP,
  prec_nat  Code_P,
  CONSTRAINT ObsPrecipitations_cc0 PRIMARY KEY (date, prec_nat),
  CONSTRAINT ObsPrecipitations_prec_coherent CHECK (prec_tot IS NULL OR prec_nat IS NOT NULL),
  CONSTRAINT ObsPrecipitations_ce0 FOREIGN KEY (prec_nat) REFERENCES TypePrecipitations(code)
);

COMMENT ON TABLE ObsPrecipitations IS
  'Répertoire des observations de l''envergure des précipitations. PRÉDICAT : Il a été observé en date du "date" que la hauteur normée totale des précipitations de type "prec_nat" était de "prec_tot".';

COMMENT ON COLUMN ObsPrecipitations.date IS
  'Date de l''observation météorologique (clé primaire partie 1).';

COMMENT ON COLUMN ObsPrecipitations.prec_tot IS
  'Hauteur normée totale des précipitations, en millimètres (optionnelle, 0 à 500 mm).';

COMMENT ON COLUMN ObsPrecipitations.prec_nat IS
  'Nature/type des précipitations (clé primaire partie 2, clé étrangère vers TypePrecipitations).';

-- Données de référence pour TypePrecipitations
INSERT INTO TypePrecipitations (code, libelle) VALUES ('G', 'Grêle') ON CONFLICT (code) DO NOTHING;
INSERT INTO TypePrecipitations (code, libelle) VALUES ('N', 'Neige') ON CONFLICT (code) DO NOTHING;
INSERT INTO TypePrecipitations (code, libelle) VALUES ('P', 'Pluie') ON CONFLICT (code) DO NOTHING;

--
-- Système ELT météorologique (Y2)
-- Table CarnetMeteo et fonctions de validation/conversion pour données brutes
--

CREATE TABLE IF NOT EXISTS "Herbivorie_Staging".CarnetMeteo
  -- Carnet de terrain contenant les données brutes des observations météorologiques.
  -- La table est utilisée afin de vérifier les données en vue de leur insertion
  -- dans le modèle de données.
(
  temp_min  text,   -- la température minimale,
  temp_max  text,   -- la température maximale,
  hum_min   text,   -- le taux d'humidité absolue minimal (en pourcentage),
  hum_max   text,   -- le taux d'humidité absolue maximal (en pourcentage),
  prec_tot  text,   -- les précipitations totales (en mm),
  prec_nat  text,   -- la nature des précipitations (un texte codifié, voir Code_P et TypePrecipitations),
  vent_min  text,   -- la vitesse minimale des vents (en km/h),
  vent_max  text,   -- la vitesse maximale des vents (en km/h),
  pres_min  text,   -- la pression atmosphérique minimale (en hPa),
  pres_max  text,   -- la pression atmosphérique maximale (en hPa),
  date      text,   -- date de la prise de données
  note      text    -- note supplémentaire à propos des conditions du jour
);

COMMENT ON TABLE "Herbivorie_Staging".CarnetMeteo IS
  'Carnet de terrain contenant les données brutes des observations météorologiques. Table de staging utilisée pour valider les données avant leur insertion dans le modèle de données via Meteo_ELT().';

-- Fonctions de vérification et conversion pour l'ELT
-- IMPORTANT : Ces fonctions doivent être dans le schéma Herbivorie pour être accessibles aux procédures ELT
CREATE OR REPLACE FUNCTION "Herbivorie".Date_eco_verif (argument text)
RETURNS boolean -- vrai SSI valide
LANGUAGE sql AS
$$
WITH
  syntaxe as (
    select argument,
      argument similar to '[0-9]{4}-[0-9]{2}-[0-9]{2}' as syntaxe_ok,
      split_part(argument, '-', 1) as annee_p,
      split_part(argument, '-', 2) as mois_p,
      split_part(argument, '-', 3) as jour_p
    ),
  evaluation as (
    select *,
      case when syntaxe_ok then annee_p::int else 1900 end annee,
      case when syntaxe_ok then mois_p::int else 1 end mois,
      case when syntaxe_ok then jour_p::int else 1 end jour
    from syntaxe),
  verification as (
    select *,
      case
      when mois in (1,3,5,7,8,10,12) then jour between 1 and 31
      when mois in (4,6,9,11) then jour between 1 and 30
      when mois = 2 then
        case when annee/4*4 = annee and (annee/100*100 <> annee or annee/400*400 = annee)
        then jour between 1 and 29
        else jour between 1 and 28 end
      else false end as valide
    from evaluation)
select
  syntaxe_ok and valide and (annee between 2016 and 2030) as resultat
from verification
$$;

CREATE OR REPLACE FUNCTION "Herbivorie".Date_eco_conv (argument text)
RETURNS date_eco
LANGUAGE sql AS
$$
select to_date(argument, 'yyyy-mm-dd')
$$;

COMMENT ON FUNCTION "Herbivorie".Date_eco_verif(text) IS
  'Vérifie la validité d''une date écologique au format AAAA-MM-JJ. Retourne vrai si la date est valide et entre 2016 et 2030.';

COMMENT ON FUNCTION "Herbivorie".Date_eco_conv(text) IS
  'Convertit une chaîne de caractères en type Date_eco. Format attendu : AAAA-MM-JJ.';

CREATE OR REPLACE FUNCTION "Herbivorie".Entier_verif (argument text, min integer, max integer)
RETURNS boolean -- vrai SSI valide
LANGUAGE sql AS
$$
select
  case
    when argument similar to '(-)?[0-9]{1,6}' then
      cast (argument as integer) between min and max
    else
      false
  end
$$;

COMMENT ON FUNCTION "Herbivorie".Entier_verif(text, integer, integer) IS
  'Vérifie qu''un entier est valide et compris entre min et max. Utilisé pour valider les valeurs numériques des données météorologiques.';

CREATE OR REPLACE FUNCTION "Herbivorie".Temperature_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select "Herbivorie".Entier_verif(argument, -50, 50);
$$;

COMMENT ON FUNCTION "Herbivorie".Temperature_verif(text) IS
  'Vérifie qu''une température est valide (entre -50°C et +50°C).';

CREATE OR REPLACE FUNCTION "Herbivorie".Temperature_conv (argument text)
RETURNS "Herbivorie".Temperature
LANGUAGE sql AS
$$
select CAST (argument AS "Herbivorie".Temperature);
$$;

COMMENT ON FUNCTION "Herbivorie".Temperature_conv(text) IS
  'Convertit une chaîne de caractères en type Temperature.';

CREATE OR REPLACE FUNCTION "Herbivorie".Humidite_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select "Herbivorie".Entier_verif(argument, 0, 100);
$$;

COMMENT ON FUNCTION "Herbivorie".Humidite_verif(text) IS
  'Vérifie qu''un taux d''humidité est valide (entre 0% et 100%).';

CREATE OR REPLACE FUNCTION "Herbivorie".Humidite_conv (argument text)
RETURNS "Herbivorie".Humidite
LANGUAGE sql AS
$$
select CAST (argument AS "Herbivorie".Humidite);
$$;

COMMENT ON FUNCTION "Herbivorie".Humidite_conv(text) IS
  'Convertit une chaîne de caractères en type Humidite.';

CREATE OR REPLACE FUNCTION "Herbivorie".Vitesse_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select "Herbivorie".Entier_verif(argument, 0, 300);
$$;

COMMENT ON FUNCTION "Herbivorie".Vitesse_verif(text) IS
  'Vérifie qu''une vitesse de vent est valide (entre 0 et 300 km/h).';

CREATE OR REPLACE FUNCTION "Herbivorie".Vitesse_conv (argument text)
RETURNS "Herbivorie".Vitesse
LANGUAGE sql AS
$$
select CAST (argument AS "Herbivorie".Vitesse);
$$;

COMMENT ON FUNCTION "Herbivorie".Vitesse_conv(text) IS
  'Convertit une chaîne de caractères en type Vitesse.';

CREATE OR REPLACE FUNCTION "Herbivorie".Pression_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select "Herbivorie".Entier_verif(argument, 900, 1100);
$$;

COMMENT ON FUNCTION "Herbivorie".Pression_verif(text) IS
  'Vérifie qu''une pression atmosphérique est valide (entre 900 et 1100 hPa).';

CREATE OR REPLACE FUNCTION "Herbivorie".Pression_conv (argument text)
RETURNS "Herbivorie".Pression
LANGUAGE sql AS
$$
select CAST (argument AS "Herbivorie".Pression);
$$;

COMMENT ON FUNCTION "Herbivorie".Pression_conv(text) IS
  'Convertit une chaîne de caractères en type Pression.';

CREATE OR REPLACE FUNCTION "Herbivorie".HNP_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select "Herbivorie".Entier_verif(argument, 0, 500);
$$;

COMMENT ON FUNCTION "Herbivorie".HNP_verif(text) IS
  'Vérifie qu''une hauteur de précipitations est valide (entre 0 et 500 mm).';

CREATE OR REPLACE FUNCTION "Herbivorie".HNP_conv (argument text)
RETURNS "Herbivorie".HNP
LANGUAGE sql AS
$$
select CAST (argument AS "Herbivorie".HNP);
$$;

COMMENT ON FUNCTION "Herbivorie".HNP_conv(text) IS
  'Convertit une chaîne de caractères en type HNP.';

CREATE OR REPLACE FUNCTION "Herbivorie".Code_P_verif (argument text)
RETURNS boolean
LANGUAGE sql AS
$$
select argument in (select code from "Herbivorie_METEO".TypePrecipitations);
$$;

COMMENT ON FUNCTION "Herbivorie".Code_P_verif(text) IS
  'Vérifie qu''un code de précipitation existe dans la table TypePrecipitations.';

CREATE OR REPLACE FUNCTION "Herbivorie".Code_P_conv (argument text)
RETURNS "Herbivorie".Code_P
LANGUAGE sql AS
$$
select CAST (argument AS "Herbivorie".Code_P);
$$;

COMMENT ON FUNCTION "Herbivorie".Code_P_conv(text) IS
  'Convertit une chaîne de caractères en type Code_P.';

CREATE OR REPLACE PROCEDURE "Herbivorie".Meteo_ELT ()
LANGUAGE plpgsql AS
$$
BEGIN
  WITH src AS (
    SELECT
      cm.*,
      to_jsonb(cm) AS ligne_raw,
      COALESCE("Herbivorie".Date_eco_verif(cm.date), false)      AS ok_date,
      COALESCE("Herbivorie".Temperature_verif(cm.temp_min), false) AS ok_temp_min,
      COALESCE("Herbivorie".Temperature_verif(cm.temp_max), false) AS ok_temp_max,
      COALESCE("Herbivorie".Humidite_verif(cm.hum_min), false)   AS ok_hum_min,
      COALESCE("Herbivorie".Humidite_verif(cm.hum_max), false)   AS ok_hum_max,
      COALESCE("Herbivorie".Vitesse_verif(cm.vent_min), false)   AS ok_vent_min,
      COALESCE("Herbivorie".Vitesse_verif(cm.vent_max), false)   AS ok_vent_max,
      COALESCE("Herbivorie".Pression_verif(cm.pres_min), false)  AS ok_pres_min,
      COALESCE("Herbivorie".Pression_verif(cm.pres_max), false)  AS ok_pres_max,
      COALESCE("Herbivorie".HNP_verif(cm.prec_tot), false)       AS ok_prec_tot,
      COALESCE("Herbivorie".Code_P_verif(cm.prec_nat), false)    AS ok_prec_nat
    FROM "Herbivorie_Staging".CarnetMeteo cm
  ),
  enriched AS (
    SELECT
      src.*,
      CASE
        WHEN ok_temp_min AND ok_temp_max THEN "Herbivorie".Temperature_conv(src.temp_min) <= "Herbivorie".Temperature_conv(src.temp_max)
        ELSE false
      END AS ok_temp_coherent,
      CASE
        WHEN ok_hum_min AND ok_hum_max THEN "Herbivorie".Humidite_conv(src.hum_min) <= "Herbivorie".Humidite_conv(src.hum_max)
        ELSE false
      END AS ok_hum_coherent,
      CASE
        WHEN ok_vent_min AND ok_vent_max THEN "Herbivorie".Vitesse_conv(src.vent_min) <= "Herbivorie".Vitesse_conv(src.vent_max)
        ELSE false
      END AS ok_vent_coherent,
      CASE
        WHEN ok_pres_min AND ok_pres_max THEN "Herbivorie".Pression_conv(src.pres_min) <= "Herbivorie".Pression_conv(src.pres_max)
        ELSE false
      END AS ok_pres_coherent
    FROM src
  )
  INSERT INTO "Herbivorie_METEO".ObsTemperature (date, temp_min, temp_max, note)
  SELECT DISTINCT ON (date)
    "Herbivorie".Date_eco_conv(date)      AS date,
    "Herbivorie".Temperature_conv(temp_min) AS temp_min,
    "Herbivorie".Temperature_conv(temp_max) AS temp_max,
    COALESCE(note, '')       AS note
  FROM enriched
  WHERE ok_date AND ok_temp_min AND ok_temp_max AND ok_temp_coherent
  ORDER BY date, temp_min, temp_max
  ON CONFLICT (date) DO UPDATE
  SET
    temp_min = EXCLUDED.temp_min,
    temp_max = EXCLUDED.temp_max,
    note     = EXCLUDED.note;

  WITH src AS (
    SELECT
      cm.*,
      to_jsonb(cm) AS ligne_raw,
      COALESCE("Herbivorie".Date_eco_verif(cm.date), false)      AS ok_date,
      COALESCE("Herbivorie".Temperature_verif(cm.temp_min), false) AS ok_temp_min,
      COALESCE("Herbivorie".Temperature_verif(cm.temp_max), false) AS ok_temp_max,
      COALESCE("Herbivorie".Humidite_verif(cm.hum_min), false)   AS ok_hum_min,
      COALESCE("Herbivorie".Humidite_verif(cm.hum_max), false)   AS ok_hum_max,
      COALESCE("Herbivorie".Vitesse_verif(cm.vent_min), false)   AS ok_vent_min,
      COALESCE("Herbivorie".Vitesse_verif(cm.vent_max), false)   AS ok_vent_max,
      COALESCE("Herbivorie".Pression_verif(cm.pres_min), false)  AS ok_pres_min,
      COALESCE("Herbivorie".Pression_verif(cm.pres_max), false)  AS ok_pres_max,
      COALESCE("Herbivorie".HNP_verif(cm.prec_tot), false)       AS ok_prec_tot,
      COALESCE("Herbivorie".Code_P_verif(cm.prec_nat), false)    AS ok_prec_nat
    FROM "Herbivorie_Staging".CarnetMeteo cm
  ),
  enriched AS (
    SELECT
      src.*,
      CASE
        WHEN ok_temp_min AND ok_temp_max THEN "Herbivorie".Temperature_conv(src.temp_min) <= "Herbivorie".Temperature_conv(src.temp_max)
        ELSE false
      END AS ok_temp_coherent,
      CASE
        WHEN ok_hum_min AND ok_hum_max THEN "Herbivorie".Humidite_conv(src.hum_min) <= "Herbivorie".Humidite_conv(src.hum_max)
        ELSE false
      END AS ok_hum_coherent,
      CASE
        WHEN ok_vent_min AND ok_vent_max THEN "Herbivorie".Vitesse_conv(src.vent_min) <= "Herbivorie".Vitesse_conv(src.vent_max)
        ELSE false
      END AS ok_vent_coherent,
      CASE
        WHEN ok_pres_min AND ok_pres_max THEN "Herbivorie".Pression_conv(src.pres_min) <= "Herbivorie".Pression_conv(src.pres_max)
        ELSE false
      END AS ok_pres_coherent
    FROM src
  )
  INSERT INTO "Herbivorie_METEO".ObsHumidite (date, hum_min, hum_max)
  SELECT DISTINCT ON (date)
    "Herbivorie".Date_eco_conv(date)    AS date,
    "Herbivorie".Humidite_conv(hum_min) AS hum_min,
    "Herbivorie".Humidite_conv(hum_max) AS hum_max
  FROM enriched
  WHERE ok_date AND ok_hum_min AND ok_hum_max AND ok_hum_coherent
  ORDER BY date, hum_min, hum_max
  ON CONFLICT (date) DO UPDATE
  SET
    hum_min = EXCLUDED.hum_min,
    hum_max = EXCLUDED.hum_max;

  WITH src AS (
    SELECT
      cm.*,
      to_jsonb(cm) AS ligne_raw,
      COALESCE("Herbivorie".Date_eco_verif(cm.date), false)      AS ok_date,
      COALESCE("Herbivorie".Temperature_verif(cm.temp_min), false) AS ok_temp_min,
      COALESCE("Herbivorie".Temperature_verif(cm.temp_max), false) AS ok_temp_max,
      COALESCE("Herbivorie".Humidite_verif(cm.hum_min), false)   AS ok_hum_min,
      COALESCE("Herbivorie".Humidite_verif(cm.hum_max), false)   AS ok_hum_max,
      COALESCE("Herbivorie".Vitesse_verif(cm.vent_min), false)   AS ok_vent_min,
      COALESCE("Herbivorie".Vitesse_verif(cm.vent_max), false)   AS ok_vent_max,
      COALESCE("Herbivorie".Pression_verif(cm.pres_min), false)  AS ok_pres_min,
      COALESCE("Herbivorie".Pression_verif(cm.pres_max), false)  AS ok_pres_max,
      COALESCE("Herbivorie".HNP_verif(cm.prec_tot), false)       AS ok_prec_tot,
      COALESCE("Herbivorie".Code_P_verif(cm.prec_nat), false)    AS ok_prec_nat
    FROM "Herbivorie_Staging".CarnetMeteo cm
  ),
  enriched AS (
    SELECT
      src.*,
      CASE
        WHEN ok_temp_min AND ok_temp_max THEN "Herbivorie".Temperature_conv(src.temp_min) <= "Herbivorie".Temperature_conv(src.temp_max)
        ELSE false
      END AS ok_temp_coherent,
      CASE
        WHEN ok_hum_min AND ok_hum_max THEN "Herbivorie".Humidite_conv(src.hum_min) <= "Herbivorie".Humidite_conv(src.hum_max)
        ELSE false
      END AS ok_hum_coherent,
      CASE
        WHEN ok_vent_min AND ok_vent_max THEN "Herbivorie".Vitesse_conv(src.vent_min) <= "Herbivorie".Vitesse_conv(src.vent_max)
        ELSE false
      END AS ok_vent_coherent,
      CASE
        WHEN ok_pres_min AND ok_pres_max THEN "Herbivorie".Pression_conv(src.pres_min) <= "Herbivorie".Pression_conv(src.pres_max)
        ELSE false
      END AS ok_pres_coherent
    FROM src
  )
  INSERT INTO "Herbivorie_METEO".ObsVents (date, vent_min, vent_max)
  SELECT DISTINCT ON (date)
    "Herbivorie".Date_eco_conv(date)    AS date,
    "Herbivorie".Vitesse_conv(vent_min) AS vent_min,
    "Herbivorie".Vitesse_conv(vent_max) AS vent_max
  FROM enriched
  WHERE ok_date AND ok_vent_min AND ok_vent_max AND ok_vent_coherent
  ORDER BY date, vent_min, vent_max
  ON CONFLICT (date) DO UPDATE
  SET
    vent_min = EXCLUDED.vent_min,
    vent_max = EXCLUDED.vent_max;

  WITH src AS (
    SELECT
      cm.*,
      to_jsonb(cm) AS ligne_raw,
      COALESCE("Herbivorie".Date_eco_verif(cm.date), false)      AS ok_date,
      COALESCE("Herbivorie".Temperature_verif(cm.temp_min), false) AS ok_temp_min,
      COALESCE("Herbivorie".Temperature_verif(cm.temp_max), false) AS ok_temp_max,
      COALESCE("Herbivorie".Humidite_verif(cm.hum_min), false)   AS ok_hum_min,
      COALESCE("Herbivorie".Humidite_verif(cm.hum_max), false)   AS ok_hum_max,
      COALESCE("Herbivorie".Vitesse_verif(cm.vent_min), false)   AS ok_vent_min,
      COALESCE("Herbivorie".Vitesse_verif(cm.vent_max), false)   AS ok_vent_max,
      COALESCE("Herbivorie".Pression_verif(cm.pres_min), false)  AS ok_pres_min,
      COALESCE("Herbivorie".Pression_verif(cm.pres_max), false)  AS ok_pres_max,
      COALESCE("Herbivorie".HNP_verif(cm.prec_tot), false)       AS ok_prec_tot,
      COALESCE("Herbivorie".Code_P_verif(cm.prec_nat), false)    AS ok_prec_nat
    FROM "Herbivorie_Staging".CarnetMeteo cm
  ),
  enriched AS (
    SELECT
      src.*,
      CASE
        WHEN ok_temp_min AND ok_temp_max THEN "Herbivorie".Temperature_conv(src.temp_min) <= "Herbivorie".Temperature_conv(src.temp_max)
        ELSE false
      END AS ok_temp_coherent,
      CASE
        WHEN ok_hum_min AND ok_hum_max THEN "Herbivorie".Humidite_conv(src.hum_min) <= "Herbivorie".Humidite_conv(src.hum_max)
        ELSE false
      END AS ok_hum_coherent,
      CASE
        WHEN ok_vent_min AND ok_vent_max THEN "Herbivorie".Vitesse_conv(src.vent_min) <= "Herbivorie".Vitesse_conv(src.vent_max)
        ELSE false
      END AS ok_vent_coherent,
      CASE
        WHEN ok_pres_min AND ok_pres_max THEN "Herbivorie".Pression_conv(src.pres_min) <= "Herbivorie".Pression_conv(src.pres_max)
        ELSE false
      END AS ok_pres_coherent
    FROM src
  )
  INSERT INTO "Herbivorie_METEO".ObsPression (date, pres_min, pres_max)
  SELECT DISTINCT ON (date)
    "Herbivorie".Date_eco_conv(date)    AS date,
    "Herbivorie".Pression_conv(pres_min) AS pres_min,
    "Herbivorie".Pression_conv(pres_max) AS pres_max
  FROM enriched
  WHERE ok_date AND ok_pres_min AND ok_pres_max AND ok_pres_coherent
  ORDER BY date, pres_min, pres_max
  ON CONFLICT (date) DO UPDATE
  SET
    pres_min = EXCLUDED.pres_min,
    pres_max = EXCLUDED.pres_max;

  WITH src AS (
    SELECT
      cm.*,
      to_jsonb(cm) AS ligne_raw,
      COALESCE("Herbivorie".Date_eco_verif(cm.date), false)      AS ok_date,
      COALESCE("Herbivorie".HNP_verif(cm.prec_tot), false)       AS ok_prec_tot,
      COALESCE("Herbivorie".Code_P_verif(cm.prec_nat), false)    AS ok_prec_nat
    FROM "Herbivorie_Staging".CarnetMeteo cm
  )
  INSERT INTO "Herbivorie_METEO".ObsPrecipitations (date, prec_tot, prec_nat)
  SELECT
    "Herbivorie".Date_eco_conv(date)   AS date,
    "Herbivorie".HNP_conv(prec_tot)    AS prec_tot,
    "Herbivorie".Code_P_conv(prec_nat) AS prec_nat
  FROM src
  WHERE ok_date AND ok_prec_tot AND ok_prec_nat
  ON CONFLICT (date, prec_nat) DO UPDATE
  SET
    prec_tot = EXCLUDED.prec_tot;

  -- Rejets Température
  WITH src AS (
    SELECT
      cm.*,
      to_jsonb(cm) AS ligne_raw,
      COALESCE("Herbivorie".Date_eco_verif(cm.date), false)      AS ok_date,
      COALESCE("Herbivorie".Temperature_verif(cm.temp_min), false) AS ok_temp_min,
      COALESCE("Herbivorie".Temperature_verif(cm.temp_max), false) AS ok_temp_max
    FROM "Herbivorie_Staging".CarnetMeteo cm
  ),
  enriched AS (
    SELECT
      src.*,
      (ok_temp_min AND ok_temp_max AND "Herbivorie".Temperature_conv(src.temp_min) <= "Herbivorie".Temperature_conv(src.temp_max)) AS ok_temp_coherent
    FROM src
  )
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'METEO_TEMPERATURE',
    COALESCE(
      concat_ws(' ; ',
        CASE WHEN NOT ok_date THEN 'Date invalide' END,
        CASE WHEN NOT ok_temp_min THEN 'Température minimale invalide (-50 à 50)' END,
        CASE WHEN NOT ok_temp_max THEN 'Température maximale invalide (-50 à 50)' END,
        CASE WHEN ok_temp_min AND ok_temp_max AND NOT ok_temp_coherent THEN 'Incohérence : temp_min > temp_max' END
      ),
      'Rejet sans motif identifié'
    ),
    'Meteo_ELT - ObsTemperature',
    ligne_raw
  FROM enriched
  WHERE NOT (ok_date AND ok_temp_min AND ok_temp_max AND ok_temp_coherent);

  -- Rejets Humidité
  WITH src AS (
    SELECT
      cm.*,
      to_jsonb(cm) AS ligne_raw,
      COALESCE("Herbivorie".Date_eco_verif(cm.date), false)      AS ok_date,
      COALESCE("Herbivorie".Humidite_verif(cm.hum_min), false)   AS ok_hum_min,
      COALESCE("Herbivorie".Humidite_verif(cm.hum_max), false)   AS ok_hum_max
    FROM "Herbivorie_Staging".CarnetMeteo cm
  ),
  enriched AS (
    SELECT
      src.*,
      (ok_hum_min AND ok_hum_max AND "Herbivorie".Humidite_conv(src.hum_min) <= "Herbivorie".Humidite_conv(src.hum_max)) AS ok_hum_coherent
    FROM src
  )
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'METEO_HUMIDITE',
    COALESCE(
      concat_ws(' ; ',
        CASE WHEN NOT ok_date THEN 'Date invalide' END,
        CASE WHEN NOT ok_hum_min THEN 'Humidité minimale invalide (0-100)' END,
        CASE WHEN NOT ok_hum_max THEN 'Humidité maximale invalide (0-100)' END,
        CASE WHEN ok_hum_min AND ok_hum_max AND NOT ok_hum_coherent THEN 'Incohérence : hum_min > hum_max' END
      ),
      'Rejet sans motif identifié'
    ),
    'Meteo_ELT - ObsHumidite',
    ligne_raw
  FROM enriched
  WHERE NOT (ok_date AND ok_hum_min AND ok_hum_max AND ok_hum_coherent);

  -- Rejets Vents
  WITH src AS (
    SELECT
      cm.*,
      to_jsonb(cm) AS ligne_raw,
      COALESCE("Herbivorie".Date_eco_verif(cm.date), false)      AS ok_date,
      COALESCE("Herbivorie".Vitesse_verif(cm.vent_min), false)   AS ok_vent_min,
      COALESCE("Herbivorie".Vitesse_verif(cm.vent_max), false)   AS ok_vent_max
    FROM "Herbivorie_Staging".CarnetMeteo cm
  ),
  enriched AS (
    SELECT
      src.*,
      (ok_vent_min AND ok_vent_max AND "Herbivorie".Vitesse_conv(src.vent_min) <= "Herbivorie".Vitesse_conv(src.vent_max)) AS ok_vent_coherent
    FROM src
  )
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'METEO_VENT',
    COALESCE(
      concat_ws(' ; ',
        CASE WHEN NOT ok_date THEN 'Date invalide' END,
        CASE WHEN NOT ok_vent_min THEN 'Vitesse minimale invalide (0-300)' END,
        CASE WHEN NOT ok_vent_max THEN 'Vitesse maximale invalide (0-300)' END,
        CASE WHEN ok_vent_min AND ok_vent_max AND NOT ok_vent_coherent THEN 'Incohérence : vent_min > vent_max' END
      ),
      'Rejet sans motif identifié'
    ),
    'Meteo_ELT - ObsVents',
    ligne_raw
  FROM enriched
  WHERE NOT (ok_date AND ok_vent_min AND ok_vent_max AND ok_vent_coherent);

  -- Rejets Pression
  WITH src AS (
    SELECT
      cm.*,
      to_jsonb(cm) AS ligne_raw,
      COALESCE("Herbivorie".Date_eco_verif(cm.date), false)      AS ok_date,
      COALESCE("Herbivorie".Pression_verif(cm.pres_min), false)  AS ok_pres_min,
      COALESCE("Herbivorie".Pression_verif(cm.pres_max), false)  AS ok_pres_max
    FROM "Herbivorie_Staging".CarnetMeteo cm
  ),
  enriched AS (
    SELECT
      src.*,
      (ok_pres_min AND ok_pres_max AND "Herbivorie".Pression_conv(src.pres_min) <= "Herbivorie".Pression_conv(src.pres_max)) AS ok_pres_coherent
    FROM src
  )
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'METEO_PRESSION',
    COALESCE(
      concat_ws(' ; ',
        CASE WHEN NOT ok_date THEN 'Date invalide' END,
        CASE WHEN NOT ok_pres_min THEN 'Pression minimale invalide (900-1100)' END,
        CASE WHEN NOT ok_pres_max THEN 'Pression maximale invalide (900-1100)' END,
        CASE WHEN ok_pres_min AND ok_pres_max AND NOT ok_pres_coherent THEN 'Incohérence : pres_min > pres_max' END
      ),
      'Rejet sans motif identifié'
    ),
    'Meteo_ELT - ObsPression',
    ligne_raw
  FROM enriched
  WHERE NOT (ok_date AND ok_pres_min AND ok_pres_max AND ok_pres_coherent);

  -- Rejets Précipitations
  WITH src AS (
    SELECT
      cm.*,
      to_jsonb(cm) AS ligne_raw,
      COALESCE("Herbivorie".Date_eco_verif(cm.date), false)      AS ok_date,
      COALESCE("Herbivorie".HNP_verif(cm.prec_tot), false)       AS ok_prec_tot,
      COALESCE("Herbivorie".Code_P_verif(cm.prec_nat), false)    AS ok_prec_nat
    FROM "Herbivorie_Staging".CarnetMeteo cm
  )
  INSERT INTO "Herbivorie_Staging".Rejets (flux, motif, details, ligne)
  SELECT
    'METEO_PRECIPITATIONS',
    COALESCE(
      concat_ws(' ; ',
        CASE WHEN NOT ok_date THEN 'Date invalide' END,
        CASE WHEN NOT ok_prec_tot THEN 'Total de précipitations invalide (0-500)' END,
        CASE WHEN NOT ok_prec_nat THEN 'Code de précipitation invalide (TypePrecipitations)' END
      ),
      'Rejet sans motif identifié'
    ),
    'Meteo_ELT - ObsPrecipitations',
    ligne_raw
  FROM src
  WHERE NOT (ok_date AND ok_prec_tot AND ok_prec_nat);

  RAISE NOTICE 'Alimentation des données météo effectuée depuis Herbivorie_Staging.CarnetMeteo (avec traçabilité des rejets).';
END;
$$;

COMMENT ON PROCEDURE "Herbivorie".Meteo_ELT() IS
  'Procédure ELT pour l''alimentation des données météorologiques depuis CarnetMeteo. Valide, convertit et insère les données dans les tables de production (ObsTemperature, ObsHumidite, ObsVents, ObsPression, ObsPrecipitations). Enregistre les rejets dans la table Rejets.';

--
-- Vue météorologique (Y3)
-- Définir une vue donnant les conditions météorologiques complètes hors précipitation
--

CREATE OR REPLACE VIEW Meteo_HP
(
  date      ,   -- date de la prise de donnée
  note      ,   -- note supplémentaire à propos des conditions du jour
  temp_min  ,   -- la température minimale,
  temp_max  ,   -- la température maximale,
  hum_min   ,   -- le taux d'humidité absolue minimal (en pourcentage),
  hum_max   ,   -- le taux d'humidité absolue maximal (en pourcentage),
  vent_min  ,   -- la vitesse minimale des vents (en km/h),
  vent_max  ,   -- la vitesse maximale des vents (en km/h),
  pres_min  ,   -- la pression atmosphérique minimale (en hPa),
  pres_max      -- la pression atmosphérique maximale (en hPa),
) AS
  SELECT
    t.date,
    t.note,
    t.temp_min,
    t.temp_max,
    h.hum_min,
    h.hum_max,
    v.vent_min,
    v.vent_max,
    p.pres_min,
    p.pres_max
  FROM ObsTemperature t
    NATURAL JOIN ObsHumidite h
    NATURAL JOIN ObsVents v
    NATURAL JOIN ObsPression p;

COMMENT ON VIEW Meteo_HP IS
  'Vue météorologique consolidée donnant les conditions météorologiques complètes hors précipitation (HP = Hors Précipitations). Jointure naturelle de ObsTemperature, ObsHumidite, ObsVents et ObsPression sur la date. Facilite la consultation des données météo quotidiennes.';

--
-- Procédures météorologiques (Y4-Y5)
--

CREATE OR REPLACE PROCEDURE Supprimer_Donnees_Meteo_Froides(
  p_date_debut DATE,
  p_date_fin DATE,
  p_temperature_seuil SMALLINT
)
LANGUAGE plpgsql AS
$$
BEGIN
  -- ========================================================================
  -- Clarification Y4
  -- Objet  : Supprimer uniquement les températures fautives (temp_min < seuil)
  -- Pourquoi : Éviter tout effet de bord sur les autres tables météo.
  -- Effet    : Nettoyage ciblé des valeurs aberrantes, traçabilité par NOTICE.
  -- ========================================================================
  -- Clarification Y4: ne supprimer que les températures fautives
  DELETE FROM ObsTemperature
  WHERE date BETWEEN p_date_debut AND p_date_fin
    AND temp_min < p_temperature_seuil;

  RAISE NOTICE 'Suppression des températures < % entre % et % effectuée.',
    p_temperature_seuil, p_date_debut, p_date_fin;
END;
$$;

COMMENT ON PROCEDURE Supprimer_Donnees_Meteo_Froides(DATE, DATE, SMALLINT) IS
  'Supprime uniquement les températures fautives (temp_min < seuil) dans une période donnée. Évite tout effet de bord sur les autres tables météo.';

CREATE OR REPLACE PROCEDURE Ajuster_Temperatures(
  p_date_debut DATE,
  p_date_fin DATE,
  p_pourcentage_ajustement DECIMAL(5,2)
)
LANGUAGE plpgsql AS
$$
DECLARE
  v_coefficient DECIMAL(5,4);
BEGIN
  v_coefficient := 1.0 + (p_pourcentage_ajustement / 100.0);

  UPDATE ObsTemperature
  SET temp_min = ROUND(temp_min * v_coefficient)
  WHERE date BETWEEN p_date_debut AND p_date_fin;

  UPDATE ObsTemperature
  SET temp_max = ROUND(temp_max * v_coefficient)
  WHERE date BETWEEN p_date_debut AND p_date_fin;

  RAISE NOTICE 'Ajustement de %.% appliqué aux températures du % au %',
    p_pourcentage_ajustement, '%', p_date_debut, p_date_fin;
END;
$$;

COMMENT ON PROCEDURE Ajuster_Temperatures(DATE, DATE, DECIMAL) IS
  'Ajuste les températures (min et max) d''une période selon un pourcentage donné. Applique un coefficient multiplicateur aux valeurs existantes.';

--

