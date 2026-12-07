#!/usr/bin/env bash
# Checks that each skill that can run agy as a reviewer says how the engineer asks for it and
# calls it only through scripts/review.sh. Never runs agy.
#
#   agy-cue.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

failures=0
fail() {
    echo "FAIL: $1"
    failures=$((failures + 1))
}

# $1 skill, $2 review point.
check_skill() {
    local file="$plugin_root/skills/$1/SKILL.md"
    grep -qF -- '**Engine cue.**' "$file" || fail "$1 — no **Engine cue.** paragraph"
    grep -qF -- 'scripts/review.sh" run '"$2" "$file" || fail "$1 — no scripts/review.sh\" run $2"
}

check_skill qc qc
check_skill plan plan
check_skill issue issue
check_skill triage triage

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
