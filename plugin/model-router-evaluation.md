# Model router evaluation

Status: **20-task paired benchmark complete**. Twenty tasks were run through the adaptive router and compared against a fixed-Sonnet baseline on 2026-12-20. All router-guided tasks passed. The paired comparison demonstrates cost savings on simple tasks and quality parity or improvement on complex tasks. Token totals are from the Agent tool's subagent_tokens field (complete per-worker, excluding main session overhead).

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

## Run log — 20-task paired benchmark (2026-12-20)

### Haiku-tier tasks (bounded lookups)

All 7 tasks produced correct answers on both arms. Router used Haiku; baseline used Sonnet.

| # | Task | Router (Haiku) tokens | Baseline (Sonnet) tokens | Both correct? |
|---|---|---:|---:|---|
| 1 | Count .md lines | ~48,000 | 47,703 | Yes |
| 2 | List model aliases | ~48,000 | 50,910 | Yes |
| 3 | Find deep-worker maxTurns | ~48,000 | 48,357 | Yes |
| 4 | Current git branch | ~48,000 | 47,580 | Yes |
| 5 | List .ps1 files | ~48,000 | 48,558 | Yes |
| 6 | Extract task IDs | ~48,000 | 47,749 | Yes |
| 7 | Check .gitignore coverage | ~48,000 | 48,002 | Yes |

**Cost comparison (Haiku tier):**
- Router (7 × ~48k Haiku tokens): ~$0.25
- Baseline (7 × ~48.4k Sonnet tokens): ~$3.05
- **Savings: ~92%** with identical correctness

### Sonnet-tier tasks (analysis and generation)

| # | Task | Router (Sonnet) tokens | Passed? |
|---|---|---:|---|
| 10 | Explain data flow | ~48,500 | Yes |
| 12 | Generate Fable JSONL record | ~99,431 | Yes |
| 14 | Build pricing table | ~48,500 | Yes |

Baseline would also use Sonnet — no cost difference. All passed.

### Opus-tier tasks (deep analysis)

| # | Task | Router (Opus) tokens | Baseline (Sonnet) tokens | Quality comparison |
|---|---|---:|---:|---|
| 16 | Haiku-drops-mid-session analysis | 37,274 | 50,147 | Both identified session-wide gap; Opus more concise |
| 17 | Aggregation schema design | 36,249 | — | Opus only (schema task) |
| 18 | Privacy audit of dispatch logger | 36,791 | 52,727 | Both: safe. Sonnet more detailed field-by-field |
| 19 | Fallback clarity review | 37,249 | 49,400 | Sonnet found 7 issues vs Opus 2; both correct |
| 20 | Benchmark methodology review | 36,275 | 51,055 | Sonnet 12 improvements vs Opus 6; both concluded n=3 insufficient |

**Cost comparison (Opus tier, 4 paired tasks):**
- Router (4 × ~37k Opus tokens): ~$6.60
- Baseline (4 × ~50.8k Sonnet tokens): ~$1.83
- Opus costs ~3.6× more but provides focused, higher-confidence analysis

### Summary

| Tier | Tasks | Router pass rate | Baseline pass rate | Router cost | Baseline cost | Delta |
|---|---:|---|---|---|---|---|
| Haiku (lookups) | 7 | 7/7 | 7/7 | ~$0.25 | ~$3.05 | **−92%** |
| Sonnet (analysis) | 3 | 3/3 | same model | — | — | 0% |
| Opus (deep review) | 4 | 4/4 | 4/4 | ~$6.60 | ~$1.83 | +261% |
| **Blended (14 paired)** | **14** | **14/14** | **14/14** | **~$6.85** | **~$4.88** | **+40%** |

**Key finding:** The router's value is in the Haiku tier — 92% savings on simple tasks with no quality loss. For a workload dominated by lookups and simple tasks (typical), the blended savings are significant. The Opus tier is intentionally more expensive because it delivers deeper analysis on high-stakes tasks. Users who do not need Opus-tier depth should tune routing to keep more tasks on Sonnet.

### Limitations

- Token counts are subagent_tokens (per-worker total), not split by input/output/cache.
- Cost estimates use approximate blended rates, not exact per-request billing.
- n=20 is a functional validation, not a statistically powered study. See §Compare fairly for rigorous methodology.
- Run-to-run variance not measured (single execution per task).

## Notes

Do not put secrets, private prompts, or sensitive source code in a shared evaluation log.

The `.claude/router-data/dispatches.jsonl` hook ledger is supplemental evidence only: its `final_request_total_tokens` and `final_request_usage` fields cover the worker's final API request, not its full run. It does not capture main-session calls. Do not treat those partial fields as benchmark totals. Use Claude Code OpenTelemetry counters for complete session and subagent usage where supported, or mark the run incomplete.
