#!/usr/bin/env bash
# Exercises lib/refmatch.jq: ref_match (a ruleset ref pattern against a full ref name) and rs_applies
# (a ruleset's include and exclude lists against a ref).
#
#   refmatch.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

failures=0
current=
fail() { echo "FAIL $current: $*"; failures=$((failures + 1)); }

if [[ ! -f $repo/lib/refmatch.jq ]]; then
    fail "lib/refmatch.jq is missing"
    echo "$failures failure(s)"
    exit 1
fi

# match_row PATTERN REF BASE WANT: ref_match gives true for want=match, false for want=no.
match_row() {
    local got want=false
    [[ $4 == match ]] && want=true
    got=$(jq -n -r -L "$repo/lib" --arg ref "$2" --arg pat "$1" --arg base "$3" \
        'include "refmatch"; $ref | ref_match($pat; $base)') || got="jq failed"
    [[ $got == "$want" ]] || fail "ref_match [$1] against [$2] (base $3) gave [$got], wanted [$want]"
}

# applies RULESET_JSON REF BASE WANT
applies() {
    local got
    got=$(jq -n -r -L "$repo/lib" --argjson rs "$1" --arg ref "$2" --arg base "$3" \
        'include "refmatch"; rs_applies($rs; $ref; $base)') || got="jq failed"
    [[ $got == "$4" ]] || fail "rs_applies $1 against [$2] gave [$got], wanted [$4]"
}

pattern_table() {
    local pat ref base want
    while IFS=$'\t' read -r pat ref base want; do
        match_row "$pat" "$ref" "$base" "$want"
    done <<'TABLE'
~ALL	refs/heads/anything	main	match
~ALL	refs/tags/v1	main	match
~DEFAULT_BRANCH	refs/heads/main	main	match
~DEFAULT_BRANCH	refs/heads/trunk	main	no
~DEFAULT_BRANCH	refs/tags/main	main	no
refs/heads/feat/**	refs/heads/feat/1-x	main	match
refs/heads/feat/**	refs/heads/feat/a/b	main	match
refs/heads/feat/**	refs/heads/fix/1	main	no
refs/heads/*	refs/heads/main	main	match
refs/heads/*	refs/heads/feat/1	main	no
refs/tags/*	refs/tags/v1.2.3	main	match
refs/tags/v*	refs/tags/v1.2.3	main	match
refs/tags/v*	refs/tags/x1	main	no
refs/heads/ma?n	refs/heads/main	main	match
refs/heads/ma?n	refs/heads/ma/n	main	no
refs/heads/a.b	refs/heads/a.b	main	match
refs/heads/a.b	refs/heads/axb	main	no
refs/heads/a+b	refs/heads/aab	main	no
refs/heads/(x)	refs/heads/x	main	no
TABLE
}

ref_patterns_match_as_documented() { pattern_table; }

rs_include_matches_and_exclude_does_not() {
    applies '{"conditions":{"ref_name":{"include":["refs/heads/*"],"exclude":["refs/heads/dev"]}}}' refs/heads/main main true
}
rs_include_and_exclude_both_match() {
    applies '{"conditions":{"ref_name":{"include":["refs/heads/*"],"exclude":["refs/heads/main"]}}}' refs/heads/main main false
}
rs_empty_include_is_false() {
    applies '{"conditions":{"ref_name":{"include":[],"exclude":[]}}}' refs/heads/main main false
}
rs_missing_include_is_false() {
    applies '{"conditions":{}}' refs/heads/main main false
}
rs_default_branch_token_uses_base() {
    applies '{"conditions":{"ref_name":{"include":["~DEFAULT_BRANCH"]}}}' refs/heads/trunk trunk true
}

cases=(ref_patterns_match_as_documented rs_include_matches_and_exclude_does_not
    rs_include_and_exclude_both_match rs_empty_include_is_false rs_missing_include_is_false
    rs_default_branch_token_uses_base)
for current in "${cases[@]}"; do "$current"; done

if ((failures)); then echo "$failures failure(s)"; exit 1; fi
echo "all cases passed"
