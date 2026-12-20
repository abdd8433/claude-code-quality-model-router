# Contributing

## Reporting issues

Open a GitHub issue with:
- What you expected vs what happened.
- Your platform (Windows/macOS/Linux) and Claude Code version.
- The relevant dispatch log entry from `.claude/router-data/dispatches.jsonl` (strip `session_id` and `agent_id` before posting — they are correlators, not secrets, but keep them private by default).

Do not paste prompts, task descriptions, API keys, or model responses in issues.

## Suggesting improvements

Ideas for routing rules, new tier boundaries, or benchmark tasks are welcome as issues. Include a concrete example of a task where the current routing makes the wrong choice and what the correct route would be.

## Code changes

1. Fork the repository and create a branch.
2. Make focused changes. Keep `.claude/` and `plugin/` in sync — CI enforces this.
3. Run validation tests:
   ```bash
   # Windows
   powershell -NoProfile -ExecutionPolicy Bypass -File tests/Validate-ModelRouter.ps1
   # macOS/Linux (requires jq)
   bash tests/validate-model-router.sh
   ```
4. Open a pull request with a clear description of what changed and why.

## Benchmark contributions

If you run the router on your own workload and want to share results:
- Use the methodology in `.claude/model-router-evaluation.md`.
- Include both router and fixed-model baseline runs on the same tasks.
- Report complete token usage (not just worker tokens) if available via OpenTelemetry.
- Do not inflate or cherry-pick results. Honest data, including cases where the router costs more, is more valuable than a good-looking number.

## What not to do

- Do not remove or weaken the Fable consent guard.
- Do not add prompt or response text to the dispatch logger.
- Do not make unsupported savings claims in documentation.
