param([string]$InputJson)
$ErrorActionPreference = 'Stop'

try {
    if ($PSBoundParameters.ContainsKey('InputJson')) {
        $raw = $InputJson
    } else {
        $raw = [Console]::In.ReadToEnd()
    }
    if ([string]::IsNullOrWhiteSpace($raw)) { return }
    $event = $raw | ConvertFrom-Json -ErrorAction Stop
    if ($event.tool_name -ne 'Agent') { return }

    $agentType = [string]$event.tool_input.subagent_type
    $requestedModel = [string]$event.tool_input.model
    $isFable = $requestedModel -match '(?i)^fable$' -or $agentType -match '(?i)(^|:)fable-worker$'
    if (-not $isFable) { return }

    @{
        hookSpecificOutput = @{
            hookEventName = 'PreToolUse'
            permissionDecision = 'ask'
            permissionDecisionReason = 'This worker uses Fable. Approve only if you explicitly want Fable for this task; otherwise deny and retry with the Opus deep worker.'
        }
    } | ConvertTo-Json -Depth 4 -Compress
} catch {
    @{
        hookSpecificOutput = @{
            hookEventName = 'PreToolUse'
            permissionDecision = 'deny'
            permissionDecisionReason = 'The Fable consent guard could not inspect this worker call. Retry with a non-Fable worker.'
        }
    } | ConvertTo-Json -Depth 4 -Compress
}
