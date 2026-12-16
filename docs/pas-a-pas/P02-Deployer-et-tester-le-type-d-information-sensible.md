# P02 — Déployer et tester le type d'information sensible

**Objectif** : Déployer le lab en simulation puis vérifier que « LAB - Code projet sensible » reconnaît les codes projet.

**Tests de recette** : T02, T03  
**Comptes** : Administrateur  
**Documents d'essai** : Compte-rendu-projet-ORION.docx, Note-de-service.docx

## Étapes

1. ./scripts/Deploy-AutoLabeling.ps1 -Auth Existing -OrganizationDomain <domaine> -SharePointSiteUrl <site du lab> (sans -Apply).

    Résultat attendu : Simulation : lignes « À créer » ou « Existant », aucun Échec ; rapport Markdown produit.

    _Capture P02-01 à insérer_

2. Relancer avec -Apply.

    Résultat attendu : Type sensible, trois stratégies POL-ALB-* et leurs règles « Créé » ; rappel des délais en fin d'exécution.

    _Capture P02-02 à insérer_

3. Portail Purview > Classification des données > Classificateurs > Types d'informations sensibles : ouvrir « LAB - Code projet sensible ».

    Résultat attendu : Le type apparaît (jusqu'à une heure après l'import) avec ses deux modèles (confiance 75 et 85).

    _Capture P02-03 à insérer_

4. Bouton Tester : déposer Compte-rendu-projet-ORION.docx.

    Résultat attendu : Correspondance PRJ-ORIO-2027, confiance élevée (le mot « projet » est à proximité).

    _Capture P02-04 à insérer_

5. Tester de nouveau avec Note-de-service.docx.

    Résultat attendu : Aucune correspondance.

    _Capture P02-05 à insérer_

6. ./scripts/Get-AutoLabelInventory.ps1 -Auth Existing -OutputPath ./preuves

    Résultat attendu : Trois stratégies en TestWithoutNotifications, sept règles, type présent.

## Vidéo d'usage

V02 — à enregistrer sur le tenant, durée visée 2 min. Plan :

1. Déploiement en simulation puis -Apply
2. Type personnalisé dans le portail
3. Test avec le compte rendu
4. Test avec la note de service

## Points d'attention

- Pour modifier le type, incrémentez <Version> dans le XML puis relancez avec -UpdateExisting : sans nouvelle version, le service refuse la mise à jour.
- Les stratégies sont en simulation : rien n'est encore étiqueté par le service.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
