---
name: model-router-aggregate
description: Export project dispatch data, import into a user-level aggregate, and report cross-project routing stats. Use when the user wants to compare routing patterns across projects.
---

# Model router aggregate

Cross-project dispatch data: export, import, and report.

## Export project dispatches (privacy-safe)

Strips session_id, agent_id, and worker_name. Keeps only routing metadata and token usage.

**Windows:**
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .claude/scripts/model-router-export.ps1
```

**macOS / Linux:**
```bash
bash .claude/scripts/model-router-export.sh
```

Output: `.claude/router-data/router-export-<date>.jsonl`

## Import into user-level aggregate

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .claude/scripts/model-router-import.ps1 -ExportFile <path>
```

```bash
bash .claude/scripts/model-router-import.sh <path>
```

Records are tagged with a hashed source identifier (not the project name). Aggregate file: `~/.claude/router-data/aggregate.jsonl`.

## Cross-project report

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .claude/scripts/model-router-aggregate.ps1
```

```bash
bash .claude/scripts/model-router-aggregate.sh
```

Shows: dispatch count by model across all projects, fallback events, and estimated cost per tier. Same caveats as the project-level report — partial final-request data, not full-run totals.
