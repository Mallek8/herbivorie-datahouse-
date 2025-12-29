
-- Orchestrateur pour l'alimentation complète de toutes les données
--
SET search_path TO "Herbivorie";
-- Site principal : Mont Veyrie
-- NOTE : Les sites des autres équipes seront créés automatiquement
--        lors de l'intégration de leurs données via Placette_ELT()
INSERT INTO "Herbivorie".Site (site, nom, description, latitude, longitude) VALUES
  ('MV', 'Mont Veyrie',
   'Site principal d''observation sur les flancs du mont Veyrie.',
   45.4567, -71.1234)

ON CONFLICT (site) DO UPDATE
SET
  nom = EXCLUDED.nom,
  description = EXCLUDED.description,
  latitude = EXCLUDED.latitude,
  longitude = EXCLUDED.longitude;

INSERT INTO "Herbivorie".Peuplement (peuplement, description) VALUES
     ('FEUI', 'Peuplement feuillu'),
     ('CONI', 'Peuplement coniférien'),
     ('MIXT', 'Peuplement mixte')
   ON CONFLICT (peuplement) DO NOTHING;

   INSERT INTO "Herbivorie".Arbre (arbre, description) VALUES
     ('ACRU', 'Érable rouge'),
     ('BETP', 'Bouleau paper'),
     ('PINB', 'Pin blanc'),
     ('TSCA', 'Pruche du Canada'),
     ('FAGR', 'Hêtre à grandes feuilles')
   ON CONFLICT (arbre) DO NOTHING;

   INSERT INTO "Herbivorie".Etat (etat, description) VALUES
     ('A', 'Plant en dormance'),
     ('B', 'Plant en croissance'),
     ('C', 'Plant senescent')
   ON CONFLICT (etat) DO NOTHING;

CREATE OR REPLACE PROCEDURE ELT_Global ()
LANGUAGE plpgsql AS
$$
BEGIN
  RAISE NOTICE '=== DÉBUT DE L''ALIMENTATION GLOBALE ELT ===';
  
  -- 1. Alimentation des placettes (doit être fait en premier)
  RAISE NOTICE 'Étape 1/4 : Alimentation des placettes...';
  CALL Placette_ELT();
  
  -- 2. Alimentation des plants (nécessite les placettes)
  RAISE NOTICE 'Étape 2/4 : Alimentation des plants...';
  CALL Plant_ELT();
  
  -- 3. Alimentation des observations (nécessite les plants)
  RAISE NOTICE 'Étape 3/4 : Alimentation des observations botaniques...';
  CALL Observations_ELT();
  
  -- 4. Alimentation des données météorologiques (indépendant)
  RAISE NOTICE 'Étape 4/4 : Alimentation des données météorologiques...';
  CALL Meteo_ELT();
  
  RAISE NOTICE '=== ALIMENTATION GLOBALE TERMINÉE ===';
END;
$$;

--
-- ===========================================================================

CALL ELT_Global();


-- Vérifier les sites
SELECT * FROM "Herbivorie".Site;

UPDATE "Herbivorie".Site
SET nom = 'Mont du Lac Sérénité'
WHERE site = 'S01';

-- Vérifier les placettes
SELECT site, zone, plac, COUNT(*) OVER (PARTITION BY site) as total_placettes
FROM "Herbivorie".Placette_Base;

-- Vérifier les plants
SELECT COUNT(*) FROM "Herbivorie".Plant;

-- Vérifier les observations
SELECT
  'ObsDimension' as type, COUNT(*) as nb FROM "Herbivorie".ObsDimension
UNION ALL
SELECT 'ObsEtat', COUNT(*) FROM "Herbivorie".ObsEtat
UNION ALL
SELECT 'ObsFloraison', COUNT(*) FROM "Herbivorie".ObsFloraison;

-- Vérifier les rejets
SELECT * FROM "Herbivorie_Staging".Rejets_Synthese;