#!/usr/bin/env bash
# Records whether a real, signed-in agy answers the map and tests schemas (lib/review/map.schema.json,
# lib/review/tests.schema.json) in the shape scripts/review.sh accepts, into shapes-result.txt. Not run
# by the suite: it needs a signed-in agy and sends two short invented prompts (a made-up two-file
# project written into the prompt text, nothing from this repository) to Google.
# Usage, from the repository root: bash tests/fixtures/agy/shapes.sh
set -euo pipefail
dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=$(cd "$dir/../../.." && pwd)
out="$dir/shapes-result.txt"
state="$HOME/.gemini/antigravity-cli"

for tool in timeout jq agy; do
  command -v "$tool" >/dev/null 2>&1 || { echo "shapes: $tool is not installed; the shape check needs timeout, jq and agy." >&2; exit 1; }
done

if ! agy usage >/dev/null 2>&1; then
  echo "shapes: agy usage did not exit 0; agy is signed out (a container rebuild signs it out). Run agy once in this terminal and sign in, then run this again." >&2
  exit 1
fi

work=$(mktemp -d "${TMPDIR:-/tmp}/agy-shapes.XXXXXX")
cleaned=0
uuid='^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
# Removes the brain directories this run created (new against the listing taken before; uuid-named, never a symlink).
cleanup() {
  [ "$cleaned" -eq 0 ] || return 0
  cleaned=1
  if [ -f "$work/brain-before" ]; then
    { ls "$state/brain" 2>/dev/null || true; } | sort >"$work/brain-after" || true
    { comm -13 "$work/brain-before" "$work/brain-after" | grep -E "$uuid" || true; } >"$work/brain-new"
    : >"$work/brain-removed"
    while IFS= read -r b; do
      [ -n "$b" ] && [ -d "$state/brain/$b" ] && [ ! -L "$state/brain/$b" ] || continue
      rm -rf "${state:?}/brain/$b" && echo "$b" >>"$work/brain-removed"
    done <"$work/brain-new"
  fi
}
trap 'cleanup; rm -rf "$work"' EXIT

{ ls "$state/brain" 2>/dev/null || true; } | sort >"$work/brain-before.part"
mv "$work/brain-before.part" "$work/brain-before"
mkdir "$work/cwd"

project='The project is a made-up two-file shell project. File scripts/hello.sh: a bash script that prints the word hello. File tests/run.sh: a bash script that runs every tests/*.test.sh and exits non-zero when one fails.'
map_prompt="$project Write a short structured map of this project (top-level layout, entry points, test layout, conventions, anything surprising), citing paths. Answer in the JSON schema you were given: a summary string and a map string. Write no file."
tests_prompt="$project Acceptance criterion 1: scripts/hello.sh prints hello and exits 0. Write black-box tests for it at new relative paths. Answer in the JSON schema you were given: a summary string and a files array of objects with a path and a content string. Write no file."

run_agy() { # run_agy <schema-file> <prompt> <answer-file>
  set +e
  (cd "$work/cwd" && timeout 240 agy --mode plan --output-format json --print-timeout 200s \
    --json-schema "$(jq -c . "$1")" --print="$2") >"$3" 2>/dev/null
  set -e
}
run_agy "$root/lib/review/map.schema.json" "$map_prompt" "$work/map.out"
run_agy "$root/lib/review/tests.schema.json" "$tests_prompt" "$work/tests.out"

# The same tests scripts/review.sh applies (valid_map, valid_tests).
verdict() { # verdict <answer-file> <jq-program>
  if jq -e '.status == "SUCCESS" and (.finished_reason // "") != "print_timeout" and (.structured_output | '"$2"')' "$1" >/dev/null 2>&1; then echo ok; else echo fail; fi
}
map_shape=$(verdict "$work/map.out" '(.summary | type == "string") and (.map | type == "string" and length > 0 and length <= 30000)')
tests_shape=$(verdict "$work/tests.out" '(.summary | type == "string") and (.files | type == "array" and length >= 1 and length <= 20) and all(.files[]; type == "object" and (.path | type == "string" and . != "") and (.content | type == "string")) and ((.files | map(.content | utf8bytelength) | add) <= 100000)')

head200() { jq -r '(.structured_output // .response // "")|tostring' "$1" 2>/dev/null | tr -d '[:cntrl:]' | cut -c1-200 || true; }
map_head=$(head200 "$work/map.out")
tests_head=$(head200 "$work/tests.out")

cleanup
join() { paste -sd, - | sed 's/,/, /g'; }
{
  echo "agy-version: $(agy --version 2>&1 | head -n1)"
  echo "date: $(date -u +%Y-%m-%d)"
  echo "map-shape: $map_shape"
  echo "tests-shape: $tests_shape"
  echo "map-answer: $map_head"
  echo "tests-answer: $tests_head"
  if [ -s "$work/brain-removed" ]; then echo "brain-directories-removed: $(join <"$work/brain-removed")"; else echo "brain-directories-removed: none"; fi
} | sed -e "s#$HOME#<home>#g" >"$out"
echo "shapes: wrote $out (map-shape: $map_shape, tests-shape: $tests_shape)"
