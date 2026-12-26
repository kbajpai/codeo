#!/usr/bin/env bash
# Exercises `intake.sh commit` and `intake.sh restore` against real scratch git repos: a dossier
# directory goes onto codeo/intake and is pushed, without touching HEAD, the index or the working
# tree; --drop removes the old directory in the same commit; a push that loses a race is rebuilt on
# origin's new tip; the triage ledger's rows are unioned rather than overwritten; a refused push
# keeps its local commit; and restore writes only what this clone lacks. No network, no real git
# config: "origin" is a scratch repo reached by a local path.
#
#   intake.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
intake="$plugin_root/scripts/intake.sh"

export GIT_AUTHOR_NAME="Intake Test" GIT_AUTHOR_EMAIL="intake-test@example.com"
export GIT_COMMITTER_NAME="Intake Test" GIT_COMMITTER_EMAIL="intake-test@example.com"

scratch_root=$(mktemp -d)
cleanup() { rm -rf "$scratch_root"; }
trap cleanup EXIT
export HOME="$scratch_root/home"
mkdir -p "$HOME"

# A stub `gh` answering only `gh api user` from $GH_STUB_USER (JSON, or FAIL to exit 1), applying
# the caller's -q filter with jq as gh does. First on PATH for the whole file; alice by default.
stub_bin="$scratch_root/stub-bin"
mkdir -p "$stub_bin"
cat > "$stub_bin/gh" <<'STUB'
#!/usr/bin/env bash
[[ ${1:-} == api ]] || { echo "gh-stub: only 'gh api' is stubbed, got: $*" >&2; exit 1; }
shift
query=
path=
while [[ $# -gt 0 ]]; do
    case $1 in
        -q) query=$2; shift 2 ;;
        -*) shift ;;
        *) path=$1; shift ;;
    esac
done
[[ $path == user ]] || { echo "gh-stub: no answer for $path" >&2; exit 1; }
[[ ${GH_STUB_USER:-} != FAIL ]] || { echo "gh: 403" >&2; exit 1; }
json=${GH_STUB_USER:-'{"login":"alice","type":"User"}'}
if [[ -n $query ]]; then jq -rc "$query" <<< "$json"; else printf '%s\n' "$json"; fi
STUB
chmod +x "$stub_bin/gh"
export PATH="$stub_bin:$PATH"
export GH_STUB_USER='{"login":"alice","type":"User"}'
bob='{"login":"bob","type":"User"}'
# Pins the day run-file names, so midnight UTC cannot flake the run-file cases.
export CODEO_TODAY=2026-11-29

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
assert_matches() {
    local label=$1 pattern=$2 got=$3
    if [[ ! $got =~ $pattern ]]; then
        echo "FAIL: $case_desc — $label: want match for [$pattern] got [$got]"
        failures=$((failures + 1))
    fi
}

# An origin with one commit on main and no intake branch. No config: commit and restore need none.
fresh_origin() {
    local dir
    dir=$(mktemp -d "$scratch_root/origin.XXXXXX")
    git -C "$dir" -c init.defaultBranch=main init -q
    # No background maintenance after a push or a commit: it would race a later clone.
    git -C "$dir" config gc.auto 0
    git -C "$dir" config maintenance.auto false
    git -C "$dir" config receive.autogc false
    echo placeholder > "$dir/README.md"
    mkdir -p "$dir/.codeo"
    printf 'active\nintake/\n' > "$dir/.codeo/.gitignore"
    git -C "$dir" add README.md .codeo
    git -C "$dir" commit -q -m init
    printf '%s' "$dir"
}

clone_of() {
    local dir
    dir=$(mktemp -d "$scratch_root/clone.XXXXXX")
    git clone -q "$1" "$dir"
    printf '%s' "$dir"
}

# Runs intake.sh in <clone>; sets out, err and status.
run() {
    local clone=$1
    shift
    status=0
    out=$(cd "$clone" && bash "$intake" "$@" 2>"$scratch_root/stderr") || status=$?
    err=$(cat "$scratch_root/stderr")
}

# Writes <content> to .codeo/intake/<path> in <clone>.
dossier() {
    mkdir -p "$(dirname "$1/.codeo/intake/$2")"
    printf '%s\n' "$3" > "$1/.codeo/intake/$2"
}
on_origin() { git -C "$1" ls-tree -r --name-only codeo/intake -- .codeo/intake | grep -v '\.keep$' || true; }
show_origin() { git -C "$1" show "codeo/intake:.codeo/intake/$2" 2>/dev/null || true; }

refuse_intake() {
    cat > "$1/.git/hooks/pre-receive" <<'HOOK'
#!/bin/sh
while read old new ref; do [ "$ref" = refs/heads/codeo/intake ] && exit 1; done
exit 0
HOOK
    chmod +x "$1/.git/hooks/pre-receive"
}

# --- commit -----------------------------------------------------------------------------------------

case_desc="commit_puts_the_directory_on_the_intake_branch_and_pushes_it"
o=$(fresh_origin)
c=$(clone_of "$o")
dossier "$c" 42/issue.md "the issue"
run "$c" commit 42 "docs(codeo): issue dossier for #42"
assert_eq "exit" 0 "$status"
assert_matches "says so" '^intake: committed 42 as [0-9a-f]{7}$' "$out"
assert_eq "origin has it" ".codeo/intake/42/issue.md" "$(on_origin "$o")"
assert_eq "content" "the issue" "$(show_origin "$o" 42/issue.md)"
assert_eq "message" "docs(codeo): issue dossier for #42" "$(git -C "$o" log -1 --format=%s codeo/intake)"
assert_eq "local branch follows" "$(git -C "$o" rev-parse codeo/intake)" "$(git -C "$c" rev-parse codeo/intake)"

case_desc="commit_with_nothing_new_says_so_and_moves_nothing"
before=$(git -C "$o" rev-parse codeo/intake)
run "$c" commit 42 "again"
assert_eq "exit" 0 "$status"
assert_eq "says so" "intake: nothing to commit for 42" "$out"
assert_eq "origin unmoved" "$before" "$(git -C "$o" rev-parse codeo/intake)"

case_desc="commit_leaves_head_the_index_and_the_working_tree_alone"
o=$(fresh_origin)
c=$(clone_of "$o")
git -C "$c" checkout -q -b feat/x
echo staged > "$c/staged.txt"
git -C "$c" add staged.txt
echo dirty >> "$c/README.md"
head_before=$(git -C "$c" rev-parse HEAD)
status_before=$(git -C "$c" status --porcelain)
cached_before=$(git -C "$c" diff --cached)
dossier "$c" 7/issue.md "seven"
run "$c" commit 7 "docs(codeo): #7"
assert_eq "exit" 0 "$status"
assert_eq "HEAD" "$head_before" "$(git -C "$c" rev-parse HEAD)"
assert_eq "branch" "feat/x" "$(git -C "$c" branch --show-current)"
assert_eq "status" "$status_before" "$(git -C "$c" status --porcelain)"
assert_eq "staged" "$cached_before" "$(git -C "$c" diff --cached)"
assert_eq "origin has it" ".codeo/intake/7/issue.md" "$(on_origin "$o")"

case_desc="commit_drop_removes_the_old_directory_in_the_same_commit"
o=$(fresh_origin)
c=$(clone_of "$o")
dossier "$c" new-login.alice/issue.md "draft"
run "$c" commit new-login.alice "docs(codeo): draft"
mv "$c/.codeo/intake/new-login.alice" "$c/.codeo/intake/43"
before=$(git -C "$o" rev-parse codeo/intake)
run "$c" commit 43 "docs(codeo): filed as #43" --drop new-login.alice
assert_eq "exit" 0 "$status"
assert_eq "origin has only the new name" ".codeo/intake/43/issue.md" "$(on_origin "$o")"
assert_eq "one commit" "$before" "$(git -C "$o" rev-parse codeo/intake~1)"

case_desc="commit_of_a_missing_directory_dies"
run "$c" commit 99 "nothing"
assert_eq "exit" 1 "$status"
assert_contains "says so" "intake: .codeo/intake/99 does not exist" "$err"

case_desc="commit_rebuilds_on_origins_tip_when_its_push_loses_a_race"
o=$(fresh_origin)
a=$(clone_of "$o")
b=$(clone_of "$o")
dossier "$a" 1/issue.md "first"
run "$a" commit 1 "one"
git -C "$b" fetch -q origin
dossier "$b" 2/issue.md "second"
dossier "$a" 3/issue.md "third"
# A git whose first push from clone a lets clone b push first, so a's push is refused as stale.
real_git=$(command -v git)
race_bin="$scratch_root/race-bin"
mkdir -p "$race_bin"
cat > "$race_bin/git" <<STUB
#!/usr/bin/env bash
if [[ \${1:-} == push && ! -e "$scratch_root/raced" ]]; then
    : > "$scratch_root/raced"
    (cd "$b" && PATH="$PATH" bash "$intake" commit 2 two >/dev/null 2>&1)
fi
exec "$real_git" "\$@"
STUB
chmod +x "$race_bin/git"
status=0
out=$(cd "$a" && PATH="$race_bin:$PATH" bash "$intake" commit 3 three 2>"$scratch_root/stderr") || status=$?
err=$(cat "$scratch_root/stderr")
assert_eq "exit" 0 "$status"
assert_contains "retried" "push refused (attempt 1) — rebuilding on origin's tip" "$err"
assert_eq "origin has all three" $'.codeo/intake/1/issue.md\n.codeo/intake/2/issue.md\n.codeo/intake/3/issue.md' "$(on_origin "$o")"

case_desc="a_rebuilt_push_deletes_nothing_another_writer_added_to_the_same_directory"
o=$(fresh_origin)
a=$(clone_of "$o")
b=$(clone_of "$o")
dossier "$a" 1/a.md "first"
run "$a" commit 1 "one"
git -C "$b" fetch -q origin
dossier "$b" 1/b.md "other writer"
dossier "$a" 1/a.md "first, edited"
# Clone b pushes its file into the same directory just before a's push, so a's push is refused as stale.
rm -f "$scratch_root/raced"
real_git=$(command -v git)
race_bin="$scratch_root/race-bin-same-dir"
mkdir -p "$race_bin"
cat > "$race_bin/git" <<STUB
#!/usr/bin/env bash
if [[ \${1:-} == push && ! -e "$scratch_root/raced" ]]; then
    : > "$scratch_root/raced"
    (cd "$b" && PATH="$PATH" bash "$intake" commit 1 other >/dev/null 2>&1)
fi
exec "$real_git" "\$@"
STUB
chmod +x "$race_bin/git"
status=0
out=$(cd "$a" && PATH="$race_bin:$PATH" bash "$intake" commit 1 again 2>"$scratch_root/stderr") || status=$?
err=$(cat "$scratch_root/stderr")
assert_eq "exit" 0 "$status"
assert_contains "retried" "push refused (attempt 1) — rebuilding on origin's tip" "$err"
assert_eq "origin keeps both files" $'.codeo/intake/1/a.md\n.codeo/intake/1/b.md' "$(on_origin "$o")"

case_desc="commit_unions_the_triage_ledger_rows_by_fingerprint"
o=$(fresh_origin)
a=$(clone_of "$o")
b=$(clone_of "$o")
header=$'# Triage ledger\n\n| Fingerprint | Decision | Date |\n|---|---|---|'
dossier "$a" triage/ledger.md "$header"$'\n| `fp1` | filed #4 | 2026-10-01 |\n| `fp3` | dropped | 2026-10-09 |\n\nfooter'
run "$a" commit triage "docs(codeo): triage a"
dossier "$b" triage/ledger.md "$header"$'\n| `fp1` | stashed | 2026-10-05 |\n| `fp2` | filed #5 | 2026-10-02 |\n| `fp3` | kept | 2026-10-02 |\n\nfooter'
run "$b" commit triage "docs(codeo): triage b"
assert_eq "exit" 0 "$status"
ledger=$(show_origin "$o" triage/ledger.md)
assert_eq "header once" 1 "$(grep -c '^# Triage ledger' <<<"$ledger")"
assert_contains "the later fp1 wins" '| `fp1` | stashed | 2026-10-05 |' "$ledger"
assert_contains "b's new row" '| `fp2` | filed #5 | 2026-10-02 |' "$ledger"
assert_contains "the later fp3 wins" '| `fp3` | dropped | 2026-10-09 |' "$ledger"
assert_eq "three rows" 3 "$(grep -c '^| `' <<<"$ledger")"
assert_eq "footer kept" "footer" "$(tail -n 1 <<<"$ledger")"

# Origin holds <origin-rows>; the local clone then commits <local-rows>; prints origin's ledger.
ledger_meet() {
    local lh=$'# Triage ledger\n\n| Fingerprint | Item | Decision | Date |\n|---|---|---|---|'
    o=$(fresh_origin)
    a=$(clone_of "$o")
    b=$(clone_of "$o")
    dossier "$a" triage/ledger.md "$lh"$'\n'"$1"
    run "$a" commit triage "docs(codeo): triage a"
    dossier "$b" triage/ledger.md "$lh"$'\n'"$2"
    run "$b" commit triage "docs(codeo): triage b"
    show_origin "$o" triage/ledger.md
}

case_desc="deferred_cannot_replace_filed"
ledger=$(ledger_meet '| `fp1` | item | filed #4 | 2026-10-01 |' '| `fp1` | item | deferred | 2026-10-09 |')
assert_contains "filed stays" '| `fp1` | item | filed #4 | 2026-10-01 |' "$ledger"
assert_eq "one row" 1 "$(grep -c '^| `' <<<"$ledger")"

case_desc="deferred_with_a_pipe_cannot_replace_filed"
ledger=$(ledger_meet '| `fp1` | item | filed #4 | 2026-10-01 |' '| `fp1` | item | deferred — until a|b | 2026-10-09 |')
assert_contains "filed kept" '| `fp1` | item | filed #4 | 2026-10-01 |' "$ledger"
assert_eq "one row" 1 "$(grep -c '^| `fp1`' <<<"$ledger")"

case_desc="deferred_cannot_replace_dismissed"
ledger=$(ledger_meet '| `fp1` | item | dismissed | 2026-10-01 |' '| `fp1` | item | deferred — later | 2026-10-09 |')
assert_contains "dismissed stays" '| `fp1` | item | dismissed | 2026-10-01 |' "$ledger"

case_desc="fix_named_cannot_replace_filed"
ledger=$(ledger_meet '| `fp1` | item | filed #4 | 2026-10-01 |' '| `fp1` | item | fix named — /codeo:issue | 2026-10-09 |')
assert_contains "filed stays" '| `fp1` | item | filed #4 | 2026-10-01 |' "$ledger"

case_desc="filed_replaces_deferred_whatever_the_date"
ledger=$(ledger_meet '| `fp1` | item | deferred | 2026-10-09 |' '| `fp1` | item | filed #4 | 2026-10-01 |')
assert_contains "filed wins" '| `fp1` | item | filed #4 | 2026-10-01 |' "$ledger"
ledger=$(ledger_meet '| `fp1` | item | fix named — x | 2026-10-09 |' '| `fp1` | item | Filed #4 | 2026-10-01 |')
assert_contains "filed wins over fix named" '| `fp1` | item | Filed #4 | 2026-10-01 |' "$ledger"

case_desc="dismissed_then_filed_still_lands"
ledger=$(ledger_meet '| `fp1` | item | dismissed | 2026-10-01 |' '| `fp1` | item | filed #4 | 2026-10-09 |')
assert_contains "later firm wins" '| `fp1` | item | filed #4 | 2026-10-09 |' "$ledger"

case_desc="backlog_becomes_ready_later"
ledger=$(ledger_meet '| `fp1` | item | backlog | 2026-10-01 |' '| `fp1` | item | ready | 2026-10-09 |')
assert_contains "later firm wins" '| `fp1` | item | ready | 2026-10-09 |' "$ledger"

case_desc="a_tie_in_one_tier_keeps_the_local_row"
ledger=$(ledger_meet '| `fp1` | item | filed #4 | 2026-10-01 |
| `fp2` | item | deferred | 2026-10-01 |' '| `fp1` | item | dismissed | 2026-10-01 |
| `fp2` | item | fix named — y | 2026-10-01 |')
assert_contains "firm tie keeps local" '| `fp1` | item | dismissed | 2026-10-01 |' "$ledger"
assert_contains "weak tie keeps local" '| `fp2` | item | fix named — y | 2026-10-01 |' "$ledger"

case_desc="commit_keeps_files_the_clone_lacks"
o=$(fresh_origin)
a=$(clone_of "$o")
b=$(clone_of "$o")
dossier "$a" 12/one.md "one"
run "$a" commit 12 "docs: a"
dossier "$b" 12/two.md "two"
run "$b" commit 12 "docs: b"
assert_eq "exit" 0 "$status"
assert_eq "origin has both" $'.codeo/intake/12/one.md\n.codeo/intake/12/two.md' "$(on_origin "$o")"

case_desc="commit_still_updates_a_changed_file"
dossier "$b" 12/two.md "two, rewritten"
run "$b" commit 12 "docs: b again"
assert_eq "exit" 0 "$status"
assert_eq "new text" "two, rewritten" "$(show_origin "$o" 12/two.md)"
assert_contains "one.md still there" ".codeo/intake/12/one.md" "$(on_origin "$o")"

case_desc="a_refused_commit_does_not_wedge_local_intake"
o=$(fresh_origin)
c=$(clone_of "$o")
dossier "$c" 42/issue.md "hi"
refuse_intake "$o"
CODEO_INTAKE_BACKOFF=0 run "$c" commit 42 "docs(codeo): issue dossier for #42"
assert_eq "exit" 3 "$status"
assert_contains "says so" "no commit reached origin, and local codeo/intake was not advanced" "$err"
assert_eq "local branch not created/advanced" "" "$(git -C "$c" rev-parse -q --verify refs/heads/codeo/intake || true)"
assert_eq "working tree file still intact" "hi" "$(cat "$c/.codeo/intake/42/issue.md")"

case_desc="failed_commit_does_not_block_subsequent_commits_after_origin_advances"
# After c's failed push of 42, origin gains 43 from another clone; c can cleanly commit 42 or 50 without wedging.
rm "$o/.git/hooks/pre-receive"
other=$(clone_of "$o")
dossier "$other" 43/issue.md "theirs"
run "$other" commit 43 "theirs"
run "$c" commit 42 "docs(codeo): issue dossier for #42"
assert_eq "re-adding 42: exit" 0 "$status"
assert_eq "origin has both" $'.codeo/intake/42/issue.md\n.codeo/intake/43/issue.md' "$(on_origin "$o")"
refuse_intake "$o"
dossier "$c" 50/issue.md "unpushed"
CODEO_INTAKE_BACKOFF=0 run "$c" commit 50 "unpushed"
assert_eq "refused 50 exit" 3 "$status"
rm "$o/.git/hooks/pre-receive"
dossier "$other" 44/issue.md "theirs again"
run "$other" commit 44 "theirs again"
dossier "$c" 42/issue.md "updated 42"
run "$c" commit 42 "another"
assert_eq "local branch was not wedged by failed 50 push" 0 "$status"
assert_contains "42 updated on origin" "updated 42" "$(show_origin "$o" 42/issue.md)"

# --- restore ----------------------------------------------------------------------------------------

case_desc="restore_writes_what_is_missing_and_keeps_what_is_here"
o=$(fresh_origin)
a=$(clone_of "$o")
dossier "$a" 42/issue.md "origin's issue"
dossier "$a" 42/plan.md "origin's plan"
run "$a" commit 42 "both"
c=$(clone_of "$o")
dossier "$c" 42/issue.md "local answers"
run "$c" restore 42
assert_eq "exit" 0 "$status"
assert_contains "kept" "intake: kept local .codeo/intake/42/issue.md" "$out"
assert_contains "restored" "intake: restored .codeo/intake/42/plan.md" "$out"
assert_eq "local kept" "local answers" "$(cat "$c/.codeo/intake/42/issue.md")"
assert_eq "missing written" "origin's plan" "$(cat "$c/.codeo/intake/42/plan.md")"
assert_eq "HEAD untouched" "main" "$(git -C "$c" branch --show-current)"
assert_eq "working tree clean" "" "$(git -C "$c" status --porcelain)"

case_desc="restore_of_a_directory_the_branch_lacks_dies"
run "$c" restore 99
assert_eq "exit" 1 "$status"
assert_contains "says so" "intake: codeo/intake has no .codeo/intake/99" "$err"

case_desc="restore_with_no_intake_branch_dies"
c=$(clone_of "$(fresh_origin)")
run "$c" restore 42
assert_eq "exit" 1 "$status"
assert_contains "says so" "intake: no codeo/intake branch, locally or on origin" "$err"

case_desc="an unknown verb prints the usage"
run "$c" bogus
assert_eq "exit" 1 "$status"
assert_contains "usage" "usage: intake.sh commit <dir> <message> [--drop <old-dir>] | restore <dir> | draft-dir <slug> | lease" "$err"

# --- who is acting ----------------------------------------------------------------------------------

case_desc="draft_dir_prints_new_slug_dot_login"
c=$(clone_of "$(fresh_origin)")
run "$c" draft-dir fix-it
assert_eq "exit" 0 "$status"
assert_eq "name" "new-fix-it.alice" "$out"

case_desc="draft_dir_refuses_a_bad_slug"
for bad in Fix-It fix.it -fix fix--it ""; do
    run "$c" draft-dir "$bad"
    assert_eq "exit for [$bad]" 1 "$status"
    assert_eq "no stdout for [$bad]" "" "$out"
done

case_desc="draft_dir_refuses_without_a_login"
GH_STUB_USER=FAIL run "$c" draft-dir fix-it
assert_eq "exit" 1 "$status"
assert_eq "no stdout" "" "$out"
assert_matches "one codeo line" '^codeo: [^'$'\n'']+$' "$err"

case_desc="drop_removes_the_callers_own_draft"
o=$(fresh_origin)
c=$(clone_of "$o")
dossier "$c" new-fix-it.alice/issue.md "draft"
run "$c" commit new-fix-it.alice "docs(codeo): draft"
dossier "$c" 42/issue.md "filed"
run "$c" commit 42 "docs(codeo): filed as #42" --drop new-fix-it.alice
assert_eq "exit" 0 "$status"
assert_eq "only the filed dossier" ".codeo/intake/42/issue.md" "$(on_origin "$o")"

case_desc="drop_refuses_another_logins_draft"
o=$(fresh_origin)
cb=$(clone_of "$o")
dossier "$cb" new-fix-it.bob/issue.md "bobs"
GH_STUB_USER=$bob run "$cb" commit new-fix-it.bob "docs(codeo): draft"
assert_eq "bob exit" 0 "$status"
c=$(clone_of "$o")
dossier "$c" 42/issue.md "filed"
before=$(git -C "$o" rev-parse codeo/intake)
run "$c" commit 42 "docs(codeo): filed as #42" --drop new-fix-it.bob
assert_eq "exit" 1 "$status"
assert_contains "names the owner" "intake: new-fix-it.bob belongs to bob, not alice" "$err"
assert_eq "origin unmoved" "$before" "$(git -C "$o" rev-parse codeo/intake)"

case_desc="a_draft_without_an_owner_is_refused"
o=$(fresh_origin)
c=$(clone_of "$o")
dossier "$c" new-fix-it/issue.md "old"
run "$c" commit new-fix-it "docs(codeo): draft"
assert_eq "commit exit" 1 "$status"
assert_contains "names no owner" "intake: new-fix-it names no owner: rename it to new-fix-it.<your login> (git mv) and run it again" "$err"
assert_eq "nothing on origin" "" "$(git -C "$o" branch --list codeo/intake)"
dossier "$c" 42/issue.md "filed"
run "$c" commit 42 "docs(codeo): filed as #42" --drop new-fix-it
assert_eq "drop exit" 1 "$status"
assert_contains "drop names no owner" "intake: new-fix-it names no owner: rename it to new-fix-it.<your login> (git mv) and run it again" "$err"
assert_eq "nothing on origin after drop" "" "$(git -C "$o" branch --list codeo/intake)"

case_desc="commit_of_another_logins_draft_is_refused"
o=$(fresh_origin)
c=$(clone_of "$o")
dossier "$c" new-fix-it.bob/issue.md "bobs"
run "$c" commit new-fix-it.bob "docs(codeo): draft"
assert_eq "exit" 1 "$status"
assert_contains "names the owner" "intake: new-fix-it.bob belongs to bob, not alice" "$err"
assert_eq "nothing on origin" "" "$(git -C "$o" branch --list codeo/intake)"

case_desc="commit_N_and_restore_need_no_login"
c=$(clone_of "$(fresh_origin)")
dossier "$c" 42/issue.md "x"
GH_STUB_USER=FAIL run "$c" commit 42 "docs(codeo): x"
assert_eq "commit N exit" 0 "$status"
GH_STUB_USER=FAIL run "$c" restore 42
assert_eq "restore exit" 0 "$status"

case_desc="two_drafts_with_one_slug_do_not_overwrite"
o=$(fresh_origin)
ca=$(clone_of "$o")
cb=$(clone_of "$o")
run "$ca" draft-dir fix-it
assert_eq "alice draft-dir exit" 0 "$status"
da=$out
GH_STUB_USER=$bob run "$cb" draft-dir fix-it
assert_eq "bob draft-dir exit" 0 "$status"
db=$out
[[ -n $da && $da != "$db" ]] || { echo "FAIL: $case_desc — names [$da] [$db]"; failures=$((failures + 1)); }
dossier "$cb" "$db/issue.md" "bobs"
GH_STUB_USER=$bob run "$cb" commit "$db" "docs(codeo): bob draft"
assert_eq "bob exit" 0 "$status"
dossier "$ca" "$da/issue.md" "alices"
dossier "$ca" "$db/issue.md" "a stale copy"
run "$ca" commit "$da" "docs(codeo): alice draft"
assert_eq "alice exit" 0 "$status"
assert_eq "bob's draft untouched" "bobs" "$(show_origin "$o" "$db/issue.md")"
assert_eq "alice's pushed" "alices" "$(show_origin "$o" "$da/issue.md")"

# --- run-file, and commit pushes only the caller's own run files -------------------------------------

today=2026-11-29
tab=$'\t'
open_run=$'# Triage run\n\n### Q1\nWhat now?\n\n**Answer:**\n\n'
done_run=$'# Triage run\n\n### Q1\nWhat now?\n\n**Answer:** keep it\n\n## Outcome\n\nFiled #4.\n'
pending_run=$'# Triage run\n\n### Q1\nWhat now?\n\n**Answer:** keep it\n\n## Outcome\n\n_Pending — written at the hand-off._\n'

case_desc="run_file_triage_names_today_and_login"
c=$(clone_of "$(fresh_origin)")
run "$c" run-file triage
assert_eq "exit" 0 "$status"
assert_eq "line" "new${tab}.codeo/intake/triage/$today.alice.md" "$out"

case_desc="run_file_counts_origin_too"
o=$(fresh_origin)
ca=$(clone_of "$o")
dossier "$ca" triage/$today.alice.md "$done_run"
run "$ca" commit triage "docs(codeo): triage run"
assert_eq "commit exit" 0 "$status"
cb=$(clone_of "$o")
run "$cb" run-file triage
assert_eq "exit" 0 "$status"
assert_eq "line" "new${tab}.codeo/intake/triage/$today.alice.2.md" "$out"

case_desc="run_file_resumes_only_the_callers_open_run"
o=$(fresh_origin)
ca=$(clone_of "$o")
dossier "$ca" triage/$today.alice.md "$open_run"
dossier "$ca" triage/$today.bob.md "$open_run"
run "$ca" run-file triage
assert_eq "alice resumes hers" "resume${tab}.codeo/intake/triage/$today.alice.md" "$out"
GH_STUB_USER=$bob run "$ca" run-file triage
assert_eq "bob resumes his" "resume${tab}.codeo/intake/triage/$today.bob.md" "$out"
dossier "$ca" triage/$today.alice.md "$done_run"
run "$ca" run-file triage
assert_eq "an answered run is not resumed" "new${tab}.codeo/intake/triage/$today.alice.2.md" "$out"
dossier "$ca" triage/$today.alice.2.md $'### Q1\n\n**Answer:**\n\n## Next'
run "$ca" run-file triage
assert_eq "the newest open run" "resume${tab}.codeo/intake/triage/$today.alice.2.md" "$out"

case_desc="run_file_resumes_an_answered_unfinished_run"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/$today.alice.md "$pending_run"
run "$c" run-file triage
assert_eq "line" "resume${tab}.codeo/intake/triage/$today.alice.md" "$out"

case_desc="run_file_does_not_resume_a_finished_run"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/$today.alice.md "$done_run"
run "$c" run-file triage
assert_eq "line" "new${tab}.codeo/intake/triage/$today.alice.2.md" "$out"

case_desc="run_file_does_not_resume_a_run_with_no_questions"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/$today.alice.md $'# Triage run\n\n## Log\n\nstarted\n'
run "$c" run-file triage
assert_eq "log only" "new${tab}.codeo/intake/triage/$today.alice.2.md" "$out"
dossier "$c" cleanup/$today.alice.md $'# Cleanup run\n\n## Log\n\nremoved nothing\n'
run "$c" run-file cleanup
assert_eq "cleanup" "new${tab}.codeo/intake/cleanup/$today.alice.2.md" "$out"

case_desc="run_file_resumes_an_earlier_days_open_run"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/2026-11-28.alice.md "$open_run"
run "$c" run-file triage
assert_eq "line" "resume${tab}.codeo/intake/triage/2026-11-28.alice.md" "$out"

case_desc="run_file_resumes_the_newest_open_run"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/2026-11-28.alice.md "$open_run"
dossier "$c" triage/$today.alice.md "$open_run"
run "$c" run-file triage
assert_eq "today's" "resume${tab}.codeo/intake/triage/$today.alice.md" "$out"
dossier "$c" triage/$today.alice.md "$done_run"
run "$c" run-file triage
assert_eq "yesterday's" "resume${tab}.codeo/intake/triage/2026-11-28.alice.md" "$out"

case_desc="run_file_names_a_new_run_from_todays_files_only"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/2026-11-28.alice.2.md "$done_run"
run "$c" run-file triage
assert_eq "line" "new${tab}.codeo/intake/triage/$today.alice.md" "$out"

case_desc="run_file_reads_a_zero_padded_counter_in_base_10"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/$today.alice.08.md "$done_run"
run "$c" run-file triage
assert_eq "exit" 0 "$status"
assert_eq "line" "new${tab}.codeo/intake/triage/$today.alice.9.md" "$out"

case_desc="run_file_resumes_a_run_that_only_origin_has"
o=$(fresh_origin)
ca=$(clone_of "$o")
dossier "$ca" triage/$today.alice.md "$open_run"
run "$ca" commit triage "docs(codeo): triage run"
cb=$(clone_of "$o")
run "$cb" run-file triage
assert_eq "line" "resume${tab}.codeo/intake/triage/$today.alice.md" "$out"

case_desc="run_file_ignores_unowned_old_files"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/2026-11-07.md "$open_run"
run "$c" run-file triage
assert_eq "line" "new${tab}.codeo/intake/triage/$today.alice.md" "$out"

case_desc="run_file_wants_triage_or_cleanup"
c=$(clone_of "$(fresh_origin)")
run "$c" run-file other
assert_eq "exit" 1 "$status"
assert_contains "usage" "usage" "$err"
run "$c" run-file
assert_eq "no arg exit" 1 "$status"

case_desc="run_file_needs_a_login"
c=$(clone_of "$(fresh_origin)")
GH_STUB_USER=FAIL run "$c" run-file triage
assert_eq "exit" 1 "$status"
assert_contains "codeo line" "codeo: cannot tell who you are" "$err"

# A hosted web session may carry an unverified login of any shape; a name built from it must parse.
for bad in "Bob.Smith" "bob/smith"; do
    case_desc="me_refuses_a_login_that_cannot_name_a_file [$bad] run-file"
    c=$(clone_of "$(fresh_origin)")
    CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=$bad GH_STUB_USER=FAIL run "$c" run-file triage
    assert_eq "exit" 1 "$status"
    assert_eq "no stdout" "" "$out"
    assert_eq "one line" 1 "$(grep -c '' <<<"$err")"
    assert_contains "names the login" "\"$bad\"" "$err"
    assert_contains "names the variable" "CODEO_GITHUB_LOGIN" "$err"
done

case_desc="me_refuses_a_login_with_a_dot_draft_dir"
c=$(clone_of "$(fresh_origin)")
CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=Bob.Smith GH_STUB_USER=FAIL run "$c" draft-dir fix-it
assert_eq "exit" 1 "$status"
assert_eq "no stdout" "" "$out"
assert_eq "one line" 1 "$(grep -c '' <<<"$err")"
assert_contains "names the login" '"Bob.Smith"' "$err"
assert_contains "names the variable" "CODEO_GITHUB_LOGIN" "$err"

case_desc="me_accepts_a_hyphenated_login"
c=$(clone_of "$(fresh_origin)")
CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=Bob-Smith GH_STUB_USER=FAIL run "$c" run-file triage
assert_eq "exit" 0 "$status"
assert_contains "names the login" "Bob-Smith" "$out"

case_desc="cleanup_run_file_is_new_and_owned"
c=$(clone_of "$(fresh_origin)")
run "$c" run-file cleanup
assert_eq "line" "new${tab}.codeo/intake/cleanup/$today.alice.md" "$out"

case_desc="two_logins_the_same_day_make_two_run_files"
o=$(fresh_origin)
ca=$(clone_of "$o")
cb=$(clone_of "$o")
run "$ca" run-file triage
assert_eq "alice run-file exit" 0 "$status"
na=${out#*"$tab"}; na=${na#.codeo/intake/}
GH_STUB_USER=$bob run "$cb" run-file triage
assert_eq "bob run-file exit" 0 "$status"
nb=${out#*"$tab"}; nb=${nb#.codeo/intake/}
[[ -n $na && $na != "$nb" ]] || { echo "FAIL: $case_desc — names [$na] [$nb]"; failures=$((failures + 1)); }
dossier "$cb" "$nb" "bobs run"
GH_STUB_USER=$bob run "$cb" commit triage "docs(codeo): bob triage"
assert_eq "bob exit" 0 "$status"
dossier "$ca" "$na" "alices run"
dossier "$ca" "$nb" "a stale copy"
run "$ca" commit triage "docs(codeo): alice triage"
assert_eq "alice exit" 0 "$status"
assert_eq "both on origin" ".codeo/intake/$na
.codeo/intake/$nb" "$(on_origin "$o")"
assert_eq "bob's run untouched" "bobs run" "$(show_origin "$o" "$nb")"
assert_eq "alice's pushed" "alices run" "$(show_origin "$o" "$na")"

case_desc="commit_does_not_push_a_stale_copy_of_anothers_run_file"
o=$(fresh_origin)
cb=$(clone_of "$o")
dossier "$cb" triage/$today.bob.md "bobs real run"
GH_STUB_USER=$bob run "$cb" commit triage "docs(codeo): bob triage"
ca=$(clone_of "$o")
dossier "$ca" triage/$today.bob.md "a stale copy"
dossier "$ca" triage/2026-11-07.md "legacy unowned"
dossier "$ca" triage/$today.alice.md "alices run"
run "$ca" commit triage "docs(codeo): alice triage"
assert_eq "exit" 0 "$status"
assert_eq "bob's file untouched" "bobs real run" "$(show_origin "$o" triage/$today.bob.md)"
assert_eq "alice's pushed" "alices run" "$(show_origin "$o" triage/$today.alice.md)"
assert_eq "legacy not pushed" "" "$(show_origin "$o" triage/2026-11-07.md)"

case_desc="commit_triage_still_pushes_the_ledger_and_removed_records"
o=$(fresh_origin)
c=$(clone_of "$o")
dossier "$c" triage/ledger.md "ledger"
dossier "$c" triage/$today.alice.md "run"
run "$c" commit triage "docs(codeo): triage"
assert_eq "triage exit" 0 "$status"
assert_eq "ledger on origin" "ledger" "$(show_origin "$o" triage/ledger.md)"
dossier "$c" cleanup/removed/12.md "issue: #12"
dossier "$c" cleanup/$today.alice.md "cleanup run"
run "$c" commit cleanup "docs(codeo): cleanup"
assert_eq "cleanup exit" 0 "$status"
assert_eq "removed on origin" "issue: #12" "$(show_origin "$o" cleanup/removed/12.md)"
assert_eq "run on origin" "cleanup run" "$(show_origin "$o" cleanup/$today.alice.md)"

case_desc="commit_triage_needs_a_login"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/$today.alice.md "run"
GH_STUB_USER=FAIL run "$c" commit triage "docs(codeo): triage"
assert_eq "exit" 1 "$status"
assert_contains "codeo line" "codeo: cannot tell who you are" "$err"

case_desc="run_file_does_not_mistake_a_hyphenated_login_for_a_prefix"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/$today.bob-2.md "$open_run"
GH_STUB_USER=$bob run "$c" run-file triage
assert_eq "bob" "new${tab}.codeo/intake/triage/$today.bob.md" "$out"

case_desc="run_file_does_not_resume_a_longer_login_that_starts_with_alice"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/$today.alice-2.md "$open_run"
run "$c" run-file triage
assert_eq "alice" "new${tab}.codeo/intake/triage/$today.alice.md" "$out"

case_desc="commit_triage_with_nothing_to_add_creates_no_empty_commit"
o=$(fresh_origin)
c=$(clone_of "$o")
mkdir -p "$c/.codeo/intake/triage"
dossier "$c" triage/2026-11-07.md "legacy unowned"
run "$c" commit triage "docs(codeo): triage"
assert_eq "exit" 0 "$status"
assert_contains "says so" "nothing to commit for triage" "$out"
assert_eq "no local branch" "" "$(git -C "$c" rev-parse -q --verify refs/heads/codeo/intake || true)"
assert_eq "no branch on origin" "" "$(git -C "$o" rev-parse -q --verify refs/heads/codeo/intake || true)"

# --- giving up a run by hand ------------------------------------------------------------------

case_desc="replacing_the_pending_line_under_outcome_gives_a_run_up"
o=$(fresh_origin)
ca=$(clone_of "$o")
run_rel=triage/$today.alice.md
dossier "$ca" "$run_rel" "$pending_run"
run "$ca" commit triage "docs(codeo): pending run"
run "$ca" run-file triage
assert_eq "pending run is open" "resume${tab}.codeo/intake/$run_rel" "$out"
dossier "$ca" "$run_rel" "${pending_run/_Pending — written at the hand-off._/Abandoned: no one will finish it.}"
run "$ca" commit triage "docs(codeo): given up"
assert_eq "commit exit" 0 "$status"
run "$ca" run-file triage
assert_eq "given-up run is not resumed" "new${tab}.codeo/intake/triage/$today.alice.2.md" "$out"

case_desc="text_appended_below_the_pending_line_leaves_the_run_open"
o=$(fresh_origin)
ca=$(clone_of "$o")
run_rel=triage/$today.alice.md
dossier "$ca" "$run_rel" "$pending_run"
run "$ca" commit triage "docs(codeo): pending run"
dossier "$ca" "$run_rel" "$pending_run"$'\nAbandoned: no one will finish it.\n'
run "$ca" commit triage "docs(codeo): appended"
run "$ca" run-file triage
assert_eq "appended text does not close the run" "resume${tab}.codeo/intake/$run_rel" "$out"

# --- a finished run on origin against a stale or edited local copy ------------------------------------

# alice's run is pending on origin; another clone finishes it and pushes; clone ca still holds the
# pending copy. Sets o, ca and run_rel (the path under .codeo/intake).
finished_on_origin_stale_locally() {
    local cb
    o=$(fresh_origin)
    ca=$(clone_of "$o")
    run_rel=triage/$today.alice.md
    dossier "$ca" "$run_rel" "$pending_run"
    run "$ca" commit triage "docs(codeo): pending run"
    cb=$(clone_of "$o")
    run "$cb" restore triage
    dossier "$cb" "$run_rel" "$done_run"
    run "$cb" commit triage "docs(codeo): finished run"
}

case_desc="a_finished_run_on_origin_is_not_replaced_by_a_stale_local_pending_copy"
finished_on_origin_stale_locally
run "$ca" commit triage "docs(codeo): next"
assert_eq "exit" 0 "$status"
assert_eq "origin's finished run survives" "${done_run%$'\n'}" "$(show_origin "$o" "$run_rel")"

case_desc="run_file_does_not_resume_a_stale_pending_copy_of_a_finished_run"
finished_on_origin_stale_locally
run "$ca" run-file triage
assert_eq "exit" 0 "$status"
assert_eq "line" "new${tab}.codeo/intake/triage/$today.alice.2.md" "$out"
assert_eq "local copy refreshed" "${done_run%$'\n'}" "$(cat "$ca/.codeo/intake/$run_rel")"

case_desc="unsaved_local_answers_still_win_over_an_older_origin_copy"
o=$(fresh_origin)
ca=$(clone_of "$o")
run_rel=triage/$today.alice.md
dossier "$ca" "$run_rel" "$open_run"
run "$ca" commit triage "docs(codeo): open run"
dossier "$ca" "$run_rel" "$pending_run"
run "$ca" run-file triage
assert_eq "resumes the local copy" "resume${tab}.codeo/intake/$run_rel" "$out"
run "$ca" commit triage "docs(codeo): answers"
assert_eq "exit" 0 "$status"
assert_eq "local answers pushed" "${pending_run%$'\n'}" "$(show_origin "$o" "$run_rel")"

case_desc="an_edited_local_copy_of_a_finished_run_stops_with_one_line"
finished_on_origin_stale_locally
dossier "$ca" "$run_rel" "${pending_run/keep it/something new}"
before=$(git -C "$o" rev-parse codeo/intake)
run "$ca" commit triage "docs(codeo): next"
assert_eq "commit exit" 1 "$status"
assert_eq "one line" 1 "$(grep -c '' <<<"$err")"
assert_contains "intake line" "intake: " "$err"
assert_contains "names the file" "$run_rel" "$err"
assert_eq "origin untouched" "$before" "$(git -C "$o" rev-parse codeo/intake)"
assert_contains "local edit kept" "something new" "$(cat "$ca/.codeo/intake/$run_rel")"
run "$ca" run-file triage
assert_eq "run-file exit" 1 "$status"
assert_contains "run-file names the file" "$run_rel" "$err"

case_desc="the_stop_message_names_remedies_that_work"
finished_on_origin_stale_locally
dossier "$ca" "$run_rel" "${pending_run/keep it/something new}"
run "$ca" commit triage "docs(codeo): next"
assert_eq "commit exit" 1 "$status"
assert_contains "names deleting" "delete the local file" "$err"
assert_contains "names renaming" "another run file name" "$err"
assert_eq "no merging" 0 "$(grep -c "merge" <<<"$err")"
assert_eq "no finish by hand" 0 "$(grep -c "by hand" <<<"$err")"

case_desc="a_finished_local_edit_of_an_already_finished_origin_run_wins"
finished_on_origin_stale_locally
dossier "$ca" "$run_rel" "${done_run/keep it/something new}"
run "$ca" run-file triage
assert_eq "run-file exit" 0 "$status"
run "$ca" commit triage "docs(codeo): edited finished run"
assert_eq "commit exit" 0 "$status"
edited=${done_run/keep it/something new}
assert_eq "local edit pushed" "${edited%$'\n'}" "$(show_origin "$o" "$run_rel")"

case_desc="deleting_the_local_copy_lets_the_run_go_on"
finished_on_origin_stale_locally
dossier "$ca" "$run_rel" "${pending_run/keep it/something new}"
rm "$ca/.codeo/intake/$run_rel"
run "$ca" run-file triage
assert_eq "run-file exit" 0 "$status"
assert_eq "run-file line" "new${tab}.codeo/intake/triage/$today.alice.2.md" "$out"
run "$ca" commit triage "docs(codeo): next"
assert_eq "commit exit" 0 "$status"
assert_eq "origin's finished run survives" "${done_run%$'\n'}" "$(show_origin "$o" "$run_rel")"

case_desc="a_finished_local_copy_identical_to_origins_is_not_an_error"
finished_on_origin_stale_locally
dossier "$ca" "$run_rel" "$done_run"
run "$ca" commit triage "docs(codeo): next"
assert_eq "commit exit" 0 "$status"
assert_eq "origin's finished run" "${done_run%$'\n'}" "$(show_origin "$o" "$run_rel")"
run "$ca" run-file triage
assert_eq "run-file exit" 0 "$status"

case_desc="run_file_stops_on_an_edited_stale_run_beside_a_newer_open_run_every_time"
finished_on_origin_stale_locally
dossier "$ca" "$run_rel" "${pending_run/keep it/something new}"
newer=triage/$(date -u -d "$today +1 day" +%F 2>/dev/null || echo 9999-12-31).alice.md # gnu-free: ok
dossier "$ca" "$newer" "$open_run"
for i in 1 2 3 4; do
    run "$ca" run-file triage
    assert_eq "run $i exit" 1 "$status"
    assert_contains "run $i names the file" "$run_rel" "$err"
done

case_desc="run_file_orders_counters_numerically_and_resumes_the_greatest"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/$today.alice.2.md "$open_run"
dossier "$c" triage/$today.alice.10.md "$open_run"
run "$c" run-file triage
assert_eq "exit" 0 "$status"
assert_eq "line" "resume${tab}.codeo/intake/triage/$today.alice.10.md" "$out"

# --- logins compare case-insensitively ------------------------------------------------------------------

case_desc="run_file_resumes_a_run_under_a_login_in_another_case"
c=$(clone_of "$(fresh_origin)")
dossier "$c" triage/$today.Alice.md "$open_run"
run "$c" run-file triage
assert_eq "exit" 0 "$status"
assert_eq "line" "resume${tab}.codeo/intake/triage/$today.Alice.md" "$out"

case_desc="drop_accepts_the_callers_draft_in_another_case"
o=$(fresh_origin)
c=$(clone_of "$o")
dossier "$c" new-fix-it.Alice/issue.md "draft"
run "$c" commit new-fix-it.Alice "docs(codeo): draft"
assert_eq "commit exit" 0 "$status"
dossier "$c" 42/issue.md "filed"
run "$c" commit 42 "docs(codeo): filed as #42" --drop new-fix-it.Alice
assert_eq "exit" 0 "$status"
assert_eq "only the filed dossier" ".codeo/intake/42/issue.md" "$(on_origin "$o")"

case_desc="commit_and_drop_reject_disallowed_paths"
o=$(fresh_origin)
c=$(clone_of "$o")
dossier "$c" 42/issue.md "valid"
for bad in leases leases/stolen .. . 42/sub triage/sub arbitrary "new-a/b.alice"; do
    run "$c" commit "$bad" "bad dir"
    assert_eq "commit [$bad] exit" 1 "$status"
    assert_contains "commit [$bad] msg" "invalid directory" "$err"
    run "$c" commit 42 "bad drop" --drop "$bad"
    assert_eq "drop [$bad] exit" 1 "$status"
    assert_contains "drop [$bad] msg" "invalid --drop directory" "$err"
done
assert_eq "origin untouched" "" "$(git -C "$o" branch --list codeo/intake)"

case_desc="commit_of_drafts_and_runs_rejects_unverified_web_login"
o=$(fresh_origin)
c=$(clone_of "$o")
dossier "$c" new-fix-it.alice/issue.md "draft"
CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=alice GH_STUB_USER=FAIL run "$c" commit new-fix-it.alice "draft"
assert_eq "unverified draft commit exit" 1 "$status"
assert_contains "unverified draft msg" "is not verified" "$err"
dossier "$c" triage/$today.alice.md "run"
CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=alice GH_STUB_USER=FAIL run "$c" commit triage "triage"
assert_eq "unverified triage commit exit" 1 "$status"
assert_contains "unverified triage msg" "is not verified" "$err"
dossier "$c" cleanup/$today.alice.md "cleanup"
CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=alice GH_STUB_USER=FAIL run "$c" commit cleanup "cleanup"
assert_eq "unverified cleanup commit exit" 1 "$status"
assert_contains "unverified cleanup msg" "is not verified" "$err"
assert_eq "origin untouched" "" "$(git -C "$o" branch --list codeo/intake)"

case_desc="commit_retries_up_to_6_attempts_under_contention"
o=$(fresh_origin)
a=$(clone_of "$o"); b=$(clone_of "$o")
dossier "$a" 1/a.md "a"
run "$a" commit 1 "init"
git -C "$b" fetch -q origin
dossier "$a" 2/a.md "from a"
count_file="$scratch_root/race-count"
printf '0\n' > "$count_file"
real_git=$(command -v git)
race4_bin="$scratch_root/race4-bin"
mkdir -p "$race4_bin"
cat > "$race4_bin/git" <<STUB
#!/usr/bin/env bash
if [[ \${1:-} == push ]]; then
    cnt=\$(cat "$count_file")
    if ((cnt < 4)); then
        printf '%d\n' \$((cnt + 1)) > "$count_file"
        mkdir -p "$b/.codeo/intake/\$((10 + cnt))"
        printf 'racer %d\n' "\$cnt" > "$b/.codeo/intake/\$((10 + cnt))/r.md"
        (cd "$b" && CODEO_INTAKE_BACKOFF=0 PATH="$PATH" bash "$intake" commit "\$((10 + cnt))" "racer \$cnt" >/dev/null 2>&1)
    fi
fi
exec "$real_git" "\$@"
STUB
chmod +x "$race4_bin/git"
status=0
out=$(cd "$a" && CODEO_INTAKE_BACKOFF=0 PATH="$race4_bin:$PATH" bash "$intake" commit 2 "from a" 2>"$scratch_root/stderr") || status=$?
err=$(cat "$scratch_root/stderr")
assert_eq "4-collision retry succeeds within 6 attempts" 0 "$status"
assert_contains "a's dossier landed" ".codeo/intake/2/a.md" "$(on_origin "$o")"
assert_contains "attempt 4 retried" "push refused (attempt 4)" "$err"

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
