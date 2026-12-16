<#
    Extension du faux tenant (FakeCompliance.ps1) pour l'étiquetage automatique : stratégies et règles d'étiquetage
    automatique, types d'informations sensibles et paquets de règles, réglage SharePoint. Les fausses cmdlets
    reproduisent les refus documentés du service (portée, emplacements, types inconnus, fichier non Unicode…).
#>

$script:FakeBuiltInSits = @(
    'Credit Card Number', 'International Banking Account Number (IBAN)', 'France Social Security Number (INSEE)',
    'France Passport Number', 'France National ID Card (CNI)', 'EU Debit Card Number'
)

function Install-FakeAutoLabel {
    param(
        [Parameter(Mandatory)][hashtable]$Tenant,
        [bool]$AutoLabel = $true,
        [bool]$Audit = $true,
        $Spo = $true
    )
    $Tenant.AutoPolicies = [ordered]@{}
    $Tenant.AutoRules = [ordered]@{}
    $Tenant.Sits = [System.Collections.Generic.HashSet[string]]::new([string[]]$script:FakeBuiltInSits, [StringComparer]::OrdinalIgnoreCase)
    $Tenant.Packs = [ordered]@{}
    $Tenant.Audit = $Audit
    $global:FakeTenant = $Tenant

    $names = 'Get-AutoSensitivityLabelPolicy', 'New-AutoSensitivityLabelPolicy', 'Set-AutoSensitivityLabelPolicy', 'Remove-AutoSensitivityLabelPolicy',
    'Get-AutoSensitivityLabelRule', 'New-AutoSensitivityLabelRule', 'Set-AutoSensitivityLabelRule', 'Remove-AutoSensitivityLabelRule',
    'Get-DlpSensitiveInformationType', 'Get-DlpSensitiveInformationTypeRulePackage', 'New-DlpSensitiveInformationTypeRulePackage',
    'Set-DlpSensitiveInformationTypeRulePackage', 'Remove-DlpSensitiveInformationTypeRulePackage', 'Get-SPOTenant'
    foreach ($f in $names) { Remove-Item "Function:\$f" -ErrorAction SilentlyContinue }

    # Journal d'audit : surcharge de la fausse cmdlet du faux tenant
    if ($Tenant.Exchange) {
        function global:Get-AdminAuditLogConfig { [CmdletBinding()] param() [pscustomobject]@{ UnifiedAuditLogIngestionEnabled = $FakeTenant.Audit } }
    }
    if ($null -ne $Spo -and $Spo -isnot [string]) {
        function global:Get-SPOTenant { [CmdletBinding()] param() [pscustomobject]@{ EnableAIPIntegration = [bool]$FakeTenant.SpoEnabled } }
        $Tenant.SpoEnabled = [bool]$Spo
    }
    if (-not $AutoLabel) { return }

    function global:Get-AutoSensitivityLabelPolicy { [CmdletBinding()] param([string]$Identity) @($FakeTenant.AutoPolicies.Values) }
    function global:New-AutoSensitivityLabelPolicy {
        [CmdletBinding()] param([Parameter(ValueFromRemainingArguments)]$Rest)
        $p = ConvertFrom-FakeArgs $Rest
        if ($FakeTenant.AutoPolicies.Contains($p.Name)) { throw "Policy $($p.Name) already exists" }
        if (-not $p.ApplySensitivityLabel -or -not $FakeTenant.Labels.Contains($p.ApplySensitivityLabel)) { throw "Label $($p.ApplySensitivityLabel) not found" }
        $guid = $FakeTenant.Labels[$p.ApplySensitivityLabel].Guid
        if ($FakeTenant.Labels.Values | Where-Object { $_.ParentId -eq $guid }) { throw 'A parent label cannot be applied' }
        $published = $FakeTenant.Policies.Values | Where-Object { @($_.Labels) -contains $p.ApplySensitivityLabel }
        if (-not $published) { throw "Label $($p.ApplySensitivityLabel) is not published" }
        if ($p.Mode -and $p.Mode -notin 'Enable', 'Disable', 'TestWithNotifications', 'TestWithoutNotifications') { throw "Invalid mode $($p.Mode)" }
        if (($p | ConvertTo-Json -Depth 6 -Compress) -match '\{\{') { throw 'Marqueur non résolu' }
        foreach ($k in 'ExchangeSender', 'ExchangeSenderMemberOf') { if ($p.ContainsKey($k) -and -not $p.ExchangeLocation) { throw "$k requires ExchangeLocation" } }
        foreach ($k in 'OneDriveSharedBy', 'OneDriveSharedByMemberOf') { if ($p.ContainsKey($k) -and -not $p.OneDriveLocation) { throw "$k requires OneDriveLocation" } }
        if ($p.ExchangeLocation -and (@($p.ExchangeLocation) -join ',') -ne 'All') { throw 'ExchangeLocation must be All' }
        $label = $FakeTenant.Labels[$p.ApplySensitivityLabel].Params
        if (($p.OneDriveLocation -or $p.SharePointLocation) -and $label.EncryptionEnabled -and $label.EncryptionProtectionType -ne 'Template') {
            throw 'Labels with user-defined permissions cannot be auto-applied to SharePoint or OneDrive'
        }
        $o = [pscustomobject]@{
            Name = $p.Name; Mode = $(if ($p.Mode) { $p.Mode } else { 'Enable' }); ApplySensitivityLabel = $p.ApplySensitivityLabel; Comment = $p.Comment
            ExchangeLocation = @($p.ExchangeLocation | Where-Object { $_ }); ExchangeSenderMemberOf = @($p.ExchangeSenderMemberOf | Where-Object { $_ })
            OneDriveLocation = @($p.OneDriveLocation | Where-Object { $_ }); OneDriveSharedByMemberOf = @($p.OneDriveSharedByMemberOf | Where-Object { $_ })
            SharePointLocation = @($p.SharePointLocation | Where-Object { $_ }); DistributionStatus = 'Success'; Guid = [guid]::NewGuid(); Simulations = 0
        }
        $FakeTenant.AutoPolicies[$p.Name] = $o
        $FakeTenant.Writes.Add("New-AutoSensitivityLabelPolicy $($p.Name)"); $FakeTenant.Calls.Add(@{ Cmd = 'New-AutoSensitivityLabelPolicy'; Params = $p })
        $o
    }
    function global:Set-AutoSensitivityLabelPolicy {
        [CmdletBinding()] param([Parameter(ValueFromRemainingArguments)]$Rest)
        $p = ConvertFrom-FakeArgs $Rest
        $o = $FakeTenant.AutoPolicies[$p.Identity]
        if (-not $o) { throw "Policy $($p.Identity) not found" }
        if ($p.ApplySensitivityLabel) { $o.ApplySensitivityLabel = $p.ApplySensitivityLabel }
        if ($p.Mode) { $o.Mode = $p.Mode }
        if ($p.StartSimulation) { $o.Simulations++ }
        $FakeTenant.Writes.Add("Set-AutoSensitivityLabelPolicy $($p.Identity)"); $FakeTenant.Calls.Add(@{ Cmd = 'Set-AutoSensitivityLabelPolicy'; Params = $p })
    }
    function global:Remove-AutoSensitivityLabelPolicy {
        [CmdletBinding(SupportsShouldProcess)] param([string]$Identity)
        if (-not $FakeTenant.AutoPolicies.Contains($Identity)) { throw "Policy $Identity not found" }
        foreach ($k in @($FakeTenant.AutoRules.Keys | Where-Object { $FakeTenant.AutoRules[$_].ParentPolicyName -eq $Identity })) { $FakeTenant.AutoRules.Remove($k) }
        $FakeTenant.AutoPolicies.Remove($Identity); $FakeTenant.Writes.Add("Remove-AutoSensitivityLabelPolicy $Identity")
    }
    function global:Get-AutoSensitivityLabelRule { [CmdletBinding()] param([string]$Identity) @($FakeTenant.AutoRules.Values) }
    function global:New-AutoSensitivityLabelRule {
        [CmdletBinding()] param([Parameter(ValueFromRemainingArguments)]$Rest)
        $p = ConvertFrom-FakeArgs $Rest
        if ($FakeTenant.AutoRules.Contains($p.Name)) { throw "Rule $($p.Name) already exists" }
        $pol = $FakeTenant.AutoPolicies[$p.Policy]
        if (-not $pol) { throw "Policy $($p.Policy) not found" }
        $loc = @{ Exchange = 'ExchangeLocation'; OneDriveForBusiness = 'OneDriveLocation'; SharePoint = 'SharePointLocation' }
        if (-not $loc.ContainsKey("$($p.Workload)")) { throw "Invalid workload $($p.Workload)" }
        if (-not @($pol.($loc[$p.Workload]))) { throw "The policy has no $($p.Workload) location" }
        if ($p.Workload -ne 'Exchange' -and ($p.SubjectMatchesPatterns -or $p.SentToMemberOf -or $p.HeaderMatchesPatterns)) { throw 'Condition available for Exchange only' }
        foreach ($s in @($p.ContentContainsSensitiveInformation)) {
            if (-not $s) { continue }
            if ($s -isnot [hashtable]) { throw 'ContentContainsSensitiveInformation expects hashtables' }
            if (-not $FakeTenant.Sits.Contains("$($s.Name)")) { throw "Sensitive information type $($s.Name) not found" }
        }
        $o = [pscustomobject]@{ Name = $p.Name; ParentPolicyName = $p.Policy; Workload = $p.Workload; Disabled = $false
            ContentContainsSensitiveInformation = @($p.ContentContainsSensitiveInformation | Where-Object { $_ }); SubjectMatchesPatterns = @($p.SubjectMatchesPatterns | Where-Object { $_ }) }
        $FakeTenant.AutoRules[$p.Name] = $o
        $FakeTenant.Writes.Add("New-AutoSensitivityLabelRule $($p.Name)"); $FakeTenant.Calls.Add(@{ Cmd = 'New-AutoSensitivityLabelRule'; Params = $p })
        $o
    }
    function global:Set-AutoSensitivityLabelRule {
        [CmdletBinding()] param([Parameter(ValueFromRemainingArguments)]$Rest)
        $p = ConvertFrom-FakeArgs $Rest
        if (-not $FakeTenant.AutoRules.Contains($p.Identity)) { throw "Rule $($p.Identity) not found" }
        $FakeTenant.Writes.Add("Set-AutoSensitivityLabelRule $($p.Identity)"); $FakeTenant.Calls.Add(@{ Cmd = 'Set-AutoSensitivityLabelRule'; Params = $p })
    }
    function global:Remove-AutoSensitivityLabelRule {
        [CmdletBinding(SupportsShouldProcess)] param([string]$Identity)
        if (-not $FakeTenant.AutoRules.Contains($Identity)) { throw "Rule $Identity not found" }
        $FakeTenant.AutoRules.Remove($Identity); $FakeTenant.Writes.Add("Remove-AutoSensitivityLabelRule $Identity")
    }

    function global:Get-DlpSensitiveInformationType { [CmdletBinding()] param([string]$Identity) $FakeTenant.Sits | ForEach-Object { [pscustomobject]@{ Name = $_ } } }
    function global:Get-DlpSensitiveInformationTypeRulePackage {
        [CmdletBinding()] param([string]$Identity)
        @([pscustomobject]@{ Name = 'Microsoft Rule Package'; Publisher = 'Microsoft Corporation' }) + @($FakeTenant.Packs.Values)
    }
    function global:New-DlpSensitiveInformationTypeRulePackage {
        [CmdletBinding()] param([byte[]]$FileData)
        $pk = ConvertFrom-FakeRulePack $FileData
        if ($FakeTenant.Packs.Contains($pk.Name)) { throw "Rule package $($pk.Name) already exists" }
        $FakeTenant.Packs[$pk.Name] = $pk
        foreach ($n in $pk.Entities) { $null = $FakeTenant.Sits.Add($n) }
        $FakeTenant.Writes.Add("New-DlpSensitiveInformationTypeRulePackage $($pk.Name)")
        $pk
    }
    function global:Set-DlpSensitiveInformationTypeRulePackage {
        [CmdletBinding(SupportsShouldProcess)] param([byte[]]$FileData)
        $pk = ConvertFrom-FakeRulePack $FileData
        $cur = $FakeTenant.Packs[$pk.Name]
        if (-not $cur) { throw "Rule package $($pk.Name) not found" }
        if ([version]$pk.Version -le [version]$cur.Version) { throw 'The version of the rule package must be incremented' }
        $FakeTenant.Packs[$pk.Name] = $pk; $FakeTenant.Writes.Add("Set-DlpSensitiveInformationTypeRulePackage $($pk.Name)")
    }
    function global:Remove-DlpSensitiveInformationTypeRulePackage {
        [CmdletBinding(SupportsShouldProcess)] param([string]$Identity)
        $pk = $FakeTenant.Packs[$Identity]
        if (-not $pk) { throw "Rule package $Identity not found" }
        $used = $FakeTenant.AutoRules.Values | Where-Object { @($_.ContentContainsSensitiveInformation | ForEach-Object { $_.Name }) | Where-Object { $pk.Entities -contains $_ } }
        if ($used) { throw "Sensitive information type is used by rule $(@($used)[0].Name)" }
        foreach ($n in $pk.Entities) { $null = $FakeTenant.Sits.Remove($n) }
        $FakeTenant.Packs.Remove($Identity); $FakeTenant.Writes.Add("Remove-DlpSensitiveInformationTypeRulePackage $Identity")
    }
}

function ConvertFrom-FakeRulePack {
    <# Refuse ce que le service refuse : fichier non Unicode, version absente, Entity sans recommendedConfidence, regex à plusieurs groupes. #>
    param([byte[]]$Bytes)
    if ($Bytes.Length -lt 2 -or $Bytes[0] -ne 0xFF -or $Bytes[1] -ne 0xFE) { throw 'The rule package file must be saved as Unicode (UTF-16 LE with BOM)' }
    $text = [Text.Encoding]::Unicode.GetString($Bytes, 2, $Bytes.Length - 2)
    [xml]$x = $text
    foreach ($e in @($x.RulePackage.Rules.Entity | Where-Object { $_ })) { if (-not $e.recommendedConfidence) { throw 'Entity without recommendedConfidence' } }
    foreach ($r in @($x.RulePackage.Rules.Regex | Where-Object { $_ })) {
        $groups = [regex]::Matches($r.'#text', '\((?!\?)').Count
        if ($groups -ne 1) { throw "Regex $($r.id) must contain exactly one capturing group" }
    }
    $v = $x.RulePackage.RulePack.Version
    [pscustomobject]@{
        Name      = "$(@($x.RulePackage.RulePack.Details.LocalizedDetails)[0].Name)"
        Publisher = "$(@($x.RulePackage.RulePack.Details.LocalizedDetails)[0].PublisherName)"
        Version   = "$($v.major).$($v.minor).$($v.build).$($v.revision)"
        Entities  = @($x.RulePackage.Rules.LocalizedStrings.Resource | ForEach-Object { @($_.Name | Where-Object { $_.default -eq 'true' })[0].'#text' })
    }
}
