#!/usr/bin/env bash
# Guards the pages that document agy, the optional second reviewer:
#   headings         docs/review-engine.md has its banner, Contents and each section the page promises
#   links            README.md, docs/skills.md and docs/quickstart.md name agy and link review-engine.md
#   troubleshooting  docs/troubleshooting.md has an entry for each of the five failure causes
#   handoff          docs/handoff.md says the agy review is not a subagent
#
#   bash tests/review-docs.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo"

failed=0
fail() { printf 'FAIL %s: %s\n' "$1" "$2"; failed=1; }

page=docs/review-engine.md

headings() {
    [[ -f $page ]] || { fail headings "$page does not exist"; return; }
    local h
    for h in "## Contents" "## The cue" "## What agy receives" "## The scratch directory and repoContext" \
        "## The manifest" "## When agy does not run" "## Privacy" "## Settings" "## Limits" \
        "## Deferred work" "## The flow"; do
        grep -qxF -- "$h" "$page" || fail headings "$page has no heading '$h'"
    done
    [[ "$(sed -n 1p "$page")" == "# The second reviewer" ]] || fail headings "$page does not start with '# The second reviewer'"
    grep -q '^> \*\*Status' "$page" || fail headings "$page has no status banner"
    grep -q 'sequenceDiagram' "$page" || fail headings "$page has no sequence diagram"
}

links() {
    local f
    for f in README.md docs/skills.md docs/quickstart.md; do
        grep -q 'agy' "$f" || fail links "$f does not name agy"
        grep -q 'review-engine\.md' "$f" || fail links "$f does not link review-engine.md"
    done
}

troubleshooting() {
    local cause
    for cause in "not installed" "not signed in" "timed out" "agy error" "unusable output"; do
        grep -q "^\*\*.*agy.*$cause" docs/troubleshooting.md || fail troubleshooting "no entry for '$cause'"
    done
}

limits() {
    grep -q 'runs as the same user' "$page" || fail limits "$page does not state the same-user limit"
    grep -q 'convenience, not a boundary' "$page" || fail limits "$page does not say the working directory is not a boundary"
    if grep -q 'nothing else visible' "$page"; then fail limits "$page still says nothing else is visible to agy"; fi
    grep -q 'is not on a volume' "$page" || fail limits "$page does not say ~/.gemini is not on a volume"
}

entries() {
    grep -q '^\*\*agy did not run: refused input' docs/troubleshooting.md || fail entries "no entry for refused input"
    local want got
    want=$(awk '/^## During a workflow/{f=1;next}/^## Checks from/{f=0}f&&/^\*\*/' docs/troubleshooting.md | wc -l)
    got=$(sed -n 's/^<summary>During a workflow (\([0-9]*\) entries)<\/summary>$/\1/p' docs/troubleshooting.md)
    [[ "$want" == "$got" ]] || fail entries "During a workflow says $got entries, has $want"
}

handoff() {
    grep -q 'not a subagent' docs/handoff.md || fail handoff "docs/handoff.md does not say the agy review is not a subagent"
}

for c in headings links troubleshooting limits entries handoff; do "$c"; done

[[ $failed -eq 0 ]] || exit 1
echo "all cases passed"
