#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5' }

BeforeDiscovery {
    $root = Split-Path $PSScriptRoot -Parent
    Import-Module (Join-Path $root 'src/LabelDeploy/LabelDeploy.psm1') -Force
    Import-Module (Join-Path $root 'src/AutoLabelDeploy/AutoLabelDeploy.psm1') -Force
    Import-Module (Join-Path $root 'src/AutoLabelTests/AutoLabelTests.psm1') -Force
    . (Join-Path $PSScriptRoot 'FakeCompliance.ps1')
    . (Join-Path $PSScriptRoot 'FakeAutoLabel.ps1')
    . (Join-Path $PSScriptRoot 'FakeClient.ps1')
    . (Join-Path $PSScriptRoot 'Scenario.ps1')
    $cases = Get-ScenarioChecks | ForEach-Object { @{ Name = $_.Name; Test = $_.Test.ToString() } }
}

BeforeAll {
    $root = Split-Path $PSScriptRoot -Parent
    Import-Module (Join-Path $root 'src/LabelDeploy/LabelDeploy.psm1') -Force
    Import-Module (Join-Path $root 'src/AutoLabelDeploy/AutoLabelDeploy.psm1') -Force
    Import-Module (Join-Path $root 'src/AutoLabelTests/AutoLabelTests.psm1') -Force
    . (Join-Path $PSScriptRoot 'FakeCompliance.ps1')
    . (Join-Path $PSScriptRoot 'FakeAutoLabel.ps1')
    . (Join-Path $PSScriptRoot 'FakeClient.ps1')
    . (Join-Path $PSScriptRoot 'Scenario.ps1')
}

Describe 'Lab labellisation automatique' {
    It '<Name>' -TestCases $cases {
        param($Name, $Test)
        (& ([scriptblock]::Create($Test)) 6>$null 3>$null) | Should -BeTrue -Because $Name
    }
}

Describe 'Résolution des stratégies' {
    It 'Remplace le site SharePoint et le groupe pilote' {
        $d = Read-LblJson (Join-Path $root 'config/autolabel/POL-ALB-C2-DonneesPerso.json')
        $r = (Resolve-AlbPolicy $d @{ Groups = @{ 'GRP-LBL-Pilote' = 'g@contoso.fr' }; SharePointSites = @('https://s/sites/x') }).Definition
        (@($r.SharePointLocation) -join ',') | Should -Be 'https://s/sites/x'
        (@($r.ExchangeSenderMemberOf) -join ',') | Should -Be 'g@contoso.fr'
    }
    It 'Retire SharePoint sans site' {
        $d = Read-LblJson (Join-Path $root 'config/autolabel/POL-ALB-C2-DonneesPerso.json')
        $r = Resolve-AlbPolicy $d @{ Groups = @{ 'GRP-LBL-Pilote' = 'g@contoso.fr' }; SharePointSites = @() }
        $r.SharePointSkipped | Should -BeTrue
        @($r.Definition.Rules | Where-Object Workload -eq 'SharePoint').Count | Should -Be 0
    }
}

Describe 'Clouds' {
    It 'Bleu utilise l''autorité sovcloud-identity.fr' {
        (Get-LblCloud 'BleuCloud').compliance.authorizationEndpointUri | Should -BeLike 'https://login.sovcloud-identity.fr/*'
    }
}
