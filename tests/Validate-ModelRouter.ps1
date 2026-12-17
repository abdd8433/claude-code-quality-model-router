$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$jsonFiles = @(
    '.claude-plugin/marketplace.json',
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

Write-Output 'Model router validation passed.'
