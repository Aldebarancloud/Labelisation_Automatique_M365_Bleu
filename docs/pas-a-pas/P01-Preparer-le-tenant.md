# P01 — Préparer le tenant

**Objectif** : Vérifier licences, audit, étiquettes pour SharePoint et OneDrive, site du lab et comptes avant de déployer.

**Tests de recette** : T01  
**Comptes** : Administrateur  
**Documents d'essai** : aucun

## Étapes

1. Vérifier la licence des comptes pilotes et de l'administrateur : Microsoft 365 E5, E5 Compliance ou Information Protection & Governance (centre d'administration, Licences).

    Résultat attendu : Licence présente ; sans elle, les pages et cmdlets d'étiquetage automatique sont absentes.

    _Capture P01-01 à insérer_

2. Créer le site SharePoint du lab (site d'équipe « LabEtiquetage » par exemple) et noter son adresse.

    Résultat attendu : Site créé ; seuls les comptes de test y ont accès.

    _Capture P01-02 à insérer_

3. Vérifier que les étiquettes sont activées pour SharePoint et OneDrive : Connect-SPOService puis (Get-SPOTenant).EnableAIPIntegration, ou la bannière du portail Purview.

    Résultat attendu : Valeur True ; sinon Set-SPOTenant -EnableAIPIntegration $true (réglage du tenant entier, à décider hors du lab).

    _Capture P01-03 à insérer_

4. Lancer ./scripts/Test-AutoLabelTenant.ps1 -Auth Existing -OrganizationDomain <domaine> -SharePointSiteUrl <site du lab>.

    Résultat attendu : Aucune ligne en Échec. « À vérifier » sur les objets que le déploiement créera.

    _Capture P01-04 à insérer_

5. Ajouter les comptes A et B à GRP-LBL-Pilote (s'il existe déjà, par le lab manuel) ; garder un compte hors pilote H.

    Résultat attendu : Membres visibles dans le contrôle (ligne Groupe).

## Vidéo d'usage

V01 — à enregistrer sur le tenant, durée visée 2 min. Plan :

1. Licences des comptes de test
2. Site SharePoint du lab
3. Contrôle EnableAIPIntegration
4. Sortie de Test-AutoLabelTenant.ps1

## Points d'attention

- La simulation exige le journal d'audit unifié : s'il vient d'être activé, attendre quelques heures.
- Si le lab manuel est déjà déployé, ses étiquettes et son groupe sont réutilisés tels quels.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
