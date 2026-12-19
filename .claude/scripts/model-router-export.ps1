param(
    [string]$LogPath = '.claude/router-data/dispatches.jsonl',
    [string]$OutputDir = '.claude/router-data'
)
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $LogPath)) {
    Write-Output "No dispatch log found at $LogPath"
    exit 1
}

$dateStamp = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')
$outputFile = Join-Path $OutputDir "router-export-$dateStamp.jsonl"

$records = @(
    Get-Content -LiteralPath $LogPath | ForEach-Object {
        if (-not [string]::IsNullOrWhiteSpace($_)) { $_ | ConvertFrom-Json -ErrorAction Stop }
    }
)

$exported = @()
foreach ($r in $records) {
    $safe = [ordered]@{
        worker_type = $r.worker_type
        requested_model = $r.requested_model
        resolved_model = $r.resolved_model
        fallback_from = $r.fallback_from
        fallback_reason = $r.fallback_reason
        status = $r.status
        duration_ms = $r.duration_ms
        tool_use_count = $r.tool_use_count
        final_request_total_tokens = $r.final_request_total_tokens
        final_request_usage = $r.final_request_usage
        usage_scope = $r.usage_scope
        timestamp = $r.timestamp
    }
    $exported += ($safe | ConvertTo-Json -Depth 4 -Compress)
}

$exported | Out-File -LiteralPath $outputFile -Encoding utf8
Write-Output "Exported $($exported.Count) dispatch records to $outputFile"
Write-Output 'Stripped: session_id, agent_id, worker_name (privacy-safe)'
