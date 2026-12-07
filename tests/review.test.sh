#!/usr/bin/env bash
# Exercises scripts/review.sh settings and status against scratch git repos, each with its own
# .codeo/config.json, and the path_without helper that keeps a real agy off the test PATH. Calls no
# real agy and makes no network call.
#
#   review.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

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

# run_settings <repo>: sets out (both streams) and rc.
run_settings() {
    rc=0
    out=$(cd "$1" && bash "$script" settings 2>&1) || rc=$?
}

settings_defaults() {
    local repo
    repo=$(new_repo)
    run_settings "$repo"
    assert_eq exit 0 "$rc"
    assert_eq lines $'command=agy\nmodel=\neffort=\ntimeout=600\nrepoContext=false' "$out"
}

settings_reads_the_keys() {
    local repo
    repo=$(new_repo '{"agy":{"command":"/opt/agy","model":"gemini-4-neon-high","effort":"high","timeout":90,"repoContext":true}}')
    run_settings "$repo"
    assert_eq exit 0 "$rc"
    assert_eq lines $'command=/opt/agy\nmodel=gemini-4-neon-high\neffort=high\ntimeout=90\nrepoContext=true' "$out"
}

settings_rejects_a_zero_timeout() {
    local repo
    repo=$(new_repo '{"agy":{"timeout":0}}')
    run_settings "$repo"
    assert_eq exit 2 "$rc"
    assert_eq message "codeo: review.agy.timeout must be a positive integer" "$out"
}

settings_rejects_a_string_repoContext() {
    local repo
    repo=$(new_repo '{"agy":{"repoContext":"yes"}}')
    run_settings "$repo"
    assert_eq exit 2 "$rc"
    assert_eq message "codeo: review.agy.repoContext must be true or false" "$out"
}

# run_status <repo>: sets out (stdout) and rc.
run_status() {
    rc=0
    out=$(cd "$1" && bash "$script" status 2>&1) || rc=$?
}

stub="$plugin_root/tests/fixtures/agy/stub-agy.sh"

status_reports_not_installed() {
    local repo
    repo=$(new_repo "{\"agy\":{\"command\":\"$scratch/no-such-agy\"}}")
    run_status "$repo"
    assert_eq exit 0 "$rc"
    assert_eq lines $'installed=no\nsign-in=unknown\nmodel=default\nclaude-model=no' "$out"
}

status_installed_with_the_stub() {
    local repo log="$scratch/status.log"
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\",\"model\":\"gemini-4-neon-high\"}}")
    : > "$log"
    AGY_STUB_MODE=ok AGY_STUB_LOG=$log run_status "$repo"
    assert_eq exit 0 "$rc"
    assert_eq lines $'installed=yes\nsign-in=yes\nmodel=gemini-4-neon-high\nclaude-model=no' "$out"
    assert_eq probe usage "$(grep -x usage "$log" | head -n1)"
    AGY_STUB_MODE=not-signed-in AGY_STUB_LOG=$log run_status "$repo"
    assert_eq exit 0 "$rc"
    assert_eq signed-out $'installed=yes\nsign-in=no\nmodel=gemini-4-neon-high\nclaude-model=no' "$out"
}

status_flags_a_claude_model() {
    local repo
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\",\"model\":\"claude-opus-5-5\"}}")
    AGY_STUB_MODE=ok AGY_STUB_LOG=/dev/null run_status "$repo"
    assert_eq claude "claude-model=yes" "$(grep '^claude-model=' <<< "$out")"
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\",\"model\":\"gemini-4-neon\"}}")
    AGY_STUB_MODE=ok AGY_STUB_LOG=/dev/null run_status "$repo"
    assert_eq gemini "claude-model=no" "$(grep '^claude-model=' <<< "$out")"
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\",\"model\":\"\"}}")
    AGY_STUB_MODE=ok AGY_STUB_LOG=/dev/null run_status "$repo"
    assert_eq empty "claude-model=no" "$(grep '^claude-model=' <<< "$out")"
    assert_eq empty-model "model=default" "$(grep '^model=' <<< "$out")"
}

status_never_exits_non_zero() {
    local repo
    repo=$(new_repo "{\"agy\":{\"command\":\"$stub\"}}")
    AGY_STUB_MODE=error AGY_STUB_EXIT_ALL=1 AGY_STUB_LOG=/dev/null run_status "$repo"
    assert_eq exit 0 "$rc"
    assert_eq lines $'installed=yes\nsign-in=no\nmodel=default\nclaude-model=no' "$out"
}

usage_error_exits_2() {
    local repo
    repo=$(new_repo)
    rc=0
    out=$(cd "$repo" && bash "$script" bogus 2>&1) || rc=$?
    assert_eq exit 2 "$rc"
    assert_eq usage "usage: review.sh settings | status | run <point> <file>..." "$out"
}

path_without_hides_a_stub_named_agy() {
    local bin="$scratch/stubbin" found hidden
    mkdir -p "$bin"
    printf '#!/bin/sh\nexit 0\n' > "$bin/agy"
    chmod +x "$bin/agy"
    found=$(PATH="$bin:$PATH" command -v agy || true)
    assert_eq stub "$bin/agy" "$found"
    mkdir -p "$scratch/emptybin"
    hidden=$(PATH="$scratch/emptybin:$(PATH="$bin:$PATH" path_without "$scratch/mirror" agy)" command -v agy || true)
    assert_eq hidden "" "$hidden"
}

no_agy_on_the_test_path() {
    assert_eq agy "" "$(command -v agy || true)"
}

for c in settings_defaults settings_reads_the_keys settings_rejects_a_zero_timeout settings_rejects_a_string_repoContext usage_error_exits_2 status_reports_not_installed status_installed_with_the_stub status_flags_a_claude_model status_never_exits_non_zero path_without_hides_a_stub_named_agy no_agy_on_the_test_path; do
    case_desc=$c
    "$c"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
