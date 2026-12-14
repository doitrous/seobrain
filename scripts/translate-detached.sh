#!/usr/bin/env bash
# Entry point for the Claude desktop scheduled task `seo-daily-translate` (daily 09:00 Cairo). launchd can't
# run from ~/Documents (macOS TCC, exit 126/78 — see README → Schedule), so the task starts translate.sh
# detached, the same way weekly-detached.sh starts weekly.sh, and prints its log. Refuses (exit 3) when a
# translate.sh or weekly.sh is already running (a weekly run localizes in its own §7b).
cd "$(dirname "$0")/.."
if pgrep -f 'translate\.sh|weekly\.sh' >/dev/null; then echo "not started: already running:"; pgrep -fl 'translate\.sh|weekly\.sh'; exit 3; fi
# Pick up merged prompt and script changes first (git replaces files, so the running script is unaffected).
git pull -q --ff-only origin main 2>/dev/null || echo "warning: could not update the brain checkout, running $(git log -1 --format=%h)"
LOG="runs/$(date +%F)/translate.log"; mkdir -p "runs/$(date +%F)"; before=$(wc -l < "$LOG" 2>/dev/null || echo 0)
# Subshell + setsid: reparented to launchd in its own session, so the trigger session's exit can't kill it.
( nohup perl -MPOSIX -e 'setsid; exec @ARGV' bash scripts/translate.sh </dev/null >/dev/null 2>&1 & )
echo "started translate.sh, log: $LOG"
for _ in $(seq 30); do
  sleep 2
  pgrep -f 'translate\.sh' >/dev/null || break   # empty queue: translate.sh exits at once, no Claude session
  tail -n +"$((before + 1))" "$LOG" 2>/dev/null | grep -q '^=== translate' && break
done
tail -n +"$((before + 1))" "$LOG" 2>/dev/null | head -10
pgrep -f 'translate\.sh' >/dev/null && echo "translate.sh is running" || echo "translate.sh finished (empty queue or done)"
