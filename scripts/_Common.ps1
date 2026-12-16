<#
    Paramètres de connexion communs aux scripts (dot-sourcé). Ne s'exécute pas seul.
#>
function Get-LabProfilePath([string]$ProfileName, [string]$Root) {
    $p = if (Test-Path $ProfileName) { $ProfileName } else { Join-Path $Root "config/profiles/$ProfileName.json" }
    if (-not (Test-Path $p)) { throw "Profil introuvable : $ProfileName (profils : $((Get-ChildItem (Join-Path $Root 'config/profiles') -Filter *.json).BaseName -join ', '))" }
    (Resolve-Path $p).Path
}

function Get-LabConnectParams([hashtable]$Bound) {
    $keys = 'Cloud', 'Auth', 'UserPrincipalName', 'AppId', 'CertificateThumbprint', 'Organization', 'ComplianceConnectionUri', 'ExchangeConnectionUri', 'SkipExchange', 'DisableWAM', 'EnableSearchOnlySession'
    $p = @{}
    foreach ($k in $keys) { if ($Bound.ContainsKey($k)) { $p[$k] = $Bound[$k] } }
    $p
}

function Write-LabResults([object[]]$Results) {
    $colors = @{ 'Créé' = 'Green'; 'Mis à jour' = 'Green'; 'OK' = 'Green'; 'Supprimé' = 'Green'; 'Existant' = 'Gray'; 'Absent' = 'Gray'
        'À créer' = 'Cyan'; 'À mettre à jour' = 'Cyan'; 'À supprimer' = 'Cyan'; 'Ignoré' = 'Yellow'; 'Activé' = 'Green'; 'Simulation' = 'Green'; 'Désactivé' = 'Green'; 'À activer' = 'Cyan'; 'À simuler' = 'Cyan'; 'À désactiver' = 'Cyan'; 'Présent' = 'Green'; 'Conservé' = 'Green'; 'Info' = 'Gray'; 'À vérifier' = 'Yellow'; 'Échec' = 'Red' }
    foreach ($r in $Results) {
        $c = if ($colors.ContainsKey($r.Action)) { $colors[$r.Action] } else { 'White' }
        Write-Host ('  {0,-15} {1,-16} {2,-36} {3}' -f $r.Action, $r.Type, $r.Name, $r.Detail) -ForegroundColor $c
    }
}
