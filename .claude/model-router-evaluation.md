# Model router evaluation

Status: **not benchmarked**. A local hook now records Agent dispatches and any final-request usage Claude exposes. No representative paired task set or full-run usage totals have been collected yet.

Fable is excluded from automatic routing. Test it only after explicit user permission for the benchmark run. If permission is not granted, use Opus as the deep-task comparison. Record any Fable-specific billing or usage-credit data separately when the provider reports it.

## Compare fairly

1. Select representative tasks with clear acceptance criteria and a way to judge success.
2. Run each task once with the normal fixed-model workflow and once with the adaptive router. Keep the task prompt, starting context, repository state, and acceptance criteria equivalent.
3. Record all model usage, including classification, worker calls, retries, and verification. Capture input, output, cache-read, and cache-write tokens per call when available. Handoffs are already part of request inputs; retries are extra calls whose usage is summed once. Do not add handoff or retry estimates a second time. If exact token data is unavailable, record provider-reported cost and mark token counts unavailable.
4. Compare pass rate first. Compare total tokens/cost and repair effort only among approaches that meet the required quality bar.
5. Change one routing rule at a time and repeat. Keep the simpler baseline when the router does not improve quality-adjusted total cost.

## Run log template

| Task ID | Workflow / model | Passed criteria? | Input | Cache read | Cache write | Output | Total tokens | Cost | Retries / fixes |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| | Fixed baseline | | | | | | | | |
| | Adaptive router | | | | | | | | |

Do not put secrets, private prompts, or sensitive source code in a shared evaluation log.

The `.claude/router-data/dispatches.jsonl` hook ledger is supplemental evidence only: its `final_request_total_tokens` and `final_request_usage` fields cover the worker's final API request, not its full run. It does not capture main-session calls. Do not treat those partial fields as benchmark totals. Use Claude Code OpenTelemetry counters for complete session and subagent usage where supported, or mark the run incomplete.
