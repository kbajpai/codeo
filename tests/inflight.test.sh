#!/usr/bin/env bash
# Exercises scripts/inflight.sh against real scratch git repos and a stubbed `gh`: the
# machine-readable --tsv rows (order, --except, empty), and that the human output keeps its shape.
# Touches no real git config and makes no network call — "origin" is a scratch repo reached by a
# local path, and every GitHub call lands on the `gh` stub below.
#
#   inflight.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_src=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

export GIT_AUTHOR_NAME="Inflight Test" GIT_AUTHOR_EMAIL="inflight-test@example.com"
export GIT_COMMITTER_NAME="Inflight Test" GIT_COMMITTER_EMAIL="inflight-test@example.com"

scratch_root=$(mktemp -d)
cleanup() { rm -rf "$scratch_root"; }
trap cleanup EXIT

# No ~/.codeo-secrets here, and no real git config read.
export HOME="$scratch_root/home"
mkdir -p "$HOME"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch_root/xdg"
mkdir -p "$XDG_CONFIG_HOME"

# A stub `gh` for the whole run. It logs "$*" to $GH_STUB_LOG; for `gh api <path>` the method is -X,
# else POST when any -f/-F is present, else GET; --paginate is ignored; the answer is
# $GH_STUB_DIR/<METHOD>_<path with / as _>.json, piped through `jq -r -c <filter>` when the call
# carries -q (as real gh does). A missing file is `{"message":"Not Found"}` on stdout, exit 1 —
# which is also what real gh does for a failed call.
stub_bin="$scratch_root/bin"
stub_dir="$scratch_root/canned"
mkdir -p "$stub_bin" "$stub_dir"
export GH_STUB_DIR="$stub_dir" GH_STUB_LOG="$scratch_root/gh.log"
: > "$GH_STUB_LOG"
cat > "$stub_bin/gh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${GH_STUB_LOG:?}"
[[ ${1:-} == api ]] || { echo '{"message":"Not Found"}'; exit 1; }
shift
method= path= filter= has_field=
while (($#)); do
    case $1 in
        -X) method=$2; shift 2 ;;
        -q) filter=$2; shift 2 ;;
        -f | -F) has_field=1; shift 2 ;;
        --paginate) shift ;;
        *) [[ -z $path ]] && path=$1; shift ;;
    esac
done
[[ -n $method ]] || { [[ -n $has_field ]] && method=POST || method=GET; }
file="$GH_STUB_DIR/${method}_${path//\//_}.json"
if [[ ! -f $file ]]; then echo '{"message":"Not Found"}'; exit 1; fi
if [[ -n $filter ]]; then jq -r -c "$filter" "$file"; else cat "$file"; fi
STUB
chmod +x "$stub_bin/gh"

# The plugin as installed, with github.sh stubbed: `github.sh issue view <N>` answers by calling the
# `gh` stub above for the issue's JSON, so the canned files below stand in for the GitHub API.
plugin="$scratch_root/plugin"
mkdir -p "$plugin"
cp -R "$plugin_src/scripts" "$plugin/scripts"
cp -R "$plugin_src/lib" "$plugin/lib"
cp -R "$plugin_src/.claude-plugin" "$plugin/.claude-plugin"
cat > "$plugin/scripts/github.sh" <<'GHSTUB'
#!/usr/bin/env bash
set -o pipefail
[[ ${1:-} == issue && ${2:-} == view ]] || { echo "github.sh stub: unsupported: $*" >&2; exit 1; }
gh api "repos/o/n/issues/$3" | jq -c '.assignees |= map(.login)'
GHSTUB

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

fresh_repo() {
    local dir
    dir=$(mktemp -d "$scratch_root/repo.XXXXXX")
    git -C "$dir" -c init.defaultBranch="${FR_BASE:-main}" init -q
    # No background maintenance after a push or a commit: it would race a later clone — see
    # claim.test.sh's fresh_origin.
    git -C "$dir" config gc.auto 0
    git -C "$dir" config maintenance.auto false
    git -C "$dir" config receive.autogc false
    echo placeholder > "$dir/README.md"
    git -C "$dir" add README.md
    git -C "$dir" commit -q -m init
    printf '%s' "$dir"
}

# .codeo/<dir>/<step>.md with the given outcome, committed on the origin's current branch.
write_dossier() {
    local origin=$1 dir=$2 step=$3 outcome=$4
    mkdir -p "$origin/.codeo/$dir"
    printf '# %s\n\n## Outcome\n\n%s\n' "$step" "$outcome" > "$origin/.codeo/$dir/$step.md"
    git -C "$origin" add .codeo
    git -C "$origin" commit -q -m "$step $dir"
}

pending='_Pending — written at the hand-off._'

# A clone of the origin with a config (untracked): inflight.sh runs from the clone's top level.
clone_of() {
    local dir
    dir=$(mktemp -d "$scratch_root/clone.XXXXXX")
    git clone -q "$1" "$dir"
    mkdir -p "$dir/.codeo"
    printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"%s"}\n' "${FR_BASE:-main}" > "$dir/.codeo/config.json"
    printf '%s' "$dir"
}

run_inflight() {
    local clone=$1
    shift
    (cd "$clone" && PATH="$stub_bin:$PATH" bash "$plugin/scripts/inflight.sh" "$@" 2>/dev/null)
}

printf '{"number":7,"labels":[],"assignees":[{"login":"alice"}]}' > "$stub_dir/GET_repos_o_n_issues_7.json"
printf '{"number":9,"labels":[],"assignees":[]}' > "$stub_dir/GET_repos_o_n_issues_9.json"
printf '{"number":5,"labels":[],"assignees":[]}' > "$stub_dir/GET_repos_o_n_issues_5.json"

origin=$(fresh_repo)
for b in a b c; do git -C "$origin" branch "feat/$b"; done
git -C "$origin" checkout -q feat/a
write_dossier "$origin" 7 init "Started."
write_dossier "$origin" 7 plan "Planned."
mkdir -p "$origin/src"
echo x > "$origin/src/x.txt"
git -C "$origin" add src
git -C "$origin" commit -q -m "change src"
git -C "$origin" checkout -q feat/b
write_dossier "$origin" done/9 qc "Passed."
write_dossier "$origin" done/9 close "$pending"
git -C "$origin" checkout -q feat/c
write_dossier "$origin" 5 init "$pending"
git -C "$origin" checkout -q main
write_dossier "$origin" done/3 qc "Passed."
git -C "$origin" checkout -q -b feat/d
clone=$(clone_of "$origin")

tab=$'\t'

case_desc="tsv rows"
out=$(run_inflight "$clone" --tsv)
want="7${tab}feat/a${tab}working${tab}plan${tab}alice
9${tab}feat/b${tab}pr-open${tab}qc${tab}
5${tab}feat/c${tab}working${tab}none${tab}"
assert_eq "rows" "$want" "$out"

case_desc="tsv except"
out=$(run_inflight "$clone" --tsv --except 7)
assert_eq "line count" 2 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
assert_eq "no issue 7" 0 "$(printf '%s\n' "$out" | grep -c "^7${tab}" || true)"

case_desc="human output unchanged"
out=$(run_inflight "$clone")
assert_contains "block header" "#7  feat/a" "$out"
assert_contains "assignee" "  assignee:  alice" "$out"
assert_contains "working step" "  step:      plan (working)" "$out"
assert_contains "pr step" "  step:      qc (PR open)" "$out"
assert_contains "no assignee" "  assignee:  none" "$out"

case_desc="human block lists changed files"
out=$(run_inflight "$clone")
assert_contains "changed under #7" "#7  feat/a
  assignee:  alice
  step:      plan (working)
  changed:    src/x.txt" "$out"

case_desc="changed: none for a dossier-only branch"
assert_contains "pr-open branch" "  step:      qc (PR open)
  changed:    none" "$out"

case_desc="--branches rows"
out=$(run_inflight "$clone" --branches)
want="7${tab}feat/a${tab}.codeo/7
9${tab}feat/b${tab}.codeo/done/9
5${tab}feat/c${tab}.codeo/5"
assert_eq "rows" "$want" "$out"
out=$(run_inflight "$clone" --branches --except 7)
assert_eq "except 7" "$(printf '%s\n' "$want" | tail -n 2)" "$out"

case_desc="--branches makes no gh call"
: > "$GH_STUB_LOG"
run_inflight "$clone" --branches > /dev/null
assert_eq "gh log" "" "$(cat "$GH_STUB_LOG")"

case_desc="--branches prints nothing when nothing is in flight"
assert_eq "stdout" "" "$(run_inflight "$(clone_of "$(fresh_repo)")" --branches)"

case_desc="--branches with --tsv is rejected"
rc=0
(cd "$clone" && PATH="$stub_bin:$PATH" bash "$plugin/scripts/inflight.sh" --branches --tsv >/dev/null 2>"$scratch_root/err") || rc=$?
assert_eq "exit" 1 "$rc"
assert_contains "usage" "usage: inflight.sh" "$(cat "$scratch_root/err")"

case_desc="inflight_follows_a_non_main_base_branch"
FR_BASE=trunk
tr_origin=$(fresh_repo)
git -C "$tr_origin" checkout -q -b feat/t
write_dossier "$tr_origin" 7 plan "Planned."
git -C "$tr_origin" checkout -q trunk
tr_clone=$(clone_of "$tr_origin")
FR_BASE=
assert_eq "no main branch anywhere" "" "$(git -C "$tr_clone" branch -a --list '*main')"
out=$(run_inflight "$tr_clone" --tsv)
assert_eq "rows" "7${tab}feat/t${tab}working${tab}plan${tab}alice" "$out"
out=$(run_inflight "$tr_clone" --branches)
assert_eq "branches" "7${tab}feat/t${tab}.codeo/7" "$out"

empty_clone=$(clone_of "$(fresh_repo)")

# A live signal in the origin, in live.sh's message format: a parentless commit on the empty tree.
plant_signal() {
    local origin=$1 issue=$2 machine=$3 user=$4 age=$5 tree sha
    tree=$(git -C "$origin" hash-object -t tree -w /dev/null)
    sha=$(printf 'codeo live signal\n\nissue: %s\nuser: %s\nmachine: %s\nhost: container\nbeat: %s\n' \
        "$issue" "$user" "$machine" "$(($(date +%s) - age))" | git -C "$origin" commit-tree "$tree" -F -)
    git -C "$origin" update-ref "refs/codeo/live/$issue/$user/$machine" "$sha"
}
clear_signals() {
    local ref
    while IFS= read -r ref; do git -C "$1" update-ref -d "$ref"; done \
        < <(git -C "$1" for-each-ref --format='%(refname)' refs/codeo/live/)
}

case_desc="human_block_shows_a_live_session"
plant_signal "$origin" 7 codeo-7 bob 35
out=$(run_inflight "$clone")
block7=$(printf '%s\n' "$out" | awk '/^#/ { p = ($1 == "#7") } p')
assert_contains "live line after changed" "  changed:    src/x.txt
  touched:" "$block7"
assert_contains "live line" "  live:      bob on codeo-7 (container), " "$block7"
assert_contains "age unit" "s ago" "$(grep '^  live: ' <<<"$block7")"
assert_eq "one live line overall" 1 "$(printf '%s\n' "$out" | grep -c '^  live: ')"

case_desc="two_machines_are_two_live_lines"
plant_signal "$origin" 7 laptop carol 150
plant_signal "$origin" 7 codeo-7 bob 40
out=$(run_inflight "$clone")
assert_eq "two lines" 2 "$(printf '%s\n' "$out" | grep -c '^  live: ')"
assert_contains "laptop" "  live:      carol on laptop (container), 2m ago" "$out"

case_desc="an_expired_signal_prints_nothing"
clear_signals "$origin"
plant_signal "$origin" 7 codeo-7 bob 1000
out=$(run_inflight "$clone")
assert_eq "no live line" 0 "$(printf '%s\n' "$out" | grep -c 'live:' || true)"

case_desc="live_survives_a_web_and_a_container_signal_with_equal_labels"
clear_signals "$origin"
plant_signal "$origin" 7 codeo-7 bob 35
web_tree=$(git -C "$origin" hash-object -t tree -w /dev/null)
web_sha=$(printf 'codeo live signal\n\nissue: 7\nuser: dana\nmachine: codeo-7\nhost: web\nbeat: %s\n' "$(($(date +%s) - 20))" |
    git -C "$origin" commit-tree "$web_tree" -F -)
git -C "$origin" update-ref refs/heads/codeo-live/7/dana/codeo-7 "$web_sha"
live_rc=0
out=$(cd "$clone" && PATH="$stub_bin:$PATH" bash "$plugin/scripts/inflight.sh" --live 2>"$scratch_root/err") || live_rc=$?
assert_eq "--live exit" 0 "$live_rc"
assert_eq "--live stderr" "" "$(cat "$scratch_root/err")"
assert_eq "two rows" 2 "$(printf '%s\n' "$out" | grep -c .)"
assert_contains "container row" "7${tab}bob${tab}codeo-7${tab}container" "$out"
assert_contains "web row" "7${tab}dana${tab}codeo-7${tab}web" "$out"
assert_eq "no live: line" 0 "$(grep -c 'live:' "$scratch_root/err" || true)"
git -C "$origin" update-ref -d refs/heads/codeo-live/7/dana/codeo-7

case_desc="a_failed_fetch_prints_unknown_not_stale_refs"
clear_signals "$origin"
plant_signal "$origin" 7 codeo-7 bob 35
run_inflight "$clone" > /dev/null
cp "$plugin/scripts/live.sh" "$scratch_root/live.sh.real"
cat > "$plugin/scripts/live.sh" <<'LIVESTUB'
#!/usr/bin/env bash
case ${1:-} in
    fetch) echo "live: could not fetch — stub" >&2; exit 1 ;;
    list) printf '7\tbob\tcodeo-7\tcontainer\t30\n' ;;
esac
LIVESTUB
out=$(run_inflight "$clone")
assert_eq "unknown once per block" 3 "$(printf '%s\n' "$out" | grep -c "^  live:      unknown (could not fetch the signals)\$")"
assert_eq "no stale signal" 0 "$(printf '%s\n' "$out" | grep -c 'bob on' || true)"
live_rc=0
live_out=$(cd "$clone" && PATH="$stub_bin:$PATH" bash "$plugin/scripts/inflight.sh" --live 2>"$scratch_root/err") || live_rc=$?
assert_eq "--live exit" 1 "$live_rc"
assert_eq "--live stdout" "" "$live_out"
assert_contains "--live reason" "could not fetch" "$(cat "$scratch_root/err")"
cp "$scratch_root/live.sh.real" "$plugin/scripts/live.sh"

case_desc="a_malformed_signal_does_not_hide_the_ones_after_it"
clear_signals "$origin"
plant_raw_signal() { # plant_raw_signal <ref> <issue> <beat>
    local tree sha
    tree=$(git -C "$origin" hash-object -t tree -w /dev/null)
    sha=$(printf 'codeo live signal\n\nissue: %s\nuser: eve\nmachine: bad\nhost: container\nbeat: %s\n' "$2" "$3" |
        git -C "$origin" commit-tree "$tree" -F -)
    git -C "$origin" update-ref "$1" "$sha"
}
plant_signal "$origin" 5 laptop carol 30
plant_raw_signal refs/codeo/live/6/eve/bad 6 "0$(date +%s)"
plant_raw_signal refs/codeo/live/0104/eve/bad 0104 "$(date +%s)"
plant_signal "$origin" 7 codeo-7 bob 35
live_rc=0
out=$(run_inflight "$clone" --live) || live_rc=$?
assert_eq "--live exit" 0 "$live_rc"
assert_eq "both valid lines" 2 "$(printf '%s\n' "$out" | grep -c .)"
assert_contains "issue 5" "5${tab}carol${tab}laptop" "$out"
assert_contains "issue 7" "7${tab}bob${tab}codeo-7" "$out"
assert_eq "none for the bad ones" 0 "$(printf '%s\n' "$out" | grep -c "eve" || true)"
out=$(run_inflight "$clone")
block7=$(printf '%s\n' "$out" | awk '/^#/ { p = ($1 == "#7") } p')
assert_contains "later block keeps its live line" "  live:      bob on codeo-7 (container)" "$block7"

case_desc="live_listing"
clear_signals "$origin"
assert_eq "nothing live" "" "$(run_inflight "$clone" --live)"
plant_signal "$origin" 7 codeo-7 bob 35
plant_signal "$origin" 5 laptop carol 30
out=$(run_inflight "$clone" --live)
assert_eq "line count" 2 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
assert_contains "issue 5 first" "5${tab}carol${tab}laptop${tab}container${tab}" "$(printf '%s\n' "$out" | head -n 1)"
out=$(run_inflight "$clone" --live --except 7)
assert_eq "except 7" 0 "$(printf '%s\n' "$out" | grep -c "^7${tab}" || true)"
assert_eq "issue 5 stays" 1 "$(printf '%s\n' "$out" | grep -c "^5${tab}")"
assert_eq "nothing in flight, nothing live" "" "$(run_inflight "$empty_clone" --live)"

case_desc="live_cannot_be_combined"
for flag in --tsv --branches; do
    rc=0
    (cd "$clone" && PATH="$stub_bin:$PATH" bash "$plugin/scripts/inflight.sh" --live "$flag" >/dev/null 2>"$scratch_root/err") || rc=$?
    assert_eq "exit with $flag" 1 "$rc"
    assert_contains "usage with $flag" "usage: inflight.sh" "$(cat "$scratch_root/err")"
done

case_desc="tsv_and_branches_ignore_the_signals"
out=$(run_inflight "$clone" --tsv)
assert_eq "tsv rows" "7${tab}feat/a${tab}working${tab}plan${tab}alice
9${tab}feat/b${tab}pr-open${tab}qc${tab}
5${tab}feat/c${tab}working${tab}none${tab}" "$out"
out=$(run_inflight "$clone" --branches)
assert_eq "branches rows" "7${tab}feat/a${tab}.codeo/7
9${tab}feat/b${tab}.codeo/done/9
5${tab}feat/c${tab}.codeo/5" "$out"
: > "$GH_STUB_LOG"
run_inflight "$clone" --branches > /dev/null
assert_eq "gh log" "" "$(cat "$GH_STUB_LOG")"
clear_signals "$origin"


case_desc="a claim ref on origin is no workflow"
claim_origin=$(fresh_repo)
claim_tree=$(git -C "$claim_origin" hash-object -t tree /dev/null)
claim_commit=$(git -C "$claim_origin" commit-tree "$claim_tree" -m "codeo-claim #7")
git -C "$claim_origin" update-ref refs/heads/codeo-claim/7 "$claim_commit"
claim_clone=$(clone_of "$claim_origin")
assert_eq "tsv" "" "$(run_inflight "$claim_clone" --tsv)"
assert_eq "branches" "" "$(run_inflight "$claim_clone" --branches)"
assert_eq "human" "inflight: no other workflow in flight" "$(run_inflight "$claim_clone")"

case_desc="tsv empty"
out=$(run_inflight "$empty_clone" --tsv)
assert_eq "stdout" "" "$out"

case_desc="human empty"
out=$(run_inflight "$empty_clone")
assert_eq "stdout" "inflight: no other workflow in flight" "$out"

case_desc="tsv failed assignee lookup fails the whole listing"
origin2=$(fresh_repo)
git -C "$origin2" checkout -q -b feat/z
write_dossier "$origin2" 11 init "Started."
clone2=$(clone_of "$origin2")
tsv_rc=0
tsv_out=$(cd "$clone2" && PATH="$stub_bin:$PATH" bash "$plugin/scripts/inflight.sh" --tsv 2>"$scratch_root/err") || tsv_rc=$?
assert_eq "exit" 1 "$tsv_rc"
assert_eq "stdout" "" "$tsv_out"
assert_contains "stderr" "inflight: assignee lookup for #11 failed" "$(cat "$scratch_root/err")"
out=$(run_inflight "$clone2")
assert_contains "human keeps the fallback" "  assignee:  ?" "$out"

# touched: — a workflow's last-touched date and what it came from. An origin of its own, commits at
# fixed committer dates, and today pinned to 2026-11-17.
raw_dossier() {
    local origin=$1 dir=$2 step=$3 commit_date=$4 body=$5
    mkdir -p "$origin/.codeo/$dir"
    printf '%s\n' "$body" > "$origin/.codeo/$dir/$step.md"
    git -C "$origin" add .codeo
    GIT_COMMITTER_DATE="$commit_date 12:00:00 +0000" git -C "$origin" commit -q -m "$step $dir"
}
touched_branch() { git -C "$1" checkout -q main; git -C "$1" checkout -q -b "$2"; }

for n in 21 22 23 24 25 26; do
    printf '{"number":%s,"labels":[],"assignees":[]}' "$n" > "$stub_dir/GET_repos_o_n_issues_$n.json"
done
t_origin=$(fresh_repo)
touched_branch "$t_origin" feat/t21
raw_dossier "$t_origin" 21 init 2026-11-10 "# init

| Updated | 2026-11-11 |

## Log

- 2026-11-11 — started
- 2026-11-14 — planned"
touched_branch "$t_origin" feat/t22
raw_dossier "$t_origin" done/22 qc 2026-11-10 "# qc

## Log

- 2026-11-13 — checked"
touched_branch "$t_origin" feat/t23
raw_dossier "$t_origin" 23 init 2026-11-16 "# init

| Updated | 2026-11-12 |

## Log

- 2026-11-12 — started"
touched_branch "$t_origin" feat/t24
raw_dossier "$t_origin" 24 plan 2026-11-15 "# plan

| Updated | 2026-11-15 |"
touched_branch "$t_origin" feat/t25
raw_dossier "$t_origin" 25 init 2026-11-09 "# init

| Updated | 2026-13-45 |

## Log

- someday — x"
touched_branch "$t_origin" feat/t26
raw_dossier "$t_origin" 26 init 2026-11-10 "# init

## Log

- 2026-11-20 — from the future"
git -C "$t_origin" checkout -q main
t_clone=$(clone_of "$t_origin")
run_today() { local c=$1; shift; (cd "$c" && CODEO_TODAY=2026-11-17 PATH="$stub_bin:$PATH" bash "$plugin/scripts/inflight.sh" "$@" 2>/dev/null); }
t_out=$(run_today "$t_clone")
t_block() { printf '%s\n' "$t_out" | awk -v h="#$1" '/^#/ { p = ($1 == h) } p'; }

case_desc="touched_takes_the_newest_log_date"
assert_contains "line" "  touched:   2026-11-14 (init.md log), 3 days ago" "$(t_block 21)"

case_desc="touched_prefers_the_tip_when_newer"
assert_contains "line" "  touched:   2026-11-16 (branch tip), 1 days ago" "$(t_block 23)"

case_desc="touched_tie_names_the_dossier"
assert_contains "line" "  touched:   2026-11-15 (plan.md Updated), 2 days ago" "$(t_block 24)"

case_desc="touched_falls_back_to_the_tip"
assert_contains "line" "  touched:   2026-11-09 (branch tip), 8 days ago" "$(t_block 25)"

case_desc="touched_never_negative"
assert_contains "line" "  touched:   2026-11-20 (init.md log), 0 days ago" "$(t_block 26)"

case_desc="touched_reads_an_archived_dossier"
assert_contains "line" "  touched:   2026-11-13 (qc.md log), 4 days ago" "$(t_block 22)"

case_desc="touched_sits_between_changed_and_live"
plant_signal "$t_origin" 21 codeo-21 bob 35
t_out=$(run_today "$t_clone")
assert_eq "order" "changed: touched: live:" "$(t_block 21 | grep -oE '^  (changed|touched|live):' | tr -d ' ' | paste -sd' ' -)"
clear_signals "$t_origin"

case_desc="tsv_and_branches_are_unchanged"
out=$(run_today "$t_clone" --tsv)
assert_eq "tsv has no touched" 0 "$(printf '%s\n' "$out" | grep -c touched || true)"
assert_eq "tsv columns" "5" "$(printf '%s\n' "$out" | head -1 | awk -F'\t' '{print NF}')"
assert_contains "tsv row" "21${tab}feat/t21${tab}working${tab}none${tab}" "$out"
out=$(run_today "$t_clone" --branches)
assert_eq "branches has no touched" 0 "$(printf '%s\n' "$out" | grep -c touched || true)"
assert_eq "branches columns" "3" "$(printf '%s\n' "$out" | head -1 | awk -F'\t' '{print NF}')"
assert_contains "branches row" "22${tab}feat/t22${tab}.codeo/done/22" "$out"

# waits: and verdict: — what a workflow waits on, and qc's last verdict.
for n in 31 32 33 34 35 36 37 38 39 40 91 92; do
    printf '{"number":%s,"labels":[],"assignees":[]}' "$n" > "$stub_dir/GET_repos_o_n_issues_$n.json"
done
w_origin=$(fresh_repo)
w_dossier() { # w_dossier <n> <step> <body> — a new branch per workflow
    touched_branch "$w_origin" "feat/w${1##*/}"
    raw_dossier "$w_origin" "$1" "$2" 2026-11-10 "$3"
}
w_dossier 31 plan '# plan

## Notes

```
### Q8 fenced
**Answer:**
```

## Questions

### Q1 first
**Answer:** yes

### Q2 second
**Answer:**

### Q3 third
**Answer:**   

## Outcome

Done.'
raw_dossier "$w_origin" 31 qc 2026-11-10 "# qc

## Questions

### Q1 gate
**Answer:**

## Outcome

Done."
w_dossier 32 plan "# plan

## Questions

### Q1 pay
**Answer:** Paid only.

## Outcome

Done."
w_dossier 33 plan '# plan

## Questions

```
### Q9 fenced
**Answer:**
```

### Q1 real
**Answer:** ok

## Outcome

Done.'
w_dossier 34 init "# init

## Outcome

Done."
raw_dossier "$w_origin" 34 close 2026-11-10 "# close

## Outcome

### Round 1 — stashed"
w_dossier 35 init "# init

## Outcome

Done."
raw_dossier "$w_origin" 35 close 2026-11-10 "# close

## Outcome

### Round 2 — abandoned"
w_dossier done/36 qc "# qc

## Outcome

Done."
raw_dossier "$w_origin" done/36 close 2026-11-10 "# close

## Outcome

### Round 1 — pull request opened

#42 https://example.com/pull/42"
w_dossier done/91 qc "# qc

## Outcome

Done."
raw_dossier "$w_origin" done/91 close 2026-11-10 "# close

## Outcome

$pending"
w_dossier done/92 qc "# qc

## Outcome

Done."
w_dossier 37 qc '# qc

## Outcome

**Verdict: back to `/codeo:implement`.**'
w_dossier 38 qc '# qc

## Outcome

### Round 1

**Verdict: back to `/codeo:plan`.**

### Round 2

**Verdict: clear — forward to `/codeo:close`.**'
w_dossier 39 qc '# qc

## Outcome

**Verdict: back to `/codeo:implement`.**'
raw_dossier "$w_origin" 39 implement 2026-11-10 "# implement

## Questions

### Q1 which
**Answer:**

## Outcome

Done."
w_dossier 40 init "# init

## Outcome

$pending"
git -C "$w_origin" checkout -q main
w_clone=$(clone_of "$w_origin")
w_out=$(run_today "$w_clone")
w_block() { printf '%s\n' "$w_out" | awk -v h="#$1" '/^#/ { p = ($1 == h) } p'; }

case_desc="waits_on_the_engineer"
assert_contains "line" "  waits:     engineer — plan.md Q2, Q3; qc.md Q1" "$(w_block 31)"

case_desc="waits_answer_on_the_same_line_is_answered"
assert_contains "next step, not engineer" "  waits:     /codeo:implement" "$(w_block 32)"

case_desc="waits_ignores_a_fenced_question"
assert_contains "next step, not engineer" "  waits:     /codeo:implement" "$(w_block 33)"

case_desc="waits_on_a_stash"
assert_contains "line" "  waits:     resume — #34's stash is live" "$(w_block 34)"

case_desc="waits_on_an_abandon"
assert_contains "line" "  waits:     resume — #35 was abandoned on" "$(w_block 35)"

case_desc="waits_on_review_once_the_pr_is_recorded"
assert_contains "line" "  waits:     review — dossier archived" "$(w_block 36)"

case_desc="waits_on_close_before_the_pr_is_recorded"
assert_contains "line" "  waits:     /codeo:close" "$(w_block 91)"
assert_contains "label unchanged" "(PR open)" "$(w_block 91)"

case_desc="waits_on_close_when_close_md_is_missing"
assert_contains "line" "  waits:     /codeo:close" "$(w_block 92)"

case_desc="waits_comments_say_what_they_do"
assert_eq "script header says the archive is not on the base branch" 1 "$(grep -cF 'the archive is not on the base branch yet' "$plugin_src/scripts/inflight.sh" || true)"
assert_eq "script comment says whose archive is not on the base branch" 1 "$(grep -cF 'whose archive is not on the base branch yet' "$plugin_src/scripts/inflight.sh" || true)"
assert_eq "script names the close outcome step-past" 1 "$(grep -cF 'steps past any `close` outcome no earlier rule took' "$plugin_src/scripts/inflight.sh" || true)"
assert_eq "script lost the old header claim" 0 "$(grep -cF '`review — dossier archived` once close has opened its PR' "$plugin_src/scripts/inflight.sh" || true)"
assert_eq "page says the archive is not on the base branch" 1 "$(grep -cF 'the archive is not on the base branch yet' "$plugin_src/docs/handoff.md" || true)"
assert_eq "page lost the old claim" 0 "$(grep -cF 'once `close` has opened its pull request' "$plugin_src/docs/handoff.md" || true)"

case_desc="waits_after_a_send_back"
assert_contains "waits" "  waits:     /codeo:implement" "$(w_block 37)"
assert_contains "verdict" "  verdict:   round 1 — back to /codeo:implement." "$(w_block 37)"

case_desc="verdict_reads_the_last_round"
assert_contains "waits" "  waits:     /codeo:close" "$(w_block 38)"
assert_contains "verdict" "  verdict:   round 2 — clear — forward to /codeo:close." "$(w_block 38)"

case_desc="verdict_shown_under_an_open_question"
assert_contains "waits" "  waits:     engineer — implement.md Q1" "$(w_block 39)"
assert_contains "verdict" "  verdict:   round 1 — back to /codeo:implement." "$(w_block 39)"

case_desc="waits_nothing_known"
assert_contains "line" "  waits:     nothing known" "$(w_block 40)"
assert_eq "no verdict" 0 "$(w_block 40 | grep -c 'verdict:' || true)"

case_desc="waits_and_verdict_sit_between_touched_and_live"
plant_signal "$w_origin" 38 codeo-38 bob 35
w_out=$(run_today "$w_clone")
assert_eq "order" "changed: touched: waits: verdict: live:" "$(w_block 38 | grep -oE '^  (changed|touched|waits|verdict|live):' | tr -d ' ' | paste -sd' ' -)"
clear_signals "$w_origin"

case_desc="tsv_and_branches_carry_no_waits"
out=$(run_today "$w_clone" --tsv)
assert_eq "tsv" 0 "$(printf '%s\n' "$out" | grep -c -e waits -e verdict || true)"

# Fix round: fence kinds, section suffix, strict "clear".
for n in 41 42 43 44; do
    printf '{"number":%s,"labels":[],"assignees":[]}' "$n" > "$stub_dir/GET_repos_o_n_issues_$n.json"
done
w_dossier 41 plan '# plan

## Questions

~~~
### Q9 fenced
**Answer:**
~~~

### Q1 real
**Answer:** ok

## Outcome

Done.'
w_dossier 42 plan '# plan

## Questions

````
```
### Q9 fenced
**Answer:**
````

### Q1 real
**Answer:** ok

## Outcome

Done.'
w_dossier 43 plan '# plan

## Questions (open)

### Q1 real
**Answer:**

# Next

## Outcome

Done.'
w_dossier 44 qc '# qc

## Outcome

**Verdict: clearly fine**'
git -C "$w_origin" checkout -q main
git -C "$w_clone" fetch -q
w_out=$(run_today "$w_clone")

case_desc="waits_ignores_a_tilde_fence"
assert_contains "next step, not engineer" "  waits:     /codeo:implement" "$(w_block 41)"

case_desc="waits_ignores_a_four_backtick_fence_holding_three"
assert_contains "next step, not engineer" "  waits:     /codeo:implement" "$(w_block 42)"

case_desc="waits_reads_a_questions_heading_with_a_suffix"
assert_contains "engineer" "  waits:     engineer — plan.md Q1" "$(w_block 43)"

case_desc="clearly_is_not_clear"
assert_contains "verdict" "  verdict:   round 1 — clearly fine" "$(w_block 44)"
assert_contains "not close" "  waits:     nothing known" "$(w_block 44)"

# Round 2: waits: follows the rounds past qc's verdict; a stash leads; the next step when there is no verdict.
for n in 45 46 47 48 49 50 51 52 53 54 55 56 57 58 59; do
    printf '{"number":%s,"labels":[],"assignees":[]}' "$n" > "$stub_dir/GET_repos_o_n_issues_$n.json"
done
qc_back_plan='# qc

## Outcome

### Round 1

**Verdict: back to `/codeo:plan`.**'
qc_clear_1='# qc

## Outcome

### Round 1

**Verdict: clear — forward to `/codeo:close`.**'
plan_replanned='# plan

## Outcome

### Round 1

First plan.

### Round 2

2026-11-17
(send-back from qc.md round 1)'
close_review='# close

## Outcome

### Round 1

Opened the PR.

### Round 2 — review feedback

`qc round at review: 1`

## Log

- 2026-11-10 — closed round 2'
w_dossier 45 qc "$qc_back_plan"
raw_dossier "$w_origin" 45 plan 2026-11-10 "$plan_replanned"
w_dossier 46 qc "$qc_back_plan"
raw_dossier "$w_origin" 46 plan 2026-11-10 "$plan_replanned"
raw_dossier "$w_origin" 46 implement 2026-11-10 '# implement

## Outcome

### Round 2
(after plan.md round 2)
Built it.'
w_dossier 47 qc '# qc

## Outcome

### Round 1

**Verdict: back to `/codeo:implement`.**'
raw_dossier "$w_origin" 47 implement 2026-11-10 '# implement

## Outcome

### Round 2

(send-back from qc.md round 1)
Fixed.'
w_dossier 48 qc "$qc_clear_1"
raw_dossier "$w_origin" 48 close 2026-11-10 "$close_review"
w_dossier 49 qc "$qc_clear_1"
raw_dossier "$w_origin" 49 close 2026-11-10 "$close_review"
raw_dossier "$w_origin" 49 implement 2026-11-10 '# implement

## Outcome

### Round 2

(send-back from close.md round 2)
Fixed.'
w_dossier 50 qc "$qc_clear_1

### Round 2

**Verdict: clear — forward to \`/codeo:close\`.**"
raw_dossier "$w_origin" 50 close 2026-11-10 "$close_review"
raw_dossier "$w_origin" 50 implement 2026-11-10 '# implement

## Outcome

### Round 2

(send-back from close.md round 2)
Fixed.'
w_dossier 51 close '# close

## Outcome

### Round 1 — conflicts with main

## Log

- 2026-11-10 — closed round 1'
w_dossier 89 close '# close

## Outcome

### Round 1 — base moved

## Log

- 2026-11-10 — closed round 1'
w_dossier 60 close '# close

## Outcome

### Round 1

Opened the PR.

### Round 2 — review feedback

## Log

- 2026-11-10 — qc round at review: 3'
raw_dossier "$w_origin" 60 qc 2026-11-10 "# qc

## Outcome

### Round 1

**Verdict: back to \`/codeo:implement\`.**

### Round 4

**Verdict: clear — forward to \`/codeo:close\`.**"
raw_dossier "$w_origin" 60 implement 2026-11-10 '# implement

## Outcome

### Round 3

(send-back from close.md round 2)
Fixed.'
w_dossier 52 plan "# plan

## Outcome

Planned."
w_dossier 53 implement "# implement

## Outcome

Built."
w_dossier 54 init "# init

## Outcome

Started."
w_dossier 55 init "# init

## Outcome

Started."
raw_dossier "$w_origin" 55 close 2026-11-10 "# close

## Outcome

### Round 1 — stashed"
raw_dossier "$w_origin" 55 plan 2026-11-10 "# plan

## Questions

### Q2 second
**Answer:**

## Outcome

Done."
w_dossier 56 qc "$qc_back_plan"
raw_dossier "$w_origin" 56 plan 2026-11-10 '# plan

## Outcome

### Round 2

see (send-back from qc.md round 1)'
w_dossier 57 qc "$qc_back_plan"
raw_dossier "$w_origin" 57 plan 2026-11-10 '# plan

## Outcome

### Round 2

```
(send-back from qc.md round 1)
```'
w_dossier 58 qc "$qc_back_plan"
raw_dossier "$w_origin" 58 plan 2026-11-10 "$(printf '# plan\r\n\r\n## Outcome\r\n\r\n### Round 2\r\n\r\n   (send-back from qc.md round 1)\r\n')"
w_dossier 59 qc "$qc_back_plan"
raw_dossier "$w_origin" 59 plan 2026-11-10 "$plan_replanned"
raw_dossier "$w_origin" 59 implement 2026-11-10 '# implement

## Outcome

### Round 2

(after plan.md round 20, answering something else)
Built.'
w_dossier 61 qc "$(printf '# qc\r\n\r\n## Outcome\r\n\r\n### Round 1\r\n\r\n**Verdict: clear — forward to\r\n`/codeo:close`.**\r\n')"
git -C "$w_origin" checkout -q main
git -C "$w_clone" fetch -q
w_out=$(run_today "$w_clone")

case_desc="waits_after_a_replan"
assert_contains "plan answered, implement owed" "  waits:     /codeo:implement" "$(w_block 45)"
assert_contains "implement answered, qc owed" "  waits:     /codeo:qc" "$(w_block 46)"

case_desc="waits_after_an_implement_send_back_answered"
assert_contains "line" "  waits:     /codeo:qc" "$(w_block 47)"

case_desc="waits_after_review_feedback"
assert_contains "implement owed" "  waits:     /codeo:implement" "$(w_block 48)"
assert_contains "qc owed" "  waits:     /codeo:qc" "$(w_block 49)"

case_desc="waits_after_review_round_rechecked"
assert_contains "line" "  waits:     /codeo:close" "$(w_block 50)"

case_desc="waits_after_conflicts_with_base"
assert_contains "line" "  waits:     /codeo:implement" "$(w_block 51)"

case_desc="waits_after_base_moved"
assert_contains "line" "  waits:     /codeo:implement" "$(w_block 89)"

case_desc="waits_close_log_is_not_read_as_a_round"
assert_contains "no k, qc owed" "  waits:     /codeo:qc" "$(w_block 60)"

case_desc="verdict_with_crlf"
assert_contains "line" "  verdict:   round 1 — clear — forward to /codeo:close." "$(w_block 61)"
assert_eq "no CR" 0 "$(w_block 61 | grep -c $'\r' || true)"

case_desc="waits_names_the_next_step"
assert_contains "plan" "  waits:     /codeo:implement" "$(w_block 52)"
assert_contains "implement" "  waits:     /codeo:qc" "$(w_block 53)"
assert_contains "init" "  waits:     /codeo:plan" "$(w_block 54)"

case_desc="waits_stash_before_questions"
assert_contains "line" "  waits:     resume — #55's stash is live; engineer — plan.md Q2" "$(w_block 55)"

case_desc="waits_marker_must_start_a_line"
assert_contains "mid-line" "  waits:     /codeo:plan" "$(w_block 56)"
assert_contains "fenced" "  waits:     /codeo:plan" "$(w_block 57)"

case_desc="waits_marker_after_indent_and_crlf"
assert_contains "line" "  waits:     /codeo:implement" "$(w_block 58)"

case_desc="waits_marker_round_is_not_a_prefix_of_another"
assert_contains "round 20 is not round 2" "  waits:     /codeo:implement" "$(w_block 59)"

# touched: — a CRLF log date, and a tie between Updated and the log.
for n in 27 28; do
    printf '{"number":%s,"labels":[],"assignees":[]}' "$n" > "$stub_dir/GET_repos_o_n_issues_$n.json"
done
touched_branch "$t_origin" feat/t27
raw_dossier "$t_origin" 27 init 2026-11-10 "# init

## Log

- 2026-11-15$(printf '\r')"
touched_branch "$t_origin" feat/t28
raw_dossier "$t_origin" 28 plan 2026-11-10 "# plan

| Updated | 2026-11-15 |

## Log

- 2026-11-15 — planned"
git -C "$t_origin" checkout -q main
git -C "$t_clone" fetch -q
t_out=$(run_today "$t_clone")

case_desc="touched_log_date_with_crlf"
assert_contains "line" "  touched:   2026-11-15 (init.md log), 2 days ago" "$(t_block 27)"

case_desc="touched_log_ties_updated"
assert_contains "line" "  touched:   2026-11-15 (plan.md log), 2 days ago" "$(t_block 28)"

# touched: — a branch tip whose committer date does not parse; the dossier dates are still read. The tip
# is dated 2026-11-16, newer than the dossier's Updated row (2026-11-15): with the wrapper applied the
# line reads the dossier, and a parsable tip would read `2026-11-16 (branch tip), 1 days ago` instead.
printf '{"number":29,"labels":[],"assignees":[]}' > "$stub_dir/GET_repos_o_n_issues_29.json"
touched_branch "$t_origin" feat/t29
raw_dossier "$t_origin" 29 plan 2026-11-16 "# plan

| Updated | 2026-11-15 |"
git -C "$t_origin" checkout -q main
git -C "$t_clone" fetch -q
t_real_git=$(command -v git)
t_wrap="$scratch_root/wrapbin"
mkdir -p "$t_wrap"
cat > "$t_wrap/git" <<WRAP
#!/usr/bin/env bash
if [[ "\$*" == *"log -1 --format=%cs"* ]]; then echo not-a-date; else exec "$t_real_git" "\$@"; fi
WRAP
chmod +x "$t_wrap/git"
t_out=$(PATH="$t_wrap:$PATH" run_today "$t_clone")

case_desc="touched_reads_the_dossier_when_the_tip_date_does_not_parse"
assert_contains "line" "  touched:   2026-11-15 (plan.md Updated), 2 days ago" "$(t_block 29)"

# waits: — a spent stash or abandon (resumed) is looked past to the step that is really owed.
for n in 62 63 64 65; do
    printf '{"number":%s,"labels":[],"assignees":[]}' "$n" > "$stub_dir/GET_repos_o_n_issues_$n.json"
done
for n in 62 63 64 65; do
    park=stashed after=stash
    [[ $n == 64 ]] && park=abandoned after=abandon
    started=Started.
    [[ $n == 65 ]] && started='_Pending — written at the hand-off._'
    w_dossier $n init "# init

## Outcome

$started

## Log

- 2026-11-12 — resumed: by alice after the $after of 2026-11-10"
    [[ $n == 63 ]] && raw_dossier "$w_origin" $n plan 2026-11-10 "# plan

## Outcome

Done."
    raw_dossier "$w_origin" $n close 2026-11-10 "# close

## Outcome

### Round 1 — $park"
done
git -C "$w_origin" checkout -q main
git -C "$w_clone" fetch -q
w_out=$(run_today "$w_clone")

case_desc="waits_after_a_resumed_stash_in_planning"
assert_contains "plan owed" "  waits:     /codeo:plan" "$(w_block 62)"
assert_contains "step still says close" "  step:      close (working)" "$(w_block 62)"
case_desc="waits_after_a_resumed_stash_with_a_plan"
assert_contains "implement owed" "  waits:     /codeo:implement" "$(w_block 63)"
case_desc="waits_after_a_resumed_abandon"
assert_contains "plan owed" "  waits:     /codeo:plan" "$(w_block 64)"
case_desc="waits_nothing_known_when_only_the_park_is_finished"
assert_contains "line" "  waits:     nothing known" "$(w_block 65)"

# Version skew (#200): another workflow written by a newer codeo is one stderr line, never a change to stdout.
this_ver=$(jq -r .version "$plugin_src/.claude-plugin/plugin.json")
k_origin=$(fresh_repo)
k_log() { printf '# plan\n\n## Outcome\n\nDone.\n\n## Log\n\n- 2026-11-10 — planned · cost: codeo %s · 3m · model x\n' "$1"; }
k_branch() { # k_branch <n> <stamp|""> [<second-file stamp>]
    touched_branch "$k_origin" "feat/k$1"
    if [[ -n ${2:-} ]]; then
        raw_dossier "$k_origin" "$1" plan 2026-11-10 "$(k_log "$2")"
    else
        raw_dossier "$k_origin" "$1" plan 2026-11-10 "$(printf '# plan\n\n## Outcome\n\nDone.\n\n## Log\n\n- 2026-11-10 — planned\n')"
    fi
    [[ -z ${3:-} ]] || raw_dossier "$k_origin" "$1" qc 2026-11-10 "$(k_log "$3")"
}
for n in 41 42 43 44 45 46; do
    printf '{"number":%s,"labels":[],"assignees":[]}' "$n" > "$stub_dir/GET_repos_o_n_issues_$n.json"
done
k_branch 41 99.0.0
k_branch 42 99.0.0 98.0.0
k_branch 43 0.0.1
k_branch 44 ""
k_branch 45 1.0
# An issue.md ending inside an unclosed fence sorts before the plan: it must not hide the plan's stamp.
k_branch 46 99.0.0
raw_dossier "$k_origin" 46 issue 2026-11-10 "$(printf '# issue\n\n```\nan issue body copied with an unclosed fence\n')"
git -C "$k_origin" checkout -q main
k_clone=$(clone_of "$k_origin")
k_run() { # k_run <outfile> <errfile> args... — stdout and stderr kept apart; prints the exit code
    local o=$1 e=$2 rc=0
    shift 2
    (cd "$k_clone" && CODEO_TODAY=2026-11-17 PATH="$stub_bin:$PATH" bash "$plugin/scripts/inflight.sh" "$@" >"$o" 2>"$e") || rc=$?
    echo "$rc"
}
k_out="$scratch_root/k.out" k_err="$scratch_root/k.err"

case_desc="skew_warns_once_per_workflow_on_stderr_in_every_dossier_mode"
for mode in "" --tsv --branches; do
    # The same run with a plugin newer than every stamp: the stdout and the exit code to compare with.
    jq '.version = "999.0.0"' "$plugin_src/.claude-plugin/plugin.json" > "$plugin/.claude-plugin/plugin.json"
    rc_ref=$(k_run "$scratch_root/k.ref" "$scratch_root/k.referr" $mode)
    cp "$plugin_src/.claude-plugin/plugin.json" "$plugin/.claude-plugin/plugin.json"
    rc=$(k_run "$k_out" "$k_err" $mode)
    assert_eq "exit [$mode]" "$rc_ref" "$rc"
    assert_eq "stdout [$mode]" "$(cat "$scratch_root/k.ref")" "$(cat "$k_out")"
    assert_eq "reference run is silent for readable stamps [$mode]" "" "$(grep 'written by codeo' "$scratch_root/k.referr" | grep -v '#45 ' || true)"
    want="codeo: #41 was written by codeo 99.0.0, this is codeo $this_ver; its footprint may be read wrongly
codeo: #42 was written by codeo 99.0.0, this is codeo $this_ver; its footprint may be read wrongly
codeo: #45 was written by codeo 1.0, this is codeo $this_ver; its footprint may be read wrongly
codeo: #46 was written by codeo 99.0.0, this is codeo $this_ver; its footprint may be read wrongly"
    assert_eq "stderr warnings [$mode]" "$want" "$(grep '^codeo: #' "$k_err" || true)"
done

case_desc="skew_a_development_version_warns_about_nothing"
jq '.version = "1.0.14-dev"' "$plugin_src/.claude-plugin/plugin.json" > "$plugin/.claude-plugin/plugin.json"
for mode in "" --tsv --branches; do
    rc=$(k_run "$k_out" "$k_err" $mode)
    assert_eq "exit [$mode]" 0 "$rc"
    assert_eq "stderr [$mode]" "" "$(grep 'written by codeo' "$k_err" || true)"
done
cp "$plugin_src/.claude-plugin/plugin.json" "$plugin/.claude-plugin/plugin.json"

case_desc="skew_live_prints_no_warning"
rc=$(k_run "$k_out" "$k_err" --live)
assert_eq "stderr" "" "$(grep 'written by codeo' "$k_err" || true)"

case_desc="fetch_fails_is_exit_1_and_one_stderr_line_in_every_dossier_mode"
f_origin=$(fresh_repo)
f_clone=$(clone_of "$f_origin")
git -C "$f_clone" remote set-url origin "$scratch_root/no-such-origin"
for mode in "" --tsv --branches; do
    f_rc=0
    # shellcheck disable=SC2086
    (cd "$f_clone" && PATH="$stub_bin:$PATH" bash "$plugin/scripts/inflight.sh" $mode >"$scratch_root/f.out" 2>"$scratch_root/f.err") || f_rc=$?
    assert_eq "exit [$mode]" 1 "$f_rc"
    assert_eq "stdout [$mode]" "" "$(cat "$scratch_root/f.out")"
    assert_eq "stderr lines [$mode]" 1 "$(wc -l < "$scratch_root/f.err" | tr -d ' ')"
    assert_contains "stderr [$mode]" "inflight: cannot read origin — " "$(cat "$scratch_root/f.err")"
done

case_desc="fetch_fails_live_is_unchanged_and_reports_through_live_sh"
f_rc=0
(cd "$f_clone" && PATH="$stub_bin:$PATH" bash "$plugin/scripts/inflight.sh" --live >"$scratch_root/f.out" 2>"$scratch_root/f.err") || f_rc=$?
assert_eq "no inflight: cannot read origin" "" "$(grep 'inflight: cannot read origin' "$scratch_root/f.err" || true)"

case_desc="single_branch_clone_still_sees_other_workflows"
s_origin=$(fresh_repo)
s_clone=$(mktemp -d "$scratch_root/clone.XXXXXX")
git clone -q --single-branch --branch main "$s_origin" "$s_clone"
mkdir -p "$s_clone/.codeo"
printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}\n' > "$s_clone/.codeo/config.json"
git -C "$s_origin" checkout -q -b feat/solo
write_dossier "$s_origin" 7 init "Started."
git -C "$s_origin" checkout -q main
s_out=$(run_inflight "$s_clone" --tsv --except 99)
assert_contains "names the second branch" "feat/solo" "$s_out"

# No GNU-only forms: with a `date` that refuses -d and a `sed` that refuses /I and -i first on PATH (the
# stubs of tests/portable-helpers.sh, as macOS behaves), touched: and verdict: still print.
# shellcheck source=tests/portable-helpers.sh
source "$plugin_src/tests/portable-helpers.sh"
bsd_dir="$scratch_root/bsd"
make_bsd_stubs "$bsd_dir"
for n in 71 72 73; do
    printf '{"number":%s,"labels":[],"assignees":[]}' "$n" > "$stub_dir/GET_repos_o_n_issues_$n.json"
done
b_origin=$(fresh_repo)
touched_branch "$b_origin" feat/b71
raw_dossier "$b_origin" 71 init 2026-11-10 "# init

| Updated | 2026-11-14 |"
touched_branch "$b_origin" feat/b72
raw_dossier "$b_origin" 72 qc 2026-11-10 "# qc

## Outcome

**VERDICT: Clear** — forward to /codeo:close."
touched_branch "$b_origin" feat/b73
raw_dossier "$b_origin" 73 init 2026-11-10 "# init

| Updated | 2026-02-30 |"
git -C "$b_origin" checkout -q main
b_clone=$(clone_of "$b_origin")
b_err="$scratch_root/b.err"
b_rc=0
b_out=$(cd "$b_clone" && CODEO_TODAY=2026-11-17 PATH="$(bsd_path "$bsd_dir"):$stub_bin:$PATH" bash "$plugin/scripts/inflight.sh" 2>"$b_err") || b_rc=$?
b_block() { printf '%s\n' "$b_out" | awk -v h="#$1" '/^#/ { p = ($1 == h) } p'; }

case_desc="bsd_tools_touched_without_date_d"
assert_eq "exit" 0 "$b_rc"
assert_contains "line" "  touched:   2026-11-14 (init.md Updated), 3 days ago" "$(b_block 71)"

case_desc="bsd_tools_verdict_label_in_any_case"
assert_contains "line" "  verdict:   round 1 — Clear" "$(b_block 72)"
assert_eq "no sed error" 0 "$(grep -c 'sed:' "$b_err" || true)"

case_desc="bsd_tools_impossible_date_is_skipped"
assert_contains "falls back to the tip" "  touched:   2026-11-10 (branch tip), 7 days ago" "$(b_block 73)"
assert_eq "no date error" 0 "$(grep -c 'date:' "$b_err" || true)"

case_desc="changed includes .codeo/config.json and .codeo/overlays/* and verdict ignores fenced code blocks"
cfg_origin=$(fresh_repo)
mkdir -p "$cfg_origin/.codeo/overlays"
printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}\n' > "$cfg_origin/.codeo/config.json"
printf 'base\n' > "$cfg_origin/.codeo/overlays/qc.md"
git -C "$cfg_origin" add .codeo/config.json .codeo/overlays/qc.md
git -C "$cfg_origin" commit -q -m "add config and overlay"
git -C "$cfg_origin" checkout -q -b feat/cfg-ov
printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main","docsDir":"docs"}\n' > "$cfg_origin/.codeo/config.json"
printf 'edited\n' > "$cfg_origin/.codeo/overlays/qc.md"
mkdir -p "$cfg_origin/.codeo/88"
cat > "$cfg_origin/.codeo/88/qc.md" <<'QC'
# Issue #88 — qc

## Outcome

### Round 1

Example quoted verdict in a fence:

```markdown
**Verdict: clear — forward to /codeo:close.**
```

**Verdict: back to `/codeo:implement`.**
QC
git -C "$cfg_origin" add .codeo/config.json .codeo/overlays/qc.md .codeo/88/qc.md
git -C "$cfg_origin" commit -q -m "edit config, overlay, qc"
git -C "$cfg_origin" checkout -q main
cfg_clone=$(clone_of "$cfg_origin")
cfg_out=$(run_inflight "$cfg_clone")
assert_contains "changed includes config.json" ".codeo/config.json" "$cfg_out"
assert_contains "changed includes overlay" ".codeo/overlays/qc.md" "$cfg_out"
assert_contains "verdict ignores fenced clear" "  verdict:   round 1 — back to /codeo:implement." "$cfg_out"

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
