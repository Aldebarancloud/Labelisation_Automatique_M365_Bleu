#Requires -Version 7.2
<#
.SYNOPSIS
    Retire le lab d'étiquetage automatique : règles RGL-ALB-*, stratégies POL-ALB-*, types sensibles « LAB - Projet … ».
    Avec -IncludeLabels : aussi la stratégie POL-LBL-PiloteAuto et les étiquettes LBL-* du profil, SAUF celles encore
    publiées par le lab manuel (conservées) ; avec -RemoveGroup en plus : le groupe GRP-ALB-Pilote.

.DESCRIPTION
    Simulation par défaut ; -Apply pour supprimer. Les étiquettes déjà posées par l'étiquetage automatique restent sur
    les contenus ; un contenu chiffré le reste. Les suppressions se propagent en arrière-plan : relancez si une ligne
    est en échec parce qu'un objet est encore référencé.

.EXAMPLE
    ./scripts/Remove-AutoLabeling.ps1 -Auth Existing -Apply

.EXAMPLE
    ./scripts/Remove-AutoLabeling.ps1 -Auth Existing -Apply -IncludeLabels -RemoveGroup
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
    [switch]$IncludeLabels,
    [switch]$RemoveGroup,
    [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $root 'src/LabelDeploy/LabelDeploy.psm1') -Force
Import-Module (Join-Path $root 'src/AutoLabelDeploy/AutoLabelDeploy.psm1') -Force
. (Join-Path $PSScriptRoot '_Common.ps1')

$profilePath = Get-LabProfilePath $ProfileName $root
$cp = Get-LabConnectParams $PSBoundParameters
Connect-LblTenant @cp

if ($Apply) { Write-Warning 'Suppression réelle des objets du lab.' } else { Write-Host 'SIMULATION (aucune suppression ; ajoutez -Apply)' }
$results = @(Remove-AlbDeployment -ProfilePath $profilePath -WhatIf:(-not $Apply))
if ($IncludeLabels) {
    # Les étiquettes communes encore publiées par le lab manuel (POL-LBL-Pilote) sont conservées
    $keep = @(Get-AlbSharedLabel -ProfilePath $profilePath)
    $results += @(Remove-LblDeployment -ProfilePath $profilePath -RemoveGroup:$RemoveGroup -Keep $keep -WhatIf:(-not $Apply))
}
elseif ($RemoveGroup) { Write-Warning '-RemoveGroup est ignoré sans -IncludeLabels (les étiquettes restent publiées au groupe).' }
Write-LabResults $results
