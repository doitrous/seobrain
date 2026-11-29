# seo-brain

The weekly article producer for Omar's sites. The hub (`seo-hub`, Next.js) stores everything and publishes; this repo only generates.

- Orchestrator: `/weekly-run` skill, run as `claude --model "${SEO_BRAIN_MODEL:-opus}" -p "/weekly-run"` (Opus via the `opus` alias, overridable with SEO_BRAIN_MODEL) from this directory (Max subscription, no API key).
- Site-health pass: `/site-health` skill + **fixer** agent, run by `scripts/health.sh` (Sun/Tue/Thu) on Sonnet and billed to the Claude API key: `CLAUDE_API_KEY` from `~/.claude/secrets.env`, read by name only, never copied into this repo (Omar 2026-11-29). It repairs live articles (broken links and pages, Google/Bing indexing, DataForSEO opportunities) and never writes new ones.
- Agents (`.claude/agents/`, Sonnet agents, `model: sonnet`): topic-scout, researcher, writer, auditor, localizer, fixer. They read `seo-rules.md` first and talk to the hub only through `scripts/hub.sh`.
- Config: `.env` with `HUB_URL`, `HUB_TOKEN` (see `.env.example`). Run artifacts: `runs/<date>/` (git-ignored).
- Contracts: payload shapes in `seo-rules.md` → "Payload contracts"; hub endpoints in `scripts/hub.sh` usage.
- Tests: `bash tests/hub.test.sh && bash tests/agents.test.sh && bash tests/skill.test.sh`.
- Never add an Anthropic SDK or API key to this repo (`scripts/health.sh` reads the key from `~/.claude/secrets.env` at run time).
- **`seo-rules.md` is the SEO structure/rulebook of record — keep it current.** Any SEO-flow change (new hub contract version, `pageType`, audit code, payload field, writer mode, or SEO practice we adopt) updates `seo-rules.md` in the same change, reconciled against `seo-hub/docs/contracts/README.md`. Don't let the rulebook drift from what the hub does.
