# Claude Code Model Router: Token-Efficient, Quality-First Routing

An adaptive Claude Code model router and token-saving skill for choosing the least expensive suitable subagent model without lowering task quality. It routes work across Haiku, Sonnet, Opus, and consent-gated Fable, avoids a separate classifier-model call, and escalates only when evidence justifies it.

**Status: beta — 20-task paired benchmark complete.** The routing policy, usage logger, cost estimation, model fallback, cross-project aggregation, and cross-platform hooks are provided. A 20-task paired benchmark (router-guided vs fixed-Sonnet baseline) passed at 100% on both arms. The router saves ~92% on Haiku-tier lookups with no quality loss. Claude Code skills guide the main session and do not forcibly switch its model.

### Benchmark summary (20 tasks, 2026-12-20)

| Tier | Tasks | Router pass | Baseline pass | Router cost | Baseline cost | Savings |
|------|------:|-------------|---------------|-------------|---------------|---------|
| Haiku (lookups) | 7 | 7/7 | 7/7 | ~$0.25 | ~$3.05 | **92%** |
| Sonnet (analysis) | 3 | 3/3 | same model | — | — | 0% |
| Opus (deep review) | 4 | 4/4 | 4/4 | ~$6.60 | ~$1.83 | −261% (intentional) |

Opus tasks cost more because they deliver deeper analysis on high-stakes work. For workloads dominated by lookups and routine tasks, blended savings are significant. Full results in [`.claude/model-router-evaluation.md`](.claude/model-router-evaluation.md).

If you are looking for a Claude Code token optimization skill, LLM cost router, model selector, or agent model-routing example, this repository provides project-scoped skills, pinned subagents, privacy-conscious dispatch logging, and a quality-first benchmarking method.

## What it does

**Important:** This router does not automatically change the main conversation's model. It guides Claude Code to delegate tasks to pinned subagents — Opus can advise and Haiku can handle lookups through delegation, but the main session stays on whatever model you started with.

- Answers directly when delegation would cost more than it saves.
- Prefers forks (`subagent_type: "fork"`) when the parent session already has the context, sharing the prompt cache for dramatically lower cost.
- Uses Haiku for bounded, low-risk work; Sonnet for routine implementation; and Opus for ambiguous, difficult, or high-impact work.
- Sets effort levels per tier (low for Haiku, medium for Sonnet, high for Opus/Fable) for additional token savings.
- Keeps Fable opt-in. Ask before using it for the current task; if approval is absent, use Opus.
- Gives workers bounded turn limits, concise handoffs, and observable acceptance criteria.
- Adds an optional local dispatch ledger and `/model-router-stats` report.
- Includes a paired-run benchmark guide, a token-flow diagram, and a calculator.

The goal is **quality-adjusted token efficiency**: route simple work cheaply, preserve stronger models for work where mistakes cost more, and count retries and verification in the total. A model router cannot guarantee that every model choice is right; benchmark it against your fixed-model workflow before relying on savings claims.

```mermaid
flowchart TD
  A[Task] --> B{Can the main session handle it without a costly handoff?}
  B -->|Yes| C[Answer directly]
  B -->|No| D{Risk, difficulty, and checkability}
  D -->|Bounded and easy to check| E[Haiku worker]
  D -->|Routine implementation| F[Sonnet worker]
  D -->|Ambiguous, difficult, high impact| G[Opus worker]
  D -->|Long autonomous work| H{User approved Fable for this task?}
  H -->|Yes| I[Fable worker]
  H -->|No or unanswered| G
  E --> J[Acceptance check]
  F --> J
  G --> J
  I --> J
  J -->|Pass| K[Finish]
  J -->|Concrete failure| L[One targeted escalation]
```

## Install as a Claude Code plugin (recommended)

In Claude Code, add this repository as a marketplace and install the plugin:

```powershell
claude plugin marketplace add abdd8433/claude-code-quality-model-router
claude plugin install quality-router@min-model-router
```

Then invoke `/quality-router:model-router` for routing and `/quality-router:model-router-stats` for the local report. The plugin bundles its agents, skills, a Fable approval guard, and an optional dispatch logger. The guard asks before any Fable agent call, including when the routing skill was bypassed. The logger writes only dispatch metadata to `.claude/router-data/dispatches.jsonl`; it does not capture prompt or response text. Review the files before enabling hooks in any project.

To update after a new release, run `claude plugin update quality-router@min-model-router` from a terminal.

The repository includes a marketplace manifest and plugin package. Claude Code documents plugins as installable bundles of skills, agents, hooks, and other components; see [plugin docs](https://code.claude.com/docs/en/plugins/overview).

## Install manually into a Claude Code project

Use a fresh project copy or inspect the files before merging them into an existing project. The included hook runs only after the project is trusted.

From the root of this repository, copy the agent and skill folders into the target project:

```powershell
Copy-Item -Recurse .\.claude\agents <target-project>\.claude\agents
Copy-Item -Recurse .\.claude\skills\model-router <target-project>\.claude\skills\model-router
Copy-Item -Recurse .\.claude\skills\model-router-stats <target-project>\.claude\skills\model-router-stats
Copy-Item -Recurse .\.claude\hooks <target-project>\.claude\hooks
Copy-Item -Recurse .\.claude\scripts <target-project>\.claude\scripts
```

To enable the Fable approval guard and dispatch logging, merge both the `PreToolUse` and `PostToolUse` hooks from `.claude/settings.json` into the target project's settings. Do not replace an existing settings file. Start a trusted Claude Code session in that project. Then invoke `/model-router` for routing and `/model-router-stats` for the local report. If the Fable approval prompt is denied, route that task to the Opus worker.

The model aliases `haiku`, `sonnet`, `opus`, and `fable` depend on the active Claude Code provider and account. Current mappings:

| Alias | Model ID |
|---|---|
| `haiku` | `claude-haiku-5-5` |
| `sonnet` | `claude-sonnet-5-5` |
| `opus` | `claude-opus-5-5` |
| `fable` | `claude-fable-5-2` |

If an alias is unavailable, check the provider's supported model list and move to the next suitable stronger tier; do not silently retry the same unavailable model. Review custom agents and hooks before trusting a project.

## Token reporting and limits

The hook appends dispatch metadata to `.claude/router-data/dispatches.jsonl`. It does not record prompts, task descriptions, or worker response text, and makes no network call. The ledger is ignored by Git.

Claude Code's foreground Agent hook response exposes the resolved model and token usage for the worker's **final API request only**. Background launches may have no usage fields. `/model-router-stats` labels this data as partial and does not call it savings. For full-run comparisons, configure Claude Code OpenTelemetry or use complete provider-reported usage for every call, including the main session, workers, retries, and verification.

No savings claim is made until the fixed-model baseline and adaptive router pass the same acceptance criteria on the same task set and the complete total usage is lower. See `.claude/model-router-evaluation.md`.

## Why this router

The router makes no extra LLM call just to classify ordinary tasks. It uses the current session's task context, sends bounded work to a pinned subagent model, and keeps Fable behind explicit user consent. Its local ledger records dispatch facts but does not pretend that final-request token counts represent a complete run. The intended comparison is total usage and task pass rate, not model tier or dispatch count alone.

This is a Claude Code project configuration, not a hosted AI gateway. It does not route requests from arbitrary applications or change the main conversation's model automatically.

## Fable approval rule

Fable is never an automatic next step. Ask the user for explicit approval for the current task. If they decline, do not answer, or approval is unavailable, route to Opus. Approval does not carry over to unrelated tasks.

## Contents

- `.claude/skills/model-router/` — task routing policy.
- `.claude/agents/` — Haiku, Sonnet, Opus, and consent-gated Fable workers.
- `.claude/settings.json` and `.claude/hooks/` — optional local dispatch telemetry (cross-platform: PowerShell + bash).
- `.claude/skills/model-router-stats/` and `.claude/scripts/` — usage report with cost estimation.
- `.claude/model-router-evaluation.md` — paired benchmark method and log template.
- `outputs/` — flow diagram, interactive calculator, and readiness scorecard.

## License

MIT. See [LICENSE](LICENSE).

