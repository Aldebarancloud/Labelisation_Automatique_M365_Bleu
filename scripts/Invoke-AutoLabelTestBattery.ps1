#Requires -Version 5.1
<#
.SYNOPSIS
    Batterie de tests automatisée de l'étiquetage automatique côté client : le client Purview Information Protection
    analyse chaque document d'essai (Set-FileLabel -AutoLabel) avec les conditions configurées sur les étiquettes,
    et le résultat est comparé à tests/documents/attendus.json. Dans un second temps : les traces d'audit.

.DESCRIPTION
    À lancer sur un poste Windows de test, avec un compte du SEGMENT AUTOMATIQUE (membre de GRP-ALB-Pilote, pas du lab manuel),
    dans Windows PowerShell 5.1 (powershell.exe), le client Microsoft Purview Information Protection installé.
    Prérequis : étiquettes visibles dans Office pour ce compte ; conditions d'étiquetage Office configurées dans le
    portail (pas-à-pas P03) et propagées ; types « LAB - Projet … » importés.

    Étapes :
      1. Exporter l'inventaire (administrateur) : ./scripts/Get-AutoLabelInventory.ps1 -OutputPath ./preuves
      2. Lancer la batterie avec le compte pilote, en indiquant le CSV inventaire-etiquettes-*.csv produit.
      3. 30 à 90 minutes plus tard, relancer avec -AuditSince pour contrôler les traces d'audit (session Exchange Online).

.EXAMPLE
    powershell.exe -File .\scripts\Invoke-AutoLabelTestBattery.ps1 -InventoryPath .\preuves\inventaire-etiquettes-20261216-1600.csv

.EXAMPLE
    # Contrôle de l'audit, après Connect-ExchangeOnline
    powershell.exe -File .\scripts\Invoke-AutoLabelTestBattery.ps1 -AuditSince '2026-12-16 16:00' -UserPrincipalName a@contoso.fr
#>
[CmdletBinding(DefaultParameterSetName = 'Battery')]
param(
    [Parameter(ParameterSetName = 'Battery')][string]$InventoryPath,
    [Parameter(ParameterSetName = 'Battery')][string]$DocumentsPath,
    [Parameter(ParameterSetName = 'Audit', Mandatory)][datetime]$AuditSince,
    [Parameter(ParameterSetName = 'Audit')][string]$UserPrincipalName,
    [string]$OutputPath = './preuves'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $root 'src/AutoLabelTests/AutoLabelTests.psm1') -Force

$stamp = Get-Date -Format 'yyyyMMdd-HHmm'
$prefix = if ($PSCmdlet.ParameterSetName -eq 'Audit') { 'audit' } else { 'batterie' }
$folder = Join-Path $OutputPath "$prefix-$stamp"
$null = New-Item -ItemType Directory -Path $folder -Force

if ($PSCmdlet.ParameterSetName -eq 'Audit') {
    $results = @(Get-AlbTestAudit -Since $AuditSince -UserPrincipalName $UserPrincipalName)
    $meta = @{ Mode = 'Audit'; Depuis = $AuditSince.ToString('yyyy-MM-dd HH:mm') }
} else {
    if (-not (Get-Module PurviewInformationProtection)) { Import-Module PurviewInformationProtection -ErrorAction SilentlyContinue }
    if (-not $DocumentsPath) { $DocumentsPath = Join-Path $root 'tests/documents' }
    $map = Get-AlbTestLabelMap -InventoryPath $InventoryPath
    if ($map.Count -eq 0) { throw 'Aucune étiquette LBL-* connue : fournissez -InventoryPath (CSV inventaire-etiquettes-* de Get-AutoLabelInventory.ps1) ou ouvrez une session Connect-IPPSSession.' }
    $start = Get-Date
    $results = @(Invoke-AlbTestBattery -LabelMap $map -DocumentsPath $DocumentsPath -WorkPath $folder)
    $meta = @{ Mode = 'Batterie (côté client)'; Compte = "$env:USERNAME"; Debut = $start.ToString('yyyy-MM-dd HH:mm') }
    Write-Host "Pour l'audit, relancez dans 30 à 90 minutes avec : -AuditSince '$($start.ToString('yyyy-MM-dd HH:mm'))'" -ForegroundColor Yellow
}

foreach ($r in $results) {
    $c = switch ($r.Statut) { 'OK' { 'Green' } 'KO' { 'Red' } default { 'Yellow' } }
    Write-Host ('  {0,-4} {1,-7} {2}  —  {3}' -f $r.Id, $r.Statut, $r.Test, $r.Observe) -ForegroundColor $c
}
$files = Export-AlbTestReport -Results $results -Folder $folder -Metadata $meta
Write-Host "`nRapport : $($files -join ' ; ')"
if ($results | Where-Object Statut -eq 'KO') { Write-Host 'Au moins un test en KO : voir le rapport.' -ForegroundColor Red }
