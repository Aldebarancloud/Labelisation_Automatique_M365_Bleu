# 02 — Prérequis

## Licences

| Usage | Licence attendue (Microsoft 365 public) |
| --- | --- |
| Étiquettes, étiquetage manuel | Microsoft 365 E3 / Office 365 E3, Business Premium ou supérieure |
| Étiquetage automatique dans Office | Microsoft 365 E5, E5 Compliance, E5 Information Protection & Governance, AIP P2 |
| Stratégies d'étiquetage automatique (service) | voir la ligne « Client and service-side automatic sensitivity labeling » de la description de service Purview |
| Explorateur d'activités, explorateur de contenu | selon le niveau de licence Purview du tenant |

Une licence E3 ou Business Premium ne suffit pas : sans licence adaptée, la page d'étiquetage automatique du portail et les cmdlets `*-AutoSensitivityLabel*` sont absentes, ce que `Test-AutoLabelTenant.ps1` signale en échec. Sur Bleu, faites confirmer la correspondance avec les offres souscrites.

## Rôles

- Étiquettes, stratégies, types sensibles : **Administrateur de la conformité** ou **Administrateur des données de conformité** (Entra ID). Passer une stratégie de la simulation à l'application exige l'un de ces deux rôles.
- Lire le contenu des éléments en simulation : rôle **Data Classification Content Viewer** (groupes de rôles *Content Explorer Content Viewer*, *Information Protection*, *Information Protection Investigators*). L'administrateur général ne l'a pas par défaut.
- Groupe pilote : un rôle Exchange qui permet de créer des groupes (sinon créez-le et mettez `create` à `false`).
- Étiquettes pour SharePoint et OneDrive : **Administrateur SharePoint** ou **Administrateur général**.

## Tenant

| Élément | Pourquoi |
| --- | --- |
| Journal d'audit unifié activé | exigé par la simulation |
| Étiquettes activées pour SharePoint et OneDrive (`EnableAIPIntegration`) | sans elles, OneDrive et SharePoint ne sont pas étiquetés |
| Prise en charge des PDF (facultatif) | sinon `Releve-bancaire.pdf` est ignoré par le service |
| Site SharePoint du lab automatique, distinct de celui du lab manuel, indexé | portée SharePoint des stratégies (`-SharePointSiteUrl`) ; un site non indexé ne peut pas être ajouté |
| Moins de 100 stratégies d'étiquetage automatique, moins de 10 paquets de règles personnalisés | limites du service |
| Région prise en charge | l'étiquetage automatique dépend d'un service Azure absent de certaines régions |

## Poste d'administration

| Élément | Version |
| --- | --- |
| PowerShell | 7.2 ou plus récent |
| Module `ExchangeOnlineManagement` | 3.4 ou plus récent |
| Module `Microsoft.Online.SharePoint.PowerShell` (facultatif) | pour le contrôle `EnableAIPIntegration` |

Points de terminaison : ceux du lab manuel, dans [`config/clouds.json`](../../config/clouds.json) (Bleu : authentification `login.sovcloud-identity.fr`, Exchange relevé terrain, Security & Compliance **à confirmer**), remplaçables par `-ComplianceConnectionUri` et `-ExchangeConnectionUri`.

## Comptes de test

- `GRP-ALB-Pilote` : groupe de sécurité à extension messagerie du **segment automatique**, créé par le déploiement ; distinct de `GRP-LBL-Pilote` (lab manuel).
- Deux comptes **A** et **B** dans `GRP-ALB-Pilote`, avec boîte aux lettres, OneDrive et licence d'étiquetage automatique ; accès au site du lab.
- Un compte **C** dans `GRP-LBL-Pilote` (lab manuel), pour comparer. Aucun compte dans les deux groupes.
- Un compte **H** hors des deux groupes.

## Postes de test

- Microsoft 365 Apps pour entreprise à jour (Word, Excel, PowerPoint, Outlook) connectées avec le compte A, et une seconde session (autre poste ou profil) avec le compte C pour la comparaison.
- Pour la batterie : poste Windows avec le client **Microsoft Purview Information Protection** (module `PurviewInformationProtection`, Windows PowerShell 5.1).

## Délais à prévoir

| Étape | Délai |
| --- | --- |
| Étiquettes visibles dans Office | jusqu'à 24 heures |
| Type personnalisé utilisable | environ 1 heure |
| Conditions Office prises en compte | propagation de la stratégie, applications fermées puis rouvertes |
| Simulation | jusqu'à 12 heures |
| Étiquetage des fichiers après application | plusieurs heures (traitement en arrière-plan) |
| Événements dans l'explorateur d'activités | 60 à 90 minutes |

---
[← Objectifs et architecture](01-objectifs-et-architecture.md) · [Sommaire](README.md) · [Configuration →](03-configuration.md)
