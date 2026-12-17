#!/usr/bin/env bash
# Records whether agy's input_tokens includes cache_read_tokens (#359), into cached-sample.json (the
# second run's answer) and cache-result.txt. It writes "no" only when the second run has cached tokens that
# input_tokens cannot hold, else "unverified"; never "yes", because total == input + output holds whether or
# not input_tokens holds the cache reads (agy 1.5.31 leaves them out of total_tokens either way).
# Not run by the suite: it needs a signed-in agy and sends
# the same short fixed prompt to Google twice (no repository content, nothing but that prompt).
# Usage, from the repository root: bash tests/fixtures/agy/cache.sh
set -euo pipefail
dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
out="$dir/cache-result.txt"
state="$HOME/.gemini/antigravity-cli"

for tool in timeout jq agy; do
  command -v "$tool" >/dev/null 2>&1 || { echo "cache: $tool is not installed; the cache check needs timeout, jq and agy." >&2; exit 1; }
done

if ! agy usage >/dev/null 2>&1; then
  echo "cache: agy usage did not exit 0; agy is signed out (a container rebuild signs it out). Run agy once in this terminal and sign in, then run this again." >&2
  exit 1
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/agy-cache.XXXXXX")
cleaned=0
uuid='^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
# Removes the brain directories and conversation files this run created (new against the listing taken before; uuid-named, never a symlink).
cleanup() {
  [ "$cleaned" -eq 0 ] || return 0
  cleaned=1
  [ -f "$work/brain-before" ] || return 0
  local kind name
  for kind in brain conversations; do
    { ls "$state/$kind" 2>/dev/null || true; } | sort >"$work/$kind-after" || true
    { comm -13 "$work/$kind-before" "$work/$kind-after" || true; } >"$work/$kind-new"
    while IFS= read -r name; do
      [ -n "$name" ] && [ ! -L "$state/$kind/$name" ] || continue
      printf '%s\n' "${name%.db}" | grep -Eq "$uuid" || continue
      rm -rf "${state:?}/$kind/$name"
    done <"$work/$kind-new"
  done
}
trap 'cleanup; rm -rf "$work"' EXIT

for kind in brain conversations; do
  { ls "$state/$kind" 2>/dev/null || true; } | sort >"$work/$kind-before.part"
  mv "$work/$kind-before.part" "$work/$kind-before"
done
mkdir "$work/cwd1" "$work/cwd2"

schema='{"type":"object","properties":{"answer":{"type":"string"}},"required":["answer"]}'
prompt=${CACHE_PROMPT:-'Reply with the answer "ok".'}
run_agy() { # run_agy <cwd> <answer-file>
  set +e
  (cd "$1" && timeout 120 agy --mode plan --output-format json --json-schema "$schema" --print="$prompt") >"$2" 2>/dev/null
  set -e
}
run_agy "$work/cwd1" "$work/first.json"
run_agy "$work/cwd2" "$work/second.json"

for f in first second; do
  jq -e '.status == "SUCCESS" and (.usage | type == "object")' "$work/$f.json" >/dev/null 2>&1 || { echo "cache: the $f run did not succeed with usage; nothing written." >&2; exit 1; }
done

u() { jq -r ".usage.$2 // 0" "$work/$1.json"; }
read -r cr in outtok total <<<"$(u second cache_read_tokens) $(u second input_tokens) $(u second output_tokens) $(u second total_tokens)"
if [ "$cr" -gt 0 ] && { [ "$cr" -gt "$in" ] || [ "$total" -eq $((in + cr + outtok)) ]; }; then
  # cache_read_tokens larger than input_tokens cannot be a part of it, nor can a total that adds them on top
  verdict=no
else
  verdict=unverified
fi

jq -c '{usage, duration_seconds, num_turns}' "$work/second.json" >"$dir/cached-sample.json"
cleanup
{
  echo "agy-version: $(agy --version 2>&1 | head -n1)"
  echo "date: $(date -u +%Y-%m-%d)"
  echo "cache-read-tokens: $cr"
  echo "input-tokens: $in"
  echo "total-tokens: $total"
  echo "output-tokens: $outtok"
  echo "input-includes-cache: $verdict"
} >"$out"
echo "cache: wrote $out (input-includes-cache: $verdict)"
