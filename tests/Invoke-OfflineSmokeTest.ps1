#Requires -Version 7.2
<#
    Test hors ligne, sans Pester ni tenant : rejoue sur un faux tenant (FakeCompliance.ps1, FakeAutoLabel.ps1) et un
    faux client (FakeClient.ps1) les mêmes vérifications que les tests Pester (tests/Scenario.ps1), pour chaque profil.
        pwsh ./tests/Invoke-OfflineSmokeTest.ps1
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $root 'src/LabelDeploy/LabelDeploy.psm1') -Force
Import-Module (Join-Path $root 'src/AutoLabelDeploy/AutoLabelDeploy.psm1') -Force
Import-Module (Join-Path $root 'src/AutoLabelTests/AutoLabelTests.psm1') -Force
. (Join-Path $PSScriptRoot 'FakeCompliance.ps1')
. (Join-Path $PSScriptRoot 'FakeAutoLabel.ps1')
. (Join-Path $PSScriptRoot 'FakeClient.ps1')
. (Join-Path $PSScriptRoot 'Scenario.ps1')

Write-Host "Profils : $((Get-ScenarioProfiles).BaseName -join ', ')"
$fail = 0; $n = 0
foreach ($c in Get-ScenarioChecks) {
    $n++
    try {
        $ok = & $c.Test 6>$null 3>$null
        if ($ok) { Write-Host "  OK    $($c.Name)" -ForegroundColor Green } else { throw 'condition fausse' }
    } catch { $fail++; Write-Host "  ÉCHEC $($c.Name) — $_" -ForegroundColor Red }
}
if ($fail) { throw "$fail vérification(s) en échec sur $n" }
Write-Host "`nLes $n vérifications sont passées." -ForegroundColor Green
