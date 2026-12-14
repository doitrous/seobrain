#!/usr/bin/env bash
# Entry point for the Claude desktop scheduled task `seo-plan-pass` (weekly). launchd can't run from
# ~/Documents (README → Schedule), so the task starts plan.sh detached, the same way health-detached.sh
# starts health.sh, and prints its log. Refuses (exit 3) when a plan, health or weekly run is going.
cd "$(dirname "$0")/.."
if pgrep -f 'scripts/plan\.sh|scripts/health\.sh|weekly\.sh' >/dev/null; then echo "not started: already running:"; pgrep -fl 'scripts/plan\.sh|scripts/health\.sh|weekly\.sh'; exit 3; fi
# Pick up merged prompt and script changes first (git replaces files, so the running script is unaffected).
git pull -q --ff-only origin main 2>/dev/null || echo "warning: could not update the brain checkout, running $(git log -1 --format=%h)"
D="runs/$(date +%F)/plan"; mkdir -p "$D"; LOG="$D/plan.log"; before=$(wc -l < "$LOG" 2>/dev/null || echo 0)
# Subshell + setsid: reparented to launchd in its own session, so the trigger session's exit can't kill it.
( nohup perl -MPOSIX -e 'setsid; exec @ARGV' bash scripts/plan.sh </dev/null >/dev/null 2>&1 & )
echo "started plan.sh, log: $LOG"
for _ in $(seq 30); do
  sleep 2
  pgrep -f 'scripts/plan\.sh' >/dev/null || break   # nothing to do: plan.sh exits without a Claude session
  tail -n +"$((before + 1))" "$LOG" 2>/dev/null | grep -qE '^=== .* start ' && break
done
tail -n +"$((before + 1))" "$LOG" 2>/dev/null | head -10
pgrep -f 'scripts/plan\.sh' >/dev/null && echo "plan.sh is running" || echo "plan.sh finished"
