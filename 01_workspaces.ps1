
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$OutputDirectory = Join-Path $PSScriptRoot 'Output'
$runDirectoryVariable = Get-Variable -Name 'PowerBIDiscoveryRunDirectory' -Scope 1 -ErrorAction SilentlyContinue
if ($null -ne $runDirectoryVariable) {
    $OutputDirectory = $runDirectoryVariable.Value
}

# Elenca i workspace dell'organizzazione visibili all'utente amministratore.
$workspaceDirectory = Join-Path $OutputDirectory '01_workspaces'
New-Item -ItemType Directory -Path $workspaceDirectory -Force | Out-Null

# Scope Organization e -All richiedono i permessi amministrativi e includono tutti i risultati disponibili.
$workspaces = Get-PowerBIWorkspace -Scope Organization -All -ErrorAction Stop |
    Where-Object { $_.Type -eq 'Workspace' }
$workspaces | Export-Csv -NoTypeInformation -Encoding utf8 -Path (Join-Path $workspaceDirectory 'AllOrganizationWorkspaces.csv')