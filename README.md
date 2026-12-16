# seo-brain

Weekly SEO article producer. Runs in Omar's own Claude Code (Max subscription). Opus (the `opus` alias, overridable with SEO_BRAIN_MODEL) orchestrates; Sonnet agents research, write, audit, localize; everything is posted to the hub (`seo-hub`), which holds the review window and publishes.

## Setup
1. `cp .env.example .env` and set `HUB_URL` (e.g. `https://seo.doitrous.com`) and `HUB_TOKEN` (the hub's `HUB_TOKEN`).
2. `scripts/hub.sh selftest` prints the current week (Monday) if the hub is reachable.
3. `bash tests/hub.test.sh && bash tests/agents.test.sh && bash tests/skill.test.sh`.
4. Trust the workspace once: run `claude` interactively in this directory and accept the trust dialog. Until then `claude -p` ignores `.claude/settings.json` (it prints "Ignoring N permissions.allow entries") and every tool call in the unattended run is denied.

## Run manually
```bash
claude --model "${SEO_BRAIN_MODEL:-opus}" -p "/weekly-run"            # full run
claude --model "${SEO_BRAIN_MODEL:-opus}" -p "/weekly-run --site aspects-clinica"
claude --model "${SEO_BRAIN_MODEL:-opus}" -p "/weekly-run --dry-run"  # choose topics only, create nothing
claude --model "${SEO_BRAIN_MODEL:-opus}" -p "/weekly-run --resume"   # continue today's run after an interruption
```
Or interactively: `claude --model "${SEO_BRAIN_MODEL:-opus}"` then type `/weekly-run`.
Site-health pass (billed to the API key, see Schedule): `scripts/health.sh`, or, to only see what it would fix, `claude --model sonnet -p "/site-health --dry-run"` (that dry run itself uses whatever login the shell has).

## Schedule as it actually runs (2026-11-28)
The checkout lives in `~/Documents/CodexGPT/DoitrousTasks/seo-brain`, so the launchd agents below never fire (macOS TCC). Two Claude desktop scheduled tasks start the scripts instead, detached so they outlive the trigger session and keep the app's `~/Documents` access:
- `seo-weekly-run` (Friday 07:05 Cairo) → `scripts/weekly-detached.sh` → `scripts/weekly.sh`.
- `seo-daily-translate` (daily 09:00 Cairo) → `scripts/translate-detached.sh` → `scripts/translate.sh`.
- `seo-site-health` (Sun, Tue, Thu 11:05 Cairo) → `scripts/health-detached.sh` → `scripts/health.sh` → `claude --model sonnet -p /site-health` (2026-11-29, hub contract 1.26.0). This mid-week pass repairs live articles and writes none: broken links and broken pages, pages Google has not indexed (the hub checks 20 per site per day and submits Bing's unknown URLs itself), and DataForSEO ranking opportunities (rank drops, striking distance, low CTR). It is the only run billed to the Claude API key (`CLAUDE_API_KEY` in `~/.claude/secrets.env`, read by name). It drops the desktop app's proxy variables, which would otherwise bill the Max login, and is capped at `SEO_HEALTH_BUDGET_USD` per pass (default $6, so at most about $80 a month) and `SEO_HEALTH_MAX_JOBS` jobs per site (default 3), at most `SEO_HEALTH_MAX_TOTAL` jobs per pass (default 12). It exits without starting Claude when the hub's health queue is empty. Log: `runs/<date>/health/health.log`, summary in `runs/<date>/health/summary.json`.
None of these tasks may read `.env`. The app must be open; a missed run fires on next launch.

## Schedule (Friday 07:00, this Mac)
`scripts/install-schedule.sh` installs a launchd agent that runs `scripts/weekly.sh`. The Mac must be awake at 07:00 (System Settings → Energy, or `pmset repeat wakeorpoweron F 06:55:00` once with admin rights) **and Omar must be logged in** — the job runs in the launchd `gui` domain and needs the logged-in session's Claude Code keychain login. The checkout must live outside `~/Documents`, `~/Desktop`, `~/Downloads` and iCloud Drive: macOS blocks launchd from running scripts there (every run dies with `Operation not permitted` in `runs/launchd.log`), so the installer refuses those paths. `weekly.sh` fetches the plan once, then runs one Claude session per site that has work and is not paused (`/weekly-run --site <slug>`, sequentially, `--resume` when that site's state exists). A failing site is notified and the run continues with the next; the script exits non-zero if any failed. Logs: `runs/<date>/run.log`. Uninstall: `scripts/install-schedule.sh --uninstall`.

In practice launchd cannot run this checkout (it lives in `~/Documents`), so the Friday trigger is the Claude desktop scheduled task `seo-weekly-run` (Fri 07:05 Cairo, needs the app open). It runs `scripts/weekly-detached.sh`, which refuses if a `weekly.sh` is already running, starts `weekly.sh` reparented to launchd in its own session (a child of the trigger session is killed when that session ends) and prints `run.log` until the run is past the plan fetch.

It also installs a daily 09:00 localization pass, `scripts/translate.sh`: it localizes jobs whose source is live (`/weekly-run --translate-only`, hub contract 1.17.0), exits without starting Claude when the hub's translate queue is empty, and `LOCALIZE_DAILY_MAX` caps the versions written per day (default 40). Log: `runs/<date>/translate.log`.

Alternative when the Mac cannot be awake: a Claude Code cloud routine (`/schedule` in Claude Code) on cron `0 7 * * 5` Africa/Cairo running `/weekly-run` from this repo, with `HUB_URL`/`HUB_TOKEN` as routine environment variables. Same skill, same agents.

## What a run does
plan → topics (refresh queue first, then user queue, then topic-scout) → jobs → researcher → writer (outline, draft with introduction/secondary keywords/OG/references, image brief) → auditor (hub deterministic audit + judgment + the 20-item medical checklist) → primary article → localizer per extra language → schedule → run summary. The hub re-audits at the end of the review window and only then publishes and stamps the reviewer dates. State: `runs/<date>/state.json`; per-job files under `runs/<date>/job-<id>/`; with `--site <slug>` (how the schedule runs) everything lives under `runs/<date>/<slug>/` instead.

## Files
- `.claude/skills/weekly-run/SKILL.md` — the orchestrator procedure
- `.claude/agents/*.md` — the six agents (`model: sonnet`)
- `seo-rules.md` — rules, payload contracts, schema/hreflang templates, audit codes
- `scripts/hub.sh` — hub API wrapper (`plan, run-start, run-finish, create-job, step, audit, article, articles, schedule, jobs, health-queue, republish, image, job-image, missing-heroes, selftest`)
- `scripts/heroes.sh` — generates hero images with headless Codex from each job's image brief (uploads nothing). The computer that runs the schedule needs the Codex CLI installed and signed in; without it the run lists its articles under `missingHeroes`
- `.claude/skills/site-health/SKILL.md` + `.claude/agents/fixer.md` — the mid-week site-health pass
- `scripts/suggest.sh` — Google Autocomplete

## Troubleshooting
- `hub.sh` prints a 4xx body: an agent produced a payload that violates the contract (see `seo-rules.md` → Payload contracts). The orchestrator re-dispatches that agent with the error.
- `hub.sh` exit 3: hub unreachable.
- A job ends in `needs_review`: it failed the audit three times; open it in the hub dashboard, fix, re-run audit there.
- `hub unreachable`: check `HUB_URL`, the hub's `HUB_TOKEN`, then re-run with `--resume`.
- hreflang maps list the site's planned languages; the hub trims each map to the languages that actually shipped before it publishes, so a failed localization drops out there and the receiver only ever sees real versions. The draft-time `hreflang_reciprocal` warning is expected and never blocks.
- A job that ends `failed` or `needs_review` still counts toward the site's weekly cadence; there is no automatic top-up that week.
- `create-job` returns 409 `keyword_taken`: the site already covers that keyword in that language. Not a bug — the run skips the topic and asks for a replacement.
- A job sits in `needs_review` after its window closed: it failed the hub's publish-time audit. The job's `error` lists the failing check codes; the dashboard shows each with its fix text.
- `schedule` returns 409 `publish_blocked`: the hub's publish gate is holding the job — a global or site pause, its draft-only ramp, or approval required (see seohub `docs/contracts/README.md`). Not a bug — the run logs the reason and moves on; the job publishes once the gate clears or Omar approves it in the dashboard.
- `scripts/hub.sh selftest` now also warns (minor/patch contract drift, safe to ignore) or aborts (a major contract mismatch) based on `GET /api/contracts/version` vs. `BRAIN_CONTRACT_MAJOR` in `scripts/hub.sh`. The hub also exposes brain-token `PATCH /api/sites/:slug` and `PATCH /api/sites/:slug/settings` for site config; this repo does not call either yet.
- `scripts/hub.sh keyword-metrics` / `serp` exit 1 with `HTTP 429 {"error":"dataforseo_cap"}`: the hub's monthly DataForSEO budget (`DATAFORSEO_MONTHLY_CAP_USD`) is spent. Not a failure — topic-scout and the researcher fall back to web search (hub contract 1.21.0, `seo-rules.md` → Keyword metrics and SERP budget).
