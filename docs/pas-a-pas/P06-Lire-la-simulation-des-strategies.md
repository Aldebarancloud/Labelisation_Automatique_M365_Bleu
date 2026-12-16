# P06 — Lire la simulation des stratégies

**Objectif** : Suivre la simulation des trois stratégies POL-ALB-* et lire les éléments qu'elles étiquetteraient.

**Tests de recette** : T12, T13, T14, T15  
**Comptes** : Administrateur, Compte pilote A, Compte hors pilote  
**Documents d'essai** : tous les documents de tests/documents

## Étapes

1. Compte A : déposer les documents d'essai dans son OneDrive et dans le site du lab ; compte H : déposer Fiche-client.docx dans son OneDrive.

    Résultat attendu : Fichiers déposés ; ils doivent être fermés au moment de l'analyse.

    _Capture P06-01 à insérer_

2. Si les fichiers ont été déposés après le déploiement : ./scripts/Set-AutoLabelMode.ps1 -Mode Simulation -Apply (connexion interactive).

    Résultat attendu : Simulation relancée pour les trois stratégies.

    _Capture P06-02 à insérer_

3. Portail Purview > Protection des informations > Stratégies > Stratégies d'étiquetage automatique.

    Résultat attendu : Trois stratégies dans la section Simulation, « simulation en cours » puis terminée (jusqu'à 12 heures).

    _Capture P06-03 à insérer_

4. Ouvrir POL-ALB-C2-DonneesPerso > Éléments à examiner.

    Résultat attendu : Fiche-client, Dossier-salarie, Export-RH (et Releve-bancaire si les PDF sont activés) ; aucun fichier du compte H.

    _Capture P06-04 à insérer_

5. Ouvrir POL-ALB-C3-Fichiers > Éléments à examiner.

    Résultat attendu : Compte-rendu-projet-ORION, Export-RH, Comite-strategique-ORION.

    _Capture P06-05 à insérer_

6. Exporter les résultats (avant toute modification de stratégie).

    Résultat attendu : Fichier CSV des correspondances conservé dans preuves/.

## Vidéo d'usage

V06 — à enregistrer sur le tenant, durée visée 2 min. Plan :

1. Liste des stratégies en simulation
2. Éléments à examiner de la stratégie C2
3. Éléments à examiner de la stratégie C3
4. Export

## Points d'attention

- Voir le contenu d'un élément exige le rôle Visionneuse de contenu de classification des données (Data Classification Content Viewer), que l'administrateur général n'a pas par défaut.
- Toute modification d'une stratégie impose de relancer la simulation.
- La simulation affiche le résultat d'une stratégie à la fois : Export-RH apparaît dans les deux ; en application, la plus sensible l'emporte.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
