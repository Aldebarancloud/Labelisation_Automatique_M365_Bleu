# P04 — Projets Delta, Saturne et données personnelles dans Office

**Objectif** : Constater l'application automatique de C2 et C3 dans Word, Excel, PowerPoint et Outlook, le remplacement de l'étiquette par défaut et le respect d'un choix manuel.

**Tests de recette** : T05, T06, T08, T09, T10  
**Comptes** : Compte A (GRP-ALB-Pilote)  
**Documents d'essai** : Compte-rendu-projet-Delta.docx, Fiche-client.docx, Comite-projet-Saturne.pptx, Export-RH.xlsx, Note-projet-Doliprane.docx, Note-de-service.docx, Courriels.md (M10)

## Étapes

1. Compte A, Word : ouvrir une copie de Compte-rendu-projet-Delta.docx, modifier, enregistrer ; faire de même avec Fiche-client.docx.

    Résultat attendu : C2 - Confidentiel > Détection automatique appliquée, avec une notification ; en-tête et pied de page C2.

    _Capture P04-01 à insérer_

2. Ouvrir des copies de Comite-projet-Saturne.pptx et Export-RH.xlsx, modifier, enregistrer.

    Résultat attendu : C3 - Très confidentiel > Détection automatique dans PowerPoint et Excel ; en-tête et filigrane.

    _Capture P04-02 à insérer_

3. Nouveau document (C1 par défaut) : saisir « Point sur le projet Saturne ».

    Résultat attendu : C1 remplacée par C3 sans action de l'utilisateur.

    _Capture P04-03 à insérer_

4. Nouveau document : choisir soi-même C0 - Public (justification), puis saisir la même phrase.

    Résultat attendu : Aucun changement : une étiquette choisie à la main n'est pas remplacée.

    _Capture P04-04 à insérer_

5. Ouvrir des copies de Note-projet-Doliprane.docx et Note-de-service.docx.

    Résultat attendu : Aucun changement : Doliprane relève de C1 (déjà par défaut) ; « delta » sans contexte ne déclenche rien.

    _Capture P04-05 à insérer_

6. Outlook : nouveau message avec « Point sur le projet Saturne » (M10).

    Résultat attendu : C3 > Détection automatique appliquée avant l'envoi.

    _Capture P04-06 à insérer_

## Vidéo d'usage

V04 — à enregistrer sur le tenant, durée visée 3 min. Plan :

1. Delta en C2
2. Saturne et Export-RH en C3
3. C1 remplacée, choix manuel respecté
4. Doliprane et faux positif
5. Outlook

## Points d'attention

- Avec l'étiquetage obligatoire, Office pourrait demander une étiquette avant que la condition ne se déclenche ; l'étiquette par défaut C1 évite ce conflit.
- Le déclenchement peut demander quelques secondes de saisie ou un enregistrement.
- Les numéros des documents sont fictifs, calculés pour passer les contrôles (Luhn, modulo 97).

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
