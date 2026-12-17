---
name: model-router-stats
description: Summarize local Claude Code subagent dispatch logs, resolved models, durations, and the token usage Claude exposes for each worker's final API request. Use when the user asks for router stats or observed usage.
---

# Model router stats

Run the bundled report against the current project's local dispatch ledger:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/model-router-stats.ps1" -LogPath "${CLAUDE_PROJECT_DIR}/.claude/router-data/dispatches.jsonl"
```

The report shows dispatch count by worker and resolved model, known final-request token totals, and how many dispatches have no usage data. Those token values cover only the final API request in a foreground Agent response; they are not full-run totals. Background launches often have no usage. Do not call the values savings or compare them to a baseline without full, comparable usage accounting and a quality result.

The log omits prompts, task descriptions, and worker response text. It stays in the current project and is excluded from version control. Remove the log file to reset it.
