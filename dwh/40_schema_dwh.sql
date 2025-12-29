/*
===============================================================================
Herbivorie_DWH - Schéma dimensionnel (J3)
-----------------------------------------------------------------------------
- Dimensions :
    * dim_date
    * dim_site
    * dim_plant
    * dim_observation_type
    * dim_meteo
- Faits :
    * fait_observation
    * fait_floraison
    * fait_meteo_jour
-----------------------------------------------------------------------------
*/
SET search_path TO "Herbivorie";
DROP SCHEMA IF EXISTS "Herbivorie_DWH" CASCADE;
CREATE SCHEMA "Herbivorie_DWH";
SET search_path TO "Herbivorie_DWH";

CREATE TABLE dim_date (
  date_id SERIAL PRIMARY KEY,
  date_value DATE NOT NULL UNIQUE,
  annee INTEGER NOT NULL,
  mois INTEGER NOT NULL,
  jour INTEGER NOT NULL,
  semaine INTEGER NOT NULL,
  trimestre INTEGER NOT NULL,
  saison TEXT NOT NULL
);

CREATE TABLE dim_site (
  site_id SERIAL PRIMARY KEY,
  site_code TEXT NOT NULL,
  zone_code TEXT NOT NULL,
  placette_code TEXT NOT NULL,
  peuplement TEXT,
  description TEXT,
  UNIQUE(site_code, zone_code, placette_code)
);

CREATE TABLE dim_plant (
  plant_key SERIAL PRIMARY KEY,
  plant_id TEXT NOT NULL UNIQUE,
  parcelle TEXT,
  date_identification DATE,
  note TEXT
);

CREATE TABLE dim_observation_type (
  observation_type_key SERIAL PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  description TEXT NOT NULL
);

CREATE TABLE dim_meteo (
  meteo_key SERIAL PRIMARY KEY,
  station_code TEXT NOT NULL UNIQUE,
  note TEXT
);

CREATE TABLE fait_observation (
  observation_id BIGSERIAL PRIMARY KEY,
  date_key INTEGER REFERENCES dim_date(date_id),
  site_key INTEGER REFERENCES dim_site(site_id),
  plant_key INTEGER REFERENCES dim_plant(plant_key),
  observation_type_key INTEGER REFERENCES dim_observation_type(observation_type_key),
  longueur_mm INTEGER,
  largeur_mm INTEGER,
  etat_code TEXT,
  note TEXT
);

CREATE TABLE fait_floraison (
  floraison_id BIGSERIAL PRIMARY KEY,
  date_key INTEGER REFERENCES dim_date(date_id),
  site_key INTEGER REFERENCES dim_site(site_id),
  plant_key INTEGER REFERENCES dim_plant(plant_key),
  note TEXT
);

CREATE TABLE fait_meteo_jour (
  meteo_id BIGSERIAL PRIMARY KEY,
  date_key INTEGER REFERENCES dim_date(date_id),
  meteo_key INTEGER REFERENCES dim_meteo(meteo_key),
  temp_min INTEGER,
  temp_max INTEGER,
  humidite_min INTEGER,
  humidite_max INTEGER,
  vent_min INTEGER,
  vent_max INTEGER,
  pres_min INTEGER,
  pres_max INTEGER,
  precipitations TEXT,
  note TEXT
);

