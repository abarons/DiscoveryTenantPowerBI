
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$OutputDirectory = Join-Path $PSScriptRoot 'Output'
$runDirectoryVariable = Get-Variable -Name 'PowerBIDiscoveryRunDirectory' -Scope 1 -ErrorAction SilentlyContinue
if ($null -ne $runDirectoryVariable) {
    $OutputDirectory = $runDirectoryVariable.Value
}

# Esporta tutte le dashboard dell'organizzazione usando la paginazione $top/$skip.
$dashboardDirectory = Join-Path $OutputDirectory '08_dashboards'
New-Item -ItemType Directory -Path $dashboardDirectory -Force | Out-Null

# L'API restituisce pagine: $top limita ogni risposta e $skip avanza alla pagina successiva.
$apiBaseUrl = 'https://api.powerbi.com/v1.0/myorg/admin/dashboards'
$pageSize = 1000
$skip = 0
# La lista accumula le pagine per produrre un unico file CSV.
$dashboards = New-Object 'System.Collections.Generic.List[object]'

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

    foreach ($dashboard in $page) {
        $dashboards.Add($dashboard)
    }

    if ($page.Count -lt $pageSize) {
        break
    }

    # Una pagina piena indica che potrebbero esserci altre dashboard.
    $skip += $pageSize
}

$dashboards.ToArray() | Export-Csv -NoTypeInformation -Encoding utf8 -Path (Join-Path $dashboardDirectory 'AllOrganizationDashboards.csv')
