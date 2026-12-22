
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$OutputDirectory = Join-Path $PSScriptRoot 'Output'
$runDirectoryVariable = Get-Variable -Name 'PowerBIDiscoveryRunDirectory' -Scope 1 -ErrorAction SilentlyContinue
if ($null -ne $runDirectoryVariable) {
    $OutputDirectory = $runDirectoryVariable.Value
}

# Recupera gli utenti associati ai workspace dell'organizzazione.
$workspaces = Get-PowerBIWorkspace -Scope Organization -All -ErrorAction Stop |
    Where-Object { $_.Type -eq 'Workspace' }

$workspaceDirectory = Join-Path $OutputDirectory '02_users'
New-Item -ItemType Directory -Path $workspaceDirectory -Force | Out-Null

# Espande la proprietà Users e aggiunge a ogni riga l'ID del workspace di appartenenza.
$workspaceUsers = $workspaces |
    Select-Object -ExpandProperty Users -Property @{ Name = 'WorkspaceId'; Expression = { $_.Id } }
$workspaceUsers | Export-Csv -NoTypeInformation -Encoding utf8 -Path (Join-Path $workspaceDirectory 'AllOrganizationUsers.csv')