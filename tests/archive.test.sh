#!/usr/bin/env bash
# Exercises archive.sh against real scratch git repos; HOME is a scratch directory and nothing
# touches the network or real git config.
#
#   archive.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

export GIT_AUTHOR_NAME="Archive Test" GIT_AUTHOR_EMAIL="archive-test@example.com"
export GIT_COMMITTER_NAME="Archive Test" GIT_COMMITTER_EMAIL="archive-test@example.com"

scratch_root=$(mktemp -d)
cleanup() { rm -rf "$scratch_root"; }
trap cleanup EXIT
export HOME="$scratch_root/home"
mkdir -p "$HOME"

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}
assert_contains() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack != *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: want substring [$needle] in [$haystack]"
        failures=$((failures + 1))
    fi
}

# A scratch repo with one commit and a config; sets $repo.
setup() {
    repo=$(mktemp -d "$scratch_root/repo.XXXXXX")
    git -C "$repo" -c init.defaultBranch=main init -q
    mkdir -p "$repo/.codeo"
    printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}\n' > "$repo/.codeo/config.json"
    git -C "$repo" add .
    git -C "$repo" commit -q -m init
}
# dossier <dir> <text>: a tracked dossier with init.md holding <text>.
dossier() {
    mkdir -p "$repo/$1"
    printf '%s\n' "$2" > "$repo/$1/init.md"
    git -C "$repo" add "$1"
    git -C "$repo" commit -q -m "add $1"
}
run_archive() {
    status=0
    out=$(cd "$repo" && bash "$plugin_root/scripts/archive.sh" "$@" 2>"$scratch_root/stderr") || status=$?
    err=$(cat "$scratch_root/stderr")
}

setup
case_desc="archive_moves_a_live_dossier_to_done"
dossier .codeo/done/1 old
dossier .codeo/5 live
run_archive 5
assert_eq "exit" 0 "$status"
assert_eq "stdout" "archive: moved .codeo/5 to .codeo/done/5" "$out"
assert_eq "content" live "$(cat "$repo/.codeo/done/5/init.md")"
assert_eq "decoy untouched" old "$(cat "$repo/.codeo/done/1/init.md")"
[[ -e $repo/.codeo/5 ]] && live=yes || live=no
assert_eq "live gone" no "$live"
assert_contains "rename staged" "R  .codeo/5/init.md -> .codeo/done/5/init.md" "$(git -C "$repo" status --porcelain)"

setup
case_desc="archive_creates_done_the_first_time"
dossier .codeo/5 live
[[ -e $repo/.codeo/done ]] && had=yes || had=no
assert_eq "no done before" no "$had"
run_archive 5
assert_eq "exit" 0 "$status"
assert_eq "content" live "$(cat "$repo/.codeo/done/5/init.md")"

setup
case_desc="archive_refuses_when_done_n_exists"
dossier .codeo/5 live
dossier .codeo/done/5 old
run_archive 5
assert_eq "exit" 1 "$status"
assert_eq "stderr" "archive: .codeo/done/5 already exists; nothing moved" "$err"
assert_eq "stdout" "" "$out"
[[ -e $repo/.codeo/done/5/5 ]] && nested=yes || nested=no
assert_eq "no nesting" no "$nested"
assert_eq "live untouched" live "$(cat "$repo/.codeo/5/init.md")"
assert_eq "done untouched" old "$(cat "$repo/.codeo/done/5/init.md")"
assert_eq "tree clean" "" "$(git -C "$repo" status --porcelain)"

setup
case_desc="archive_refuses_without_a_live_dossier"
run_archive 5
assert_eq "exit" 1 "$status"
assert_eq "stderr" "archive: .codeo/5 does not exist; nothing moved" "$err"
[[ -e $repo/.codeo/done ]] && made=yes || made=no
assert_eq "done not created" no "$made"

setup
case_desc="undo_moves_it_back"
dossier .codeo/done/5 old
run_archive --undo 5
assert_eq "exit" 0 "$status"
assert_eq "stdout" "archive: moved .codeo/done/5 to .codeo/5" "$out"
assert_eq "content" old "$(cat "$repo/.codeo/5/init.md")"
[[ -e $repo/.codeo/done/5 ]] && still=yes || still=no
assert_eq "done gone" no "$still"

setup
case_desc="undo_refuses_when_a_live_dossier_exists"
dossier .codeo/5 live
dossier .codeo/done/5 old
run_archive --undo 5
assert_eq "exit" 1 "$status"
assert_eq "stderr" "archive: .codeo/5 already exists; nothing moved" "$err"
[[ -e $repo/.codeo/5/5 ]] && nested=yes || nested=no
assert_eq "no nesting" no "$nested"
assert_eq "live untouched" live "$(cat "$repo/.codeo/5/init.md")"
assert_eq "done untouched" old "$(cat "$repo/.codeo/done/5/init.md")"

setup
case_desc="archive_refuses_when_done_n_is_an_empty_directory"
dossier .codeo/5 live
mkdir -p "$repo/.codeo/done/5"
run_archive 5
assert_eq "exit" 1 "$status"
assert_eq "stderr" "archive: .codeo/done/5 already exists; nothing moved" "$err"
assert_eq "live untouched" live "$(cat "$repo/.codeo/5/init.md")"
assert_eq "done still empty" "" "$(ls -A "$repo/.codeo/done/5")"

setup
case_desc="archive_refuses_when_done_n_is_a_file"
dossier .codeo/5 live
mkdir -p "$repo/.codeo/done"
echo stray > "$repo/.codeo/done/5"
run_archive 5
assert_eq "exit" 1 "$status"
assert_eq "stderr" "archive: .codeo/done/5 already exists; nothing moved" "$err"
assert_eq "live untouched" live "$(cat "$repo/.codeo/5/init.md")"
assert_eq "file untouched" stray "$(cat "$repo/.codeo/done/5")"

setup
case_desc="archive_runs_from_a_subdirectory"
dossier .codeo/5 live
mkdir -p "$repo/sub/dir"
status=0
out=$(cd "$repo/sub/dir" && bash "$plugin_root/scripts/archive.sh" 5 2>"$scratch_root/stderr") || status=$?
assert_eq "exit" 0 "$status"
assert_eq "stdout" "archive: moved .codeo/5 to .codeo/done/5" "$out"
assert_eq "content" live "$(cat "$repo/.codeo/done/5/init.md")"

setup
case_desc="archive_refuses_an_untracked_source"
mkdir -p "$repo/.codeo/5"
echo live > "$repo/.codeo/5/init.md"
run_archive 5
assert_eq "exit" 1 "$status"
assert_eq "stderr" "archive: .codeo/5 is not tracked; nothing moved" "$err"
[[ -e $repo/.codeo/done ]] && made=yes || made=no
assert_eq "done not created" no "$made"
assert_eq "live untouched" live "$(cat "$repo/.codeo/5/init.md")"

setup
case_desc="undo_refuses_when_done_n_is_missing"
run_archive --undo 5
assert_eq "exit" 1 "$status"
assert_eq "stderr" "archive: .codeo/done/5 does not exist; nothing moved" "$err"

setup
case_desc="a_non_number_is_a_usage_error"
dossier .codeo/5 live
for bad in abc 0 05 -1 ""; do
    run_archive "$bad"
    assert_eq "exit [$bad]" 1 "$status"
    assert_eq "stderr [$bad]" "archive: usage: archive.sh [--undo] <issue>" "$err"
done
run_archive
assert_eq "exit no args" 1 "$status"
run_archive --undo
assert_eq "exit undo no n" 1 "$status"
assert_eq "live untouched" live "$(cat "$repo/.codeo/5/init.md")"

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
