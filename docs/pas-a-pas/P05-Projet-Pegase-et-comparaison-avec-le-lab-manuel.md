# P05 — Projet Pégase et comparaison avec le lab manuel

**Objectif** : Constater le plus haut niveau (C3 Restreint, chiffré) sur Pégase pour le segment automatique, et l'absence de tout étiquetage automatique pour un compte du lab manuel.

**Tests de recette** : T07, T11  
**Comptes** : Compte A (GRP-ALB-Pilote), Compte C (GRP-LBL-Pilote)  
**Documents d'essai** : Strategie-projet-Pegase.docx, Compte-rendu-projet-Delta.docx

## Étapes

1. Compte A : ouvrir une copie de Strategie-projet-Pegase.docx, modifier, enregistrer.

    Résultat attendu : C3 - Très confidentiel > Restreint appliquée automatiquement ; bandeau de restriction d'accès, en-tête et filigrane violets.

    _Capture P05-01 à insérer_

2. Essayer d'imprimer puis de copier un paragraphe.

    Résultat attendu : Impression et copie refusées.

    _Capture P05-02 à insérer_

3. Compte C, sur un second poste ou une session privée : ouvrir les mêmes documents (copies), modifier, enregistrer.

    Résultat attendu : Aucune étiquette automatique ; C doit choisir lui-même ; « Détection automatique » et « Restreint » ne figurent pas dans sa liste.

    _Capture P05-03 à insérer_

4. Mettre les deux fenêtres côte à côte.

    Résultat attendu : Même contenu, deux comportements : le segment automatique protège sans intervention, le lab manuel dépend de l'utilisateur.

    _Capture P05-04 à insérer_

## Vidéo d'usage

V05 — à enregistrer sur le tenant, durée visée 2 min 30. Plan :

1. Pégase : C3 Restreint automatique
2. Impression refusée
3. Même document chez le compte C
4. Comparaison côte à côte

## Points d'attention

- En profil marquage-seul, Pégase reçoit C3 > Détection automatique (pas de chiffrement).
- Le chiffrement accorde les droits au domaine de l'organisation : un compte invité ne peut pas ouvrir le document.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
