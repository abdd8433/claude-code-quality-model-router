$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$errors = 0

# JSON files must parse
$jsonFiles = @(
    '.claude-plugin/marketplace.json',
    '.claude/settings.json',
    'plugin/.claude-plugin/plugin.json',
    'plugin/hooks/hooks.json'
)
foreach ($relative in $jsonFiles) {
    try {
        Get-Content -LiteralPath (Join-Path $root $relative) -Raw | ConvertFrom-Json | Out-Null
    } catch {
        Write-Output "FAIL: $relative is not valid JSON"
        $errors++
    }
}

# Required plugin files (now includes bash variants)
$required = @(
    'plugin/agents/quick-worker.md',
    'plugin/agents/coding-worker.md',
    'plugin/agents/deep-worker.md',
    'plugin/agents/fable-worker.md',
    'plugin/skills/model-router/SKILL.md',
    'plugin/skills/model-router-stats/SKILL.md',
    'plugin/hooks/confirm-fable-use.ps1',
    'plugin/hooks/confirm-fable-use.sh',
    'plugin/hooks/record-router-usage.ps1',
    'plugin/hooks/record-router-usage.sh',
    'plugin/scripts/model-router-stats.ps1',
    'plugin/scripts/model-router-stats.sh'
)
foreach ($relative in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $relative))) {
        Write-Output "FAIL: Missing required plugin file: $relative"
        $errors++
    }
}

# Fable consent, Opus fallback, and fork awareness in routing skill
$router = Get-Content -LiteralPath (Join-Path $root 'plugin/skills/model-router/SKILL.md') -Raw
if ($router -notmatch '(?i)explicit permission' -or $router -notmatch '(?i)route to the Opus') {
    Write-Output 'FAIL: Fable consent and Opus fallback policy must be present.'
    $errors++
}
if ($router -notmatch '(?i)fork') {
    Write-Output 'FAIL: Fork-aware routing must be documented in routing skill.'
    $errors++
}

# Effort levels in agent definitions
foreach ($agent in @('quick-worker', 'coding-worker', 'deep-worker', 'fable-worker')) {
    $agentContent = Get-Content -LiteralPath (Join-Path $root "plugin/agents/$agent.md") -Raw
    if ($agentContent -notmatch 'effort:') {
        Write-Output "FAIL: $agent.md must specify an effort level."
        $errors++
    }
}

# Telemetry hook must not persist prompt or response text (PowerShell)
$hook = Get-Content -LiteralPath (Join-Path $root 'plugin/hooks/record-router-usage.ps1') -Raw
$recordBlock = [regex]::Match($hook, '(?s)\$record\s*=\s*\[ordered\]@\{.*?\n\s*\}')
if (-not $recordBlock.Success) {
    Write-Output 'FAIL: Telemetry record block was not found.'
    $errors++
}
if ($recordBlock.Value -match '(?i)prompt|response_text|tool_input\.description|tool_response\.content') {
    Write-Output 'FAIL: Telemetry hook must not persist prompt or response text.'
    $errors++
}

# Fable consent guard tests
$consentHook = Join-Path $root 'plugin/hooks/confirm-fable-use.ps1'

$fableCall = @{ tool_name = 'Agent'; tool_input = @{ subagent_type = 'quality-router:fable-worker'; model = 'fable' } } | ConvertTo-Json -Compress
$consent = (& $consentHook -InputJson $fableCall | ConvertFrom-Json)
if ($consent.hookSpecificOutput.permissionDecision -ne 'ask') {
    Write-Output 'FAIL: Fable worker calls must require explicit user approval.'
    $errors++
}

$modelOnlyCall = @{ tool_name = 'Agent'; tool_input = @{ subagent_type = 'custom-worker'; model = 'fable' } } | ConvertTo-Json -Compress
$modelOnlyConsent = (& $consentHook -InputJson $modelOnlyCall | ConvertFrom-Json)
if ($modelOnlyConsent.hookSpecificOutput.permissionDecision -ne 'ask') {
    Write-Output 'FAIL: Any Agent call explicitly selecting Fable must require approval.'
    $errors++
}

$opusCall = @{ tool_name = 'Agent'; tool_input = @{ subagent_type = 'quality-router:deep-worker'; model = 'opus' } } | ConvertTo-Json -Compress
$opusDecision = (& $consentHook -InputJson $opusCall | ConvertFrom-Json -ErrorAction SilentlyContinue)
if ($null -ne $opusDecision) {
    Write-Output 'FAIL: The Fable guard must not prompt for the Opus worker.'
    $errors++
}

$nonAgentCall = @{ tool_name = 'Bash'; tool_input = @{ command = 'Write-Output test' } } | ConvertTo-Json -Compress
$nonAgentDecision = (& $consentHook -InputJson $nonAgentCall | ConvertFrom-Json -ErrorAction SilentlyContinue)
if ($null -ne $nonAgentDecision) {
    Write-Output 'FAIL: The Fable guard must not affect non-Agent tools.'
    $errors++
}

# Stats script fixture test
$fixture = Join-Path $root 'tests/fixtures/sample-dispatches.jsonl'
if (Test-Path -LiteralPath $fixture) {
    $statsOutput = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root '.claude/scripts/model-router-stats.ps1') -LogPath $fixture 2>&1 | Out-String
    if ($statsOutput -notmatch 'Total dispatches: 3') {
        Write-Output "FAIL: Stats script did not produce expected output for fixture."
        $errors++
    }
    if ($statsOutput -notmatch '(?i)Estimated cost') {
        Write-Output "FAIL: Stats script should include cost estimation."
        $errors++
    }
    if ($statsOutput -notmatch '(?i)partial final-request') {
        Write-Output "FAIL: Stats script should include the disclaimer."
        $errors++
    }
}

# Plugin/project sync check
$syncPaths = @(
    'agents/quick-worker.md',
    'agents/coding-worker.md',
    'agents/deep-worker.md',
    'agents/fable-worker.md',
    'skills/model-router/SKILL.md',
    'skills/model-router-stats/SKILL.md',
    'skills/model-router-aggregate/SKILL.md',
    'hooks/confirm-fable-use.ps1',
    'hooks/confirm-fable-use.sh',
    'hooks/record-router-usage.ps1',
    'hooks/record-router-usage.sh',
    'scripts/model-router-stats.ps1',
    'scripts/model-router-stats.sh',
    'scripts/model-router-export.ps1',
    'scripts/model-router-export.sh',
    'scripts/model-router-import.ps1',
    'scripts/model-router-import.sh',
    'scripts/model-router-aggregate.ps1',
    'scripts/model-router-aggregate.sh'
)
foreach ($subpath in $syncPaths) {
    $projectFile = Join-Path $root ".claude/$subpath"
    $pluginFile = Join-Path $root "plugin/$subpath"
    if ((Test-Path $projectFile) -and (Test-Path $pluginFile)) {
        $projHash = (Get-FileHash -LiteralPath $projectFile -Algorithm SHA256).Hash
        $plugHash = (Get-FileHash -LiteralPath $pluginFile -Algorithm SHA256).Hash
        if ($projHash -ne $plugHash) {
            Write-Output "FAIL: .claude/$subpath and plugin/$subpath are out of sync."
            $errors++
        }
    }
}

if ($errors -gt 0) {
    throw "FAILED: $errors error(s)"
}

Write-Output 'Model router validation passed.'
