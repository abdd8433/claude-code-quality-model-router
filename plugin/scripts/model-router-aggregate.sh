#!/usr/bin/env bash
set -euo pipefail

AGGREGATE_FILE="${1:-$HOME/.claude/router-data/aggregate.jsonl}"

if [ ! -f "$AGGREGATE_FILE" ]; then
  echo "No aggregate data yet. Export and import project dispatches first."
  echo "  bash .claude/scripts/model-router-export.sh"
  echo "  bash .claude/scripts/model-router-import.sh <export-file>"
  exit 0
fi

count=$(wc -l < "$AGGREGATE_FILE" | tr -d ' ')
if [ "$count" -eq 0 ]; then
  echo "Aggregate file is empty."
  exit 0
fi

sources=$(jq -r '.source_hash // "unknown"' "$AGGREGATE_FILE" | sort -u | wc -l | tr -d ' ')
echo "Cross-project aggregate report ($sources project source(s), $count total dispatches)"
echo ""

echo "Dispatches by resolved model:"
jq -r '.resolved_model // "unresolved"' "$AGGREGATE_FILE" | sort | uniq -c | while read -r n model; do
  tokens=$(jq -r "select((.resolved_model // \"unresolved\") == \"$model\") | .final_request_total_tokens // 0" "$AGGREGATE_FILE" | awk '{s+=$1} END {print s+0}')
  printf '  %s: %d dispatch(es), %s tokens observed\n' "$model" "$n" "$tokens"
done

echo ""
echo "Fallback events:"
fallbacks=$(jq -r 'select(.fallback_from != null and .fallback_from != "") | .fallback_from' "$AGGREGATE_FILE" | wc -l | tr -d ' ')
if [ "$fallbacks" -gt 0 ]; then
  jq -r 'select(.fallback_from != null and .fallback_from != "") | "\(.fallback_from) → \(.resolved_model // "unknown")"' "$AGGREGATE_FILE" | sort | uniq -c | while read -r n path; do
    printf '  %s: %d time(s)\n' "$path" "$n"
  done
else
  echo "  None recorded."
fi

echo ""
has_cost=false
for model in "haiku" "sonnet" "opus" "fable"; do
  input=$(jq -r "select((.resolved_model // \"\") | test(\"$model\"; \"i\")) | .final_request_usage.input_tokens // 0" "$AGGREGATE_FILE" 2>/dev/null | awk '{s+=$1} END {print s+0}')
  output=$(jq -r "select((.resolved_model // \"\") | test(\"$model\"; \"i\")) | .final_request_usage.output_tokens // 0" "$AGGREGATE_FILE" 2>/dev/null | awk '{s+=$1} END {print s+0}')
  if [ "$input" -gt 0 ] || [ "$output" -gt 0 ]; then
    if [ "$has_cost" = false ]; then
      echo "Estimated cost by tier (approximate, final-request tokens only):"
      has_cost=true
    fi
    case "$model" in
      haiku)  in_rate="0.80"; out_rate="4.00" ;;
      sonnet) in_rate="3.00"; out_rate="15.00" ;;
      opus)   in_rate="15.00"; out_rate="75.00" ;;
      fable)  in_rate="15.00"; out_rate="75.00" ;;
    esac
    cost=$(awk "BEGIN {printf \"%.4f\", ($input * $in_rate / 1000000) + ($output * $out_rate / 1000000)}")
    printf '  %s: ~$%s (input: %s, output: %s)\n' "$model" "$cost" "$input" "$output"
  fi
done

echo ""
echo "These are partial observations from final API requests. Use OpenTelemetry for full accounting."
