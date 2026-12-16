#Requires -Version 7.2
<#
    AutoLabelDeploy — étiquetage automatique (labellisation automatique) par Security & Compliance PowerShell,
    sur Microsoft 365 public ou sur Bleu :
      - type d'information sensible personnalisé (paquet de règles XML) ;
      - stratégies d'étiquetage automatique côté service (Exchange, OneDrive, SharePoint) et leurs règles ;
      - passage simulation → application, inventaire, contrôles, retrait.

    S'appuie sur le module LabelDeploy (étiquettes, stratégie de publication, connexion), qui doit être chargé
    AVANT ce module dans la même session : Read-LblJson, Resolve-LblValue, Get-LblSession.

    Garde-fous :
      - simulation par défaut (les fonctions d'écriture respectent -WhatIf) ;
      - une stratégie est toujours créée en mode simulation (TestWithoutNotifications) ou désactivée :
        l'application (Enable) passe par Set-AlbPolicyMode, et seulement après une simulation ;
      - portée restreinte : Exchange et OneDrive limités au groupe pilote du lab automatique (GRP-ALB-Pilote, distinct de
        celui du lab manuel), SharePoint à des sites nommés, jamais « All » seul ;
      - l'étiquette appliquée doit exister, ne pas être une étiquette parente, couvrir les fichiers ou les courriels
        selon les emplacements, et, pour OneDrive et SharePoint, ne chiffrer que par modèle sans expiration ;
      - préfixes : POL-ALB- (stratégies), RGL-ALB- (règles), « LAB - » (types d'informations sensibles) ;
        le retrait ne supprime que ces objets.
#>

$script:PolicyPrefix = 'POL-ALB-'
$script:RulePrefix = 'RGL-ALB-'
$script:SitPrefix = 'LAB - '
$script:PackPrefix = 'LAB-ALB'
$script:CreateModes = @('TestWithoutNotifications', 'Disable')
$script:Meta = @('Rules', 'FallbackLabel')
$script:Workloads = @{ Exchange = 'ExchangeLocation'; OneDriveForBusiness = 'OneDriveLocation'; SharePoint = 'SharePointLocation' }
$script:ExchangeOnly = @('SubjectMatchesPatterns', 'SentTo', 'SentToMemberOf', 'RecipientDomainIs', 'SenderDomainIs', 'SenderIPRanges',
    'HeaderMatchesPatterns', 'FromAddressMatchesPatterns', 'FromAddressContainsWords', 'From', 'AnyOfRecipientAddressContainsWords',
    'AnyOfRecipientAddressMatchesPatterns', 'ProcessingLimitExceeded', 'DocumentIsPasswordProtected', 'DocumentIsUnsupported')
$script:WorkloadLabels = @{ Exchange = 'Exchange'; OneDriveForBusiness = 'OneDrive'; SharePoint = 'SharePoint' }

#region Outils

function Test-AlbCommand([string]$Name) { [bool](Get-Command $Name -ErrorAction SilentlyContinue) }

function New-AlbResult {
    param([string]$Type, [string]$Name, [string]$Action, [string]$Detail = '')
    [pscustomobject]@{ Type = $Type; Name = $Name; Action = $Action; Detail = $Detail }
}

function Copy-AlbObject {
    param($Value)
    if ($Value -is [System.Collections.IDictionary]) {
        $h = [ordered]@{}
        foreach ($k in $Value.Keys) { $h[$k] = Copy-AlbObject $Value[$k] }
        return $h
    }
    if ($Value -is [System.Collections.IList]) { return , @($Value | ForEach-Object { Copy-AlbObject $_ }) }
    $Value
}

function Assert-AlbDependency {
    foreach ($c in 'Read-LblJson', 'Resolve-LblValue', 'Get-LblSession') {
        if (-not (Test-AlbCommand $c)) { throw "Module LabelDeploy non chargé ($c introuvable) : Import-Module ./src/LabelDeploy/LabelDeploy.psm1 avant AutoLabelDeploy." }
    }
}

function Get-AlbProfile {
    <# Profil complet : définitions d'étiquettes, stratégies d'étiquetage automatique, paquets de types sensibles, conditions Office. #>
    param([Parameter(Mandatory)][string]$ProfilePath)
    Assert-AlbDependency
    $prof = Read-LblJson $ProfilePath
    $root = Split-Path (Split-Path $ProfilePath -Parent) -Parent
    [pscustomobject]@{
        Profile  = $prof
        Root     = $root
        Labels   = @($prof.labels | ForEach-Object { Read-LblJson (Join-Path $root $_) })
        Policies = @($prof.autoLabelPolicies | Where-Object { $_ } | ForEach-Object { Read-LblJson (Join-Path $root $_) })
        Packages = @($prof.sensitiveTypes | Where-Object { $_ } | ForEach-Object { Read-AlbRulePackage (Join-Path $root $_) })
        Client   = if ($prof.clientAutoLabeling) { Read-LblJson (Join-Path $root $prof.clientAutoLabeling) } else { $null }
    }
}

function ConvertTo-AlbSitHashtable {
    <# Conditions « contient des informations sensibles » : JSON → [hashtable[]] attendu par les cmdlets. #>
    param($Items)
    , [hashtable[]]@(foreach ($i in @($Items)) {
            $h = @{}
            foreach ($k in $i.Keys) { $h[$k] = "$($i[$k])" }
            $h
        })
}

#endregion

#region Types d'informations sensibles personnalisés

function Read-AlbRulePackage {
    <# Lit un paquet de règles XML : identifiant, nom, version, noms des types qu'il définit. #>
    param([Parameter(Mandatory)][string]$Path)
    $text = Get-Content -LiteralPath $Path -Raw -Encoding utf8
    [xml]$x = $text
    $v = $x.RulePackage.RulePack.Version
    $names = @($x.RulePackage.Rules.LocalizedStrings.Resource | ForEach-Object {
            @($_.Name | Where-Object { $_.default -eq 'true' })[0].'#text'
        })
    [pscustomobject]@{
        Path     = $Path
        Id       = "$($x.RulePackage.RulePack.id)"
        Name     = "$(@($x.RulePackage.RulePack.Details.LocalizedDetails)[0].Name)"
        Version  = "$($v.major).$($v.minor).$($v.build).$($v.revision)"
        Entities = $names
        Text     = $text
    }
}

function ConvertTo-AlbRulePackageBytes {
    <# Le service attend un fichier Unicode (UTF-16 LE avec BOM). #>
    param([Parameter(Mandatory)][string]$Text)
    $t = $Text -replace '^﻿', ''
    [byte[]]([Text.Encoding]::Unicode.GetPreamble() + [Text.Encoding]::Unicode.GetBytes($t))
}

function Get-AlbSitIndex {
    <# Noms des types d'informations sensibles du tenant (insensible à la casse), $null si la cmdlet est indisponible. #>
    if (-not (Test-AlbCommand 'Get-DlpSensitiveInformationType')) { return $null }
    $set = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($s in @(Get-DlpSensitiveInformationType -ErrorAction Stop)) { if ($s.Name) { $null = $set.Add("$($s.Name)") } }
    , $set
}

function Deploy-AlbSensitiveType {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)]$Package, $Existing, [switch]$UpdateExisting)
    $name = $Package.Name
    if (-not $name.StartsWith($script:PackPrefix)) { return New-AlbResult 'Type sensible' $name 'Échec' "Le nom du paquet de règles doit commencer par $script:PackPrefix" }
    $bad = @($Package.Entities | Where-Object { -not "$_".StartsWith($script:SitPrefix) })
    if (-not $Package.Entities -or $bad) { return New-AlbResult 'Type sensible' $name 'Échec' "Chaque type défini doit s'appeler « $($script:SitPrefix)… » : $($bad -join ', ')" }
    $list = $Package.Entities -join ', '
    $present = $Existing -and -not ($Package.Entities | Where-Object { -not $Existing.Contains($_) })

    if ($present) {
        if (-not $UpdateExisting) { return New-AlbResult 'Type sensible' $name 'Existant' "$list — non modifié" }
        if ($PSCmdlet.ShouldProcess($name, 'Mettre à jour le paquet de règles')) {
            Set-DlpSensitiveInformationTypeRulePackage -FileData (ConvertTo-AlbRulePackageBytes $Package.Text) -Confirm:$false -ErrorAction Stop
            return New-AlbResult 'Type sensible' $name 'Mis à jour' "$list — version $($Package.Version) (la version doit avoir été incrémentée)"
        }
        return New-AlbResult 'Type sensible' $name 'À mettre à jour' "$list — version $($Package.Version)"
    }
    if ($PSCmdlet.ShouldProcess($name, 'Importer le paquet de règles')) {
        $null = New-DlpSensitiveInformationTypeRulePackage -FileData (ConvertTo-AlbRulePackageBytes $Package.Text) -ErrorAction Stop
        return New-AlbResult 'Type sensible' $name 'Créé' "$list — version $($Package.Version)"
    }
    New-AlbResult 'Type sensible' $name 'À créer' "$list — version $($Package.Version)"
}

#endregion

#region Stratégies d'étiquetage automatique

function Get-AlbPolicyIndex {
    $idx = @{}
    foreach ($p in @(Get-AutoSensitivityLabelPolicy -ErrorAction Stop)) { if ($p.Name) { $idx[$p.Name] = $p } }
    $idx
}

function Get-AlbRuleIndex {
    $idx = @{}
    foreach ($r in @(Get-AutoSensitivityLabelRule -ErrorAction Stop)) { if ($r.Name) { $idx[$r.Name] = $r } }
    $idx
}

function Get-AlbLabelIndex {
    $idx = @{}
    if (Test-AlbCommand 'Get-Label') { foreach ($l in @(Get-Label -ErrorAction Stop)) { if ($l.Name) { $idx[$l.Name] = $l } } }
    $idx
}

function Resolve-AlbPolicy {
    <#
        Résout une définition : site SharePoint du lab ({{sharePointSite}}), groupe pilote ({{group:Nom}}).
        Sans site SharePoint, l'emplacement SharePoint et ses règles sont retirés (signalé par SharePointSkipped).
    #>
    param([Parameter(Mandatory)][System.Collections.IDictionary]$Definition, [hashtable]$Context)
    $d = Copy-AlbObject $Definition
    $skipped = $false
    if ($d.Contains('SharePointLocation')) {
        $sites = @($Context.SharePointSites | Where-Object { $_ })
        $loc = foreach ($s in @($d.SharePointLocation)) { if ($s -eq '{{sharePointSite}}') { $sites } else { $s } }
        $loc = @($loc | Where-Object { $_ })
        if ($loc) { $d.SharePointLocation = $loc }
        else {
            $d.Remove('SharePointLocation'); $skipped = $true
            $d.Rules = @($d.Rules | Where-Object { $_.Workload -ne 'SharePoint' })
        }
    }
    $r = Resolve-LblValue $d $Context
    [pscustomobject]@{ Definition = $r; SharePointSkipped = $skipped }
}

function Test-AlbPolicyDefinition {
    <# Garde-fous sur une définition résolue. Retourne la liste des erreurs (vide si conforme). #>
    param([Parameter(Mandatory)][System.Collections.IDictionary]$Definition)
    $e = [System.Collections.Generic.List[string]]::new()
    $d = $Definition
    if (-not "$($d.Name)".StartsWith($script:PolicyPrefix)) { $e.Add("Le nom de la stratégie doit commencer par $script:PolicyPrefix") }
    if (-not $d.ApplySensitivityLabel) { $e.Add('ApplySensitivityLabel manquant') }
    $mode = if ($d.Mode) { $d.Mode } else { 'Enable' }
    if ($script:CreateModes -notcontains $mode) { $e.Add("Mode « $mode » refusé à la création : TestWithoutNotifications (simulation) ou Disable ; l'application passe par Set-AutoLabelMode.ps1") }

    $isAll = { param($v) [bool](@($v) | Where-Object { "$_" -match '^\s*All\s*$' }) }
    if ($d.Contains('ExchangeLocation')) {
        if (-not (& $isAll $d.ExchangeLocation) -or @($d.ExchangeLocation).Count -ne 1) { $e.Add('ExchangeLocation accepte la seule valeur All, restreinte par ExchangeSenderMemberOf ou ExchangeSender') }
        if (-not (@($d.ExchangeSenderMemberOf) + @($d.ExchangeSender) | Where-Object { $_ })) { $e.Add('Portée Exchange refusée : ExchangeLocation All exige ExchangeSenderMemberOf (groupe pilote) ou ExchangeSender') }
    }
    if ($d.Contains('OneDriveLocation') -and (& $isAll $d.OneDriveLocation)) {
        if (-not (@($d.OneDriveSharedByMemberOf) + @($d.OneDriveSharedBy) | Where-Object { $_ })) { $e.Add('Portée OneDrive refusée : OneDriveLocation All exige OneDriveSharedByMemberOf (groupe pilote) ou OneDriveSharedBy') }
    }
    if ($d.Contains('SharePointLocation') -and (& $isAll $d.SharePointLocation)) { $e.Add('Portée SharePoint refusée : nommez les sites du lab, jamais « All »') }
    foreach ($k in 'ExchangeSenderMemberOf', 'OneDriveSharedByMemberOf', 'SharePointLocation') {
        if ($d.Contains($k) -and (@($d[$k]) -match '\{\{')) { $e.Add("Marqueur non résolu dans $k") }
    }

    $rules = @($d.Rules)
    if (-not $rules) { $e.Add('Aucune règle') }
    $names = @{}
    foreach ($r in $rules) {
        if (-not "$($r.Name)".StartsWith($script:RulePrefix)) { $e.Add("Règle $($r.Name) : le nom doit commencer par $script:RulePrefix") }
        if ($names.ContainsKey("$($r.Name)")) { $e.Add("Règle en double : $($r.Name)") }
        $names["$($r.Name)"] = $true
        if (-not $script:Workloads.ContainsKey("$($r.Workload)")) { $e.Add("Règle $($r.Name) : Workload inconnu « $($r.Workload) »"); continue }
        if (-not $d.Contains($script:Workloads[$r.Workload])) { $e.Add("Règle $($r.Name) : emplacement $($script:Workloads[$r.Workload]) absent de la stratégie") }
        if ($r.Workload -ne 'Exchange') {
            $x = @($r.Keys | Where-Object { $script:ExchangeOnly -contains $_ })
            if ($x) { $e.Add("Règle $($r.Name) : conditions réservées à Exchange ($($x -join ', '))") }
        }
        $cond = @($r.Keys | Where-Object { $_ -notin 'Name', 'Workload', 'Comment', 'Disabled', 'Priority', 'ReportSeverityLevel' })
        if (-not $cond) { $e.Add("Règle $($r.Name) : aucune condition") }
    }
    foreach ($w in $script:Workloads.GetEnumerator()) {
        if ($d.Contains($w.Value) -and -not ($rules | Where-Object { $_.Workload -eq $w.Key })) { $e.Add("Emplacement $($w.Value) sans règle $($w.Key)") }
    }
    $e
}

function Select-AlbLabel {
    <#
        Étiquette appliquée par la stratégie : ApplySensitivityLabel si elle est disponible (créée ou existante),
        sinon FallbackLabel (profil sans chiffrement, Azure RMS inactif). Contrôle ensuite qu'elle est applicable.
    #>
    param([Parameter(Mandatory)][System.Collections.IDictionary]$Definition, [hashtable]$Context)
    $want = $Definition.ApplySensitivityLabel
    $note = ''
    $label = $null
    if ($Context.AvailableLabels.Contains($want)) { $label = $want }
    elseif ($Definition.FallbackLabel -and $Context.AvailableLabels.Contains($Definition.FallbackLabel)) {
        $label = $Definition.FallbackLabel; $note = " (repli : $want indisponible)"
    }
    if (-not $label) { return [pscustomobject]@{ Label = $null; Error = "Étiquette indisponible : $want$(if ($Definition.FallbackLabel) { " (repli $($Definition.FallbackLabel) indisponible aussi)" })"; Note = '' } }

    $def = $Context.LabelDefinitions[$label]
    $tenant = $Context.TenantLabels[$label]
    # Étiquette parente : jamais appliquée au contenu
    $isParent = [bool]($Context.LabelDefinitions.Values | Where-Object { $_.ParentId -eq $label })
    if (-not $isParent -and $tenant -and $tenant.Guid) {
        $isParent = [bool]($Context.TenantLabels.Values | Where-Object { "$($_.ParentId)" -eq "$($tenant.Guid)" })
    }
    if ($isParent) { return [pscustomobject]@{ Label = $label; Error = "$label est une étiquette parente : choisissez une sous-étiquette"; Note = $note } }

    $files = [bool](@($Definition.Keys) | Where-Object { $_ -in 'OneDriveLocation', 'SharePointLocation' })
    $mail = $Definition.Contains('ExchangeLocation')
    if ($def) {
        $ct = @($def.ContentType) -join ','
        if ($files -and $ct -notmatch 'File') { return [pscustomobject]@{ Label = $label; Error = "$label ne couvre pas les fichiers (ContentType)"; Note = $note } }
        if ($mail -and $ct -notmatch 'Email') { return [pscustomobject]@{ Label = $label; Error = "$label ne couvre pas les courriels (ContentType)"; Note = $note } }
        if ($files -and $def.EncryptionEnabled) {
            $expire = if ($def.EncryptionContentExpiredOnDateInDaysOrNever) { "$($def.EncryptionContentExpiredOnDateInDaysOrNever)" } else { 'Never' }
            if ($def.EncryptionProtectionType -ne 'Template' -or $expire -ne 'Never') {
                return [pscustomobject]@{ Label = $label; Error = "$label chiffre sans modèle ou avec expiration : interdit pour OneDrive et SharePoint (Exchange uniquement)"; Note = $note }
            }
        }
    }
    [pscustomobject]@{ Label = $label; Error = $null; Note = $note }
}

function ConvertTo-AlbPolicyParameter {
    param([System.Collections.IDictionary]$Definition, [string]$Label)
    $p = @{}
    foreach ($k in $Definition.Keys) {
        if ($script:Meta -contains $k) { continue }
        $v = $Definition[$k]
        if ($v -is [System.Collections.IList]) { $v = [string[]]@($v) }
        $p[$k] = $v
    }
    $p.ApplySensitivityLabel = $Label
    $p
}

function ConvertTo-AlbRuleParameter {
    param([System.Collections.IDictionary]$Rule, [string]$Policy, [switch]$ForUpdate)
    $p = @{}
    foreach ($k in $Rule.Keys) {
        $v = $Rule[$k]
        if ($k -in 'ContentContainsSensitiveInformation', 'ExceptIfContentContainsSensitiveInformation') { $v = ConvertTo-AlbSitHashtable $v }
        elseif ($v -is [System.Collections.IList]) { $v = [string[]]@($v) }
        $p[$k] = $v
    }
    if ($ForUpdate) { $p.Remove('Name'); $p.Remove('Workload') } else { $p.Policy = $Policy }
    $p
}

function Get-AlbScopeText {
    param([System.Collections.IDictionary]$Definition)
    $s = @()
    if ($Definition.Contains('ExchangeLocation')) { $s += "Exchange (expéditeurs : $(@($Definition.ExchangeSenderMemberOf) + @($Definition.ExchangeSender) | Where-Object { $_ }))" }
    if ($Definition.Contains('OneDriveLocation')) { $s += "OneDrive ($(@($Definition.OneDriveSharedByMemberOf) + @($Definition.OneDriveSharedBy) | Where-Object { $_ }))" }
    if ($Definition.Contains('SharePointLocation')) { $s += "SharePoint ($(@($Definition.SharePointLocation) -join ', '))" }
    $s -join ' ; '
}

function Deploy-AlbPolicy {
    <# Crée une stratégie d'étiquetage automatique et ses règles. Retourne une ligne pour la stratégie et une par règle. #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][System.Collections.IDictionary]$Definition,
        [Parameter(Mandatory)][hashtable]$Context,
        [hashtable]$ExistingPolicies = @{},
        [hashtable]$ExistingRules = @{},
        [switch]$UpdateExisting
    )
    $out = [System.Collections.Generic.List[object]]::new()
    $name = "$($Definition.Name)"
    try { $res = Resolve-AlbPolicy $Definition $Context }
    catch { $out.Add((New-AlbResult 'Stratégie auto' $name 'Échec' $_.Exception.Message)); return $out }
    $d = $res.Definition
    $errors = @(Test-AlbPolicyDefinition $d)
    if ($errors) { $out.Add((New-AlbResult 'Stratégie auto' $name 'Échec' ($errors -join ' ; '))); return $out }

    $sel = Select-AlbLabel $d $Context
    if ($sel.Error) { $out.Add((New-AlbResult 'Stratégie auto' $name 'Échec' $sel.Error)); return $out }

    if ($null -ne $Context.Sits) {
        $missing = @(foreach ($r in $d.Rules) { foreach ($k in 'ContentContainsSensitiveInformation', 'ExceptIfContentContainsSensitiveInformation') { foreach ($s in @($r[$k])) { if ($s -and -not $Context.Sits.Contains("$($s.Name)")) { "$($s.Name)" } } } }) | Select-Object -Unique
        if ($missing) { $out.Add((New-AlbResult 'Stratégie auto' $name 'Échec' "Type(s) d'information sensible introuvable(s) : $($missing -join ', ')")); return $out }
    }

    $scope = Get-AlbScopeText $d
    $mode = if ($d.Mode) { $d.Mode } else { 'TestWithoutNotifications' }
    $modeText = if ($mode -eq 'TestWithoutNotifications') { 'simulation' } else { $mode }
    $detail = "$($sel.Label)$($sel.Note) ; $modeText ; $scope"
    if ($res.SharePointSkipped) { $detail += ' ; SharePoint ignoré (aucun -SharePointSiteUrl)' }

    $exists = $ExistingPolicies.Contains($name)
    if (-not $exists) {
        if ($PSCmdlet.ShouldProcess($name, "Créer la stratégie d'étiquetage automatique ($modeText)")) {
            $p = ConvertTo-AlbPolicyParameter $d $sel.Label
            $p.Mode = $mode
            $null = New-AutoSensitivityLabelPolicy @p -ErrorAction Stop
            $out.Add((New-AlbResult 'Stratégie auto' $name 'Créé' $detail))
        } else { $out.Add((New-AlbResult 'Stratégie auto' $name 'À créer' $detail)) }
    } elseif ($UpdateExisting) {
        if ($PSCmdlet.ShouldProcess($name, 'Mettre à jour la stratégie (étiquette, commentaire)')) {
            $p = @{ Identity = $name; ApplySensitivityLabel = $sel.Label; ErrorAction = 'Stop' }
            if ($d.Comment) { $p.Comment = $d.Comment }
            Set-AutoSensitivityLabelPolicy @p
            $out.Add((New-AlbResult 'Stratégie auto' $name 'Mis à jour' "$detail ; relancez la simulation (Set-AutoLabelMode.ps1 -Mode Simulation)"))
        } else { $out.Add((New-AlbResult 'Stratégie auto' $name 'À mettre à jour' $detail)) }
    } else {
        $current = $ExistingPolicies[$name]
        $out.Add((New-AlbResult 'Stratégie auto' $name 'Existant' "Non modifiée — mode actuel : $($current.Mode) ; étiquette : $($current.ApplySensitivityLabel)"))
    }

    foreach ($r in @($d.Rules)) {
        $rn = "$($r.Name)"
        $wl = $script:WorkloadLabels["$($r.Workload)"]
        if ($ExistingRules.Contains($rn)) {
            if (-not $UpdateExisting) { $out.Add((New-AlbResult 'Règle auto' $rn 'Existant' $wl)); continue }
            if ($PSCmdlet.ShouldProcess($rn, 'Mettre à jour la règle')) {
                $p = ConvertTo-AlbRuleParameter $r $name -ForUpdate
                Set-AutoSensitivityLabelRule -Identity $rn @p -ErrorAction Stop
                $out.Add((New-AlbResult 'Règle auto' $rn 'Mis à jour' $wl))
            } else { $out.Add((New-AlbResult 'Règle auto' $rn 'À mettre à jour' $wl)) }
            continue
        }
        if ($PSCmdlet.ShouldProcess($rn, "Créer la règle ($wl)")) {
            $p = ConvertTo-AlbRuleParameter $r $name
            $null = New-AutoSensitivityLabelRule @p -ErrorAction Stop
            $out.Add((New-AlbResult 'Règle auto' $rn 'Créé' $wl))
        } else { $out.Add((New-AlbResult 'Règle auto' $rn 'À créer' $wl)) }
    }
    $out
}

function Get-AlbGroupAddress {
    <# Adresse SMTP du groupe pilote (portée des stratégies) ; texte indicatif si le groupe n'est pas lisible. #>
    param([string]$Name, [string]$Address)
    if ($Address) { return $Address }
    if (Test-AlbCommand 'Get-DistributionGroup') {
        try { return [string](Get-DistributionGroup -Identity $Name -ErrorAction Stop).PrimarySmtpAddress } catch { $null = $_ }
    }
    $null
}

function Invoke-AlbDeployment {
    <#
    .SYNOPSIS
        Déploie la partie automatique d'un profil : types d'informations sensibles personnalisés, puis stratégies
        d'étiquetage automatique (en simulation) et leurs règles.
    .PARAMETER AvailableLabels
        Étiquettes utilisables (résultat du déploiement des étiquettes) ; à défaut, celles du tenant.
    .PARAMETER SharePointSiteUrl
        Site(s) SharePoint du lab. Sans valeur, les règles SharePoint ne sont pas créées.
    .PARAMETER PilotGroupAddress
        Adresse du groupe pilote si Exchange Online n'est pas connecté.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string]$ProfilePath,
        [string[]]$SharePointSiteUrl,
        [string[]]$AvailableLabels,
        [string]$PilotGroupAddress,
        [switch]$UpdateExisting
    )
    $P = Get-AlbProfile $ProfilePath
    $results = [System.Collections.Generic.List[object]]::new()

    if (-not (Test-AlbCommand 'Get-AutoSensitivityLabelPolicy')) {
        $results.Add((New-AlbResult 'Contrôle' 'Étiquetage automatique' 'Échec' 'Cmdlets d''étiquetage automatique indisponibles : licence (E5, E5 Compliance), région ou rôle insuffisants, ou session Security & Compliance absente'))
        return $results
    }
    try { $policies = Get-AlbPolicyIndex; $rules = Get-AlbRuleIndex }
    catch { $results.Add((New-AlbResult 'Contrôle' 'Étiquetage automatique' 'Échec' "Lecture refusée : $($_.Exception.Message)")); return $results }

    $group = $P.Profile.pilotGroup.displayName
    $addr = Get-AlbGroupAddress -Name $group -Address $PilotGroupAddress
    $ctx = @{
        Groups           = @{ $group = $(if ($addr) { $addr } elseif ($WhatIfPreference) { "<adresse de $group>" } else { $null }) }
        SharePointSites  = @($SharePointSiteUrl | Where-Object { $_ })
        AvailableLabels  = [System.Collections.Generic.HashSet[string]]::new()
        LabelDefinitions = @{}
        TenantLabels     = Get-AlbLabelIndex
        Sits             = Get-AlbSitIndex
    }
    if (-not $ctx.Groups[$group]) {
        $results.Add((New-AlbResult 'Contrôle' $group 'Échec' 'Adresse du groupe pilote inconnue : connectez Exchange Online ou fournissez -PilotGroupAddress'))
        return $results
    }
    foreach ($d in $P.Labels) { $ctx.LabelDefinitions[$d.Name] = $d }
    $avail = if ($PSBoundParameters.ContainsKey('AvailableLabels')) { $AvailableLabels } else { $ctx.TenantLabels.Keys }
    foreach ($l in @($avail)) { if ($l) { $null = $ctx.AvailableLabels.Add($l) } }

    # 1. Types d'informations sensibles personnalisés
    foreach ($pkg in $P.Packages) {
        try {
            $r = Deploy-AlbSensitiveType -Package $pkg -Existing $ctx.Sits -UpdateExisting:$UpdateExisting
            $results.Add($r)
            if ($r.Action -ne 'Échec' -and $null -ne $ctx.Sits) { foreach ($n in $pkg.Entities) { $null = $ctx.Sits.Add($n) } }
        } catch { $results.Add((New-AlbResult 'Type sensible' $pkg.Name 'Échec' $_.Exception.Message)) }
    }

    # 2. Stratégies d'étiquetage automatique et règles
    if (-not $ctx.SharePointSites) {
        $results.Add((New-AlbResult 'Contrôle' 'SharePoint' 'Ignoré' 'Aucun site fourni (-SharePointSiteUrl) : emplacement et règles SharePoint non créés'))
    }
    foreach ($d in $P.Policies) {
        try { foreach ($r in (Deploy-AlbPolicy -Definition $d -Context $ctx -ExistingPolicies $policies -ExistingRules $rules -UpdateExisting:$UpdateExisting)) { $results.Add($r) } }
        catch { $results.Add((New-AlbResult 'Stratégie auto' $d.Name 'Échec' $_.Exception.Message)) }
    }
    $results
}

function Set-AlbPolicyMode {
    <#
    .SYNOPSIS
        Passe les stratégies POL-ALB-* du profil en simulation (relance), en application ou les désactive.
    .NOTES
        Relancer une simulation depuis PowerShell exige une session Connect-IPPSSession -EnableSearchOnlySession.
        Application : refusée tant que la stratégie n'a pas été en simulation.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string]$ProfilePath,
        [Parameter(Mandatory)][ValidateSet('Simulation', 'Enable', 'Disable')][string]$Mode,
        [string[]]$PolicyName
    )
    $P = Get-AlbProfile $ProfilePath
    $existing = Get-AlbPolicyIndex
    $out = [System.Collections.Generic.List[object]]::new()
    $names = @($P.Policies.Name)
    if ($PolicyName) {
        foreach ($n in $PolicyName | Where-Object { $names -notcontains $_ }) { $out.Add((New-AlbResult 'Stratégie auto' $n 'Échec' 'Stratégie hors profil ou hors préfixe POL-ALB-')) }
        $names = @($names | Where-Object { $PolicyName -contains $_ })
    }
    foreach ($n in $names) {
        if (-not $n.StartsWith($script:PolicyPrefix)) { $out.Add((New-AlbResult 'Stratégie auto' $n 'Échec' "Hors préfixe $script:PolicyPrefix")); continue }
        if (-not $existing.Contains($n)) { $out.Add((New-AlbResult 'Stratégie auto' $n 'Absent' 'Déployez d''abord le profil')); continue }
        $cur = "$($existing[$n].Mode)"
        switch ($Mode) {
            'Simulation' {
                if ($PSCmdlet.ShouldProcess($n, 'Lancer la simulation')) {
                    Set-AutoSensitivityLabelPolicy -Identity $n -Mode TestWithoutNotifications -StartSimulation $true -ErrorAction Stop
                    $out.Add((New-AlbResult 'Stratégie auto' $n 'Simulation' "Simulation lancée (jusqu'à 12 heures) ; mode précédent : $cur"))
                } else { $out.Add((New-AlbResult 'Stratégie auto' $n 'À simuler' "Mode actuel : $cur")) }
            }
            'Enable' {
                if ($cur -eq 'Enable') { $out.Add((New-AlbResult 'Stratégie auto' $n 'Existant' 'Déjà en application')); continue }
                if ($cur -notin 'TestWithoutNotifications', 'TestWithNotifications') {
                    $out.Add((New-AlbResult 'Stratégie auto' $n 'Échec' "Mode actuel $cur : passez d'abord en simulation et examinez les résultats")); continue
                }
                if ($PSCmdlet.ShouldProcess($n, 'Activer (étiquetage réel)')) {
                    Set-AutoSensitivityLabelPolicy -Identity $n -Mode Enable -ErrorAction Stop
                    $out.Add((New-AlbResult 'Stratégie auto' $n 'Activé' 'Étiquetage réel des contenus correspondants'))
                } else { $out.Add((New-AlbResult 'Stratégie auto' $n 'À activer' "Mode actuel : $cur")) }
            }
            'Disable' {
                if ($PSCmdlet.ShouldProcess($n, 'Désactiver')) {
                    Set-AutoSensitivityLabelPolicy -Identity $n -Mode Disable -ErrorAction Stop
                    $out.Add((New-AlbResult 'Stratégie auto' $n 'Désactivé' 'Les étiquettes déjà appliquées restent en place'))
                } else { $out.Add((New-AlbResult 'Stratégie auto' $n 'À désactiver' "Mode actuel : $cur")) }
            }
        }
    }
    $out
}

function Remove-AlbDeployment {
    <#
    .SYNOPSIS
        Retire la partie automatique : règles RGL-ALB-*, stratégies POL-ALB-*, puis paquets de types sensibles LAB-ALB*.
    .NOTES
        Les étiquettes déjà posées restent sur les contenus. Une stratégie supprimée passe par l'état PendingDeletion :
        si la suppression du type sensible échoue parce qu'il est encore référencé, relancez plus tard.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)][string]$ProfilePath)
    $P = Get-AlbProfile $ProfilePath
    $out = [System.Collections.Generic.List[object]]::new()
    if (-not (Test-AlbCommand 'Get-AutoSensitivityLabelPolicy')) {
        $out.Add((New-AlbResult 'Contrôle' 'Étiquetage automatique' 'Échec' 'Cmdlets d''étiquetage automatique indisponibles')); return $out
    }
    $pols = Get-AlbPolicyIndex; $rules = Get-AlbRuleIndex
    foreach ($d in $P.Policies) {
        foreach ($r in @($d.Rules)) {
            $rn = "$($r.Name)"
            if (-not $rn.StartsWith($script:RulePrefix)) { continue }
            if (-not $rules.Contains($rn)) { $out.Add((New-AlbResult 'Règle auto' $rn 'Absent' '')); continue }
            if ($PSCmdlet.ShouldProcess($rn, 'Supprimer la règle')) {
                try { Remove-AutoSensitivityLabelRule -Identity $rn -Confirm:$false -ErrorAction Stop; $out.Add((New-AlbResult 'Règle auto' $rn 'Supprimé' '')) }
                catch { $out.Add((New-AlbResult 'Règle auto' $rn 'Échec' $_.Exception.Message)) }
            } else { $out.Add((New-AlbResult 'Règle auto' $rn 'À supprimer' '')) }
        }
        $n = "$($d.Name)"
        if (-not $n.StartsWith($script:PolicyPrefix)) { continue }
        if (-not $pols.Contains($n)) { $out.Add((New-AlbResult 'Stratégie auto' $n 'Absent' '')); continue }
        if ($PSCmdlet.ShouldProcess($n, 'Supprimer la stratégie')) {
            try { Remove-AutoSensitivityLabelPolicy -Identity $n -Confirm:$false -ErrorAction Stop; $out.Add((New-AlbResult 'Stratégie auto' $n 'Supprimé' 'Suppression en arrière-plan (PendingDeletion)')) }
            catch { $out.Add((New-AlbResult 'Stratégie auto' $n 'Échec' $_.Exception.Message)) }
        } else { $out.Add((New-AlbResult 'Stratégie auto' $n 'À supprimer' '')) }
    }
    $sits = Get-AlbSitIndex
    foreach ($pkg in $P.Packages) {
        if (-not $pkg.Name.StartsWith($script:PackPrefix)) { continue }
        $present = $sits -and ($pkg.Entities | Where-Object { $sits.Contains($_) })
        if (-not $present) { $out.Add((New-AlbResult 'Type sensible' $pkg.Name 'Absent' '')); continue }
        if ($PSCmdlet.ShouldProcess($pkg.Name, 'Supprimer le paquet de règles')) {
            try { Remove-DlpSensitiveInformationTypeRulePackage -Identity $pkg.Name -Confirm:$false -ErrorAction Stop; $out.Add((New-AlbResult 'Type sensible' $pkg.Name 'Supprimé' ($pkg.Entities -join ', '))) }
            catch { $out.Add((New-AlbResult 'Type sensible' $pkg.Name 'Échec' "$($_.Exception.Message) — relancez après la suppression effective des stratégies")) }
        } else { $out.Add((New-AlbResult 'Type sensible' $pkg.Name 'À supprimer' ($pkg.Entities -join ', '))) }
    }
    $out
}

#endregion

#region Contrôles et inventaire

function Get-AlbGroupMember {
    param([string]$Name)
    if (-not (Test-AlbCommand 'Get-DistributionGroupMember')) { return $null }
    $addr = Get-AlbGroupAddress -Name $Name
    if (-not $addr) { return , @() }
    , @(Get-DistributionGroupMember -Identity $addr -ResultSize Unlimited -ErrorAction SilentlyContinue | ForEach-Object { "$($_.PrimarySmtpAddress)" } | Where-Object { $_ })
}

function Test-AlbSegment {
    <#
        Le segment automatique (pilotGroup) doit être distinct du groupe du lab manuel (comparisonGroup) : aucun compte
        dans les deux, sinon la comparaison entre les deux labs est faussée (étiquettes et stratégies cumulées).
    #>
    param([Parameter(Mandatory)]$LabProfile)
    $auto = $LabProfile.pilotGroup.displayName
    $manual = $LabProfile.comparisonGroup
    if (-not $manual) { return New-AlbResult 'Segment' $auto 'Info' 'Aucun groupe de comparaison déclaré (comparisonGroup)' }
    if ($auto -eq $manual) { return New-AlbResult 'Segment' $auto 'Échec' "Le groupe du lab automatique doit être distinct de celui du lab manuel ($manual)" }
    $a = Get-AlbGroupMember $auto
    if ($null -eq $a) { return New-AlbResult 'Segment' "$auto / $manual" 'À vérifier' 'Exchange non connecté : chevauchement des groupes non contrôlé' }
    if (-not @($a).Count) { return New-AlbResult 'Segment' $auto 'À vérifier' "Groupe absent ou vide : ajoutez les comptes du segment automatique (aucun compte de $manual)" }
    $m = Get-AlbGroupMember $manual
    $both = @($a | Where-Object { $m -contains $_ })
    if ($both) { return New-AlbResult 'Segment' "$auto / $manual" 'Échec' "Compte(s) dans les deux groupes, comparaison faussée : $($both -join ', ')" }
    New-AlbResult 'Segment' "$auto / $manual" 'OK' "Groupes distincts : $(@($a).Count) compte(s) en étiquetage automatique, $(@($m).Count) en étiquetage manuel"
}

function Test-AlbLabelOrder {
    <#
        Ordre des étiquettes (priorité) : une sous-étiquette créée après coup (lab manuel déjà en place) doit rester rangée
        sous son parent ; sinon elle passerait pour plus sensible que les niveaux supérieurs et l'emporterait à tort.
    #>
    param([Parameter(Mandatory)]$LabProfile, [hashtable]$TenantLabels)
    $byGuid = @{}
    foreach ($l in $TenantLabels.Values) { if ($l.Guid) { $byGuid["$($l.Guid)"] = $l } }
    $top = @{}
    foreach ($l in $TenantLabels.Values) {
        $p = if ($l.ParentId -and $byGuid.ContainsKey("$($l.ParentId)")) { $byGuid["$($l.ParentId)"] } else { $l }
        $top[$l.Name] = [int]$p.Priority
    }
    $names = @($LabProfile.Labels.Name | Where-Object { $TenantLabels.ContainsKey($_) })
    $bad = foreach ($a in $names) { foreach ($b in $names) {
            if ($top[$a] -lt $top[$b] -and [int]$TenantLabels[$a].Priority -gt [int]$TenantLabels[$b].Priority) { "$a au-dessus de $b" } } }
    $bad = @($bad | Select-Object -Unique)
    if (-not $names) { return New-AlbResult 'Étiquettes' 'Ordre (priorité)' 'À vérifier' 'Étiquettes absentes du tenant' }
    if ($bad) { return New-AlbResult 'Étiquettes' 'Ordre (priorité)' 'Échec' "Sous-étiquette hors de son niveau : $($bad -join ' ; '). Portail Purview > Étiquettes de confidentialité : remettre chaque sous-étiquette sous son parent." }
    New-AlbResult 'Étiquettes' 'Ordre (priorité)' 'OK' 'Chaque sous-étiquette reste dans son niveau (C0 < C1 < C2 < C3)'
}

function Get-AlbSharedLabel {
    <# Étiquettes du profil publiées par une autre stratégie que celle du profil (lab manuel) : à conserver au retrait. #>
    param([Parameter(Mandatory)][string]$ProfilePath)
    $P = Get-AlbProfile $ProfilePath
    $own = (Read-LblJson (Join-Path $P.Root $P.Profile.policy)).Name
    $names = @($P.Labels.Name)
    $guids = @{}
    foreach ($l in (Get-AlbLabelIndex).Values) { if ($l.Guid) { $guids["$($l.Guid)"] = $l.Name } }
    $shared = foreach ($pol in @(Get-LabelPolicy -ErrorAction SilentlyContinue)) {
        if ($pol.Name -eq $own) { continue }
        foreach ($x in @($pol.Labels)) { $n = if ($guids.ContainsKey("$x")) { $guids["$x"] } else { "$x" }; if ($names -contains $n) { $n } }
    }
    @($shared | Select-Object -Unique)
}

function Test-AlbClientCondition {
    <# Présence des conditions d'étiquetage Office (configurées dans le portail) sur les étiquettes du profil. #>
    param($Client, [hashtable]$TenantLabels, [string[]]$ProfileLabels)
    foreach ($c in @($Client.conditions)) {
        if ($ProfileLabels -and $ProfileLabels -notcontains $c.label) { New-AlbResult 'Conditions Office' $c.label 'Ignoré' 'Étiquette hors profil (chiffrée) : ses conditions ne s''appliquent pas'; continue }
        $l = $TenantLabels[$c.label]
        $mode = if ($c.mode -eq 'Automatic') { 'automatique' } else { 'recommandé' }
        if (-not $l) { New-AlbResult 'Conditions Office' $c.label 'À vérifier' 'Étiquette absente du tenant'; continue }
        $has = [bool](@($l.Conditions) | Where-Object { "$_".Trim() })
        if ($has) { New-AlbResult 'Conditions Office' $c.label 'Présent' "Conditions configurées (attendu : $mode)" }
        else { New-AlbResult 'Conditions Office' $c.label 'À vérifier' "Aucune condition : configurez l'étiquetage $mode dans le portail (pas-à-pas P03)" }
    }
}

function Test-AlbTenant {
    <#
    .SYNOPSIS
        Contrôles en lecture seule propres à l'étiquetage automatique (à compléter par Test-LblTenant) :
        cmdlets et licence, audit, types sensibles, paquets de règles, SharePoint et OneDrive, segment distinct du lab
        manuel, ordre des étiquettes, conditions Office.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$ProfilePath, [string[]]$SharePointSiteUrl)
    $P = Get-AlbProfile $ProfilePath
    $out = [System.Collections.Generic.List[object]]::new()

    if (-not (Test-AlbCommand 'Get-AutoSensitivityLabelPolicy')) {
        $out.Add((New-AlbResult 'Étiquetage auto' 'Cmdlets' 'Échec' 'Get-AutoSensitivityLabelPolicy introuvable : session Security & Compliance absente, licence ou région non prises en charge'))
        return $out
    }
    try {
        $pols = Get-AlbPolicyIndex
        $lab = @($pols.Keys | Where-Object { $_ -like "$script:PolicyPrefix*" })
        $a = if ($pols.Count -ge 97) { 'À vérifier' } else { 'OK' }
        $out.Add((New-AlbResult 'Étiquetage auto' 'Stratégies' $a "$($pols.Count) stratégie(s) d'étiquetage automatique (maximum 100), dont $($lab.Count) du lab"))
    } catch {
        $out.Add((New-AlbResult 'Étiquetage auto' 'Stratégies' 'Échec' "Lecture refusée : $($_.Exception.Message). Rôle attendu : Administrateur de la conformité ou Administrateur des données de conformité ; licence E5 ou E5 Compliance."))
        return $out
    }

    if (Test-AlbCommand 'Get-AdminAuditLogConfig') {
        $audit = [bool](Get-AdminAuditLogConfig).UnifiedAuditLogIngestionEnabled
        $out.Add((New-AlbResult 'Audit' 'Journal d''audit unifié' $(if ($audit) { 'OK' } else { 'Échec' }) $(if ($audit) { 'Activé (exigé par la simulation)' } else { 'Désactivé : la simulation ne peut pas fonctionner' })))
    } else { $out.Add((New-AlbResult 'Audit' 'Journal d''audit unifié' 'À vérifier' 'Exchange Online non connecté : audit non contrôlé (exigé par la simulation)')) }

    $sits = Get-AlbSitIndex
    if ($null -eq $sits) { $out.Add((New-AlbResult 'Type sensible' 'Lecture' 'À vérifier' 'Get-DlpSensitiveInformationType indisponible')) }
    else {
        $custom = @($P.Packages.Entities)
        $needed = @(foreach ($d in $P.Policies) { foreach ($r in @($d.Rules)) { foreach ($s in @($r.ContentContainsSensitiveInformation)) { if ($s) { "$($s.Name)" } } } }) + @(foreach ($c in @($P.Client.conditions)) { foreach ($s in @($c.sensitiveTypes)) { "$($s.name)" } }) | Where-Object { $_ } | Select-Object -Unique
        foreach ($n in $needed) {
            if ($custom -contains $n) {
                $out.Add((New-AlbResult 'Type sensible' $n $(if ($sits.Contains($n)) { 'OK' } else { 'À vérifier' }) $(if ($sits.Contains($n)) { 'Type personnalisé présent' } else { 'Type personnalisé absent : importé par le déploiement' })))
            } else {
                $out.Add((New-AlbResult 'Type sensible' $n $(if ($sits.Contains($n)) { 'OK' } else { 'Échec' }) $(if ($sits.Contains($n)) { 'Type intégré disponible' } else { 'Type intégré introuvable sur ce tenant' })))
            }
        }
        if (Test-AlbCommand 'Get-DlpSensitiveInformationTypeRulePackage') {
            $packs = @(Get-DlpSensitiveInformationTypeRulePackage -ErrorAction SilentlyContinue | Where-Object { "$($_.Publisher)" -notmatch 'Microsoft' })
            $ours = @($P.Packages.Name)
            $others = @($packs | Where-Object { $ours -notcontains "$($_.Name)" })
            $a = if ($others.Count -ge 10) { 'Échec' } else { 'OK' }
            $out.Add((New-AlbResult 'Type sensible' 'Paquets de règles' $a "$($packs.Count) paquet(s) personnalisé(s) (maximum 10)"))
        }
    }

    if (Test-AlbCommand 'Get-SPOTenant') {
        $spo = [bool](Get-SPOTenant).EnableAIPIntegration
        $out.Add((New-AlbResult 'SharePoint' 'Étiquettes pour SharePoint et OneDrive' $(if ($spo) { 'OK' } else { 'Échec' }) $(if ($spo) { 'EnableAIPIntegration activé' } else { 'Désactivé : OneDrive et SharePoint ne seront pas étiquetés (Set-SPOTenant -EnableAIPIntegration $true)' })))
    } else {
        $out.Add((New-AlbResult 'SharePoint' 'Étiquettes pour SharePoint et OneDrive' 'À vérifier' 'Module SharePoint non connecté : vérifier (Get-SPOTenant).EnableAIPIntegration ou le portail Purview'))
    }
    if ($SharePointSiteUrl) { $out.Add((New-AlbResult 'SharePoint' 'Site du lab' 'OK' ($SharePointSiteUrl -join ', '))) }
    else { $out.Add((New-AlbResult 'SharePoint' 'Site du lab' 'À vérifier' 'Aucun -SharePointSiteUrl : les règles SharePoint ne seront pas créées')) }

    $out.Add((Test-AlbSegment $P.Profile))
    $labels = Get-AlbLabelIndex
    if ($labels.Count) { $out.Add((Test-AlbLabelOrder $P $labels)) }
    $targets = @($P.Policies | ForEach-Object { $_.ApplySensitivityLabel; $_.FallbackLabel } | Where-Object { $_ } | Select-Object -Unique)
    $missing = @($targets | Where-Object { -not $labels.Contains($_) })
    $out.Add((New-AlbResult 'Étiquettes' 'Cibles des stratégies' $(if ($missing) { 'À vérifier' } else { 'OK' }) $(if ($missing) { "Absentes (créées par le déploiement) : $($missing -join ', ')" } else { ($targets -join ', ') })))
    if ($P.Client) { foreach ($r in Test-AlbClientCondition $P.Client $labels @($P.Labels.Name)) { $out.Add($r) } }
    $out
}

function Get-AlbInventory {
    <# Photographie de la partie automatique : stratégies, règles, types sensibles, conditions Office. #>
    [CmdletBinding()]
    param([string]$ProfilePath)
    $rows = [System.Collections.Generic.List[object]]::new()
    $ruleRows = [System.Collections.Generic.List[object]]::new()
    $rulesByPolicy = @{}
    if (Test-AlbCommand 'Get-AutoSensitivityLabelRule') {
        foreach ($r in (Get-AlbRuleIndex).Values | Where-Object { $_.Name -like "$script:RulePrefix*" } | Sort-Object Name) {
            $pol = "$($r.ParentPolicyName)"; if (-not $pol) { $pol = "$($r.Policy)" }
            $rulesByPolicy[$pol] = 1 + [int]$rulesByPolicy[$pol]
            $cond = @()
            foreach ($s in @($r.ContentContainsSensitiveInformation)) { if ($s) { $cond += "$($s.Name ?? $s.name) ≥ $($s.minCount ?? $s.mincount ?? 1)$(if ($s.minConfidence) { " (confiance ≥ $($s.minConfidence))" })" } }
            if ($r.SubjectMatchesPatterns) { $cond += "objet ~ $(@($r.SubjectMatchesPatterns) -join ' | ')" }
            $ruleRows.Add([pscustomobject]@{ Type = 'Règle auto'; Name = $r.Name; Detail = "$($r.Workload)"; Etat = $(if ($r.Disabled) { 'désactivée' } else { 'active' }); Etiquette = ''; Portee = $pol; Conditions = ($cond -join ' ; ') })
        }
    }
    if (Test-AlbCommand 'Get-AutoSensitivityLabelPolicy') {
        foreach ($p in (Get-AlbPolicyIndex).Values | Where-Object { $_.Name -like "$script:PolicyPrefix*" } | Sort-Object Name) {
            $scope = @()
            if (@($p.ExchangeLocation)) { $scope += "Exchange [$(@($p.ExchangeSenderMemberOf) -join ', ')]" }
            if (@($p.OneDriveLocation)) { $scope += "OneDrive [$(@($p.OneDriveSharedByMemberOf) -join ', ')]" }
            if (@($p.SharePointLocation)) { $scope += "SharePoint [$(@($p.SharePointLocation) -join ', ')]" }
            $rows.Add([pscustomobject]@{ Type = 'Stratégie auto'; Name = $p.Name; Detail = "$($rulesByPolicy[$p.Name] ?? 0) règle(s) ; distribution : $($p.DistributionStatus)"; Etat = "$($p.Mode)"; Etiquette = "$($p.ApplySensitivityLabel)"; Portee = ($scope -join ' ; '); Conditions = '' })
        }
    }
    foreach ($r in $ruleRows) { $rows.Add($r) }
    $sits = Get-AlbSitIndex
    if ($sits) {
        foreach ($n in $sits | Where-Object { $_.StartsWith($script:SitPrefix) } | Sort-Object) {
            $rows.Add([pscustomobject]@{ Type = 'Type sensible'; Name = $n; Detail = 'personnalisé'; Etat = 'présent'; Etiquette = ''; Portee = ''; Conditions = '' })
        }
    }
    if ($ProfilePath) {
        $P = Get-AlbProfile $ProfilePath
        if ($P.Client) {
            foreach ($r in Test-AlbClientCondition $P.Client (Get-AlbLabelIndex) @($P.Labels.Name)) {
                $rows.Add([pscustomobject]@{ Type = 'Conditions Office'; Name = $r.Name; Detail = $r.Detail; Etat = $r.Action; Etiquette = $r.Name; Portee = 'Word, Excel, PowerPoint, Outlook'; Conditions = '' })
            }
        }
    }
    $rows
}

#endregion

Export-ModuleMember -Function Get-AlbProfile, Read-AlbRulePackage, ConvertTo-AlbRulePackageBytes, Resolve-AlbPolicy, Test-AlbPolicyDefinition, `
    Select-AlbLabel, Deploy-AlbSensitiveType, Deploy-AlbPolicy, Invoke-AlbDeployment, Set-AlbPolicyMode, Remove-AlbDeployment, `
    Test-AlbTenant, Get-AlbInventory, Test-AlbClientCondition, Test-AlbSegment, Test-AlbLabelOrder, Get-AlbSharedLabel
