# P08 — OneDrive et SharePoint : fichiers au repos

**Objectif** : Vérifier l'étiquetage des fichiers enregistrés, la priorité entre stratégies et le respect des étiquettes manuelles.

**Tests de recette** : T18, T19, T20  
**Comptes** : Compte A  
**Documents d'essai** : tous les documents de tests/documents

## Étapes

1. Avant l'application : étiqueter à la main une copie de Compte-rendu-projet-Delta.docx en C1 - Interne et la déposer dans OneDrive.

    Résultat attendu : Fichier en C1 dans OneDrive.

    _Capture P08-01 à insérer_

2. Après l'application (prévoir plusieurs heures) : bibliothèque OneDrive du compte A, afficher la colonne Sensibilité.

    Résultat attendu : Pégase en C3 Restreint, Saturne et Export-RH en C3, Delta et données personnelles en C2, Doliprane en C1 ; note de service sans étiquette.

    _Capture P08-02 à insérer_

3. Ouvrir les propriétés d'Export-RH.xlsx.

    Résultat attendu : C3 : la stratégie la plus sensible l'emporte sur la C2.

    _Capture P08-03 à insérer_

4. Ouvrir la copie étiquetée à la main.

    Résultat attendu : Elle reste en C1 - Interne.

    _Capture P08-04 à insérer_

5. Même contrôle dans le site SharePoint du lab.

    Résultat attendu : Mêmes résultats ; aucun autre site concerné.

    _Capture P08-05 à insérer_

## Vidéo d'usage

V08 — à enregistrer sur le tenant, durée visée 2 min. Plan :

1. Colonne Sensibilité OneDrive
2. Un niveau par projet
3. Export-RH en C3
4. Étiquette manuelle conservée

## Points d'attention

- Un fichier ouvert ou extrait au moment de l'analyse n'est pas étiqueté : il le sera à un passage suivant.
- Le service n'ajoute pas d'en-tête ni de filigrane aux documents ; le chiffrement, lui, s'applique.
- Les PDF ne sont traités que si leur prise en charge est activée pour le tenant.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
