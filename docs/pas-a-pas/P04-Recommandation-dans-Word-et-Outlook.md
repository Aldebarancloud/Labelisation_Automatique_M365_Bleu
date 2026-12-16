# P04 — Recommandation dans Word et Outlook

**Objectif** : Constater qu'un contenu à données personnelles ou bancaires déclenche une recommandation C2, que l'utilisateur accepte ou ignore.

**Tests de recette** : T05, T10  
**Comptes** : Compte pilote A  
**Documents d'essai** : Fiche-client.docx, Dossier-salarie.docx, Courriels.md (M6)

## Étapes

1. Compte A, Word (bureau) : ouvrir une copie de Fiche-client.docx et modifier une ligne.

    Résultat attendu : C1 - Interne s'applique par défaut (selon la version d'Office pour un document existant), puis un bandeau recommande C2 - Confidentiel > Marquage uniquement.

    _Capture P04-01 à insérer_

2. Cliquer « Afficher le contenu sensible ».

    Résultat attendu : Le volet Éditeur parcourt l'IBAN et le numéro de carte détectés.

    _Capture P04-02 à insérer_

3. Accepter la recommandation (« Appliquer la sensibilité »).

    Résultat attendu : C2 - Confidentiel > Marquage uniquement appliquée ; en-tête et pied de page C2.

    _Capture P04-03 à insérer_

4. Ouvrir une copie de Dossier-salarie.docx, ignorer la recommandation.

    Résultat attendu : Le document garde son étiquette actuelle (C1 par défaut) ; la recommandation pourra réapparaître à la prochaine modification.

    _Capture P04-04 à insérer_

5. Outlook, nouveau message : coller le numéro de sécurité sociale du modèle M6.

    Résultat attendu : Recommandation C2 avant l'envoi.

    _Capture P04-05 à insérer_

## Vidéo d'usage

V04 — à enregistrer sur le tenant, durée visée 2 min. Plan :

1. Fiche client ouverte, bandeau de recommandation
2. Afficher le contenu sensible
3. Acceptation et marquages
4. Recommandation dans Outlook

## Points d'attention

- Une recommandation n'apparaît pas si le contenu porte déjà une étiquette plus sensible.
- Les numéros des documents sont fictifs, calculés pour passer les contrôles (Luhn, modulo 97) : ne les remplacez pas par des données réelles.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
