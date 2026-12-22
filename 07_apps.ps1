
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$OutputDirectory = Join-Path $PSScriptRoot 'Output'
$runDirectoryVariable = Get-Variable -Name 'PowerBIDiscoveryRunDirectory' -Scope 1 -ErrorAction SilentlyContinue
if ($null -ne $runDirectoryVariable) {
    $OutputDirectory = $runDirectoryVariable.Value
}

# Esporta tutte le app dell'organizzazione usando la paginazione $top/$skip.
$appDirectory = Join-Path $OutputDirectory '07_apps'
New-Item -ItemType Directory -Path $appDirectory -Force | Out-Null

# L'API usa pagine: $top ne limita la dimensione e $skip salta quelle già lette.
# La prima richiesta non specifica $skip; se una pagina è piena, si passa alla successiva.
$apiBaseUrl = 'https://api.powerbi.com/v1.0/myorg/admin/apps'
$pageSize = 1000
$skip = 0
# La lista raccoglie le pagine e consente di esportare un solo CSV senza ricreare l'array a ogni iterazione.
$apps = New-Object 'System.Collections.Generic.List[object]'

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

    foreach ($app in $page) {
        $apps.Add($app)
    }

    if ($page.Count -lt $pageSize) {
        break
    }

    # Una pagina piena può essere seguita da altri risultati.
    $skip += $pageSize
}

$apps.ToArray() | Export-Csv -NoTypeInformation -Encoding utf8 -Path (Join-Path $appDirectory 'AllOrganizationApps.csv')
