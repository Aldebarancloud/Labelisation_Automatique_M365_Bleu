#Requires -Version 7.2
<#
.SYNOPSIS
    Déploie le lab d'étiquetage automatique sur son propre segment : groupe GRP-ALB-Pilote, étiquettes (communes avec le
    lab manuel, plus trois sous-étiquettes du segment), stratégie de publication POL-LBL-PiloteAuto, types sensibles des
    projets (Pégase, Saturne, Delta, Doliprane), stratégies d'étiquetage automatique EN SIMULATION et leurs règles.
    Le lab manuel (GRP-LBL-Pilote, POL-LBL-Pilote) n'est jamais modifié : les deux labs tournent en parallèle.

.DESCRIPTION
    Par défaut le script SIMULE (aucune écriture). Ajoutez -Apply pour écrire sur le tenant.
    Les objets déjà présents (par exemple les étiquettes du lab manuel) ne sont pas modifiés, sauf avec -UpdateExisting.
    Les stratégies sont créées en mode simulation (TestWithoutNotifications) : rien n'est étiqueté par le service tant
    que vous n'avez pas examiné les résultats puis lancé ./scripts/Set-AutoLabelMode.ps1 -Mode Enable -Apply.
    L'étiquetage automatique dans Office (côté client) se configure ensuite dans le portail (pas-à-pas P03).

.EXAMPLE
    # Simulation sur Bleu
    ./scripts/Deploy-AutoLabeling.ps1 -Auth Existing -OrganizationDomain contoso.fr -SharePointSiteUrl https://contoso.sharepoint.fr/sites/LabEtiquetage

.EXAMPLE
    # Application
    ./scripts/Deploy-AutoLabeling.ps1 -Auth Existing -OrganizationDomain contoso.fr -SharePointSiteUrl https://contoso.sharepoint.fr/sites/LabEtiquetage -Apply

.EXAMPLE
    # Repli sans chiffrement
    ./scripts/Deploy-AutoLabeling.ps1 -ProfileName marquage-seul -Auth Existing -SharePointSiteUrl https://contoso.sharepoint.fr/sites/LabEtiquetage -Apply
#>
[CmdletBinding()]
param(
    [string]$ProfileName = 'complet',
    [ValidateSet('Global', 'Bleu', 'BleuCloud')][string]$Cloud = 'Bleu',
    [ValidateSet('Existing', 'Interactive', 'Certificate')][string]$Auth = 'Interactive',
    [string]$UserPrincipalName,
    [string]$AppId,
    [string]$CertificateThumbprint,
    [string]$Organization,
    [string]$ComplianceConnectionUri,
    [string]$ExchangeConnectionUri,
    [switch]$SkipExchange,
    [switch]$DisableWAM,
    [string]$OrganizationDomain,
    [string[]]$SharePointSiteUrl,
    [string]$PilotGroupAddress,
    [switch]$Apply,
    [switch]$UpdateExisting,
    [string]$ReportPath = (Join-Path ([IO.Path]::GetTempPath()) 'autolabel-deploy-report.md')
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $root 'src/LabelDeploy/LabelDeploy.psm1') -Force
Import-Module (Join-Path $root 'src/AutoLabelDeploy/AutoLabelDeploy.psm1') -Force
. (Join-Path $PSScriptRoot '_Common.ps1')

$profilePath = Get-LabProfilePath $ProfileName $root
$cp = Get-LabConnectParams $PSBoundParameters
Connect-LblTenant @cp

$mode = if ($Apply) { 'APPLICATION' } else { 'SIMULATION (aucune écriture ; ajoutez -Apply pour écrire)' }
Write-Host "Profil : $(Split-Path $profilePath -LeafBase) — mode : $mode"

Write-Host "`n1. Étiquettes et stratégie de publication" -ForegroundColor White
$labels = @(Invoke-LblDeployment -ProfilePath $profilePath -OrganizationDomain $OrganizationDomain -UpdateExisting:$UpdateExisting -WhatIf:(-not $Apply))
Write-LabResults $labels
$results = [System.Collections.Generic.List[object]]::new()
foreach ($r in $labels) { $results.Add($r) }

if ($labels | Where-Object { $_.Action -eq 'Échec' -and $_.Type -in 'Contrôle', 'Groupe' }) {
    Write-Host "`nArrêt : corrigez les échecs ci-dessus avant l'étiquetage automatique." -ForegroundColor Red
} else {
    $usable = @($labels | Where-Object { $_.Type -eq 'Étiquette' -and $_.Action -in 'Créé', 'Existant', 'Mis à jour', 'À créer', 'À mettre à jour' } | ForEach-Object Name)
    Write-Host "`n2. Type d'information sensible et stratégies d'étiquetage automatique" -ForegroundColor White
    $p = @{ ProfilePath = $profilePath; AvailableLabels = $usable; UpdateExisting = $UpdateExisting; WhatIf = (-not $Apply) }
    if ($SharePointSiteUrl) { $p.SharePointSiteUrl = $SharePointSiteUrl }
    if ($PilotGroupAddress) { $p.PilotGroupAddress = $PilotGroupAddress }
    $auto = @(Invoke-AlbDeployment @p)
    Write-LabResults $auto
    foreach ($r in $auto) { $results.Add($r) }
}

$meta = @{ Profil = (Split-Path $profilePath -LeafBase); Mode = $mode; Cloud = (Get-LblSession).Cloud; SharePoint = $(if ($SharePointSiteUrl) { $SharePointSiteUrl -join ', ' } else { 'non fourni' }) }
$path = Export-LblReport -Results $results -Path $ReportPath -Title 'Déploiement — lab labellisation automatique' -Metadata $meta
Write-Host "`nRapport : $path"
if ($results | Where-Object Action -eq 'Échec') { throw 'Au moins une opération a échoué (voir le rapport).' }
if ($Apply) {
    Write-Host @'

Suite :
  - ajoutez les comptes du segment à GRP-ALB-Pilote (jamais un compte du lab manuel), puis relancez Test-AutoLabelTenant.ps1 ;
  - étiquettes visibles dans Office pour ces comptes après propagation (jusqu'à 24 heures) ;
  - types d'informations sensibles utilisables après environ une heure ;
  - simulation des stratégies d'étiquetage automatique : jusqu'à 12 heures ; pendant ce temps, envoyez les courriels
    et déposez les documents d'essai (pas-à-pas P06 à P08) ;
  - étiquetage automatique dans Office : à configurer dans le portail (pas-à-pas P03) ;
  - application : ./scripts/Set-AutoLabelMode.ps1 -Mode Enable -Apply, après examen de la simulation.
'@ -ForegroundColor Yellow
}
