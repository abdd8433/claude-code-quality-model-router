# Security notes

- Inspect `.claude/settings.json` and hook scripts before trusting or running them.
- The dispatch hook stores local session and agent identifiers, model names, duration, tool counts, and any final-request token values provided by Claude Code.
- It deliberately does not store prompts, task descriptions, or model responses, and does not transmit data over the network.
- Local dispatch logs are ignored by Git. Do not publish them; they may still contain local session metadata.
- Report security concerns through GitHub's private vulnerability reporting if enabled, or contact the repository owner privately. Do not post credentials, prompts, or private source code in an issue.
