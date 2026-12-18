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

# Cost estimation by model tier
$rates = @{
    'haiku'  = @{ input = 0.80; output = 4.00 }
    'sonnet' = @{ input = 3.00; output = 15.00 }
    'opus'   = @{ input = 15.00; output = 75.00 }
    'fable'  = @{ input = 15.00; output = 75.00 }
}
$hasCost = $false
foreach ($tier in $rates.Keys) {
    $tierRecords = @($records | Where-Object {
        $null -ne $_.final_request_usage -and
        $_.resolved_model -match "(?i)$tier"
    })
    if ($tierRecords.Count -gt 0) {
        if (-not $hasCost) {
            Write-Output ''
            Write-Output 'Estimated cost (approximate, based on final-request tokens only):'
            $hasCost = $true
        }
        $inTok = 0; $outTok = 0
        foreach ($r in $tierRecords) {
            $inTok += [long]($r.final_request_usage.input_tokens)
            $outTok += [long]($r.final_request_usage.output_tokens)
        }
        $cost = ($inTok * $rates[$tier].input / 1000000) + ($outTok * $rates[$tier].output / 1000000)
        Write-Output ('  {0}: ~${1:F4} (input: {2}, output: {3} tokens)' -f $tier, $cost, $inTok, $outTok)
    }
}

Write-Output ''
Write-Output 'These are partial final-request observations, not full-run usage or token savings. Use Claude Code OpenTelemetry counters for full session/subagent rollups.'
