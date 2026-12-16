# P08 — OneDrive et SharePoint : fichiers au repos

**Objectif** : Vérifier l'étiquetage des fichiers déjà enregistrés, la priorité entre stratégies et le respect des étiquettes manuelles.

**Tests de recette** : T18, T19, T20  
**Comptes** : Compte pilote A  
**Documents d'essai** : tous les documents de tests/documents

## Étapes

1. Avant l'application : étiqueter à la main une copie de Fiche-client.docx en C1 - Interne et la déposer dans OneDrive.

    Résultat attendu : Fichier en C1 dans OneDrive.

    _Capture P08-01 à insérer_

2. Après l'application (prévoir plusieurs heures) : bibliothèque OneDrive du compte A, afficher la colonne Sensibilité.

    Résultat attendu : Étiquettes conformes à la matrice de 06-recette.md ; la note de service reste sans étiquette.

    _Capture P08-02 à insérer_

3. Ouvrir les propriétés d'Export-RH.xlsx.

    Résultat attendu : C3 - Très confidentiel : la stratégie la plus sensible l'emporte sur la C2.

    _Capture P08-03 à insérer_

4. Ouvrir la copie étiquetée à la main.

    Résultat attendu : Elle reste en C1 - Interne.

    _Capture P08-04 à insérer_

5. Même contrôle dans le site SharePoint du lab.

    Résultat attendu : Mêmes résultats ; aucun autre site concerné.

    _Capture P08-05 à insérer_

6. Ouvrir Fiche-client.docx étiquetée par le service.

    Résultat attendu : Étiquette et chiffrement présents (profil complet) ; pas d'en-tête ajouté par le service.

    _Capture P08-06 à insérer_

## Vidéo d'usage

V08 — à enregistrer sur le tenant, durée visée 2 min. Plan :

1. Colonne Sensibilité OneDrive
2. Export-RH en C3
3. Étiquette manuelle conservée
4. Site SharePoint du lab

## Points d'attention

- Un fichier ouvert ou extrait au moment de l'analyse n'est pas étiqueté : il le sera à un passage suivant.
- Les PDF ne sont traités que si leur prise en charge est activée pour le tenant.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
