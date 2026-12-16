# P10 — Passer en application, suivre et revenir en arrière

**Objectif** : Activer les stratégies après examen de la simulation, suivre l'étiquetage, puis désactiver ou retirer le lab.

**Tests de recette** : T16, T21, T22  
**Comptes** : Administrateur  
**Documents d'essai** : aucun

## Étapes

1. ./scripts/Set-AutoLabelMode.ps1 -Mode Enable -Auth Existing (sans -Apply), puis avec -Apply.

    Résultat attendu : Simulation : « À activer » ; application : « Activé » pour les trois stratégies.

    _Capture P10-01 à insérer_

2. Portail Purview > Explorateur d'activités, activité « Étiquette de sensibilité appliquée », filtrer sur les comptes pilotes.

    Résultat attendu : Événements de fichiers et de courriels étiquetés automatiquement (60 à 90 minutes de délai).

    _Capture P10-02 à insérer_

3. Pour arrêter : ./scripts/Set-AutoLabelMode.ps1 -Mode Disable -Auth Existing -Apply.

    Résultat attendu : Stratégies désactivées ; les étiquettes posées restent.

    _Capture P10-03 à insérer_

4. Fin de lab : ./scripts/Remove-AutoLabeling.ps1 -Auth Existing -Apply (ajouter -IncludeLabels seulement si le lab manuel n'utilise plus les étiquettes).

    Résultat attendu : Règles, stratégies et type personnalisé supprimés ; relancer si une suppression attend la fin d'une autre.

    _Capture P10-04 à insérer_

## Vidéo d'usage

V10 — à enregistrer sur le tenant, durée visée 1 min 30. Plan :

1. Passage en application
2. Explorateur d'activités
3. Désactivation
4. Retrait

## Points d'attention

- Passer en application est un changement réel pour le groupe pilote : faites-le après lecture de la simulation, jamais d'office.
- Les contenus étiquetés gardent leur étiquette et leur chiffrement après le retrait du lab.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
