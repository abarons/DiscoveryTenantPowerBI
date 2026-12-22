
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$OutputDirectory = Join-Path $PSScriptRoot 'Output'
$runDirectoryVariable = Get-Variable -Name 'PowerBIDiscoveryRunDirectory' -Scope 1 -ErrorAction SilentlyContinue
if ($null -ne $runDirectoryVariable) {
    $OutputDirectory = $runDirectoryVariable.Value
}

# Esporta tutti i dataflow dell'organizzazione usando la paginazione $top/$skip.
$dataflowDirectory = Join-Path $OutputDirectory '09_dataflows'
New-Item -ItemType Directory -Path $dataflowDirectory -Force | Out-Null

# L'API restituisce pagine: $top limita ogni risposta e $skip avanza alla pagina successiva.
$apiBaseUrl = 'https://api.powerbi.com/v1.0/myorg/admin/dataflows'
$pageSize = 1000
$skip = 0
# La lista accumula le pagine per produrre un unico file CSV.
$dataflows = New-Object 'System.Collections.Generic.List[object]'

while ($true) {
    if ($skip -eq 0) {
        $url = '{0}?$top={1}' -f $apiBaseUrl, $pageSize
    }
    else {
        $url = '{0}?$top={1}&$skip={2}' -f $apiBaseUrl, $pageSize, $skip
    }

    $response = Invoke-PowerBIRestMethod -Url $url -Method Get -ErrorAction Stop | ConvertFrom-Json
    $page = @($response.Value)
    if ($page.Count -eq 0) {
        break
    }

    foreach ($dataflow in $page) {
        $dataflows.Add($dataflow)
    }

    if ($page.Count -lt $pageSize) {
        break
    }

    # Una pagina piena indica che potrebbero esserci altri dataflow.
    $skip += $pageSize
}

$dataflows.ToArray() | Export-Csv -NoTypeInformation -Encoding utf8 -Path (Join-Path $dataflowDirectory 'AllOrganizationDataflows.csv')
