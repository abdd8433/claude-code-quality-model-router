#!/usr/bin/env bash
set -euo pipefail

LOG_PATH="${1:-.claude/router-data/dispatches.jsonl}"

if [ ! -f "$LOG_PATH" ]; then
  echo "No dispatch log yet. Delegate a worker, then run this report again."
  exit 0
fi

count=$(wc -l < "$LOG_PATH" | tr -d ' ')
if [ "$count" -eq 0 ]; then
  echo "The dispatch log is empty."
  exit 0
fi

echo "Subagent dispatches by resolved model"
jq -r '.resolved_model // "unresolved"' "$LOG_PATH" | sort | uniq -c | while read -r n model; do
  tokens=$(jq -r "select((.resolved_model // \"unresolved\") == \"$model\") | .final_request_total_tokens // 0" "$LOG_PATH" | awk '{s+=$1} END {print s+0}')
  known=$(jq -r "select((.resolved_model // \"unresolved\") == \"$model\") | select(.final_request_total_tokens != null) | 1" "$LOG_PATH" | wc -l | tr -d ' ')
  missing=$((n - known))
  printf '  %s: %d dispatch(es); final-request tokens observed: %s; usage missing: %d\n' "$model" "$n" "$tokens" "$missing"
done

total_dispatches=$count
known_all=$(jq -r 'select(.final_request_total_tokens != null) | .final_request_total_tokens' "$LOG_PATH" | wc -l | tr -d ' ')
sum_all=$(jq -r 'select(.final_request_total_tokens != null) | .final_request_total_tokens' "$LOG_PATH" | awk '{s+=$1} END {print s+0}')
missing_all=$((total_dispatches - known_all))

echo "Total dispatches: $total_dispatches"
echo "Observed final-request tokens: $sum_all across $known_all dispatch(es)"
echo "Dispatches without token data: $missing_all"

# Cost estimation
has_cost=false
for model in "haiku" "sonnet" "opus" "fable"; do
  input=$(jq -r "select((.resolved_model // \"\") | test(\"$model\"; \"i\")) | .final_request_usage.input_tokens // 0" "$LOG_PATH" 2>/dev/null | awk '{s+=$1} END {print s+0}')
  output=$(jq -r "select((.resolved_model // \"\") | test(\"$model\"; \"i\")) | .final_request_usage.output_tokens // 0" "$LOG_PATH" 2>/dev/null | awk '{s+=$1} END {print s+0}')
  if [ "$input" -gt 0 ] || [ "$output" -gt 0 ]; then
    if [ "$has_cost" = false ]; then
      echo ""
      echo "Estimated cost (approximate, based on final-request tokens only):"
      has_cost=true
    fi
    case "$model" in
      haiku)  in_rate="0.80"; out_rate="4.00" ;;
      sonnet) in_rate="3.00"; out_rate="15.00" ;;
      opus)   in_rate="15.00"; out_rate="75.00" ;;
      fable)  in_rate="15.00"; out_rate="75.00" ;;
    esac
    cost=$(awk "BEGIN {printf \"%.4f\", ($input * $in_rate / 1000000) + ($output * $out_rate / 1000000)}")
    printf '  %s: ~$%s (input: %s, output: %s tokens)\n' "$model" "$cost" "$input" "$output"
  fi
done

echo ""
echo "These are partial final-request observations, not full-run usage or token savings."
echo "Use Claude Code OpenTelemetry counters for full session/subagent rollups."
