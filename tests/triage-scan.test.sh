#!/usr/bin/env bash
# Exercises scripts/triage-scan.sh on a scratch bare origin plus clone: list, scanned, open and settle, the local ledger union,
# a missing intake branch, bad arguments and an unreachable origin. Touches no real git config and makes no network call.
#
#   triage-scan.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
# shellcheck disable=SC2016  # the ledger rows hold literal backticks
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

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

case_desc="a local ledger row joins the intake tip for list but not for scanned"
mkdir -p "$REPO_WORK/${ledger_rel%/*}"
printf '%s\n| `scan:5` | dossier read, nothing left to ask | scanned | 2026-01-15 |\n' "$ledger_head" > "$REPO_WORK/$ledger_rel"
assert_eq "list" "9" "$(run list)"
assert_eq "scanned" "3" "$(run scanned)"

case_desc="no intake branch means nothing scanned"
setup_repo
assert_eq "list" $'3\n5\n9' "$(run list)"
assert_eq "scanned" "" "$(run scanned)"

case_desc="settle prints one ledger row per number with no open item"
out=$(cd "$REPO_WORK" && CODEO_TODAY=2026-01-02 bash "$script" settle 5 9 2>&1)
assert_eq "settle" '| `scan:5` | every item decided | scanned | 2026-01-02 |
| `scan:9` | every item decided | scanned | 2026-01-02 |' "$out"

case_desc="settle without CODEO_TODAY uses today"
out=$(cd "$REPO_WORK" && env -u CODEO_TODAY bash "$script" settle 5 2>&1)
assert_eq "settle" "| \`scan:5\` | every item decided | scanned | $(date -u +%F) |" "$out"

# Replaces the intake tip's ledger with the given rows (after the header) and removes any local copy.
set_tip() {
    rm -rf "$REPO_WORK/.codeo/intake"
    git -C "$REPO_WORK" checkout -q codeo/intake
    mkdir -p "$REPO_WORK/${ledger_rel%/*}"
    printf '%s\n%s\n' "$ledger_head" "$1" > "$REPO_WORK/$ledger_rel"
    git -C "$REPO_WORK" add -f "$ledger_rel"
    git -C "$REPO_WORK" commit -q -m tip
    git -C "$REPO_WORK" push -q origin codeo/intake
    git -C "$REPO_WORK" checkout -q main
    rm -rf "$REPO_WORK/.codeo/intake"
}
set_local() {
    mkdir -p "$REPO_WORK/${ledger_rel%/*}"
    printf '%s\n%s\n' "$ledger_head" "$1" > "$REPO_WORK/$ledger_rel"
}
settle() { (cd "$REPO_WORK" && CODEO_TODAY=2026-01-02 bash "$script" settle "$@" 2>"$scratch_root/serr.txt") || true; }
row() { printf '| `scan:%s` | every item decided | scanned | 2026-01-02 |' "$1"; }

setup_repo intake
case_desc="settle withholds a number whose only row is deferred"
set_tip '| `qc:3:N1` | x | deferred | 2026-01-14 |'
rc=0
out=$(cd "$REPO_WORK" && bash "$script" settle 3 2>"$scratch_root/serr.txt") || rc=$?
assert_eq "exit" 0 "$rc"
assert_eq "stdout" "" "$out"
assert_eq "stderr" "triage-scan: #3 has an undecided item; not marked scanned" "$(cat "$scratch_root/serr.txt")"

case_desc="settle withholds fix named and implement fingerprints"
set_tip '| `qc:4:N1` | x | fix named — bash a.sh | 2026-01-14 |
| `implement:6:slug` | x | deferred | 2026-01-14 |'
out=$(settle 4 6 7)
assert_eq "stdout" "$(row 7)" "$out"
assert_eq "stderr" "triage-scan: #4 has an undecided item; not marked scanned
triage-scan: #6 has an undecided item; not marked scanned" "$(cat "$scratch_root/serr.txt")"

case_desc="settle prints the row when a firm row for the fingerprint exists (tip weak, local firm)"
set_tip '| `qc:3:N1` | x | deferred | 2026-01-14 |'
set_local '| `qc:3:N1` | x | file | 2026-01-15 |'
assert_eq "stdout" "$(row 3)" "$(settle 3)"

case_desc="settle prints the row when a firm row for the fingerprint exists (tip firm, local weak)"
set_tip '| `qc:3:N1` | x | file | 2026-01-14 |'
set_local '| `qc:3:N1` | x | deferred | 2026-01-15 |'
assert_eq "stdout" "$(row 3)" "$(settle 3)"
rm -rf "$REPO_WORK/.codeo/intake"

case_desc="settle on mixed numbers prints only settled ones in the order given"
set_tip '| `qc:5:N1` | x | deferred | 2026-01-14 |
| `qc:9:N2` | x | file | 2026-01-14 |'
assert_eq "stdout" "$(row 10)
$(row 9)" "$(settle 10 5 9)"

case_desc="a pipe in a cell cannot flip a decision; decisions are case-insensitive"
set_tip '| `qc:7:N1` | uses a | b pipe | deferred | 2026-01-14 |
| `qc:8:N1` | x | Deferred | 2026-01-14 |
| `qc:12:N1` | x | Fix named — #5 drafted | 2026-01-14 |
| `qc:14:N1` | uses a | b pipe | filed #9 | 2026-01-14 |'
assert_eq "open" $'7\n8\n12' "$(run open)"
assert_eq "settle" "$(row 14)" "$(settle 7 8 12 14)"
assert_eq "stderr" "triage-scan: #7 has an undecided item; not marked scanned
triage-scan: #8 has an undecided item; not marked scanned
triage-scan: #12 has an undecided item; not marked scanned" "$(cat "$scratch_root/serr.txt")"

case_desc="a pipe inside a Decision cannot make a deferred row look firm"
set_tip '| `qc:20:N1` | x | deferred — until a|b | 2026-01-14 |'
assert_eq "open" "20" "$(run open)"
assert_eq "settle" "" "$(settle 20)"

case_desc="a pipe in the Item and a firm Decision stays firm"
set_tip '| `qc:21:N1` | uses a | b pipe | filed #9 | 2026-01-14 |'
assert_eq "open" "" "$(run open)"
assert_eq "settle" "$(row 21)" "$(settle 21)"

case_desc="an Item fragment that begins deferred holds the dossier back (the documented limit)"
set_tip '| `qc:22:N1` | a | deferred b | filed #9 | 2026-01-14 |'
assert_eq "open" "22" "$(run open)"

case_desc="no statement pipes into a quiet grep"
assert_eq "hits" "" "$(awk -v only=hard -f "$plugin_src/tests/fixtures/pipefail-safe/hits.awk" "$script")"

case_desc="open prints open numbers ascending across a digit boundary and ignores a local-only weak row"
set_tip '| `qc:100:N1` | x | deferred | 2026-01-14 |
| `implement:9:a` | x | fix named — c | 2026-01-14 |
| `qc:10:N1` | x | deferred | 2026-01-14 |
| `qc:10:N1` | x | file | 2026-01-15 |
| `qc:11:N1` | x | deferred | 2026-01-14 |
| `review:13:1` | x | deferred | 2026-01-14 |'
set_local '| `qc:50:N1` | x | deferred | 2026-01-14 |'
assert_eq "open" $'9\n11\n100' "$(run open)"

case_desc="scanned ignores a local-only scan row while list hides that dossier"
set_tip '| `scan:3` | x | scanned | 2026-01-14 |'
set_local '| `scan:5` | x | scanned | 2026-01-14 |'
assert_eq "scanned" "3" "$(run scanned)"
assert_eq "list" "9" "$(run list)"

case_desc="list also prints a scanned dossier with an open fingerprint"
setup_repo intake
for n in 10 100; do
    mkdir -p "$REPO_WORK/.codeo/done/$n"
    echo d > "$REPO_WORK/.codeo/done/$n/close.md"
done
git -C "$REPO_WORK" add -A .codeo/done
git -C "$REPO_WORK" commit -q -m more
git -C "$REPO_WORK" push -q origin main
set_tip '| `scan:3` | x | scanned | 2026-01-14 |
| `scan:9` | x | scanned | 2026-01-14 |
| `scan:10` | x | scanned | 2026-01-14 |
| `scan:100` | x | scanned | 2026-01-14 |
| `qc:9:N1` | x | deferred | 2026-01-14 |
| `qc:10:N1` | x | deferred | 2026-01-14 |
| `implement:100:s` | x | fix named — c | 2026-01-14 |
| `qc:77:N1` | x | deferred | 2026-01-14 |'
assert_eq "list" $'5\n9\n10\n100' "$(run list)"
assert_eq "open" $'9\n10\n77\n100' "$(run open)"

case_desc="list drops it once a firm row exists (local, then tip)"
set_local '| `qc:9:N1` | x | file | 2026-01-15 |'
assert_eq "list" $'5\n10\n100' "$(run list)"
set_tip '| `scan:3` | x | scanned | 2026-01-14 |
| `scan:5` | x | scanned | 2026-01-14 |
| `scan:9` | x | scanned | 2026-01-14 |
| `scan:10` | x | scanned | 2026-01-14 |
| `scan:100` | x | scanned | 2026-01-14 |
| `qc:9:N1` | x | deferred | 2026-01-14 |
| `qc:9:N1` | x | file | 2026-01-15 |'
rm -rf "$REPO_WORK/.codeo/intake"
assert_eq "list" "" "$(run list)"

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
assert_eq "scanned" "3" "$(run scanned)"

case_desc="a non-number is a usage error"
rc=0
out=$(cd "$REPO_WORK" && bash "$script" settle abc 2>&1) || rc=$?
assert_eq "exit" 1 "$rc"
[[ $out == triage-scan:* ]] || { echo "FAIL: $case_desc — message: $out"; failures=$((failures + 1)); }

case_desc="rows is a usage error"
rc=0
out=$(cd "$REPO_WORK" && bash "$script" rows 5 2>&1) || rc=$?
assert_eq "exit" 1 "$rc"
[[ $out == *usage:* ]] || { echo "FAIL: $case_desc — message: $out"; failures=$((failures + 1)); }

case_desc="an unknown argument is a usage error"
rc=0
out=$(cd "$REPO_WORK" && bash "$script" bogus 2>&1) || rc=$?
assert_eq "exit" 1 "$rc"
[[ $out == triage-scan:* ]] || { echo "FAIL: $case_desc — message: $out"; failures=$((failures + 1)); }

case_desc="a compact 3-column (n == 5) ledger row is read as weak or firm"
setup_repo intake
set_tip '| `qc:3:N1` | deferred | 2026-01-14 |'
assert_eq "open-n5-weak" "3" "$(run open)"
assert_eq "settle-n5-weak" "" "$(settle 3)"
assert_eq "settle-n5-err" "triage-scan: #3 has an undecided item; not marked scanned" "$(cat "$scratch_root/serr.txt")"
set_tip '| `qc:3:N1` | deferred | 2026-01-14 |
| `qc:3:N1` | file | 2026-01-15 |'
assert_eq "open-n5-firm" "" "$(run open)"
assert_eq "settle-n5-firm" "$(row 3)" "$(settle 3)"

case_desc="row escapes pipes and newlines in cells and rejects malformed fingerprints or dates"
out=$(cd "$REPO_WORK" && CODEO_TODAY=2026-01-02 bash "$script" row 'qc:15:N1' $'uses a | b\nand line 2' $'filed #9 | note\nline2' 2>"$scratch_root/rerr.txt")
assert_eq "row escaped" '| `qc:15:N1` | uses a \| b and line 2 | filed #9 \| note line2 | 2026-01-02 |' "$out"
set_tip "$out"
assert_eq "escaped pipe row parsed as firm" "" "$(run open)"
rc=0
(cd "$REPO_WORK" && bash "$script" row 'qc:15|bad' 'item' 'file' 2026-01-02 >/dev/null 2>"$scratch_root/rerr.txt") || rc=$?
assert_eq "pipe in fp rejected" 1 "$rc"
rc=0
(cd "$REPO_WORK" && CODEO_TODAY='2026-01-02 | evil' bash "$script" settle 5 >/dev/null 2>"$scratch_root/rerr.txt") || rc=$?
assert_eq "pipe in CODEO_TODAY rejected by settle" 1 "$rc"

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
