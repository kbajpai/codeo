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

handoff() {
    grep -q 'not a subagent' docs/handoff.md || fail handoff "docs/handoff.md does not say the agy review is not a subagent"
}

for c in headings links troubleshooting handoff; do "$c"; done

[[ $failed -eq 0 ]] || exit 1
echo "all cases passed"
