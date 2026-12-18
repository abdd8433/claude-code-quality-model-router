#!/usr/bin/env bash
set -euo pipefail

raw=$(cat)
[ -z "$raw" ] && exit 0

tool_name=$(printf '%s' "$raw" | jq -r '.tool_name // empty' 2>/dev/null) || exit 0
[ "$tool_name" != "Agent" ] && exit 0

subagent_type=$(printf '%s' "$raw" | jq -r '.tool_input.subagent_type // empty' 2>/dev/null)
requested_model=$(printf '%s' "$raw" | jq -r '.tool_input.model // empty' 2>/dev/null)

is_fable=false
if echo "$requested_model" | grep -iq '^fable$'; then is_fable=true; fi
if echo "$subagent_type" | grep -iqE '(^|:)fable-worker$'; then is_fable=true; fi

[ "$is_fable" = false ] && exit 0

cat <<'EOF'
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":"This worker uses Fable. Approve only if you explicitly want Fable for this task; otherwise deny and retry with the Opus deep worker."}}
EOF
