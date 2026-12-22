
[CmdletBinding()]
param(
    # Switch per includere raccolte aggiuntive.
    [switch]$IncludeActivityEvents,
    [switch]$IncludeGlobalScan
)

$ErrorActionPreference = 'Stop'
$OutputDirectory = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot 'Output'))
$moduleName = 'MicrosoftPowerBIMgmt'
$minimumModuleVersion = [version]'1.3.84'

$availableModule = Get-Module -Name $moduleName -ListAvailable |
    Where-Object { $_.Version -ge $minimumModuleVersion } |
    Sort-Object Version -Descending |
    Select-Object -First 1

if ($null -eq $availableModule) {
    throw "Installare '$moduleName' versione $minimumModuleVersion o superiore con: Install-Module -Name $moduleName -MinimumVersion $minimumModuleVersion -Scope CurrentUser"
}

$OutputDirectory = [System.IO.Path]::GetFullPath($OutputDirectory)
# Timestamp e GUID identificano la cartella della singola esecuzione.
$runName = 'Run_{0}_{1}' -f (Get-Date -Format 'yyyyMMdd_HHmmss'), ([guid]::NewGuid().ToString('N').Substring(0, 8))
$runDirectory = Join-Path $OutputDirectory $runName
New-Item -ItemType Directory -Path $runDirectory -Force | Out-Null
Import-Module -Name $moduleName -MinimumVersion $minimumModuleVersion -ErrorAction Stop

$standardScripts = @(
    '01_workspaces.ps1'
    '02_users.ps1'
    '03_reports.ps1'
    '04_datasets.ps1'
    '05_datasets_datasources.ps1'
    '06_groups.ps1'
    '07_apps.ps1'
    '08_dashboards.ps1'
    '09_dataflows.ps1'
    '10_dataflows_datasources.ps1'
)

# Esegue ogni script con il call operator: mantiene scope e variabili separati.
function Invoke-DiscoveryScript {
    param(
        [Parameter(Mandatory = $true)]
        [string]$ScriptName
    )

    $scriptPath = Join-Path $PSScriptRoot $ScriptName
    if (-not (Test-Path -LiteralPath $scriptPath -PathType Leaf)) {
        throw "Script richiesto non trovato: $scriptPath"
    }

    Write-Output "Esecuzione: $ScriptName"
    $PowerBIDiscoveryRunDirectory = $runDirectory
    & $scriptPath
}

$connected = $false
try {
    # Apre una sessione Power BI con autenticazione interattiva.
    Connect-PowerBIServiceAccount -ErrorAction Stop
    $connected = $true

    foreach ($scriptName in $standardScripts) {
        Invoke-DiscoveryScript -ScriptName $scriptName
    }

    if ($IncludeActivityEvents) {
        Invoke-DiscoveryScript -ScriptName '11_activity_events.ps1'
    }

    if ($IncludeGlobalScan) {
        Invoke-DiscoveryScript -ScriptName '99_GlobalScan.ps1'
    }
}
finally {
    # Il blocco finally chiude la sessione anche se uno degli script genera un errore.
    if ($connected) {
        Disconnect-PowerBIServiceAccount -ErrorAction Continue
    }
}
