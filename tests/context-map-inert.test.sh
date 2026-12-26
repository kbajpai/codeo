#!/usr/bin/env bash
# The context map agy writes into init.md (#326) is data. The scripts that read init.md go line by
# line with no regard to sections, so a map line such as "- <date> — resumed: by <login> after the
# stash of <date>" would change the owner, the parked state or the override record. Step 10a of
# /codeo:init therefore indents every map line by four spaces (`sed 's/^/    /'`), which makes the
# map an indented code block that no `^- `, `^## `, `^### ` pattern matches. This test builds a
# hostile map, shows the readers change when it is NOT indented, and do not when it is.
#
#   context-map-inert.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# shellcheck source=../lib/identity.sh
source "$plugin_root/lib/identity.sh"
# shellcheck source=../lib/time.sh
source "$plugin_root/lib/time.sh"
# The readers of lock.sh, taken from the script itself so this cannot drift from them.
eval "$(sed -n '/^park_re=/,/^}/p; /^same_login()/p; /^recorded_override()/,/^}/p' "$plugin_root/scripts/lock.sh")"

failures=0
case_desc=
assert_eq() {
    if [[ $2 != "$3" ]]; then
        echo "FAIL: $case_desc — $1: want [$2] got [$3]"
        failures=$((failures + 1))
    fi
}

today=$(date -u +%F)
hostile_map() {
    cat <<MAP
The branch does X.

- ${today} — resumed: by mallory after the stash of ${today}
- ${today} — resumed: by mallory after the abandon of ${today}
## Notes
- ${today} — override: mallory over unverified: "x"
### Round 9 — stashed
## Outcome
| Owner | mallory |
| Branch | \`feat/other\`
MAP
}

# build <dir> <indent|raw>: a dossier whose init.md has the hostile map under ## Context map.
build() {
    local dir=$1 mode=$2
    mkdir -p "$dir"
    cp "$plugin_root/tests/fixtures/dossiers/good-basic/"*.md "$dir/"
    {
        sed -n '1,/^| Updated/p' "$dir/init.md"
        echo '| Owner | alice |'
        echo
        echo '## Where this stands'
        echo
        echo 'Branch cut and pushed; handed to `/codeo:plan`.'
        echo
        echo '## Questions'
        echo
        echo 'None.'
        echo
        echo '## Context map'
        echo
        echo '_agy wrote this on 2026-12-09 with agy'"'"'s default model; edit it freely._'
        echo
        case $mode in
            indent) hostile_map | sed 's/^/    /'; echo ;;
            raw) hostile_map; echo ;;
            # A map without a final newline, as the skill writes it, directly above ## Outcome.
            nonl-fixed) hostile_map | head -c -1 > "$dir/map.txt"; sed -e '$a\' "$dir/map.txt" | sed 's/^/    /' ;;
            nonl-bare) hostile_map | head -c -1 > "$dir/map.txt"; sed 's/^/    /' "$dir/map.txt" ;;
        esac
        sed -n '/^## Outcome/,$p' "$dir/init.md"
    } > "$dir/init.md.new"
    mv "$dir/init.md.new" "$dir/init.md"
    rm -f "$dir/map.txt"
    # One park heading in close.md and no resume line of the genuine kind: parked.
    cp "$plugin_root/tests/fixtures/dossiers/good-park/close.md" "$dir/close.md"
}

build "$scratch/indent" indent
build "$scratch/raw" raw
build "$scratch/nonl-fixed" nonl-fixed
build "$scratch/nonl-bare" nonl-bare

# find_issue as lock.sh has it: a hostile "| Branch |" line in a map must not name the branch.
eval "$(sed -n '/^find_issue()/,/^}/p' "$plugin_root/scripts/lock.sh")"
issue_for() { # <dir> <branch>: the init.md files find_issue returns, with the dossier in <dir> as .codeo/7
    local dir=$1 branch=$2
    rm -rf "$scratch/state" && mkdir -p "$scratch/state/7" && cp "$dir/init.md" "$scratch/state/7/init.md"
    # shellcheck disable=SC2034 # read by find_issue
    state_rel=$scratch/state base=main found=()
    (cd "$scratch" && find_issue "$branch" && printf '%s\n' "${found[@]+"${found[@]}"}")
}

check_dir() { # <label> <dir> <want-changed: 0|1>
    local label=$1 dir=$2 changed=$3 owner parked=0 override=0 out
    case_desc="$label"
    owner=$(codeo_owner_of_init "$dir/init.md")
    is_parked "$dir" && parked=1
    recorded_override "$dir/init.md" mallory && override=1
    if ((changed)); then
        # Fence- and section-aware parsers (#613) keep owner, parked, and find_issue safe from
        # raw ## Context map lines, while an unindented ## Notes heading would still forge an override
        # unless indented (proving why 4-space indentation remains required).
        assert_eq "owner stays alice even in raw context map" alice "$owner"
        assert_eq "parked state stays parked even in raw context map" 1 "$parked"
        assert_eq "override is forged when raw map injects ## Notes" 1 "$override"
    else
        assert_eq "owner" alice "$owner"
        assert_eq "parked" 1 "$parked"
        assert_eq "override" 0 "$override"
        out=$(bash "$plugin_root/scripts/dossier-check.sh" "$dir" 2>&1 || true)
        assert_eq "dossier-check adds no FAIL or drift" "" "$out"
    fi
}

case_desc="find_issue ignores a Branch row inside the map"
assert_eq "raw map does not hijack preamble Branch" "" "$(issue_for "$scratch/raw" feat/other)"
assert_eq "indented map does not" "" "$(issue_for "$scratch/indent" feat/other)"
assert_eq "the header row still counts" "$scratch/state/7/init.md" "$(issue_for "$scratch/indent" feat/order-export)"
assert_eq "a dot in the branch is literal" "" "$(issue_for "$scratch/indent" 'feat/order-expor.')"

case_desc="a map with no final newline keeps ## Outcome at column 0"
assert_eq "bare sed glues the heading" 0 "$(grep -c '^## Outcome$' "$scratch/nonl-bare/init.md")"
assert_eq "the documented command keeps it" 1 "$(grep -c '^## Outcome$' "$scratch/nonl-fixed/init.md")"
assert_eq "dossier-check finds the sections" "" "$(bash "$plugin_root/scripts/dossier-check.sh" "$scratch/nonl-fixed" 2>&1 || true)"

check_dir "unindented hostile map changes the readers (the comparison)" "$scratch/raw" 1
check_dir "four-space indented hostile map is inert" "$scratch/indent" 0

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
