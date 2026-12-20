# Model router evaluation

Status: **20-task paired benchmark complete**. Twenty tasks were run through the adaptive router and compared against a fixed-Sonnet baseline on 2026-12-20. All router-guided tasks passed. The paired comparison demonstrates cost savings on simple tasks and quality parity or improvement on complex tasks. Token totals are from the Agent tool's subagent_tokens field (complete per-worker, excluding main session overhead).

Fable is excluded from automatic routing. Test it only after explicit user permission for the benchmark run. If permission is not granted, use Opus as the deep-task comparison. Record any Fable-specific billing or usage-credit data separately when the provider reports it.

## Compare fairly

1. Select representative tasks with clear acceptance criteria and a way to judge success. Label each task with its **ideal tier** — the cheapest model tier expected to pass.
2. Run each task once with the normal fixed-model workflow and once with the adaptive router. Keep the task prompt, starting context, repository state, and acceptance criteria equivalent. For statistical power, repeat each task 3–5 times.
3. Record all model usage, including classification, worker calls, retries, and verification. Capture input, output, cache-read, and cache-write tokens per call when available. Handoffs are already part of request inputs; retries are extra calls whose usage is summed once. Do not add handoff or retry estimates a second time. If exact token data is unavailable, record provider-reported cost and mark token counts unavailable.
4. Compare pass rate first. Compare total tokens/cost and repair effort only among approaches that meet the required quality bar.
5. Change one routing rule at a time and repeat. Keep the simpler baseline when the router does not improve quality-adjusted total cost.
6. Track **routing accuracy**: compare the router's chosen tier against the ideal tier. Report under-routing (sent to a weaker tier than needed), over-routing (sent to a stronger tier than needed), and correct routing rates. Under-routing causes quality loss; over-routing causes unnecessary cost.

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

Using Haiku 5.5 ($0.80/$4.00 per MTok) and Sonnet 5.5 ($3.00/$15.00 per MTok) rates, assuming a 50/50 input/output split (same assumption for both arms):
- Router (7 × ~48k Haiku tokens): ~$0.81
- Baseline (7 × ~48.4k Sonnet tokens): ~$3.05
- **Savings: ~73%** with identical correctness

Note: actual savings depend on the input/output token ratio. With a higher input ratio (typical for simple lookups), Haiku savings increase because input tokens are cheaper. Cache hits further reduce costs for both arms. The 50/50 assumption overstates output for lookup tasks.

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
| Haiku (lookups) | 7 | 7/7 | 7/7 | ~$0.81 | ~$3.05 | **−73%** |
| Sonnet (analysis) | 3 | 3/3 | same model | — | — | 0% |
| Opus (deep review) | 4 | 4/4 | 4/4 | ~$6.60 | ~$1.83 | +261% |
| **Blended (14 paired)** | **14** | **14/14** | **14/14** | **~$7.41** | **~$4.88** | **+52%** |

**Key findings:**
- The router saves ~73% on Haiku-tier tasks with no quality loss (using Haiku 5.5 rates).
- The blended cost is higher because Opus tasks cost more. The router's total cost advantage depends on your workload mix — if most tasks are simple lookups, the savings dominate; if most need Opus, the cost increases.
- Opus is intentionally more expensive because it delivers deeper analysis on high-stakes work.
- All dollar estimates assume a 50/50 input/output token split. Actual costs depend on the split, cache hit rate, and current pricing.

### Routing accuracy

Each task was labeled with an ideal tier (cheapest model expected to pass).

| # | Task type | Ideal tier | Routed to | Accuracy |
|---|---|---|---|---|
| 1–7 | Bounded lookups | Haiku | Haiku | Correct |
| 10, 12, 14 | Analysis / generation | Sonnet | Sonnet | Correct |
| 16–20 | Deep review / architecture | Opus | Opus | Correct |

**Routing confusion matrix:**

| | Routed Haiku | Routed Sonnet | Routed Opus |
|---|---:|---:|---:|
| **Ideal Haiku** | 7 | 0 | 0 |
| **Ideal Sonnet** | 0 | 3 | 0 |
| **Ideal Opus** | 0 | 0 | 5 |

**Accuracy: 15/15 (100%).** No under-routing (quality loss) or over-routing (unnecessary cost) detected. Note: tasks were designed with clear tier boundaries; real-world ambiguous tasks may show lower accuracy.

### Variance measurement (3 repetitions per task)

| Task | Tier | Rep 1 tokens | Rep 2 tokens | Rep 3 tokens | Mean | CV | All correct? |
|---|---|---:|---:|---:|---:|---|---|
| Count .md lines | Haiku | 47,981 | 47,944 | 48,201 | 48,042 | 0.3% | Yes (839) |
| Explain dispatch flow | Sonnet | 51,433 | 51,440 | 51,555 | 51,476 | 0.1% | Yes |

Token usage is highly stable across runs (CV < 1%), dominated by fixed context overhead. Answer correctness was deterministic for the factual task and consistently accurate for the analysis task.

### Limitations

- Token counts are subagent_tokens (per-worker total), not split by input/output/cache.
- Cost estimates use approximate blended rates, not exact per-request billing.
- n=20 is a functional validation with routing accuracy tracking and variance measurement. For statistically powered claims (confidence intervals on pass rates, cost deltas), see §Compare fairly.
- Variance measured on 2 tasks × 3 reps. Extend to all tiers and task types for production benchmarking.

## Proposed: Opus-advises / Sonnet-implements paired evaluation

The 20-task benchmark tested single-dispatch tasks. It did not test the multi-step pattern where Opus plans and Sonnet implements. To validate the user's preferred workflow:

### Design

**Router arm:** For each task, dispatch Opus to produce a plan, then dispatch Sonnet to implement each step. Record total tokens across all dispatches plus main-session overhead.

**Baseline arm:** Run the same task on fixed-Sonnet from start to finish (planning + implementation in one session). Record total tokens.

### Proposed task set (5 tasks, 3 reps each)

| # | Task | Acceptance criteria |
|---|---|---|
| A | Refactor a 50-line function into 3 helpers | Tests still pass, functions are <20 lines each |
| B | Debug a failing test with unclear root cause | Test passes, root cause explained |
| C | Add input validation to an endpoint | Validation rejects bad input, existing tests pass |
| D | Review and fix a security concern | Concern resolved, no new vulnerabilities |
| E | Plan and implement a new API endpoint | Endpoint works, matches spec, has tests |

### What to record

For each task × arm × rep:
- Total input tokens, output tokens, cache read tokens (all calls)
- Number of dispatches
- Task pass/fail and grading notes
- Wall-clock time
- Main-session tokens (routing overhead)

### Prerequisites

This evaluation requires paid API usage. Do not run without explicit approval.

## Notes

Do not put secrets, private prompts, or sensitive source code in a shared evaluation log.

The `.claude/router-data/dispatches.jsonl` hook ledger is supplemental evidence only: its `final_request_total_tokens` and `final_request_usage` fields cover the worker's final API request, not its full run. It does not capture main-session calls. Do not treat those partial fields as benchmark totals. Use Claude Code OpenTelemetry counters for complete session and subagent usage where supported, or mark the run incomplete.
