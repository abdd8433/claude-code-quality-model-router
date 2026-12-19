#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
errors=0
skipped=0

echo "Validating model router..."

has_jq=false
if command -v jq &>/dev/null; then has_jq=true; fi

# JSON files must parse
for f in .claude-plugin/marketplace.json .claude/settings.json plugin/.claude-plugin/plugin.json plugin/hooks/hooks.json; do
  if [ "$has_jq" = true ]; then
    if ! jq empty "$root/$f" 2>/dev/null; then
      echo "FAIL: $f is not valid JSON"
      errors=$((errors + 1))
    fi
  elif python -c "import json" 2>/dev/null || python3 -c "import json" 2>/dev/null; then
    py_cmd="python"
    python -c "import json" 2>/dev/null || py_cmd="python3"
    if ! $py_cmd -c "import json,sys; json.load(open(sys.argv[1]))" "$root/$f" 2>/dev/null; then
      echo "FAIL: $f is not valid JSON"
      errors=$((errors + 1))
    fi
  else
    skipped=$((skipped + 1))
  fi
done

# Required plugin files
required=(
  plugin/agents/quick-worker.md
  plugin/agents/coding-worker.md
  plugin/agents/deep-worker.md
  plugin/agents/fable-worker.md
  plugin/skills/model-router/SKILL.md
  plugin/skills/model-router-stats/SKILL.md
  plugin/hooks/confirm-fable-use.ps1
  plugin/hooks/confirm-fable-use.sh
  plugin/hooks/record-router-usage.ps1
  plugin/hooks/record-router-usage.sh
  plugin/scripts/model-router-stats.ps1
  plugin/scripts/model-router-stats.sh
)
for f in "${required[@]}"; do
  if [ ! -f "$root/$f" ]; then
    echo "FAIL: Missing required plugin file: $f"
    errors=$((errors + 1))
  fi
done

# Fable consent and Opus fallback must be in routing skill
router=$(cat "$root/plugin/skills/model-router/SKILL.md")
if ! echo "$router" | grep -qi 'explicit permission'; then
  echo "FAIL: Fable consent policy must be present in routing skill"
  errors=$((errors + 1))
fi
if ! echo "$router" | grep -qi 'route to the Opus'; then
  echo "FAIL: Opus fallback policy must be present in routing skill"
  errors=$((errors + 1))
fi

# Telemetry hook must not persist prompt or response text (check record block only, ignore comments)
hook=$(cat "$root/plugin/hooks/record-router-usage.ps1")
record_block=$(echo "$hook" | sed -n '/\$record\s*=\s*\[ordered\]@{/,/^[[:space:]]*}/p')
if echo "$record_block" | grep -qiE 'prompt|response_text|tool_input\.description|tool_response\.content'; then
  echo "FAIL: Telemetry hook must not persist prompt or response text"
  errors=$((errors + 1))
fi
hook_sh=$(cat "$root/plugin/hooks/record-router-usage.sh")
record_block_sh=$(echo "$hook_sh" | sed -n '/jq -c/,/2>\/dev\/null/p')
if echo "$record_block_sh" | grep -qiE '\.prompt|\.description|tool_response\.content'; then
  echo "FAIL: Bash telemetry hook must not persist prompt or response text"
  errors=$((errors + 1))
fi

# Fork awareness must be in routing skill
if ! echo "$router" | grep -qi 'fork'; then
  echo "FAIL: Fork-aware routing must be documented in routing skill"
  errors=$((errors + 1))
fi

# Effort levels must be in agent definitions
for agent in quick-worker coding-worker deep-worker fable-worker; do
  if ! grep -q 'effort:' "$root/plugin/agents/$agent.md"; then
    echo "FAIL: $agent.md must specify an effort level"
    errors=$((errors + 1))
  fi
done

# Fable consent guard functional tests (bash) — requires jq
fable_hook="$root/plugin/hooks/confirm-fable-use.sh"
if [ "$has_jq" = true ] && { [ -x "$fable_hook" ] || chmod +x "$fable_hook" 2>/dev/null; }; then
  # Fable worker call must trigger approval
  fable_result=$(echo '{"tool_name":"Agent","tool_input":{"subagent_type":"quality-router:fable-worker","model":"fable"}}' | bash "$fable_hook" 2>/dev/null) || true
  if ! echo "$fable_result" | grep -q '"permissionDecision":"ask"'; then
    echo "FAIL: Bash Fable guard must require approval for fable-worker calls"
    errors=$((errors + 1))
  fi

  # Any Agent call with model=fable must trigger approval
  model_only_result=$(echo '{"tool_name":"Agent","tool_input":{"subagent_type":"custom-worker","model":"fable"}}' | bash "$fable_hook" 2>/dev/null) || true
  if ! echo "$model_only_result" | grep -q '"permissionDecision":"ask"'; then
    echo "FAIL: Bash Fable guard must require approval for any Agent call selecting Fable"
    errors=$((errors + 1))
  fi

  # Opus worker call must pass silently (no output)
  opus_result=$(echo '{"tool_name":"Agent","tool_input":{"subagent_type":"quality-router:deep-worker","model":"opus"}}' | bash "$fable_hook" 2>/dev/null) || true
  if [ -n "$opus_result" ]; then
    echo "FAIL: Bash Fable guard must not prompt for Opus worker"
    errors=$((errors + 1))
  fi

  # Non-Agent tool must pass silently
  non_agent_result=$(echo '{"tool_name":"Bash","tool_input":{"command":"echo test"}}' | bash "$fable_hook" 2>/dev/null) || true
  if [ -n "$non_agent_result" ]; then
    echo "FAIL: Bash Fable guard must not affect non-Agent tools"
    errors=$((errors + 1))
  fi
elif [ "$has_jq" = false ]; then
  echo "SKIP: Fable guard functional tests (jq not installed)"
  skipped=$((skipped + 1))
fi

# Bash telemetry hook functional test — requires jq
usage_hook="$root/plugin/hooks/record-router-usage.sh"
if [ "$has_jq" = true ] && { [ -x "$usage_hook" ] || chmod +x "$usage_hook" 2>/dev/null; }; then
  tmpdir=$(mktemp -d)
  export CLAUDE_PROJECT_DIR="$tmpdir"
  sample_event='{"tool_name":"Agent","session_id":"test-session","tool_input":{"subagent_type":"coding-worker","name":"test-task","model":"sonnet"},"tool_response":{"agentId":"agent-x","resolvedModel":"claude-sonnet-5-5","modelsUsed":["claude-sonnet-5-5"],"status":"completed","totalDurationMs":5000,"totalToolUseCount":3,"totalTokens":8000,"usage":{"input_tokens":5000,"output_tokens":3000,"cache_creation_input_tokens":100,"cache_read_input_tokens":2000}}}'
  echo "$sample_event" | bash "$usage_hook" 2>/dev/null || true
  log_file="$tmpdir/.claude/router-data/dispatches.jsonl"
  if [ ! -f "$log_file" ]; then
    echo "FAIL: Bash telemetry hook did not create dispatch log"
    errors=$((errors + 1))
  elif ! jq empty "$log_file" 2>/dev/null; then
    echo "FAIL: Bash telemetry hook produced invalid JSONL"
    errors=$((errors + 1))
  else
    record=$(head -1 "$log_file")
    if ! echo "$record" | jq -e '.worker_name == "test-task"' >/dev/null 2>&1; then
      echo "FAIL: Bash telemetry hook did not capture worker_name"
      errors=$((errors + 1))
    fi
    if ! echo "$record" | jq -e '.resolved_model == "claude-sonnet-5-5"' >/dev/null 2>&1; then
      echo "FAIL: Bash telemetry hook did not capture resolved_model"
      errors=$((errors + 1))
    fi
  fi
  rm -rf "$tmpdir"
  unset CLAUDE_PROJECT_DIR
elif [ "$has_jq" = false ]; then
  echo "SKIP: Telemetry hook functional tests (jq not installed)"
  skipped=$((skipped + 1))
fi

# Stats script fixture test
if command -v powershell.exe &>/dev/null; then
  fixture="$root/tests/fixtures/sample-dispatches.jsonl"
  output=$(powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$root/.claude/scripts/model-router-stats.ps1" -LogPath "$fixture" 2>&1) || true
  if ! echo "$output" | grep -q 'Total dispatches: 3'; then
    echo "FAIL: Stats script did not produce expected output for fixture (got: $output)"
    errors=$((errors + 1))
  fi
  if ! echo "$output" | grep -qi 'Estimated cost'; then
    echo "FAIL: Stats script should include cost estimation"
    errors=$((errors + 1))
  fi
fi

# Plugin/project sync check
sync_errors=0
for subpath in agents/quick-worker.md agents/coding-worker.md agents/deep-worker.md agents/fable-worker.md skills/model-router/SKILL.md skills/model-router-stats/SKILL.md skills/model-router-aggregate/SKILL.md hooks/confirm-fable-use.ps1 hooks/confirm-fable-use.sh hooks/record-router-usage.ps1 hooks/record-router-usage.sh scripts/model-router-stats.ps1 scripts/model-router-stats.sh scripts/model-router-export.ps1 scripts/model-router-export.sh scripts/model-router-import.ps1 scripts/model-router-import.sh scripts/model-router-aggregate.ps1 scripts/model-router-aggregate.sh; do
  project_file="$root/.claude/$subpath"
  plugin_file="$root/plugin/$subpath"
  if [ -f "$project_file" ] && [ -f "$plugin_file" ]; then
    if ! diff -q "$project_file" "$plugin_file" >/dev/null 2>&1; then
      echo "FAIL: .claude/$subpath and plugin/$subpath are out of sync"
      sync_errors=$((sync_errors + 1))
    fi
  fi
done
errors=$((errors + sync_errors))

if [ "$errors" -gt 0 ]; then
  echo "FAILED: $errors error(s)"
  exit 1
fi

if [ "$skipped" -gt 0 ]; then
  echo "Model router validation passed ($skipped check(s) skipped — install jq for full coverage)."
else
  echo "Model router validation passed."
fi
