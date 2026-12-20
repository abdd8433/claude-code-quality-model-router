---
name: model-router
description: Route Claude Code work to the least expensive suitable subagent, escalating only when risk or evidence warrants it. Use for implementation, research, debugging, and review tasks where model efficiency matters.
---

# Model router

Invoke `/model-router` when you want this policy applied. A skill is guidance for Claude, not an enforcement hook: Claude may still answer directly, and subagent model aliases must be supported by the active provider. For mandatory routing, a host-level router or gateway is needed.

Choose the route before delegating. Do not call a separate model just to classify an ordinary task; use the request and current context. The purpose is to minimize total effort and cost while meeting the task's acceptance criteria, not to minimize output tokens at the expense of correctness. Count the routing call, worker call, handoff, retries, and verification as part of the total cost. Use the built-in Agent tool's requested model field so the selected worker tier is explicit; model aliases are provider-dependent.

## Route selection

- **Fork (subagent_type: "fork"):** when the worker needs context already in the current session, fork the parent instead of launching a fresh subagent. Forks share the prompt cache, making them dramatically cheaper than fresh workers for related work. Use fresh subagents only for independent work that does not benefit from the parent's accumulated context. A fork inherits the parent's model; override with the `model` field when a different tier is needed.
- **Quick worker (Haiku):** bounded, low-risk work with clear instructions: locate a symbol, summarize a short file, make a mechanical change, or answer a straightforward question from supplied context. Set effort to `low` or `medium`.
- **Coding worker (Sonnet):** ordinary implementation, focused debugging, moderate research, or tasks needing a few dependent steps. The agent defaults to `medium` effort; override to `high` via the Agent tool's `effort` parameter for nuanced work that does not warrant Opus.
- **Deep worker (Opus):** ambiguous requirements, architecture, difficult root-cause analysis, security-sensitive changes, broad refactors, or work where a wrong answer is expensive. Set effort to `high` or `xhigh`.
- **Fable worker (Fable):** exceptionally long, open-ended autonomous work that is likely to benefit from sustained investigation and self-verification. Before selecting Fable, ask the user for explicit permission unless they have already approved Fable for the current scope. The installed PreToolUse guard also asks for approval before a Fable worker call, even if this skill was bypassed. If permission is declined, not given, or unavailable, route to the Opus deep worker. Never launch Fable while awaiting an answer. Set effort to `high` or above.
- **No delegation:** answer directly when the main session already has enough context and delegation would duplicate work or add handoff overhead.

## Model fallback

**Unavailable** means the dispatch is rejected before the worker produces any output: unknown alias, model not offered, or account restriction. A model-unavailable error surfaces before work starts; if the worker ran and returned a result or partial result, treat it as a task outcome, not a model failure.

**Transient errors** (rate limits, timeouts, 5xx) are not unavailability. Retry the same model once after a short wait. Only treat repeated or non-transient errors as unavailable.

When a model is unavailable, retry once at the next tier:

- Haiku unavailable → Sonnet
- Sonnet unavailable → Opus
- Opus unavailable → answer in the main session (do not auto-escalate to Fable)
- Fable unavailable → Opus (already stated in the Fable rule)

Reuse the original brief; keep the original effort setting unless the new tier's default is higher. When a model becomes unavailable mid-session, treat it as unavailable for all remaining dispatches in that session — route directly to its fallback tier without attempting the original again.

Do not fall back for task failures (wrong output, missed acceptance criteria, worker-reported uncertainty, or exhausted turn budget) — those follow the escalation rule in §Escalation and verification. If the fallback target is also unavailable, stop and report rather than chaining a second fallback. When a fallback occurs, note the original tier and the reason in your report so the dispatch log captures it.

## Stop before routing when overhead exceeds value

- Keep one-step answers, tiny edits, and work already fully understood in the main session.
- Delegate only a bounded subtask whose likely work is larger than its handoff and review overhead.
- Avoid fan-out for dependent work. Parallelize only independent work when latency matters more than duplicated context.
- Give each worker the smallest sufficient brief; ask for a compact result, not a re-summary of the full conversation.
- Set a bounded turn budget for workers. If a worker reaches it, inspect the partial result and decide whether a single justified escalation is better than restarting.

When uncertain between two routes, choose the stronger route if the task is high impact or hard to verify. Otherwise start with the cheaper route only if its output can be checked cheaply; if not, use the stronger route. Model aliases are provider-dependent, so use only models available in the active Claude Code provider.

Fable is an opt-in exception, not the automatic next step after Opus. Ask once, state that the task would use Fable, and mention that provider billing/usage-credit behavior may differ. A yes applies only to the stated task unless the user explicitly grants broader permission. A no, no response, unsupported model, or unavailable approval channel means use Opus instead.

## Multi-step routing: Opus advises, Sonnet implements

For non-trivial work, split planning from implementation:

1. Dispatch the **deep worker (Opus)** to analyze the problem, identify risks, and produce a concrete plan with scoped steps.
2. For each clearly scoped step, dispatch the **coding worker (Sonnet)** with the plan step, relevant files, and constraints.
3. After implementation, verify results in the main session or dispatch Opus again for a focused review if the changes are high-risk.

This avoids paying Opus rates for routine implementation while keeping its judgment for decisions that matter. Skip this pattern for work small enough that splitting would add more overhead than it saves.

## Handoff

Give a worker only the context it needs:

1. Desired outcome.
2. Relevant files or evidence.
3. Constraints and things it must not change.
4. A short, observable definition of done.

Ask for concise findings and changed-file names. Do not ask for a long explanation or repeated summaries.

## Escalation and verification

Escalate at most once by default, and only when a concrete signal appears: the worker reports uncertainty, misses an acceptance criterion, encounters contradictory evidence, cannot resolve a failure, exhausts its turn budget without completing the task, or the task reveals higher risk than expected. When a worker exhausts its turn budget, treat the partial result as a concrete failure signal and re-dispatch to the next stronger tier with the partial result and remaining work. Pass forward the failed criterion and relevant evidence; do not restart with the full conversation unless needed. If the stronger route also fails, stop and report the blocker rather than silently looping.

Verify in proportion to risk. Use deterministic checks already available in the project where appropriate. For low-risk, easily checked tasks, inspect the result once rather than launching a second model. For high-impact work, request an independent review focused on likely failure modes. Never claim a result is exact or verified unless evidence supports that claim. Define observable acceptance criteria before delegation and apply the cheapest check that proves them. Do not launch a second model just to restate or summarize a result.

## Token and cost discipline

- Avoid parallel agents unless their work is independent and the time saved justifies duplicated context.
- Do not delegate a task whose input, output, and reasoning are shorter than the handoff overhead.
- Keep worker prompts and returned summaries concise; include only relevant context.
- Avoid switching models mid-task unless the expected quality gain justifies the added context and cache cost.
- Prefer existing project checks and direct inspection over a model-generated second opinion.
- If the user explicitly requests a particular model or workflow, follow that request.

## Usage telemetry

The optional project PostToolUse hook logs Agent dispatch metadata locally without storing prompts or worker output. Claude Code's foreground Agent hook response exposes the resolved model and usage for the **final API request only**; it is not the worker's full-run token total. Background launches may have no usage fields. `/model-router-stats` reports those limits and never presents partial request usage as savings. For full session and subagent rollups, use Claude Code's supported OpenTelemetry token/cost counters when configured, then enter equivalent totals for both sides of a paired benchmark in `.claude/model-router-evaluation.md`.

## Calibration

Do not assume this policy saves tokens. To tune it, compare it against the user's normal fixed-model workflow on a representative set of completed tasks. Keep task instructions, starting context, project state, and acceptance criteria comparable. Record per-run input, output, cache-read, and cache-write tokens when available; sum them across the main session, workers, retries, and verification. Also record route/model, total cost when available, task pass/fail, and manual fixes. A route is an improvement only if it preserves the required pass rate and lowers total usage or cost; otherwise revise the route or keep the baseline. Recheck after model/provider changes. Do not claim a measured improvement until these records exist.

Label each benchmark task with its **ideal tier** — the cheapest model expected to pass. After running, compare the router's chosen tier against the ideal tier and report: correct routing, under-routing (sent to a weaker tier — causes quality loss), and over-routing (sent to a stronger tier — causes unnecessary cost). Run tasks 3–5 times when measuring variance.

## Reporting

Briefly state the route when it affects the workflow. Report the outcome, any check used, and any unresolved uncertainty. Do not claim token savings without measuring comparable tasks with usage data.
