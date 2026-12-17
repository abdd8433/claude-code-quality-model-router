$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$jsonFiles = @(
    '.claude-plugin/marketplace.json',
    '.claude/settings.json',
    'plugin/.claude-plugin/plugin.json',
    'plugin/hooks/hooks.json'
)
foreach ($relative in $jsonFiles) {
    Get-Content -LiteralPath (Join-Path $root $relative) -Raw | ConvertFrom-Json | Out-Null
}

$required = @(
    'plugin/agents/quick-worker.md',
    'plugin/agents/coding-worker.md',
    'plugin/agents/deep-worker.md',
    'plugin/agents/fable-worker.md',
    'plugin/skills/model-router/SKILL.md',
    'plugin/skills/model-router-stats/SKILL.md',
    'plugin/hooks/confirm-fable-use.ps1',
    'plugin/hooks/record-router-usage.ps1',
    'plugin/scripts/model-router-stats.ps1'
)
foreach ($relative in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $relative))) {
        throw "Missing required plugin file: $relative"
    }
}

$router = Get-Content -LiteralPath (Join-Path $root 'plugin/skills/model-router/SKILL.md') -Raw
if ($router -notmatch '(?i)explicit permission' -or $router -notmatch '(?i)route to the Opus') {
    throw 'Fable consent and Opus fallback policy must be present.'
}

$hook = Get-Content -LiteralPath (Join-Path $root 'plugin/hooks/record-router-usage.ps1') -Raw
$recordBlock = [regex]::Match($hook, '(?s)\$record\s*=\s*\[ordered\]@\{.*?\n\s*\}')
if (-not $recordBlock.Success) { throw 'Telemetry record block was not found.' }
if ($recordBlock.Value -match '(?i)prompt|response_text|tool_input\.description|tool_response\.content') {
    throw 'Telemetry hook must not persist prompt or response text.'
}

$consentHook = Join-Path $root 'plugin/hooks/confirm-fable-use.ps1'
$fableCall = @{ tool_name = 'Agent'; tool_input = @{ subagent_type = 'quality-router:fable-worker'; model = 'fable' } } | ConvertTo-Json -Compress
$consent = (& $consentHook -InputJson $fableCall | ConvertFrom-Json)
if ($consent.hookSpecificOutput.permissionDecision -ne 'ask') {
    throw 'Fable worker calls must require explicit user approval.'
}
$modelOnlyCall = @{ tool_name = 'Agent'; tool_input = @{ subagent_type = 'custom-worker'; model = 'fable' } } | ConvertTo-Json -Compress
$modelOnlyConsent = (& $consentHook -InputJson $modelOnlyCall | ConvertFrom-Json)
if ($modelOnlyConsent.hookSpecificOutput.permissionDecision -ne 'ask') {
    throw 'Any Agent call explicitly selecting Fable must require approval.'
}
$opusCall = @{ tool_name = 'Agent'; tool_input = @{ subagent_type = 'quality-router:deep-worker'; model = 'opus' } } | ConvertTo-Json -Compress
$opusDecision = (& $consentHook -InputJson $opusCall | ConvertFrom-Json -ErrorAction SilentlyContinue)
if ($null -ne $opusDecision) { throw 'The Fable guard must not prompt for the Opus worker.' }
$nonAgentCall = @{ tool_name = 'Bash'; tool_input = @{ command = 'Write-Output test' } } | ConvertTo-Json -Compress
$nonAgentDecision = (& $consentHook -InputJson $nonAgentCall | ConvertFrom-Json -ErrorAction SilentlyContinue)
if ($null -ne $nonAgentDecision) { throw 'The Fable guard must not affect non-Agent tools.' }

Write-Output 'Model router validation passed.'
