#Requires -Version 7.2
<#
.SYNOPSIS
    Change le mode des stratégies d'étiquetage automatique du lab (POL-ALB-*) : relance de la simulation,
    application (étiquetage réel) ou désactivation.

.DESCRIPTION
    Simulation par défaut ; -Apply pour écrire.
      -Mode Simulation : relance la simulation (exigée après toute modification d'une stratégie). Nécessite une session
                         Security & Compliance ouverte avec -EnableSearchOnlySession (ajouté automatiquement en
                         connexion interactive ; avec -Auth Existing, ouvrez la session ainsi).
      -Mode Enable     : refusé tant que la stratégie n'est pas en simulation. Examinez d'abord les résultats
                         (portail Purview > Protection des informations > Stratégies d'étiquetage automatique).
      -Mode Disable    : arrête l'étiquetage ; les étiquettes déjà posées restent.

.EXAMPLE
    ./scripts/Set-AutoLabelMode.ps1 -Mode Simulation -Auth Interactive -UserPrincipalName admin@contoso.fr -Apply

.EXAMPLE
    ./scripts/Set-AutoLabelMode.ps1 -Mode Enable -PolicyName POL-ALB-C3-Messagerie -Auth Existing -Apply
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Simulation', 'Enable', 'Disable')][string]$Mode,
    [string[]]$PolicyName,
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
    [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $root 'src/LabelDeploy/LabelDeploy.psm1') -Force
Import-Module (Join-Path $root 'src/AutoLabelDeploy/AutoLabelDeploy.psm1') -Force
. (Join-Path $PSScriptRoot '_Common.ps1')

$profilePath = Get-LabProfilePath $ProfileName $root
$cp = Get-LabConnectParams $PSBoundParameters
$cp.SkipExchange = $true
if ($Mode -eq 'Simulation' -and $Auth -ne 'Existing') { $cp.EnableSearchOnlySession = $true }
Connect-LblTenant @cp

if ($Apply) { Write-Warning "Passage des stratégies du lab en mode $Mode." } else { Write-Host 'SIMULATION (aucune écriture ; ajoutez -Apply)' }
$p = @{ ProfilePath = $profilePath; Mode = $Mode; WhatIf = (-not $Apply) }
if ($PolicyName) { $p.PolicyName = $PolicyName }
$results = @(Set-AlbPolicyMode @p)
Write-LabResults $results
if ($results | Where-Object Action -eq 'Échec') { throw 'Au moins une stratégie n''a pas changé de mode.' }
