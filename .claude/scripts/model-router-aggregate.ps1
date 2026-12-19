param([string]$AggregateFile = (Join-Path $env:USERPROFILE '.claude\router-data\aggregate.jsonl'))
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $AggregateFile)) {
    Write-Output 'No aggregate data yet. Export and import project dispatches first.'
    Write-Output '  powershell -File .claude/scripts/model-router-export.ps1'
    Write-Output '  powershell -File .claude/scripts/model-router-import.ps1 -ExportFile <file>'
    exit 0
}

$records = @(
    Get-Content -LiteralPath $AggregateFile | ForEach-Object {
        if (-not [string]::IsNullOrWhiteSpace($_)) { $_ | ConvertFrom-Json -ErrorAction Stop }
    }
)
if ($records.Count -eq 0) {
    Write-Output 'Aggregate file is empty.'
    exit 0
}

$sources = ($records | ForEach-Object { $_.source_hash } | Sort-Object -Unique).Count
Write-Output "Cross-project aggregate report ($sources project source(s), $($records.Count) total dispatches)"
Write-Output ''

Write-Output 'Dispatches by resolved model:'
$groups = $records | Group-Object { if ($_.resolved_model) { $_.resolved_model } else { 'unresolved' } }
foreach ($group in $groups) {
    $known = @($group.Group | Where-Object { $null -ne $_.final_request_total_tokens })
    $sum = 0
    foreach ($entry in $known) { $sum += [long]$entry.final_request_total_tokens }
    Write-Output ('  {0}: {1} dispatch(es), {2} tokens observed' -f $group.Name, $group.Count, $sum)
}

Write-Output ''
Write-Output 'Fallback events:'
$fallbacks = @($records | Where-Object { $_.fallback_from -and $_.fallback_from -ne '' })
if ($fallbacks.Count -gt 0) {
    $fallbacks | Group-Object { '{0} -> {1}' -f $_.fallback_from, $_.resolved_model } | ForEach-Object {
        Write-Output ('  {0}: {1} time(s)' -f $_.Name, $_.Count)
    }
} else {
    Write-Output '  None recorded.'
}

Write-Output ''
$rates = @{
    'haiku'  = @{ input = 0.80; output = 4.00 }
    'sonnet' = @{ input = 3.00; output = 15.00 }
    'opus'   = @{ input = 15.00; output = 75.00 }
    'fable'  = @{ input = 15.00; output = 75.00 }
}
$hasCost = $false
foreach ($tier in $rates.Keys) {
    $tierRecords = @($records | Where-Object {
        $null -ne $_.final_request_usage -and $_.resolved_model -match "(?i)$tier"
    })
    if ($tierRecords.Count -gt 0) {
        if (-not $hasCost) {
            Write-Output 'Estimated cost by tier (approximate, final-request tokens only):'
            $hasCost = $true
        }
        $inTok = 0; $outTok = 0
        foreach ($r in $tierRecords) {
            $inTok += [long]($r.final_request_usage.input_tokens)
            $outTok += [long]($r.final_request_usage.output_tokens)
        }
        $cost = ($inTok * $rates[$tier].input / 1000000) + ($outTok * $rates[$tier].output / 1000000)
        Write-Output ('  {0}: ~${1:F4} (input: {2}, output: {3})' -f $tier, $cost, $inTok, $outTok)
    }
}

Write-Output ''
Write-Output 'These are partial observations from final API requests. Use OpenTelemetry for full accounting.'
