<#
    Vérifications communes aux tests Pester et au test hors ligne.
    Chaque vérification de déploiement est rejouée pour chaque profil de config/profiles sur un faux tenant
    (FakeCompliance.ps1 + FakeAutoLabel.ps1) ; la batterie est rejouée sur un faux client (FakeClient.ps1).
#>
$script:Root = Split-Path $PSScriptRoot -Parent
$script:Domain = 'contoso.fr'
$script:Site = 'https://contoso.sharepoint.fr/sites/LabEtiquetage'
$script:Group = 'grp-lbl-pilote@contoso.fr'

function Get-ScenarioProfiles { @(Get-ChildItem (Join-Path $script:Root 'config/profiles') -Filter *.json | Sort-Object Name) }

function Get-ScenarioContext([string]$ProfilePath) {
    $P = Get-AlbProfile $ProfilePath
    [pscustomobject]@{
        Profile   = $P.Profile; Labels = $P.Labels; Policies = $P.Policies; Packages = $P.Packages; Client = $P.Client
        Encrypted = @($P.Labels | Where-Object { $_.EncryptionEnabled })
        Rules     = @($P.Policies | ForEach-Object { $_.Rules })
    }
}

function New-ScenarioTenant {
    param([bool]$Rms = $true, [bool]$Exchange = $true, [bool]$AutoLabel = $true, [bool]$Audit = $true, $Spo = $true, [string[]]$Groups = @())
    $t = New-FakeTenant -Rms $Rms -Exchange $Exchange -Groups $Groups
    Install-FakeCompliance $t
    Install-FakeAutoLabel $t -AutoLabel $AutoLabel -Audit $Audit -Spo $Spo
    Set-LblSession -Cloud 'Bleu' -Compliance $true -Exchange $Exchange
    $t
}

function Invoke-ScenarioApply {
    <# Même enchaînement que scripts/Deploy-AutoLabeling.ps1 : étiquettes, puis étiquetage automatique. #>
    param([string]$ProfilePath, [hashtable]$Tenant, [switch]$UpdateExisting, [string[]]$Site = @($script:Site), [switch]$WhatIf, [string]$PilotGroupAddress)
    if (-not $Tenant) { $Tenant = New-ScenarioTenant }
    $global:FakeTenant = $Tenant
    $labels = @(Invoke-LblDeployment -ProfilePath $ProfilePath -OrganizationDomain $script:Domain -UpdateExisting:$UpdateExisting -WhatIf:$WhatIf -Confirm:$false)
    $usable = @($labels | Where-Object { $_.Type -eq 'Étiquette' -and $_.Action -in 'Créé', 'Existant', 'Mis à jour', 'À créer', 'À mettre à jour' } | ForEach-Object Name)
    $p = @{ ProfilePath = $ProfilePath; AvailableLabels = $usable; UpdateExisting = $UpdateExisting; WhatIf = [bool]$WhatIf; Confirm = $false }
    if ($Site) { $p.SharePointSiteUrl = $Site }
    if ($PilotGroupAddress) { $p.PilotGroupAddress = $PilotGroupAddress }
    $auto = @(Invoke-AlbDeployment @p)
    [pscustomobject]@{ Tenant = $Tenant; Labels = $labels; Auto = $auto; Results = @($labels) + @($auto) }
}

function New-ScenarioPolicy {
    <# Copie modifiable d'une stratégie du dépôt. #>
    param([string]$Name = 'POL-ALB-C2-DonneesPerso')
    Read-LblJson (Join-Path $script:Root "config/autolabel/$Name.json")
}

function New-ScenarioAlbContext {
    param([hashtable]$Tenant)
    $P = Get-AlbProfile (Join-Path $script:Root 'config/profiles/complet.json')
    $ctx = @{
        Groups = @{ 'GRP-LBL-Pilote' = $script:Group }; SharePointSites = @($script:Site)
        AvailableLabels = [System.Collections.Generic.HashSet[string]]::new([string[]]@($P.Labels.Name))
        LabelDefinitions = @{}; TenantLabels = @{}; Sits = $null
    }
    foreach ($d in $P.Labels) { $ctx.LabelDefinitions[$d.Name] = $d }
    $ctx
}

function Get-ScenarioChecks {
    <# Liste ordonnée de vérifications { Name; Test } exécutables par Pester ou par le test hors ligne. #>
    $checks = [System.Collections.Generic.List[object]]::new()
    $add = { param($n, $s) $checks.Add([pscustomobject]@{ Name = $n; Test = $s }) }

    # --- Configuration (indépendante du tenant) ---
    & $add 'tous les fichiers JSON et XML de config/ sont valides' {
        -not (Get-ChildItem (Join-Path $script:Root 'config') -Recurse -Include *.json, *.xml | Where-Object {
                try { if ($_.Extension -eq '.json') { $null = Get-Content $_.FullName -Raw | ConvertFrom-Json -AsHashtable } else { $null = [xml](Get-Content $_.FullName -Raw) }; $false } catch { $true } })
    }
    & $add 'les profils ne référencent que des fichiers existants' {
        -not (Get-ScenarioProfiles | ForEach-Object {
                $p = Read-LblJson $_.FullName
                @($p.labels) + @($p.policy) + @($p.sensitiveTypes) + @($p.autoLabelPolicies) + @($p.clientAutoLabeling) | Where-Object { $_ -and -not (Test-Path (Join-Path $script:Root "config/$_")) }
            })
    }
    & $add 'chaque étiquette s''appelle LBL-*, porte le nom de son fichier, un nom affiché et une infobulle' {
        -not (Get-ChildItem (Join-Path $script:Root 'config/labels') -Filter *.json | Where-Object {
                $l = Read-LblJson $_.FullName
                -not ($l.Name -like 'LBL-*' -and $l.Name -eq $_.BaseName -and $l.DisplayName -and $l.Tooltip -and $l.ContentType)
            })
    }
    & $add 'la stratégie de publication s''appelle POL-LBL-* et ne cible jamais « All »' {
        -not (Get-ChildItem (Join-Path $script:Root 'config/policies') -Filter *.json | Where-Object {
                $p = Read-LblJson $_.FullName
                -not ($p.Name -like 'POL-LBL-*') -or -not $p.ExchangeLocation -or (@($p.ExchangeLocation) -match '^\s*All\s*$')
            })
    }
    & $add 'la stratégie de publication garde une étiquette par défaut (C1) : contournement documenté du conflit étiquetage obligatoire / étiquetage automatique' {
        $p = Read-LblJson (Join-Path $script:Root 'config/policies/POL-LBL-Pilote.json')
        $p.Settings.mandatory -eq 'true' -and $p.Settings.defaultlabelid -eq '{{label:LBL-C1}}'
    }
    & $add 'chaque stratégie automatique porte le nom de son fichier, est en simulation et passe les garde-fous (site et groupe fournis)' {
        $ctx = @{ Groups = @{ 'GRP-LBL-Pilote' = $script:Group }; SharePointSites = @($script:Site) }
        -not (Get-ChildItem (Join-Path $script:Root 'config/autolabel') -Filter *.json | Where-Object {
                $d = Read-LblJson $_.FullName
                $r = (Resolve-AlbPolicy $d $ctx).Definition
                $d.Name -ne $_.BaseName -or $d.Mode -ne 'TestWithoutNotifications' -or @(Test-AlbPolicyDefinition $r).Count -gt 0
            })
    }
    & $add 'chaque stratégie automatique applique une sous-étiquette du dépôt (jamais une parente) ; l''étiquette de repli ne chiffre pas' {
        $labels = @{}; foreach ($f in Get-ChildItem (Join-Path $script:Root 'config/labels') -Filter *.json) { $l = Read-LblJson $f.FullName; $labels[$l.Name] = $l }
        $parents = @($labels.Values | Where-Object { $_.ParentId } | ForEach-Object { $_.ParentId })
        -not (Get-ChildItem (Join-Path $script:Root 'config/autolabel') -Filter *.json | Where-Object {
                $d = Read-LblJson $_.FullName
                $t = @($d.ApplySensitivityLabel, $d.FallbackLabel) | Where-Object { $_ }
                ($t | Where-Object { -not $labels.ContainsKey($_) -or $parents -contains $_ }) -or ($d.FallbackLabel -and $labels[$d.FallbackLabel].EncryptionEnabled)
            })
    }
    & $add 'conditions Office : étiquettes présentes dans chaque profil, jamais parentes, mode Recommend ou Automatic' {
        -not (Get-ScenarioProfiles | ForEach-Object {
                $c = Get-ScenarioContext $_.FullName
                $names = @($c.Labels.Name); $parents = @($c.Labels | Where-Object { $_.ParentId } | ForEach-Object { $_.ParentId })
                $c.Client.conditions | Where-Object { $names -notcontains $_.label -or $parents -contains $_.label -or $_.mode -notin 'Recommend', 'Automatic' -or -not $_.sensitiveTypes }
            })
    }
    & $add 'type sensible personnalisé : paquet LAB-ALB*, types « LAB - … », version, recommendedConfidence, une seule capture par regex' {
        $ok = $true
        foreach ($f in Get-ChildItem (Join-Path $script:Root 'config/sit') -Filter *.xml) {
            $pk = Read-AlbRulePackage $f.FullName
            $null = ConvertFrom-FakeRulePack (ConvertTo-AlbRulePackageBytes $pk.Text)
            if (-not $pk.Name.StartsWith('LAB-ALB') -or -not $pk.Entities -or ($pk.Entities | Where-Object { -not $_.StartsWith('LAB - ') }) -or -not $pk.Version) { $ok = $false }
        }
        $ok
    }
    & $add 'le paquet de règles est envoyé en Unicode (UTF-16 LE avec BOM) et déclare utf-16' {
        $pk = Read-AlbRulePackage (Join-Path $script:Root 'config/sit/SIT-LAB-CodeProjet.xml')
        $b = ConvertTo-AlbRulePackageBytes $pk.Text
        $b[0] -eq 0xFF -and $b[1] -eq 0xFE -and $pk.Text -match 'encoding="utf-16"'
    }
    & $add 'aucune donnée propre à un tenant dans config/ (JSON) ; aucune adresse de site dans les stratégies' {
        -not (Get-ChildItem (Join-Path $script:Root 'config') -Recurse -Filter *.json |
                Select-String -Pattern '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}|@[\w-]+\.[\w.-]+') -and
        -not (Get-ChildItem (Join-Path $script:Root 'config/autolabel') -Filter *.json | Select-String -Pattern 'https?://')
    }
    & $add 'le profil marquage-seul ne chiffre rien' {
        $p = Join-Path $script:Root 'config/profiles/marquage-seul.json'
        (Test-Path $p) -and (Get-ScenarioContext $p).Encrypted.Count -eq 0
    }
    & $add 'documents d''essai et matrice attendue cohérents (fichiers présents, étiquettes du dépôt)' {
        $e = Get-Content (Join-Path $script:Root 'tests/documents/attendus.json') -Raw | ConvertFrom-Json
        $labels = @(Get-ChildItem (Join-Path $script:Root 'config/labels') -Filter *.json | ForEach-Object BaseName)
        $missing = @($e.documents | Where-Object { -not (Test-Path (Join-Path $script:Root "tests/documents/$($_.fichier)")) })
        $refs = @($e.documents | ForEach-Object { $_.client.etiquette; $_.service.etiquette; $_.service.repli }) + @($e.courriels | ForEach-Object { $_.etiquette; $_.repli }) | Where-Object { $_ }
        $missing.Count -eq 0 -and -not ($refs | Where-Object { $labels -notcontains $_ }) -and (Test-Path (Join-Path $script:Root 'tests/documents/Courriels.md'))
    }
    & $add 'documents d''essai : chaque document déclenche exactement les types attendus (faux client)' {
        $expect = @{
            'Note-de-service.docx'           = ''
            'Fiche-client.docx'              = 'Credit Card Number=1;International Banking Account Number (IBAN)=1'
            'Dossier-salarie.docx'           = 'France Passport Number=1;France Social Security Number (INSEE)=1'
            'Compte-rendu-projet-ORION.docx' = 'LAB - Code projet sensible=1'
            'Export-RH.xlsx'                 = 'France Social Security Number (INSEE)=12'
            'Comite-strategique-ORION.pptx'  = 'LAB - Code projet sensible=1'
        }
        $bad = foreach ($k in $expect.Keys) {
            $c = Get-FakeSensitiveTypes (Get-FakeDocumentText (Join-Path $script:Root "tests/documents/$k"))
            $s = (@($c.Keys | Sort-Object | ForEach-Object { "$_=$($c[$_])" }) -join ';')
            if ($s -ne $expect[$k]) { "$k : $s" }
        }
        -not $bad
    }

    # --- Déploiement, pour chaque profil ---
    foreach ($pf in Get-ScenarioProfiles) {
        $path = $pf.FullName; $n = $pf.BaseName
        $bind = { param($sb) [scriptblock]::Create("`$ProfilePath = '$($path -replace "'", "''")'`n" + $sb.ToString()) }

        & $add "[$n] simulation : aucune écriture, aucun échec, stratégies et règles « À créer »" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath -WhatIf
                (Get-FakeWrites $s.Tenant).Count -eq 0 -and -not ($s.Results | Where-Object Action -eq 'Échec') -and
                @($s.Auto | Where-Object { $_.Type -eq 'Stratégie auto' -and $_.Action -eq 'À créer' }).Count -eq (Get-ScenarioContext $ProfilePath).Policies.Count -and
                @($s.Auto | Where-Object { $_.Type -eq 'Type sensible' -and $_.Action -eq 'À créer' }).Count -eq 1
            })
        & $add "[$n] application : aucun échec ; type personnalisé importé ; stratégies en simulation (TestWithoutNotifications)" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath; $c = Get-ScenarioContext $ProfilePath
                -not ($s.Results | Where-Object Action -eq 'Échec') -and $s.Tenant.Sits.Contains('LAB - Code projet sensible') -and
                $s.Tenant.AutoPolicies.Count -eq $c.Policies.Count -and -not ($s.Tenant.AutoPolicies.Values | Where-Object Mode -ne 'TestWithoutNotifications')
            })
        & $add "[$n] application : toutes les règles créées et rattachées à leur stratégie" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath; $c = Get-ScenarioContext $ProfilePath
                $ok = $s.Tenant.AutoRules.Count -eq $c.Rules.Count
                foreach ($d in $c.Policies) { foreach ($r in $d.Rules) { if ($s.Tenant.AutoRules[$r.Name].ParentPolicyName -ne $d.Name) { $ok = $false } } }
                $ok
            })
        & $add "[$n] application : portée limitée au groupe pilote (Exchange, OneDrive) et au site du lab (SharePoint)" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath
                $grp = $s.Tenant.Groups['GRP-LBL-Pilote'].PrimarySmtpAddress
                -not ($s.Tenant.AutoPolicies.Values | Where-Object {
                        ($_.ExchangeLocation -and (@($_.ExchangeSenderMemberOf) -join ',') -ne $grp) -or
                        ($_.OneDriveLocation -and (@($_.OneDriveSharedByMemberOf) -join ',') -ne $grp) -or
                        ($_.SharePointLocation -and (@($_.SharePointLocation) -join ',') -ne $script:Site)
                    })
            })
        & $add "[$n] application : étiquette appliquée = cible de la stratégie si elle existe, sinon étiquette de repli" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath; $c = Get-ScenarioContext $ProfilePath
                $names = @($c.Labels.Name)
                -not ($c.Policies | Where-Object {
                        $want = if ($names -contains $_.ApplySensitivityLabel) { $_.ApplySensitivityLabel } else { $_.FallbackLabel }
                        $s.Tenant.AutoPolicies[$_.Name].ApplySensitivityLabel -ne $want
                    })
            })
        & $add "[$n] sans site SharePoint : emplacement et règles SharePoint absents, signalés, sans échec" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath -Site @()
                -not ($s.Results | Where-Object Action -eq 'Échec') -and ($s.Auto | Where-Object { $_.Name -eq 'SharePoint' -and $_.Action -eq 'Ignoré' }) -and
                -not ($s.Tenant.AutoPolicies.Values | Where-Object { @($_.SharePointLocation) }) -and -not ($s.Tenant.AutoRules.Values | Where-Object Workload -eq 'SharePoint')
            })
        & $add "[$n] second passage : aucune écriture" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath
                $before = (Get-FakeWrites $s.Tenant).Count
                $r = (Invoke-ScenarioApply $ProfilePath -Tenant $s.Tenant).Results
                (Get-FakeWrites $s.Tenant).Count -eq $before -and -not ($r | Where-Object Action -notin 'Existant', 'OK', 'Ignoré')
            })
        & $add "[$n] -UpdateExisting : met à jour stratégies et règles, sans changer le mode" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath; $c = Get-ScenarioContext $ProfilePath
                $null = Invoke-ScenarioApply $ProfilePath -Tenant $s.Tenant -UpdateExisting
                $sp = @($s.Tenant.Calls | Where-Object Cmd -eq 'Set-AutoSensitivityLabelPolicy')
                $sr = @($s.Tenant.Calls | Where-Object Cmd -eq 'Set-AutoSensitivityLabelRule')
                $sp.Count -eq $c.Policies.Count -and $sr.Count -eq $c.Rules.Count -and -not ($sp | Where-Object { $_.Params.ContainsKey('Mode') }) -and
                -not ($sr | Where-Object { $_.Params.ContainsKey('Name') -or $_.Params.ContainsKey('Workload') })
            })
        & $add "[$n] mode : application refusée avant simulation, puis simulation relancée et application" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath
                $pol = @($s.Tenant.AutoPolicies.Keys)[0]
                $s.Tenant.AutoPolicies[$pol].Mode = 'Disable'
                $r1 = @(Set-AlbPolicyMode -ProfilePath $ProfilePath -Mode Enable -PolicyName $pol -Confirm:$false)
                $r2 = @(Set-AlbPolicyMode -ProfilePath $ProfilePath -Mode Simulation -PolicyName $pol -Confirm:$false)
                $r3 = @(Set-AlbPolicyMode -ProfilePath $ProfilePath -Mode Enable -PolicyName $pol -Confirm:$false)
                $r1[0].Action -eq 'Échec' -and $r2[0].Action -eq 'Simulation' -and $s.Tenant.AutoPolicies[$pol].Simulations -eq 1 -and
                $r3[0].Action -eq 'Activé' -and $s.Tenant.AutoPolicies[$pol].Mode -eq 'Enable'
            })
        & $add "[$n] mode : simulation d'abord (-WhatIf) sans écriture" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath
                $before = (Get-FakeWrites $s.Tenant).Count
                $r = @(Set-AlbPolicyMode -ProfilePath $ProfilePath -Mode Enable -WhatIf)
                (Get-FakeWrites $s.Tenant).Count -eq $before -and -not ($r | Where-Object Action -ne 'À activer')
            })
        & $add "[$n] retrait : règles, stratégies et type personnalisé supprimés, étiquettes conservées" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath; $labels = $s.Tenant.Labels.Count
                $r = Remove-AlbDeployment -ProfilePath $ProfilePath -Confirm:$false
                -not ($r | Where-Object Action -eq 'Échec') -and $s.Tenant.AutoPolicies.Count -eq 0 -and $s.Tenant.AutoRules.Count -eq 0 -and
                -not $s.Tenant.Sits.Contains('LAB - Code projet sensible') -and $s.Tenant.Labels.Count -eq $labels
            })
        & $add "[$n] retrait complet : puis stratégie de publication et étiquettes" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath
                $r = @(Remove-AlbDeployment -ProfilePath $ProfilePath -Confirm:$false) + @(Remove-LblDeployment -ProfilePath $ProfilePath -Confirm:$false)
                -not ($r | Where-Object Action -eq 'Échec') -and $s.Tenant.Labels.Count -eq 0 -and $s.Tenant.Policies.Count -eq 0
            })
        & $add "[$n] étiquettes non supprimables tant qu'une stratégie automatique les utilise" (& $bind {
                $s = Invoke-ScenarioApply $ProfilePath
                [bool](Remove-LblDeployment -ProfilePath $ProfilePath -Confirm:$false | Where-Object Action -eq 'Échec')
            })
        & $add "[$n] contrôle du tenant : aucun échec sur un tenant sain" (& $bind {
                $t = New-ScenarioTenant -Groups 'GRP-LBL-Pilote'
                $t.Members['grp-lbl-pilote@contoso.fr'] = @([pscustomobject]@{ Name = 'test1' })
                $r = @(Test-LblTenant -ProfilePath $ProfilePath -OrganizationDomain 'contoso.fr') + @(Test-AlbTenant -ProfilePath $ProfilePath -SharePointSiteUrl $script:Site)
                -not ($r | Where-Object Action -eq 'Échec') -and ($r | Where-Object { $_.Type -eq 'Conditions Office' })
            })
        & $add "[$n] batterie : conditions Office conformes → tous les tests OK" (& $bind {
                $map = Install-FakeClient $ProfilePath
                $w = Join-Path ([IO.Path]::GetTempPath()) ("bat-" + [guid]::NewGuid().Guid)
                $r = @(Invoke-AlbTestBattery -LabelMap $map -DocumentsPath (Join-Path $script:Root 'tests/documents') -WorkPath $w)
                Remove-Item $w -Recurse -Force
                $r.Count -eq 11 -and -not ($r | Where-Object Statut -eq 'KO') -and @($r | Where-Object Statut -eq 'Ignoré').Count -eq 1
            })
    }

    # --- Garde-fous ---
    $fullPath = Join-Path $script:Root 'config/profiles/complet.json'
    $bindFull = { param($sb) [scriptblock]::Create("`$full = '$($fullPath -replace "'", "''")'`n" + $sb.ToString()) }
    & $add 'garde-fou : une stratégie créée en mode Enable est refusée' {
        $d = New-ScenarioPolicy; $d.Mode = 'Enable'
        [bool](Test-AlbPolicyDefinition (Resolve-AlbPolicy $d (New-ScenarioAlbContext)).Definition | Where-Object { $_ -match 'Mode' })
    }
    & $add 'garde-fou : Exchange « All » sans restriction au groupe pilote est refusé' {
        $d = New-ScenarioPolicy; $d.Remove('ExchangeSenderMemberOf')
        [bool](Test-AlbPolicyDefinition (Resolve-AlbPolicy $d (New-ScenarioAlbContext)).Definition | Where-Object { $_ -match 'Exchange' })
    }
    & $add 'garde-fou : OneDrive « All » sans restriction au groupe pilote est refusé' {
        $d = New-ScenarioPolicy; $d.Remove('OneDriveSharedByMemberOf')
        [bool](Test-AlbPolicyDefinition (Resolve-AlbPolicy $d (New-ScenarioAlbContext)).Definition | Where-Object { $_ -match 'OneDrive' })
    }
    & $add 'garde-fou : SharePoint « All » est refusé' {
        $d = New-ScenarioPolicy; $d.SharePointLocation = @('All')
        [bool](Test-AlbPolicyDefinition (Resolve-AlbPolicy $d (New-ScenarioAlbContext)).Definition | Where-Object { $_ -match 'SharePoint' })
    }
    & $add 'garde-fou : condition réservée à Exchange sur une règle OneDrive refusée' {
        $d = New-ScenarioPolicy; $d.Rules[1].SubjectMatchesPatterns = @('x')
        [bool](Test-AlbPolicyDefinition (Resolve-AlbPolicy $d (New-ScenarioAlbContext)).Definition | Where-Object { $_ -match 'réservées à Exchange' })
    }
    & $add 'garde-fou : préfixes POL-ALB- et RGL-ALB- imposés' {
        $d = New-ScenarioPolicy; $d.Name = 'Auto-C2'; $d.Rules[0].Name = 'Regle'
        $e = @(Test-AlbPolicyDefinition (Resolve-AlbPolicy $d (New-ScenarioAlbContext)).Definition)
        ($e -match 'POL-ALB-') -and ($e -match 'RGL-ALB-')
    }
    & $add 'garde-fou : une étiquette parente n''est jamais appliquée' {
        $d = New-ScenarioPolicy; $d.ApplySensitivityLabel = 'LBL-C2'; $d.Remove('FallbackLabel')
        $ctx = New-ScenarioAlbContext
        (Select-AlbLabel (Resolve-AlbPolicy $d $ctx).Definition $ctx).Error -match 'parente'
    }
    & $add 'garde-fou : chiffrement défini par l''utilisateur interdit pour OneDrive et SharePoint' {
        $d = New-ScenarioPolicy 'POL-ALB-C3-Fichiers'; $d.ApplySensitivityLabel = 'LBL-C3-Specifique'
        $ctx = New-ScenarioAlbContext
        (Select-AlbLabel (Resolve-AlbPolicy $d $ctx).Definition $ctx).Error -match 'OneDrive et SharePoint'
    }
    & $add 'garde-fou : type d''information sensible inconnu refusé, aucune écriture' {
        $t = New-ScenarioTenant; $ctx = New-ScenarioAlbContext
        $ctx.Sits = [System.Collections.Generic.HashSet[string]]::new([string[]]@('Credit Card Number'))
        $r = @(Deploy-AlbPolicy -Definition (New-ScenarioPolicy) -Context $ctx -Confirm:$false)
        $r.Count -eq 1 -and $r[0].Action -eq 'Échec' -and $r[0].Detail -match 'IBAN' -and (Get-FakeWrites $t).Count -eq 0
    }
    & $add 'complet avec Azure RMS inactif : stratégies sur les étiquettes de repli, sans échec' (& $bindFull {
            $s = Invoke-ScenarioApply $full -Tenant (New-ScenarioTenant -Rms $false)
            -not ($s.Results | Where-Object Action -eq 'Échec') -and
            $s.Tenant.AutoPolicies['POL-ALB-C2-DonneesPerso'].ApplySensitivityLabel -eq 'LBL-C2-Marquage' -and
            $s.Tenant.AutoPolicies['POL-ALB-C3-Messagerie'].ApplySensitivityLabel -eq 'LBL-C3-Marquage' -and
            ($s.Auto | Where-Object { $_.Detail -match 'repli' })
        })
    & $add 'licence absente (cmdlets d''étiquetage automatique indisponibles) : arrêt contrôlé, échec signalé au contrôle' (& $bindFull {
            $t = New-ScenarioTenant -AutoLabel $false
            $s = Invoke-ScenarioApply $full -Tenant $t
            ($s.Auto | Where-Object { $_.Type -eq 'Contrôle' -and $_.Action -eq 'Échec' }) -and $t.AutoPolicies.Count -eq 0 -and
            (Test-AlbTenant -ProfilePath $full | Where-Object Action -eq 'Échec')
        })
    & $add 'contrôle du tenant : audit désactivé et étiquettes SharePoint inactives signalés en échec' (& $bindFull {
            $null = New-ScenarioTenant -Audit $false -Spo $false
            $r = @(Test-AlbTenant -ProfilePath $full -SharePointSiteUrl $script:Site)
            ($r | Where-Object { $_.Type -eq 'Audit' -and $_.Action -eq 'Échec' }) -and ($r | Where-Object { $_.Type -eq 'SharePoint' -and $_.Action -eq 'Échec' })
        })
    & $add 'Exchange non connecté : adresse du groupe exigée (-PilotGroupAddress), puis déploiement sans échec' (& $bindFull {
            $s1 = Invoke-ScenarioApply $full -Tenant (New-ScenarioTenant -Exchange $false)
            $s2 = Invoke-ScenarioApply $full -Tenant (New-ScenarioTenant -Exchange $false) -PilotGroupAddress $script:Group
            ($s1.Auto | Where-Object { $_.Name -eq 'GRP-LBL-Pilote' -and $_.Action -eq 'Échec' }) -and -not ($s2.Results | Where-Object Action -eq 'Échec') -and $s2.Tenant.AutoPolicies.Count -eq 3
        })
    & $add 'type personnalisé : mise à jour refusée par le service si la version n''est pas incrémentée' (& $bindFull {
            $s = Invoke-ScenarioApply $full
            $r = @(Invoke-AlbDeployment -ProfilePath $full -SharePointSiteUrl $script:Site -UpdateExisting -Confirm:$false)
            [bool]($r | Where-Object { $_.Type -eq 'Type sensible' -and $_.Action -eq 'Échec' -and $_.Detail -match 'version' })
        })

    # --- Batterie : écarts détectés ---
    $docs = Join-Path $script:Root 'tests/documents'
    & $add 'batterie : une étiquette manuelle remplacée est détectée (B11 en KO)' (& $bindFull {
            $map = Install-FakeClient $full -Options @{ OverrideManual = $true }
            $w = Join-Path ([IO.Path]::GetTempPath()) ("bat-" + [guid]::NewGuid().Guid)
            $r = @(Invoke-AlbTestBattery -LabelMap $map -DocumentsPath (Join-Path $script:Root 'tests/documents') -WorkPath $w)
            Remove-Item $w -Recurse -Force
            (@($r | Where-Object Statut -eq 'KO').Id -join ',') -eq 'B11'
        })
    & $add 'batterie : type personnalisé absent détecté (documents à code projet en KO)' (& $bindFull {
            $map = Install-FakeClient $full -Options @{ IgnoreCustomSit = $true }
            $w = Join-Path ([IO.Path]::GetTempPath()) ("bat-" + [guid]::NewGuid().Guid)
            $r = @(Invoke-AlbTestBattery -LabelMap $map -DocumentsPath (Join-Path $script:Root 'tests/documents') -WorkPath $w)
            Remove-Item $w -Recurse -Force
            (@($r | Where-Object Statut -eq 'KO').Fichier -join ',') -eq 'Compte-rendu-projet-ORION.docx,Comite-strategique-ORION.pptx'
        })
    & $add 'batterie : recommandation appliquée par le client → acceptée (C2 posée)' (& $bindFull {
            $map = Install-FakeClient $full -Options @{ RecommendAsAutomatic = $true }
            $w = Join-Path ([IO.Path]::GetTempPath()) ("bat-" + [guid]::NewGuid().Guid)
            $r = @(Invoke-AlbTestBattery -LabelMap $map -DocumentsPath (Join-Path $script:Root 'tests/documents') -WorkPath $w)
            Remove-Item $w -Recurse -Force
            -not ($r | Where-Object Statut -eq 'KO') -and @($r | Where-Object { $_.Observe -match '« LBL-C2 > LBL-C2-Marquage »' }).Count -eq 2
        })
    & $add 'batterie : sans client installé, arrêt en B01' {
        foreach ($f in 'Get-FileStatus', 'Set-FileLabel') { Remove-Item "Function:\$f" -ErrorAction SilentlyContinue }
        $r = @(Invoke-AlbTestBattery -LabelMap @{} -DocumentsPath (Join-Path $script:Root 'tests/documents') -WorkPath ([IO.Path]::GetTempPath()))
        $r.Count -eq 1 -and $r[0].Id -eq 'B01' -and $r[0].Statut -eq 'KO'
    }
    $null = $docs
    $checks
}
