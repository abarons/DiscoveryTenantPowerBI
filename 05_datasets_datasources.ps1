
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$OutputDirectory = Join-Path $PSScriptRoot 'Output'
$runDirectoryVariable = Get-Variable -Name 'PowerBIDiscoveryRunDirectory' -Scope 1 -ErrorAction SilentlyContinue
if ($null -ne $runDirectoryVariable) {
    $OutputDirectory = $runDirectoryVariable.Value
}

# Legge i dataset esportati dallo script 04.
$datasetDirectory = Join-Path $OutputDirectory '04_datasets'
$datasourceDirectory = Join-Path $OutputDirectory '05_datasets_datasources'
if (-not (Test-Path -LiteralPath $datasetDirectory -PathType Container)) {
    throw "Cartella dataset non trovata: $datasetDirectory. Eseguire prima 04_datasets.ps1."
}

New-Item -ItemType Directory -Path $datasourceDirectory -Force | Out-Null
$logPath = Join-Path $datasourceDirectory ('DatasourceDownload_{0}.log' -f (Get-Date -Format 'yyyy-MM-dd'))
$datasetIds = Get-ChildItem -LiteralPath $datasetDirectory -Filter '*.csv' -File |
    ForEach-Object { Import-Csv -LiteralPath $_.FullName } |
    Select-Object Id, Name

foreach ($datasetId in $datasetIds) {
    # Il GUID del dataset rende il nome del file sicuro e univoco.
    $path = Join-Path $datasourceDirectory ('DataSource_{0}.csv' -f $datasetId.Id)

    # Ripete la chiamata fino a cinque volte; all'ultimo tentativo registra e rilancia l'errore.
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try {
            # Estrae i dettagli di connessione e li arricchisce con ID dataset e tipo di datasource.
            $datasource = Get-PowerBIDatasource -DatasetId $datasetId.Id -Scope Organization -ErrorAction Stop |
                Select-Object -ExpandProperty ConnectionDetails -Property DataSourceType, @{ Name = 'DatasetId'; Expression = { $datasetId.Id } }
            $datasource | Export-Csv -NoTypeInformation -Encoding utf8 -Path $path
            Write-Output "Eseguito dataset: $($datasetId.Name)"
            break
        }
        catch {
            if ($attempt -eq 5) {
                $message = "Errore download datasource per dataset $($datasetId.Id): $($_.Exception.Message)"
                Add-Content -Path $logPath -Value $message -Encoding utf8
                throw $message
            }

            Write-Warning "Errore download dataset $($datasetId.Name). Nuovo tentativo fra 3 secondi."
            Start-Sleep -Seconds 3
        }
    }
}