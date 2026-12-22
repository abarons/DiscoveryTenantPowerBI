
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$OutputDirectory = Join-Path $PSScriptRoot 'Output'
$runDirectoryVariable = Get-Variable -Name 'PowerBIDiscoveryRunDirectory' -Scope 1 -ErrorAction SilentlyContinue
if ($null -ne $runDirectoryVariable) {
    $OutputDirectory = $runDirectoryVariable.Value
}

# Legge i dataflow esportati dallo script 09.
$dataflowDirectory = Join-Path $OutputDirectory '09_dataflows'
$datasourceDirectory = Join-Path $OutputDirectory '10_dataflows_datasources'
if (-not (Test-Path -LiteralPath $dataflowDirectory -PathType Container)) {
    throw "Cartella dataflow non trovata: $dataflowDirectory. Eseguire prima 09_dataflows.ps1."
}

New-Item -ItemType Directory -Path $datasourceDirectory -Force | Out-Null
$logPath = Join-Path $datasourceDirectory ('DataflowDatasourceDownload_{0}.log' -f (Get-Date -Format 'yyyy-MM-dd'))
$dataflowIds = Get-ChildItem -LiteralPath $dataflowDirectory -Filter '*.csv' -File |
    ForEach-Object { Import-Csv -LiteralPath $_.FullName } |
    Select-Object objectId, Name

foreach ($dataflowId in $dataflowIds) {
    # Il GUID del dataflow rende il nome del file sicuro e univoco.
    $path = Join-Path $datasourceDirectory ('DataSource_{0}.csv' -f $dataflowId.objectId)
    $url = 'https://api.powerbi.com/v1.0/myorg/admin/dataflows/{0}/datasources' -f $dataflowId.objectId

    # Ripete la chiamata fino a cinque volte; all'ultimo tentativo registra e rilancia l'errore.
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try {
            $response = Invoke-PowerBIRestMethod -Url $url -Method Get -ErrorAction Stop | ConvertFrom-Json
            # Estrae i dettagli di connessione e li arricchisce con l'ID del dataflow.
            $datasource = $response.Value |
                Select-Object -ExpandProperty ConnectionDetails -Property DataSourceType, @{ Name = 'DataflowId'; Expression = { $dataflowId.objectId } }
            $datasource | Export-Csv -NoTypeInformation -Encoding utf8 -Path $path
            Write-Output "Eseguito dataflow: $($dataflowId.Name)"
            break
        }
        catch {
            if ($attempt -eq 5) {
                $message = "Errore download datasource per dataflow $($dataflowId.objectId): $($_.Exception.Message)"
                Add-Content -Path $logPath -Value $message -Encoding utf8
                throw $message
            }

            Write-Warning "Errore download dataflow $($dataflowId.Name). Nuovo tentativo fra 3 secondi."
            Start-Sleep -Seconds 3
        }
    }
}


