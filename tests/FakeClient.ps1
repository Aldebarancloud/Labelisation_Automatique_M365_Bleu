<#
    Faux client Purview Information Protection : remplace Get-FileStatus et Set-FileLabel (dont -AutoLabel) pour
    tester la batterie (src/AutoLabelTests) sans poste Windows ni tenant.

    Le faux client lit VRAIMENT le texte des documents d'essai (docx, xlsx, pptx) et y cherche les types d'informations
    sensibles du lab avec leurs contrôles (Luhn, modulo 97, clé INSEE) ; il applique ensuite les conditions de
    config/client/etiquetage-office.json. Il vérifie donc aussi que les documents d'essai déclenchent ce qu'ils doivent.
    Options : RecommendAsAutomatic (une recommandation est appliquée), OverrideManual (une étiquette manuelle est remplacée,
    comportement fautif), IgnoreCustomSit (les types personnalisés ne sont pas détectés, comme avant leur import).
    Une condition dont l'étiquette n'est pas dans le profil (chiffrée, profil marquage-seul) est ignorée.
#>
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

function Get-FakeDocumentText {
    param([string]$Path)
    $ext = [IO.Path]::GetExtension($Path).ToLower()
    if ($ext -notin '.docx', '.xlsx', '.pptx') { return '' }
    $zip = [IO.Compression.ZipFile]::OpenRead($Path)
    try {
        $parts = $zip.Entries | Where-Object { $_.FullName -match '^(word/document|xl/sharedStrings|xl/worksheets/sheet\d+|ppt/slides/slide\d+)\.xml$' }
        $text = foreach ($e in $parts) {
            $r = New-Object IO.StreamReader($e.Open())
            try { $r.ReadToEnd() } finally { $r.Dispose() }
        }
        ((($text -join ' ') -replace '<[^>]+>', ' ') -replace '&apos;', "'" -replace '&amp;', '&')
    } finally { $zip.Dispose() }
}

function Test-FakeLuhn([string]$Digits) {
    $sum = 0; $alt = $false
    for ($i = $Digits.Length - 1; $i -ge 0; $i--) {
        $d = [int][string]$Digits[$i]
        if ($alt) { $d *= 2; if ($d -gt 9) { $d -= 9 } }
        $sum += $d; $alt = -not $alt
    }
    $sum % 10 -eq 0
}

function Get-FakeMod97([string]$Numeric) {
    $r = 0
    foreach ($ch in $Numeric.ToCharArray()) { $r = ($r * 10 + [int][string]$ch) % 97 }
    $r
}

function Get-FakeSensitiveTypes {
    <# Nombre d'occurrences distinctes par type d'information sensible (noms du tenant). #>
    param([string]$Text, [hashtable]$Options = @{})
    $found = @{}
    $add = { param($n, $v) if (-not $found.ContainsKey($n)) { $found[$n] = [System.Collections.Generic.HashSet[string]]::new() }; $null = $found[$n].Add($v) }
    if (-not $Options.IgnoreCustomSit) {
        # Types « LAB - Projet … » : nom de code (mot entier, sans casse) ; confiance élevée si un mot de contexte est à moins de 300 caractères
        $projects = [ordered]@{ 'Pégase' = '(?i)\bp[ée]gase\b'; 'Saturne' = '(?i)\bsaturne\b'; 'Delta' = '(?i)\bdelta\b'; 'Doliprane' = '(?i)\bdoliprane\b' }
        foreach ($n in $projects.Keys) {
            $i = 0
            foreach ($m in [regex]::Matches($Text, $projects[$n])) {
                $from = [Math]::Max(0, $m.Index - 300); $to = [Math]::Min($Text.Length, $m.Index + $m.Length + 300)
                $high = $Text.Substring($from, $to - $from) -match '(?i)\b(projet|programme|nom de code|comité de pilotage|comité stratégique)\b'
                $i++
                if ($high) { & $add "LAB - Projet $n" "$i" } else { & $add "LAB - Projet $n (confiance moyenne)" "$i" }
            }
        }
    }
    foreach ($m in [regex]::Matches($Text, '(?<!\d)([12]\d{12}) ?(\d{2})(?!\d)')) {
        if ((97 - (Get-FakeMod97 $m.Groups[1].Value)) -eq [int]$m.Groups[2].Value) { & $add 'France Social Security Number (INSEE)' ($m.Groups[1].Value + $m.Groups[2].Value) }
    }
    foreach ($m in [regex]::Matches($Text, '(?<![\dA-Z])(\d{4})[ -]?(\d{4})[ -]?(\d{4})[ -]?(\d{4})(?!\d)')) {
        $n = -join $m.Groups[1..4].Value
        if (Test-FakeLuhn $n) { & $add 'Credit Card Number' $n }
    }
    foreach ($m in [regex]::Matches($Text, 'FR\d{2}(?: ?[A-Z0-9]{4}){5} ?[A-Z0-9]{3}')) {
        $i = $m.Value -replace ' ', ''
        $num = -join (($i.Substring(4) + $i.Substring(0, 4)).ToCharArray() | ForEach-Object { if ([char]::IsDigit($_)) { "$_" } else { "$([int][char]::ToUpper($_) - 55)" } })
        if ((Get-FakeMod97 $num) -eq 1) { & $add 'International Banking Account Number (IBAN)' $i }
    }
    if ($Text -match '(?i)passeport') {
        foreach ($m in [regex]::Matches($Text, '(?<![A-Z0-9])\d{2}[A-Z]{2}\d{5}(?![A-Z0-9])')) { & $add 'France Passport Number' $m.Value }
    }
    $counts = @{}
    foreach ($k in $found.Keys) { $counts[$k] = $found[$k].Count }
    $counts
}

function Install-FakeClient {
    param([Parameter(Mandatory)][string]$ProfilePath, [hashtable]$Options = @{})
    $prof = Get-Content $ProfilePath -Raw | ConvertFrom-Json
    $root = Split-Path (Split-Path $ProfilePath -Parent) -Parent
    $spec = Get-Content (Join-Path $root $prof.clientAutoLabeling) -Raw | ConvertFrom-Json
    $labels = @{}; $map = @{}; $i = 0
    foreach ($f in $prof.labels) {
        $d = Get-Content (Join-Path $root $f) -Raw | ConvertFrom-Json
        $g = [guid]::NewGuid().Guid
        $labels[$g] = [pscustomobject]@{ Name = $d.Name; Priority = $i; Parent = $d.ParentId }
        $map[$d.Name] = $g; $i++
    }
    $global:FakeClient = @{ Labels = $labels; Map = $map; Files = @{}; Spec = $spec; Options = $Options }

    function global:Get-FileStatus {
        [CmdletBinding()] param([Parameter(Mandatory)][string[]]$Path)
        foreach ($p in $Path) {
            $f = $FakeClient.Files[(Resolve-Path $p).Path]
            $l = if ($f) { $FakeClient.Labels[$f.LabelId] } else { $null }
            [pscustomobject]@{
                FileName = $p; IsLabeled = [bool]$l
                MainLabelId = if ($l -and $l.Parent) { $FakeClient.Map[$l.Parent] } elseif ($l) { $f.LabelId } else { $null }
                MainLabelName = if ($l -and $l.Parent) { $l.Parent } elseif ($l) { $l.Name } else { $null }
                SubLabelId = if ($l -and $l.Parent) { $f.LabelId } else { $null }
                SubLabelName = if ($l -and $l.Parent) { $l.Name } else { $null }
                IsRMSProtected = $false
            }
        }
    }
    function global:Set-FileLabel {
        [CmdletBinding(DefaultParameterSetName = 'SetLabel')]
        param(
            [Parameter(Mandatory)][string[]]$Path,
            [Parameter(ParameterSetName = 'SetLabel', Mandatory)][guid]$LabelId,
            [Parameter(ParameterSetName = 'SetAutoLabel', Mandatory)][switch]$AutoLabel,
            [string]$JustificationMessage, [switch]$Force, [switch]$PreserveFileDetails
        )
        foreach ($p in $Path) {
            $key = (Resolve-Path $p).Path
            if (-not $AutoLabel) {
                if (-not $FakeClient.Labels["$LabelId"]) { throw "Label $LabelId not found" }
                $FakeClient.Files[$key] = @{ LabelId = "$LabelId"; Manual = $true }
                [pscustomobject]@{ FileName = $p; Status = 'Success'; Comment = '' }; continue
            }
            $counts = Get-FakeSensitiveTypes (Get-FakeDocumentText $key) $FakeClient.Options
            $best = $null
            foreach ($c in $FakeClient.Spec.conditions) {
                if ($c.mode -eq 'Recommend' -and -not $FakeClient.Options.RecommendAsAutomatic) { continue }
                if (-not $FakeClient.Map.ContainsKey($c.label)) { continue }
                $hit = @($c.sensitiveTypes | Where-Object { $counts[$_.name] -ge [int]$_.minCount })
                if (-not $hit) { continue }
                $l = $FakeClient.Labels[$FakeClient.Map[$c.label]]
                if (-not $best -or $l.Priority -gt $best.Priority) { $best = $l }
            }
            if (-not $best) { [pscustomobject]@{ FileName = $p; Status = 'Skipped'; Comment = 'No label to apply' }; continue }
            $cur = $FakeClient.Files[$key]
            if ($cur -and $cur.Manual -and -not $FakeClient.Options.OverrideManual -and -not $Force) { [pscustomobject]@{ FileName = $p; Status = 'Skipped'; Comment = 'Manually labeled' }; continue }
            $FakeClient.Files[$key] = @{ LabelId = $FakeClient.Map[$best.Name]; Manual = $false }
            [pscustomobject]@{ FileName = $p; Status = 'Success'; Comment = '' }
        }
    }
    $map
}
