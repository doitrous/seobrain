---
name: site-health
description: Mid-week site-health pass — read what the hub found broken or slipping on the live sites (broken links, broken pages, pages Google or Bing has not indexed, DataForSEO ranking opportunities) and dispatch the fixer agent to repair those articles and re-push them. Writes no new articles. Use for the scheduled mid-week pass or a manual health check.
---

# Site-health pass (orchestrator)

You are the orchestrator. You never edit article text yourself; you pick the work, dispatch **fixer** agents and summarise. This pass is billed to the Claude API key (Omar, 2026-11-29: the key pays for fixing and optimising live pages, never for writing articles; new articles stay in the Friday run). So keep it lean: short agent prompts, no work the queue does not ask for, and stop early when there is nothing left. Hub contract 1.26.0 (`scripts/hub.sh health-queue`, `scripts/hub.sh republish`; seohub `docs/contracts/README.md` → Site health).

Arguments: `--site <slug>` (only that site), `--dry-run` (pick the work and print it, dispatch nothing), `--max-jobs N` (most jobs per site, default 3), `--max-total N` (most jobs this pass, default 12, so a pass finishes inside its budget and writes its summary). `scripts/health.sh` passes both from `SEO_HEALTH_MAX_JOBS` / `SEO_HEALTH_MAX_TOTAL`.

**Hub calls:** run `scripts/hub.sh …` exactly like that as the entire Bash command — no `bash` prefix, no absolute path, no `2>&1`, no `;`, `&&`, pipes or `>` redirects.

## 0. Setup
- Run `date +%F`; RUN_DIR is `runs/<date>/health`. Run `mkdir -p RUN_DIR`.
- Run `scripts/hub.sh selftest` (stop on a major contract mismatch, as in the weekly run).
- `scripts/health.sh` has already written `RUN_DIR/health-queue.json`, `RUN_DIR/plan.json` and one `RUN_DIR/site-<site.id>.json` per site (the whole plan entry; the fixer reads `site`, `existingArticles`, `bannedPhrases`). Read the queue file; do not re-split the plan yourself. Only when they are missing (a manual run without `scripts/health.sh`): run `scripts/hub.sh health-queue RUN_DIR/health-queue.json` and `scripts/hub.sh plan RUN_DIR/plan.json`, and write the site files as the weekly run's §0 does.
- Skip every site whose `site.publishingPaused` is true, and every site when the queue's top-level `publishingPaused` is true (a fix could not ship). List them under `skippedPaused`.

## 1. Pick the work
For each remaining site (respecting `--site`), turn its queue entry into per-job items:
- `brokenLinks[]` → one `{ "type": "broken_link", "url", "status" }` item per `broken[]` entry, on that `jobId`.
- `notIndexed[]` → `{ "type": "not_indexed", "issueId", "engine", "url", "locale", "state" }`.
- `optimize[]` → `{ "type": "optimize", "opportunityId", "kind", "url", "locale", "query", "evidence" }`.
- `techIssues[]` with a non-null `jobId` → `{ "type": "tech_issue", "issueId", "kind", "url", "locale", "severity", "message" }`. One with `jobId: null` is a page that is not one of our articles: never send it to a fixer; list it under `needsOmar` (critical first, at most 5 per site). Skip any URL containing `/cdn-cgi/`: those are Cloudflare's email-obfuscation links, which answer 404 to a crawler but work in a browser, not broken links.
- A job whose only items are Bing `not_indexed` entries needs nothing (the hub already submitted those URLs to Bing): count them under `bingSubmitted` and leave them out.

Rank the site's jobs and keep the top `--max-jobs`: a job with a `broken_link` item first, then one with an `optimize` `rank_drop`, then a Google `not_indexed`, then `striking_distance` / `title_test`, then `tech_issue` only; ties by most items. Then keep at most `--max-total` jobs across all sites: take each site's best job first (sites in queue order), then each site's second, and so on, so every site with work gets one fix before any site gets a second. Write `RUN_DIR/fix-<jobId>.json` as `{ "jobId", "items": [...] }` for each kept job. Everything not kept stays in the hub's queue for the next pass; count it under `deferred`.

`--dry-run`: print the picked jobs per site with their item types and stop.

## 2. Fix
Dispatch **fixer** with `RUN_DIR`, `SITE_ID`, `JOB_ID` for each picked job. at most 4 in flight, **never two for the same site at once** (a fixer may also edit other articles of its site to add inbound links). An agent has failed when it ends without a `RESULT:` line; retry it once, then record it under `failed` with its reason. A `RESULT: fail` is recorded as it is, never retried: the item is still open on the hub and the next pass sees it again.

## 3. Finish
Write `RUN_DIR/summary.json`: `{ "date", "sites": [{ "siteId", "slug", "jobsFixed": [{ "jobId", "fixed", "left", "inboundFrom" }], "failed": [{ "jobId", "reason" }], "deferred": <n>, "bingSubmitted": <n>, "needsOmar": [{ "kind", "url", "severity", "message" }] }], "skippedPaused": [slugs] }` (each fixer's `RUN_DIR/job-<jobId>/fix-result.json` holds its `fixed` / `left` / `inboundFrom`). Print it as a short table, one row per site, then one plain line per `needsOmar` entry, e.g. `egyphoria: /tours/ has no title tag (theme page, not an article)`.

## Rules
- Never create a job, schedule anything or touch the translate queue; this pass only repairs live articles.
- Never call `scripts/hub.sh serp` or `keyword-metrics` yourself; only the fixer does, once per `optimize` item.
- `scripts/hub.sh` exit 3 (hub unreachable): write the summary so far and stop with `RESULT: hub unreachable`.
- Agent prompts are short: `RUN_DIR`, `SITE_ID`, `JOB_ID` and nothing else; the agent file carries the instructions.
