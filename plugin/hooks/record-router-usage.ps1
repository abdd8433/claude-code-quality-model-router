$ErrorActionPreference = 'Stop'

try {
    $raw = [Console]::In.ReadToEnd()
    if ([string]::IsNullOrWhiteSpace($raw)) { exit 0 }
    $event = $raw | ConvertFrom-Json -ErrorAction Stop
    if ($event.tool_name -ne 'Agent') { exit 0 }

    $projectRoot = $env:CLAUDE_PROJECT_DIR
    if ([string]::IsNullOrWhiteSpace($projectRoot)) { $projectRoot = $event.cwd }
    if ([string]::IsNullOrWhiteSpace($projectRoot)) { exit 0 }

    $dataDir = Join-Path $projectRoot '.claude\router-data'
    [System.IO.Directory]::CreateDirectory($dataDir) | Out-Null
    $logPath = Join-Path $dataDir 'dispatches.jsonl'

    $response = $event.tool_response
    $usage = $response.usage
    $record = [ordered]@{
        timestamp = [DateTime]::UtcNow.ToString('o')
        session_id = $event.session_id
        agent_id = $response.agentId
        worker_type = $event.tool_input.subagent_type
        worker_name = $event.tool_input.name
        requested_model = $event.tool_input.model
        resolved_model = $response.resolvedModel
        models_used = @($response.modelsUsed)
        fallback_from = $event.tool_input.fallback_from
        fallback_reason = $event.tool_input.fallback_reason
        status = $response.status
        duration_ms = $response.totalDurationMs
        tool_use_count = $response.totalToolUseCount
        final_request_total_tokens = $response.totalTokens
        final_request_usage = if ($null -ne $usage) {
            [ordered]@{
                input_tokens = $usage.input_tokens
                output_tokens = $usage.output_tokens
                cache_creation_input_tokens = $usage.cache_creation_input_tokens
                cache_read_input_tokens = $usage.cache_read_input_tokens
            }
        } else { $null }
        usage_scope = if ($null -ne $usage -or $null -ne $response.totalTokens) { 'final_api_request_only' } else { 'unavailable' }
    }
    $line = $record | ConvertTo-Json -Depth 6 -Compress
    [System.IO.File]::AppendAllText($logPath, $line + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))
} catch {
    # Telemetry must never block a worker call or expose prompt content in hook output.
    [Console]::Error.WriteLine('Model-router usage logging skipped: ' + $_.Exception.GetType().Name)
    exit 0
}
