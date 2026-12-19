#!/usr/bin/env bash
set -euo pipefail

LOG_PATH="${1:-.claude/router-data/dispatches.jsonl}"
OUTPUT_DIR="${2:-.claude/router-data}"

if [ ! -f "$LOG_PATH" ]; then
  echo "No dispatch log found at $LOG_PATH"
  exit 1
fi

date_stamp=$(date -u +%Y%m%d-%H%M%S)
output_file="$OUTPUT_DIR/router-export-$date_stamp.jsonl"

jq -c '{
  worker_type: .worker_type,
  requested_model: .requested_model,
  resolved_model: .resolved_model,
  fallback_from: .fallback_from,
  fallback_reason: .fallback_reason,
  status: .status,
  duration_ms: .duration_ms,
  tool_use_count: .tool_use_count,
  final_request_total_tokens: .final_request_total_tokens,
  final_request_usage: .final_request_usage,
  usage_scope: .usage_scope,
  timestamp: .timestamp
}' "$LOG_PATH" > "$output_file"

count=$(wc -l < "$output_file" | tr -d ' ')
echo "Exported $count dispatch records to $output_file"
echo "Stripped: session_id, agent_id, worker_name (privacy-safe)"
