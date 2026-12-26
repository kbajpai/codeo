#!/usr/bin/env bash
# Exercises scripts/board.sh against a stubbed gh: status read from the gate project
# (#2) and not another, set adding a missing issue before editing it, set writing the synced
# projects (board.projects plus the gate project) and leaving a card on any other project alone, a
# listed project lacking the option skipped, an unknown Status option, and the missing `project`
# scope. Makes no network call.
#
#   board.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# board.sh degrades whenever CLAUDE_CODE_REMOTE=true, which a web session exports into every shell
# — so the cases that exercise the real path must not inherit it. The two web cases set it per call.
unset CLAUDE_CODE_REMOTE

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/board.sh"
stub_bin=$(mktemp -d)
project_dir=$(mktemp -d)
trap 'rm -rf "$stub_bin" "$project_dir"' EXIT

# The script reads the repository and board from the project's config, so every case runs inside a
# scratch git repo that carries one; HOME is scratch too so nothing real is read.
export HOME="$project_dir/home"
mkdir -p "$HOME" "$project_dir/repo/.codeo"
git -C "$project_dir/repo" init -q
config="$project_dir/repo/.codeo/config.json"
with_board='{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","projects":[1,2],"gateProject":2,"statuses":{}}}'
without_board='{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main"}'
printf '%s\n' "$with_board" > "$config"
cd "$project_dir/repo"

# `gh api graphql` emits real GraphQL JSON pages (one per line of GH_STUB_ROWS, or raw
# GH_STUB_GRAPHQL_JSON) so board.sh's piped `jq --arg owner "$owner"` filter runs for real.
# Every call is appended to $GH_STUB_LOG for the cases to assert on.
cat > "$stub_bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "${GH_STUB_LOG:?}"
if [[ -n ${GH_STUB_NO_SCOPE:-} ]]; then
    echo "gh: Your token has not been granted the required scopes to execute this query. The 'project' scope is required." >&2
    exit 1
fi
case "$1 ${2:-}" in
    "api graphql")
        if [[ "$*" == *"--jq"* ]]; then
            echo "gh-stub: board.sh must not pass --jq to gh api graphql" >&2
            exit 2
        fi
        if [[ -n ${GH_STUB_GRAPHQL_JSON:-} ]]; then
            printf '%s\n' "$GH_STUB_GRAPHQL_JSON"
            exit 0
        fi
        printf '%b\n' "${GH_STUB_ROWS:?}" | while IFS= read -r line; do
            row=${line//$'\t'/$'\x1f'}
            IFS=$'\x1f' read -r r_url r_item r_status r_pnum r_ptitle <<<"$row"
            if [[ -z $r_url ]]; then
                jq -nc '{data:{repository:{issue:null}}}'
            elif [[ -z $r_item ]]; then
                jq -nc --arg u "$r_url" '{data:{repository:{issue:{url:$u,projectItems:{pageInfo:{hasNextPage:false,endCursor:null},nodes:[]}}}}}'
            else
                jq -nc --arg u "$r_url" --arg id "$r_item" --arg st "$r_status" --argjson pn "$r_pnum" \
                    --arg pt "$r_ptitle" --arg ow "${GH_STUB_ROW_OWNER:-acme}" \
                    '{data:{repository:{issue:{url:$u,projectItems:{pageInfo:{hasNextPage:false,endCursor:null},nodes:[{
                        id:$id,
                        project:{number:$pn,title:$pt,owner:{login:$ow}},
                        fieldValueByName:(if $st == "" then null else {name:$st} end)
                    }]}}}}}'
            fi
        done ;;
    # Answers per project: #2 has the five real options, #1 the same, #9 lacks "In review".
    "project field-list")
        if [[ -n ${GH_STUB_FIELDS_FAIL:-} && $3 == "$GH_STUB_FIELDS_FAIL" ]]; then
            echo "gh: GraphQL: Could not resolve to a ProjectV2" >&2
            exit 1
        fi
        case $3 in
            2|1|3) printf 'F%s\tO_BACKLOG\tBacklog\nF%s\tO_READY\tReady\nF%s\tO_PROG\tIn progress\nF%s\tO_REVIEW\tIn review\nF%s\tO_DONE\tDone\n' "$3" "$3" "$3" "$3" "$3" ;;
            9) printf 'F9\tO_TODO\tTodo\nF9\tO_DOING\tDoing\n' ;;
        esac ;;
    "project item-add")
        if [[ -n ${GH_STUB_ADD_FAILS:-} && $3 == "$GH_STUB_ADD_FAILS" ]]; then
            echo "gh: could not resolve to a Project" >&2
            exit 1
        fi
        echo ITEM_NEW ;;
    "project view")
        if [[ -n ${GH_STUB_VIEW_FAILS:-} && $3 == "$GH_STUB_VIEW_FAILS" && $* == *"--jq .title"* ]]; then
            echo "gh: GraphQL: view failed" >&2
            exit 1
        fi
        echo "PROJ_$3" ;;
    "project item-edit")
        if [[ -n ${GH_STUB_EDIT_FAILS:-} && $* == *"--project-id $GH_STUB_EDIT_FAILS "* ]]; then
            echo "gh: GraphQL: Resource not accessible" >&2
            exit 1
        fi
        echo '{}' ;;
    "project item-delete")
        if [[ -n ${GH_STUB_DELETE_FAILS:-} && $3 == "$GH_STUB_DELETE_FAILS" ]]; then
            echo "gh: could not delete" >&2
            exit 1
        fi
        echo '{}' ;;
    *) echo "unexpected gh call: $*" >&2; exit 2 ;;
esac
STUB
chmod +x "$stub_bin/gh"
export PATH="$stub_bin:$PATH"

url=https://github.com/acme/widgets/issues/7
fail() { echo "FAIL: $1" >&2; exit 1; }
run() {
    export GH_STUB_LOG=$stub_bin/log
    : > "$GH_STUB_LOG"
    out=$(bash "$script" "$@" 2>"$stub_bin/err") && rc=0 || rc=$?
    err=$(cat "$stub_bin/err")
}

# One row per project item: url, item id, status, project number, project title.
P2="$url\tITEM_2\tReady\t2\tAcme - Kanban"
P1="$url\tITEM_1\tReady\t1\tAcme - Feature Tracker"

GH_STUB_ROWS="$url\tITEM_2\tReady\t2\tAcme - Kanban\n$url\tITEM_1\tBacklog\t1\tAcme - Feature Tracker" run status 7
[[ $rc -eq 0 && $out == Ready ]] || fail "status reads the gate project (#2), not #1: rc=$rc out=$out"

GH_STUB_ROWS="$P2\n$url\tITEM_1\tBacklog\t1\tAcme - Feature Tracker" run status 7
[[ $err == *"board.sh: #7 differs across boards — #1 Backlog, #2 Ready"* ]] || fail "status notes drift between the boards: err=$err"
[[ $out == Ready ]] || fail "...and still answers from #2: out=$out"

GH_STUB_ROWS="$P2\n$P1" run status 7
[[ -z $err ]] || fail "status says nothing when the boards agree: err=$err"

GH_STUB_ROWS="$P2" run status 7
[[ -z $err ]] || fail "an issue missing from #1 is not a difference: err=$err"

GH_STUB_ROWS="$P1" run status 7
[[ $rc -eq 0 && $out == none ]] || fail "status is none when the issue is only on another project: out=$out"

GH_STUB_ROWS="$url\tITEM_2\tIn progress\t2\tAcme - Kanban" run status '#7'
[[ $rc -eq 0 && $out == "In progress" ]] || fail "status with a # and a space in the option: rc=$rc out=$out"

GH_STUB_ROWS="$url\t\t\t\t" run status 7
[[ $rc -eq 0 && $out == none ]] || fail "status off the board: rc=$rc out=$out"

GH_STUB_ROWS="$url\tITEM_2\t\t2\tAcme - Kanban" run status 7
[[ $rc -eq 0 && $out == unset ]] || fail "status on the board with no Status: rc=$rc out=$out"

GH_STUB_ROWS="\t\t\t\t" run status 7
[[ $rc -ne 0 && $err == *"no issue #7"* ]] || fail "status of a missing issue: rc=$rc err=$err"

GH_STUB_ROWS="$url\t\t\t\t" run set 7 Ready
[[ $rc -eq 0 ]] || fail "set off the board: rc=$rc err=$err"
grep -q "^project item-add 2 --owner acme --url $url" "$GH_STUB_LOG" || fail "an issue on no project is added to #2"
grep -q -- "item-edit --id ITEM_NEW --project-id PROJ_2 --field-id F2 --single-select-option-id O_READY" "$GH_STUB_LOG" ||
    fail "...and set there"

GH_STUB_ROWS="$P1" run set 7 "In progress"
[[ $rc -eq 0 && $out == *"(not on the board) → In progress on #2"* ]] || fail "set on #1 only: rc=$rc out=$out err=$err"
grep -q "^project item-add 2 --owner acme --url $url" "$GH_STUB_LOG" || fail "an issue only on #1 is added to #2"
grep -q -- "item-edit --id ITEM_NEW --project-id PROJ_2 --field-id F2 --single-select-option-id O_PROG" "$GH_STUB_LOG" || fail "...and set on #2"
grep -q -- "item-edit --id ITEM_1 --project-id PROJ_1 --field-id F1 --single-select-option-id O_PROG" "$GH_STUB_LOG" || fail "...and still on #1"

GH_STUB_ROWS="$url\tITEM_2\t\t2\tAcme - Kanban" run set 7 Ready
[[ $out == *"(unset) → Ready on #2"* ]] || fail "an item with no Status prints (unset): $out"

GH_STUB_ROWS="$P2" run set 7 "In progress"
[[ $rc -eq 0 && $out == *"Ready → In progress on #2 Acme - Kanban"* ]] || fail "set on the board: rc=$rc out=$out"
! grep -q "item-add 2" "$GH_STUB_LOG" || fail "set on the board added the issue to #2 again"
grep -q -- "item-edit --id ITEM_2 --project-id PROJ_2 --field-id F2 --single-select-option-id O_PROG" "$GH_STUB_LOG" ||
    fail "set on the board did not edit the existing item to In progress"

GH_STUB_ROWS="$P2\n$P1" run set 7 "In progress"
! grep -q "item-add" "$GH_STUB_LOG" || fail "set on both boards added the issue again"
[[ $rc -eq 0 ]] || fail "set on two projects: rc=$rc err=$err"
grep -q -- "item-edit --id ITEM_2 --project-id PROJ_2 --field-id F2 --single-select-option-id O_PROG" "$GH_STUB_LOG" || fail "set did not write #2"
grep -q -- "item-edit --id ITEM_1 --project-id PROJ_1 --field-id F1 --single-select-option-id O_PROG" "$GH_STUB_LOG" || fail "set did not write #1"
[[ $out == *"Ready → In progress on #2 Acme - Kanban"* && $out == *"on #1 Acme - Feature Tracker"* ]] || fail "set did not report both projects: $out"

# Both boards are kept in step: an issue on neither is added to both and set on both; one only on
# the Kanban board is added to the Feature Tracker; the pinned project is still the one status reads.
GH_STUB_ROWS="$url\t\t\t\t" run set 7 Ready
grep -q "^project item-add 1 --owner acme --url $url" "$GH_STUB_LOG" || fail "an issue on no board is added to #1"
grep -q "^project item-add 2 --owner acme --url $url" "$GH_STUB_LOG" || fail "an issue on no board is added to #2"
[[ $(grep -c -- "item-edit --id ITEM_NEW" "$GH_STUB_LOG") -eq 2 ]] || fail "an issue on no board is set on both"
grep -q -- "--project-id PROJ_1 --field-id F1" "$GH_STUB_LOG" || fail "...including #1"

GH_STUB_ROWS="$P2" run set 7 "In progress"
grep -q "^project item-add 1 --owner" "$GH_STUB_LOG" || fail "an issue only on #2 is added to #1"
! grep -q "^project item-add 2" "$GH_STUB_LOG" || fail "...and not to #2 again"
grep -q -- "item-edit --id ITEM_NEW --project-id PROJ_1 --field-id F1 --single-select-option-id O_PROG" "$GH_STUB_LOG" || fail "...and set there"
grep -q -- "item-edit --id ITEM_2 --project-id PROJ_2" "$GH_STUB_LOG" || fail "...and on #2"

# #9 is listed here, so it is synced: it lacks the option and is reported, while #2 is written.
printf '%s\n' '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","projects":[2,9],"gateProject":2,"statuses":{}}}' > "$config"
GH_STUB_ROWS="$P2\n$url\tITEM_9\tTodo\t9\tOther" run set 7 "In review"
[[ $rc -eq 0 && $err == *"project #9 Other has no option 'In review' — skipped"* ]] || fail "one project lacks the option: rc=$rc err=$err"
[[ $out == "board.sh: #7 Ready → In review on #2 Acme - Kanban" ]] || fail "...and #2 alone is reported: out=$out"
grep -q -- "item-edit --id ITEM_2" "$GH_STUB_LOG" || fail "the project with the option was not written"
! grep -q -- "item-edit --id ITEM_9" "$GH_STUB_LOG" || fail "the project without the option was written"
printf '%s\n' "$with_board" > "$config"

# The only project the issue is on lacks the option: #9 is both listed and the gate project.
printf '%s\n' '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","projects":[9],"gateProject":9,"statuses":{}}}' > "$config"
GH_STUB_ROWS="$url\tITEM_9\tTodo\t9\tOther" run set 7 Blocked
[[ $rc -ne 0 && $err == *"project #9 Other has no option 'Blocked' — skipped"* ]] || fail "nothing writable names the project: rc=$rc err=$err"
[[ $err == *"no synced project has the option 'Blocked' (it has: Todo, Doing)"* ]] || fail "nothing writable fails naming the options: rc=$rc err=$err"
! grep -q "item-edit" "$GH_STUB_LOG" || fail "nothing writable still edited an item"
printf '%s\n' "$with_board" > "$config"

# A card on a project the config does not list is left exactly as it is, and silently: no write, no
# field lookup, no line on either stream. #9 is listed nowhere.
printf '%s\n' '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","projects":[2],"gateProject":2,"statuses":{}}}' > "$config"
GH_STUB_ROWS="$P2\n$url\tITEM_9\tTodo\t9\tOther" run set 7 "In progress"
[[ $rc -eq 0 && -z $err ]] || fail "an unlisted project is left alone silently: rc=$rc err=$err"
[[ $out == "board.sh: #7 Ready → In progress on #2 Acme - Kanban" ]] || fail "...and only #2 is reported: out=$out"
grep -q -- "^project field-list 2" "$GH_STUB_LOG" || fail "...#2's options are read"
grep -q -- "item-edit --id ITEM_2 --project-id PROJ_2 --field-id F2 --single-select-option-id O_PROG" "$GH_STUB_LOG" || fail "...and #2 is written"
! grep -q "item-add" "$GH_STUB_LOG" || fail "...nothing is added"
! grep -q "field-list 9" "$GH_STUB_LOG" || fail "...no field lookup for the unlisted project"
! grep -q -- "item-edit --id ITEM_9" "$GH_STUB_LOG" || fail "...and its card is not written"

# The gate project is synced even when board.projects does not list it: added, then written.
printf '%s\n' '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","projects":[2],"gateProject":3,"statuses":{}}}' > "$config"
GH_STUB_ROWS="$P2" run set 7 Ready
[[ $rc -eq 0 && -z $err ]] || fail "an unlisted gate project is synced: rc=$rc err=$err"
[[ $out == "board.sh: #7 Ready → Ready on #2 Acme - Kanban"$'\n'"board.sh: #7 (not on the board) → Ready on #3 PROJ_3" ]] || fail "...and both projects are reported: out=$out"
grep -q "^project item-add 3 --owner acme --url $url" "$GH_STUB_LOG" || fail "...the issue is added to the gate project"
grep -q -- "item-edit --id ITEM_NEW --project-id PROJ_3 --field-id F3 --single-select-option-id O_READY" "$GH_STUB_LOG" || fail "...and set there"
grep -q -- "item-edit --id ITEM_2 --project-id PROJ_2 --field-id F2 --single-select-option-id O_READY" "$GH_STUB_LOG" || fail "...and still on #2"
GH_STUB_ROWS="$P2" run status 7
[[ $rc -eq 0 && $out == none ]] || fail "status never adds, so the gate project answers none: rc=$rc out=$out"
! grep -q "item-add" "$GH_STUB_LOG" || fail "status added the issue"
printf '%s\n' "$with_board" > "$config"

# One board's failed add must not stop the other's: #1 refuses the add, #2 still gets it and the
# Status write, stderr names #1, and the exit status is still non-zero.
GH_STUB_ADD_FAILS=1 GH_STUB_ROWS="$url\t\t\t\t" run set 7 Ready
[[ $rc -ne 0 ]] || fail "a failed add must leave the exit status non-zero: rc=$rc"
[[ $err == *"#1"* && $err == *"could not resolve to a Project"* ]] || fail "a failed add names the project and the reason: err=$err"
grep -q "^project item-add 2 --owner" "$GH_STUB_LOG" || fail "a failed add for #1 still adds the issue to #2"
grep -q -- "item-edit --id ITEM_NEW --project-id PROJ_2 --field-id F2 --single-select-option-id O_READY" "$GH_STUB_LOG" ||
    fail "a failed add for #1 still writes the Status on #2"
! grep -q -- "--project-id PROJ_1" "$GH_STUB_LOG" || fail "the project whose add failed was written"

# A failed Status write on #1 must not stop #2's: #1 is listed first, so #2 is written only if the
# loop carries on.
GH_STUB_EDIT_FAILS=PROJ_1 GH_STUB_ROWS="$P1\n$P2" run set 7 "In progress"
[[ $rc -ne 0 ]] || fail "a failed write must leave the exit status non-zero: rc=$rc"
[[ $err == *"#1"* && $err == *"Resource not accessible"* ]] || fail "a failed write names the project and the reason: err=$err"
grep -q -- "item-edit --id ITEM_2 --project-id PROJ_2" "$GH_STUB_LOG" || fail "a failed write on #1 still writes #2"
[[ $out == *"on #2 Acme - Kanban"* ]] || fail "...and reports #2: $out"

# A failed field lookup on #1 must not stop #2's write either: #1 is listed first.
GH_STUB_FIELDS_FAIL=1 GH_STUB_ROWS="$P1\n$P2" run set 7 "In progress"
[[ $rc -ne 0 ]] || fail "a failed field lookup must leave the exit status non-zero: rc=$rc"
[[ $err == *"#1"* && $err == *"Could not resolve to a ProjectV2"* ]] || fail "a failed field lookup names the project and the reason: err=$err"
grep -q -- "item-edit --id ITEM_2 --project-id PROJ_2" "$GH_STUB_LOG" || fail "a failed field lookup on #1 still writes #2"
! grep -q -- "--project-id PROJ_1" "$GH_STUB_LOG" || fail "the project whose field lookup failed was written"

# A project without the option is probed before anything is added to it: no card is created just
# to be skipped.
printf '%s\n' '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","projects":[9],"gateProject":9,"statuses":{}}}' > "$config"
GH_STUB_ROWS="$url\t\t\t\t" run set 7 Blocked
[[ $rc -ne 0 ]] || fail "no-option-no-add: rc=$rc"
[[ $err == *"project #9 PROJ_9 has no option 'Blocked' — skipped"* ]] || fail "no-option-no-add names the project: err=$err"
! grep -q "item-add" "$GH_STUB_LOG" || fail "no-option-no-add added the issue"
! grep -q "item-edit" "$GH_STUB_LOG" || fail "no-option-no-add edited"

# A logical key with no matching option names the config fix; a free-form name does not.
GH_STUB_ROWS="$url\t\t\t\t" run set 7 backlog
[[ $rc -ne 0 && $err == *"no synced project has the option 'Backlog'"* && $err == *"board.statuses.backlog"* ]] ||
    fail "a missing Backlog option names its fix: rc=$rc err=$err"
GH_STUB_ROWS="$url\t\t\t\t" run set 7 Blocked
[[ $err != *"board.statuses"* ]] || fail "a free-form name gets no config hint: err=$err"

printf '%s\n' '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","projects":[2,9],"gateProject":2,"statuses":{}}}' > "$config"
GH_STUB_ROWS="$P2" run set 7 "In progress"
[[ $rc -eq 0 ]] || fail "no-option-keeps-others: rc=$rc err=$err"
! grep -q "item-add 9" "$GH_STUB_LOG" || fail "no-option-keeps-others added to #9"
grep -q -- "item-edit --id ITEM_2" "$GH_STUB_LOG" || fail "no-option-keeps-others did not write #2"
printf '%s\n' "$with_board" > "$config"

# A card this run added is removed again when its write fails; one that was already there is kept.
GH_STUB_EDIT_FAILS=PROJ_1 GH_STUB_ROWS="$url\t\t\t\t" run set 7 Ready
[[ $rc -ne 0 ]] || fail "undo-fresh-add: rc=$rc"
grep -q "project item-delete 1 --owner acme --id ITEM_NEW" "$GH_STUB_LOG" || fail "undo-fresh-add did not remove the card"
! grep -q "item-delete 2" "$GH_STUB_LOG" || fail "undo-fresh-add removed #2's card"
grep -q -- "item-edit .*PROJ_2" "$GH_STUB_LOG" || fail "undo-fresh-add did not write #2"

GH_STUB_EDIT_FAILS=PROJ_1 GH_STUB_ROWS="$P1\n$P2" run set 7 "In progress"
[[ $rc -ne 0 ]] || fail "keep-existing-card: rc=$rc"
! grep -q "item-delete" "$GH_STUB_LOG" || fail "keep-existing-card removed a card it did not add"

GH_STUB_DELETE_FAILS=1 GH_STUB_EDIT_FAILS=PROJ_1 GH_STUB_ROWS="$url\t\t\t\t" run set 7 Ready
[[ $rc -ne 0 && $err == *"remove item ITEM_NEW by hand"* ]] || fail "undo-fails: rc=$rc err=$err"
grep -q "project item-delete 1 --owner acme --id ITEM_NEW" "$GH_STUB_LOG" || fail "undo-fails: item-delete was not called"
[[ $err == *"gh: could not delete"* ]] || fail "undo-fails: the delete's reason is missing: err=$err"

# A project whose title cannot be read says so, not that the add failed.
GH_STUB_VIEW_FAILS=1 GH_STUB_ROWS="$url\t\t\t\t" run set 7 Ready
[[ $rc -eq 1 ]] || fail "title-read-fails: rc=$rc"
[[ $err == *"could not read the title of project #1"* ]] || fail "title-read-fails: err=$err"
[[ $err != *"could not add #7 to project #1"* ]] || fail "title-read-fails blamed the add: err=$err"

# When no project has the option the closing message does not claim the issue is on any of them.
printf '%s\n' '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","projects":[9],"gateProject":9,"statuses":{}}}' > "$config"
GH_STUB_ROWS="$url\t\t\t\t" run set 7 Ready
[[ $rc -ne 0 ]] || fail "no-board-message: rc=$rc"
[[ $err != *"is on has the option"* ]] || fail "no-board-message kept the old wording: err=$err"
[[ $err == *"no synced project has the option 'Ready'"* ]] || fail "no-board-message: err=$err"
printf '%s\n' "$with_board" > "$config"

# With no `statuses` key at all, a logical key still resolves to its default name.
printf '%s\n' '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","projects":[1,2],"gateProject":2}}' > "$config"
GH_STUB_ROWS="$P2" run set 7 inProgress
[[ $rc -eq 0 && $out == *"Ready → In progress on #2"* ]] || fail "statuses-absent: rc=$rc out=$out err=$err"
grep -q -- "item-edit .*O_PROG" "$GH_STUB_LOG" || fail "statuses-absent did not write O_PROG"
printf '%s\n' "$with_board" > "$config"

GH_STUB_ROWS="$P2" run set 7 Blocked
[[ $rc -ne 0 && $err == *"has the option 'Blocked'"* && $err == *"In progress"* ]] || fail "unknown option: rc=$rc err=$err"
! grep -q "item-edit" "$GH_STUB_LOG" || fail "unknown option still edited the item"

GH_STUB_NO_SCOPE=1 GH_STUB_ROWS=x run status 7
[[ $rc -ne 0 && $err == *"gh auth refresh -s project"* ]] || fail "missing scope: rc=$rc err=$err"

run frobnicate 7
[[ $rc -ne 0 && $err == usage* ]] || fail "unknown command: rc=$rc err=$err"

run set 7
[[ $rc -ne 0 && $err == usage* ]] || fail "set with no status: rc=$rc err=$err"
[[ ! -s $GH_STUB_LOG ]] || fail "set with no status called gh"

CLAUDE_CODE_REMOTE=true run set 5
[[ $rc -ne 0 && $err == usage* ]] || fail "set with no status in a web session: rc=$rc err=$err"
[[ ! -s $GH_STUB_LOG ]] || fail "set with no status in a web session called gh"

CLAUDE_CODE_REMOTE=true run status 7
[[ $rc -eq 0 && $out == unavailable ]] || fail "status in a web session: rc=$rc out=$out"
[[ ! -s $GH_STUB_LOG ]] || fail "status in a web session called gh"

CLAUDE_CODE_REMOTE=true run set 7 Ready
[[ $rc -ne 0 && $err == *"move #7 to Ready by hand"* ]] || fail "set in a web session: rc=$rc err=$err"
[[ ! -s $GH_STUB_LOG ]] || fail "set in a web session called gh"

# A project whose board is not configured at all: every verb says so and exits 3, calling no gh.
printf '%s\n' "$without_board" > "$config"
board_reports_not_configured_with_exit_3() {
    local args
    for args in "status 7" "set 7 Ready"; do
        # shellcheck disable=SC2086
        GH_STUB_ROWS=x run $args
        [[ $rc -eq 3 ]] || fail "not configured ($args): rc=$rc"
        [[ $out == "board: not configured" ]] || fail "not configured ($args) prints it on stdout: out=$out err=$err"
        [[ ! -s $GH_STUB_LOG ]] || fail "not configured ($args) called gh"
    done
}
board_reports_not_configured_with_exit_3
printf '%s\n' "$with_board" > "$config"

# Logical status keys in board.statuses map to the project's own option names; a name that is not a
# key passes through untouched (every case above relies on that).
printf '%s\n' '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","projects":[2],"gateProject":2,"statuses":{"inProgress":"In progress"}}}' > "$config"
GH_STUB_ROWS="$P2" run set 7 inProgress
[[ $rc -eq 0 && $out == *"Ready → In progress on #2"* ]] || fail "a logical status resolves to the configured name: rc=$rc out=$out err=$err"
printf '%s\n' "$with_board" > "$config"

# The five conventional keys work with no board.statuses entry at all (with_board's map is empty).
GH_STUB_ROWS="$P2" run set 7 backlog
[[ $rc -eq 0 && $out == *"Ready → Backlog on #2"* ]] || fail "backlog without statuses: rc=$rc out=$out err=$err"
grep -q -- "--single-select-option-id O_BACKLOG" "$GH_STUB_LOG" || fail "backlog did not write O_BACKLOG"
GH_STUB_ROWS="${P2//Ready/Backlog}" run set 7 ready
[[ $rc -eq 0 && $out == *"Backlog → Ready on #2"* ]] || fail "ready without statuses: rc=$rc out=$out err=$err"
grep -q -- "--single-select-option-id O_READY" "$GH_STUB_LOG" || fail "ready did not write O_READY"
# A new issue is on no board; /codeo:issue files it with `set <N> backlog`, which adds it to the gate project.
GH_STUB_ROWS="$url\t\t\t\t" run set 7 backlog
[[ $rc -eq 0 && $out == *"(not on the board) → Backlog on #2"* ]] || fail "backlog off the board: rc=$rc out=$out err=$err"
grep -q "^project item-add 2 --owner acme --url $url" "$GH_STUB_LOG" || fail "backlog off the board: not added to #2"
grep -q -- "--single-select-option-id O_BACKLOG" "$GH_STUB_LOG" || fail "backlog off the board did not write O_BACKLOG"
for pair in "inProgress:In progress:O_PROG" "inReview:In review:O_REVIEW" "done:Done:O_DONE"; do
    IFS=: read -r key name opt <<<"$pair"
    GH_STUB_ROWS="$P2" run set 7 "$key"
    [[ $rc -eq 0 && $out == *"Ready → $name on #2"* ]] || fail "$key without statuses: rc=$rc out=$out err=$err"
    grep -q -- "--single-select-option-id $opt" "$GH_STUB_LOG" || fail "$key did not write $opt"
done

# A configured entry beats the default.
printf '%s\n' '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","projects":[9],"gateProject":9,"statuses":{"inProgress":"Doing"}}}' > "$config"
GH_STUB_ROWS="$url\tITEM_9\tTodo\t9\tOther" run set 7 inProgress
[[ $rc -eq 0 && $out == *"Todo → Doing on #9 Other"* ]] || fail "configured-wins: rc=$rc out=$out err=$err"
grep -q -- "--single-select-option-id O_DOING" "$GH_STUB_LOG" || fail "configured-wins did not write O_DOING"
printf '%s\n' "$with_board" > "$config"

# A board without board.projects is just its gate project, and says nothing about the absent key.
printf '%s\n' '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","board":{"owner":"acme","gateProject":2,"statuses":{}}}' > "$config"
GH_STUB_ROWS="$P2" run set 7 "In progress"
[[ $rc -eq 0 && -z $err ]] || fail "gate-project-only board: rc=$rc err=$err"
GH_STUB_ROWS="$P2" run status 7
[[ $rc -eq 0 && -z $err && $out == Ready ]] || fail "gate-project-only status: rc=$rc err=$err out=$out"
printf '%s\n' "$with_board" > "$config"

# An issue on more than 50 project items: the lookup must follow every page of projectItems.
# The stub answers every call alike, so it cannot page: only the request is proved here, that it
# asks gh to paginate and reads the cursor.
GH_STUB_ROWS="$P2" run status 7
grep -q "api graphql .*--paginate" "$GH_STUB_LOG" || fail "beyond-50: the lookup has no --paginate"
grep -q "endCursor" "$GH_STUB_LOG" || fail "beyond-50: the lookup query does not read endCursor"
# --paginate with a --jq filter prints a blank row for a first page with none of the owner's items,
# then the card's row from the next page; the blank row must not hide the card or add a second one.
for order in "blank-first:$url\t\t\t\t\n$P2" "blank-last:$P2\n$url\t\t\t\t"; do
    rows=${order#*:}
    GH_STUB_ROWS="$rows" run status 7
    [[ $rc -eq 0 && $out == Ready ]] || fail "beyond-50 ${order%%:*}: status rc=$rc err=$err out=$out"
    GH_STUB_ROWS="$rows" run set 7 "In progress"
    [[ $rc -eq 0 && $out == *"Ready → In progress on #2"* ]] || fail "beyond-50 ${order%%:*}: set rc=$rc err=$err out=$out"
    ! grep -q "project item-add 2" "$GH_STUB_LOG" || fail "beyond-50 ${order%%:*}: the card was added a second time"
done

# set --from: the move is refused (rc 4, nothing written) when the gate project's card is not
# where the caller saw it. none / unset stand for "not on the gate project" / "no Status".
GH_STUB_ROWS="$url\tITEM_2\tIn progress\t2\tAcme - Kanban" run set 7 ready --from backlog
[[ $rc -eq 4 && $err == *"board.sh: #7 is In progress, not Backlog — nothing moved"* ]] || fail "from_mismatch: rc=$rc err=$err"
! grep -q "item-edit" "$GH_STUB_LOG" || fail "from_mismatch still edited an item"
! grep -q "item-add" "$GH_STUB_LOG" || fail "from_mismatch still added an item"

GH_STUB_ROWS="$url\tITEM_2\tBacklog\t2\tAcme - Kanban" run set 7 ready --from backlog
[[ $rc -eq 0 ]] || fail "from_match: rc=$rc err=$err"
grep -q "item-edit" "$GH_STUB_LOG" || fail "from_match did not write"

GH_STUB_ROWS="$url\tITEM_2\tIn review\t2\tAcme - Kanban" run set 7 ready --from inProgress,inReview
[[ $rc -eq 0 ]] || fail "from_list_and_keys: a listed key did not match: rc=$rc err=$err"
grep -q "item-edit" "$GH_STUB_LOG" || fail "from_list_and_keys did not write"
GH_STUB_ROWS="$url\tITEM_2\tIn review\t2\tAcme - Kanban" run set 7 ready --from "Ready,Backlog"
[[ $rc -eq 4 && $err == *"#7 is In review, not Ready, Backlog — nothing moved"* ]] || fail "from_list_and_keys: refusal: rc=$rc err=$err"
! grep -q "item-edit" "$GH_STUB_LOG" || fail "from_list_and_keys refusal still edited"

GH_STUB_ROWS="$url\t\t\t\t" run set 7 ready --from none
[[ $rc -eq 0 ]] || fail "from_none_unset: none: rc=$rc err=$err"
grep -q "item-edit" "$GH_STUB_LOG" || fail "from_none_unset: none did not write"
GH_STUB_ROWS="$url\tITEM_2\t\t2\tAcme - Kanban" run set 7 ready --from unset
[[ $rc -eq 0 ]] || fail "from_none_unset: unset: rc=$rc err=$err"
grep -q "item-edit" "$GH_STUB_LOG" || fail "from_none_unset: unset did not write"
GH_STUB_ROWS="$url\tITEM_2\t\t2\tAcme - Kanban" run set 7 ready --from backlog
[[ $rc -eq 4 && $err == *"#7 is unset, not Backlog"* ]] || fail "from_none_unset: refusal shows unset: rc=$rc err=$err"
GH_STUB_ROWS="$P1" run set 7 ready --from backlog
[[ $rc -eq 4 && $err == *"#7 is none, not Backlog"* ]] || fail "from_none_unset: only on another project is none: rc=$rc err=$err"
! grep -q "item-" "$GH_STUB_LOG" || fail "from_none_unset: a refusal wrote"

for args in "set 7 ready --from" "set 7 ready extra" "status 7 --from x"; do
    # shellcheck disable=SC2086
    GH_STUB_ROWS=x run $args
    [[ $rc -eq 1 && $err == usage* ]] || fail "from_usage ($args): rc=$rc err=$err"
    [[ ! -s $GH_STUB_LOG ]] || fail "from_usage ($args) called gh"
done

CLAUDE_CODE_REMOTE=true run set 7 ready --from backlog
[[ $rc -eq 1 && $err == *"unavailable in a web session"* ]] || fail "from_web: rc=$rc err=$err"
[[ ! -s $GH_STUB_LOG ]] || fail "from_web called gh"

# jq --arg owner filters strictly to board.owner and ignores cards owned by other logins;
# board.sh never passes --jq to gh api graphql.
GH_STUB_GRAPHQL_JSON='{"data":{"repository":{"issue":{"url":"https://github.com/acme/widgets/issues/7","projectItems":{"pageInfo":{"hasNextPage":false,"endCursor":null},"nodes":[{"id":"ITEM_OTHER","project":{"number":2,"title":"Other","owner":{"login":"other-org"}},"fieldValueByName":{"name":"Backlog"}},{"id":"ITEM_ACME","project":{"number":2,"title":"Acme - Kanban","owner":{"login":"acme"}},"fieldValueByName":{"name":"Ready"}}]}}}}}
' run status 7
[[ $rc -eq 0 && $out == Ready ]] || fail "owner_filter: rc=$rc out=$out err=$err"
! grep -q "api graphql.*--jq" "$GH_STUB_LOG" || fail "owner_filter: board.sh still passed --jq to gh api graphql"

# Invalid repo.owner, repo.name, and board.owner (jq injection, traversal, slash) fail before calling gh.
for bad in '.' '..' 'acme") | env | "' 'acme/evil' 'bad owner'; do
    jq --arg v "$bad" '.board.owner = $v' <<<"$with_board" >"$config"
    run status 7
    [[ $rc -eq 1 && $err == *"invalid board.owner"* ]] || fail "bad board.owner ($bad): rc=$rc err=$err"
    [[ ! -s $GH_STUB_LOG ]] || fail "bad board.owner ($bad) still called gh"

    jq --arg v "$bad" '.repo.owner = $v' <<<"$with_board" >"$config"
    run status 7
    [[ $rc -eq 1 && $err == *"invalid repo.owner"* ]] || fail "bad repo.owner ($bad): rc=$rc err=$err"
    [[ ! -s $GH_STUB_LOG ]] || fail "bad repo.owner ($bad) still called gh"

    jq --arg v "$bad" '.repo.name = $v' <<<"$with_board" >"$config"
    run status 7
    [[ $rc -eq 1 && $err == *"invalid repo.name"* ]] || fail "bad repo.name ($bad): rc=$rc err=$err"
    [[ ! -s $GH_STUB_LOG ]] || fail "bad repo.name ($bad) still called gh"
done
printf '%s\n' "$with_board" > "$config"

echo "board.test.sh: all cases passed"
