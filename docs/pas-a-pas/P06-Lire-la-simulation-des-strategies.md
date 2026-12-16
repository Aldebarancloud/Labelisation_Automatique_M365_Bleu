# P06 — Lire la simulation des stratégies

**Objectif** : Suivre la simulation des quatre stratégies POL-ALB-* et lire les éléments qu'elles étiquetteraient.

**Tests de recette** : T14, T15  
**Comptes** : Administrateur, Compte A, Compte C, Compte H  
**Documents d'essai** : tous les documents de tests/documents

## Étapes

1. Compte A : déposer les documents d'essai dans son OneDrive et dans le site du lab ; comptes C et H : déposer Strategie-projet-Pegase.docx dans leur OneDrive.

    Résultat attendu : Fichiers déposés, fermés au moment de l'analyse.

    _Capture P06-01 à insérer_

2. Si les fichiers ont été déposés après le déploiement : ./scripts/Set-AutoLabelMode.ps1 -Mode Simulation -Apply (connexion interactive).

    Résultat attendu : Simulation relancée pour les quatre stratégies.

    _Capture P06-02 à insérer_

3. Portail Purview > Protection des informations > Stratégies > Stratégies d'étiquetage automatique.

    Résultat attendu : Quatre stratégies en simulation, « en cours » puis terminées (jusqu'à 12 heures).

    _Capture P06-03 à insérer_

4. Ouvrir chaque stratégie > Éléments à examiner.

    Résultat attendu : C3-Pegase : la stratégie Pégase ; C3-Saturne : comité Saturne et Export-RH ; C2-Delta : compte rendu Delta, fiche client, dossier salarié, Export-RH (et relevé PDF si activé) ; C1-Doliprane : note Doliprane. Aucun fichier de C ni de H.

    _Capture P06-04 à insérer_

5. Exporter les résultats (avant toute modification de stratégie).

    Résultat attendu : Fichier CSV conservé dans preuves/.

## Vidéo d'usage

V06 — à enregistrer sur le tenant, durée visée 2 min. Plan :

1. Liste des stratégies en simulation
2. Éléments à examiner par niveau
3. Absence des comptes C et H
4. Export

## Points d'attention

- Voir le contenu d'un élément exige le rôle Data Classification Content Viewer, que l'administrateur général n'a pas par défaut.
- Toute modification d'une stratégie impose de relancer la simulation.
- La simulation présente une stratégie à la fois : Export-RH apparaît en C2 et en C3 ; en application, la plus sensible l'emporte.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
