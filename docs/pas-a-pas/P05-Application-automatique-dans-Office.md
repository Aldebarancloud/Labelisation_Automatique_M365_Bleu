# P05 — Application automatique dans Office

**Objectif** : Constater que C3 s'applique seule sur un code projet ou un fichier de masse, qu'elle remplace l'étiquette par défaut mais jamais un choix manuel.

**Tests de recette** : T06, T07, T08, T09  
**Comptes** : Compte pilote A  
**Documents d'essai** : Compte-rendu-projet-ORION.docx, Export-RH.xlsx, Comite-strategique-ORION.pptx

## Étapes

1. Ouvrir une copie de Compte-rendu-projet-ORION.docx, modifier, enregistrer.

    Résultat attendu : C3 - Très confidentiel > Marquage uniquement appliquée automatiquement, avec une notification ; en-tête et filigrane.

    _Capture P05-01 à insérer_

2. Nouveau document (C1 par défaut) : saisir « Point sur le projet PRJ-TEST-0001 ».

    Résultat attendu : C1 est remplacée par C3 sans action de l'utilisateur.

    _Capture P05-02 à insérer_

3. Nouveau document : choisir soi-même C0 - Public (justification), puis saisir le même code projet.

    Résultat attendu : Aucun changement : une étiquette choisie à la main n'est pas remplacée.

    _Capture P05-03 à insérer_

4. Ouvrir des copies de Export-RH.xlsx et Comite-strategique-ORION.pptx, modifier, enregistrer.

    Résultat attendu : C3 appliquée automatiquement dans Excel (12 numéros de sécurité sociale) et PowerPoint (code projet).

    _Capture P05-04 à insérer_

## Vidéo d'usage

V05 — à enregistrer sur le tenant, durée visée 2 min 30. Plan :

1. Compte rendu : C3 automatique
2. Nouveau document : C1 remplacée
3. Choix manuel respecté
4. Excel et PowerPoint

## Points d'attention

- Avec l'étiquetage obligatoire, Office pourrait demander une étiquette avant que la condition ne se déclenche ; l'étiquette par défaut C1 du lab évite ce conflit.
- Le déclenchement peut demander quelques secondes de saisie ou un enregistrement.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
