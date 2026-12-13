#!/usr/bin/env bash
# Exercises scripts/triage-scan.sh on a scratch bare origin plus clone: list, scanned and rows, the local ledger union,
# a missing intake branch, bad arguments and an unreachable origin. Touches no real git config and makes no network call.
#
#   triage-scan.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
# shellcheck disable=SC2016  # the ledger rows hold literal backticks
set -euo pipefail

plugin_src=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script=$plugin_src/scripts/triage-scan.sh

export GIT_AUTHOR_NAME="Triage Scan Test" GIT_AUTHOR_EMAIL="triage-scan-test@example.com"
export GIT_COMMITTER_NAME="Triage Scan Test" GIT_COMMITTER_EMAIL="triage-scan-test@example.com"

scratch_root=$(mktemp -d)
trap 'rm -rf "$scratch_root"' EXIT
export HOME="$scratch_root/home"
mkdir -p "$HOME"

failures=0
case_desc=
assert_eq() {
    if [[ $2 != "$3" ]]; then
        echo "FAIL: $case_desc — $1: want [$2] got [$3]"
        failures=$((failures + 1))
    fi
}

ledger_head='| Fingerprint | Item | Decision | Date |
|---|---|---|---|'
ledger_rel=.codeo/intake/triage/ledger.md

# A scratch origin whose main holds .codeo/done/3, 5, 9 and done/notes; a clone of it. With "intake", origin also has
# codeo/intake with a ledger holding scan:3 and an unrelated qc:3:N1 row.
setup_repo() {
    local origin work n
    origin=$(mktemp -d "$scratch_root/origin.XXXXXX")
    git init -q --bare -b main "$origin"
    work=$(mktemp -d "$scratch_root/work.XXXXXX")
    git clone -q "$origin" "$work" 2>/dev/null
    git -C "$work" checkout -q -b main
    echo x > "$work/README.md"
    for n in 3 5 9 notes; do
        mkdir -p "$work/.codeo/done/$n"
        echo d > "$work/.codeo/done/$n/close.md"
    done
    git -C "$work" add -A
    git -C "$work" commit -q -m init
    git -C "$work" push -q origin main
    printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}\n' > "$work/.codeo/config.json"
    if [[ ${1:-} == intake ]]; then
        git -C "$work" checkout -q -b codeo/intake
        mkdir -p "$work/${ledger_rel%/*}"
        printf '%s\n| `qc:3:N1` | something | file | 2026-01-14 |\n| `scan:3` | dossier read, nothing left to ask | scanned | 2026-01-14 |\n' "$ledger_head" > "$work/$ledger_rel"
        git -C "$work" add -f "$ledger_rel"
        git -C "$work" commit -q -m ledger
        git -C "$work" push -q origin codeo/intake
        git -C "$work" checkout -q main
        rm -rf "$work/.codeo/intake"
    fi
    REPO_WORK=$work
}

run() { (cd "$REPO_WORK" && bash "$script" "$@" 2>&1) || true; }

case_desc="list prints done dossiers without a scan row"
setup_repo intake
assert_eq "list" $'5\n9' "$(run list)"

case_desc="scanned prints scan rows only"
assert_eq "scanned" "3" "$(run scanned)"

case_desc="a local ledger row joins the intake tip"
mkdir -p "$REPO_WORK/${ledger_rel%/*}"
printf '%s\n| `scan:5` | dossier read, nothing left to ask | scanned | 2026-01-15 |\n' "$ledger_head" > "$REPO_WORK/$ledger_rel"
assert_eq "list" "9" "$(run list)"
assert_eq "scanned" $'3\n5' "$(run scanned)"

case_desc="no intake branch means nothing scanned"
setup_repo
assert_eq "list" $'3\n5\n9' "$(run list)"
assert_eq "scanned" "" "$(run scanned)"

case_desc="rows prints one ledger row per number"
out=$(cd "$REPO_WORK" && CODEO_TODAY=2026-01-02 bash "$script" rows 5 9 2>&1)
assert_eq "rows" '| `scan:5` | dossier read, nothing left to ask | scanned | 2026-01-02 |
| `scan:9` | dossier read, nothing left to ask | scanned | 2026-01-02 |' "$out"

case_desc="rows without CODEO_TODAY uses today"
out=$(cd "$REPO_WORK" && env -u CODEO_TODAY bash "$script" rows 5 2>&1)
assert_eq "rows" "| \`scan:5\` | dossier read, nothing left to ask | scanned | $(date -u +%F) |" "$out"

case_desc="numbers across a digit boundary are compared and ordered numerically"
setup_repo intake
for n in 9 10 99 100; do
    mkdir -p "$REPO_WORK/.codeo/done/$n"
    echo d > "$REPO_WORK/.codeo/done/$n/close.md"
done
git -C "$REPO_WORK" add -A .codeo/done
git -C "$REPO_WORK" commit -q -m more
git -C "$REPO_WORK" push -q origin main
mkdir -p "$REPO_WORK/${ledger_rel%/*}"
printf '%s\n| `scan:99` | x | scanned | 2026-01-15 |\n| `scan:10` | x | scanned | 2026-01-15 |\n' "$ledger_head" > "$REPO_WORK/$ledger_rel"
rc=0
out=$(cd "$REPO_WORK" && bash "$script" list 2>"$scratch_root/err.txt") || rc=$?
assert_eq "exit" 0 "$rc"
assert_eq "list" $'5\n9\n100' "$out"
assert_eq "stderr" "" "$(cat "$scratch_root/err.txt")"
assert_eq "scanned" $'3\n10\n99' "$(run scanned)"

case_desc="a non-number is a usage error"
rc=0
out=$(cd "$REPO_WORK" && bash "$script" rows abc 2>&1) || rc=$?
assert_eq "exit" 1 "$rc"
[[ $out == triage-scan:* ]] || { echo "FAIL: $case_desc — message: $out"; failures=$((failures + 1)); }

case_desc="an unknown argument is a usage error"
rc=0
out=$(cd "$REPO_WORK" && bash "$script" bogus 2>&1) || rc=$?
assert_eq "exit" 1 "$rc"
[[ $out == triage-scan:* ]] || { echo "FAIL: $case_desc — message: $out"; failures=$((failures + 1)); }

case_desc="an unreachable origin is exit 1 and nothing on stdout"
git -C "$REPO_WORK" remote set-url origin "$scratch_root/does-not-exist"
rc=0
(cd "$REPO_WORK" && bash "$script" list >"$scratch_root/out.txt" 2>"$scratch_root/err.txt") || rc=$?
assert_eq "exit" 1 "$rc"
assert_eq "stdout" "" "$(cat "$scratch_root/out.txt")"
grep -q 'triage-scan: fetch failed' "$scratch_root/err.txt" || { echo "FAIL: $case_desc — stderr: $(cat "$scratch_root/err.txt")"; failures=$((failures + 1)); }

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
