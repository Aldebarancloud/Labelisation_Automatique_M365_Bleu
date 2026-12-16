#Requires -Version 7.2
<#
.SYNOPSIS
    Contrôle le tenant avant le lab, en lecture seule : étiquettes et stratégie de publication (comme le lab manuel),
    puis étiquetage automatique : cmdlets et licence, audit, types d'informations sensibles, paquets de règles,
    étiquettes pour SharePoint et OneDrive, site du lab, conditions d'étiquetage Office.

.EXAMPLE
    ./scripts/Test-AutoLabelTenant.ps1 -ProfileName complet -Cloud Bleu -UserPrincipalName admin@contoso.fr -OrganizationDomain contoso.fr -SharePointSiteUrl https://contoso.sharepoint.fr/sites/LabEtiquetage

.EXAMPLE
    # Sessions Connect-ExchangeOnline et Connect-IPPSSession déjà ouvertes (et Connect-SPOService pour le contrôle SharePoint)
    ./scripts/Test-AutoLabelTenant.ps1 -Auth Existing -OrganizationDomain contoso.fr -SharePointSiteUrl https://contoso.sharepoint.fr/sites/LabEtiquetage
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
    [string[]]$SharePointSiteUrl
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $root 'src/LabelDeploy/LabelDeploy.psm1') -Force
Import-Module (Join-Path $root 'src/AutoLabelDeploy/AutoLabelDeploy.psm1') -Force
. (Join-Path $PSScriptRoot '_Common.ps1')

$profilePath = Get-LabProfilePath $ProfileName $root
$cp = Get-LabConnectParams $PSBoundParameters
Connect-LblTenant @cp

Write-Host "Contrôles du tenant pour le profil $(Split-Path $profilePath -LeafBase) :"
# Le contrôle de l'audit est fait par Test-AlbTenant (exigé par la simulation) : la ligne de Test-LblTenant est retirée
$results = @(Test-LblTenant -ProfilePath $profilePath -OrganizationDomain $OrganizationDomain | Where-Object Type -ne 'Audit') + @(Test-AlbTenant -ProfilePath $profilePath -SharePointSiteUrl $SharePointSiteUrl)
Write-LabResults $results
if ($results | Where-Object Action -eq 'Échec') { Write-Host "`nAu moins un contrôle en échec : corrigez avant de déployer." -ForegroundColor Red }
else { Write-Host "`nAucun blocage. Prochaine étape : ./scripts/Deploy-AutoLabeling.ps1 (simulation)." -ForegroundColor Green }
