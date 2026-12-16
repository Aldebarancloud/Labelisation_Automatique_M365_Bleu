# P02 — Déployer et tester les types sensibles des projets

**Objectif** : Déployer le lab en simulation puis vérifier que les types « LAB - Projet Pégase / Saturne / Delta / Doliprane » reconnaissent les noms de code en contexte.

**Tests de recette** : T02, T03  
**Comptes** : Administrateur  
**Documents d'essai** : Strategie-projet-Pegase.docx, Compte-rendu-projet-Delta.docx, Note-de-service.docx

## Étapes

1. ./scripts/Deploy-AutoLabeling.ps1 -Auth Existing -OrganizationDomain <domaine> -SharePointSiteUrl <site du lab> (sans -Apply).

    Résultat attendu : Simulation : groupe GRP-ALB-Pilote et POL-LBL-PiloteAuto « À créer », étiquettes communes « Existant » si le lab manuel est en place, aucun Échec.

    _Capture P02-01 à insérer_

2. Relancer avec -Apply.

    Résultat attendu : Paquet de types, quatre stratégies POL-ALB-* et seize règles « Créé » ; POL-LBL-Pilote du lab manuel n'apparaît pas.

    _Capture P02-02 à insérer_

3. Portail Purview > Classification des données > Types d'informations sensibles : ouvrir « LAB - Projet Pégase ».

    Résultat attendu : Le type apparaît (jusqu'à une heure après l'import) avec ses deux modèles (confiance 75 et 85).

    _Capture P02-03 à insérer_

4. Bouton Tester : déposer Strategie-projet-Pegase.docx.

    Résultat attendu : Correspondance « Pégase », confiance élevée (« projet » à proximité).

    _Capture P02-04 à insérer_

5. Ouvrir « LAB - Projet Delta » > Tester avec Compte-rendu-projet-Delta.docx, puis avec Note-de-service.docx.

    Résultat attendu : Confiance élevée pour le compte rendu ; confiance moyenne seulement pour la note de service, que les règles ignorent.

    _Capture P02-05 à insérer_

6. ./scripts/Get-AutoLabelInventory.ps1 -Auth Existing -OutputPath ./preuves

    Résultat attendu : Quatre stratégies en TestWithoutNotifications, seize règles, quatre types présents.

## Vidéo d'usage

V02 — à enregistrer sur le tenant, durée visée 2 min 30. Plan :

1. Déploiement en simulation puis -Apply
2. Type Pégase dans le portail et test
3. Delta : vrai positif et faux positif écarté
4. Inventaire

## Points d'attention

- Pour modifier un type, incrémentez <Version> dans le XML puis relancez avec -UpdateExisting : sans nouvelle version, le service refuse la mise à jour.
- « Delta » est un mot courant : c'est pour cela que les règles exigent la confiance élevée (nom de code et mot de contexte).

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
