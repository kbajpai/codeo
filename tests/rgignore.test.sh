#!/usr/bin/env bash
# Checks the repository's .rgignore: it is tracked, holds the two history directories, leaves
# tracking unchanged, and (only when ripgrep is installed) hides them from a search.
#
#   rgignore.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

scratch_root=$(mktemp -d)
cleanup() { rm -rf "$scratch_root"; }
trap cleanup EXIT

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}

case_desc=rgignore_is_tracked_and_holds_the_two_directories
tracked=0
git -C "$plugin_root" ls-files --error-unmatch .rgignore >/dev/null 2>&1 || tracked=$?
assert_eq "tracked" 0 "$tracked"
if [[ -f $plugin_root/.rgignore ]]; then
    patterns=$(grep -vE '^[[:space:]]*(#|$)' "$plugin_root/.rgignore" || true)
else
    patterns=
fi
assert_eq "patterns" ".codeo/done/
docs/plans/" "$patterns"

case_desc=tracking_is_unchanged
listed=$(git -C "$plugin_root" ls-files .codeo/done docs/plans)
if [[ -z $listed ]]; then
    echo "FAIL: $case_desc — git ls-files lists nothing under .codeo/done or docs/plans"
    failures=$((failures + 1))
fi

case_desc=ripgrep_skips_the_directories_but_not_a_named_file
if ! command -v rg >/dev/null 2>&1; then
    echo "skip: rg not installed"
elif [[ -f $plugin_root/.rgignore ]]; then
    work="$scratch_root/rg"
    mkdir -p "$work/.codeo/done/1" "$work/docs/plans" "$work/src"
    cp "$plugin_root/.rgignore" "$work/.rgignore"
    for f in .codeo/done/1/qc.md docs/plans/p.md src/a.md; do
        echo needle > "$work/$f"
    done
    # --no-require-git: the scratch directory is not a repository; --no-ignore-parent: ignore outer files.
    found=$(cd "$work" && rg --hidden --no-require-git --no-ignore-parent -l needle | sort)
    assert_eq "search lists only src/a.md" "src/a.md" "$found"
    named=$(cd "$work" && rg --no-require-git --no-ignore-parent -l needle .codeo/done/1/qc.md)
    assert_eq "a named file is still searched" ".codeo/done/1/qc.md" "$named"
fi

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
