# Claude Code Model Router

**Route Claude Code subagent work to the cheapest model that can do the job.**

Instead of running every task on the same model, this plugin guides Claude Code to delegate bounded lookups to Haiku, routine implementation to Sonnet, and difficult or high-stakes work to Opus — without a separate classifier call. Fable requires explicit approval per task.

**This does not change your main session's model.** It delegates subtasks to pinned subagent workers. Your main conversation stays on whatever model you started with.

**Status: beta.** A 20-task paired benchmark passed at 100% on both arms. Haiku-tier lookups cost ~73% less than the fixed-Sonnet baseline. Dollar estimates are approximate — see [Benchmark details](#benchmark-details) for methodology and limitations.

### Quick start

```bash
# Install the plugin
claude plugin marketplace add abdd8433/claude-code-quality-model-router
claude plugin install quality-router@min-model-router

# In any Claude Code session, invoke the routing skill
/quality-router:model-router

# View local dispatch stats
/quality-router:model-router-stats
```

### The Opus-advises, Sonnet-implements pattern

The router supports a workflow where Opus plans and reviews while Sonnet handles implementation:

```
You: "Plan the refactor of the auth module, then implement it."

Claude (main session): [reads the code, decides this needs Opus-level planning]
  → Dispatches deep-worker (Opus) to analyze the auth module and produce a plan
  ← Opus returns: 3-step plan with file list and risk notes

Claude (main session): [reviews the plan, decides implementation is routine]
  → Dispatches coding-worker (Sonnet) with step 1 of the plan
  ← Sonnet returns: focused changes to auth/middleware.js
  → Dispatches coding-worker (Sonnet) with step 2
  ← Sonnet returns: focused changes to auth/session.js

Claude (main session): [verifies results against the plan]
```

Opus handles ambiguity and judgment; Sonnet handles clearly scoped work. The router's value is avoiding Opus prices on work Sonnet can do, and avoiding Sonnet prices on work Haiku can do.

## Benchmark details

20 tasks were run with the router and compared against a fixed-Sonnet baseline (2026-12-20). All tasks passed on both arms.

| Tier | Tasks | Both pass? | Router tokens | Baseline tokens | Estimated cost savings |
|------|------:|------------|---:|---:|---|
| Haiku (lookups) | 7 | Yes | ~48k each | ~48k each | **~73%** (Haiku 5.5 rates vs Sonnet) |
| Sonnet (analysis) | 3 | Yes | ~48–99k each | same model | 0% |
| Opus (deep review) | 4 | Yes | ~37k each | ~51k each | −3.6× (Opus is intentionally more expensive) |

**Limitations you should know:**
- Token counts are per-worker `subagent_tokens`, not total session usage. Main-session overhead (routing decisions, context) is not included.
- Dollar estimates assume a 50/50 input/output token split and current Haiku 5.5 / Sonnet 5.5 pricing. Actual costs depend on your input/output ratio and cache hit rate.
- Tasks had clear tier boundaries. Ambiguous real-world tasks may show lower routing accuracy.
- The blended cost across all tiers is higher with the router than fixed-Sonnet, because Opus tasks cost more. The savings come specifically from routing simple work to Haiku.
- This is a functional validation (n=20), not a statistically powered study.

Full methodology, run logs, and variance data: [`.claude/model-router-evaluation.md`](.claude/model-router-evaluation.md).

## What it does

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

## Privacy

The dispatch logger records only operational metadata: model names, token counts, duration, and status. It **never** stores prompts, task descriptions, file paths, or model responses. It makes no network calls. Logs stay in `.claude/router-data/` (gitignored). See [SECURITY.md](SECURITY.md) for details.

## Limitations

- **Guidance, not enforcement.** The skill is prompt text. Claude may still answer directly or choose a different model. For mandatory routing, you need a host-level gateway.
- **No main-session model switching.** The router delegates to subagents; it cannot change the model of the conversation it runs in.
- **Dollar estimates are approximate.** They depend on your input/output ratio, cache hit rate, and current pricing. The stats script uses Haiku 5.5 and Sonnet 5.5 rates.
- **Model aliases are provider-dependent.** `haiku`, `sonnet`, `opus`, `fable` may resolve to different model IDs depending on your account and provider.

## Contents

| Path | Purpose |
|---|---|
| `.claude/skills/model-router/` | Routing policy skill |
| `.claude/agents/` | Haiku, Sonnet, Opus, and Fable workers |
| `.claude/hooks/` | Fable consent guard + dispatch logger (PS1 + bash) |
| `.claude/scripts/` | Stats, export, import, aggregate scripts |
| `.claude/model-router-evaluation.md` | Benchmark methodology and results |
| `plugin/` | Plugin distribution package (mirrors `.claude/`) |
| `tests/` | Validation tests (PS1 + bash) |
| `outputs/` | Flow diagram, calculator, readiness scorecard |

## Demo

**[Open the animated walkthrough →](docs/media/router-demo.html)**

A 7-scene interactive walkthrough you can open in any browser. It shows the full routing flow using real commands and file references from this repo:

1. **Install** — plugin marketplace setup
2. **Haiku lookup** — simple question routed to the cheapest tier (~73% savings)
3. **Opus advises** — ambiguous task gets an architectural plan
4. **Sonnet implements** — clearly scoped steps dispatched to Sonnet
5. **Fallback** — Haiku unavailable → automatic escalation to Sonnet
6. **Stats** — `/model-router-stats` output
7. **Limitations** — what the router does *not* do

Download `docs/media/router-demo.html` and open it locally, or clone the repo and open it from there. Supports auto-play and keyboard navigation (arrow keys).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

MIT. See [LICENSE](LICENSE).

