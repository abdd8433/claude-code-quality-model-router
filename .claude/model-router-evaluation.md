# Model router evaluation

Status: **initial benchmark complete**. Three representative tasks were run through the adaptive router on 2026-12-18. All passed at the routed tier. Full-run token totals below are from the Agent tool's subagent_tokens field (complete per-worker, but excludes the main session's own usage). A paired fixed-model comparison has not yet been run.

Fable is excluded from automatic routing. Test it only after explicit user permission for the benchmark run. If permission is not granted, use Opus as the deep-task comparison. Record any Fable-specific billing or usage-credit data separately when the provider reports it.

## Compare fairly

1. Select representative tasks with clear acceptance criteria and a way to judge success.
2. Run each task once with the normal fixed-model workflow and once with the adaptive router. Keep the task prompt, starting context, repository state, and acceptance criteria equivalent.
3. Record all model usage, including classification, worker calls, retries, and verification. Capture input, output, cache-read, and cache-write tokens per call when available. Handoffs are already part of request inputs; retries are extra calls whose usage is summed once. Do not add handoff or retry estimates a second time. If exact token data is unavailable, record provider-reported cost and mark token counts unavailable.
4. Compare pass rate first. Compare total tokens/cost and repair effort only among approaches that meet the required quality bar.
5. Change one routing rule at a time and repeat. Keep the simpler baseline when the router does not improve quality-adjusted total cost.

## Run log — initial benchmark (2026-12-18)

| Task ID | Task | Routed to | Effort | Passed? | Subagent tokens | Duration | Tool uses | Retries |
|---|---|---|---|---|---:|---:|---:|---:|
| bench-1 | Count repo files (bounded lookup) | Haiku | low | Yes (43 files, correct) | 43,419 | 13s | 1 | 0 |
| bench-2 | Explain confirm-fable-use.ps1 (code analysis) | Sonnet | medium | Yes (accurate, thorough) | 43,921 | 10s | 1 | 0 |
| bench-3 | Review routing architecture (find gaps) | Opus | high | Yes (found 2 real gaps, both fixed) | 34,588 | 33s | 6 | 0 |

**Pass rate:** 3/3 (100%)
**Findings from bench-3:** (a) no auto-escalation on turn exhaustion — fixed in `164d60e`; (b) coding-worker effort not overridable — clarified in same commit.

### Observations

- Haiku handled the bounded lookup correctly in 1 tool call. Routing was appropriate.
- Sonnet produced a complete, accurate explanation. No escalation needed.
- Opus identified two genuine policy gaps that were subsequently fixed. Justified the stronger tier.
- Token counts are per-worker totals (subagent_tokens), not final-request-only. They do not include the main session's routing overhead.

### Not yet done

- Paired fixed-model comparison (all 3 tasks on a single model) to measure cost delta.
- Full session-level token accounting via OpenTelemetry.

## Run log template

| Task ID | Workflow / model | Passed criteria? | Input | Cache read | Cache write | Output | Total tokens | Cost | Retries / fixes |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| | Fixed baseline | | | | | | | | |
| | Adaptive router | | | | | | | | |

Do not put secrets, private prompts, or sensitive source code in a shared evaluation log.

The `.claude/router-data/dispatches.jsonl` hook ledger is supplemental evidence only: its `final_request_total_tokens` and `final_request_usage` fields cover the worker's final API request, not its full run. It does not capture main-session calls. Do not treat those partial fields as benchmark totals. Use Claude Code OpenTelemetry counters for complete session and subagent usage where supported, or mark the run incomplete.
