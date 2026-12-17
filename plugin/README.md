# Quality Router

Quality-first Claude Code routing for subagent tasks. It uses the current task context instead of a separate classifier call, selects a bounded Haiku, Sonnet, or Opus worker, and blocks Fable agent calls behind an explicit approval prompt. It also provides a local dispatch report; the report clearly labels final-request token observations as partial.

## Install

```powershell
claude plugin marketplace add abdd8433/claude-code-quality-model-router
claude plugin install quality-router@min-model-router
```

Then use `/quality-router:model-router` or `/quality-router:model-router-stats` in Claude Code. For source, evaluation guidance, and known limits, see the [repository](https://github.com/abdd8433/claude-code-quality-model-router).

## Privacy and limits

The optional hook writes local dispatch metadata and token observations to the active project's `.claude/router-data/dispatches.jsonl`. It omits prompt and worker response text and sends no telemetry over the network. Final-request token data is not full-run usage or proof of savings. Compare full, quality-checked runs before making savings claims.

Fable remains consent-gated for each task. Without approval, the router uses Opus for that route.
