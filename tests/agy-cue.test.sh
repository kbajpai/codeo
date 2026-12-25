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
    grep -qF -- 'mktemp -d' "$file" || fail "$1 — no mktemp -d"
    grep -qF -- 'outside the repository' "$file" || fail "$1 — no outside the repository"
    grep -qF -- 'whether or not the helper succeeded' "$file" || fail "$1 — no cleanup on failure"
    grep -qF -- '(exit 10 not installed, 11 not signed in, 12 timed out,' "$file" || fail "$1 — no exit-code list"
    grep -qF -- '13 agy error, 14 unusable output, 15 refused input)' "$file" || fail "$1 — no exit-code list tail"
    local b=""
    [[ "$1" != qc ]] || b="--boundary a "
    grep -qF -- 'scripts/review.sh" run '"$b$2" "$file" || fail "$1 — no scripts/review.sh\" run $b$2"
    grep -qF -- 'scripts/review.sh" manifest '"$b$2" "$file" || fail "$1 — no scripts/review.sh\" manifest $b$2"
}

check_skill qc qc
check_skill plan plan
check_skill issue issue
check_skill triage triage
grep -qF -- '`draft.md`' "$plugin_root/skills/plan/SKILL.md" || fail "plan — no draft.md"
grep -qF -- '`criteria.md`' "$plugin_root/skills/plan/SKILL.md" || fail "plan — no criteria.md"
for name in qc plan; do
    grep -qF -- 'gh api repos/<owner>/<name>/issues/<N> --jq .body' "$plugin_root/skills/$name/SKILL.md" || fail "$name — no issue-body fetch command"
done
grep -qF -- '`draft.md`' "$plugin_root/skills/issue/SKILL.md" || fail "issue — no draft.md"
grep -qF -- '`request.md`' "$plugin_root/skills/issue/SKILL.md" || fail "issue — no request.md"
grep -qF -- '`items.md`' "$plugin_root/skills/triage/SKILL.md" || fail "triage — no items.md"

# A declined send is not a silent skip: each skill says what a no leads to.
for name in plan issue triage; do
    grep -qF -- 'declines the send, *go on without agy*: nothing is sent' "$plugin_root/skills/$name/SKILL.md" || fail "$name — no word on a declined send"
    grep -qF -- 'agy declined by the engineer' "$plugin_root/skills/$name/SKILL.md" || fail "$name — a declined send is not recorded"
done
grep -qF -- 'cause `declined by the engineer`' "$plugin_root/skills/qc/SKILL.md" || fail "qc — a declined send is not treated as agy not having run"

# Skills with no review point refuse the cue in one line; the precedence sentence stays first.
precedence='Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.'
for name in cleanup setup meta doctor; do
    file="$plugin_root/skills/$name/SKILL.md"
    want='**Engine cue.** This skill has no review point, so it never runs on agy. If the engineer'"'"'s words ask for agy, print `codeo: /codeo:'"$name"' has no review point; say "claude" or leave the cue out` and stop, before anything else is done.'
    grep -qxF -- "$want" "$file" || fail "$name — no no-review-point Engine cue paragraph"
    first=$(awk 'BEGIN{n=0} /^---$/{n++; next} n>=2 && NF{print; exit}' "$file")
    [[ "$first" == "$precedence" ]] || fail "$name — precedence sentence is not the first body line"
done

# init has one agy role, the context map, asked for as `agy map`; anything else is refused in one line.
file="$plugin_root/skills/init/SKILL.md"
want='**Engine cue.** This skill'"'"'s only agy role is the context map, asked for as `agy map`. Any other words that ask for agy print `codeo: /codeo:init has no review point; say "agy map", "claude" or leave the cue out` and stop, before anything else is done.'
grep -qxF -- "$want" "$file" || fail "init — no context-map Engine cue paragraph"
first=$(awk 'BEGIN{n=0} /^---$/{n++; next} n>=2 && NF{print; exit}' "$file")
[[ "$first" == "$precedence" ]] || fail "init — precedence sentence is not the first body line"
for s in 'scripts/review.sh" manifest --boundary a map' 'scripts/review.sh" run --boundary a map' 'mktemp -d' 'outside the repository' \
    'whether or not the helper succeeded' '(exit 10 not installed, 11 not signed in, 12 timed out,' \
    '13 agy error, 14 unusable output, 15 refused input)' 'agy map declined by the engineer' 'agy map not run:'; do
    grep -qF -- "$s" "$file" || fail "init — no [$s]"
done

# implement has one agy role, blind spec tests, asked for as `agy tests`; anything else is refused in one line.
file="$plugin_root/skills/implement/SKILL.md"
want='**Engine cue.** This skill'"'"'s only agy role is blind spec tests, asked for as `agy tests`. Any other words that ask for agy print `codeo: /codeo:implement has no review point; say "agy tests", "claude" or leave the cue out` and stop, before anything else is done.'
grep -qxF -- "$want" "$file" || fail "implement — no spec-tests Engine cue paragraph"
first=$(awk 'BEGIN{n=0} /^---$/{n++; next} n>=2 && NF{print; exit}' "$file")
[[ "$first" == "$precedence" ]] || fail "implement — precedence sentence is not the first body line"
for s in 'criteria.md' 'approved-plan.md' 'conventions.md' 'scripts/review.sh" manifest --boundary b tests' 'scripts/review.sh" run --boundary b tests' \
    'scripts/spec-tests.sh" stage' 'scripts/spec-tests.sh" land' 'mktemp -d' 'outside every repository and worktree' \
    'only after the engineer says yes to the diff' 'agy tests declined by the engineer' 'agy tests not run:' \
    '(exit 10 not installed, 11 not signed in, 12 timed out,' '13 agy error, 14 unusable output, 15 refused input)'; do
    grep -qF -- "$s" "$file" || fail "implement — no [$s]"
done

# close has no review point and its wiki step is not one: agy runs there only on the engineer's yes.
file="$plugin_root/skills/close/SKILL.md"
want='**Engine cue.** This skill has no review point, and its wiki step (13a) is not one either: agy runs there only on the engineer'"'"'s yes at the wiki offer, never on a cue in the invocation. If the engineer'"'"'s words ask for agy, print `codeo: /codeo:close has no review point; say "claude" or leave the cue out` and stop, before anything else is done.'
grep -qxF -- "$want" "$file" || fail "close — no reworded Engine cue paragraph"
first=$(awk 'BEGIN{n=0} /^---$/{n++; next} n>=2 && NF{print; exit}' "$file")
[[ "$first" == "$precedence" ]] || fail "close — precedence sentence is not the first body line"

# docs has no review point either, but asks for agy itself, at wiki step 3, on the engineer's yes.
file="$plugin_root/skills/docs/SKILL.md"
want='**Engine cue.** This skill has no review point. agy runs here only on the engineer'"'"'s yes at wiki step 3, never on a cue in the invocation; if the engineer'"'"'s words ask for agy when invoking, say that agy is asked at wiki step 3 and carry on.'
grep -qxF -- "$want" "$file" || fail "docs — no Engine cue paragraph"
first=$(awk 'BEGIN{n=0} /^---$/{n++; next} n>=2 && NF{print; exit}' "$file")
[[ "$first" == "$precedence" ]] || fail "docs — precedence sentence is not the first body line"
grep -qF -- 'scripts/wiki.sh" manifest <stage>' "$file" || fail "docs — step 3 does not show the manifest through wiki.sh manifest"

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
