#!/usr/bin/env bash
# Mid-week site-health pass (hub contract 1.26.0): fixes broken links and pages, pages Google/Bing has
# not indexed, and DataForSEO ranking opportunities on live articles. Writes no new articles.
# Billed to the Claude API key (Omar 2026-11-29): CLAUDE_API_KEY from ~/.claude/secrets.env, read by
# name only and passed to this one claude session as ANTHROPIC_API_KEY. The Friday run and the daily
# translate pass keep the Max login. SEO_HEALTH_BUDGET_USD caps one pass (default 6), SEO_HEALTH_MAX_JOBS
# the jobs fixed per site (default 3), SEO_HEALTH_MAX_TOTAL the jobs per pass (default 12). Exits 0 without starting Claude when the queue has nothing to fix.
# Log: runs/<date>/health/health.log.
set -uo pipefail
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$PATH"
. scripts/notify.sh
RUN_DIR="runs/$(date +%F)/health"; mkdir -p "$RUN_DIR"
LOG="$RUN_DIR/health.log"
Q="$RUN_DIR/health-queue.json"
scripts/hub.sh health-queue "$Q" >/dev/null 2>"$Q.err"; qrc=$?
if [ "$qrc" -ne 0 ]; then
  reason=$(hub_fail_reason "$qrc")
  { echo "=== site-health $(date) — queue fetch failed ==="; cat "$Q.err"; notify "site-health pass: $reason (a 404 means the hub is older than contract 1.26.0)"; } >> "$LOG" 2>&1
  exit "$qrc"
fi
n=$(jq 'if .publishingPaused == true then 0 else [.sites[] | select(.site.publishingPaused != true)
  | (.brokenLinks | length) + ([.techIssues[] | select(.jobId != null)] | length)
  + ([.notIndexed[] | select(.engine == "google")] | length) + (.optimize | length)] | add // 0 end' "$Q" 2>/dev/null) \
  || { notify "site-health pass: unreadable health queue ($Q)" >> "$LOG" 2>&1; exit 1; }
if [ "${n:-0}" -eq 0 ]; then echo "=== site-health $(date) — nothing to fix ===" >> "$LOG"; exit 0; fi
# Split the plan into per-site files here (free) rather than in the billed session.
scripts/hub.sh plan "$RUN_DIR/plan.json" >/dev/null 2>"$RUN_DIR/plan.err" \
  || { notify "site-health pass: plan fetch failed (see $RUN_DIR/plan.err)" >> "$LOG" 2>&1; exit 1; }
jq -c '.sites[]' "$RUN_DIR/plan.json" | while IFS= read -r e; do printf '%s\n' "$e" > "$RUN_DIR/site-$(jq -r .site.id <<<"$e").json"; done
command -v claude >/dev/null || { echo "claude not on PATH" >> "$LOG"; notify "site-health pass: claude not on PATH" >> "$LOG" 2>&1; exit 1; }
KEY=$(set +u; set -a; . "$HOME/.claude/secrets.env" >/dev/null 2>&1; printf %s "${CLAUDE_API_KEY:-}")
[ -n "$KEY" ] || { notify "site-health pass: CLAUDE_API_KEY missing from ~/.claude/secrets.env" >> "$LOG" 2>&1; exit 1; }
rc=0
(
  echo "=== site-health $(date) — $n items, budget \$${SEO_HEALTH_BUDGET_USD:-6} ==="
  # A session started by the Claude desktop app inherits its proxy (ANTHROPIC_BASE_URL + host auth),
  # which bills the Max login and ignores ANTHROPIC_API_KEY (checked 2026-11-29). Drop it so the key pays.
  env -u ANTHROPIC_BASE_URL -u CLAUDE_CODE_SDK_HAS_HOST_AUTH_REFRESH -u CLAUDE_CODE_ENTRYPOINT -u CLAUDECODE -u CLAUDE_CODE_CHILD_SESSION \
    ANTHROPIC_API_KEY="$KEY" claude --model "${SEO_HEALTH_MODEL:-sonnet}" --max-budget-usd "${SEO_HEALTH_BUDGET_USD:-6}" \
    -p "/site-health --max-jobs ${SEO_HEALTH_MAX_JOBS:-3} --max-total ${SEO_HEALTH_MAX_TOTAL:-12}" --output-format text; crc=$?
  echo "=== exit $crc $(date) ==="
  [ "$crc" -eq 0 ] || { notify "site-health pass: claude exited $crc (see $LOG)"; exit "$crc"; }
) >> "$LOG" 2>&1 || rc=$?
if grep -q 'has not been trusted' "$LOG"; then
  notify "site-health pass: workspace not trusted — run claude interactively here once" >> "$LOG" 2>&1
  [ "$rc" -ne 0 ] || rc=1
fi
exit "$rc"
