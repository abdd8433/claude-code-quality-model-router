#!/usr/bin/env bash
set -euo pipefail

raw=$(cat) || true
[ -z "$raw" ] && exit 0

tool_name=$(printf '%s' "$raw" | jq -r '.tool_name // empty' 2>/dev/null) || exit 0
[ "$tool_name" != "Agent" ] && exit 0

project_root="${CLAUDE_PROJECT_DIR:-}"
if [ -z "$project_root" ]; then
  project_root=$(printf '%s' "$raw" | jq -r '.cwd // empty' 2>/dev/null) || true
fi
[ -z "$project_root" ] && exit 0

data_dir="$project_root/.claude/router-data"
mkdir -p "$data_dir"
log_path="$data_dir/dispatches.jsonl"

record=$(printf '%s' "$raw" | jq -c '{
  timestamp: (now | todate),
  session_id: .session_id,
  agent_id: .tool_response.agentId,
  worker_type: .tool_input.subagent_type,
  worker_name: .tool_input.name,
  requested_model: .tool_input.model,
  resolved_model: .tool_response.resolvedModel,
  models_used: (.tool_response.modelsUsed // []),
  fallback_from: .tool_input.fallback_from,
  fallback_reason: .tool_input.fallback_reason,
  status: .tool_response.status,
  duration_ms: .tool_response.totalDurationMs,
  tool_use_count: .tool_response.totalToolUseCount,
  final_request_total_tokens: .tool_response.totalTokens,
  final_request_usage: (if .tool_response.usage then {
    input_tokens: .tool_response.usage.input_tokens,
    output_tokens: .tool_response.usage.output_tokens,
    cache_creation_input_tokens: .tool_response.usage.cache_creation_input_tokens,
    cache_read_input_tokens: .tool_response.usage.cache_read_input_tokens
  } else null end),
  usage_scope: (if (.tool_response.usage // .tool_response.totalTokens) then "final_api_request_only" else "unavailable" end)
}' 2>/dev/null) || exit 0

printf '%s\n' "$record" >> "$log_path"
