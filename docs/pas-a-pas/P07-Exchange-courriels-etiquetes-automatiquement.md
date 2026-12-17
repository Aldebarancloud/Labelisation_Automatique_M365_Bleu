# P07 — Exchange : courriels étiquetés automatiquement

**Objectif** : Vérifier l'étiquetage des courriels du segment automatique, en simulation puis en application, et l'absence d'effet pour le lab manuel.

**Tests de recette** : T13, T17  
**Comptes** : Compte A, Compte B, Compte C, Compte H  
**Documents d'essai** : Courriels.md (M1 à M9), Export-RH.xlsx

## Étapes

1. Pendant la simulation : envoyer M1 à M9 depuis Outlook.

    Résultat attendu : Envoi normal (en simulation, rien n'est modifié).

    _Capture P07-01 à insérer_

2. Après la simulation : Éléments à examiner des quatre stratégies.

    Résultat attendu : M1, M5 : C2-Delta ; M2 : C3-Pegase ; M3, M4 : C3-Saturne ; M6 : C1-Doliprane ; ni M7, ni M8, ni M9 (compte du lab manuel).

    _Capture P07-02 à insérer_

3. Après le passage en application (P10) : renvoyer M1 et ouvrir le message reçu par B.

    Résultat attendu : C2 - Confidentiel > Tous les collaborateurs (repli : Détection automatique) ; en-tête C2.

    _Capture P07-03 à insérer_

4. Renvoyer M2 à B, puis la variante de M2 à C.

    Résultat attendu : B : C3 > Restreint, transfert, impression et copie indisponibles. C : message reçu mais illisible (hors liste). Repli sans chiffrement : Détection automatique.

    _Capture P07-04 à insérer_

5. Renvoyer M9 depuis le compte C.

    Résultat attendu : Aucune étiquette ajoutée : C n'est pas dans le segment automatique.

    _Capture P07-05 à insérer_

## Vidéo d'usage

V07 — à enregistrer sur le tenant, durée visée 2 min. Plan :

1. Envoi de M1, M2, M9
2. Résultats de simulation
3. Message C2 reçu
4. Message Pégase restreint
5. M9 du lab manuel sans étiquette

## Points d'attention

- Exchange n'étiquette que les courriels envoyés ou reçus pendant que la stratégie tourne.
- Une pièce jointe sensible fait étiqueter le message, pas la pièce jointe.
- Une étiquette choisie à la main par l'expéditeur n'est pas remplacée.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
