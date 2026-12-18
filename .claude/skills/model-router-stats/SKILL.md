---
name: model-router-stats
description: Summarize local Claude Code subagent dispatch logs, resolved models, durations, and the token usage Claude exposes for each worker's final API request. Use when the user asks for router stats or observed usage.
---

# Model router stats

Run the local report script from the project root:

**Windows (PowerShell):**
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .claude/scripts/model-router-stats.ps1
```

**macOS / Linux (bash):**
```bash
bash .claude/scripts/model-router-stats.sh
```

The report reads `.claude/router-data/dispatches.jsonl`. It shows dispatch count by worker and resolved model, known final-request token totals, how many dispatches have no usage data, and approximate cost estimates per model tier. Those token values cover only the final API request in a foreground Agent response; they are not full-run totals. Background launches often have no usage. Do not call the values savings or compare them to a baseline without full, comparable usage accounting and a quality result.

The log omits prompts, task descriptions, and worker response text. It stays local and is excluded from version control. Remove the log file to reset it.
