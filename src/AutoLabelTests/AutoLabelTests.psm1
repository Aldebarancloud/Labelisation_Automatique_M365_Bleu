#Requires -Version 5.1
<#
    AutoLabelTests — batterie de tests automatisée de l'étiquetage automatique CÔTÉ CLIENT (conditions des étiquettes,
    configurées dans le portail : page « Étiquetage automatique pour les fichiers et les e-mails »).

    S'exécute sur un poste Windows de test, connecté avec un compte pilote, où le client Microsoft Purview
    Information Protection est installé (module PurviewInformationProtection : Set-FileLabel -AutoLabel, Get-FileStatus).
    Compatible Windows PowerShell 5.1 (le module du client est un module .NET Framework).

    Ce que la batterie vérifie : pour chaque document d'essai (tests/documents/attendus.json), l'étiquette que le client
    applique quand il analyse le contenu ; qu'une étiquette posée à la main n'est pas remplacée ; les traces d'audit.
    Ce qu'elle ne vérifie pas : l'interface d'Office (bandeau de recommandation, notification), Outlook, et
    l'étiquetage côté service (stratégies POL-ALB-*), qui s'observe dans le portail (simulation, explorateur d'activités).
#>

$script:Root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent

function New-AlbTestResult {
    param([string]$Id, [string]$Test, [string]$Attendu, [string]$Observe, [string]$Statut, [string]$Fichier = '')
    [pscustomobject]@{ Id = $Id; Test = $Test; Attendu = $Attendu; Observe = $Observe; Statut = $Statut; Fichier = $Fichier }
}

function Get-AlbTestExpectation {
    <# Matrice des résultats attendus (tests/documents/attendus.json). #>
    param([string]$Path = (Join-Path $script:Root 'tests/documents/attendus.json'))
    Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Get-AlbTestLabelMap {
    <#
        Nom technique → GUID. Source : CSV de Get-AutoLabelInventory.ps1 (inventaire-etiquettes-*.csv, colonnes Name, Guid,
        séparateur ;) ou, à défaut, Get-Label d'une session Security & Compliance ouverte.
    #>
    param([string]$InventoryPath)
    $map = @{}
    if ($InventoryPath) {
        foreach ($r in (Import-Csv -LiteralPath $InventoryPath -Delimiter ';')) { if ($r.Name -like 'LBL-*' -and $r.Guid) { $map[$r.Name] = $r.Guid } }
    } elseif (Get-Command Get-Label -ErrorAction SilentlyContinue) {
        foreach ($l in @(Get-Label)) { if ($l.Name -like 'LBL-*') { $map[$l.Name] = "$($l.Guid)" } }
    }
    $map
}

function Get-AlbFileState {
    param([string]$Path, [hashtable]$ById)
    $s = Get-FileStatus -Path $Path
    $ids = @("$($s.MainLabelId)", "$($s.SubLabelId)") | Where-Object { $_ -and $_ -ne '00000000-0000-0000-0000-000000000000' }
    $name = ''
    foreach ($i in $ids) { if ($ById.ContainsKey($i)) { $name = $ById[$i] } }
    [pscustomobject]@{
        IsLabeled = [bool]$s.IsLabeled
        LabelIds  = @($ids)
        Label     = $name
        Display   = (@($s.MainLabelName, $s.SubLabelName) | Where-Object { $_ }) -join ' > '
    }
}

function Invoke-AlbAutoLabel {
    <# Set-FileLabel -AutoLabel + nettoyage mémoire recommandé par Microsoft ; renvoie statut et commentaire. #>
    param([string]$Path)
    try { $r = Set-FileLabel -Path $Path -AutoLabel -ErrorAction Stop; $st = "$($r.Status)"; $cm = "$($r.Comment)" }
    catch { $st = 'Error'; $cm = $_.Exception.Message }
    [GC]::Collect(); [GC]::WaitForPendingFinalizers()
    [pscustomobject]@{ Status = $st; Comment = $cm }
}

function Invoke-AlbTestBattery {
    <#
    .SYNOPSIS
        Copie les documents d'essai dans un dossier de travail, laisse le client les étiqueter (-AutoLabel)
        et compare à la matrice attendue.
    .OUTPUTS
        Une ligne par test : Id, Test, Attendu, Observe, Statut (OK, KO, Ignoré), Fichier.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][hashtable]$LabelMap,
        [Parameter(Mandatory)][string]$DocumentsPath,
        [Parameter(Mandatory)][string]$WorkPath,
        [string]$ExpectationPath
    )
    $out = New-Object System.Collections.Generic.List[object]
    if (-not $ExpectationPath) { $ExpectationPath = Join-Path $DocumentsPath 'attendus.json' }
    $exp = Get-AlbTestExpectation $ExpectationPath
    $byId = @{}
    foreach ($k in $LabelMap.Keys) { $byId["$($LabelMap[$k])"] = $k }

    # B01 — client installé
    $missing = @('Get-FileStatus', 'Set-FileLabel') | Where-Object { -not (Get-Command $_ -ErrorAction SilentlyContinue) }
    if ($missing) {
        $out.Add((New-AlbTestResult 'B01' 'Client Purview Information Protection' 'cmdlets disponibles' "absentes : $($missing -join ', ')" 'KO'))
        return $out
    }
    $out.Add((New-AlbTestResult 'B01' 'Client Purview Information Protection' 'cmdlets disponibles' 'disponibles' 'OK'))

    # B02 — étiquettes attendues connues
    # Étiquette attendue : celle du profil complet si elle est publiée, sinon l'étiquette de repli (profil sans chiffrement)
    foreach ($d in $exp.documents) {
        $e = $d.client.etiquette
        if ($e -and -not $LabelMap.ContainsKey($e) -and $d.client.repli) { $d.client.etiquette = $d.client.repli }
    }
    $needed = @(@($exp.documents | ForEach-Object { $_.client.etiquette }) + 'LBL-C1' | Where-Object { $_ } | Select-Object -Unique)
    $unknown = @($needed | Where-Object { -not $LabelMap.ContainsKey($_) })
    $o = if ($unknown) { "GUID inconnu : $($unknown -join ', ')" } else { "$($needed.Count) étiquettes résolues : $($needed -join ', ')" }
    $out.Add((New-AlbTestResult 'B02' 'Étiquettes de la matrice résolues' 'un GUID par étiquette attendue' $o $(if ($unknown) { 'KO' } else { 'OK' })))
    if ($unknown) { return $out }

    # Copie des documents d'essai
    if (-not (Test-Path $WorkPath)) { $null = New-Item -ItemType Directory -Path $WorkPath -Force }
    $docs = @($exp.documents | Where-Object { Test-Path (Join-Path $DocumentsPath $_.fichier) })
    foreach ($d in $docs) { Copy-Item -LiteralPath (Join-Path $DocumentsPath $d.fichier) -Destination (Join-Path $WorkPath $d.fichier) -Force }

    # B03 — documents d'essai sans étiquette
    $office = @($docs | Where-Object { $_.client.mode -ne 'NonApplicable' })
    $labeled = @($office | Where-Object { (Get-AlbFileState (Join-Path $WorkPath $_.fichier) $byId).IsLabeled })
    $out.Add((New-AlbTestResult 'B03' 'Documents d''essai sans étiquette' 'aucun document étiqueté' "$($labeled.Count) étiqueté(s) sur $($office.Count)" $(if ($labeled) { 'KO' } else { 'OK' })))

    # B04… — étiquetage automatique par le client, document par document
    $n = 4
    foreach ($d in $docs) {
        $id = 'B{0:D2}' -f $n; $n++
        $file = Join-Path $WorkPath $d.fichier
        $want = $d.client.etiquette
        if ($d.client.mode -eq 'NonApplicable') {
            $out.Add((New-AlbTestResult $id "Analyse de $($d.fichier)" 'hors Office (étiqueté par le service seulement)' 'non testé' 'Ignoré' $d.fichier))
            continue
        }
        switch ($d.client.mode) {
            'Aucune' { $att = 'aucune étiquette (contenu non sensible)' }
            'Automatic' { $att = "$want appliquée automatiquement" }
            'Recommend' { $att = "$want recommandée : appliquée ou laissée à l'utilisateur, jamais une autre" }
            default { $att = "mode inconnu : $($d.client.mode)" }
        }
        $r = Invoke-AlbAutoLabel $file
        $st = Get-AlbFileState $file $byId
        $ok = switch ($d.client.mode) {
            'Aucune' { -not $st.IsLabeled }
            'Automatic' { $st.Label -eq $want }
            'Recommend' { (-not $st.IsLabeled) -or $st.Label -eq $want }
        }
        $obs = "statut $($r.Status) ; étiquette « $(if ($st.Display) { $st.Display } else { 'aucune' }) »$(if ($r.Comment) { " ; $($r.Comment)" })"
        if ($d.client.mode -eq 'Recommend' -and -not $st.IsLabeled) { $obs += ' — recommandation à constater dans Word' }
        $out.Add((New-AlbTestResult $id "Analyse de $($d.fichier) ($($d.contenu))" $att $obs $(if ($ok) { 'OK' } else { 'KO' }) $d.fichier))
    }

    # Étiquette posée à la main : jamais remplacée par l'étiquetage automatique
    $id = 'B{0:D2}' -f $n
    $src = @($docs | Where-Object { $_.client.mode -eq 'Automatic' })[0]
    if ($src) {
        $name = [IO.Path]::GetFileNameWithoutExtension($src.fichier) + '-manuel' + [IO.Path]::GetExtension($src.fichier)
        $file = Join-Path $WorkPath $name
        Copy-Item -LiteralPath (Join-Path $DocumentsPath $src.fichier) -Destination $file -Force
        try { $null = Set-FileLabel -Path $file -LabelId $LabelMap['LBL-C1'] -ErrorAction Stop } catch { $null = $_ }
        [GC]::Collect(); [GC]::WaitForPendingFinalizers()
        $r = Invoke-AlbAutoLabel $file
        $st = Get-AlbFileState $file $byId
        $ok = $st.Label -eq 'LBL-C1'
        $out.Add((New-AlbTestResult $id 'Étiquette manuelle conservée' "LBL-C1 posée à la main reste, malgré un contenu qui appelle $($src.client.etiquette)" "statut $($r.Status) ; étiquette « $($st.Display) »$(if ($r.Comment) { " ; $($r.Comment)" })" $(if ($ok) { 'OK' } else { 'KO' }) $name))
    }
    $out
}

function Get-AlbTestAudit {
    <#
    .SYNOPSIS
        Traces d'audit des étiquetages depuis une date (session Exchange Online requise) : actions du client
        (SensitivityLabelAction), courriels étiquetés (MipLabel), fichiers SharePoint et OneDrive (FileSensitivityLabel*).
        Les événements arrivent avec un délai (souvent 30 à 90 minutes).
    #>
    param([Parameter(Mandatory)][datetime]$Since, [string]$UserPrincipalName)
    if (-not (Get-Command Search-UnifiedAuditLog -ErrorAction SilentlyContinue)) {
        return New-AlbTestResult 'B20' 'Traces d''audit' 'événements d''étiquetage' 'Search-UnifiedAuditLog indisponible (Connect-ExchangeOnline)' 'Ignoré'
    }
    $events = foreach ($rt in 'SensitivityLabelAction', 'MipLabel', 'SharePointFileOperation') {
        $p = @{ StartDate = $Since; EndDate = (Get-Date).AddMinutes(5); RecordType = $rt; ResultSize = 1000; ErrorAction = 'SilentlyContinue' }
        if ($UserPrincipalName) { $p.UserIds = $UserPrincipalName }
        Search-UnifiedAuditLog @p | Where-Object { $rt -ne 'SharePointFileOperation' -or $_.Operations -like 'FileSensitivityLabel*' }
    }
    $events = @($events | Where-Object { $_ })
    $byOp = $events | Group-Object Operations | ForEach-Object { "$($_.Name) : $($_.Count)" }
    New-AlbTestResult 'B20' 'Traces d''audit' 'au moins un événement d''étiquetage (client, courriel ou fichier)' $(if ($events.Count) { $byOp -join ' ; ' } else { 'aucun événement (délai d''ingestion ?)' }) $(if ($events.Count) { 'OK' } else { 'KO' })
}

function Export-AlbTestReport {
    param([object[]]$Results, [string]$Folder, [hashtable]$Metadata = @{})
    $csv = Join-Path $Folder 'resultats-batterie.csv'
    $md = Join-Path $Folder 'resultats-batterie.md'
    $Results | Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding UTF8 -Delimiter ';'
    $ok = @($Results | Where-Object Statut -eq 'OK').Count
    $ko = @($Results | Where-Object Statut -eq 'KO').Count
    $ig = @($Results | Where-Object Statut -eq 'Ignoré').Count
    $lines = @('# Batterie de tests — lab labellisation automatique (côté client)', '', "- Date : $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
    foreach ($k in ($Metadata.Keys | Sort-Object)) { $lines += "- ${k} : $($Metadata[$k])" }
    $lines += "- Résultat : $ok OK, $ko KO, $ig ignoré(s)", '', '| Id | Test | Attendu | Observé | Statut | Fichier |', '| --- | --- | --- | --- | --- | --- |'
    foreach ($r in $Results) { $lines += "| $($r.Id) | $($r.Test) | $($r.Attendu) | $(($r.Observe -replace '\|', '/')) | $($r.Statut) | $($r.Fichier) |" }
    $lines += '', 'Ouvrez les fichiers du dossier dans Word, Excel et PowerPoint pour constater les marquages (appliqués par Office à l''ouverture).'
    Set-Content -LiteralPath $md -Value $lines -Encoding UTF8
    @($csv, $md)
}

Export-ModuleMember -Function Get-AlbTestExpectation, Get-AlbTestLabelMap, Invoke-AlbTestBattery, Get-AlbTestAudit, Export-AlbTestReport
