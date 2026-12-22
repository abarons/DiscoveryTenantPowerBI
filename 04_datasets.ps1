
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$OutputDirectory = Join-Path $PSScriptRoot 'Output'
$runDirectoryVariable = Get-Variable -Name 'PowerBIDiscoveryRunDirectory' -Scope 1 -ErrorAction SilentlyContinue
if ($null -ne $runDirectoryVariable) {
    $OutputDirectory = $runDirectoryVariable.Value
}

# Recupera i workspace che contengono i dataset da esportare.
$workspaces = Get-PowerBIWorkspace -Scope Organization -All -ErrorAction Stop |
    Where-Object { $_.Type -eq 'Workspace' }

$datasetDirectory = Join-Path $OutputDirectory '04_datasets'
New-Item -ItemType Directory -Path $datasetDirectory -Force | Out-Null
$logPath = Join-Path $datasetDirectory ('DatasetDownload_{0}.log' -f (Get-Date -Format 'yyyy-MM-dd'))

foreach ($workspace in $workspaces) {
    # L'ID evita caratteri non validi nel nome file e collisioni tra workspace omonimi.
    $path = Join-Path $datasetDirectory ('Dataset_{0}.csv' -f $workspace.Id)

    # Ripete la chiamata fino a cinque volte; all'ultimo tentativo registra e rilancia l'errore.
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try {
            # L'ID del workspace viene aggiunto al CSV per poter ricondurre ogni dataset al contenitore.
            $workspaceDataset = Get-PowerBIDataset -WorkspaceId $workspace.Id -Scope Organization -ErrorAction Stop |
                Add-Member -NotePropertyMembers @{ WorkspaceId = $workspace.Id } -PassThru
            $workspaceDataset | Export-Csv -NoTypeInformation -Encoding utf8 -Path $path
            Write-Output "Eseguito workspace: $($workspace.Name)"
            break
        }
        catch {
            if ($attempt -eq 5) {
                $message = "Errore download dataset per workspace $($workspace.Id): $($_.Exception.Message)"
                Add-Content -Path $logPath -Value $message -Encoding utf8
                throw $message
            }

            Write-Warning "Errore download workspace $($workspace.Name). Nuovo tentativo fra 3 secondi."
            Start-Sleep -Seconds 3
        }
    }
}