#!/usr/bin/env bash
# Generate hero images with headless Codex (ChatGPT login), one at a time.
# Usage: scripts/heroes.sh RUN_DIR [JOB_ID...]   (default: every job in RUN_DIR with an image brief)
# Reads RUN_DIR/job-<id>/image_brief.json (.prompt), writes RUN_DIR/images/<id>.jpg (1600px, ≤ 300 KB).
# Jobs that already have a file are skipped, so a rerun only fills gaps. Nothing is uploaded:
# look at the images, then `scripts/hub.sh image JOB_ID FILE "ALT"`.
set -uo pipefail
export PATH="$HOME/.npm-global/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
run=${1:?usage: heroes.sh RUN_DIR [JOB_ID...]}; shift
model=${CODEX_IMAGE_MODEL:-gpt-5.6-terra} limit=${HERO_TIMEOUT:-300} failed=0
command -v codex >/dev/null || { echo "codex not on PATH" >&2; exit 1; }
mkdir -p "$run/images"
if [ $# -eq 0 ]; then set -- $(ls -d "$run"/job-*/ | sed 's#.*/job-##; s#/##'); fi
for id in "$@"; do
  brief="$run/job-$id/image_brief.json" out="$run/images/$id.jpg" log="$run/images/$id.log"
  [ -f "$brief" ] && [ ! -f "$out" ] || continue
  scene=$(node -pe 'JSON.parse(require("fs").readFileSync(process.argv[1],"utf8")).prompt' "$brief")
  # macOS has no timeout(1). Run codex in its own process group and stop the whole group at the limit:
  # a dropped connection otherwise hangs it for hours, and stopping only the launcher leaves the worker behind.
  perl -e '$t=shift; $p=fork//die; if(!$p){setpgrp(0,0); exec @ARGV or exit 127} $SIG{ALRM}=sub{kill "TERM",-$p; sleep 3; kill "KILL",-$p; exit 124}; alarm $t; waitpid $p,0; exit $?>>8' "$limit" codex exec -m "$model" -c model_reasoning_effort='"low"' -s read-only --skip-git-repo-check \
    "Use your built-in image generation tool to make exactly one landscape 16:9 photorealistic editorial image. Scene: $scene. Strict: no text, letters, numbers, logos or watermarks anywhere; no readable screens; no banknotes; no identifiable faces; people modestly and fully clothed; no wounds, blood or before/after. Then reply only with the saved file path." </dev/null >"$log" 2>&1
  sid=$(grep -m1 -oE 'session id: [0-9a-f-]+' "$log" | cut -d' ' -f3)
  png=""; [ -n "$sid" ] && png=$(ls -t "$HOME/.codex/generated_images/$sid"/*.png 2>/dev/null | head -1)
  if [ -z "$png" ]; then echo "$id FAILED (see $log)"; failed=1; continue; fi
  for q in 82 74 66 58 50 42; do
    sips -s format jpeg -s formatOptions $q --resampleWidth 1600 "$png" --out "$out" >/dev/null 2>&1
    [ "$(stat -f%z "$out")" -le 300000 ] && break
  done
  echo "$id $out"
done
exit $failed
