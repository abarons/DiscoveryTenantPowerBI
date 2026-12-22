
[CmdletBinding()]
param(
    # Intervallo richiesto, espresso in giorni e limitato al massimo previsto dall'API.
    [ValidateRange(1, 28)]
    [int]$DaysBack = 28
)

$ErrorActionPreference = 'Stop'
$OutputDirectory = Join-Path $PSScriptRoot 'Output'
$runDirectoryVariable = Get-Variable -Name 'PowerBIDiscoveryRunDirectory' -Scope 1 -ErrorAction SilentlyContinue
if ($null -ne $runDirectoryVariable) {
    $OutputDirectory = $runDirectoryVariable.Value
}

# L'API consente richieste giornaliere relative agli ultimi 28 giorni UTC.
$activityDirectory = Join-Path $OutputDirectory '11_activity_events'
New-Item -ItemType Directory -Path $activityDirectory -Force | Out-Null
$logPath = Join-Path $activityDirectory ('ActivityEvents_{0}.log' -f (Get-Date -Format 'yyyy-MM-dd'))
# L'API richiede date UTC; il valore finale di oggi viene limitato all'ora corrente.
$nowUtc = (Get-Date).ToUniversalTime()
$todayUtc = $nowUtc.Date

# Sottrae DaysBack - 1 per includere anche la data UTC odierna nel conteggio.
for ($dayOffset = $DaysBack - 1; $dayOffset -ge 0; $dayOffset--) {
    $date = $todayUtc.AddDays(-$dayOffset)
    $dateStart = $date.ToString("yyyy-MM-dd'T'00:00:00.000'Z'")
    $dateEndUtc = $date.AddDays(1).AddMilliseconds(-1)
    if ($date.Date -eq $todayUtc) {
        $dateEndUtc = $nowUtc
    }
    $dateEnd = $dateEndUtc.ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'")
    $dateLabel = $date.ToString('yyyy_MM_dd')
    $path = Join-Path $activityDirectory "ActivityEvents_$dateLabel.json"

    # Ripete la chiamata fino a cinque volte; all'ultimo tentativo registra e rilancia l'errore.
    for ($attempt = 1; $attempt -le 5; $attempt++) {
        try {
            $activityEvents = Get-PowerBIActivityEvent -StartDateTime $dateStart -EndDateTime $dateEnd -ErrorAction Stop
            $activityJson = ConvertTo-Json -InputObject @($activityEvents) -Depth 100
            Set-Content -LiteralPath $path -Value $activityJson -Encoding utf8
            Write-Output "Eseguiti activity events del: $($date.ToString('yyyy-MM-dd'))"
            break
        }
        catch {
            if ($attempt -eq 5) {
                $message = "Errore download activity events del $($date.ToString('yyyy-MM-dd')): $($_.Exception.Message)"
                Add-Content -Path $logPath -Value $message -Encoding utf8
                throw $message
            }

            Write-Warning "Errore download activity events del $($date.ToString('yyyy-MM-dd')). Nuovo tentativo fra 3 secondi."
            Start-Sleep -Seconds 3
        }
    }
}