param([string]$LogPath = '.claude/router-data/dispatches.jsonl')
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $LogPath)) {
    Write-Output 'No dispatch log yet. Delegate a worker, then run this report again.'
    exit 0
}

$records = @(
    Get-Content -LiteralPath $LogPath | ForEach-Object {
        if (-not [string]::IsNullOrWhiteSpace($_)) { $_ | ConvertFrom-Json -ErrorAction Stop }
    }
)
if ($records.Count -eq 0) {
    Write-Output 'The dispatch log is empty.'
    exit 0
}

$groups = $records | Group-Object { if ($_.resolved_model) { $_.resolved_model } else { 'unresolved' } }
Write-Output 'Subagent dispatches by resolved model'
foreach ($group in $groups) {
    $known = @($group.Group | Where-Object { $null -ne $_.final_request_total_tokens })
    $sum = 0
    foreach ($entry in $known) { $sum += [long]$entry.final_request_total_tokens }
    Write-Output ('  {0}: {1} dispatch(es); final-request tokens observed: {2}; usage missing: {3}' -f $group.Name, $group.Count, $sum, ($group.Count - $known.Count))
}

$knownAll = @($records | Where-Object { $null -ne $_.final_request_total_tokens })
$sumAll = 0
foreach ($entry in $knownAll) { $sumAll += [long]$entry.final_request_total_tokens }
Write-Output ('Total dispatches: {0}' -f $records.Count)
Write-Output ('Observed final-request tokens: {0} across {1} dispatch(es)' -f $sumAll, $knownAll.Count)
Write-Output ('Dispatches without token data: {0}' -f ($records.Count - $knownAll.Count))
Write-Output 'These are partial final-request observations, not full-run usage or token savings. Use Claude Code OpenTelemetry counters for full session/subagent rollups.'
