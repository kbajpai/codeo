#!/usr/bin/env bash
# Exercises scripts/prune.sh on a scratch bare origin plus clone: the newest prune.keep kept by close.md commit time (not
# by number), the scan-row, removal-record and link holds, plan discovery, prune.keep validation, --apply (refused on the
# base branch, stages only deletions, never commits, all-or-nothing) and that a prune-only diff passes qc-verdict.sh.
# Touches no real git config and makes no network call.
#
#   prune.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_src=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script=$plugin_src/scripts/prune.sh

export GIT_AUTHOR_NAME="Prune Test" GIT_AUTHOR_EMAIL="prune-test@example.com"
export GIT_COMMITTER_NAME="Prune Test" GIT_COMMITTER_EMAIL="prune-test@example.com"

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

tab=$'\t'
ledger_head='| Fingerprint | Item | Decision | Date |
|---|---|---|---|'
ledger_rel=.codeo/intake/triage/ledger.md
removed_rel=.codeo/intake/cleanup/removed

# setup_repo <keep json value> <spec>…   spec is N:date:plan, plan being
#   y  docs/plans/<date>-feature-N.md, named by the dossier's plan.md Outcome
#   f  docs/plans/<date>-feature-N.md exists but the Outcome does not name it (never guessed from the file name)
#   o  docs/plans/odd-name.md, named by the Outcome alongside a plan that does not exist
#   m  two plans, docs/plans/<date>-feature-N.md and docs/plans/<date>-feature-N-round2.md, both named by the Outcome
#   s  docs/plans/shared.md (created if absent), named by the Outcome, so several issues can name the same plan
#   n  no plan
# A scratch origin whose main archives each issue in its own commit dated <date>, then a codeo/intake branch whose
# triage ledger holds a scan row and whose cleanup/removed holds a record for every issue except those in SKIP_SCAN and
# SKIP_REC (space separated); EXTRA_ROWS (printf format text, may hold several lines) is appended to that ledger. A clone of it in REPO_WORK, on main.
setup_repo() {
    local keep=$1 origin work spec n rest date plan
    shift
    origin=$(mktemp -d "$scratch_root/origin.XXXXXX")
    git init -q --bare -b main "$origin"
    work=$(mktemp -d "$scratch_root/work.XXXXXX")
    git clone -q "$origin" "$work" 2>/dev/null
    git -C "$work" checkout -q -b main
    echo x > "$work/README.md"
    git -C "$work" add -A
    git -C "$work" commit -q -m init
    local nums=
    for spec in "$@"; do
        n=${spec%%:*}
        rest=${spec#*:}
        date=${rest%%:*}
        plan=${rest#*:}
        nums="$nums $n"
        mkdir -p "$work/.codeo/done/$n" "$work/docs/plans"
        printf 'Closed.\n' > "$work/.codeo/done/$n/close.md"
        printf '# Plan\n\n## Outcome\n\n' > "$work/.codeo/done/$n/plan.md"
        case $plan in
            y)
                printf 'plan %s\n' "$n" > "$work/docs/plans/$date-feature-$n.md"
                printf 'Plan: docs/plans/%s-feature-%s.md\n' "$date" "$n" >> "$work/.codeo/done/$n/plan.md"
                ;;
            f) printf 'plan %s\n' "$n" > "$work/docs/plans/$date-feature-$n.md" ;;
            o)
                printf 'plan %s\n' "$n" > "$work/docs/plans/odd-name.md"
                printf 'Plan: docs/plans/gone.md and docs/plans/odd-name.md\n' >> "$work/.codeo/done/$n/plan.md"
                ;;
            m)
                printf 'plan %s\n' "$n" > "$work/docs/plans/$date-feature-$n.md"
                printf 'round2 %s\n' "$n" > "$work/docs/plans/$date-feature-$n-round2.md"
                printf 'Plans: docs/plans/%s-feature-%s.md and docs/plans/%s-feature-%s-round2.md\n' "$date" "$n" "$date" "$n" >> "$work/.codeo/done/$n/plan.md"
                ;;
            s)
                [[ -e $work/docs/plans/shared.md ]] || printf 'shared\n' > "$work/docs/plans/shared.md"
                printf 'Plan: docs/plans/shared.md\n' >> "$work/.codeo/done/$n/plan.md"
                ;;
        esac
        git -C "$work" add -A
        GIT_COMMITTER_DATE="${date}T12:00:00Z" GIT_AUTHOR_DATE="${date}T12:00:00Z" git -C "$work" commit -q -m "archive $n"
    done
    mkdir -p "$work/.codeo/done/notes"
    echo n > "$work/.codeo/done/notes/close.md"
    git -C "$work" add -A
    git -C "$work" commit -q -m notes
    git -C "$work" push -q origin main
    printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main","prune":{"keep":%s}}\n' "$keep" > "$work/.codeo/config.json"

    git -C "$work" checkout -q -b codeo/intake
    mkdir -p "$work/${ledger_rel%/*}" "$work/$removed_rel"
    printf '%s\n' "$ledger_head" > "$work/$ledger_rel"
    for n in $nums; do
        if [[ " ${SKIP_SCAN:-} " != *" $n "* ]]; then
            # shellcheck disable=SC2016
            printf '| `scan:%s` | every item decided | scanned | 2026-01-14 |\n' "$n" >> "$work/$ledger_rel"
        fi
        if [[ " ${SKIP_REC:-} " != *" $n "* ]]; then
            printf 'issue:    #%s\nrecorded: 2026-01-15\n' "$n" > "$work/$removed_rel/$n.md"
        fi
    done
    if [[ -n ${EXTRA_ROWS:-} ]]; then
        # shellcheck disable=SC2059
        printf "$EXTRA_ROWS" >> "$work/$ledger_rel"
    fi
    git -C "$work" add -f .codeo/intake
    git -C "$work" commit -q -m intake
    git -C "$work" push -q origin codeo/intake
    git -C "$work" checkout -q main
    rm -rf "$work/.codeo/intake"
    REPO_WORK=$work
}

# push_main <path> <content>: commit one more file on main and push it.
push_main() {
    mkdir -p "$REPO_WORK/${1%/*}"
    printf '%s\n' "$2" > "$REPO_WORK/$1"
    git -C "$REPO_WORK" add -f "$1"
    git -C "$REPO_WORK" commit -q -m "add $1"
    git -C "$REPO_WORK" push -q origin main
}

run() { (cd "$REPO_WORK" && bash "$script" "$@" 2>"$scratch_root/err.txt") || true; }
run_rc() {
    rc=0
    out=$(cd "$REPO_WORK" && bash "$script" "$@" 2>"$scratch_root/err.txt") || rc=$?
    err=$(cat "$scratch_root/err.txt")
}

# Issue 1 has the lowest number and the newest date; 3 and 2 share a date (the higher number is the newer); 6 has no plan.
# Newest first: 1 5 4 3 2 6.
base_specs=(1:2026-03-01:y 2:2026-01-05:o 3:2026-01-05:y 4:2026-02-10:y 5:2026-02-20:y 6:2026-01-01:n)

case_desc="the newest keep by close.md date are kept; the rest prune, newest first, with their plans"
setup_repo 2 "${base_specs[@]}"
run_rc
assert_eq "exit" 0 "$rc"
assert_eq "lines" "4${tab}prune${tab}docs/plans/2026-02-10-feature-4.md
3${tab}prune${tab}docs/plans/2026-01-05-feature-3.md
2${tab}prune${tab}docs/plans/odd-name.md
6${tab}prune${tab}-" "$out"
assert_eq "stderr" "prune: 2 newest kept, 4 to prune, 0 held back" "$err"

case_desc="a non-numeric done/notes is ignored and keep beyond the count prunes nothing"
setup_repo 25 "${base_specs[@]}"
run_rc
assert_eq "exit" 0 "$rc"
assert_eq "stdout" "" "$out"
assert_eq "stderr" "prune: 6 newest kept, 0 to prune, 0 held back" "$err"

case_desc="keep 0 prunes every eligible issue"
setup_repo 0 "${base_specs[@]}"
run_rc
assert_eq "order" $'1\n5\n4\n3\n2\n6' "$(cut -f1 <<<"$out")"
assert_eq "stderr" "prune: 0 newest kept, 6 to prune, 0 held back" "$err"

case_desc="an issue with no scan row is held back"
SKIP_SCAN="3" setup_repo 2 "${base_specs[@]}"
run_rc
assert_eq "line" "3${tab}keep${tab}no scan row (run /codeo:triage)" "$(grep '^3' <<<"$out")"
assert_eq "stderr" "prune: 2 newest kept, 3 to prune, 1 held back" "$err"

case_desc="an issue with no removal record is held back"
SKIP_REC="4" setup_repo 2 "${base_specs[@]}"
run_rc
assert_eq "line" "4${tab}keep${tab}no removal record (run /codeo:cleanup, or cleanup.sh record 4 then intake.sh commit cleanup)" "$(grep '^4' <<<"$out")"

case_desc="no scan row is reported before no removal record"
SKIP_SCAN="4" SKIP_REC="4" setup_repo 2 "${base_specs[@]}"
run_rc
assert_eq "line" "4${tab}keep${tab}no scan row (run /codeo:triage)" "$(grep '^4' <<<"$out")"

case_desc="a tracked page linking the dossier holds it back"
setup_repo 2 "${base_specs[@]}"
push_main docs/x.md 'See [the record](../.codeo/done/4/close.md).'
run_rc
assert_eq "line" "4${tab}keep${tab}linked from docs/x.md" "$(grep '^4' <<<"$out")"
assert_eq "others" $'3\n2\n6' "$(grep prune <<<"$out" | cut -f1)"

case_desc="a tracked page linking the plan holds the issue back"
setup_repo 2 "${base_specs[@]}"
push_main docs/y.md 'The design is in docs/plans/2026-01-05-feature-3.md.'
run_rc
assert_eq "line" "3${tab}keep${tab}linked from docs/y.md" "$(grep '^3' <<<"$out")"

case_desc="links from the plans directory, .codeo and fixtures do not hold an issue back"
setup_repo 2 "${base_specs[@]}"
push_main docs/plans/other.md 'see .codeo/done/4/ and docs/plans/2026-01-05-feature-3.md'
push_main tests/fixtures/f.md 'see .codeo/done/2/'
push_main .codeo/notes.md 'see .codeo/done/6/'
run_rc
assert_eq "pruned" $'4\n3\n2\n6' "$(grep prune <<<"$out" | cut -f1)"

case_desc="a page linking the plan by a relative path holds the issue back"
setup_repo 2 "${base_specs[@]}"
push_main docs/design.md 'See [x](plans/2026-01-05-feature-3.md).'
run_rc
assert_eq "line" "3${tab}keep${tab}linked from docs/design.md" "$(grep '^3' <<<"$out")"

case_desc="a page linking the plan by its bare name holds the issue back"
setup_repo 2 "${base_specs[@]}"
push_main docs/bare.md 'See [x](2026-02-10-feature-4.md) too.'
run_rc
assert_eq "line" "4${tab}keep${tab}linked from docs/bare.md" "$(grep '^4' <<<"$out")"

case_desc="a longer file name that merely ends like the plan's is not a link"
setup_repo 2 "${base_specs[@]}"
push_main docs/decoy.md 'See x-2026-02-10-feature-4.md and [y](other/zz2026-02-10-feature-4.md).'
run_rc
assert_eq "line" "4${tab}prune${tab}docs/plans/2026-02-10-feature-4.md" "$(grep '^4' <<<"$out")"

case_desc="prune.keep 08 and 010 are decimal"
setup_repo '"08"' "${base_specs[@]}"
run_rc
assert_eq "exit" 0 "$rc"
assert_eq "stderr" "prune: 6 newest kept, 0 to prune, 0 held back" "$err"
setup_repo '"02"' "${base_specs[@]}"
run_rc
assert_eq "stderr" "prune: 2 newest kept, 4 to prune, 0 held back" "$err"
setup_repo '"010"' "${base_specs[@]}"
run_rc
assert_eq "stderr" "prune: 6 newest kept, 0 to prune, 0 held back" "$err"

case_desc="no codeo/intake branch on origin: a scan row kept only in the local ledger does not count, so every candidate is held back"
setup_repo 2 "${base_specs[@]}"
git -C "$REPO_WORK" push -q origin --delete codeo/intake
mkdir -p "$REPO_WORK/${ledger_rel%/*}"
printf '%s\n' "$ledger_head" > "$REPO_WORK/$ledger_rel"
for n in 2 3 4 6; do
    # shellcheck disable=SC2016
    printf '| `scan:%s` | every item decided | scanned | 2026-01-14 |\n' "$n" >> "$REPO_WORK/$ledger_rel"
done
run_rc
assert_eq "exit" 0 "$rc"
assert_eq "lines" "4${tab}keep${tab}no scan row (run /codeo:triage)
3${tab}keep${tab}no scan row (run /codeo:triage)
2${tab}keep${tab}no scan row (run /codeo:triage)
6${tab}keep${tab}no scan row (run /codeo:triage)" "$out"
assert_eq "stderr" "prune: 2 newest kept, 0 to prune, 4 held back" "$err"

case_desc="an issue with an open qc: row (a weak row, no firm row) is held back as undecided"
# shellcheck disable=SC2016
EXTRA_ROWS='| `qc:4:abc` | a finding | deferred | 2026-01-14 |\n' setup_repo 2 "${base_specs[@]}"
run_rc
assert_eq "line" "4${tab}keep${tab}undecided triage item (run /codeo:triage)" "$(grep '^4' <<<"$out")"
assert_eq "stderr" "prune: 2 newest kept, 3 to prune, 1 held back" "$err"

case_desc="an open implement: row holds the issue back too"
# shellcheck disable=SC2016
EXTRA_ROWS='| `implement:3:x` | a deviation | fix named | 2026-01-14 |\n' setup_repo 2 "${base_specs[@]}"
run_rc
assert_eq "line" "3${tab}keep${tab}undecided triage item (run /codeo:triage)" "$(grep '^3' <<<"$out")"

case_desc="a weak row followed by a firm row for the same fingerprint does not hold the issue back"
# shellcheck disable=SC2016
EXTRA_ROWS='| `qc:4:abc` | a finding | deferred | 2026-01-14 |\n| `qc:4:abc` | a finding | filed #9 | 2026-01-15 |\n' setup_repo 2 "${base_specs[@]}"
run_rc
assert_eq "line" "4${tab}prune${tab}docs/plans/2026-02-10-feature-4.md" "$(grep '^4' <<<"$out")"

case_desc="no scan row is reported before an undecided item, which is reported before no removal record"
# shellcheck disable=SC2016
SKIP_SCAN="4" SKIP_REC="3 4" EXTRA_ROWS='| `qc:4:abc` | a finding | deferred | 2026-01-14 |\n| `qc:3:abc` | a finding | deferred | 2026-01-14 |\n' setup_repo 2 "${base_specs[@]}"
run_rc
assert_eq "line 4" "4${tab}keep${tab}no scan row (run /codeo:triage)" "$(grep '^4' <<<"$out")"
assert_eq "line 3" "3${tab}keep${tab}undecided triage item (run /codeo:triage)" "$(grep '^3' <<<"$out")"

case_desc="a plans-directory file ending -N.md that the Outcome does not name is not guessed: plan -, file left in place"
setup_repo 1 1:2026-03-01:y 2:2026-01-05:y 3:2026-01-04:f
git -C "$REPO_WORK" checkout -q -b chore/prune
run_rc
assert_eq "lines" "2${tab}prune${tab}docs/plans/2026-01-05-feature-2.md
3${tab}prune${tab}-" "$out"
run_rc --apply
assert_eq "removed" $'removed #2\nremoved #3' "$out"
[[ -f $REPO_WORK/docs/plans/2026-01-04-feature-3.md ]] || { echo "FAIL: $case_desc — the guessed plan was removed"; failures=$((failures + 1)); }
assert_eq "removed plans" "D  docs/plans/2026-01-05-feature-2.md" "$(git -C "$REPO_WORK" status --porcelain --untracked-files=no | grep 'docs/plans')"

case_desc="a failing triage-scan.sh stops the run with nothing listed"
setup_repo 2 "${base_specs[@]}"
rm -rf "$scratch_root/stubplugin.d"
mkdir -p "$scratch_root/stubplugin.d"
cp -R "$plugin_src/scripts" "$plugin_src/lib" "$scratch_root/stubplugin.d/"
printf '#!/usr/bin/env bash\nexit 1\n' > "$scratch_root/stubplugin.d/scripts/triage-scan.sh"
rc=0
out=$(cd "$REPO_WORK" && bash "$scratch_root/stubplugin.d/scripts/prune.sh" 2>"$scratch_root/err.txt") || rc=$?
assert_eq "exit" 1 "$rc"
assert_eq "stdout" "" "$out"
assert_eq "stderr" "prune: could not read the triage ledger" "$(cat "$scratch_root/err.txt")"

case_desc="a failing triage-scan.sh open stops the run with nothing listed"
setup_repo 2 "${base_specs[@]}"
printf '#!/usr/bin/env bash\n[[ $1 == open ]] && exit 1\nexec bash "%s/scripts/triage-scan.sh" "$@"\n' "$plugin_src" > "$scratch_root/stubplugin.d/scripts/triage-scan.sh"
rc=0
out=$(cd "$REPO_WORK" && bash "$scratch_root/stubplugin.d/scripts/prune.sh" 2>"$scratch_root/err.txt") || rc=$?
assert_eq "exit" 1 "$rc"
assert_eq "stdout" "" "$out"
assert_eq "stderr" "prune: could not read the triage ledger" "$(cat "$scratch_root/err.txt")"

case_desc="a link to done/40 does not hold back issue 4"
setup_repo 2 "${base_specs[@]}"
push_main docs/z.md 'see .codeo/done/40/'
run_rc
assert_eq "line" "4${tab}prune${tab}docs/plans/2026-02-10-feature-4.md" "$(grep '^4' <<<"$out")"

case_desc="digit boundary: ties order by number numerically and scan rows compare numerically"
SKIP_SCAN="9 100" setup_repo 0 9:2026-01-01:n 10:2026-01-01:n 99:2026-01-01:n 100:2026-01-01:n
run_rc
assert_eq "lines" "100${tab}keep${tab}no scan row (run /codeo:triage)
99${tab}prune${tab}-
10${tab}prune${tab}-
9${tab}keep${tab}no scan row (run /codeo:triage)" "$out"

case_desc="a non-numeric prune.keep is exit 1"
setup_repo '"abc"' "${base_specs[@]}"
run_rc
assert_eq "exit" 1 "$rc"
assert_eq "stdout" "" "$out"
assert_eq "stderr" "prune: prune.keep must be a whole number" "$err"

case_desc="an unreachable origin is exit 1"
setup_repo 2 "${base_specs[@]}"
git -C "$REPO_WORK" remote set-url origin "$scratch_root/does-not-exist"
run_rc
assert_eq "exit" 1 "$rc"
assert_eq "stdout" "" "$out"

case_desc="an unknown argument is exit 1"
setup_repo 2 "${base_specs[@]}"
run_rc --bogus
assert_eq "exit" 1 "$rc"

case_desc="--apply on the base branch is refused and removes nothing"
setup_repo 2 "${base_specs[@]}"
run_rc --apply
assert_eq "exit" 1 "$rc"
assert_eq "stderr" "prune: on main; switch to a chore branch first" "$err"
assert_eq "tree" "" "$(git -C "$REPO_WORK" status --porcelain --untracked-files=no)"
[[ -d $REPO_WORK/.codeo/done/4 ]] || { echo "FAIL: $case_desc — done/4 removed"; failures=$((failures + 1)); }

case_desc="--apply stages exactly the listed deletions, leaves held-back ones and commits nothing"
SKIP_REC="2" setup_repo 2 "${base_specs[@]}"
git -C "$REPO_WORK" checkout -q -b chore/prune
head_before=$(git -C "$REPO_WORK" rev-parse HEAD)
run_rc --apply
assert_eq "exit" 0 "$rc"
assert_eq "removed" $'removed #4\nremoved #3\nremoved #6' "$out"
assert_eq "status" "$(printf 'D  %s\n' .codeo/done/3/close.md .codeo/done/3/plan.md .codeo/done/4/close.md .codeo/done/4/plan.md .codeo/done/6/close.md .codeo/done/6/plan.md docs/plans/2026-01-05-feature-3.md docs/plans/2026-02-10-feature-4.md | LC_ALL=C sort)" \
    "$(git -C "$REPO_WORK" status --porcelain --untracked-files=no | LC_ALL=C sort)"
assert_eq "head" "$head_before" "$(git -C "$REPO_WORK" rev-parse HEAD)"
[[ -d $REPO_WORK/.codeo/done/2 && -f $REPO_WORK/docs/plans/odd-name.md ]] || { echo "FAIL: $case_desc — held-back issue 2 was touched"; failures=$((failures + 1)); }

case_desc="a prune-only change passes qc-verdict.sh"
git -C "$REPO_WORK" commit -q -m "chore: prune"
rc=0
out=$(cd "$REPO_WORK" && bash "$plugin_src/scripts/qc-verdict.sh" origin/main HEAD 2>&1) || rc=$?
assert_eq "exit" 0 "$rc"
assert_eq "message" "qc-verdict: no archived dossier in this PR" "$out"

case_desc="--apply with a listed path missing locally exits 1 and removes nothing"
setup_repo 2 "${base_specs[@]}"
git -C "$REPO_WORK" checkout -q -b chore/prune
git -C "$REPO_WORK" rm -q docs/plans/2026-01-05-feature-3.md
git -C "$REPO_WORK" commit -q -m "drop plan locally"
run_rc --apply
assert_eq "exit" 1 "$rc"
assert_eq "stdout" "" "$out"
assert_eq "tree" "" "$(git -C "$REPO_WORK" status --porcelain --untracked-files=no)"
[[ -d $REPO_WORK/.codeo/done/4 ]] || { echo "FAIL: $case_desc — done/4 removed"; failures=$((failures + 1)); }

case_desc="--apply with a locally modified file in a to-be-pruned dossier refuses and removes nothing"
setup_repo 2 "${base_specs[@]}"
git -C "$REPO_WORK" checkout -q -b chore/prune
echo edited >> "$REPO_WORK/.codeo/done/4/close.md"
run_rc --apply
assert_eq "exit" 1 "$rc"
assert_eq "stdout" "" "$out"
assert_eq "stderr" "prune: .codeo/done/4 has local changes; nothing removed" "$err"
for p in .codeo/done/3 .codeo/done/4 .codeo/done/6 docs/plans/2026-01-05-feature-3.md docs/plans/2026-02-10-feature-4.md; do
    [[ -e $REPO_WORK/$p ]] || { echo "FAIL: $case_desc — $p was removed"; failures=$((failures + 1)); }
done
assert_eq "staged" "" "$(git -C "$REPO_WORK" diff --cached --name-only)"

case_desc="--apply with a staged change under a to-be-pruned plan refuses and removes nothing"
setup_repo 2 "${base_specs[@]}"
git -C "$REPO_WORK" checkout -q -b chore/prune
echo edited >> "$REPO_WORK/docs/plans/2026-02-10-feature-4.md"
git -C "$REPO_WORK" add docs/plans/2026-02-10-feature-4.md
run_rc --apply
assert_eq "exit" 1 "$rc"
assert_eq "stdout" "" "$out"
assert_eq "stderr" "prune: docs/plans/2026-02-10-feature-4.md has local changes; nothing removed" "$err"
[[ -d $REPO_WORK/.codeo/done/4 ]] || { echo "FAIL: $case_desc — done/4 removed"; failures=$((failures + 1)); }

case_desc="--apply on a detached HEAD is refused and removes nothing"
setup_repo 2 "${base_specs[@]}"
git -C "$REPO_WORK" checkout -q --detach
run_rc --apply
assert_eq "exit" 1 "$rc"
assert_eq "stderr" "prune: detached HEAD; switch to a chore branch first" "$err"
assert_eq "tree" "" "$(git -C "$REPO_WORK" status --porcelain --untracked-files=no)"
run_rc
assert_eq "listing exit" 0 "$rc"

case_desc="a glob character in plansDir is matched literally by the link search"
setup_repo 2 "${base_specs[@]}"
printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main","plansDir":"p*","prune":{"keep":2}}\n' > "$REPO_WORK/.codeo/config.json"
push_main pages/x.md 'see .codeo/done/4/'
run_rc
assert_eq "line" "4${tab}keep${tab}linked from pages/x.md" "$(grep '^4' <<<"$out")"

case_desc="every plan a pruned dossier names is listed and removed"
setup_repo 0 1:2026-03-01:m
run_rc
assert_eq "exit" 0 "$rc"
assert_eq "line" "1${tab}prune${tab}docs/plans/2026-03-01-feature-1.md docs/plans/2026-03-01-feature-1-round2.md" "$out"
git -C "$REPO_WORK" checkout -q -b chore/prune
run_rc --apply
assert_eq "apply exit" 0 "$rc"
for p in docs/plans/2026-03-01-feature-1.md docs/plans/2026-03-01-feature-1-round2.md; do
    [[ ! -e $REPO_WORK/$p ]] || { echo "FAIL: $case_desc — $p still exists"; failures=$((failures + 1)); }
done

case_desc="a plan a kept dossier also names stays"
setup_repo 1 1:2026-03-01:s 2:2026-01-05:s
run_rc
assert_eq "line" "2${tab}prune${tab}-" "$out"
git -C "$REPO_WORK" checkout -q -b chore/prune
run_rc --apply
assert_eq "apply exit" 0 "$rc"
[[ -f $REPO_WORK/docs/plans/shared.md ]] || { echo "FAIL: $case_desc — shared plan removed"; failures=$((failures + 1)); }
[[ ! -e $REPO_WORK/.codeo/done/2 ]] || { echo "FAIL: $case_desc — done/2 still exists"; failures=$((failures + 1)); }

case_desc="a plan a held-back dossier also names stays"
SKIP_REC="1" setup_repo 0 1:2026-03-01:s 2:2026-01-05:s
run_rc
assert_eq "lines" "1${tab}keep${tab}no removal record (run /codeo:cleanup, or cleanup.sh record 1 then intake.sh commit cleanup)
2${tab}prune${tab}-" "$out"
git -C "$REPO_WORK" checkout -q -b chore/prune
run_rc --apply
assert_eq "apply exit" 0 "$rc"
[[ -f $REPO_WORK/docs/plans/shared.md ]] || { echo "FAIL: $case_desc — shared plan removed"; failures=$((failures + 1)); }

case_desc="a plan the Outcome names but origin lacks is not listed"
setup_repo 0 2:2026-01-05:o
run_rc
assert_eq "line" "2${tab}prune${tab}docs/plans/odd-name.md" "$out"

case_desc="a plan two pruned dossiers name is removed once"
setup_repo 0 1:2026-03-01:s 2:2026-01-05:s
run_rc
assert_eq "lines" "1${tab}prune${tab}docs/plans/shared.md
2${tab}prune${tab}docs/plans/shared.md" "$out"
git -C "$REPO_WORK" checkout -q -b chore/prune
run_rc --apply
assert_eq "exit" 0 "$rc"
assert_eq "removed" $'removed #1\nremoved #2' "$out"
[[ ! -e $REPO_WORK/docs/plans/shared.md ]] || { echo "FAIL: $case_desc — shared plan still exists"; failures=$((failures + 1)); }

case_desc="a plansDir containing a space lists and removes the right plan files"
setup_repo 0 1:2026-03-01:n
printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main","plansDir":"docs/my plans","prune":{"keep":0}}\n' > "$REPO_WORK/.codeo/config.json"
mkdir -p "$REPO_WORK/docs/my plans"
printf 'plan a\n' > "$REPO_WORK/docs/my plans/plan-a.md"
printf 'plan b\n' > "$REPO_WORK/docs/my plans/plan-b.md"
printf '# Plan\n\n## Outcome\n\nPlans: docs/my plans/plan-a.md and docs/my plans/plan-b.md\n' > "$REPO_WORK/.codeo/done/1/plan.md"
git -C "$REPO_WORK" add -A
git -C "$REPO_WORK" commit -q -m "spaced plansDir"
git -C "$REPO_WORK" push -q origin main
run_rc
assert_eq "exit" 0 "$rc"
assert_eq "line" "1${tab}prune${tab}docs/my plans/plan-a.md docs/my plans/plan-b.md" "$out"
git -C "$REPO_WORK" checkout -q -b chore/prune
run_rc --apply
assert_eq "apply exit" 0 "$rc"
assert_eq "removed" "removed #1" "$out"
for p in "docs/my plans/plan-a.md" "docs/my plans/plan-b.md" ".codeo/done/1"; do
    [[ ! -e $REPO_WORK/$p ]] || { echo "FAIL: $case_desc — $p still exists"; failures=$((failures + 1)); }
done

case_desc=".hidden/plans and my.plans are kept as written for plansDir"
for pd in ".hidden/plans" "my.plans"; do
    setup_repo 0 1:2026-03-01:n
    printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main","plansDir":"%s","prune":{"keep":0}}\n' "$pd" > "$REPO_WORK/.codeo/config.json"
    mkdir -p "$REPO_WORK/$pd" "$REPO_WORK/myXplans"
    printf 'plan\n' > "$REPO_WORK/$pd/spec.md"
    printf 'decoy\n' > "$REPO_WORK/myXplans/decoy.md"
    printf '# Plan\n\n## Outcome\n\nPlan: %s/spec.md and myXplans/decoy.md\n' "$pd" > "$REPO_WORK/.codeo/done/1/plan.md"
    git -C "$REPO_WORK" add -A
    git -C "$REPO_WORK" commit -q -m "plansDir $pd"
    git -C "$REPO_WORK" push -q origin main
    run_rc
    assert_eq "exit $pd" 0 "$rc"
    assert_eq "line $pd" "1${tab}prune${tab}$pd/spec.md" "$out"
done

case_desc="a page naming only a second plan holds the dossier back"
setup_repo 0 1:2026-03-01:m
push_main docs/guide.md 'See 2026-03-01-feature-1-round2.md for details.'
run_rc
assert_eq "exit" 0 "$rc"
assert_eq "line" "1${tab}keep${tab}linked from docs/guide.md" "$out"

case_desc="no statement pipes into a quiet grep"
assert_eq "hits" "" "$(awk -v only=hard -f "$plugin_src/tests/fixtures/pipefail-safe/hits.awk" "$script")"

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
