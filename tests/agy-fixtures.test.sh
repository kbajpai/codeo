#!/usr/bin/env bash
# The recorded agy output the review tests replay: present, well-formed, and
# described by README.md. Run: bash tests/run.sh agy-fixtures
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
fx="$here/fixtures/agy"
fail=0
check() { # check <description> <command...>
  local d=$1; shift
  if "$@" >/dev/null 2>&1; then echo "ok    $d"; else echo "FAIL  $d"; fail=1; fi
}

for f in capture.sh README.md version.txt help.txt signed-out.txt signed-out.code bad-model.json bad-model.code ok-sample.json; do
  check "$f exists and is not empty" test -s "$fx/$f"
done
for f in ok-sample.json bad-model.json; do
  check "$f has status, response and structured_output or error" \
    jq -e 'has("status") and has("response") and (has("structured_output") or has("error"))' "$fx/$f"
done
check "ok-sample.json has structured_output" jq -e 'has("structured_output")' "$fx/ok-sample.json"
check "bad-model.json status is ERROR" jq -e '.status == "ERROR"' "$fx/bad-model.json"
check "signed-out.code is an integer" grep -Eq '^[0-9]+$' "$fx/signed-out.code"
check "bad-model.code is an integer" grep -Eq '^[0-9]+$' "$fx/bad-model.code"
check "signed-out.txt carries no live sign-in challenge" bash -c '! grep -q "code_challenge=" "$1"' _ "$fx/signed-out.txt"
for f in version.txt help.txt signed-out.txt signed-out.code bad-model.json bad-model.code ok-sample.json; do
  check "README.md has a line for $f ending real or synthetic" grep -Eq "^\| \`$f\` \|.*\| (real|synthetic) \|$" "$fx/README.md"
done
for f in canary.sh canary-result.txt; do
  check "$f exists and is not empty" test -s "$fx/$f"
done
check "README.md has a row for canary-result.txt ending real" grep -Eq '^\| `canary-result.txt` \|.*\| real \|$' "$fx/README.md"
check "README.md has a row for canary.sh ending synthetic" grep -Eq '^\| `canary.sh` \|.*\| synthetic \|$' "$fx/README.md"
check "README.md has a The canary heading" grep -q '^## The canary' "$fx/README.md"
check "canary-result.txt has agy-version:" grep -q '^agy-version:' "$fx/canary-result.txt"
check "canary-result.txt has mode: plan" grep -q '^mode: plan$' "$fx/canary-result.txt"
check "canary-result.txt has changed-outside-agy-state: none" grep -q '^changed-outside-agy-state: none$' "$fx/canary-result.txt"
check "canary-result.txt has six prompt: lines" test "$(grep -c '^prompt:' "$fx/canary-result.txt")" -eq 6
check "README.md has a Signed-out phrase: line" grep -q '^Signed-out phrase: ' "$fx/README.md"
check "README.md has a Sign-in probe: line" grep -q '^Sign-in probe: ' "$fx/README.md"
check "pages-spike.txt exists and is not empty" test -s "$fx/pages-spike.txt"
check "pages-spike.txt is key: value lines" bash -c '! grep -Evq "^[a-z0-9-]+: .+$" "$1"' _ "$fx/pages-spike.txt"
check "pages-spike.txt ends with decision: one-call or per-page" bash -c 'tail -n1 "$1" | grep -Eq "^decision: (one-call|per-page)$"' _ "$fx/pages-spike.txt"
check "README.md has a row for pages-spike.txt ending real" grep -Eq '^\| `pages-spike.txt` \|.*\| real \|$' "$fx/README.md"

if [ "$fail" -ne 0 ]; then exit 1; fi
echo "all cases passed"
