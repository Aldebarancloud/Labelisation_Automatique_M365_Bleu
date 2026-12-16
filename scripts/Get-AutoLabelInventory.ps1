#Requires -Version 7.2
<#
.SYNOPSIS
    Photographie du lab (preuve de recette), en CSV et Markdown : étiquettes LBL-* et stratégie POL-LBL-* (avec GUID,
    utilisés par la batterie de tests), stratégies POL-ALB-* et règles RGL-ALB-*, types sensibles « LAB - », conditions Office.

.EXAMPLE
    ./scripts/Get-AutoLabelInventory.ps1 -Auth Existing -OutputPath ./preuves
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
    [switch]$DisableWAM,
    [string]$OutputPath = './preuves'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $root 'src/LabelDeploy/LabelDeploy.psm1') -Force
Import-Module (Join-Path $root 'src/AutoLabelDeploy/AutoLabelDeploy.psm1') -Force
. (Join-Path $PSScriptRoot '_Common.ps1')

$profilePath = Get-LabProfilePath $ProfileName $root
$cp = Get-LabConnectParams $PSBoundParameters
$cp.SkipExchange = $true
Connect-LblTenant @cp

$null = New-Item -ItemType Directory -Path $OutputPath -Force
$stamp = Get-Date -Format 'yyyyMMdd-HHmm'
$labels = @(Get-LblInventory)
$auto = @(Get-AlbInventory -ProfilePath $profilePath)
$csv = Join-Path $OutputPath "inventaire-etiquettes-$stamp.csv"
$csvAuto = Join-Path $OutputPath "inventaire-etiquetage-auto-$stamp.csv"
$md = Join-Path $OutputPath "inventaire-$stamp.md"
$labels | Export-Csv -Path $csv -NoTypeInformation -Encoding utf8 -Delimiter ';'
$auto | Export-Csv -Path $csvAuto -NoTypeInformation -Encoding utf8 -Delimiter ';'
$lines = @("# Inventaire du lab — $(Get-Date -Format 'yyyy-MM-dd HH:mm')", '', '## Étiquettes et stratégie de publication', '',
    '| Type | Nom | Affichage | Parent | Priorité | Chiffrement | Marquage | Portée / contenus |', '| --- | --- | --- | --- | --- | --- | --- | --- |')
$lines += $labels | ForEach-Object { "| $($_.Type) | $($_.Name) | $($_.DisplayName) | $($_.Parent) | $($_.Priority) | $($_.Chiffrement) | $($_.Marquage) | $($_.ContentType) |" }
$lines += '', '## Étiquetage automatique', '', '| Type | Nom | État / mode | Étiquette | Portée | Détail | Conditions |', '| --- | --- | --- | --- | --- | --- | --- |'
$lines += $auto | ForEach-Object { "| $($_.Type) | $($_.Name) | $($_.Etat) | $($_.Etiquette) | $(($_.Portee -replace '\|', '/')) | $($_.Detail) | $(($_.Conditions -replace '\|', '/')) |" }
Set-Content -Path $md -Value $lines -Encoding utf8
Write-Host ($auto | Format-Table Type, Name, Etat, Etiquette -AutoSize | Out-String -Width 160)
Write-Host "Preuves : $csv ; $csvAuto ; $md"
Write-Host 'Le CSV inventaire-etiquettes-* sert à la batterie de tests (-InventoryPath).'
