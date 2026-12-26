#!/usr/bin/env bash
# Exercises scripts/qc-verdict.sh's verdict-reading rule against scratch git repos: the
# live-dossier check, the three verdict-line forms, multi-round precedence, the "checked but not
# judged" case for an unchanged archive, and the failure-message requirement that stderr names the
# file. Touches no real git config beyond the identity exported below and makes no network call.
#
#   qc-verdict.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/qc-verdict.sh"

# shellcheck source=tests/portable-helpers.sh
source "$plugin_root/tests/portable-helpers.sh"

export GIT_AUTHOR_NAME="Test" GIT_AUTHOR_EMAIL="test@example.com"
export GIT_COMMITTER_NAME="Test" GIT_COMMITTER_EMAIL="test@example.com"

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
        echo "FAIL: $case_desc — $label: [$haystack] does not contain [$needle]"
        failures=$((failures + 1))
    fi
}
assert_lacks() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack == *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: [$haystack] contains [$needle]"
        failures=$((failures + 1))
    fi
}

new_repo() {
    local dir
    dir=$(mktemp -d -p "$scratch")
    git -C "$dir" -c init.defaultBranch=main init -q
    echo "$dir"
}

# Writes a structurally valid qc.md body: title, '## Outcome', each round block given as an
# argument (blank-line separated), then '## Log'.
qc_md() {
    printf '# Issue #1 — qc\n\n## Outcome\n\n'
    local r
    for r in "$@"; do
        printf '%s\n\n' "$r"
    done
    printf '## Log\n\n- 2026-09-01 — qc · cost: unavailable\n'
}

run_case() {
    local dir=$1 base=$2 head=$3
    out=$(cd "$dir" && bash "$script" "$base" "$head" 2>&1) && rc=0 || rc=$?
}

# --- case: wrong argument count ------------------------------------------------------------
case_desc="wrong argument count"
out=$(bash "$script" HEAD 2>&1) && rc=0 || rc=$?
assert_eq "exit code (one argument)" 1 "$rc"
assert_contains "usage on one argument" "usage: qc-verdict.sh <base> <head>" "$out"
out=$(bash "$script" HEAD HEAD HEAD 2>&1) && rc=0 || rc=$?
assert_eq "exit code (three arguments)" 1 "$rc"
assert_contains "usage on three arguments" "usage: qc-verdict.sh <base> <head>" "$out"

# --- case: no dossier ---------------------------------------------------------------------
case_desc="no dossier"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
echo hello > "$dir/README.md"
git -C "$dir" add README.md
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_contains "output" "qc-verdict: no archived dossier in this PR" "$out"

# --- case: clear, Verdict: form ------------------------------------------------------------
case_desc="clear, Verdict: form"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

Everything checked out.

**Verdict: clear.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"

# --- case: clear, Routing: form -------------------------------------------------------------
case_desc="clear, Routing: form"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

Everything checked out.

**Routing: clear, forward to `/codeo:close`.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"

# --- case: clear, "verdict is" form ----------------------------------------------------------
case_desc="clear, verdict is form"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

The verdict is **clear**, and the change goes on.' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "output" "no bold Verdict/Routing span in round 1" "$out"

# --- case: prose "verdict is **clear**" after a bold send-back is not a decision --------------
case_desc="prose \"verdict is **clear**\" after a bold send-back is not a decision"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: back to `/codeo:implement`.**

F3 is blocking; as noted, the verdict is **clear** in spirit but not in fact.' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "output" "round 1 is not clear" "$out"

# --- case: a label outside the bold is not clear -------------------------------------------------
case_desc="a label outside the bold is not clear"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict:** clear' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "output" "round 1 is not clear" "$out"

# --- case: round 1 back to, round 2 clear -----------------------------------------------------
case_desc="round 1 back to, round 2 clear"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: back to `/codeo:implement`.**' \
     '### Round 2 — 2026-09-02

**Verdict: clear.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"

# --- case: round 1 clear, round 2 back to -----------------------------------------------------
case_desc="round 1 clear, round 2 back to"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: clear.**' \
     '### Round 2 — 2026-09-02

**Verdict: back to `/codeo:implement`.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "stderr names the file" ".codeo/done/1/qc.md" "$out"

# --- case: not clear ---------------------------------------------------------------------------
case_desc="not clear"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

The verdict is **not clear**, more work is needed.' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "stderr names the file" ".codeo/done/1/qc.md" "$out"

# --- case: no independent review is not clear --------------------------------------------------
case_desc="case_no_independent_review_is_not_clear"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

No independent review: agy was the only requested reviewer and did not run (not signed in).

**Verdict: not clear — no independent review; re-run `/codeo:qc`.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "stderr says it is not clear" "is not clear" "$out"

# --- case: every not-clear archive in the diff is reported -------------------------------------
case_desc="every not-clear archive in the diff is reported"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1" "$dir/.codeo/done/2"
qc_md '### Round 1 — 2026-09-01

**Verdict: back to `/codeo:implement`.**' > "$dir/.codeo/done/1/qc.md"
qc_md '### Round 1 — 2026-09-01

**Verdict: blocked.**' > "$dir/.codeo/done/2/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "first archive named" ".codeo/done/1/qc.md: round 1 is not clear" "$out"
assert_contains "second archive named" ".codeo/done/2/qc.md: round 1 is not clear" "$out"

# --- case: a nested or non-numeric qc.md under done/ is not judged ------------------------------
case_desc="a nested or non-numeric qc.md under done/ is not judged"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/50/sub" "$dir/.codeo/done/abc"
for f in "$dir/.codeo/done/50/sub/qc.md" "$dir/.codeo/done/abc/qc.md"; do
    {
        printf '## Outcome\n\n'
        printf 'No round heading — this fails if it is judged.\n\n'
        printf '## Log\n\n- log line\n'
    } > "$f"
done
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_lacks "nested path not judged" "done/50/sub/qc.md" "$out"
assert_lacks "non-numeric path not judged" "done/abc/qc.md" "$out"
assert_contains "the numeric parent is named, not judged" "qc-verdict: .codeo/done/50 touched, qc.md absent at head: not judged" "$out"
assert_lacks "a non-numeric directory is not an archive" "done/abc touched" "$out"

# --- case: an unbolded not-clear recap after the decision is ignored ---------------------------
case_desc="an unbolded not-clear recap after the decision is ignored"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: clear.**

Verdict then: not clear, back to `/codeo:plan`.' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_contains "output" "round 1 clear" "$out"

# --- case: reviewer's verdict only --------------------------------------------------------------
case_desc="reviewer's verdict only"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

Its verdict was **with fixes**.' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "stderr names the file" ".codeo/done/1/qc.md" "$out"

# --- case: a clear… prefix is not a verdict: clearly -------------------------------------------
case_desc="a clear… prefix is not a verdict: clearly"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: clearly not ready, see B1.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "output" "round 1 is not clear" "$out"

# --- case: a clear… prefix is not a verdict: clear once -----------------------------------------
case_desc="a clear… prefix is not a verdict: clear once"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: clear once B1 is fixed**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "output" "round 1 is not clear" "$out"

# --- case: clear closed by a dash passes ---------------------------------------------------------
case_desc="clear closed by a dash passes"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: clear — hand off to /codeo:close.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_contains "output" "round 1 clear" "$out"

# --- case: no round heading ---------------------------------------------------------------------
case_desc="no round heading"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
{
    printf '## Outcome\n\n'
    printf 'Some prose with no round heading at all.\n\n'
    printf '## Log\n\n- log line\n'
} > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "stderr names the file" ".codeo/done/1/qc.md" "$out"

# --- case: an unchanged archive on base is not re-judged -----------------------------------------
case_desc="an unchanged archive on base is not re-judged"
dir=$(new_repo)
mkdir -p "$dir/.codeo/done/2"
{
    printf '## Outcome\n\n'
    printf 'No round heading here either — this would fail if it were re-judged.\n\n'
    printf '## Log\n\n- log line\n'
} > "$dir/.codeo/done/2/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
echo hello > "$dir/README.md"
git -C "$dir" add README.md
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_contains "output" "qc-verdict: no archived dossier in this PR" "$out"

# --- case: a touched archive with no qc.md at head is named, not judged --------------------------
case_desc="a touched archive with no qc.md at head is named, not judged"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/4"
echo "closed" > "$dir/.codeo/done/4/close.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_contains "output" "qc-verdict: .codeo/done/4 touched, qc.md absent at head: not judged" "$out"
assert_lacks "not reported as nothing archived" "no archived dossier" "$out"

# --- case: a touched archive whose qc.md is unchanged is named, not judged -----------------------
case_desc="a touched archive whose qc.md is unchanged is named, not judged"
dir=$(new_repo)
mkdir -p "$dir/.codeo/done/5"
qc_md '### Round 1 — 2026-09-01

**Verdict: back to `/codeo:implement`.**' > "$dir/.codeo/done/5/qc.md"
echo "closed" > "$dir/.codeo/done/5/close.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
echo "amended" > "$dir/.codeo/done/5/close.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_contains "output" "qc-verdict: .codeo/done/5 touched, qc.md unchanged by this PR: not judged" "$out"
assert_lacks "not reported as nothing archived" "no archived dossier" "$out"

# --- case: live dossier ---------------------------------------------------------------------------
case_desc="live dossier"
dir=$(new_repo)
mkdir -p "$dir/.codeo/done/7"
echo "issue 7" > "$dir/.codeo/done/7/init.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/7"
git -C "$dir" mv .codeo/done/7/init.md .codeo/7/init.md
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "stderr names the file" ".codeo/7" "$out"
assert_lacks "no archived-dossier line on a failure" "no archived dossier" "$out"

# --- case: the archive commit, then the record commit, both pass --------------------------------
# /codeo:close archives the dossier and pushes before it opens the pull request, so the first CI
# run sees an archive whose close.md has no `— pull request opened` round yet; the second sees the
# round and the `#<n> <url>` line. Both must judge the same clear qc.md, and the live dossier on the
# base side of the move still fails.
case_desc="the archive commit and the record commit both pass; the live dossier fails"
dir=$(new_repo)
mkdir -p "$dir/.codeo/7"
printf '# Issue #7 — init\n\n## Outcome\n\nInitialized.\n\n## Log\n\n- 2026-09-01 — init · cost: unavailable\n' > "$dir/.codeo/7/init.md"
qc_md '### Round 1 — 2026-09-01

Everything checked out.

**Verdict: clear.**' > "$dir/.codeo/7/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done"
git -C "$dir" mv .codeo/7 .codeo/done/7
printf '# Issue #7 — close\n\n## Outcome\n\n## Log\n\n- 2026-09-02 — archived · cost: unavailable\n' > "$dir/.codeo/done/7/close.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m "docs(codeo): close dossier for #7 — archived"
head1=$(git -C "$dir" rev-parse HEAD)
printf '# Issue #7 — close\n\n## Outcome\n\n### Round 1 — pull request opened\n\n2026-09-02\n\n#9 https://example.test/o/r/pull/9\n\n## Log\n\n- 2026-09-02 — archived · cost: unavailable\n' > "$dir/.codeo/done/7/close.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m "docs(codeo): close dossier for #7 — PR #9"
head2=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head1"
assert_eq "archive commit: exit code" 0 "$rc"
assert_contains "archive commit: output" "round 1 clear" "$out"
run_case "$dir" "$base" "$head2"
assert_eq "record commit: exit code" 0 "$rc"
assert_contains "record commit: output" "round 1 clear" "$out"
git -C "$dir" mv .codeo/done/7 .codeo/7
git -C "$dir" commit -q -m "docs(codeo): close dossier for #7 — review feedback"
head3=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head3"
assert_eq "send-back head (un-archived): exit code" 1 "$rc"
assert_contains "send-back head (un-archived): stderr names the live dossier" ".codeo/7" "$out"

# --- case: live dossier, run from a subdirectory -----------------------------------------------
case_desc="live dossier, run from a subdirectory"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/7" "$dir/sub/deep"
echo "issue 7" > "$dir/.codeo/7/init.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir/sub/deep" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "stderr names the dossier" ".codeo/7" "$out"

# --- case: a quoted earlier verdict is not the decision ------------------------------------------
case_desc="a quoted earlier verdict is not the decision"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: back to `/codeo:implement`.**' \
     "### Round 2 — 2026-09-02

Round 1's verdict: clear, B1 aside. **Verdict: returned to /codeo:implement.**" > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "output" "round 2 is not clear" "$out"

# --- case: a routing without its colon is no span -------------------------------------------------
case_desc="a routing without its colon is no span"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: back to `/codeo:implement`.**' \
     '### Round 2 — 2026-09-02

Round 1 verdict: clear.

F3 is blocking. **Routing — back to `/codeo:implement`.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "output" "no bold Verdict/Routing span in round 2" "$out"

# --- case: the reviewer's quoted verdict is not the decision --------------------------------------
case_desc="the reviewer's quoted verdict is not the decision"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: back to `/codeo:implement`.**' \
     "### Round 2 — 2026-09-02

The reviewer's verdict: clear.

**Verdict: blocked.** Hand-off to /codeo:implement." > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "output" "round 2 is not clear" "$out"

# --- case: an unbolded verdict is no span ----------------------------------------------------------
case_desc="an unbolded verdict is no span"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: back to `/codeo:implement`.**' \
     '### Round 2 — 2026-09-02

Verdict: clear

Correction: F2 is blocking after all; send back to implement.' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "output" "no bold Verdict/Routing span in round 2" "$out"

# --- case: a span wrapped over two lines is one span -------------------------------------------------
case_desc="a span wrapped over two lines is one span"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: back to `/codeo:implement`.**' \
     '### Round 2 — 2026-09-02

No finding is blocking. **Routing: clear, forward to
`/codeo:close`.** N1 is cosmetic.' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_contains "output" "round 2 clear" "$out"

# --- case: a bold recap after the decision overrides it -----------------------------------------------
case_desc="a bold recap after the decision overrides it"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: back to `/codeo:implement`.**' \
     '### Round 2 — 2026-09-02

**Verdict: clear.** All good.

**Verdict then: not clear, back to `/codeo:plan`.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "output" "round 2 is not clear" "$out"

# --- case: a touched, judged archive prints only its round line --------------------------------
case_desc="a touched, judged archive prints only its round line"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: clear.**' > "$dir/.codeo/done/1/qc.md"
printf '# Issue #1 — close\n\n## Outcome\n\n## Log\n\n- 2026-09-01 — closed · cost: unavailable\n' > "$dir/.codeo/done/1/close.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_eq "exactly the round line" "qc-verdict: .codeo/done/1/qc.md: round 1 clear" "$out"

# --- case: a PR that only deletes under done/ reports no archived dossier ------------------------
case_desc="a PR that only deletes under done/ reports no archived dossier"
dir=$(new_repo)
mkdir -p "$dir/.codeo/done/6"
echo "closed" > "$dir/.codeo/done/6/close.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
git -C "$dir" rm -q .codeo/done/6/close.md
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_eq "output" "qc-verdict: no archived dossier in this PR" "$out"

# --- case: the configured base branch, not a literal main --------------------------------------
case_desc="qc_verdict_uses_the_configured_base_branch"
dir=$(mktemp -d -p "$scratch")
git -C "$dir" -c init.defaultBranch=trunk init -q
mkdir -p "$dir/.codeo"
printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"trunk"}\n' > "$dir/.codeo/config.json"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m base
git -C "$dir" checkout -q -b feature
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: clear.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
base_branch=$(cd "$dir" && bash "$plugin_root/scripts/config.sh" get .baseBranch)
assert_eq "no main branch exists" "" "$(git -C "$dir" branch --list main)"
run_case "$dir" "$base_branch" feature
assert_eq "exit code" 0 "$rc"
assert_eq "output" "qc-verdict: .codeo/done/1/qc.md: round 1 clear" "$out"

# --- cases: a re-planned footprint must cover every path the branch changes (#43) ---------------
# replan_repo <extra rounds> <files line> <with plan: 1|0> — base commit carries the config; head adds a.txt,
# b.txt, a clear qc.md and (optionally) a plan.md with the given Outcome rounds. Sets $dir, $base, $head.
replan_repo() {
    local rounds=$1 files=$2 with_plan=$3 config=${4:-'{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}'}
    dir=$(new_repo)
    mkdir -p "$dir/.codeo"
    printf '%s\n' "$config" > "$dir/.codeo/config.json"
    git -C "$dir" add .codeo
    git -C "$dir" commit -q -m base
    base=$(git -C "$dir" rev-parse HEAD)
    mkdir -p "$dir/.codeo/done/7"
    echo a > "$dir/a.txt"
    echo b > "$dir/b.txt"
    qc_md '### Round 1 — 2026-09-01

**Verdict: clear.**' > "$dir/.codeo/done/7/qc.md"
    if [[ $with_plan == 1 ]]; then
        printf '# Issue #7 — plan\n\n## Questions\n\nNone.\n\n## Outcome\n\nFirst planning round.\n\n%s### Footprint\n\n```\nfiles:      %s\nwiki:       none\nexclusive:  none\nsequenced:  none\n```\n\n## Log\n\n- 2026-09-02 — plan · cost: unavailable\n' \
            "$rounds" "$files" > "$dir/.codeo/done/7/plan.md"
    fi
    git -C "$dir" add -A
    git -C "$dir" commit -q -m head
    head=$(git -C "$dir" rev-parse HEAD)
}

case_desc="replan footprint omits a changed path"
replan_repo '### Round 2 — 2026-09-02

Re-planned.

' 'b.txt' 1
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "names the plan" ".codeo/done/7/plan.md" "$out"
assert_contains "names the round and path" "round 2 footprint omits: a.txt" "$out"

case_desc="replan footprint union covers both paths"
replan_repo '### Round 2 — 2026-09-02

Re-planned.

' 'a.txt, b.txt' 1
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_lacks "no omission" "omits" "$out"

case_desc="one-round plan omitting a changed path fails"
replan_repo '' 'b.txt' 1
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "names the plan" ".codeo/done/7/plan.md" "$out"
assert_contains "names round 1 and omitted path" "round 1 footprint omits: a.txt" "$out"

case_desc="one-round plan covering all changed paths passes"
replan_repo '' 'a.txt, b.txt' 1
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_lacks "no omission" "omits" "$out"

case_desc="archive with no plan is not checked"
replan_repo '' 'b.txt' 0
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_lacks "no omission" "omits" "$out"

case_desc="failed footprint check is reported by name and does not abort"
replan_repo '### Round 2 — 2026-09-02

Re-planned.

' 'b.txt' 1 '{"schema":1,"repo":{"owner":"o","name":"n"}}'
mkdir -p "$dir/.codeo/done/8"
cp "$dir/.codeo/done/7/qc.md" "$dir/.codeo/done/7/plan.md" "$dir/.codeo/done/8/"
git -C "$dir" add -A
git -C "$dir" commit -q -m head2
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "names archive 7" "qc-verdict: .codeo/done/7/plan.md: footprint check failed" "$out"
assert_contains "names archive 8" "qc-verdict: .codeo/done/8/plan.md: footprint check failed" "$out"
assert_contains "still judges the archives" "qc-verdict: .codeo/done/8/qc.md: round 1 clear" "$out"

# --- cases: only the archive a pull request delivers is judged (#97, F11) ----------------------
# archive_plan <footprint files> — a plan.md with a Round 2 outcome, on stdout.
archive_plan() {
    printf '# Issue #7 — plan\n\n## Questions\n\nNone.\n\n## Outcome\n\nFirst planning round.\n\n### Round 2 — 2026-09-02\n\nRe-planned.\n\n### Footprint\n\n```\nfiles:      %s\nwiki:       none\nexclusive:  none\nsequenced:  none\n```\n\n## Log\n\n- 2026-09-02 — plan · cost: unavailable\n' "$1"
}

case_desc="an old re-planned archive that is only touched is not checked"
dir=$(new_repo)
mkdir -p "$dir/.codeo/done/7"
printf '%s\n' '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}' > "$dir/.codeo/config.json"
qc_md '### Round 1 — 2026-09-01

**Verdict: clear.**' > "$dir/.codeo/done/7/qc.md"
archive_plan 'b.txt' > "$dir/.codeo/done/7/plan.md"
git -C "$dir" add -A
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
printf '%s\n' '- 2026-09-03 — late note · cost: unavailable' >> "$dir/.codeo/done/7/qc.md"
echo c > "$dir/c.txt"
git -C "$dir" add -A
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_lacks "no omission" "footprint omits" "$out"

case_desc="an archive renamed into place is checked"
dir=$(new_repo)
mkdir -p "$dir/.codeo/7"
printf '%s\n' '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}' > "$dir/.codeo/config.json"
qc_md '### Round 1 — 2026-09-01

**Verdict: clear.**' > "$dir/.codeo/7/qc.md"
archive_plan 'b.txt' > "$dir/.codeo/7/plan.md"
git -C "$dir" add -A
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done"
git -C "$dir" mv .codeo/7 .codeo/done/7
echo a > "$dir/a.txt"
echo b > "$dir/b.txt"
git -C "$dir" add -A
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "names the plan" ".codeo/done/7/plan.md" "$out"
assert_contains "names the round and path" "round 2 footprint omits: a.txt" "$out"

case_desc="a heading that only starts with ## Outcome is not the outcome"
dir=$(new_repo)
mkdir -p "$dir/.codeo/done/7"
printf '%s\n' '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}' > "$dir/.codeo/config.json"
printf '## Outcomes\n\n### Round 1 — 2026-09-01\n\n**Verdict: clear.**\n\n## Log\n\n- x\n' > "$dir/.codeo/done/7/qc.md"
echo a > "$dir/a.txt"
git -C "$dir" add -A
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
echo 'late note' >> "$dir/.codeo/done/7/qc.md"
git -C "$dir" add -A
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "no round in outcome" "no ### Round in ## Outcome" "$out"

case_desc="a ### Round 2 outside ## Outcome is not a second round"
dir=$(new_repo)
mkdir -p "$dir/.codeo/done/7"
printf '%s\n' '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}' > "$dir/.codeo/config.json"
echo a > "$dir/a.txt"
git -C "$dir" add -A
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
qc_md '### Round 1 — 2026-09-01

**Verdict: clear.**' > "$dir/.codeo/done/7/qc.md"
printf '# Issue #7 — plan\n\n## Questions\n\nNone.\n\n## Outcome\n\nOne round.\n\n### Footprint\n\n```\nfiles:      b.txt\nwiki:       none\nexclusive:  none\nsequenced:  none\n```\n\n## Notes\n\n### Round 2 — 2026-09-02\n\nNot a round.\n\n## Log\n\n- 2026-09-02 — plan · cost: unavailable\n' > "$dir/.codeo/done/7/plan.md"
echo a > "$dir/a.txt"
echo b > "$dir/b.txt"
echo c > "$dir/c.txt"
git -C "$dir" add -A
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "reports round 1, not round 2" "round 1 footprint omits: c.txt" "$out"
assert_lacks "not round 2" "round 2 footprint" "$out"

case_desc="docs/plans files a PR adds are not counted as paths it changed"
dir=$(new_repo)
mkdir -p "$dir/.codeo/done/7" "$dir/docs/plans"
printf '%s\n' '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}' > "$dir/.codeo/config.json"
echo z > "$dir/z.txt"
git -C "$dir" add -A
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
qc_md '### Round 1 — 2026-09-01

**Verdict: clear.**' > "$dir/.codeo/done/7/qc.md"
archive_plan 'b.txt' > "$dir/.codeo/done/7/plan.md"
echo x > "$dir/docs/plans/x.md"
echo b > "$dir/b.txt"
git -C "$dir" add -A
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_lacks "no omission" "omits" "$out"

case_desc="a ### Round 2 under a heading that only starts with ## Outcome is not a second round"
dir=$(new_repo)
mkdir -p "$dir/.codeo/done/7"
printf '%s\n' '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}' > "$dir/.codeo/config.json"
echo a > "$dir/a.txt"
git -C "$dir" add -A
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
qc_md '### Round 1 — 2026-09-01

**Verdict: clear.**' > "$dir/.codeo/done/7/qc.md"
printf '# Issue #7 — plan\n\n## Questions\n\nNone.\n\n## Outcome\n\nOne round.\n\n### Footprint\n\n```\nfiles:      b.txt\nwiki:       none\nexclusive:  none\nsequenced:  none\n```\n\n## Outcomes\n\n### Round 2 — 2026-09-02\n\nNot a round.\n\n## Log\n\n- 2026-09-02 — plan · cost: unavailable\n' > "$dir/.codeo/done/7/plan.md"
echo a > "$dir/a.txt"
echo b > "$dir/b.txt"
echo c > "$dir/c.txt"
git -C "$dir" add -A
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "reports round 1, not round 2" "round 1 footprint omits: c.txt" "$out"
assert_lacks "not round 2" "round 2 footprint" "$out"

case_desc="a_failing_ls_tree_is_a_failure"
dir=$(new_repo)
mkdir -p "$dir/.codeo/done/7"
printf '%s\n' '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}' > "$dir/.codeo/config.json"
echo a > "$dir/a.txt"
git -C "$dir" add -A
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
qc_md '### Round 1 — 2026-09-01

**Verdict: clear.**' > "$dir/.codeo/done/7/qc.md"
git -C "$dir" add -A
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
real_git=$(command -v git)
shimdir=$(mktemp -d -p "$scratch")
cat > "$shimdir/git" <<SHIM
#!/usr/bin/env bash
for a in "\$@"; do
    if [[ \$a == ls-tree ]] || [[ \$a == diff ]]; then
        echo "fatal: simulated git failure" >&2
        exit 1
    fi
done
exec "$real_git" "\$@"
SHIM
chmod +x "$shimdir/git"
out=$(cd "$dir" && PATH="$shimdir:$PATH" bash "$script" "$base" "$head" 2>&1) && rc=0 || rc=$?
assert_eq "exit code" 1 "$rc"
assert_contains "names the failed read" "qc-verdict: cannot read" "$out"
assert_lacks "no false all-clear" "no archived dossier in this PR" "$out"

# --- cases: the label in any letter case, with a sed that refuses the I flag (as BSD sed does) --
bsd_dir="$scratch/bsd"
make_bsd_stubs "$bsd_dir"
label_case() {
    local span=$1 want_rc=$2 want_text=$3
    case_desc="label case, BSD sed: $span"
    dir=$(new_repo)
    git -C "$dir" commit -q --allow-empty -m base
    base=$(git -C "$dir" rev-parse HEAD)
    mkdir -p "$dir/.codeo/done/1"
    qc_md "### Round 1 — 2026-09-01

$span" > "$dir/.codeo/done/1/qc.md"
    git -C "$dir" add .codeo
    git -C "$dir" commit -q -m head
    head=$(git -C "$dir" rev-parse HEAD)
    out=$(cd "$dir" && PATH="$(bsd_path "$bsd_dir")" bash "$script" "$base" "$head" 2>&1) && rc=0 || rc=$?
    assert_eq "exit code" "$want_rc" "$rc"
    assert_contains "output" "$want_text" "$out"
    assert_lacks "no sed complaint" "sed:" "$out"
}
label_case '**Verdict: Clear**' 0 "round 1 clear"
label_case '**VERDICT: Clear**' 0 "round 1 clear"
label_case '**Verdict: CLEAR.**' 0 "round 1 clear"
label_case '**ROUTING THEN: clear**' 0 "round 1 clear"
label_case '**routing then: Clear**' 0 "round 1 clear"
label_case '**Verdict: not clear**' 1 "round 1 is not clear"
label_case '**Verdict: clearly fine**' 1 "round 1 is not clear"
label_case '**Verdict: back to `/codeo:implement`**' 1 "round 1 is not clear"

case_desc="fenced_verdict_and_round_headings_inside_qc_md_cannot_spoof_clear"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: back to `/codeo:implement`.**

Example of what a passing verdict looks like:

```markdown
### Round 2 — 2026-09-02

**Verdict: clear — forward to `/codeo:close`.**
```' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "fenced clear fails closed" 1 "$rc"
assert_contains "still round 1 not clear" "round 1 is not clear" "$out"

# --- cases: dossier-check.sh enforcement and fence-aware parsing (#614) ------------------------
case_desc="blocking finding in a clear qc.md fails closed"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

- F1 (blocking): missing input validation on API handler.

**Verdict: clear — forward to `/codeo:close`.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "reports blocking-to-close" "[blocking-to-close]" "$out"

case_desc="open question in archived dossier fails closed"
dir=$(new_repo)
mkdir -p "$dir/.codeo"
printf '%s\n' '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}' > "$dir/.codeo/config.json"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: clear — forward to `/codeo:close`.**' > "$dir/.codeo/done/1/qc.md"
printf '# Issue #1 — plan\n\n## Questions\n\n### Q1: Unresolved question\n\n**Answer:**\n\n## Outcome\n\nDone.\n\n### Footprint\n\n```\nfiles:      none\nwiki:       none\nexclusive:  none\nsequenced:  none\n```\n\n## Log\n\n- 2026-09-01 — plan · cost: unavailable\n' > "$dir/.codeo/done/1/plan.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "reports open-question" "[open-question]" "$out"

case_desc="ambiguous verdict route fails closed"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: back to `/codeo:implement` or `/codeo:plan`.**' \
    '### Round 2 — 2026-09-02

**Verdict: clear.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "reports verdict-route" "[verdict-route]" "$out"

case_desc="close.md opened PR missing URL fails closed (finished-pr)"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md '### Round 1 — 2026-09-01

**Verdict: clear.**' > "$dir/.codeo/done/1/qc.md"
printf '# Issue #1 — close\n\n## Outcome\n\n### Round 1 — pull request opened\n\n2026-09-02\n\n## Log\n\n- 2026-09-02 — close · cost: unavailable\n' > "$dir/.codeo/done/1/close.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "reports finished-pr" "[finished-pr]" "$out"

case_desc="benign intake issue.md drift does not fail qc-verdict"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
printf '# Issue #1 — issue\n\n## Outcome\n\nFiled as #1.\n' > "$dir/.codeo/done/1/issue.md"
qc_md '### Round 1 — 2026-09-01

**Verdict: clear — forward to `/codeo:close`.**' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_eq "stdout clean (no drift noise)" "qc-verdict: .codeo/done/1/qc.md: round 1 clear" "$out"

case_desc="fenced clear verdict cannot spoof a non-clear round"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md $'### Round 1 — 2026-09-01\n\n**Verdict: back to `/codeo:implement`.**\n\n```\n**Verdict: clear.**\n```' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "still judged not clear" "round 1 is not clear" "$out"

case_desc="fenced ### Round 2 does not break a clear round 1"
dir=$(new_repo)
git -C "$dir" commit -q --allow-empty -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/.codeo/done/1"
qc_md $'### Round 1 — 2026-09-01\n\n**Verdict: clear.**\n\n```\n### Round 2 — 2026-09-02\n```' > "$dir/.codeo/done/1/qc.md"
git -C "$dir" add .codeo
git -C "$dir" commit -q -m head
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 0 "$rc"
assert_contains "round 1 clear" "round 1 clear" "$out"

# --- cases: qc.requireDossier, qc.exemptActors, qc.exemptGlobs (#614) --------------------------
case_desc="qc.requireDossier=true fails closed on code PR lacking archived qc.md"
dir=$(new_repo)
mkdir -p "$dir/.codeo"
printf '%s\n' '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main","qc":{"requireDossier":true,"exemptActors":["dependabot[bot]"],"exemptGlobs":["docs/**","CHANGELOG.md"]}}' > "$dir/.codeo/config.json"
git -C "$dir" add -A
git -C "$dir" commit -q -m base
base=$(git -C "$dir" rev-parse HEAD)
mkdir -p "$dir/src"
echo "code" > "$dir/src/app.sh"
git -C "$dir" add -A
git -C "$dir" commit -q -m "code without dossier"
head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$head"
assert_eq "exit code" 1 "$rc"
assert_contains "explains requireDossier" "qc.requireDossier is true" "$out"
assert_contains "names non-exempt path" "src/app.sh" "$out"

case_desc="qc.requireDossier=true honors qc.exemptActors via CODEO_PR_AUTHOR and --author (case-insensitive)"
out=$(cd "$dir" && CODEO_PR_AUTHOR="Dependabot[bot]" bash "$script" "$base" "$head" 2>&1) && rc=0 || rc=$?
assert_eq "CODEO_PR_AUTHOR exempt exit code" 0 "$rc"
assert_contains "exempt actor notice" "exempt actor (Dependabot[bot])" "$out"
out=$(cd "$dir" && bash "$script" "$base" "$head" --author "dependabot[bot]" 2>&1) && rc=0 || rc=$?
assert_eq "--author exempt exit code" 0 "$rc"
assert_contains "--author exempt notice" "exempt actor (dependabot[bot])" "$out"
out=$(cd "$dir" && CODEO_PR_AUTHOR="alice" bash "$script" "$base" "$head" 2>&1) && rc=0 || rc=$?
assert_eq "non-exempt actor fails" 1 "$rc"

case_desc="qc.requireDossier=true honors qc.exemptGlobs when all changed paths match"
git -C "$dir" checkout -q -b docs-only "$base"
mkdir -p "$dir/docs"
echo "guide" > "$dir/docs/guide.md"
echo "log" > "$dir/CHANGELOG.md"
git -C "$dir" add -A
git -C "$dir" commit -q -m "docs only"
docs_head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$docs_head"
assert_eq "all-exempt exit code" 0 "$rc"
assert_contains "exempt paths notice" "all changed paths exempt" "$out"

case_desc="qc.requireDossier=true fails when exempt and non-exempt paths are mixed"
mkdir -p "$dir/src"
echo "code" > "$dir/src/mixed.sh"
git -C "$dir" add -A
git -C "$dir" commit -q -m "mixed"
mixed_head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$mixed_head"
assert_eq "mixed exit code" 1 "$rc"
assert_contains "names non-exempt path" "src/mixed.sh" "$out"

case_desc="qc.requireDossier=true ignores PR head tampering with .codeo/config.json"
git -C "$dir" checkout -q -b tamper "$base"
printf '%s\n' '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main","qc":{"requireDossier":false,"exemptActors":["mallory"],"exemptGlobs":["**"]}}' > "$dir/.codeo/config.json"
mkdir -p "$dir/src"
echo "evil" > "$dir/src/evil.sh"
git -C "$dir" add -A
git -C "$dir" commit -q -m "tamper qc config"
tamper_head=$(git -C "$dir" rev-parse HEAD)
out=$(cd "$dir" && CODEO_PR_AUTHOR="mallory" bash "$script" "$base" "$tamper_head" 2>&1) && rc=0 || rc=$?
assert_eq "base config wins over PR tamper" 1 "$rc"
assert_contains "still requires dossier" "qc.requireDossier is true" "$out"

case_desc="exempt actor still fails closed on a live dossier"
git -C "$dir" checkout -q -b live-exempt "$base"
mkdir -p "$dir/.codeo/9"
echo "live" > "$dir/.codeo/9/init.md"
git -C "$dir" add -A
git -C "$dir" commit -q -m "live dossier by exempt actor"
live_head=$(git -C "$dir" rev-parse HEAD)
out=$(cd "$dir" && CODEO_PR_AUTHOR="dependabot[bot]" bash "$script" "$base" "$live_head" 2>&1) && rc=0 || rc=$?
assert_eq "live dossier fails even for exempt actor" 1 "$rc"
assert_contains "reports live dossier" "live dossier .codeo/9" "$out"

case_desc="qc.requireDossier=true passes when a valid archived qc.md is present"
git -C "$dir" checkout -q -b valid-dossier "$base"
mkdir -p "$dir/src" "$dir/.codeo/done/12"
echo "ok" > "$dir/src/ok.sh"
qc_md '### Round 1 — 2026-09-01

**Verdict: clear — forward to `/codeo:close`.**' > "$dir/.codeo/done/12/qc.md"
git -C "$dir" add -A
git -C "$dir" commit -q -m "with valid dossier"
valid_head=$(git -C "$dir" rev-parse HEAD)
run_case "$dir" "$base" "$valid_head"
assert_eq "valid dossier exit code" 0 "$rc"
assert_contains "round 1 clear" "round 1 clear" "$out"

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
