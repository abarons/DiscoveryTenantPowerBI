
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$OutputDirectory = Join-Path $PSScriptRoot 'Output'
$runDirectoryVariable = Get-Variable -Name 'PowerBIDiscoveryRunDirectory' -Scope 1 -ErrorAction SilentlyContinue
if ($null -ne $runDirectoryVariable) {
    $OutputDirectory = $runDirectoryVariable.Value
}

# Esporta i report disponibili a livello di organizzazione.
$reportDirectory = Join-Path $OutputDirectory '03_reports'
New-Item -ItemType Directory -Path $reportDirectory -Force | Out-Null

$reports = Get-PowerBIReport -Scope Organization -ErrorAction Stop
$reports | Export-Csv -NoTypeInformation -Encoding utf8 -Path (Join-Path $reportDirectory 'AllOrganizationReports.csv')
