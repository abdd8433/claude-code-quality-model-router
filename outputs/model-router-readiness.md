# Model router readiness review

## Rating

**9/10 for design coverage; not yet rated on measured savings.** This is a self-assessment by the project authors, not an independent audit. The score covers the implemented policy, usage visibility, privacy, and quality safeguards. It is not a claim that this router has already reduced token use or matched a benchmark.

| Dimension | Rating | Evidence / limit |
|---|---:|---|
| Avoids needless classifier calls | 10/10 | Routes from the current context; no separate model call just to classify a routine task. |
| Task-to-model policy | 9/10 | Explicit direct / Haiku / Sonnet / Opus tiers, with an opt-in Fable route. Aliases remain provider-dependent. |
| Quality protection | 9/10 | Acceptance checks, one evidence-based escalation by default, and no claim of correctness without evidence. |
| Fable consent | 10/10 | Requires approval for the stated task; no approval routes to Opus. |
| Dispatch visibility | 9/10 | A local PostToolUse hook records requested/resolved model, dispatch status, duration, tool count, and available final-request usage. |
| Token accounting | 7/10 | Claude exposes only final-request usage in this hook response; background runs may have no token values. Full-run savings still need OpenTelemetry totals and paired benchmarks. |
| Privacy and overhead | 10/10 | Hook stores no prompts or output, makes no network call, does not call another model, and fails open if logging fails. |

Overall rounded design score: **9/10**. Evidence score for claimed token savings: **not yet measurable**. Keep those ratings separate.

## What changed

- Added `.claude/settings.json` with a local `PostToolUse` hook for the `Agent` tool.
- Added `.claude/hooks/record-router-usage.ps1`, which appends metadata to ignored `.claude/router-data/dispatches.jsonl` and omits prompt, task description, and worker response text.
- Added `/model-router-stats` and its report script. It labels observed token counts as final-request-only and never calls them savings.
- Added worker turn ceilings and sharpened the routing rule to skip handoffs whose overhead exceeds their value.
- Updated the evaluation guide, flow diagram, and calculator to distinguish partial hook telemetry from complete run usage.

The first time the project hook is used, Claude Code must load the project settings in a trusted session. Complete-run comparisons still require equivalent fixed-model and adaptive runs, the same quality bar, and supported OpenTelemetry or provider usage totals.

## Official references

- [Claude Code hooks reference](https://code.claude.com/docs/en/hooks) documents the Agent `PostToolUse` response fields and explicitly limits `totalTokens` / `usage` to the final API request.
- [Claude Code monitoring](https://code.claude.com/docs/en/monitoring-usage) documents OpenTelemetry usage, cost, and token counters for full session monitoring.
- [Claude Code subagents](https://code.claude.com/docs/en/sub-agents) documents model selection and `maxTurns`.
