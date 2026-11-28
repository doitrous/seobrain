#!/usr/bin/env bash
# Entry point for the Claude desktop scheduled task `seo-weekly-run` (launchd can't run from ~/Documents, see README → Schedule).
# Starts scripts/weekly.sh detached so it outlives the trigger session, then prints run.log until the run
# gets past the plan fetch (or 90s). Refuses (exit 3) if a weekly.sh is already running.
cd "$(dirname "$0")/.."
if pgrep -f 'weekly\.sh' >/dev/null; then echo "not started: already running:"; pgrep -fl 'weekly\.sh'; exit 3; fi
LOG="runs/$(date +%F)/run.log"; before=$(wc -l < "$LOG" 2>/dev/null || echo 0)
# Subshell + setsid: weekly.sh is reparented to launchd in its own session, so the trigger session's process-tree
# kill on exit can't reach it (plain nohup/& children were killed). It keeps the app's ~/Documents access.
( nohup perl -MPOSIX -e 'setsid; exec @ARGV' bash scripts/weekly.sh </dev/null >/dev/null 2>&1 & )
echo "started weekly.sh, log: $LOG"
for _ in $(seq 45); do
  sleep 2
  tail -n +"$((before + 1))" "$LOG" 2>/dev/null | grep -qE '^=== (site .* start|exit )' && break
done
tail -n +"$((before + 1))" "$LOG" 2>/dev/null | grep -vE '^Permission allow rule' | head -20
