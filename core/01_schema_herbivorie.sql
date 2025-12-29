-- Initialisation du schéma Herbivorie (utile hors orchestrateur)
CREATE SCHEMA IF NOT EXISTS "Herbivorie";
SET search_path TO "Herbivorie";

--
-- Description des placettes
--
CREATE DOMAIN Arbre_id
 -- Code identifiant uniquement une variété d'arbres.
  TEXT
  CHECK (CHAR_LENGTH (VALUE) BETWEEN 1 AND 20);

COMMENT ON DOMAIN Arbre_id IS 
  'Code identifiant uniquement une variété d''arbres. Chaîne de 1 à 20 caractères.';

CREATE DOMAIN Description
 -- Description textuelle consignée par l'observateur.
 -- Typiquement, une définition, une annotation ou un commentaire associé à une observation.
  TEXT
  CHECK (CHAR_LENGTH (VALUE) BETWEEN 1 AND 60);

COMMENT ON DOMAIN Description IS 
  'Description textuelle consignée par l''observateur. Typiquement, une définition, une annotation ou un commentaire associé à une observation. Limité à 60 caractères.';

CREATE TABLE Arbre
 -- Répertoire des variétés d'arbres.
 -- PRÉDICAT : La variété d'arbres identifiée par "arbre" correspond à la description "description".
(
  arbre       Arbre_id    NOT NULL,
  description Description NOT NULL,
  CONSTRAINT Arbre_cc0 PRIMARY KEY (arbre)
);

COMMENT ON TABLE Arbre IS 
  'Répertoire des variétés d''arbres. PRÉDICAT : La variété d''arbres identifiée par "arbre" correspond à la description "description".';

COMMENT ON COLUMN Arbre.arbre IS 
  'Code identifiant uniquement une variété d''arbres (clé primaire).';

COMMENT ON COLUMN Arbre.description IS 
  'Description textuelle de la variété d''arbres.';

CREATE DOMAIN Peuplement_id
 -- Code identifiant uniquement un peuplement végétal de parcelle.
  TEXT
  CHECK (VALUE SIMILAR TO '[A-Z]{4}');

COMMENT ON DOMAIN Peuplement_id IS 
  'Code identifiant uniquement un peuplement végétal de parcelle. Format : 4 lettres majuscules (ex: FEUI, CONI).';

CREATE TABLE Peuplement
-- Répertoire des types de peuplement végétal d'une parcelle.
-- PRÉDICAT : Le type de peuplement identifié par "peuplement" correspond à la description "description".
-- MODIFICATION Y8 : Renommage de l'attribut "peup" en "peuplement" pour améliorer la lisibilité.
(
  peuplement  Peuplement_id NOT NULL,
  description Description   NOT NULL,
  CONSTRAINT Peuplement_cc0 PRIMARY KEY (peuplement)
);

COMMENT ON TABLE Peuplement IS 
  'Répertoire des types de peuplement végétal d''une parcelle. PRÉDICAT : Le type de peuplement identifié par "peuplement" correspond à la description "description". MODIFICATION Y8 : Renommage de l''attribut "peup" en "peuplement" pour améliorer la lisibilité.';

COMMENT ON COLUMN Peuplement.peuplement IS 
  'Code identifiant uniquement un type de peuplement végétal (clé primaire). Format : 4 lettres majuscules.';

COMMENT ON COLUMN Peuplement.description IS 
  'Description textuelle du type de peuplement.';

CREATE DOMAIN Taux_val
 -- Valeur correspondant à la proportion d'une couverture à un centième près.
  INTEGER
  CHECK (VALUE BETWEEN 0 AND 100);

COMMENT ON DOMAIN Taux_val IS 
  'Valeur correspondant à la proportion d''une couverture à un centième près. Entier entre 0 et 100 (pourcentage).';

CREATE DOMAIN Taux_id
 -- Code identifiant uniquement un intervalle de couverture communément appelé tau.
-- Ces codes sont utilisés notamment lors de la mesure de l'obstruction latérale de la surface au sol.
  TEXT
  CHECK (VALUE SIMILAR TO '[A-Z]{1}');

COMMENT ON DOMAIN Taux_id IS 
  'Code identifiant uniquement un intervalle de couverture communément appelé «taux». Format : 1 lettre majuscule (A-G). Utilisé pour la mesure de l''obstruction latérale de la surface au sol.';

CREATE TABLE Taux_Max
(
  tCat Taux_id  NOT NULL,
  tMax Taux_val NOT NULL,
  CONSTRAINT Taux_Max_cc0 PRIMARY KEY (tCat)
);

COMMENT ON TABLE Taux_Max IS 
  'Table de référence contenant les bornes supérieures (tMax) des intervalles de couverture normalisés.';

COMMENT ON COLUMN Taux_Max.tCat IS 
  'Code du taux (A-E).';

COMMENT ON COLUMN Taux_Max.tMax IS 
  'Borne supérieure de l''intervalle (%).';

CREATE TABLE Taux_Min
(
  tCat Taux_id  NOT NULL,
  tMin Taux_val NOT NULL,
  CONSTRAINT Taux_Min_cc0 PRIMARY KEY (tCat)
);

COMMENT ON TABLE Taux_Min IS 
  'Table de référence contenant les bornes inférieures (tMin) des intervalles de couverture normalisés.';

COMMENT ON COLUMN Taux_Min.tCat IS 
  'Code du taux (A-E).';

COMMENT ON COLUMN Taux_Min.tMin IS 
  'Borne inférieure de l''intervalle (%).';

CREATE VIEW Taux AS
SELECT
  tmin.tCat,
  tmin.tMin,
  tmax.tMax
FROM Taux_Min tmin
JOIN Taux_Max tmax USING (tCat);

COMMENT ON VIEW Taux IS
  'Vue de compatibilité reconstituant la table Taux originale à partir de Taux_Min et Taux_Max.';

-- Fonction de vérification de compacité pour la vue Taux (Y6)
CREATE OR REPLACE FUNCTION Verifier_Compacite_Taux()
RETURNS BOOLEAN
LANGUAGE plpgsql AS
$$
DECLARE
  v_count INTEGER;
  v_min_coverage INTEGER;
  v_max_coverage INTEGER;
BEGIN
  -- Vérifier qu'il n'y a pas de recoupement entre les intervalles
  SELECT COUNT(*)
  INTO v_count
  FROM Taux t1, Taux t2
  WHERE t1.tCat != t2.tCat
    AND NOT (t1.tMax < t2.tMin OR t1.tMin > t2.tMax);
  
  IF v_count > 0 THEN
    RETURN FALSE;
  END IF;
  
  -- Vérifier que l'union des intervalles couvre [0..100]
  SELECT MIN(tMin), MAX(tMax)
  INTO v_min_coverage, v_max_coverage
  FROM Taux;
  
  IF v_min_coverage > 0 OR v_max_coverage < 100 THEN
    RETURN FALSE;
  END IF;
  
  RETURN TRUE;
END;
$$;

--
-- CORRECTION NORMALISATION 5FN
-- Décomposition des tables pour respecter la 5ème Forme Normale (Project-Join Normal Form)
-- Exigence du professeur : toutes les tables doivent être en 5FN
--
-- Initialisation et verrouillage des références TAUX (immuables)
DROP TRIGGER IF EXISTS Taux_Max_lock ON Taux_Max;
DROP TRIGGER IF EXISTS Taux_Min_lock ON Taux_Min;

INSERT INTO Taux_Max (tCat, tMax) VALUES
  ('A', 20),
  ('B', 40),
  ('C', 60),
  ('D', 80),
  ('E', 100)
ON CONFLICT (tCat) DO NOTHING;

INSERT INTO Taux_Min (tCat, tMin) VALUES
  ('A', 0),
  ('B', 21),
  ('C', 41),
  ('D', 61),
  ('E', 81)
ON CONFLICT (tCat) DO NOTHING;

CREATE OR REPLACE FUNCTION Interdire_Modification_Taux()
RETURNS trigger
LANGUAGE plpgsql AS
$$
BEGIN
  RAISE EXCEPTION 'La référence TAUX (%) est immuable. Utiliser la documentation pour proposer une évolution.', TG_TABLE_NAME;
END;
$$;

COMMENT ON FUNCTION Interdire_Modification_Taux() IS
  'Déclencheur partagé interdisant toute modification (INSERT/UPDATE/DELETE) sur les tables de référence TAUX.';

CREATE TRIGGER Taux_Max_lock
BEFORE INSERT OR UPDATE OR DELETE ON Taux_Max
FOR EACH STATEMENT
EXECUTE FUNCTION Interdire_Modification_Taux();

CREATE TRIGGER Taux_Min_lock
BEFORE INSERT OR UPDATE OR DELETE ON Taux_Min
FOR EACH STATEMENT
EXECUTE FUNCTION Interdire_Modification_Taux();

-- Fonction de vérification de compacité adaptée pour les tables décomposées
CREATE OR REPLACE FUNCTION Verifier_Compacite_Taux_5NF()
RETURNS BOOLEAN
LANGUAGE plpgsql AS
$$
DECLARE
  v_count INTEGER;
  v_min_coverage INTEGER;
  v_max_coverage INTEGER;
BEGIN
  -- Vérifier qu'il n'y a pas de recoupement entre les intervalles
  SELECT COUNT(*)
  INTO v_count
  FROM Taux_Min tmin1, Taux_Min tmin2, Taux_Max tmax1, Taux_Max tmax2
  WHERE tmin1.tCat != tmin2.tCat
    AND tmin1.tCat = tmax1.tCat
    AND tmin2.tCat = tmax2.tCat
    AND NOT (tmax1.tMax < tmin2.tMin OR tmin1.tMin > tmax2.tMax);
  
  IF v_count > 0 THEN
    RETURN FALSE;
  END IF;
  
  -- Vérifier que l'union des intervalles couvre [0..100]
  SELECT MIN(tMin), MAX(tMax)
  INTO v_min_coverage, v_max_coverage
  FROM Taux_Min tmin, Taux_Max tmax
  WHERE tmin.tCat = tmax.tCat;
  
  IF v_min_coverage > 0 OR v_max_coverage < 100 THEN
    RETURN FALSE;
  END IF;
  
  RETURN TRUE;
END;
$$;

CREATE DOMAIN Placette_id
 -- Code identifiant uniquement une placette.
  TEXT
  CHECK (VALUE SIMILAR TO '[A-Z][0-9]');

COMMENT ON DOMAIN Placette_id IS 
  'Code identifiant uniquement une placette. Format : 1 lettre majuscule suivie d''1 chiffre (ex: A1, B2).';

CREATE DOMAIN Site_id
 -- Code identifiant uniquement un site d'observation.
  TEXT
  CHECK (VALUE SIMILAR TO '[A-Z0-9_]{2,15}');

COMMENT ON DOMAIN Site_id IS
  'Code identifiant un site d''observation (2 à 15 caractères alphanumériques/underscore). Utilisé pour regrouper plusieurs zones.';

CREATE DOMAIN Zone_id
 -- Code identifiant uniquement une zone au sein d'un site.
  TEXT
  CHECK (VALUE SIMILAR TO '[A-Z0-9_]{2,15}');

COMMENT ON DOMAIN Zone_id IS
  'Code identifiant une zone d''observation relative à un site (2 à 15 caractères alphanumériques/underscore).';

CREATE DOMAIN Date_eco
 -- Date d'une observation écologique.
  DATE
  CHECK (VALUE >= '1582-12-20');

COMMENT ON DOMAIN Date_eco IS 
  'Date d''une observation écologique. Doit être postérieure au 20 décembre 1582 (adoption du calendrier grégorien en France et Nouvelle-France).';

CREATE TABLE Site
-- Répertoire des sites d'observation terrain.
(
  site        Site_id     NOT NULL,
  nom         TEXT        NOT NULL,
  description TEXT,
  latitude    DECIMAL(9,6),
  longitude   DECIMAL(9,6),
  CONSTRAINT Site_cc0 PRIMARY KEY (site)
);

COMMENT ON TABLE Site IS
  'Répertoire des sites d''observation. Un site regroupe un ensemble de zones géographiques pouvant partager des placettes.';

COMMENT ON COLUMN Site.site IS
  'Identifiant unique du site (clé primaire).';

COMMENT ON COLUMN Site.nom IS
  'Nom court du site (utile pour les rapports et sélections).';

COMMENT ON COLUMN Site.description IS
  'Description optionnelle du site (localisation, accès, etc.).';

COMMENT ON COLUMN Site.latitude IS
  'Latitude approximative du site (degrés décimaux).';

COMMENT ON COLUMN Site.longitude IS
  'Longitude approximative du site (degrés décimaux).';

CREATE TABLE Zone
-- Répertoire des zones au sein d'un site.
(
  site        Site_id     NOT NULL,
  zone        Zone_id     NOT NULL,
  nom         TEXT        NOT NULL,
  description TEXT,
  CONSTRAINT Zone_cc0 PRIMARY KEY (site, zone),
  CONSTRAINT Zone_cr0 FOREIGN KEY (site) REFERENCES Site (site)
);

COMMENT ON TABLE Zone IS
  'Zones d''observation appartenant à un site. Permet de structurer la hiérarchie site.zone.placette.parcelle.';

COMMENT ON COLUMN Zone.site IS
  'Identifiant du site auquel est rattachée la zone (clé étrangère vers Site).';

COMMENT ON COLUMN Zone.zone IS
  'Identifiant de la zone (clé primaire relative au site).';

COMMENT ON COLUMN Zone.nom IS
  'Nom descriptif de la zone (versant nord, transect 01, etc.).';

COMMENT ON COLUMN Zone.description IS
  'Notes optionnelles sur la zone (relief, conditions particulières).';

-- Tables Placette décomposées pour respecter la 5FN
CREATE TABLE Placette_Base
-- Informations de base de la placette
(
  site       Site_id       NOT NULL,
  zone       Zone_id       NOT NULL,
  plac       Placette_id   NOT NULL,
  peuplement Peuplement_id NOT NULL,
  date       Date_eco      NOT NULL,
  CONSTRAINT Placette_Base_cc0 PRIMARY KEY (site, zone, plac),
  CONSTRAINT Placette_Base_cr0 FOREIGN KEY (peuplement) REFERENCES Peuplement (peuplement),
  CONSTRAINT Placette_Base_cr1 FOREIGN KEY (site, zone) REFERENCES Zone (site, zone)
);

COMMENT ON TABLE Placette_Base IS 
  'Informations de base de la placette. Table décomposée pour respecter la 5FN. Contient l''identifiant relatif (site.zone.placette), le type de peuplement et la date de caractérisation.';

COMMENT ON COLUMN Placette_Base.site IS 
  'Identifiant du site auquel appartient la placette (clé primaire relative).';

COMMENT ON COLUMN Placette_Base.zone IS 
  'Identifiant de la zone (relative au site) dans laquelle est située la placette.';

COMMENT ON COLUMN Placette_Base.plac IS 
  'Code identifiant la placette à l''intérieur d''une zone (clé primaire relative). Format : 1 lettre majuscule + 1 chiffre.';

COMMENT ON COLUMN Placette_Base.peuplement IS 
  'Type de peuplement végétal de la placette (clé étrangère vers Peuplement).';

COMMENT ON COLUMN Placette_Base.date IS 
  'Date de caractérisation de la placette.';

CREATE TABLE Placette_Obstructions
-- Obstructions latérales de la placette
(
  site   Site_id     NOT NULL,
  zone   Zone_id     NOT NULL,
  plac   Placette_id NOT NULL,
  obs_F1 Taux_id     NOT NULL,
  obs_F2 Taux_id     NOT NULL,
  obs_C1 Taux_id     NOT NULL,
  obs_C2 Taux_id     NOT NULL,
  obs_T1 Taux_id     NOT NULL,
  obs_T2 Taux_id     NOT NULL,
  CONSTRAINT Placette_Obstructions_cc0 PRIMARY KEY (site, zone, plac),
  CONSTRAINT Placette_Obstructions_cr0 FOREIGN KEY (site, zone, plac) REFERENCES Placette_Base (site, zone, plac),
  CONSTRAINT Placette_Obstructions_cr1 FOREIGN KEY (obs_F1) REFERENCES Taux_Min (tCat),
  CONSTRAINT Placette_Obstructions_cr2 FOREIGN KEY (obs_F2) REFERENCES Taux_Min (tCat),
  CONSTRAINT Placette_Obstructions_cr3 FOREIGN KEY (obs_C1) REFERENCES Taux_Min (tCat),
  CONSTRAINT Placette_Obstructions_cr4 FOREIGN KEY (obs_C2) REFERENCES Taux_Min (tCat),
  CONSTRAINT Placette_Obstructions_cr5 FOREIGN KEY (obs_T1) REFERENCES Taux_Min (tCat),
  CONSTRAINT Placette_Obstructions_cr6 FOREIGN KEY (obs_T2) REFERENCES Taux_Min (tCat)
);

COMMENT ON TABLE Placette_Obstructions IS 
  'Obstructions latérales de la placette. Table décomposée pour respecter la 5FN. Mesure l''obstruction sur 10 m à des hauteurs de 1 m et 2 m (hiérarchie site.zone.placette).';

COMMENT ON COLUMN Placette_Obstructions.site IS 
  'Site auquel appartient la placette (clé primaire relative).';

COMMENT ON COLUMN Placette_Obstructions.zone IS 
  'Zone relative au site (clé primaire relative).';

COMMENT ON COLUMN Placette_Obstructions.plac IS 
  'Code de la placette (clé primaire relative) partagé avec Placette_Base.';

COMMENT ON COLUMN Placette_Obstructions.obs_F1 IS 
  'Obstruction latérale feuillue à 1 mètre de hauteur (clé étrangère vers Taux_Min).';

COMMENT ON COLUMN Placette_Obstructions.obs_F2 IS 
  'Obstruction latérale feuillue à 2 mètres de hauteur (clé étrangère vers Taux_Min).';

COMMENT ON COLUMN Placette_Obstructions.obs_C1 IS 
  'Obstruction latérale coniférienne à 1 mètre de hauteur (clé étrangère vers Taux_Min).';

COMMENT ON COLUMN Placette_Obstructions.obs_C2 IS 
  'Obstruction latérale coniférienne à 2 mètres de hauteur (clé étrangère vers Taux_Min).';

COMMENT ON COLUMN Placette_Obstructions.obs_T1 IS 
  'Obstruction latérale totale à 1 mètre de hauteur (clé étrangère vers Taux_Min).';

COMMENT ON COLUMN Placette_Obstructions.obs_T2 IS 
  'Obstruction latérale totale à 2 mètres de hauteur (clé étrangère vers Taux_Min).';

CREATE TABLE Placette_Couverture
-- Couverture au sol de la placette
(
  site      Site_id     NOT NULL,
  zone      Zone_id     NOT NULL,
  plac      Placette_id NOT NULL,
  graminees Taux_id     NOT NULL,
  mousses   Taux_id     NOT NULL,
  fougeres  Taux_id     NOT NULL,
  CONSTRAINT Placette_Couverture_cc0 PRIMARY KEY (site, zone, plac),
  CONSTRAINT Placette_Couverture_cr0 FOREIGN KEY (site, zone, plac) REFERENCES Placette_Base (site, zone, plac),
  CONSTRAINT Placette_Couverture_cr1 FOREIGN KEY (graminees) REFERENCES Taux_Min (tCat),
  CONSTRAINT Placette_Couverture_cr2 FOREIGN KEY (mousses) REFERENCES Taux_Min (tCat),
  CONSTRAINT Placette_Couverture_cr3 FOREIGN KEY (fougeres) REFERENCES Taux_Min (tCat)
);

COMMENT ON TABLE Placette_Couverture IS 
  'Couverture au sol de la placette. Table décomposée pour respecter la 5FN. Mesure la proportion de graminées, mousses et fougères (selon site et zone).';

COMMENT ON COLUMN Placette_Couverture.site IS 
  'Site de la placette (clé primaire relative).';

COMMENT ON COLUMN Placette_Couverture.zone IS 
  'Zone à l''intérieur du site (clé primaire relative).';

COMMENT ON COLUMN Placette_Couverture.plac IS 
  'Code de la placette (clé primaire relative).';

COMMENT ON COLUMN Placette_Couverture.graminees IS 
  'Taux de couverture des graminées au sol (clé étrangère vers Taux_Min).';

COMMENT ON COLUMN Placette_Couverture.mousses IS 
  'Taux de couverture des mousses au sol (clé étrangère vers Taux_Min).';

COMMENT ON COLUMN Placette_Couverture.fougeres IS 
  'Taux de couverture des fougères au sol (clé étrangère vers Taux_Min).';

CREATE TABLE Placette_Arbres
-- Arbres dominants de la placette
(
  site   Site_id     NOT NULL,
  zone   Zone_id     NOT NULL,
  plac   Placette_id NOT NULL,
  arb_P1 Arbre_id    NOT NULL,
  arb_P2 Arbre_id    NOT NULL,
  arb_P3 Arbre_id    NOT NULL,
  CONSTRAINT Placette_Arbres_cc0 PRIMARY KEY (site, zone, plac),
  CONSTRAINT Placette_Arbres_cr0 FOREIGN KEY (site, zone, plac) REFERENCES Placette_Base (site, zone, plac),
  CONSTRAINT Placette_Arbres_cr1 FOREIGN KEY (arb_P1) REFERENCES Arbre (arbre),
  CONSTRAINT Placette_Arbres_cr2 FOREIGN KEY (arb_P2) REFERENCES Arbre (arbre),
  CONSTRAINT Placette_Arbres_cr3 FOREIGN KEY (arb_P3) REFERENCES Arbre (arbre)
);

COMMENT ON TABLE Placette_Arbres IS 
  'Arbres dominants de la placette. Table décomposée pour respecter la 5FN. Identifie les 3 variétés d''arbres dominantes pour chaque site.zone.placette.';

COMMENT ON COLUMN Placette_Arbres.site IS 
  'Site de la placette (clé primaire relative).';

COMMENT ON COLUMN Placette_Arbres.zone IS 
  'Zone du site (clé primaire relative).';

COMMENT ON COLUMN Placette_Arbres.plac IS 
  'Code de la placette (clé primaire relative).';

COMMENT ON COLUMN Placette_Arbres.arb_P1 IS 
  'Arbre dominant de rang 1 (position 1, clé étrangère vers Arbre).';

COMMENT ON COLUMN Placette_Arbres.arb_P2 IS 
  'Arbre dominant de rang 2 (position 2, clé étrangère vers Arbre).';

COMMENT ON COLUMN Placette_Arbres.arb_P3 IS 
  'Arbre dominant de rang 3 (position 3, clé étrangère vers Arbre).';

-- Vue Placette pour maintenir la compatibilité (5FN)
CREATE VIEW Placette AS
SELECT 
  pb.site,
  pb.zone,
  pb.plac,
  pb.peuplement,
  po.obs_F1,
  po.obs_F2,
  po.obs_C1,
  po.obs_C2,
  po.obs_T1,
  po.obs_T2,
  pc.graminees,
  pc.mousses,
  pc.fougeres,
  pa.arb_P1,
  pa.arb_P2,
  pa.arb_P3,
  pb.date
FROM Placette_Base pb
  LEFT JOIN Placette_Obstructions po 
    ON pb.site = po.site AND pb.zone = po.zone AND pb.plac = po.plac
  LEFT JOIN Placette_Couverture pc 
    ON pb.site = pc.site AND pb.zone = pc.zone AND pb.plac = pc.plac
  LEFT JOIN Placette_Arbres pa 
    ON pb.site = pa.site AND pb.zone = pa.zone AND pb.plac = pa.plac;

COMMENT ON VIEW Placette IS 
  'Vue de compatibilité reconstituant la table Placette originale à partir de Placette_Base, Placette_Obstructions, Placette_Couverture et Placette_Arbres (normalisation 5FN) tout en exposant la hiérarchie Site/Zone. Utilise LEFT JOIN pour gérer les informations optionnelles.';

--
-- Description des plants recensés dans les placettes
--
CREATE DOMAIN Plant_id
 -- Code identifiant uniquement un plant de trille.
  TEXT
  CHECK (VALUE SIMILAR TO 'MM[A-C][0-9]{4}');

COMMENT ON DOMAIN Plant_id IS 
  'Code identifiant uniquement un plant de trille. Format : MM suivi d''une lettre (A-C) et de 4 chiffres (ex: MMA0001, MMB1234).';

CREATE DOMAIN Parcelle
 -- La parcelle est une subdivision de la placette.
  INTEGER
  CHECK (VALUE BETWEEN 0 AND 99);

COMMENT ON DOMAIN Parcelle IS 
  'La parcelle est une subdivision de la placette permettant de faciliter le repérage des plants. Entier entre 0 et 99.';

CREATE TABLE Plant
 -- Répertoire des plants de trille (identité).
 -- PRÉDICAT : Le plant "id" a été identifié pour la première fois en date du
 --   "date_identification". À cette occasion, l'observateur a consigné le
 --   commentaire "note".
(
  id                 Plant_id  NOT NULL, -- identifiant unique de chaque trille
  date_identification Date_eco NOT NULL, -- date d'identification initiale
  note               TEXT      NOT NULL, -- note d'identité
  CONSTRAINT Plant_cc0 PRIMARY KEY (id)
);

COMMENT ON TABLE Plant IS 
  'Répertoire des plants de trille (identité). L''emplacement courant est géré dans la table Localisation.';

COMMENT ON COLUMN Plant.id IS 
  'Identifiant unique de chaque plant de trille (clé primaire). Format : MM[A-C][0-9]{4}.';

COMMENT ON COLUMN Plant.date_identification IS 
  'Date d''identification initiale du plant (première observation).';

COMMENT ON COLUMN Plant.note IS 
  'Note d''identité du plant (description générale).';

CREATE TABLE Localisation
 -- Historique des emplacements des plants.
 -- PRÉDICAT : Le plant "plant_id" a été localisé dans la parcelle "parcelle"
 --   de la placette "placette" (site/zone) du "date_debut" au "date_fin".
(
  plant_id   Plant_id    NOT NULL,
  site       Site_id     NOT NULL,
  zone       Zone_id     NOT NULL,
  placette   Placette_id NOT NULL,
  parcelle   Parcelle    NOT NULL,
  date_debut Date_eco    NOT NULL,
  date_fin   Date_eco,
  note       TEXT,
  CONSTRAINT Localisation_cc0 PRIMARY KEY (plant_id, date_debut),
  CONSTRAINT Localisation_cr0 FOREIGN KEY (plant_id) REFERENCES Plant (id) ON DELETE CASCADE,
  CONSTRAINT Localisation_cr1 FOREIGN KEY (site, zone, placette) REFERENCES Placette_Base (site, zone, plac),
  CONSTRAINT Localisation_coh CHECK (date_fin IS NULL OR date_fin > date_debut)
);

COMMENT ON TABLE Localisation IS 
  'Historique des emplacements relatifs des plants (site.zone.placette.parcelle). Un enregistrement par période [date_debut, date_fin).';

COMMENT ON COLUMN Localisation.plant_id IS 
  'Identifiant du plant concerné (clé étrangère vers Plant).';

COMMENT ON COLUMN Localisation.site IS 
  'Site dans lequel est localisée la placette pour cette période.';

COMMENT ON COLUMN Localisation.zone IS 
  'Zone (relative au site) dans laquelle est située la placette.';

COMMENT ON COLUMN Localisation.placette IS 
  'Placette dans laquelle est localisé le plant pour la période considérée.';

COMMENT ON COLUMN Localisation.parcelle IS 
  'Parcelle (0-99) dans laquelle se trouve le plant.';

COMMENT ON COLUMN Localisation.date_debut IS 
  'Début de validité de l''emplacement.';

COMMENT ON COLUMN Localisation.date_fin IS 
  'Fin de validité de l''emplacement (NULL = localisation courante).';

COMMENT ON COLUMN Localisation.note IS 
  'Note spécifique à la localisation (optionnelle).';

CREATE OR REPLACE VIEW Plant_Localisation_Actuelle AS
SELECT
  p.id,
  p.date_identification,
  p.note AS note_identite,
  l.site,
  l.zone,
  l.placette,
  l.parcelle,
  l.date_debut AS date_localisation,
  l.note AS note_localisation
FROM Plant p
LEFT JOIN Localisation l
  ON p.id = l.plant_id
 AND l.date_fin IS NULL;

COMMENT ON VIEW Plant_Localisation_Actuelle IS 
  'Vue pratique donnant l''identité des plants et leur localisation courante (date_fin IS NULL).';

CREATE DOMAIN Dim_mm
 -- Dimension d'une feuille de trille exprimée en millimètre.
  INTEGER
  CHECK (VALUE BETWEEN 1 AND 999);

COMMENT ON DOMAIN Dim_mm IS 
  'Dimension d''une feuille de trille exprimée en millimètre. Entier entre 1 et 999 mm.';

CREATE TABLE ObsDimension
 -- Répertoire des observations de dimension de plants de trille.
 -- PRÉDICAT : Il a été observé en date du "date" que le plan "id" possédait une feuille
 --   de dimension "longueur" par "largeur".
 --   À cette occasion, l'observateur a consigné le commentaire "note".
(
  id       Plant_id NOT NULL, -- identifiant unique de chaque trille
  longueur Dim_mm   NOT NULL, -- longueur d'une des feuilles d'un trille, en mm
  largeur  Dim_mm   NOT NULL, -- largeur d'une des feuilles d'un trille, en mm
  date     Date_eco NOT NULL, -- date de l'observation
  note     TEXT     NOT NULL, -- note supplémentaire à propos du trille
  CONSTRAINT ObsDimension_cc0 PRIMARY KEY (id, date),
  CONSTRAINT ObsDimension_cr0 FOREIGN KEY (id) REFERENCES Plant (id)
  -- NOTE : La contrainte temporelle (date >= date du plant) devrait être implémentée via un TRIGGER
  -- car PostgreSQL n'autorise pas les sous-requêtes dans les contraintes CHECK
);

COMMENT ON TABLE ObsDimension IS 
  'Répertoire des observations de dimension de plants de trille. PRÉDICAT : Il a été observé en date du "date" que le plant "id" possédait une feuille de dimension "longueur" par "largeur". À cette occasion, l''observateur a consigné le commentaire "note".';

COMMENT ON COLUMN ObsDimension.id IS 
  'Identifiant unique du plant de trille observé (clé primaire partie 1, clé étrangère vers Plant).';

COMMENT ON COLUMN ObsDimension.longueur IS 
  'Longueur d''une des feuilles du plant, en millimètres (1-999 mm).';

COMMENT ON COLUMN ObsDimension.largeur IS 
  'Largeur d''une des feuilles du plant, en millimètres (1-999 mm).';

COMMENT ON COLUMN ObsDimension.date IS 
  'Date de l''observation de dimension (clé primaire partie 2).';

COMMENT ON COLUMN ObsDimension.note IS 
  'Note supplémentaire à propos de l''observation consignée par l''observateur.';

CREATE TABLE ObsFloraison
 -- Répertoire des observations de floraison de plants de trille.
-- PRÉDICAT : Il a été observé au jour "date" que le plant "id" était porteur d'une fleur ou d'un fruit
--   pour la première fois. À cette occasion, l'observateur a consigné le commentaire "note".
-- MODIFICATION Y7 : Retrait de l'attribut "fleur" et modification de la clé primaire
--   pour ne refléter que la date de la première constatation de floraison/fructification.
(
  id       Plant_id NOT NULL, -- identifiant unique de chaque trille
  date     Date_eco NOT NULL, -- date de la première observation de fleur/fruit
  note     TEXT,              -- note supplémentaire à propos du trille
  CONSTRAINT ObsFloraison_cc0 PRIMARY KEY (id),
  CONSTRAINT ObsFloraison_cr0 FOREIGN KEY (id) REFERENCES Plant (id)
  -- NOTE : La contrainte temporelle (date >= date du plant) devrait être implémentée via un TRIGGER
  -- car PostgreSQL n'autorise pas les sous-requêtes dans les contraintes CHECK
);

COMMENT ON TABLE ObsFloraison IS 
  'Répertoire des observations de floraison de plants de trille. PRÉDICAT : Il a été observé au jour "date" que le plant "id" était porteur d''une fleur ou d''un fruit pour la première fois. MODIFICATION Y7 : Retrait de l''attribut "fleur" et modification de la clé primaire pour ne refléter que la date de la première constatation de floraison/fructification.';

COMMENT ON COLUMN ObsFloraison.id IS 
  'Identifiant unique du plant de trille observé (clé primaire, clé étrangère vers Plant).';

COMMENT ON COLUMN ObsFloraison.date IS 
  'Date de la première observation de fleur ou de fruit sur le plant.';

COMMENT ON COLUMN ObsFloraison.note IS 
  'Note supplémentaire à propos de l''observation de floraison (optionnelle).';

CREATE DOMAIN Etat_id
 -- Code identifiant uniquement un état d'un plant.
 -- NOTE : La définition est identique à celle de Peuplement_id.
 --   C'est une coïncidence, pas une conséquence d'une assertion commune.
 --   Il est donc important de les distinguer en regard de l'évolutivité.
  TEXT
  CHECK (VALUE SIMILAR TO '[A-Z]{1}');

COMMENT ON DOMAIN Etat_id IS 
  'Code identifiant uniquement un état d''un plant. Format : 1 lettre majuscule. Note : La définition est identique à Peuplement_id par coïncidence, pas par assertion commune.';

CREATE TABLE Etat
 -- Répertoire des états d'un plant.
 -- PRÉDICAT : L'état d'un plant identifié par "etat" correspond à la description "description".
(
  etat        Etat_id     NOT NULL,
  description Description NOT NULL,
  CONSTRAINT Etat_cc0 PRIMARY KEY (etat)
);

COMMENT ON TABLE Etat IS 
  'Répertoire des états d''un plant. PRÉDICAT : L''état d''un plant identifié par "etat" correspond à la description "description".';

COMMENT ON COLUMN Etat.etat IS 
  'Code identifiant uniquement un état d''un plant (clé primaire). Format : 1 lettre majuscule.';

COMMENT ON COLUMN Etat.description IS 
  'Description textuelle de l''état du plant.';

CREATE TABLE ObsEtat
 -- Répertoire des observations d'état de plants de trille.
 -- PRÉDICAT : Il a été observé au jour "date" que le plant "id" était dans l'état "etat".
 --   À cette occasion, l'observateur a consigné le commentaire "note".
(
  id       Plant_id NOT NULL, -- identifiant unique de chaque trille
  etat     Etat_id  NOT NULL, -- état du plant
  date     Date_eco NOT NULL, -- date de l'observation
  note     TEXT     NOT NULL, -- note supplémentaire à propos du trille
  CONSTRAINT ObsEtat_cc0 PRIMARY KEY (id, date),
  CONSTRAINT ObsEtat_cr0 FOREIGN KEY (id) REFERENCES Plant (id),
  CONSTRAINT ObsEtat_cr1 FOREIGN KEY (etat) REFERENCES Etat (etat)
  -- NOTE : La contrainte temporelle (date >= date du plant) devrait être implémentée via un TRIGGER
  -- car PostgreSQL n'autorise pas les sous-requêtes dans les contraintes CHECK
);

COMMENT ON TABLE ObsEtat IS 
  'Répertoire des observations d''état de plants de trille. PRÉDICAT : Il a été observé au jour "date" que le plant "id" était dans l''état "etat". À cette occasion, l''observateur a consigné le commentaire "note".';

COMMENT ON COLUMN ObsEtat.id IS 
  'Identifiant unique du plant de trille observé (clé primaire partie 1, clé étrangère vers Plant).';

COMMENT ON COLUMN ObsEtat.etat IS 
  'État du plant au moment de l''observation (clé étrangère vers Etat).';

COMMENT ON COLUMN ObsEtat.date IS 
  'Date de l''observation d''état (clé primaire partie 2).';

COMMENT ON COLUMN ObsEtat.note IS 
  'Note supplémentaire à propos de l''observation d''état consignée par l''observateur.';

--
-- ===========================================================================

