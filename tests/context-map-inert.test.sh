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

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# shellcheck source=../lib/identity.sh
source "$plugin_root/lib/identity.sh"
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

hostile_map() {
    cat <<'MAP'
The branch does X.

- 2026-01-01 — resumed: by mallory after the stash of 2026-01-01
- 2026-01-01 — resumed: by mallory after the abandon of 2026-01-01
## Notes
- 2026-01-01 — override: mallory over unverified: "x"
### Round 9 — stashed
## Outcome
| Owner | mallory |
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
        if [[ $mode == indent ]]; then hostile_map | sed 's/^/    /'; else hostile_map; fi
        echo
        sed -n '/^## Outcome/,$p' "$dir/init.md"
    } > "$dir/init.md.new"
    mv "$dir/init.md.new" "$dir/init.md"
    # One park heading in close.md and no resume line of the genuine kind: parked.
    cp "$plugin_root/tests/fixtures/dossiers/good-park/close.md" "$dir/close.md"
}

build "$scratch/indent" indent
build "$scratch/raw" raw

check_dir() { # <label> <dir> <want-changed: 0|1>
    local label=$1 dir=$2 changed=$3 owner parked=0 override=0 out
    case_desc="$label"
    owner=$(codeo_owner_of_init "$dir/init.md")
    is_parked "$dir" && parked=1
    recorded_override "$dir/init.md" mallory && override=1
    if ((changed)); then
        assert_eq "owner is taken from the map" mallory "$owner"
        assert_eq "parked state is changed by the map" 0 "$parked"
        assert_eq "override is forged by the map" 1 "$override"
    else
        assert_eq "owner" alice "$owner"
        assert_eq "parked" 1 "$parked"
        assert_eq "override" 0 "$override"
        out=$(bash "$plugin_root/scripts/dossier-check.sh" "$dir" 2>&1 || true)
        assert_eq "dossier-check adds no FAIL or drift" "" "$out"
    fi
}

check_dir "unindented hostile map changes the readers (the comparison)" "$scratch/raw" 1
check_dir "four-space indented hostile map is inert" "$scratch/indent" 0

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
