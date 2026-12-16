# P07 — Exchange : courriels étiquetés automatiquement

**Objectif** : Vérifier l'étiquetage des courriels envoyés par le groupe pilote, en simulation puis en application.

**Tests de recette** : T12, T17  
**Comptes** : Compte pilote A, Compte pilote B, Compte hors pilote  
**Documents d'essai** : Courriels.md (M1 à M5), Export-RH.xlsx

## Étapes

1. Pendant la simulation : envoyer M1 à M5 depuis Outlook.

    Résultat attendu : Envoi normal (en simulation, rien n'est modifié).

    _Capture P07-01 à insérer_

2. Après la simulation : Éléments à examiner de POL-ALB-C2-DonneesPerso et POL-ALB-C3-Messagerie.

    Résultat attendu : M1 dans la C2 ; M2 et M3 dans la C3 (M3 aussi dans la C2) ; ni M4 ni M5.

    _Capture P07-02 à insérer_

3. Après le passage en application (P10) : renvoyer M1, ouvrir le message reçu par B.

    Résultat attendu : M1 porte C2 - Confidentiel > Tous les collaborateurs (repli : Marquage uniquement) ; en-tête C2 sur le message.

    _Capture P07-03 à insérer_

4. Renvoyer M2 ; côté B, ouvrir le message.

    Résultat attendu : C3 > Destinataires spécifiques : Transférer, impression et copie indisponibles (repli : Marquage uniquement).

    _Capture P07-04 à insérer_

5. Renvoyer M5 depuis le compte H.

    Résultat attendu : Aucune étiquette ajoutée : l'expéditeur n'est pas dans le groupe pilote.

    _Capture P07-05 à insérer_

## Vidéo d'usage

V07 — à enregistrer sur le tenant, durée visée 2 min. Plan :

1. Envoi de M1 et M2
2. Résultats de simulation
3. Message reçu en application, C2
4. Message C3 Ne pas transférer

## Points d'attention

- Exchange n'étiquette que les courriels envoyés ou reçus pendant que la stratégie tourne, jamais ceux déjà dans les boîtes.
- Une pièce jointe sensible fait étiqueter le message, pas la pièce jointe.
- Une étiquette choisie à la main par l'expéditeur n'est pas remplacée (option non activée dans le lab).

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
