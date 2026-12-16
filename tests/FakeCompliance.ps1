<#
    Faux tenant en mémoire : remplace les cmdlets Security & Compliance et Exchange Online utilisées par le module
    LabelDeploy, pour tester le déploiement sans tenant ni module ExchangeOnlineManagement. Repris du lab manuel ;
    l'étiquetage automatique est ajouté par FakeAutoLabel.ps1.
#>

function New-FakeTenant {
    param(
        [string[]]$Groups = @(),
        [bool]$Rms = $true,
        [string[]]$Domains = @('contoso.fr'),
        [bool]$Exchange = $true
    )
    $t = @{
        Labels   = [ordered]@{}
        Policies = [ordered]@{}
        Groups   = @{}
        Members  = @{}
        Rms      = $Rms
        Domains  = $Domains
        Exchange = $Exchange
        Writes   = [System.Collections.Generic.List[string]]::new()
        Calls    = [System.Collections.Generic.List[hashtable]]::new()
    }
    foreach ($g in $Groups) { $t.Groups[$g] = [pscustomobject]@{ Name = $g; PrimarySmtpAddress = "$($g.ToLower())@contoso.fr"; RecipientTypeDetails = 'MailUniversalSecurityGroup' } }
    $t
}

function Install-FakeCompliance {
    param([hashtable]$Tenant)
    $global:FakeTenant = $Tenant

    function global:Get-Label {
        [CmdletBinding()] param([string]$Identity)
        if ($Identity) { if ($FakeTenant.Labels.Contains($Identity)) { return $FakeTenant.Labels[$Identity] }; Write-Error "Label $Identity not found"; return }
        @($FakeTenant.Labels.Values)
    }
    function global:New-Label {
        [CmdletBinding()] param([Parameter(ValueFromRemainingArguments)]$Rest)
        $p = ConvertFrom-FakeArgs $Rest
        if ($FakeTenant.Labels.Contains($p.Name)) { throw "Label $($p.Name) already exists" }
        $parentGuid = $null
        if ($p.ParentId) {
            if (-not $FakeTenant.Labels.Contains($p.ParentId)) { throw "Parent $($p.ParentId) not found" }
            $parentGuid = $FakeTenant.Labels[$p.ParentId].Guid
        }
        if ($p.EncryptionEnabled -and -not $FakeTenant.Rms) { throw 'Azure RMS is not enabled for this tenant' }
        foreach ($k in 'Name', 'DisplayName', 'Tooltip') { if (-not $p[$k]) { throw "Paramètre obligatoire manquant : $k" } }
        if ($p.EncryptionProtectionType -eq 'Template' -and $p.EncryptionRightsDefinitions -match '\{\{') { throw 'Marqueur non résolu dans EncryptionRightsDefinitions' }
        $actions = @()
        if ($p.EncryptionEnabled) { $actions += '{"Type":"encrypt","SubType":null,"Settings":[]}' }
        if ($p.ApplyContentMarkingHeaderEnabled -or $p.ApplyContentMarkingFooterEnabled) { $actions += '{"Type":"applycontentmarking","SubType":null,"Settings":[]}' }
        if ($p.ApplyWaterMarkingEnabled) { $actions += '{"Type":"applywatermarking","SubType":null,"Settings":[]}' }
        $o = [pscustomobject]@{
            Name = $p.Name; DisplayName = $p.DisplayName; ParentId = $parentGuid; Guid = [guid]::NewGuid()
            Priority = $FakeTenant.Labels.Count; ContentType = $p.ContentType; LabelActions = $actions; Params = $p
        }
        $FakeTenant.Labels[$p.Name] = $o
        $FakeTenant.Writes.Add("New-Label $($p.Name)"); $FakeTenant.Calls.Add(@{ Cmd = 'New-Label'; Params = $p })
        $o
    }
    function global:Set-Label {
        [CmdletBinding()] param([Parameter(ValueFromRemainingArguments)]$Rest)
        $p = ConvertFrom-FakeArgs $Rest
        if (-not $FakeTenant.Labels.Contains($p.Identity)) { throw "Label $($p.Identity) not found" }
        $FakeTenant.Writes.Add("Set-Label $($p.Identity)"); $FakeTenant.Calls.Add(@{ Cmd = 'Set-Label'; Params = $p })
    }
    function global:Remove-Label {
        [CmdletBinding(SupportsShouldProcess)] param([string]$Identity)
        $published = $FakeTenant.Policies.Values | Where-Object { @($_.Labels) -contains $Identity }
        if ($published) { throw "Label $Identity is published in a policy" }
        if ($FakeTenant.AutoPolicies -and ($FakeTenant.AutoPolicies.Values | Where-Object { $_.ApplySensitivityLabel -eq $Identity })) { throw "Label $Identity is used by an auto-labeling policy" }
        $guid = $FakeTenant.Labels[$Identity].Guid
        if ($FakeTenant.Labels.Values | Where-Object { $_.ParentId -eq $guid }) { throw "Label $Identity has sublabels" }
        $FakeTenant.Labels.Remove($Identity); $FakeTenant.Writes.Add("Remove-Label $Identity")
    }
    function global:Get-LabelPolicy {
        [CmdletBinding()] param([string]$Identity)
        @($FakeTenant.Policies.Values)
    }
    function global:New-LabelPolicy {
        [CmdletBinding()] param([Parameter(ValueFromRemainingArguments)]$Rest)
        $p = ConvertFrom-FakeArgs $Rest
        if ($FakeTenant.Policies.Contains($p.Name)) { throw "Policy $($p.Name) already exists" }
        foreach ($l in @($p.Labels)) { if (-not $FakeTenant.Labels.Contains($l)) { throw "Label $l not found" } }
        foreach ($loc in @($p.ExchangeLocation)) { if ($loc -match '\{\{') { throw "Marqueur non résolu : $loc" } }
        if ($p.Settings -and (($p.Settings | ConvertTo-Json -Compress) -match '\{\{')) { throw 'Marqueur non résolu dans Settings' }
        if ($p.Settings.defaultlabelid -and -not ($FakeTenant.Labels.Values | Where-Object { "$($_.Guid)" -eq $p.Settings.defaultlabelid })) { throw "defaultlabelid inconnu : $($p.Settings.defaultlabelid)" }
        $o = [pscustomobject]@{ Name = $p.Name; Labels = @($p.Labels); ExchangeLocation = @($p.ExchangeLocation); Settings = $p.Settings; AdvancedSettings = $p.AdvancedSettings; Guid = [guid]::NewGuid(); Priority = $FakeTenant.Policies.Count }
        $FakeTenant.Policies[$p.Name] = $o
        $FakeTenant.Writes.Add("New-LabelPolicy $($p.Name)"); $FakeTenant.Calls.Add(@{ Cmd = 'New-LabelPolicy'; Params = $p })
        $o
    }
    function global:Set-LabelPolicy {
        [CmdletBinding()] param([Parameter(ValueFromRemainingArguments)]$Rest)
        $p = ConvertFrom-FakeArgs $Rest
        $pol = $FakeTenant.Policies[$p.Identity]
        if ($p.AddLabels) { $pol.Labels = @($pol.Labels) + @($p.AddLabels) }
        $FakeTenant.Writes.Add("Set-LabelPolicy $($p.Identity)"); $FakeTenant.Calls.Add(@{ Cmd = 'Set-LabelPolicy'; Params = $p })
    }
    function global:Remove-LabelPolicy {
        [CmdletBinding(SupportsShouldProcess)] param([string]$Identity)
        $FakeTenant.Policies.Remove($Identity); $FakeTenant.Writes.Add("Remove-LabelPolicy $Identity")
    }

    if ($Tenant.Exchange) {
        function global:Get-DistributionGroup {
            [CmdletBinding()] param([string]$Identity)
            if ($FakeTenant.Groups.Contains($Identity)) { return $FakeTenant.Groups[$Identity] }
            $g = $FakeTenant.Groups.Values | Where-Object PrimarySmtpAddress -eq $Identity
            if ($g) { return $g }
            throw "Group $Identity not found"
        }
        function global:New-DistributionGroup {
            [CmdletBinding()] param([string]$Name, [string]$DisplayName, [string]$Alias, [string]$Type, [string]$Notes)
            $g = [pscustomobject]@{ Name = $Name; PrimarySmtpAddress = "$Alias@contoso.fr"; RecipientTypeDetails = $(if ($Type -eq 'Security') { 'MailUniversalSecurityGroup' } else { 'MailUniversalDistributionGroup' }) }
            $FakeTenant.Groups[$Name] = $g; $FakeTenant.Writes.Add("New-DistributionGroup $Name")
            $g
        }
        function global:Remove-DistributionGroup {
            [CmdletBinding(SupportsShouldProcess)] param([string]$Identity, [switch]$BypassSecurityGroupManagerCheck)
            $k = @($FakeTenant.Groups.Keys | Where-Object { $FakeTenant.Groups[$_].PrimarySmtpAddress -eq $Identity })[0]
            $FakeTenant.Groups.Remove($k); $FakeTenant.Writes.Add("Remove-DistributionGroup $k")
        }
        function global:Get-DistributionGroupMember { [CmdletBinding()] param([string]$Identity, $ResultSize) @($FakeTenant.Members[$Identity]) | Where-Object { $_ } }
        function global:Get-IRMConfiguration { [CmdletBinding()] param() [pscustomobject]@{ AzureRMSLicensingEnabled = $FakeTenant.Rms } }
        function global:Get-AcceptedDomain { [CmdletBinding()] param() $FakeTenant.Domains | ForEach-Object { [pscustomobject]@{ DomainName = $_ } } }
        function global:Get-AdminAuditLogConfig { [CmdletBinding()] param() [pscustomobject]@{ UnifiedAuditLogIngestionEnabled = $true } }
    } else {
        foreach ($f in 'Get-DistributionGroup', 'New-DistributionGroup', 'Remove-DistributionGroup', 'Get-DistributionGroupMember', 'Get-IRMConfiguration', 'Get-AcceptedDomain', 'Get-AdminAuditLogConfig') {
            Remove-Item "Function:\$f" -ErrorAction SilentlyContinue
        }
    }
}

function ConvertFrom-FakeArgs {
    <# Reconstitue les paramètres nommés (-Nom valeur) reçus par une fausse cmdlet. #>
    param($Rest)
    $h = @{}; $key = $null
    foreach ($a in @($Rest)) {
        if ($a -is [string] -and $a -match '^-([A-Za-z]+):?$') { $key = $Matches[1]; $h[$key] = $true; continue }
        if ($key) { $h[$key] = $a; $key = $null }
    }
    $h.Remove('ErrorAction'); $h.Remove('Confirm')
    $h
}

function Get-FakeWrites([hashtable]$Tenant) { , @($Tenant.Writes) }
