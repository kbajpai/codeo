#!/usr/bin/env bash
# Exercises scripts/lock.sh verify and owner against real scratch git repos with a scratch origin
# and a stub `gh`: the owner, a stranger, a stale checkout after a resume, assignees, the lock's own
# user, a hosted web session, an unreachable or missing origin, legacy locks, and --override.
#
#   lock-verify.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/lock.sh"

export GIT_AUTHOR_NAME="Lock Test" GIT_AUTHOR_EMAIL="lock-test@example.com"
export GIT_COMMITTER_NAME="Lock Test" GIT_COMMITTER_EMAIL="lock-test@example.com"

# Everything scratch — repos, origins, checkout markers, the stub bin — lives under one root, so
# cleanup is one rm regardless of how many cases run. (fresh_repo/fresh_marker below are called
# via `$(...)`, which forks a subshell; a per-call array append there would never reach this
# script's own array, so tracking individual paths does not work here — one shared root does.)
scratch_root=$(mktemp -d)
cleanup() { rm -rf "$scratch_root"; }
trap cleanup EXIT

# A stub `git` ahead of the real one on PATH for the duration of a lock.sh invocation only — never
# during this test's own setup, which uses the real git directly. It logs every `git checkout`
# invocation to $GIT_CHECKOUT_LOG (an existing, initially-empty file) and then always execs the
# real git, so lock.sh's actual behaviour (fetch, checkout, branch state) is untouched — this is a
# marker, not a fake.
stub_bin="$scratch_root/bin"
mkdir -p "$stub_bin"
export REAL_GIT
REAL_GIT=$(command -v git)
cat > "$stub_bin/git" <<'STUB'
#!/usr/bin/env bash
if [[ ${1:-} == checkout ]]; then
    printf '%s\n' "$*" >> "${GIT_CHECKOUT_LOG:?GIT_CHECKOUT_LOG not set}"
fi
# $GIT_STUB_FAIL is a glob over the arguments, deliberately unquoted: a case sets it to make one
# git subcommand fail while everything else still reaches the real git.
if [[ -n ${GIT_STUB_FAIL:-} && "$*" == $GIT_STUB_FAIL ]]; then
    if [[ -n ${GIT_STUB_STDERR:-} ]]; then printf '%s\n' "$GIT_STUB_STDERR" >&2; fi
    exit 1
fi
if [[ ${1:-} == fetch && -n ${GIT_FETCH_LOG:-} ]]; then printf "%s\n" "$*" >> "$GIT_FETCH_LOG"; fi
if [[ ${1:-} == fetch && -n ${GIT_STUB_AFTER_FETCH:-} ]]; then
    "$REAL_GIT" "$@" || exit $?
    eval "$GIT_STUB_AFTER_FETCH"
    exit 0
fi
exec "$REAL_GIT" "$@"
STUB
chmod +x "$stub_bin/git"

# A stub `gh` that answers only `gh api user` (from $GH_STUB_USER, JSON, or FAIL to exit 1) and
# `gh api repos/*/issues/*` (a fixed issue whose assignees are the JSON array of logins in
# $GH_STUB_ASSIGNEES, or FAIL), applying the caller's -q filter with jq as gh does.
cat > "$stub_bin/gh" <<'STUB'
#!/usr/bin/env bash
[[ ${1:-} == api ]] || { echo "gh-stub: only 'gh api' is stubbed, got: $*" >&2; exit 1; }
shift
query=
path=
while [[ $# -gt 0 ]]; do
    case $1 in
        -q) query=$2; shift 2 ;;
        -X|--method|-f|-F) shift 2 ;;
        -*) shift ;;
        *) path=$1; shift ;;
    esac
done
case $path in
    user)
        [[ ${GH_STUB_USER:-} != FAIL ]] || { echo "gh: 403" >&2; exit 1; }
        json=${GH_STUB_USER:-'{"login":"alice","type":"User"}'} ;;
    repos/*/issues/*)
        [[ ${GH_STUB_ASSIGNEES:-} != FAIL ]] || { echo "gh: 500" >&2; exit 1; }
        json=$(jq -nc --argjson a "${GH_STUB_ASSIGNEES:-[]}" \
            '{number:1,title:"t",state:"open",closed_at:null,html_url:"u",body:"",labels:[],assignees:($a|map({login:.}))}') ;;
    *) echo "gh-stub: no answer for $path" >&2; exit 1 ;;
esac
if [[ -n $query ]]; then jq -rc "$query" <<< "$json"; else printf '%s\n' "$json"; fi
STUB
chmod +x "$stub_bin/gh"


# Real git runs with no config of the machine's.
export GIT_CONFIG_GLOBAL="$scratch_root/gitconfig-global" GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch_root/xdg"
mkdir -p "$XDG_CONFIG_HOME"
: > "$GIT_CONFIG_GLOBAL"

# The plugin as installed, with live.sh stubbed: `others` logs its call to $LIVE_STUB_LOG, prints the rows
# of $LIVE_STUB_ROWS (printf %b: \t and \n are escapes) and exits $LIVE_STUB_RC (default 0).
stub_plugin="$scratch_root/stub-plugin"
mkdir -p "$stub_plugin/.claude-plugin"
cp -R "$plugin_root/scripts" "$plugin_root/lib" "$stub_plugin/"
cp "$plugin_root/.claude-plugin/plugin.json" "$stub_plugin/.claude-plugin/plugin.json"
cat > "$stub_plugin/scripts/live.sh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "${LIVE_STUB_LOG:?}"
[[ -z ${LIVE_STUB_ROWS:-} ]] || printf '%b\n' "$LIVE_STUB_ROWS"
exit "${LIVE_STUB_RC:-0}"
STUB
export LIVE_STUB_LOG="$scratch_root/live-stub.log"
: > "$LIVE_STUB_LOG"
script="$stub_plugin/scripts/lock.sh"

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
assert_not_contains() {
    local label=$1 needle=$2 haystack=$3
    if [[ $haystack == *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: did not want substring [$needle] in [$haystack]"
        failures=$((failures + 1))
    fi
}


# A scratch repo with one commit on main, carrying the project config — every case's start.
fresh_repo() {
    local dir
    dir=$(mktemp -d "$scratch_root/repo.XXXXXX")
    git -C "$dir" -c init.defaultBranch=main init -q
    git -C "$dir" config gc.auto 0
    git -C "$dir" config maintenance.auto false
    git -C "$dir" config receive.autogc false
    echo placeholder > "$dir/README.md"
    mkdir -p "$dir/.codeo"
    printf '{"schema":1,"repo":{"owner":"o","name":"n"},"baseBranch":"main"}\n' > "$dir/.codeo/config.json"
    git -C "$dir" add README.md .codeo/config.json
    git -C "$dir" commit -q -m init
    printf '%s' "$dir"
}

# A checkout of issue 38 on feat/x. Args: <owner-line-or-empty> [extra init.md text]. The dossier
# (with an Owner row when given) is pushed to a scratch origin; the clone carries it too.
# Sets $origin and $repo (no subshell, so the caller sees them).
setup() {
    local owner=$1 extra=${2:-}
    origin=$(fresh_repo)
    git -C "$origin" checkout -q -b feat/x
    mkdir -p "$origin/.codeo/38"
    {
        printf '# Init\n\n| Field | Value |\n|---|---|\n| Branch | `feat/x` |\n'
        [[ -z $owner ]] || printf '| Owner | %s |\n' "$owner"
        printf '%s' "$extra"
        printf '\n## Outcome\n\ndone\n'
    } > "$origin/.codeo/38/init.md"
    git -C "$origin" add .codeo
    git -C "$origin" commit -q -m dossier
    git -C "$origin" checkout -q main
    repo=$(mktemp -d "$scratch_root/clone.XXXXXX")
    git clone -q "$origin" "$repo"
    git -C "$repo" checkout -q -b feat/x origin/feat/x
}

# Pushes B's resume line to origin's feat/x AFTER the clone, so the local dossier lacks it.
push_resume() {
    local who=$1
    git -C "$origin" checkout -q feat/x
    printf -- '- 2026-11-27 — resumed: by %s after the stash of 2026-11-26\n' "$who" >> "$origin/.codeo/38/init.md"
    git -C "$origin" commit -q -am "resume by $who"
    git -C "$origin" checkout -q main
}

# Like setup, but the clone is single-branch (main only): origin/feat/x is not a tracked ref.
setup_single() {
    setup "$@"
    repo=$(mktemp -d "$scratch_root/clone.XXXXXX")
    git clone -q --single-branch -b main "$origin" "$repo"
    git -C "$repo" fetch -q origin feat/x
    git -C "$repo" checkout -q -b feat/x FETCH_HEAD
}

# The lock: <user> may be empty for a legacy lock.
write_lock() {
    local user=${1:-}
    printf 'issue:   38\nbranch:  feat/x\nstarted: 2026-11-27\nhost:    local\n%s' "${user:+user:    $user
}" > "$repo/.codeo/active"
}

# Runs verify; sets $out (stdout), $err (stderr) and $rc.
run_verify() {
    local errf="$scratch_root/err"
    rc=0
    out=$(cd "$repo" && PATH="$stub_bin:$PATH" bash "$script" verify "$@" 2>"$errf") || rc=$?
    err=$(cat "$errf")
}
run_owner() {
    (cd "$repo" && PATH="$stub_bin:$PATH" bash "$script" owner "$@" 2>&1)
}
lines() { printf '%s' "$1" | grep -c . || true; }

export GH_STUB_USER='{"login":"alice","type":"User"}'
unset CLAUDE_CODE_REMOTE CODEO_GITHUB_LOGIN GH_STUB_ASSIGNEES || true

case_desc="owner runs verify"
setup alice; write_lock alice
run_verify
assert_eq "exit" 0 "$rc"
assert_contains "stdout" "verified #38 as alice" "$out"

case_desc="B on A's branch"
setup alice; write_lock alice
GH_STUB_USER='{"login":"bob","type":"User"}' run_verify
assert_eq "exit" 1 "$rc"
assert_eq "one line" 1 "$(lines "$err")"
assert_contains "owner" "belongs to alice" "$err"
assert_contains "you" "you are bob" "$err"

case_desc="A's stale checkout after B resumed"
setup alice; write_lock alice
push_resume bob
run_verify
assert_eq "exit" 1 "$rc"
assert_contains "owner" "belongs to bob" "$err"
assert_contains "date" "last resumed 2026-11-27" "$err"

case_desc="stale single-branch clone: pushed dossier says bob"
setup_single alice; write_lock alice
push_resume bob
run_verify
assert_eq "exit" 1 "$rc"
assert_contains "owner" "belongs to bob" "$err"
assert_not_contains "not a miss" "not on origin" "$err"

case_desc="origin has the branch but no dossier: fails closed"
setup_single alice; write_lock alice
git -C "$origin" checkout -q feat/x
git -C "$origin" rm -q -r .codeo/38
git -C "$origin" commit -q -m "drop dossier"
git -C "$origin" checkout -q main
run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "could not check who owns" "$err"

case_desc="assigned to someone else"
setup alice; write_lock alice
GH_STUB_ASSIGNEES='["carol"]' run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "is assigned to" "$err"

case_desc="assignees unreadable"
setup alice; write_lock alice
GH_STUB_ASSIGNEES=FAIL run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "could not check" "$err"

case_desc="lock user differs"
setup alice; write_lock bob
run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "locked by" "$err"

case_desc="unverified_login_is_refused_without_override"
setup carol; write_lock carol
GH_STUB_USER=FAIL CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=carol run_verify
assert_eq "exit" 1 "$rc"
assert_eq "one line" "codeo: carol is not verified (hosted web session) — pass --override with the engineer's words to act as them" "$err"
assert_not_contains "no pass" "verified #38" "$out"

case_desc="unverified_login_passes_with_override"
setup carol; write_lock carol
GH_STUB_USER=FAIL CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=carol run_verify --override "alice says go"
assert_eq "exit" 0 "$rc"
want="- $(date -u +%Y-%m-%d) — override: carol over unverified: \"alice says go\""
assert_eq "one recorded line" 1 "$(grep -cF -- "$want" "$repo/.codeo/38/init.md")"
notes_at=$(grep -n '^## Notes' "$repo/.codeo/38/init.md" | head -n1 | cut -d: -f1)
line_at=$(grep -nF -- "$want" "$repo/.codeo/38/init.md" | head -n1 | cut -d: -f1)
[[ -n $notes_at && -n $line_at && $line_at -gt $notes_at ]] || { echo "FAIL: $case_desc — line not under ## Notes"; failures=$((failures + 1)); }

case_desc="unverified_login_is_not_lifted_when_unreadable"
setup carol; write_lock carol
GH_STUB_USER=FAIL CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=carol GH_STUB_ASSIGNEES=FAIL run_verify --override "alice says go"
assert_eq "exit" 1 "$rc"
assert_contains "msg" "could not check" "$err"
assert_eq "nothing recorded" 0 "$(grep -c 'override:' "$repo/.codeo/38/init.md")"

hosted() { GH_STUB_USER=FAIL CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN="${1:-alice}" run_verify --no-live --recorded-override; }
today_utc=$(date -u +%Y-%m-%d)
rec_line() { printf -- '- %s — override: %s over unverified: "x"\n' "${2:-$today_utc}" "$1"; }

case_desc="recorded_override_carries_for_same_login"
setup alice "$(printf '\n## Notes\n\n'; rec_line alice)"; write_lock alice
before=$(cat "$repo/.codeo/38/init.md")
hosted alice
assert_eq "exit" 0 "$rc"
assert_eq "line" "lock: verified #38 as alice (by recorded override)" "$out"
assert_eq "init.md untouched" "$before" "$(cat "$repo/.codeo/38/init.md")"

case_desc="recorded_override_of_another_login_does_not_carry"
setup alice "$(printf '\n## Notes\n\n'; rec_line bob)"; write_lock alice
hosted alice
assert_eq "exit" 1 "$rc"
assert_contains "msg" "is not verified (hosted web session)" "$err"

case_desc="recorded_override_does_not_lift_owner_refusal"
setup alice "$(printf '\n## Notes\n\n'; rec_line alice)"; write_lock bob
hosted alice
assert_eq "exit" 1 "$rc"
assert_contains "msg" "locked by bob" "$err"

case_desc="recorded_override_without_notes_refuses"
setup alice; write_lock alice
hosted alice
assert_eq "exit" 1 "$rc"
assert_contains "msg" "is not verified (hosted web session)" "$err"

case_desc="recorded_override_local_uncommitted_only_refuses"
setup alice; write_lock alice
printf '\n## Notes\n\n%s\n' "$(rec_line alice)" >> "$repo/.codeo/38/init.md"
hosted alice
assert_eq "uncommitted local override refused" 1 "$rc"
assert_contains "msg" "is not verified (hosted web session)" "$err"

case_desc="recorded_override_expired_or_future_refuses"
setup alice "$(printf '\n## Notes\n\n'; rec_line alice 2020-01-01)"; write_lock alice
hosted alice
assert_eq "expired override refused" 1 "$rc"
assert_contains "expired msg" "is not verified (hosted web session)" "$err"
setup alice "$(printf '\n## Notes\n\n'; rec_line alice 2099-01-01)"; write_lock alice
hosted alice
assert_eq "future override refused" 1 "$rc"
assert_contains "future msg" "is not verified (hosted web session)" "$err"

case_desc="recorded_override_inside_fenced_code_block_refuses"
setup alice "$(printf '\n## Notes\n\n```markdown\n%s\n```\n' "$(rec_line alice)")"; write_lock alice
hosted alice
assert_eq "fenced override refused" 1 "$rc"
assert_contains "fenced msg" "is not verified (hosted web session)" "$err"

case_desc="verified User login still passes"
setup carol; write_lock carol
GH_STUB_USER='{"login":"carol","type":"User"}' run_verify
assert_eq "exit" 0 "$rc"
assert_not_contains "no note" "not independently verified" "$out"

case_desc="web, variable only, lock user differs"
setup carol; write_lock dave
GH_STUB_USER=FAIL CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=carol run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "locked by" "$err"

case_desc="web, variable names someone other than the pushed owner"
setup alice; write_lock mallory
GH_STUB_USER=FAIL CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=mallory run_verify
assert_eq "exit" 1 "$rc"
assert_contains "owner" "belongs to alice" "$err"
assert_contains "you" "you are mallory" "$err"

case_desc="web, owner matches but the issue is assigned to someone else"
setup carol; write_lock carol
GH_STUB_USER=FAIL CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=carol GH_STUB_ASSIGNEES='["dave"]' run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "is assigned to" "$err"

case_desc="web, owner and assignee match"
setup carol; write_lock carol
GH_STUB_USER=FAIL CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=carol GH_STUB_ASSIGNEES='["carol"]' run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "carol is not verified (hosted web session)" "$err"

case_desc="web, mismatch with --override"
setup alice; write_lock mallory
GH_STUB_USER=FAIL CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=mallory run_verify --override "taking over"
assert_eq "exit" 0 "$rc"
assert_eq "one line" 1 "$(grep -c 'override: mallory over alice: "' "$repo/.codeo/38/init.md")"

case_desc="recorded owner who is not an assignee"
setup bob; write_lock bob
GH_STUB_USER='{"login":"bob","type":"User"}' GH_STUB_ASSIGNEES='["alice"]' run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "though you are its recorded owner" "$err"
assert_contains "hint" "assignee-add" "$err"

case_desc="FETCH_HEAD clobbered after the fetch"
setup alice; write_lock alice
GIT_STUB_AFTER_FETCH='"$REAL_GIT" fetch -q origin main' run_verify
assert_eq "exit" 0 "$rc"
(cd "$repo" && git rev-parse --verify -q refs/codeo/verify/feat/x >/dev/null) || { echo "FAIL: $case_desc — private ref missing"; failures=$((failures + 1)); }
setup alice; write_lock alice
push_resume bob
GIT_STUB_AFTER_FETCH='"$REAL_GIT" fetch -q origin main' run_verify
assert_eq "stale exit" 1 "$rc"
assert_contains "owner" "belongs to bob" "$err"

case_desc="refusal date"
setup alice '- 2026-01-02 — resumed: by no login after the stash of 2026-01-01
'; write_lock alice
GH_STUB_USER='{"login":"bob","type":"User"}' run_verify
assert_eq "exit" 1 "$rc"
assert_contains "owner" "belongs to alice (claimed)" "$err"
assert_not_contains "no date" "last resumed" "$err"

case_desc="fetch passes --no-write-fetch-head and targets the private ref"
setup alice; write_lock alice
: > "$scratch_root/fetchlog"
GIT_FETCH_LOG="$scratch_root/fetchlog" run_verify
assert_eq "exit" 0 "$rc"
assert_contains "flag" "--no-write-fetch-head" "$(cat "$scratch_root/fetchlog")"
assert_contains "ref" "+refs/heads/feat/x:refs/codeo/verify/feat/x" "$(cat "$scratch_root/fetchlog")"

case_desc="fetch fails while a stale private ref exists"
setup alice; write_lock alice
git -C "$repo" update-ref refs/codeo/verify/feat/x HEAD
GIT_STUB_FAIL='fetch -q*' run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "could not check who owns #38: cannot reach origin" "$err"

case_desc="a stale parent ref is named with the command that removes it"
setup alice; write_lock alice
git -C "$repo" update-ref refs/codeo/verify/feat HEAD
run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "codeo: could not check who owns #38: the stale private ref refs/codeo/verify/feat is in the way of refs/codeo/verify/feat/x: remove it with git update-ref -d refs/codeo/verify/feat" "$err"
assert_not_contains "not unreachable" "cannot reach origin" "$err"
assert_not_contains "not truncated" "try running" "$err"

case_desc="the removal the message names clears the refusal"
git -C "$repo" update-ref -d refs/codeo/verify/feat
run_verify
assert_eq "exit" 0 "$rc"

case_desc="a stale child ref is named"
setup alice
git -C "$origin" branch -q -m feat/x feat
git -C "$repo" update-ref refs/codeo/verify/feat/x HEAD
printf 'issue:   38\nbranch:  feat\nstarted: 2026-11-27\nhost:    local\nuser:    alice\n' > "$repo/.codeo/active"
run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "codeo: could not check who owns #38: the stale private ref refs/codeo/verify/feat/x is in the way of refs/codeo/verify/feat: remove it with git update-ref -d refs/codeo/verify/feat/x" "$err"
assert_not_contains "not unreachable" "cannot reach origin" "$err"
assert_not_contains "not truncated" "try running" "$err"

case_desc="several stale child refs are all named"
setup alice
git -C "$origin" branch -q -m feat/x feat2
git -C "$repo" update-ref refs/codeo/verify/feat2/y HEAD
git -C "$repo" update-ref refs/codeo/verify/feat2/z HEAD
printf 'issue:   38\nbranch:  feat2\nstarted: 2026-11-27\nhost:    local\nuser:    alice\n' > "$repo/.codeo/active"
run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "codeo: could not check who owns #38: the stale private refs refs/codeo/verify/feat2/y, refs/codeo/verify/feat2/z are in the way of refs/codeo/verify/feat2: remove them with git for-each-ref --format='delete %(refname)' refs/codeo/verify/feat2/ | git update-ref --stdin" "$err"
assert_not_contains "not unreachable" "cannot reach origin" "$err"

case_desc="the one-liner the message names clears the refusal"
git -C "$repo" for-each-ref --format='delete %(refname)' refs/codeo/verify/feat2/ | git -C "$repo" update-ref --stdin
run_verify
assert_eq "exit" 0 "$rc"

case_desc="a deeper branch names its nearest stale prefix"
setup alice
git -C "$origin" branch -q -m feat/x feat/a/b
git -C "$repo" update-ref refs/codeo/verify/feat/a HEAD
printf 'issue:   38\nbranch:  feat/a/b\nstarted: 2026-11-27\nhost:    local\nuser:    alice\n' > "$repo/.codeo/active"
run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "the stale private ref refs/codeo/verify/feat/a is in the way of refs/codeo/verify/feat/a/b: remove it with git update-ref -d refs/codeo/verify/feat/a" "$err"

case_desc="another fetch error does not blame a ref"
setup alice; write_lock alice
git -C "$repo" update-ref refs/codeo/verify/other HEAD
GIT_STUB_FAIL='fetch -q*' GIT_STUB_STDERR=$'fatal: boom\n  second line  ' run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "codeo: could not check who owns #38: the fetch of origin's feat/x failed: fatal: boom second line" "$err"
assert_not_contains "no blame" "stale private ref" "$err"

case_desc="origin unreachable"
setup alice; write_lock alice
rm -rf "$origin"
run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "could not check" "$err"

case_desc="branch never pushed"
setup alice; write_lock alice
git -C "$origin" branch -q -D feat/x
git -C "$repo" remote prune origin >/dev/null 2>&1 || true
run_verify
assert_eq "exit" 0 "$rc"
assert_contains "note" "branch not on origin: read the local dossier" "$out"

case_desc="legacy lock and dossier"
setup ""; write_lock ""
GH_STUB_ASSIGNEES='["alice"]' run_verify
assert_eq "exit" 0 "$rc"
assert_contains "legacy" "legacy" "$out"

case_desc="no owner and no assignee is refused"
setup ""; write_lock ""
GH_STUB_ASSIGNEES='[]' run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "codeo: #38 has no recorded owner and no assignee — run /codeo:init #38 to record one" "$err"

case_desc="no lock"
setup alice
run_verify
assert_eq "exit" 1 "$rc"
assert_contains "msg" "no workflow lock" "$err"

case_desc="override on a refusal"
setup alice; write_lock alice
GH_STUB_USER='{"login":"bob","type":"User"}' run_verify --override "taking over while she is out"
assert_eq "exit" 0 "$rc"
assert_contains "stdout" 'override: bob over alice: "taking over while she is out"' "$out"
init=$(cat "$repo/.codeo/38/init.md")
assert_contains "recorded" 'override: bob over alice: "taking over while she is out"' "$init"
assert_eq "one line" 1 "$(grep -c 'override:' "$repo/.codeo/38/init.md")"
notes_at=$(grep -n '^## Notes' "$repo/.codeo/38/init.md" | cut -d: -f1)
outcome_at=$(grep -n '^## Outcome' "$repo/.codeo/38/init.md" | cut -d: -f1)
[[ -n $notes_at && $notes_at -lt $outcome_at ]] || { echo "FAIL: $case_desc — ## Notes not before ## Outcome"; failures=$((failures + 1)); }
GH_STUB_USER='{"login":"bob","type":"User"}' run_verify
assert_eq "again without override" 1 "$rc"

case_desc="override into an existing ## Notes"
setup alice '
## Notes

- 2026-11-20 — a note
'; write_lock alice
GH_STUB_USER='{"login":"bob","type":"User"}' run_verify --override "urgent"
assert_eq "exit" 0 "$rc"
assert_eq "one notes heading" 1 "$(grep -c '^## Notes' "$repo/.codeo/38/init.md")"
assert_contains "kept" "a note" "$(cat "$repo/.codeo/38/init.md")"
assert_contains "added" 'override: bob over alice: "urgent"' "$(cat "$repo/.codeo/38/init.md")"

case_desc="override that was not needed"
setup alice; write_lock alice
before=$(cat "$repo/.codeo/38/init.md")
run_verify --override "not needed"
assert_eq "exit" 0 "$rc"
assert_eq "unchanged" "$before" "$(cat "$repo/.codeo/38/init.md")"

case_desc="empty override"
setup alice; write_lock alice
GH_STUB_USER='{"login":"bob","type":"User"}' run_verify --override ""
assert_eq "exit" 1 "$rc"
assert_contains "msg" "needs the engineer's words" "$err"
assert_eq "unchanged" 0 "$(grep -c 'override:' "$repo/.codeo/38/init.md")"

case_desc="owner prints the recorded owner after a resume line"
setup alice '- 2026-11-27 — resumed: by bob after the stash of 2026-11-26
'; write_lock alice
assert_eq "owner" bob "$(run_owner)"
assert_eq "owner by number" bob "$(run_owner 38)"

case_desc="owner with no recorded owner"
setup ""; write_lock ""
assert_eq "empty" "" "$(run_owner)"

case_desc="override words that imitate a resume line"
setup alice; write_lock alice
GH_STUB_USER='{"login":"bob","type":"User"}' run_verify --override "x — resumed: by eve after the stash of 2026-01-01"
assert_eq "exit" 0 "$rc"
assert_eq "owner stays alice" alice "$(run_owner)"

case_desc="override words with a newline"
setup alice; write_lock alice
GH_STUB_USER='{"login":"bob","type":"User"}' run_verify --override $'first\r\nsecond'
assert_eq "exit" 0 "$rc"
assert_eq "no stray second line" 0 "$(grep -c '^second' "$repo/.codeo/38/init.md")"
assert_contains "collapsed" 'override: bob over alice: "first second"' "$(cat "$repo/.codeo/38/init.md")"

# --- version skew -------------------------------------------------------------------------------
plugin_version=$(jq -r .version "$plugin_root/.claude-plugin/plugin.json")
# A lock stamped with <version> (the codeo: line goes after host:, before user:).
write_stamped_lock() {
    printf 'issue:   38\nbranch:  feat/x\nstarted: 2026-11-27\nhost:    local\ncodeo: %s\nuser:    alice\n' "$1" > "$repo/.codeo/active"
}
# A dossier file whose Log carries one line stamped <version>.
write_log_stamp() {
    printf '# Plan\n\n## Log\n\n- 2026-11-27 — did X · cost: codeo %s · 3m · model m\n' "$1" > "$repo/.codeo/38/plan.md"
}

case_desc="skew: lock stamped newer"
setup alice; write_stamped_lock 99.0.0
run_verify
assert_eq "exit" 1 "$rc"
assert_eq "one line" 1 "$(lines "$err")"
assert_contains "issue" "#38" "$err"
assert_contains "stamp" "codeo 99.0.0" "$err"
assert_contains "this" "this is codeo $plugin_version" "$err"
assert_contains "docs" "docs/updating.md" "$err"
assert_not_contains "no verified line" "verified" "$out"

case_desc="skew: dossier Log stamped newer, lock unstamped"
setup alice; write_lock alice; write_log_stamp 99.0.0
run_verify
assert_eq "exit" 1 "$rc"
assert_eq "one line" 1 "$(lines "$err")"
assert_contains "stamp" "codeo 99.0.0" "$err"
assert_contains "this" "this is codeo $plugin_version" "$err"

case_desc="skew: equal and older stamps pass"
setup alice; write_stamped_lock "$plugin_version"; write_log_stamp 0.0.1
run_verify
assert_eq "exit equal" 0 "$rc"
assert_eq "stderr empty" "" "$err"
setup alice; write_stamped_lock 0.0.1
run_verify
assert_eq "exit older" 0 "$rc"
assert_eq "stderr empty" "" "$err"

case_desc="skew: a fenced example newer than the plugin is not a stamp"
setup alice; write_lock alice
printf '# Plan\n\n```\ncodeo: 99.0.0\n- 2026-11-27 — x · cost: codeo 99.0.0 · 3m\n```\n' > "$repo/.codeo/38/plan.md"
run_verify
assert_eq "exit" 0 "$rc"
assert_eq "stderr empty" "" "$err"
assert_contains "stdout" "verified #38 as alice" "$out"

case_desc="skew: no stamp anywhere (legacy)"
setup alice; write_lock alice
run_verify
assert_eq "exit" 0 "$rc"
assert_eq "stderr empty" "" "$err"
assert_contains "stdout" "verified #38 as alice" "$out"

case_desc="skew: mangled stamp is unreadable"
setup alice; write_lock alice; write_log_stamp 1.0
run_verify
assert_eq "exit" 1 "$rc"
assert_eq "one line" 1 "$(lines "$err")"
assert_contains "unreadable" "cannot read" "$err"
assert_contains "stamp named" "(1.0)" "$err"

case_desc="skew: --override does not lift it"
setup alice; write_stamped_lock 99.0.0
run_verify --override "I am sure"
assert_eq "exit" 1 "$rc"
assert_eq "one line" 1 "$(lines "$err")"
assert_contains "skew line" "codeo 99.0.0" "$err"
assert_eq "no override recorded" 0 "$(grep -c 'override:' "$repo/.codeo/38/init.md")"

case_desc="skew: --override on an ownership refusal plus skew still exits 1"
setup alice; write_stamped_lock 99.0.0
GH_STUB_USER='{"login":"bob","type":"User"}' run_verify --override "I am sure"
assert_eq "exit" 1 "$rc"
assert_eq "one line" 1 "$(lines "$err")"
assert_contains "skew line" "codeo 99.0.0" "$err"
assert_eq "no override recorded" 0 "$(grep -c 'override:' "$repo/.codeo/38/init.md")"

case_desc="skew: ownership refusal wins over skew"
setup alice; write_stamped_lock 99.0.0
GH_STUB_USER='{"login":"bob","type":"User"}' run_verify
assert_eq "exit" 1 "$rc"
assert_eq "one line" 1 "$(lines "$err")"
assert_contains "ownership" "belongs to alice" "$err"
assert_not_contains "no skew" "99.0.0" "$err"

case_desc="skew: CRLF dossier stamps are readable"
setup alice; write_stamped_lock "$plugin_version"
printf '## Log\r\n\r\n- 2026-11-27 — did X · cost: codeo %s · 3m\r\n- 2026-11-27 — did Y · cost: codeo %s\r\n' "$plugin_version" "$plugin_version" > "$repo/.codeo/38/plan.md"
run_verify
assert_eq "exit" 0 "$rc"
assert_eq "stderr empty" "" "$err"

case_desc="skew: prose mentioning the stamp format does not refuse"
setup alice; write_lock alice
printf '# Plan\n\ncodeo: yes\ncodeo: <v>\n\n## Log\n\n- 2026-11-27 — docs: describe `cost: codeo <v> · ` in the log\n- 2026-11-27 — b · cost: codeo yes\n' > "$repo/.codeo/38/plan.md"
run_verify
assert_eq "exit" 0 "$rc"
assert_eq "stderr empty" "" "$err"

case_desc="skew: an unclosed fence in issue.md does not hide a newer Log stamp in plan.md"
setup alice; write_lock alice; write_log_stamp 99.0.0
printf '# Issue\n\n```\nan issue body copied with an unclosed fence\n' > "$repo/.codeo/38/issue.md"
run_verify
assert_eq "exit" 1 "$rc"
assert_eq "one line" 1 "$(lines "$err")"
assert_contains "stamp" "codeo 99.0.0" "$err"

case_desc="skew: codeo: lines in dossier text outside the Log are not stamps"
setup alice; write_lock alice
printf '# Issue\n\ncodeo: 2.x\ncodeo: 9.9.9\n\n## Notes\n\n- 2026-11-27 — x · cost: codeo 9.9.9 · 3m\n' > "$repo/.codeo/38/issue.md"
run_verify
assert_eq "exit" 0 "$rc"
assert_eq "stderr empty" "" "$err"

# The dossier /codeo:close archives lives under done/<N>/; its stamps count too.
archive_dossier() { mkdir -p "$repo/.codeo/done"; mv "$repo/.codeo/38" "$repo/.codeo/done/38"; }

case_desc="skew: archived dossier stamped newer, live dossier absent"
setup alice; write_lock alice; write_log_stamp 99.0.0; archive_dossier
run_verify
assert_eq "exit" 1 "$rc"
assert_eq "one line" 1 "$(lines "$err")"
assert_contains "issue" "#38 was last written by codeo 99.0.0, this is codeo $plugin_version" "$err"

case_desc="skew: archived dossier stamped equal or older passes"
setup alice; write_lock alice; write_log_stamp "$plugin_version"; archive_dossier
run_verify
assert_eq "exit equal" 0 "$rc"
assert_eq "stderr empty" "" "$err"
setup alice; write_lock alice; write_log_stamp 0.0.1; archive_dossier
run_verify
assert_eq "exit older" 0 "$rc"
assert_eq "stderr empty" "" "$err"

case_desc="skew: neither live nor archived dossier passes"
setup alice; write_lock alice; rm -rf "$repo/.codeo/38"
run_verify
assert_eq "exit" 0 "$rc"
assert_eq "stderr empty" "" "$err"

# A development build (a version that is not X.Y.Z) writes no stamp and skips the check, so it
# never refuses its own lock. lock.sh resolves its plugin root from its own location: run a copy.
dev_plugin="$scratch_root/dev-plugin"
mkdir -p "$dev_plugin/.claude-plugin"
cp -R "$stub_plugin/scripts" "$stub_plugin/lib" "$dev_plugin/"
jq '.version = "1.0.14-dev"' "$plugin_root/.claude-plugin/plugin.json" > "$dev_plugin/.claude-plugin/plugin.json"

case_desc="skew: a development version skips the check with a warning and passes a good stamp"
setup alice; write_stamped_lock 1.0.13
script="$dev_plugin/scripts/lock.sh" run_verify
assert_eq "exit" 0 "$rc"
assert_contains "stderr warns skew skipped" "version skew check skipped" "$err"
assert_contains "stdout" "verified #38 as alice" "$out"


# --- another live session ---------------------------------------------------------------------------

confirmed_file() { printf "%s/%s" "$repo" "$(git -C "$repo" rev-parse --git-path codeo-live-confirmed)"; }
live_calls() { grep -c . "$LIVE_STUB_LOG" || true; }
bob_row='bob\tm1\tcontainer\t120'

case_desc="second_session_exit_3_names_it"
setup alice; write_lock alice; : > "$LIVE_STUB_LOG"
before=$(cat "$repo/.codeo/38/init.md")
LIVE_STUB_ROWS=$bob_row run_verify
assert_eq "exit" 3 "$rc"
assert_eq "stdout" "" "$out"
assert_eq "one line" 1 "$(lines "$err")"
assert_contains "line" '#38 is live in another session — bob on m1 (container), 2m ago; ask the engineer, then run verify again with --confirm-live "<their words>"' "$err"
assert_eq "dossier unchanged" "$before" "$(cat "$repo/.codeo/38/init.md")"
assert_eq "asked live.sh others" "others" "$(cat "$LIVE_STUB_LOG")"

case_desc="every second session is named, young ones in seconds"
setup alice; write_lock alice
LIVE_STUB_ROWS='bob\tm1\tcontainer\t120\ncarol\tm2\tweb\t30' run_verify
assert_eq "exit" 3 "$rc"
assert_eq "two lines" 2 "$(lines "$err")"
assert_contains "carol" "carol on m2 (web), 30s ago" "$err"

case_desc="confirm_live_passes_and_records_note"
setup alice; write_lock alice
LIVE_STUB_ROWS=$bob_row run_verify --confirm-live "bob is on the docs; I take the code"
assert_eq "exit" 0 "$rc"
assert_contains "stdout" "verified #38 as alice" "$out"
init=$(cat "$repo/.codeo/38/init.md")
assert_contains "note" 'confirmed: alice alongside bob on m1: "bob is on the docs; I take the code"' "$init"
assert_eq "one line" 1 "$(grep -c 'confirmed:' "$repo/.codeo/38/init.md")"
notes_at=$(grep -n '^## Notes' "$repo/.codeo/38/init.md" | cut -d: -f1)
outcome_at=$(grep -n '^## Outcome' "$repo/.codeo/38/init.md" | cut -d: -f1)
[[ -n $notes_at && $notes_at -lt $outcome_at ]] || { echo "FAIL: $case_desc — ## Notes not before ## Outcome"; failures=$((failures + 1)); }
cf_content=$(cat "$(confirmed_file)")
[[ $cf_content =~ ^38$'\t'bob$'\t'm1$'\t'[0-9]+$ ]] || { echo "FAIL: $case_desc — remembered format: got [$cf_content]"; failures=$((failures + 1)); }

case_desc="confirmed_session_not_asked_again"
LIVE_STUB_ROWS=$bob_row run_verify
assert_eq "exit" 0 "$rc"
assert_eq "stderr" "" "$err"
assert_eq "no second note" 1 "$(grep -c 'confirmed:' "$repo/.codeo/38/init.md")"

case_desc="expired_or_legacy_confirmed_session_asks_again"
printf '38\tbob\tm1\t1000\n' > "$(confirmed_file)"
LIVE_STUB_ROWS=$bob_row run_verify
assert_eq "expired exit 3" 3 "$rc"
assert_contains "expired names bob" "bob on m1" "$err"
printf '38\tbob\tm1\n' > "$(confirmed_file)"
LIVE_STUB_ROWS=$bob_row run_verify
assert_eq "legacy no-ts exit 3" 3 "$rc"
assert_contains "legacy names bob" "bob on m1" "$err"
# Restore fresh confirmation for the next test case (a_new_session_after_confirm_asks_again).
printf '38\tbob\tm1\t%s\n' "$(date -u +%s)" > "$(confirmed_file)"

case_desc="a_new_session_after_confirm_asks_again"
LIVE_STUB_ROWS='bob\tm1\tcontainer\t120\ncarol\tm2\tlocal\t10' run_verify
assert_eq "exit" 3 "$rc"
assert_eq "one line" 1 "$(lines "$err")"
assert_contains "carol" "carol on m2" "$err"
assert_not_contains "not bob" "bob" "$err"

case_desc="confirm_live_needs_words"
setup alice; write_lock alice
LIVE_STUB_ROWS=$bob_row run_verify --confirm-live ""
assert_eq "exit" 1 "$rc"
assert_contains "msg" "--confirm-live needs the engineer's words" "$err"
LIVE_STUB_ROWS=$bob_row run_verify --confirm-live
assert_eq "exit without value" 1 "$rc"

case_desc="no_live_skips_the_check"
setup alice; write_lock alice; : > "$LIVE_STUB_LOG"
LIVE_STUB_ROWS=$bob_row run_verify --no-live
assert_eq "exit" 0 "$rc"
assert_contains "stdout" "verified #38 as alice" "$out"
assert_eq "live.sh not called" 0 "$(live_calls)"

case_desc="unreadable_signal_passes_with_note"
setup alice; write_lock alice
LIVE_STUB_RC=1 run_verify
assert_eq "exit" 0 "$rc"
assert_contains "note" "live signals unreadable" "$out"

case_desc="ownership_refusal_comes_first"
setup alice; write_lock alice; : > "$LIVE_STUB_LOG"
GH_STUB_USER='{"login":"bob","type":"User"}' LIVE_STUB_ROWS='carol\tm9\tlocal\t5' run_verify
assert_eq "exit" 1 "$rc"
assert_contains "owner" "belongs to alice" "$err"
assert_not_contains "no live line" "live in another session" "$err"
assert_eq "live.sh not called" 0 "$(live_calls)"

case_desc="a refused override still never asks about live sessions before the version check"
setup alice; write_lock alice; write_log_stamp 99.0.0; : > "$LIVE_STUB_LOG"
GH_STUB_USER='{"login":"bob","type":"User"}' LIVE_STUB_ROWS=$bob_row run_verify --override "x"
assert_eq "exit" 1 "$rc"
assert_eq "live.sh not called" 0 "$(live_calls)"

case_desc="override_and_confirm_together"
setup alice; write_lock alice
GH_STUB_USER='{"login":"bob","type":"User"}' LIVE_STUB_ROWS='carol\tm9\tlocal\t5' run_verify --override "taking over" --confirm-live "carol knows"
assert_eq "exit" 0 "$rc"
init=$(cat "$repo/.codeo/38/init.md")
assert_contains "override" 'override: bob over alice: "taking over"' "$init"
assert_contains "confirmed" 'confirmed: bob alongside carol on m9: "carol knows"' "$init"
assert_eq "one notes heading" 1 "$(grep -c '^## Notes' "$repo/.codeo/38/init.md")"

case_desc="an override with a live session and no confirm records nothing"
setup alice; write_lock alice
before=$(cat "$repo/.codeo/38/init.md")
GH_STUB_USER='{"login":"bob","type":"User"}' LIVE_STUB_ROWS='carol\tm9\tlocal\t5' run_verify --override "taking over"
assert_eq "exit" 3 "$rc"
assert_eq "dossier unchanged" "$before" "$(cat "$repo/.codeo/38/init.md")"

case_desc="recorded_override_under_another_heading_does_not_count"
setup alice "$(printf '\n## Log\n\n'; rec_line alice)"; write_lock alice
hosted alice
assert_eq "exit" 1 "$rc"
assert_contains "msg" "is not verified (hosted web session)" "$err"

case_desc="recorded_override_does_not_lift_a_version_refusal"
setup alice "$(printf '\n## Notes\n\n'; rec_line alice)"; write_stamped_lock 99.0.0
hosted alice
assert_eq "exit" 1 "$rc"
assert_contains "stamp" "codeo 99.0.0" "$err"
assert_contains "this" "this is codeo $plugin_version" "$err"
assert_not_contains "no pass" "recorded override" "$out"

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
