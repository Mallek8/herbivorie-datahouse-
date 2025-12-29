/*
===============================================================================
Herbivorie - Indexes J3
-------------------------------------------------------------------------------
Objectif :
  - Ajouter les index réellement utiles pour les charges du J3 (IMM + DWH).
  - Tous les index sont protégés par IF NOT EXISTS pour permettre plusieurs
    exécutions du script sans erreurs.
===============================================================================
*/

SET search_path TO "Herbivorie";

------------------------------------------------------------------------------
-- 1. Localisation : accès aux localisations actives
--    Cas couverts : Plant_Localisation_Actuelle, Rechercher_Plants,
--    vue IMM Plants_Actifs, chargement DWH (Plant_Localisation_Actuelle).
------------------------------------------------------------------------------

-- Un seul enregistrement actif par plant + accélération du JOIN
CREATE UNIQUE INDEX IF NOT EXISTS idx_localisation_active_plant
  ON Localisation (plant_id)
  WHERE date_fin IS NULL;

COMMENT ON INDEX idx_localisation_active_plant IS
  'Garantit une localisation active unique par plant et accélère les requêtes Plant_Localisation_Actuelle (IMM, DWH, EMIR).';

-- Recherche par placette/parcelle/date dans Plant_Localisation_Actuelle
CREATE INDEX IF NOT EXISTS idx_localisation_active_placette
  ON Localisation (placette, parcelle, date_debut)
  WHERE date_fin IS NULL;

COMMENT ON INDEX idx_localisation_active_placette IS
  'Optimise les filtres p_placette/p_parcelle/p_date_* de Rechercher_Plants et des vues IMM.';

------------------------------------------------------------------------------
-- 2. ObsEtat : récupération du dernier état par plant
--    Cas couvert : Plants_Par_Etat (DISTINCT ON id ORDER BY date DESC)
------------------------------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_obsetat_id_date_desc
  ON ObsEtat (id ASC, date DESC);

COMMENT ON INDEX idx_obsetat_id_date_desc IS
  'Évite le tri complet sur ObsEtat pour DISTINCT ON (id) ORDER BY date DESC (fonction Plants_Par_Etat).';

------------------------------------------------------------------------------
-- 3. ObsFloraison : filtrage par période
--    Cas couverts : Liste_Plants_Floraison, vues IMM/Liste externe,
--    chargement DWH (jointure sur date).
------------------------------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_obsfloraison_date
  ON ObsFloraison (date);

COMMENT ON INDEX idx_obsfloraison_date IS
  'Accélère les filtres par période sur ObsFloraison (Liste_Plants_Floraison, DWH, IMM Observations_Consolidees).';

------------------------------------------------------------------------------
-- Mise à jour des statistiques pour tirer parti des index
------------------------------------------------------------------------------

ANALYZE Localisation;
ANALYZE ObsEtat;
ANALYZE ObsFloraison;

-- Fin du script

