
[CmdletBinding()]
param(
    # L'API accetta al massimo 100 workspace per richiesta.
    [ValidateRange(1, 100)]
    [int]$BatchSize = 100,
    # Limita l'attesa; a ogni verifica si interroga lo stato del job asincrono.
    [ValidateRange(1, 120)]
    [int]$MaxStatusChecks = 60,
    [ValidateRange(1, 60)]
    [int]$StatusCheckIntervalSeconds = 5
)

$ErrorActionPreference = 'Stop'
$OutputDirectory = Join-Path $PSScriptRoot 'Output'
$runDirectoryVariable = Get-Variable -Name 'PowerBIDiscoveryRunDirectory' -Scope 1 -ErrorAction SilentlyContinue
if ($null -ne $runDirectoryVariable) {
    $OutputDirectory = $runDirectoryVariable.Value
}

$workspaces = Get-PowerBIWorkspace -Scope Organization -All -ErrorAction Stop |
    Where-Object { $_.Type -eq 'Workspace' }

$workspaceIds = @($workspaces | Select-Object -ExpandProperty Id -Unique)
if ($workspaceIds.Count -eq 0) {
    throw 'Nessun workspace disponibile per la scansione.'
}

$scanDirectory = Join-Path $OutputDirectory '99_GlobalScan'
New-Item -ItemType Directory -Path $scanDirectory -Force | Out-Null
# Richiede lineage, dettagli datasource e utenti degli artefatti; disattiva schema ed espressioni.
$postScanUrl = 'https://api.powerbi.com/v1.0/myorg/admin/workspaces/getInfo?lineage=True&datasourceDetails=True&getArtifactUsers=True&datasetSchema=False&datasetExpressions=False'

# offset identifica da quale elemento della lista iniziare il batch corrente.
for ($offset = 0; $offset -lt $workspaceIds.Count; $offset += $BatchSize) {
    $batch = @($workspaceIds | Select-Object -Skip $offset -First $BatchSize)
    # L'API riceve gli ID dei workspace nel body JSON, non nella query string.
    $requestBody = @{ workspaces = $batch } | ConvertTo-Json -Compress
    $scanRequest = Invoke-PowerBIRestMethod -Url $postScanUrl -Method Post -Body $requestBody -ErrorAction Stop |
        ConvertFrom-Json
    if ([string]::IsNullOrWhiteSpace($scanRequest.Id)) {
        throw 'La richiesta di scansione non ha restituito un ID.'
    }

    # L'ID identifica il job asincrono e serve per interrogare stato e risultato.
    $scanId = $scanRequest.Id
    $statusUrl = "https://api.powerbi.com/v1.0/myorg/admin/workspaces/scanStatus/$scanId"
    $scanStatus = $null

    # getInfo è asincrona: il risultato si può scaricare solo dopo lo stato Succeeded.
    for ($attempt = 1; $attempt -le $MaxStatusChecks; $attempt++) {
        Start-Sleep -Seconds $StatusCheckIntervalSeconds
        $statusResponse = Invoke-PowerBIRestMethod -Url $statusUrl -Method Get -ErrorAction Stop |
            ConvertFrom-Json
        $scanStatus = $statusResponse.Status

        if ($scanStatus -eq 'Succeeded') {
            break
        }
        if ($scanStatus -eq 'Failed') {
            throw "Scansione $scanId non riuscita: $($statusResponse.Error.Message)"
        }
    }

    if ($scanStatus -ne 'Succeeded') {
        throw "Timeout in attesa della scansione $scanId. Ultimo stato: $scanStatus"
    }

    $resultUrl = "https://api.powerbi.com/v1.0/myorg/admin/workspaces/scanResult/$scanId"
    $scanResult = Invoke-PowerBIRestMethod -Url $resultUrl -Method Get -ErrorAction Stop
    $batchNumber = [int]($offset / $BatchSize) + 1
    $resultPath = Join-Path $scanDirectory ('GlobalScan_{0:D3}_{1}.json' -f $batchNumber, $scanId)
    Set-Content -LiteralPath $resultPath -Value $scanResult -Encoding utf8
    Write-Output "Scansione completata per il batch $batchNumber di workspace."
}


