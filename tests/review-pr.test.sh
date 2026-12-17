#!/usr/bin/env bash
# Exercises the pr review point of scripts/review.sh against scratch git repos and the stub agy. Calls
# no real agy and makes no network call.
#
#   review-pr.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
# The machine's git configuration (a signing key, a template directory) must not change a result.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
export HOME="$scratch/home"
# Keep any diagnostic log out of the machine's own TMPDIR.
export TMPDIR="$scratch/tmp"
mkdir -p "$HOME" "$TMPDIR"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
# Nothing inherited from the engineer's shell may leak in.
unset CODEO_REVIEW_PR_DIFF_MAX CODEO_HOME CLAUDE_CONFIG_DIR

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/review.sh"
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"

# A real agy may sit on this machine's PATH; no case may reach it.
PATH="$(path_without "$scratch/realpath" agy)"
export PATH

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}

# new_repo [<review-json>]: a scratch repo whose config holds the required keys plus the review key.
new_repo() {
    local dir
    dir=$(mktemp -d -p "$scratch")
    git -C "$dir" -c init.defaultBranch=main init -q
    mkdir "$dir/.codeo"
    jq -n --argjson review "${1:-null}" \
        '{schema: 1, repo: {owner: "o", name: "n"}, baseBranch: "main"} + (if $review == null then {} else {review: $review} end)' \
        > "$dir/.codeo/config.json"
    echo "$dir"
}

pr_prompt_states_the_four_lenses() {
    local word prompt="$plugin_root/lib/review/prompt-pr.txt"
    for word in stale macOS portab checksum credential CODEO_HOME fixture; do
        if grep -q -e "$word" "$prompt" 2>/dev/null; then
            assert_eq "lens $word" present present
        else
            assert_eq "lens $word" present missing
        fi
    done
}

for c in pr_prompt_states_the_four_lenses; do
    case_desc=$c
    "$c"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
