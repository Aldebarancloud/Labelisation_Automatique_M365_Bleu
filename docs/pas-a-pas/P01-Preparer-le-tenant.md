# P01 — Préparer le tenant

**Objectif** : Vérifier licences, audit, étiquettes pour SharePoint et OneDrive, site du lab et comptes des deux segments avant de déployer.

**Tests de recette** : T01  
**Comptes** : Administrateur  
**Documents d'essai** : aucun

## Étapes

1. Vérifier la licence des comptes A et B (segment automatique) et de l'administrateur : Microsoft 365 E5, E5 Compliance ou Information Protection & Governance.

    Résultat attendu : Licence présente ; sans elle, les pages et cmdlets d'étiquetage automatique sont absentes.

    _Capture P01-01 à insérer_

2. Créer le site SharePoint du lab automatique (par exemple « LabEtiquetageAuto »), distinct de celui du lab manuel, et noter son adresse.

    Résultat attendu : Site créé ; seuls A et B y ont accès.

    _Capture P01-02 à insérer_

3. Vérifier que les étiquettes sont activées pour SharePoint et OneDrive : Connect-SPOService puis (Get-SPOTenant).EnableAIPIntegration.

    Résultat attendu : Valeur True ; sinon Set-SPOTenant -EnableAIPIntegration $true (réglage du tenant entier, à décider hors du lab).

    _Capture P01-03 à insérer_

4. Lancer ./scripts/Test-AutoLabelTenant.ps1 -Auth Existing -OrganizationDomain <domaine> -SharePointSiteUrl <site du lab>.

    Résultat attendu : Aucune ligne en Échec. « À vérifier » sur les objets que le déploiement créera.

    _Capture P01-04 à insérer_

5. Après le déploiement (P02) : ajouter A et B à GRP-ALB-Pilote ; garder C dans GRP-LBL-Pilote (lab manuel) et H hors des deux groupes ; relancer le contrôle.

    Résultat attendu : Ligne Segment à OK : groupes distincts, aucun compte commun.

## Vidéo d'usage

V01 — à enregistrer sur le tenant, durée visée 2 min. Plan :

1. Licences des comptes de test
2. Site SharePoint du lab automatique
3. Contrôle EnableAIPIntegration
4. Sortie de Test-AutoLabelTenant.ps1, ligne Segment

## Points d'attention

- Un compte dans les deux groupes cumule les deux stratégies de publication : la comparaison n'a plus de sens. Le contrôle Segment le signale en échec.
- La simulation exige le journal d'audit unifié : s'il vient d'être activé, attendre quelques heures.

---
[Sommaire des pas-à-pas](README.md) · [Dossier du lab](../lab/README.md)
