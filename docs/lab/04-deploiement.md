# 04 — Déploiement

Toutes les commandes se lancent depuis la racine du dépôt, en PowerShell 7.

## 1. Ouvrir les sessions (une fois)

```powershell
# Bleu
Connect-ExchangeOnline -ConnectionUri 'https://outlook.sovcloud.fr/PowerShell-LiveID' `
    -AzureADAuthorizationEndpointUri 'https://login.sovcloud-identity.fr/organizations' -UserPrincipalName admin@contoso.fr
Connect-IPPSSession -ConnectionUri '<URI Security & Compliance communiquée par Bleu>' `
    -AzureADAuthorizationEndpointUri 'https://login.sovcloud-identity.fr/organizations' -UserPrincipalName admin@contoso.fr

# Microsoft 365 public
Connect-ExchangeOnline -UserPrincipalName admin@contoso.fr
Connect-IPPSSession -UserPrincipalName admin@contoso.fr

# Facultatif, pour contrôler les étiquettes SharePoint et OneDrive
Connect-SPOService -Url https://contoso-admin.sharepoint.com
```

Les scripts savent aussi se connecter eux-mêmes (`-Auth Interactive`, par défaut).

## 2. Contrôler le tenant (lecture seule)

```powershell
$site = 'https://contoso.sharepoint.com/sites/LabEtiquetage'
./scripts/Test-AutoLabelTenant.ps1 -Auth Existing -OrganizationDomain contoso.fr -SharePointSiteUrl $site
```

| Contrôle | Attendu |
| --- | --- |
| Étiquettes, stratégie de publication, groupe, domaine, chiffrement | comme le lab manuel |
| Étiquetage auto / Stratégies | cmdlets disponibles : licence, région et rôle conformes |
| Audit | activé (la simulation en dépend) |
| Types sensibles | types intégrés présents ; type personnalisé absent au premier passage |
| SharePoint | `EnableAIPIntegration` activé ; site du lab fourni |
| Conditions Office | « À vérifier » tant que P03 n'est pas fait |

## 3. Simuler

```powershell
./scripts/Deploy-AutoLabeling.ps1 -Auth Existing -OrganizationDomain contoso.fr -SharePointSiteUrl $site
```

Rien n'est écrit. Les lignes indiquent `À créer`, `Existant` ou `Ignoré` ; un rapport Markdown est produit.

## 4. Appliquer

```powershell
./scripts/Deploy-AutoLabeling.ps1 -Auth Existing -OrganizationDomain contoso.fr -SharePointSiteUrl $site -Apply
```

Ordre : groupe pilote → étiquettes → `POL-LBL-Pilote` → type `LAB - Code projet sensible` → stratégies `POL-ALB-*` **en simulation** → règles `RGL-ALB-*`.

Ensuite :

1. Ajoutez les comptes A et B au groupe pilote s'ils n'y sont pas.
2. Configurez l'**étiquetage automatique dans Office** dans le portail : [pas-à-pas P03](../pas-a-pas/P03-Configurer-l-etiquetage-automatique-dans-Office.md).
3. Pendant la **simulation** (jusqu'à 12 heures), déposez les documents d'essai et envoyez les courriels de test : [P06](../pas-a-pas/P06-Lire-la-simulation-des-strategies.md), [P07](../pas-a-pas/P07-Exchange-courriels-etiquetes-automatiquement.md).

Sans `-SharePointSiteUrl`, l'emplacement SharePoint et ses règles ne sont pas créés (ligne `Ignoré`). Si Exchange Online n'est pas connecté, passez l'adresse du groupe pilote avec `-PilotGroupAddress`.

## 5. Relancer la simulation, passer en application

```powershell
# Après une modification de stratégie, ou après avoir déposé de nouveaux fichiers
./scripts/Set-AutoLabelMode.ps1 -Mode Simulation -UserPrincipalName admin@contoso.fr -Apply

# Après lecture des résultats de simulation
./scripts/Set-AutoLabelMode.ps1 -Mode Enable -Auth Existing -Apply
./scripts/Set-AutoLabelMode.ps1 -Mode Enable -PolicyName POL-ALB-C3-Messagerie -Auth Existing -Apply   # une seule stratégie

# Arrêt
./scripts/Set-AutoLabelMode.ps1 -Mode Disable -Auth Existing -Apply
```

Relancer une simulation depuis PowerShell exige une session `Connect-IPPSSession -EnableSearchOnlySession` : le script l'ouvre ainsi en connexion interactive ; avec `-Auth Existing`, ouvrez vous-même la session avec ce commutateur. `-Mode Enable` est refusé pour une stratégie qui n'est pas en simulation.

## 6. Photographier la configuration (preuve)

```powershell
./scripts/Get-AutoLabelInventory.ps1 -Auth Existing -OutputPath ./preuves
```

Produit `inventaire-etiquettes-*.csv` (GUID des étiquettes, pour la batterie), `inventaire-etiquetage-auto-*.csv` et `inventaire-*.md`.

## 7. Mettre à jour

Après modification d'un JSON de `config/autolabel` : `Deploy-AutoLabeling.ps1 … -UpdateExisting -Apply` met à jour l'étiquette et le commentaire des stratégies et les conditions des règles (pas les emplacements : pour les changer, retirez puis redéployez), puis relancez la simulation. Après modification du XML du type personnalisé : incrémentez `<Version>`, puis `-UpdateExisting`.

## 8. Retirer le lab

```powershell
./scripts/Remove-AutoLabeling.ps1 -Auth Existing                                    # simulation
./scripts/Remove-AutoLabeling.ps1 -Auth Existing -Apply                             # règles, stratégies, type personnalisé
./scripts/Remove-AutoLabeling.ps1 -Auth Existing -Apply -IncludeLabels -RemoveGroup # tout, si le lab manuel est terminé
```

Les suppressions se propagent en arrière-plan (une stratégie passe par `PendingDeletion`) : si le type personnalisé ou une étiquette est encore référencé, la ligne passe en `Échec` ; relancez plus tard. Les contenus gardent leurs étiquettes et leur chiffrement.

## Paramètres communs

| Paramètre | Valeurs |
| --- | --- |
| `-ProfileName` | `complet` (par défaut), `marquage-seul`, ou chemin d'un profil |
| `-Cloud` | `Bleu` (par défaut), `Global` |
| `-Auth` | `Interactive` (par défaut), `Existing`, `Certificate` (avec `-AppId`, `-CertificateThumbprint`, `-Organization`) |
| `-SharePointSiteUrl` | site(s) SharePoint du lab |
| `-PilotGroupAddress` | adresse du groupe pilote si Exchange Online n'est pas connecté |
| `-ComplianceConnectionUri`, `-ExchangeConnectionUri` | remplacent les URI de `config/clouds.json` |
| `-UpdateExisting` | met à jour les objets existants |
| `-Apply` | écrit (sinon simulation) |

---
[← Configuration](03-configuration.md) · [Sommaire](README.md) · [Exercices →](05-exercices.md)
