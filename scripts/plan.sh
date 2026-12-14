#!/usr/bin/env bash
# Weekly plan pass (hub contract 1.29.0): works through each site's SEO strategy in the site's own repo,
# the part of the plan articles can't do (landing pages, schema, video pages, internal links, tech SEO).
# For every site in plan-sites.json whose hub `site.strategy` is set and that has no open `seo-plan/*` PR:
# a fresh worktree of the site repo from origin/main, one Claude session (/plan-pass) that does the next
# one or two items of the site's SEO-PLAN.md and commits them, then the site's own check, a push and a PR
# (a draft when the check fails). Never merges: Omar reviews and merges. One open plan PR per site at a
# time, so the checklist on main is always current when the next pass starts.
# Billed to the Claude API key like the site-health pass (it optimises live sites and writes no articles).
# SEO_PLAN_BUDGET_USD caps each site's session (default 10), SEO_PLAN_MODEL picks the model (default opus).
# SEO_PLAN_NO_PR=1 stops after the check: the worktree and its commits stay in runs/<date>/plan/<slug>.
# Log: runs/<date>/plan/plan.log.
set -uo pipefail
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$PATH"
. scripts/notify.sh
DATE=$(date +%F); RUN_DIR="runs/$DATE/plan"; mkdir -p "$RUN_DIR"
LOG="$RUN_DIR/plan.log"
for c in claude gh jq git npm; do
  command -v "$c" >/dev/null || { echo "$c not on PATH" >> "$LOG"; notify "plan pass: $c not on PATH" >> "$LOG" 2>&1; exit 1; }
done
scripts/hub.sh plan "$RUN_DIR/plan.json" >/dev/null 2>"$RUN_DIR/plan.err" \
  || { notify "plan pass: plan fetch failed (see $RUN_DIR/plan.err)" >> "$LOG" 2>&1; exit 1; }
KEY=$(set +u; set -a; . "$HOME/.claude/secrets.env" >/dev/null 2>&1; printf %s "${CLAUDE_API_KEY:-}")
[ -n "$KEY" ] || { notify "plan pass: CLAUDE_API_KEY missing from ~/.claude/secrets.env" >> "$LOG" 2>&1; exit 1; }

rc=0
(
  echo "=== plan pass $(date) ==="
  failed=0
  for slug in $(jq -r 'keys[]' plan-sites.json); do
    repo=$(jq -r --arg s "$slug" '.[$s].repo' plan-sites.json)
    ghrepo=$(jq -r --arg s "$slug" '.[$s].github' plan-sites.json)
    check=$(jq -r --arg s "$slug" '.[$s].check' plan-sites.json)
    entry=$(jq -c --arg s "$slug" '.sites[] | select(.site.slug == $s)' "$RUN_DIR/plan.json")
    if [ -z "$entry" ]; then echo "$slug: not in the hub plan (disabled?), skipped"; continue; fi
    if [ "$(jq -r '.site.strategy // "" | length' <<<"$entry")" -eq 0 ]; then echo "$slug: no strategy on the hub, skipped"; continue; fi
    open=$(gh pr list --repo "$ghrepo" --state open --json headRefName --jq '[.[] | select(.headRefName | startswith("seo-plan/"))] | length') \
      || { echo "$slug: gh pr list failed, skipped"; failed=$((failed+1)); continue; }
    if [ "${open:-0}" -gt 0 ]; then echo "$slug: a plan PR is still open, skipped (merge or close it first)"; continue; fi

    id=$(jq -r .site.id <<<"$entry")
    printf '%s\n' "$entry" > "$RUN_DIR/site-$id.json"
    wt="$PWD/$RUN_DIR/$slug"; branch="seo-plan/$DATE"; pr="$RUN_DIR/$slug-pr.md"; rm -f "$pr"
    git -C "$repo" worktree remove --force "$wt" 2>/dev/null
    if ! { git -C "$repo" fetch -q origin main && git -C "$repo" worktree add -q -B "$branch" "$wt" origin/main; }; then
      echo "$slug: could not make a worktree of $repo"; notify "plan pass: $slug worktree failed (see $LOG)"; failed=$((failed+1)); continue
    fi
    npm --prefix "$wt" ci --no-audit --no-fund > "$RUN_DIR/$slug-npm.log" 2>&1 \
      || { echo "$slug: npm ci failed (see $RUN_DIR/$slug-npm.log)"; failed=$((failed+1)); git -C "$repo" worktree remove --force "$wt"; continue; }

    echo "=== $slug start $(date) ==="
    # A session started by the Claude desktop app inherits its proxy, which bills the Max login and ignores
    # ANTHROPIC_API_KEY (see health.sh). Drop it so the key pays.
    env -u ANTHROPIC_BASE_URL -u CLAUDE_CODE_SDK_HAS_HOST_AUTH_REFRESH -u CLAUDE_CODE_ENTRYPOINT -u CLAUDECODE -u CLAUDE_CODE_CHILD_SESSION \
      ANTHROPIC_API_KEY="$KEY" claude --model "${SEO_PLAN_MODEL:-opus}" --max-budget-usd "${SEO_PLAN_BUDGET_USD:-10}" \
      --add-dir "$wt" \
      --allowedTools "Bash(git -C $wt:*)" "Bash(npm --prefix $wt:*)" "Bash(node:*)" "Bash(grep:*)" "Bash(find:*)" \
      --disallowedTools "Bash(git -C $wt push:*)" "Bash(gh:*)" \
      -p "/plan-pass --site-file $RUN_DIR/site-$id.json --repo $wt --check '$check' --out $pr" --output-format text; crc=$?
    echo "=== $slug exit $crc $(date) ==="

    ahead=$(git -C "$wt" rev-list --count origin/main..HEAD 2>/dev/null || echo 0)
    if [ "$ahead" -eq 0 ]; then
      echo "$slug: nothing committed"; [ "$crc" -eq 0 ] || { notify "plan pass: $slug claude exited $crc (see $LOG)"; failed=$((failed+1)); }
      git -C "$repo" worktree remove --force "$wt"; git -C "$repo" branch -D "$branch" >/dev/null 2>&1; continue
    fi
    git -C "$wt" status --porcelain | grep -q . && echo "$slug: uncommitted changes left out of the PR"
    (cd "$wt" && bash -c "$check") > "$RUN_DIR/$slug-check.log" 2>&1 && ok=1 || ok=0
    if [ -n "${SEO_PLAN_NO_PR:-}" ]; then
      echo "$slug: SEO_PLAN_NO_PR set, check $([ "$ok" -eq 1 ] && echo passed || echo failed); kept $wt on branch $branch, no push, no PR"
      continue
    fi
    [ -s "$pr" ] || printf 'SEO plan: %s\n\nThe session wrote no PR description; see the commits.\n' "$DATE" > "$pr"
    {
      tail -n +2 "$pr"
      echo; echo "---"
      if [ "$ok" -eq 1 ]; then echo "Check \`$check\`: passed."; else echo "Check \`$check\`: **failed**, so this PR is a draft. Last lines:"; echo '```'; tail -20 "$RUN_DIR/$slug-check.log"; echo '```'; fi
      echo; echo "Opened by the seo-brain plan pass (\`scripts/plan.sh\`). It never merges: review, then merge or close."
    } > "$RUN_DIR/$slug-pr-body.md"
    if git -C "$wt" push -q -f -u origin "$branch" \
      && gh pr create --repo "$ghrepo" --base main --head "$branch" --title "$(head -1 "$pr")" --body-file "$RUN_DIR/$slug-pr-body.md" $([ "$ok" -eq 1 ] || echo --draft); then
      notify "plan pass: $slug opened a PR on $ghrepo$([ "$ok" -eq 1 ] || echo ' (draft: check failed)')"
    else
      echo "$slug: push or PR failed"; notify "plan pass: $slug push/PR failed (see $LOG)"; failed=$((failed+1))
    fi
    git -C "$repo" worktree remove --force "$wt"
  done
  echo "=== exit $failed failed $(date) ==="
  [ "$failed" -eq 0 ]
) >> "$LOG" 2>&1 || rc=$?
if grep -q 'has not been trusted' "$LOG"; then
  notify "plan pass: workspace not trusted — run claude interactively here once" >> "$LOG" 2>&1
  [ "$rc" -ne 0 ] || rc=1
fi
exit "$rc"
