
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$OutputDirectory = Join-Path $PSScriptRoot 'Output'
$runDirectoryVariable = Get-Variable -Name 'PowerBIDiscoveryRunDirectory' -Scope 1 -ErrorAction SilentlyContinue
if ($null -ne $runDirectoryVariable) {
    $OutputDirectory = $runDirectoryVariable.Value
}

# Individua i workspace con gruppi tra gli utenti esportati dallo script 02.
$usersDirectory = Join-Path $OutputDirectory '02_users'
$groupsDirectory = Join-Path $OutputDirectory '06_groups'
if (-not (Test-Path -LiteralPath $usersDirectory -PathType Container)) {
    throw "Cartella utenti non trovata: $usersDirectory. Eseguire prima 02_users.ps1."
}

New-Item -ItemType Directory -Path $groupsDirectory -Force | Out-Null
$logPath = Join-Path $groupsDirectory ('GroupDownload_{0}.log' -f (Get-Date -Format 'yyyy-MM-dd'))
# La query REST viene eseguita solo sui workspace in cui lo script 02 ha trovato un gruppo.
$workspaceIdGroups = Get-ChildItem -LiteralPath $usersDirectory -Filter '*.csv' -File |
    ForEach-Object { Import-Csv -LiteralPath $_.FullName } |
    Where-Object { $_.principalType -eq 'Group' } |
    Select-Object WorkspaceId -Unique

foreach ($workspaceIdGroup in $workspaceIdGroups) {
    $workspaceId = $workspaceIdGroup.WorkspaceId
    $url = "https://api.powerbi.com/v1.0/myorg/admin/groups/$workspaceId/users"
    $path = Join-Path $groupsDirectory "Group_$workspaceId.csv"

    # Ripete la chiamata fino a cinque volte; all'ultimo tentativo registra e rilancia l'errore.
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try {
            $response = Invoke-PowerBIRestMethod -Url $url -Method Get -ErrorAction Stop | ConvertFrom-Json
            $groupUsers = $response.Value |
                Where-Object { $_.principalType -eq 'Group' } |
                Select-Object *, @{ Name = 'WorkspaceId'; Expression = { $workspaceId } }
            $groupUsers | Export-Csv -NoTypeInformation -Encoding utf8 -Path $path
            Write-Output "Eseguito workspace: $workspaceId"
            break
        }
        catch {
            if ($attempt -eq 5) {
                $message = "Errore download gruppi per workspace ${workspaceId}: $($_.Exception.Message)"
                Add-Content -Path $logPath -Value $message -Encoding utf8
                throw $message
            }

            Write-Warning "Errore download workspace $workspaceId. Nuovo tentativo fra 3 secondi."
            Start-Sleep -Seconds 3
        }
    }
}

