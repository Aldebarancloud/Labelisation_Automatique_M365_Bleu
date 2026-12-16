#Requires -Version 7.2
<#
    LabelDeploy — déploiement des étiquettes de confidentialité et de leur stratégie de publication,
    par Security & Compliance PowerShell, sur Microsoft 365 public ou sur Bleu.
    Module repris du lab Labelisation_Manuelle_M365_Bleu (même taxonomie, mêmes garde-fous) ; le lab
    automatique ajoute -EnableSearchOnlySession à Connect-LblTenant (relance des simulations).

    Garde-fous :
      - simulation par défaut (les fonctions d'écriture respectent -WhatIf) ;
      - idempotent : un objet existant (même nom) n'est pas modifié, sauf avec -UpdateExisting ;
      - la stratégie n'est jamais publiée à « All » : un groupe pilote est obligatoire ;
      - seuls les objets préfixés LBL- (étiquettes) et POL-LBL- (stratégies) sont supprimés par Remove-LblDeployment.
#>

$script:Root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$script:LabelPrefix = 'LBL-'
$script:PolicyPrefix = 'POL-LBL-'
$script:Session = @{ Cloud = $null; Compliance = $false; Exchange = $false }

#region Outils

function Read-LblJson {
    param([Parameter(Mandatory)][string]$Path)
    Get-Content -LiteralPath $Path -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
}

function New-LblResult {
    param([string]$Type, [string]$Name, [string]$Action, [string]$Detail = '')
    [pscustomobject]@{ Type = $Type; Name = $Name; Action = $Action; Detail = $Detail }
}

function Copy-LblObject {
    <# Copie profonde d'une définition JSON (hashtables, tableaux, valeurs simples). #>
    param($Value)
    if ($Value -is [System.Collections.IDictionary]) {
        $h = [ordered]@{}
        foreach ($k in $Value.Keys) { $h[$k] = Copy-LblObject $Value[$k] }
        return $h
    }
    if ($Value -is [System.Collections.IList]) { return , @($Value | ForEach-Object { Copy-LblObject $_ }) }
    $Value
}

function Get-LblCloud {
    param([string]$Cloud = 'Bleu')
    if ($Cloud -eq 'BleuCloud') { $Cloud = 'Bleu' }
    $all = Read-LblJson (Join-Path $script:Root 'config/clouds.json')
    if (-not $all.Contains($Cloud)) { throw "Cloud inconnu : $Cloud (valeurs : $($all.Keys -join ', '))" }
    $c = $all[$Cloud]; $c['Name'] = $Cloud
    $c
}

function Get-LblSession { $script:Session.Clone() }

function Set-LblSession {
    <# Déclare l'état de connexion (utilisé par les tests hors ligne et par -Auth Existing). #>
    param([string]$Cloud = 'Bleu', [bool]$Compliance = $true, [bool]$Exchange = $true)
    $script:Session = @{ Cloud = $Cloud; Compliance = $Compliance; Exchange = $Exchange }
}

function Test-LblCommand([string]$Name) { [bool](Get-Command $Name -ErrorAction SilentlyContinue) }

#endregion

#region Connexion

function Connect-LblTenant {
    <#
    .SYNOPSIS
        Ouvre Exchange Online PowerShell (groupe pilote, contrôles) puis Security & Compliance PowerShell (étiquettes).
    .DESCRIPTION
        -Auth Existing réutilise les sessions déjà ouvertes dans la console.
        -EnableSearchOnlySession est requis pour relancer une simulation d'étiquetage automatique.
        Sur Bleu, les URI de connexion viennent de config/clouds.json et peuvent être remplacées
        par -ComplianceConnectionUri / -ExchangeConnectionUri.
    #>
    [CmdletBinding()]
    param(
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
        [switch]$EnableSearchOnlySession
    )
    $c = Get-LblCloud $Cloud
    if ($ComplianceConnectionUri) { $c.compliance.connectionUri = $ComplianceConnectionUri; $c.compliance.verified = $true }
    if ($ExchangeConnectionUri) { $c.exchange.connectionUri = $ExchangeConnectionUri; $c.exchange.verified = $true }

    if ($Auth -eq 'Existing') {
        $compliance = Test-LblCommand 'Get-Label'
        $exchange = Test-LblCommand 'Get-IRMConfiguration'
        if (-not $compliance) { throw 'Aucune session Security & Compliance ouverte (Get-Label introuvable). Lancez Connect-IPPSSession ou utilisez -Auth Interactive.' }
        Set-LblSession -Cloud $c.Name -Compliance $compliance -Exchange $exchange
        Write-Host "Sessions existantes réutilisées — conformité : oui, Exchange : $(if ($exchange) { 'oui' } else { 'non' })"
        return
    }

    $module = Get-Module ExchangeOnlineManagement -ListAvailable | Sort-Object Version -Descending | Select-Object -First 1
    if (-not $module) { throw 'Module ExchangeOnlineManagement absent : Install-Module ExchangeOnlineManagement -MinimumVersion 3.4 -Scope CurrentUser' }
    Import-Module $module -ErrorAction Stop

    $authParams = @{}
    switch ($Auth) {
        'Interactive' {
            if ($UserPrincipalName) { $authParams.UserPrincipalName = $UserPrincipalName }
            if ($DisableWAM) { $authParams.DisableWAM = $true }
        }
        'Certificate' {
            if (-not ($AppId -and $CertificateThumbprint -and $Organization)) { throw '-Auth Certificate exige -AppId, -CertificateThumbprint et -Organization.' }
            $authParams.AppId = $AppId; $authParams.CertificateThumbprint = $CertificateThumbprint; $authParams.Organization = $Organization
        }
    }

    foreach ($svc in 'exchange', 'compliance') {
        if (-not $c[$svc].verified -and $c.Name -ne 'Global') { Write-Warning "[$($c.Name) / $svc] $($c[$svc].note)" }
    }

    $exchange = $false
    if (-not $SkipExchange) {
        $p = @{ ShowBanner = $false } + $authParams
        if ($c.Name -ne 'Global') { $p.ConnectionUri = $c.exchange.connectionUri; $p.AzureADAuthorizationEndpointUri = $c.exchange.authorizationEndpointUri }
        try { Connect-ExchangeOnline @p -ErrorAction Stop; $exchange = $true }
        catch { Write-Warning "Connexion Exchange Online impossible : $($_.Exception.Message). Le groupe pilote et le contrôle du chiffrement seront ignorés." }
    }

    $p = @{} + $authParams
    # Exigé pour lancer ou relancer une simulation d'étiquetage automatique depuis PowerShell
    if ($EnableSearchOnlySession) { $p.EnableSearchOnlySession = $true }
    if ($c.Name -ne 'Global') { $p.ConnectionUri = $c.compliance.connectionUri; $p.AzureADAuthorizationEndpointUri = $c.compliance.authorizationEndpointUri }
    try { Connect-IPPSSession @p -ErrorAction Stop }
    catch {
        throw "Connexion Security & Compliance impossible sur $($c.Name) ($($c.compliance.connectionUri)) : $($_.Exception.Message). Vérifiez l'URI auprès de Bleu et relancez avec -ComplianceConnectionUri."
    }
    Set-LblSession -Cloud $c.Name -Compliance $true -Exchange $exchange
}

#endregion

#region Résolution des marqueurs

function Resolve-LblValue {
    <#
        Remplace dans une définition :
          {{organizationDomain}}  par le domaine de l'organisation (droits du chiffrement par modèle) ;
          {{group:Nom}}           par l'adresse SMTP du groupe (portée de la stratégie) ;
          {{label:Nom}}           par le GUID de l'étiquette (étiquette par défaut de la stratégie).
    #>
    param($Value, [hashtable]$Context)
    if ($Value -is [System.Collections.IDictionary]) {
        $h = [ordered]@{}
        foreach ($k in $Value.Keys) { $h[$k] = Resolve-LblValue $Value[$k] $Context }
        return $h
    }
    if ($Value -is [System.Collections.IList]) { return , @($Value | ForEach-Object { Resolve-LblValue $_ $Context }) }
    if ($Value -isnot [string]) { return $Value }

    $s = $Value
    if ($s -match '\{\{organizationDomain\}\}') {
        if (-not $Context.OrganizationDomain) { throw 'Le marqueur {{organizationDomain}} exige -OrganizationDomain (par exemple contoso.fr).' }
        $s = $s -replace '\{\{organizationDomain\}\}', $Context.OrganizationDomain
    }
    $s = [regex]::Replace($s, '\{\{label:([^}]+)\}\}', {
            param($m)
            $n = $m.Groups[1].Value
            if ($Context.Labels -and $Context.Labels.Contains($n)) { $Context.Labels[$n] } else { throw "Étiquette introuvable ou non publiée : $n" }
        })
    [regex]::Replace($s, '\{\{group:([^}]+)\}\}', {
            param($m)
            $n = $m.Groups[1].Value
            if ($Context.Groups.Contains($n)) { $Context.Groups[$n] } else { throw "Groupe introuvable : $n" }
        })
}

function Test-LblUsesMarker {
    param($Definition, [string]$Marker)
    ($Definition | ConvertTo-Json -Depth 20 -Compress) -match [regex]::Escape($Marker)
}

function ConvertTo-LblLabelParameter {
    <# Définition JSON résolue → paramètres de New-Label / Set-Label. #>
    param([System.Collections.IDictionary]$Definition, [switch]$ForUpdate)
    $p = @{}
    foreach ($k in $Definition.Keys) {
        $v = $Definition[$k]
        if ($k -eq 'ContentType' -and $v -is [System.Collections.IList]) { $v = $v -join ', ' }
        if ($k -eq 'AdvancedSettings') { $v = [hashtable]$v }
        $p[$k] = $v
    }
    if ($ForUpdate) { $p.Remove('Name'); $p.Remove('ParentId') }
    $p
}

#endregion

#region Contrôles

function Get-LblEncryptionState {
    <# $true / $false si Exchange est connecté (Get-IRMConfiguration), $null sinon. #>
    if (-not (Test-LblCommand 'Get-IRMConfiguration')) { return $null }
    try { [bool](Get-IRMConfiguration -ErrorAction Stop).AzureRMSLicensingEnabled } catch { $null }
}

function Get-LblGroup {
    param([string]$Name)
    if (-not (Test-LblCommand 'Get-DistributionGroup')) { return $null }
    try { Get-DistributionGroup -Identity $Name -ErrorAction Stop } catch { $null }
}

function Get-LblLabelIndex {
    $idx = @{}
    foreach ($l in @(Get-Label -ErrorAction Stop)) { if ($l.Name) { $idx[$l.Name] = $l } }
    $idx
}

function Get-LblPolicyIndex {
    $idx = @{}
    foreach ($p in @(Get-LabelPolicy -ErrorAction Stop)) { if ($p.Name) { $idx[$p.Name] = $p } }
    $idx
}

function Test-LblTenant {
    <#
    .SYNOPSIS
        Contrôles en lecture seule avant le déploiement. Retourne une ligne par contrôle (OK, À vérifier, Échec).
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$ProfilePath, [string]$OrganizationDomain)
    $prof = Read-LblJson $ProfilePath
    $root = Split-Path (Split-Path $ProfilePath -Parent) -Parent
    $defs = @($prof.labels | ForEach-Object { Read-LblJson (Join-Path $root $_) })
    $needsEncryption = [bool]($defs | Where-Object { $_.EncryptionEnabled })
    $out = [System.Collections.Generic.List[object]]::new()

    if (-not (Test-LblCommand 'Get-Label')) {
        $out.Add((New-LblResult 'Session' 'Security & Compliance' 'Échec' 'Get-Label introuvable : aucune session ouverte'))
        return $out
    }
    try {
        $labels = Get-LblLabelIndex
        $lab = @($labels.Keys | Where-Object { $_ -like "$script:LabelPrefix*" })
        $out.Add((New-LblResult 'Étiquettes' 'Lecture' 'OK' "$($labels.Count) étiquette(s) dans le tenant, dont $($lab.Count) du lab"))
    } catch {
        $out.Add((New-LblResult 'Étiquettes' 'Lecture' 'Échec' "Lecture refusée : $($_.Exception.Message). Rôle attendu : Administrateur de la conformité ou Administrateur de la protection des informations."))
        return $out
    }
    try {
        $pols = Get-LblPolicyIndex
        $policyName = (Read-LblJson (Join-Path $root $prof.policy)).Name
        $state = if ($pols.Contains($policyName)) { 'existe déjà' } else { 'absente' }
        $out.Add((New-LblResult 'Stratégie' $policyName 'OK' "$($pols.Count) stratégie(s) d'étiquettes dans le tenant ; $policyName $state"))
    } catch {
        $out.Add((New-LblResult 'Stratégie' 'Lecture' 'Échec' $_.Exception.Message))
    }

    if (-not (Test-LblCommand 'Get-DistributionGroup')) {
        $out.Add((New-LblResult 'Session' 'Exchange Online' 'À vérifier' 'Non connecté : groupe pilote, domaine et chiffrement non contrôlés'))
    } else {
        $out.Add((New-LblResult 'Session' 'Exchange Online' 'OK' 'Connecté'))
        $g = Get-LblGroup $prof.pilotGroup.displayName
        if (-not $g) {
            $a = if ($prof.pilotGroup.create) { 'À vérifier' } else { 'Échec' }
            $out.Add((New-LblResult 'Groupe' $prof.pilotGroup.displayName $a 'Absent (créé par le déploiement si « create » vaut true)'))
        } else {
            $members = @()
            if (Test-LblCommand 'Get-DistributionGroupMember') { $members = @(Get-DistributionGroupMember -Identity $g.PrimarySmtpAddress -ResultSize Unlimited -ErrorAction SilentlyContinue) }
            $a = if ($g.RecipientTypeDetails -eq 'MailUniversalSecurityGroup') { 'OK' } else { 'À vérifier' }
            $out.Add((New-LblResult 'Groupe' $prof.pilotGroup.displayName $a "$($g.PrimarySmtpAddress) — $($g.RecipientTypeDetails) — $($members.Count) membre(s)"))
            if ($members.Count -eq 0) { $out.Add((New-LblResult 'Groupe' 'Membres' 'À vérifier' 'Ajoutez les comptes de test au groupe pilote')) }
        }
        if ($OrganizationDomain -and (Test-LblCommand 'Get-AcceptedDomain')) {
            $ok = [bool](@(Get-AcceptedDomain) | Where-Object { $_.DomainName -eq $OrganizationDomain })
            $out.Add((New-LblResult 'Domaine' $OrganizationDomain $(if ($ok) { 'OK' } else { 'Échec' }) $(if ($ok) { 'Domaine accepté' } else { 'Domaine inconnu du tenant' })))
        }
        $enc = Get-LblEncryptionState
        if ($needsEncryption) {
            $a = if ($enc) { 'OK' } elseif ($enc -eq $false) { 'Échec' } else { 'À vérifier' }
            $d = if ($enc) { 'Azure Rights Management actif (AzureRMSLicensingEnabled)' } else { "Chiffrement non actif : activez Azure RMS ou utilisez le profil marquage-seul" }
            $out.Add((New-LblResult 'Chiffrement' 'Azure Rights Management' $a $d))
        }
        if (Test-LblCommand 'Get-AdminAuditLogConfig') {
            $audit = [bool](Get-AdminAuditLogConfig).UnifiedAuditLogIngestionEnabled
            $out.Add((New-LblResult 'Audit' 'Journal d''audit unifié' $(if ($audit) { 'OK' } else { 'À vérifier' }) $(if ($audit) { 'Activé' } else { 'Désactivé : les exercices de suivi ne produiront pas de traces' })))
        }
    }
    if ($needsEncryption -and -not $OrganizationDomain) {
        $out.Add((New-LblResult 'Domaine' '{{organizationDomain}}' 'À vérifier' 'Le profil chiffre pour le domaine de l''organisation : fournissez -OrganizationDomain'))
    }
    $out
}

#endregion

#region Déploiement

function Deploy-LblGroup {
    [CmdletBinding(SupportsShouldProcess)]
    param([System.Collections.IDictionary]$Group, [hashtable]$Context)
    $name = $Group.displayName
    if (-not (Test-LblCommand 'Get-DistributionGroup')) {
        $Context.Groups[$name] = $name
        return New-LblResult 'Groupe' $name 'Ignoré' 'Exchange non connecté : le groupe doit exister (groupe de sécurité à extension messagerie)'
    }
    $g = Get-LblGroup $name
    if ($g) {
        $Context.Groups[$name] = [string]$g.PrimarySmtpAddress
        $d = "$($g.PrimarySmtpAddress) ($($g.RecipientTypeDetails))"
        if ($g.RecipientTypeDetails -ne 'MailUniversalSecurityGroup') { $d += ' — un groupe de sécurité à extension messagerie est recommandé' }
        return New-LblResult 'Groupe' $name 'Existant' $d
    }
    if (-not $Group.create) { throw "Groupe pilote absent : $name (create = false)" }
    if ($PSCmdlet.ShouldProcess($name, 'Créer le groupe de sécurité à extension messagerie')) {
        $alias = if ($Group.alias) { $Group.alias } else { ($name -replace '[^A-Za-z0-9-]', '').ToLower() }
        $new = New-DistributionGroup -Name $name -DisplayName $name -Alias $alias -Type Security -Notes $Group.description -ErrorAction Stop
        $Context.Groups[$name] = [string]$new.PrimarySmtpAddress
        return New-LblResult 'Groupe' $name 'Créé' "$($new.PrimarySmtpAddress) — ajoutez les comptes de test"
    }
    $Context.Groups[$name] = "$($Group.alias)@(domaine par défaut)"
    New-LblResult 'Groupe' $name 'À créer' 'Groupe de sécurité à extension messagerie'
}

function Deploy-LblLabel {
    [CmdletBinding(SupportsShouldProcess)]
    param([System.Collections.IDictionary]$Definition, [hashtable]$Context, [hashtable]$Existing, [switch]$UpdateExisting)
    $name = $Definition.Name
    if (-not $name.StartsWith($script:LabelPrefix)) { return New-LblResult 'Étiquette' $name 'Échec' "Le nom doit commencer par $script:LabelPrefix" }
    if ($Definition.EncryptionEnabled -and $Context.EncryptionAvailable -eq $false) {
        return New-LblResult 'Étiquette' $name 'Ignoré' 'Chiffrement non actif sur le tenant : étiquette non créée (profil marquage-seul ou activation d''Azure RMS)'
    }
    if ($Definition.ParentId -and -not $Context.Available.Contains($Definition.ParentId)) {
        return New-LblResult 'Étiquette' $name 'Échec' "Étiquette parente absente : $($Definition.ParentId)"
    }
    $resolved = Resolve-LblValue (Copy-LblObject $Definition) $Context
    $parent = if ($Definition.ParentId) { " (sous $($Definition.ParentId))" } else { '' }

    if ($Existing.Contains($name)) {
        $null = $Context.Available.Add($name)
        if (-not $UpdateExisting) { return New-LblResult 'Étiquette' $name 'Existant' "Non modifiée$parent" }
        if ($PSCmdlet.ShouldProcess($name, 'Mettre à jour l''étiquette')) {
            $p = ConvertTo-LblLabelParameter $resolved -ForUpdate
            Set-Label -Identity $name @p -ErrorAction Stop
            return New-LblResult 'Étiquette' $name 'Mis à jour' $parent.Trim()
        }
        return New-LblResult 'Étiquette' $name 'À mettre à jour' $parent.Trim()
    }
    if ($PSCmdlet.ShouldProcess($name, 'Créer l''étiquette')) {
        $p = ConvertTo-LblLabelParameter $resolved
        $null = New-Label @p -ErrorAction Stop
        $null = $Context.Available.Add($name)
        return New-LblResult 'Étiquette' $name 'Créé' "$($Definition.DisplayName)$parent"
    }
    $null = $Context.Available.Add($name)
    New-LblResult 'Étiquette' $name 'À créer' "$($Definition.DisplayName)$parent"
}

function Deploy-LblPolicy {
    [CmdletBinding(SupportsShouldProcess)]
    param([System.Collections.IDictionary]$Definition, [string[]]$Labels, [hashtable]$Context, [hashtable]$Existing, [switch]$UpdateExisting)
    $name = $Definition.Name
    if (-not $name.StartsWith($script:PolicyPrefix)) { return New-LblResult 'Stratégie' $name 'Échec' "Le nom doit commencer par $script:PolicyPrefix" }
    $locations = @($Definition.ExchangeLocation)
    if (-not $locations -or ($locations | Where-Object { $_ -match '^\s*All\s*$' })) {
        return New-LblResult 'Stratégie' $name 'Échec' 'Portée refusée : la stratégie doit cibler un groupe pilote, jamais « All »'
    }
    if (-not $Labels) { return New-LblResult 'Stratégie' $name 'Échec' 'Aucune étiquette à publier' }
    foreach ($ref in [regex]::Matches(($Definition | ConvertTo-Json -Depth 10 -Compress), '\{\{label:([^}]+)\}\}')) {
        if ($Labels -notcontains $ref.Groups[1].Value) {
            return New-LblResult 'Stratégie' $name 'Échec' "Étiquette par défaut non publiée par la stratégie : $($ref.Groups[1].Value)"
        }
    }
    $r = Resolve-LblValue (Copy-LblObject $Definition) $Context
    $scope = @($r.ExchangeLocation) -join ', '

    if ($Existing.Contains($name)) {
        if (-not $UpdateExisting) { return New-LblResult 'Stratégie' $name 'Existant' 'Non modifiée' }
        $current = @($Existing[$name].Labels | ForEach-Object { "$_" })
        $missing = @($Labels | Where-Object { $current -notcontains $_ })
        if ($PSCmdlet.ShouldProcess($name, 'Mettre à jour la stratégie')) {
            $p = @{ Identity = $name; ErrorAction = 'Stop' }
            if ($missing) { $p.AddLabels = $missing }
            if ($r.AdvancedSettings) { $p.AdvancedSettings = [hashtable]$r.AdvancedSettings }
            if ($r.Settings) { $p.Settings = [hashtable]$r.Settings }
            Set-LabelPolicy @p
            return New-LblResult 'Stratégie' $name 'Mis à jour' "Étiquettes ajoutées : $(if ($missing) { $missing -join ', ' } else { 'aucune' })"
        }
        return New-LblResult 'Stratégie' $name 'À mettre à jour' "Étiquettes à ajouter : $(if ($missing) { $missing -join ', ' } else { 'aucune' })"
    }
    if ($PSCmdlet.ShouldProcess($name, "Créer la stratégie pour $scope")) {
        $p = @{ Name = $name; Labels = $Labels; ExchangeLocation = @($r.ExchangeLocation); ErrorAction = 'Stop' }
        if ($r.Comment) { $p.Comment = $r.Comment }
        if ($r.Settings) { $p.Settings = [hashtable]$r.Settings }
        if ($r.AdvancedSettings) { $p.AdvancedSettings = [hashtable]$r.AdvancedSettings }
        $null = New-LabelPolicy @p
        return New-LblResult 'Stratégie' $name 'Créé' "$($Labels.Count) étiquette(s) publiées à $scope"
    }
    New-LblResult 'Stratégie' $name 'À créer' "$($Labels.Count) étiquette(s) publiées à $scope"
}

function Invoke-LblDeployment {
    <#
    .SYNOPSIS
        Déploie un profil : groupe pilote, étiquettes (dans l'ordre du profil, parents d'abord), stratégie de publication.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string]$ProfilePath,
        [string]$OrganizationDomain,
        [switch]$UpdateExisting,
        [switch]$SkipEncryptionCheck
    )
    $prof = Read-LblJson $ProfilePath
    $root = Split-Path (Split-Path $ProfilePath -Parent) -Parent
    $defs = @($prof.labels | ForEach-Object { Read-LblJson (Join-Path $root $_) })
    $policy = Read-LblJson (Join-Path $root $prof.policy)
    $results = [System.Collections.Generic.List[object]]::new()

    $ctx = @{
        OrganizationDomain  = $OrganizationDomain
        Groups              = @{}
        Labels              = @{}
        Available           = [System.Collections.Generic.HashSet[string]]::new()
        EncryptionAvailable = $null
    }

    $needsDomain = [bool]($defs | Where-Object { Test-LblUsesMarker $_ '{{organizationDomain}}' })
    if ($needsDomain -and -not $OrganizationDomain) {
        $results.Add((New-LblResult 'Contrôle' 'OrganizationDomain' 'Échec' 'Le profil chiffre pour le domaine de l''organisation : fournissez -OrganizationDomain'))
        return $results
    }
    if ($needsDomain -and (Test-LblCommand 'Get-AcceptedDomain')) {
        if (-not (@(Get-AcceptedDomain) | Where-Object { $_.DomainName -eq $OrganizationDomain })) {
            $results.Add((New-LblResult 'Contrôle' $OrganizationDomain 'Échec' 'Domaine inconnu du tenant (Get-AcceptedDomain)'))
            return $results
        }
    }
    if (-not $SkipEncryptionCheck -and ($defs | Where-Object { $_.EncryptionEnabled })) {
        $ctx.EncryptionAvailable = Get-LblEncryptionState
        $d = switch ($ctx.EncryptionAvailable) { $true { 'Azure RMS actif' } $false { 'Azure RMS inactif : étiquettes chiffrées ignorées' } default { 'Non contrôlé (Exchange non connecté)' } }
        $results.Add((New-LblResult 'Contrôle' 'Chiffrement' $(if ($ctx.EncryptionAvailable -eq $false) { 'À vérifier' } else { 'OK' }) $d))
    }

    try { $results.Add((Deploy-LblGroup -Group $prof.pilotGroup -Context $ctx)) }
    catch { $results.Add((New-LblResult 'Groupe' $prof.pilotGroup.displayName 'Échec' $_.Exception.Message)); return $results }

    $labels = Get-LblLabelIndex
    foreach ($d in $defs) {
        try { $results.Add((Deploy-LblLabel -Definition $d -Context $ctx -Existing $labels -UpdateExisting:$UpdateExisting)) }
        catch { $results.Add((New-LblResult 'Étiquette' $d.Name 'Échec' $_.Exception.Message)) }
    }

    $publish = @($defs.Name | Where-Object { $ctx.Available.Contains($_) })
    # GUID des étiquettes publiées, pour l'étiquette par défaut ({{label:Nom}})
    $after = Get-LblLabelIndex
    foreach ($n in $publish) { $ctx.Labels[$n] = if ($after.Contains($n)) { "$($after[$n].Guid)" } else { "<GUID de $n à la création>" } }
    try { $results.Add((Deploy-LblPolicy -Definition $policy -Labels $publish -Context $ctx -Existing (Get-LblPolicyIndex) -UpdateExisting:$UpdateExisting)) }
    catch { $results.Add((New-LblResult 'Stratégie' $policy.Name 'Échec' $_.Exception.Message)) }
    $results
}

function Remove-LblDeployment {
    <#
    .SYNOPSIS
        Retire le lab : stratégie d'abord, puis étiquettes (sous-étiquettes avant parents). Groupe pilote avec -RemoveGroup.
        -Keep : étiquettes à conserver (publiées par la stratégie d'un autre lab).
    .NOTES
        La suppression d'une stratégie se propage en arrière-plan : si une étiquette est encore considérée comme
        publiée, Remove-Label échoue. Relancez simplement plus tard.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)][string]$ProfilePath, [switch]$RemoveGroup, [string[]]$Keep = @())
    $prof = Read-LblJson $ProfilePath
    $root = Split-Path (Split-Path $ProfilePath -Parent) -Parent
    $defs = @($prof.labels | ForEach-Object { Read-LblJson (Join-Path $root $_) })
    $policy = Read-LblJson (Join-Path $root $prof.policy)
    $results = [System.Collections.Generic.List[object]]::new()

    $pols = Get-LblPolicyIndex
    if ($pols.Contains($policy.Name) -and $policy.Name.StartsWith($script:PolicyPrefix)) {
        if ($PSCmdlet.ShouldProcess($policy.Name, 'Supprimer la stratégie')) {
            try { Remove-LabelPolicy -Identity $policy.Name -Confirm:$false -ErrorAction Stop; $results.Add((New-LblResult 'Stratégie' $policy.Name 'Supprimé' 'Propagation en arrière-plan')) }
            catch { $results.Add((New-LblResult 'Stratégie' $policy.Name 'Échec' $_.Exception.Message)) }
        } else { $results.Add((New-LblResult 'Stratégie' $policy.Name 'À supprimer' '')) }
    } else { $results.Add((New-LblResult 'Stratégie' $policy.Name 'Absent' '')) }

    $labels = Get-LblLabelIndex
    # Sous-étiquettes d'abord : une étiquette parente ne peut pas être supprimée tant qu'elle a des enfants
    $ordered = @($defs | Where-Object { $_.ParentId }) + @($defs | Where-Object { -not $_.ParentId })
    foreach ($d in $ordered) {
        if (-not $d.Name.StartsWith($script:LabelPrefix)) { continue }
        if ($Keep -contains $d.Name) { $results.Add((New-LblResult 'Étiquette' $d.Name 'Conservé' 'Publiée par une autre stratégie (autre lab)')); continue }
        if (-not $labels.Contains($d.Name)) { $results.Add((New-LblResult 'Étiquette' $d.Name 'Absent' '')); continue }
        if ($PSCmdlet.ShouldProcess($d.Name, 'Supprimer l''étiquette')) {
            try { Remove-Label -Identity $d.Name -Confirm:$false -ErrorAction Stop; $results.Add((New-LblResult 'Étiquette' $d.Name 'Supprimé' '')) }
            catch { $results.Add((New-LblResult 'Étiquette' $d.Name 'Échec' "$($_.Exception.Message) — relancez après propagation de la suppression de la stratégie")) }
        } else { $results.Add((New-LblResult 'Étiquette' $d.Name 'À supprimer' '')) }
    }

    if ($RemoveGroup) {
        $g = Get-LblGroup $prof.pilotGroup.displayName
        if ($g -and $PSCmdlet.ShouldProcess($prof.pilotGroup.displayName, 'Supprimer le groupe pilote')) {
            try { Remove-DistributionGroup -Identity $g.PrimarySmtpAddress -Confirm:$false -BypassSecurityGroupManagerCheck -ErrorAction Stop; $results.Add((New-LblResult 'Groupe' $prof.pilotGroup.displayName 'Supprimé' '')) }
            catch { $results.Add((New-LblResult 'Groupe' $prof.pilotGroup.displayName 'Échec' $_.Exception.Message)) }
        } elseif ($g) { $results.Add((New-LblResult 'Groupe' $prof.pilotGroup.displayName 'À supprimer' '')) }
    }
    $results
}

#endregion

#region Inventaire et rapport

function Get-LblInventory {
    <# Photographie des étiquettes et stratégies du lab (preuve de recette). #>
    [CmdletBinding()]
    param()
    $labels = Get-LblLabelIndex
    $byGuid = @{}
    foreach ($l in $labels.Values) { if ($l.Guid) { $byGuid["$($l.Guid)"] = $l.Name } }
    $rows = foreach ($l in $labels.Values | Where-Object { $_.Name -like "$script:LabelPrefix*" } | Sort-Object Priority) {
        $parent = if ($l.ParentId) { if ($byGuid.Contains("$($l.ParentId)")) { $byGuid["$($l.ParentId)"] } else { "$($l.ParentId)" } } else { '' }
        $actions = (@($l.LabelActions) -join ' ')
        [pscustomobject]@{
            Type        = 'Étiquette'
            Name        = $l.Name
            DisplayName = $l.DisplayName
            Parent      = $parent
            Priority    = $l.Priority
            ContentType = "$($l.ContentType)"
            Chiffrement = [bool]($actions -match '"Type":"encrypt"')
            Marquage    = [bool]($actions -match 'applycontentmarking|applywatermarking')
            Guid        = "$($l.Guid)"
        }
    }
    $pols = foreach ($p in (Get-LblPolicyIndex).Values | Where-Object { $_.Name -like "$script:PolicyPrefix*" }) {
        [pscustomobject]@{
            Type        = 'Stratégie'
            Name        = $p.Name
            DisplayName = $p.Name
            Parent      = ''
            Priority    = $p.Priority
            ContentType = (@($p.ExchangeLocation) -join ', ')
            Chiffrement = $null
            Marquage    = $null
            Guid        = "$($p.Guid)"
        }
    }
    @($rows) + @($pols)
}

function Export-LblReport {
    param([object[]]$Results, [string]$Path, [string]$Title = 'Rapport du lab de labellisation', [hashtable]$Metadata = @{})
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add("# $Title"); $lines.Add('')
    $lines.Add("- Date : $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
    foreach ($k in $Metadata.Keys | Sort-Object) { $lines.Add("- ${k} : $($Metadata[$k])") }
    $lines.Add(''); $lines.Add('| Type | Nom | Résultat | Détail |'); $lines.Add('| --- | --- | --- | --- |')
    foreach ($r in $Results) { $lines.Add("| $($r.Type) | $($r.Name) | $($r.Action) | $(($r.Detail -replace '\|', '/')) |") }
    $dir = Split-Path $Path -Parent
    if ($dir -and -not (Test-Path $dir)) { $null = New-Item -ItemType Directory -Path $dir -Force }
    Set-Content -LiteralPath $Path -Value $lines -Encoding utf8
    $Path
}

#endregion

Export-ModuleMember -Function Read-LblJson, Get-LblCloud, Get-LblSession, Set-LblSession, Connect-LblTenant, `
    Resolve-LblValue, ConvertTo-LblLabelParameter, Test-LblTenant, Invoke-LblDeployment, Remove-LblDeployment, `
    Get-LblInventory, Export-LblReport, Deploy-LblLabel, Deploy-LblPolicy, Deploy-LblGroup
