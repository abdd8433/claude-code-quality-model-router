# Claude Code Model Router

Quality-first model routing plugin for Claude Code. Routes subagent work to the
cheapest suitable model tier (Haiku, Sonnet, Opus, consent-gated Fable) without
a separate classifier call.

## Structure

| Path | Purpose |
|---|---|
| `.claude/agents/` | Worker agent definitions (quick, coding, deep, fable) |
| `.claude/skills/model-router/` | Routing policy skill |
| `.claude/skills/model-router-stats/` | Usage report skill |
| `.claude/hooks/` | Fable consent guard and dispatch logger |
| `.claude/scripts/` | Stats report scripts (PowerShell + bash) |
| `plugin/` | Plugin distribution package — mirrors `.claude/` content |
| `tests/` | Validation tests |
| `outputs/` | Flow diagram, calculator, readiness scorecard |

## Commands

```bash
# Run validation tests (PowerShell)
powershell -NoProfile -ExecutionPolicy Bypass -File tests/Validate-ModelRouter.ps1

# Run validation tests (bash — requires jq)
bash tests/validate-model-router.sh
```

## Rules

- **plugin/ must mirror .claude/** — when you change an agent, skill, hook, or
  script under `.claude/`, copy the same change to the corresponding file under
  `plugin/`. CI enforces this with a sync check.
- **Fable is opt-in.** Never remove the consent guard or make Fable automatic.
- **No prompt or response text in telemetry.** The dispatch logger records only
  metadata (model, tokens, duration). Tests enforce this.
- **Cross-platform.** Every hook and script has both a `.ps1` and `.sh` variant.
  Test on both platforms.

## Model aliases

| Alias | Current model ID |
|---|---|
| `haiku` | `claude-haiku-5-5` |
| `sonnet` | `claude-sonnet-5-5` |
| `opus` | `claude-opus-5-5` |
| `fable` | `claude-fable-5-2` |

Aliases are provider-dependent. If an alias is unavailable, move to the next
stronger tier; do not silently retry the same unavailable model.
