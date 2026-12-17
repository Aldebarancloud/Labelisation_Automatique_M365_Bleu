# P05 — Projet Pégase et comparaison avec le lab manuel

**Objectif** : Constater le plus haut niveau sur Pégase (C3 Restreint : chiffré pour une liste fermée), qu'un collègue hors de la liste ne peut pas ouvrir, et l'absence de tout étiquetage automatique pour un compte du lab manuel.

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

3. Envoyer le document étiqueté à B (membre de la liste), puis à C (lab manuel, hors liste).

    Résultat attendu : B l'ouvre ; C reçoit le fichier mais ne peut pas l'ouvrir, bien qu'il soit de la même organisation.

    _Capture P05-03 à insérer_

4. Compte C, sur un second poste ou une session privée : ouvrir une copie non étiquetée de Strategie-projet-Pegase.docx et de Compte-rendu-projet-Delta.docx, modifier, enregistrer.

    Résultat attendu : Aucune étiquette automatique ; C doit choisir lui-même ; « Détection automatique » et « Restreint » ne figurent pas dans sa liste.

    _Capture P05-04 à insérer_

5. Mettre les deux fenêtres côte à côte.

    Résultat attendu : Même contenu, deux comportements : le segment automatique protège sans intervention, le lab manuel dépend de l'utilisateur.

    _Capture P05-05 à insérer_

## Vidéo d'usage

V05 — à enregistrer sur le tenant, durée visée 2 min 30. Plan :

1. Pégase : C3 Restreint automatique
2. Impression refusée
3. Fichier envoyé à B (ouvert) et à C (refusé)
4. Même document non étiqueté chez C
5. Comparaison côte à côte

## Points d'attention

- La liste fermée du lab est le groupe GRP-ALB-Pilote ; pour un vrai cercle d'initiés, remplacez-le par un groupe dédié dans config/labels/LBL-C3-Restreint.json.
- C3 > Destinataires spécifiques n'est pas utilisée : l'utilisateur y choisit les personnes, et le service ne peut pas l'appliquer aux fichiers de OneDrive et SharePoint.
- En profil marquage-seul, Pégase reçoit C3 > Détection automatique (pas de chiffrement).
- Un changement de membres du groupe peut mettre un moment à être pris en compte par le chiffrement.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
