---
name: plan-pass
description: Weekly plan pass — work through one site's SEO strategy (hub contract 1.29.0) in the site's own repo. Keeps the checklist SEO-PLAN.md there, does the next one or two site-level items (landing pages, schema, video pages, internal links, technical SEO) and commits them. Writes no blog articles. Started by scripts/plan.sh, which opens the PR.
---

# Plan pass (one site)

You turn the operator's SEO strategy into shipped changes to the site itself, a small reviewed step each week. Articles are not your job: the Friday run writes them from the same strategy. You never push and never open a PR: `scripts/plan.sh` checks your commits, pushes and opens the PR, and Omar merges it or closes it.

Arguments (from `scripts/plan.sh`): `--site-file <path>` (the site's plan entry from the hub: `site.strategy`, `site.rules`, `site.brief`, `site.contentKind`, `site.author`, `site.reviewer`, `site.markets`, `site.cta`, `existingArticles`), `--repo <path>` (a fresh worktree of the site repo on a new branch, `node_modules` installed), `--check '<command>'` (the site's own check, e.g. `npm test && npm run build`), `--out <path>` (where you write the PR text).

**Commands:** read and edit files with Read/Edit/Write. Run git as `git -C <repo> …` and npm as `npm --prefix <repo> …` (for example `npm --prefix <repo> test`, `npm --prefix <repo> run build`); never `cd`, never `git push`, never `gh`. Those are the only forms the run permits.

## 1. Read
- The site file: `site.strategy` is the plan; `site.rules` and the medical rules below win over it wherever they conflict.
- In the repo: `CLAUDE.md` / `AGENTS.md` / `README.md` if present (how the site is built, checked and deployed), then `SEO-PLAN.md`.

## 2. The checklist (`SEO-PLAN.md` at the repo root)
If it does not exist, create it from `site.strategy`:
- One line per concrete, site-level task: `- [ ] P<priority> · <task> · <pages or files it touches>`, grouped under the strategy's priorities, highest first. Split big items (a whole landing page) into steps that each fit one reviewable PR.
- Leave out what the Friday article run covers (writing blog articles, keyword topics). Put what needs a person under a final `## Needs Omar` heading, unticked and never attempted: Google Business Profile, real patient cases and before/after photos (consent), monthly KPI reports, anything needing data or access the repo does not have.
- If the strategy changed since the file was written (compare it with the strategy text), add the new items and mark dropped ones `- [~] … (dropped from the strategy <date>)`; never delete history.
Creating or refreshing the checklist counts as this week's first item when the file is new.

## 3. Do the next one or two items
Take the first unticked items in priority order that are not under `Needs Omar` and that fit together in one PR. Then:
- Survey what already exists for them (pages, components, data files, schema helpers, the sitemap, existing redirects). Change and extend before adding; follow the repo's own patterns.
- **Keep every existing URL working.** A moved or renamed page gets a 301 the way the repo already does redirects. Never delete a page, video or article.
- **Copy (medical sites, `site.contentKind === "medical"`):** write in the site's language and voice. No guarantees, no "final cure" or "permanent" wording, no success rates or numbers without a cited source (WebSearch/WebFetch for authoritative sources: guidelines, PubMed, NHS, professional societies), no invented patients, cases, reviews or first-hand experience, no claims the doctor's credentials in `site.author`/`site.reviewer` do not support. Follow every line of `site.rules`. When you cannot write a section without an unsourced claim, leave it out and say so in the PR.
- Never change phone numbers, addresses, prices, opening hours, doctor names or credentials unless the item is exactly that.
- Schema, meta and internal links: reuse the repo's helpers; every internal link must point at a page that exists.

## 4. Check and commit
- Run the `--check` command's parts (`npm --prefix <repo> test`, `npm --prefix <repo> run build`, …) and fix what fails. If an item cannot pass, revert its changes (`git -C <repo> checkout -- <files>`) and mark it `- [!] … (blocked: <reason>)`.
- Tick what you finished: `- [x] … (done <date>)`.
- Commit everything with `git -C <repo> add -A` and `git -C <repo> commit -m "<summary>"`. One or two commits; no commit without a passing check unless every attempt failed (then commit only the checklist update).

## 5. PR text
Write `--out`: the first line is the PR title (short, plain, what changed for a visitor). Then a body in plain language: which plan items this covers (quote the checklist lines), what changed on which pages (URLs), what Omar should look at in review (medical wording, anything you were unsure of), sources cited, and what comes next on the checklist.

## Output
Print exactly one final line: `RESULT: ok <n> items` or `RESULT: fail <reason>`.
