#!/usr/bin/env bash
# Entry point for the Claude desktop scheduled task `seo-site-health` (Sun/Tue/Thu 11:05 Cairo). launchd
# can't run from ~/Documents (README → Schedule), so the task starts health.sh detached, the same way
# translate-detached.sh starts translate.sh, and prints its log. Refuses (exit 3) when a health.sh or
# weekly.sh is already running.
cd "$(dirname "$0")/.."
if pgrep -f 'scripts/health\.sh|weekly\.sh' >/dev/null; then echo "not started: already running:"; pgrep -fl 'scripts/health\.sh|weekly\.sh'; exit 3; fi
# Pick up merged prompt and script changes first (git replaces files, so the running script is unaffected).
git pull -q --ff-only origin main 2>/dev/null || echo "warning: could not update the brain checkout, running $(git log -1 --format=%h)"
D="runs/$(date +%F)/health"; mkdir -p "$D"; LOG="$D/health.log"; before=$(wc -l < "$LOG" 2>/dev/null || echo 0)
# Subshell + setsid: reparented to launchd in its own session, so the trigger session's exit can't kill it.
( nohup perl -MPOSIX -e 'setsid; exec @ARGV' bash scripts/health.sh </dev/null >/dev/null 2>&1 & )
echo "started health.sh, log: $LOG"
for _ in $(seq 30); do
  sleep 2
  pgrep -f 'scripts/health\.sh' >/dev/null || break   # nothing to fix: health.sh exits at once, no Claude session
  tail -n +"$((before + 1))" "$LOG" 2>/dev/null | grep -q '^=== site-health' && break
done
tail -n +"$((before + 1))" "$LOG" 2>/dev/null | head -10
pgrep -f 'scripts/health\.sh' >/dev/null && echo "health.sh is running" || echo "health.sh finished (nothing to fix, or done)"
