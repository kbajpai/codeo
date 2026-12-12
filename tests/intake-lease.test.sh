#!/usr/bin/env bash
# Exercises `intake.sh lease` against real scratch git repos, a seeded config and a stubbed `gh`:
# take, wait, release, release-all, check and list; the queue, its grace and right of way; a push
# origin refused, which is never reported as done and leaves nothing on the clone's own branch;
# the configured resource list; the environment hooks (start, preflight, activate, revoke) and the
# order they run in; and the best-effort hooks.onLeaseChange command. Touches no real git config,
# secrets, network or CODEO_GITHUB_LOGIN — "origin" is a scratch repo reached by a local path, HOME
# is a scratch directory, and every GitHub call lands on the stub.
#
#   intake-lease.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
intake="$plugin_root/scripts/intake.sh"
source "$plugin_root/tests/portable-helpers.sh"

export GIT_AUTHOR_NAME="Lease Test" GIT_AUTHOR_EMAIL="lease-test@example.com"
export GIT_COMMITTER_NAME="Lease Test" GIT_COMMITTER_EMAIL="lease-test@example.com"
# No ambient git config: a case never reads the engineer's own.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
unset CODEO_GITHUB_LOGIN CODEO_MACHINE

scratch_root=$(mktemp -d)
cleanup() { rm -rf "$scratch_root"; }
trap cleanup EXIT

export HOME="$scratch_root/home" XDG_CONFIG_HOME="$scratch_root/xdg"
mkdir -p "$HOME" "$XDG_CONFIG_HOME"

# A `gh` that answers `gh api user` with $LEASE_LOGIN (default tester) as a User, or refuses it under
# LEASE_NO_LOGIN=1, and every other call "Not Found" (exit 1).
stub_bin="$scratch_root/bin"
mkdir -p "$stub_bin"
cat > "$stub_bin/gh" <<'STUB'
#!/usr/bin/env bash
if [[ ${1:-} == api && ${2:-} == user && -z ${LEASE_NO_LOGIN:-} ]]; then
    if [[ $* == *" .login"* ]]; then printf "%s\n" "${LEASE_LOGIN:-tester}"; else printf "%s\tUser\n" "${LEASE_LOGIN:-tester}"; fi
    exit 0
fi
echo '{"message":"Not Found"}'
exit 1
STUB
chmod +x "$stub_bin/gh"

# A `git` that is the real one, except that a push made while $LEASE_PUSH_LANDS names an existing
# file lands at origin and then exits 1 once, the file removed: a push whose answer was lost. Its
# directory goes on PATH only for the cases that need it.
lands_git=$(command -v git)
lands_bin="$scratch_root/lands-bin"
mkdir -p "$lands_bin"
cat > "$lands_bin/git" <<STUB
#!/usr/bin/env bash
if [[ \${1:-} == push && -n \${LEASE_PUSH_LANDS:-} && -f \$LEASE_PUSH_LANDS ]]; then
    rm -f "\$LEASE_PUSH_LANDS"
    "$lands_git" "\$@"
    exit 1
fi
exec "$lands_git" "\$@"
STUB
chmod +x "$lands_bin/git"

# The environment hooks: one script, named by its first argument. It logs
# "<hook> #<CODEO_ISSUE> <CODEO_RESOURCE> <published|unpublished> override=<CODEO_OVERRIDE>" to
# $HOOK_LOG, where published says whether origin's intake branch already carries the resource's
# lease. HOOK_FAIL=<hook> makes that hook exit 4 with a reason on stderr; HOOK_REFUSE_AT=<hook> makes
# origin refuse every later push of the intake branch while it runs; HOOK_KILL_AT=<hook>
# sends $HOOK_KILL to the take's own shell.
hook_sh="$scratch_root/hook.sh"
cat > "$hook_sh" <<'HOOK'
#!/usr/bin/env bash
name=$1
if [[ -n ${HOOK_LOG:-} ]]; then
    state=unpublished
    if [[ -n ${HOOK_ORIGIN:-} ]] &&
        git -C "$HOOK_ORIGIN" cat-file -e "codeo/intake:.codeo/intake/leases/${CODEO_RESOURCE//:/_}.md" 2>/dev/null; then
        state=published
    fi
    echo "$name #${CODEO_ISSUE:-} ${CODEO_RESOURCE:-} $state override=${CODEO_OVERRIDE:-}" >> "$HOOK_LOG"
fi
if [[ ${HOOK_REFUSE_AT:-} == "$name" ]]; then
    printf '#!/bin/sh\nexit 1\n' > "$HOOK_ORIGIN/.git/hooks/pre-receive"
    chmod +x "$HOOK_ORIGIN/.git/hooks/pre-receive"
fi
if [[ ${HOOK_KILL_AT:-} == "$name" ]]; then
    # The signal goes to the take's own shell: the topmost process still running intake.sh.
    pid=$PPID
    while grep -q 'scripts/intake\.sh' "/proc/$(awk '{print $4}' "/proc/$pid/stat")/cmdline" 2>/dev/null; do
        pid=$(awk '{print $4}' "/proc/$pid/stat")
    done
    kill -"$HOOK_KILL" "$pid"
    sleep 0.3
fi
if [[ ${HOOK_SLEEP_AT:-} == "$name" ]]; then sleep "${HOOK_SLEEP:-1}"; fi
if [[ ${HOOK_REWRITE_AT:-} == "$name" ]]; then
    # A steal from another checkout, as origin sees it: the lease's checkout: line is rewritten.
    t=$(mktemp -d "${TMPDIR:-/tmp}/rw.XXXXXX")
    git clone -q -b codeo/intake "$HOOK_ORIGIN" "$t"
    lf="$t/.codeo/intake/leases/${CODEO_RESOURCE//:/_}.md"
    sed 's/^checkout:.*/checkout: box-z/' "$lf" > "$lf.tmp" && mv "$lf.tmp" "$lf"
    git -C "$t" commit -qam "rewrite checkout"
    git -C "$t" push -q origin codeo/intake
    rm -rf "$t"
fi
if [[ ${HOOK_FAIL:-} == "$name" ]]; then
    echo "$name: the environment did not answer" >&2
    exit 4
fi
exit 0
HOOK
chmod +x "$hook_sh"

# hooks.onLeaseChange: logs "change #<CODEO_ISSUE> <CODEO_RESOURCE>" to $CHANGE_LOG, prints on
# stdout (which must never reach the caller), and fails under CHANGE_FAILS=1.
change_sh="$scratch_root/change.sh"
cat > "$change_sh" <<'CHANGE'
#!/usr/bin/env bash
echo "change #${CODEO_ISSUE:-} ${CODEO_RESOURCE:-}" >> "$CHANGE_LOG"
echo "this stdout is not the caller's"
if [[ ${CHANGE_FAILS:-0} == 1 ]]; then echo "change: Resource not accessible by integration" >&2; exit 1; fi
exit 0
CHANGE
chmod +x "$change_sh"

export HOOK_LOG="$scratch_root/hook.log" CHANGE_LOG="$scratch_root/change.log"
: > "$HOOK_LOG"
: > "$CHANGE_LOG"

# Configs. $1 for fresh_repo/origin_with is the config.json content.
resources='[{"name":"dev"},{"name":"terraform"},{"name":"postman"},{"name":"slnx"},{"name":"k8s-base"},{"name":"migrations","parameterised":true}]'
resources=$(jq -c '. + [{"name":"skill","paths":["skills/**","tests/*-skill.test.sh"],"parameterised":true}]' <<<"$resources")
config_with() { # <environment JSON or "null"> [onLeaseChange command]
    jq -n --argjson res "$resources" --argjson env "$1" --arg change "${2:-bash '$change_sh'}" '
        {schema: 1, repo: {owner: "o", name: "n"}, baseBranch: "main", resources: $res,
         hooks: {onLeaseChange: $change}}
        + (if $env == null then {} else {environment: $env} end)'
}
env_hooks_json=$(jq -n --arg h "bash '$hook_sh'" \
    '{start: "\($h) start", preflight: "\($h) preflight", activate: "\($h) activate", revoke: "\($h) revoke"}')
default_config=$(config_with "$(jq -n --argjson hooks "$env_hooks_json" '{resource: "dev", hooks: $hooks}')")
no_env_config=$(config_with null)
no_resource_config=$(config_with "$(jq -n --argjson hooks "$env_hooks_json" '{hooks: $hooks}')")

# A copy of the plugin whose lock.sh verify answers $LOCK_VERIFY_RC (default 1) and whose live.sh
# fetch fails under LIVE_FETCH_FAILS=1; every other live.sh verb is the real one.
stub_plugin="$scratch_root/stub-plugin"
mkdir -p "$stub_plugin/.claude-plugin"
cp -R "$plugin_root/scripts" "$plugin_root/lib" "$stub_plugin/"
cp "$plugin_root/.claude-plugin/plugin.json" "$stub_plugin/.claude-plugin/plugin.json"
mv "$stub_plugin/scripts/live.sh" "$stub_plugin/scripts/live-real.sh"
cat > "$stub_plugin/scripts/live.sh" <<'STUB'
#!/usr/bin/env bash
if [[ ${1:-} == fetch && ${LIVE_FETCH_FAILS:-} == 1 ]]; then echo "live: could not fetch — origin said no" >&2; exit 1; fi
exec bash "$(dirname "${BASH_SOURCE[0]}")/live-real.sh" "$@"
STUB
mv "$stub_plugin/scripts/lock.sh" "$stub_plugin/scripts/lock-real.sh"
cat > "$stub_plugin/scripts/lock.sh" <<'STUB'
#!/usr/bin/env bash
[[ ${1:-} == verify ]] || exit 1
if [[ ${LOCK_VERIFY_HOSTED:-} == 1 ]]; then
    # A hosted session: passes only with --recorded-override and a matching line in the dossier.
    if [[ " $* " == *" --recorded-override "* ]] && grep -qE "^- [0-9-]+ — override: ${CODEO_GITHUB_LOGIN:-[^ ]+} over unverified: \"" .codeo/7/init.md 2>/dev/null; then exit 0; fi
    echo "codeo: alice is not verified (hosted web session)" >&2
    exit 1
fi
[[ ${LOCK_VERIFY_RC:-1} == 0 ]] || echo "lock: the verified login is not this issue's owner" >&2
exit "${LOCK_VERIFY_RC:-1}"
STUB
real_intake=$intake
stub_intake="$stub_plugin/scripts/intake.sh"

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
assert_matches() {
    local label=$1 pattern=$2 got=$3
    if [[ ! $got =~ $pattern ]]; then
        echo "FAIL: $case_desc — $label: want match for [$pattern] got [$got]"
        failures=$((failures + 1))
    fi
}

# A scratch repo with the config (and the state directory's ignore file) committed on main.
fresh_repo() {
    local dir
    dir=$(mktemp -d "$scratch_root/repo.XXXXXX")
    git -C "$dir" -c init.defaultBranch=main init -q
    # No background maintenance after a push or a commit: it would race a later clone.
    git -C "$dir" config gc.auto 0
    git -C "$dir" config maintenance.auto false
    git -C "$dir" config receive.autogc false
    echo placeholder > "$dir/README.md"
    mkdir -p "$dir/.codeo"
    printf '%s\n' "${1:-$default_config}" > "$dir/.codeo/config.json"
    printf 'active\nintake/\n' > "$dir/.codeo/.gitignore"
    git -C "$dir" add README.md .codeo
    git -C "$dir" commit -q -m init
    printf '%s' "$dir"
}

# An origin whose codeo/intake branch holds one commit, left back on main.
origin_with() {
    local o
    o=$(fresh_repo "${1:-}")
    git -C "$o" checkout -q --orphan codeo/intake
    git -C "$o" rm -rq --cached .
    mkdir -p "$o/.codeo/intake"
    : > "$o/.codeo/intake/.keep"
    git -C "$o" add -f .codeo/intake/.keep
    git -C "$o" commit -q -m intake
    git -C "$o" checkout -q -f main
    printf '%s' "$o"
}

# A clone of the origin, on main.
clone_of() {
    local dir
    dir=$(mktemp -d "$scratch_root/clone.XXXXXX")
    git clone -q "$1" "$dir"
    printf '%s' "$dir"
}

# Runs intake.sh in <clone>; sets out, err and status, with both logs reset first.
run_full() {
    local clone=$1
    shift
    status=0
    : > "$HOOK_LOG"
    : > "$CHANGE_LOG"
    err_file=$scratch_root/stderr
    # wait and release-all need the issue's verified owner: unless a case says otherwise, this checkout's
    # lock names the issue and the stubbed lock.sh verify passes (LOCK_VERIFY_RC=1 refuses it).
    local bin=$intake rc= saved=
    if [[ ${1:-} == lease && $bin == "$real_intake" ]]; then
        local n=
        case ${2:-} in wait) n=${4:-} ;; release-all) n=${3:-} ;; take | release | steal) [[ ${LOCK_VERIFY_HOSTED:-} == 1 ]] && n=${4:-} ;; esac
        if [[ -n $n && -z ${NO_LOCK:-} ]]; then
            # The case's own lock file, if any, comes back afterwards.
            saved=$scratch_root/active.saved
            rm -f "$saved"
            if [[ -f $clone/.codeo/active ]]; then cp "$clone/.codeo/active" "$saved"; else saved=none; fi
            mkdir -p "$clone/.codeo"
            printf 'issue: %s\n' "$n" > "$clone/.codeo/active"
        fi
        case ${2:-} in wait | release-all) bin=$stub_intake rc=${LOCK_VERIFY_RC:-0} ;; take | release | steal) [[ ${LOCK_VERIFY_HOSTED:-} == 1 ]] && bin=$stub_intake ;; esac
    fi
    out=$(cd "$clone" && CODEO_MACHINE=${CHECKOUT:-box-a} PATH="$stub_bin:$PATH" env ${rc:+LOCK_VERIFY_RC=$rc} bash "$bin" "$@" 2>"$err_file") || status=$?
    err=$(cat "$err_file")
    if [[ -n $saved ]]; then
        if [[ $saved == none ]]; then rm -f "$clone/.codeo/active"; else cp "$saved" "$clone/.codeo/active"; fi
    fi
}
changes() { grep -c '^change' "$CHANGE_LOG" || true; }
hooks_run() { cut -d' ' -f1 "$HOOK_LOG" | paste -sd' ' -; }

# The lease files origin's intake branch holds.
leases_on() { git -C "$1" ls-tree -r --name-only codeo/intake -- .codeo/intake/leases; }
lease_text() { git -C "$o" show "codeo/intake:.codeo/intake/leases/dev.md" 2>/dev/null || true; }

tab=$'\t'
since='[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z'

# --- list -----------------------------------------------------------------------------------------

o=$(origin_with)
c=$(clone_of "$o")

case_desc="tsv empty"
run_full "$c" lease list --tsv
assert_eq "stdout" "" "$out"

case_desc="human empty"
run_full "$c" lease list
assert_eq "stdout" "intake: no leases" "$out"

run_full "$c" lease take dev 7 "deploy #7"
run_full "$c" lease wait dev 9

case_desc="tsv held then waiting"
run_full "$c" lease list --tsv
assert_eq "line count" 2 "$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
assert_matches "held row" "^held${tab}dev${tab}7${tab}tester${tab}${since}${tab}box-a\$" "$(printf '%s\n' "$out" | sed -n 1p)"
assert_matches "waiting row" "^waiting${tab}dev${tab}9${tab}tester${tab}${since}${tab}box-a\$" "$(printf '%s\n' "$out" | sed -n 2p)"

case_desc="human unchanged"
run_full "$c" lease list
assert_contains "held header" "== dev — held" "$out"
assert_contains "held issue" "issue:   #7" "$out"
assert_contains "waiting header" "== dev-9 — waiting" "$out"
assert_contains "waiting issue" "issue:   #9" "$out"

case_desc="no intake branch"
bare_clone=$(clone_of "$(fresh_repo)")
run_full "$bare_clone" lease list --tsv
assert_eq "stdout" "" "$out"

case_desc="unknown list argument"
run_full "$c" lease list --bogus
assert_eq "exit" 1 "$status"
assert_contains "usage on stderr" "usage: intake.sh lease list [--tsv]" "$err"

case_desc="list --tsv with an extra argument"
run_full "$c" lease list --tsv extra
assert_eq "exit" 1 "$status"
assert_contains "usage on stderr" "usage: intake.sh lease list [--tsv]" "$err"

# --- hooks.onLeaseChange after a lease change -----------------------------------------------------

o=$(origin_with)
c=$(clone_of "$o")
for step in "7:take dev 7 deploy" "9:wait dev 9" "7:release dev 7"; do
    case_desc="onLeaseChange runs once after lease ${step#*:}"
    # shellcheck disable=SC2086
    run_full "$c" lease ${step#*:}
    assert_eq "exit" 0 "$status"
    assert_eq "one change" 1 "$(changes)"
    assert_eq "its environment" "change #${step%%:*} dev" "$(cat "$CHANGE_LOG")"
    assert_not_contains "its stdout is not ours" "not the caller's" "$out"
done

case_desc="release-all runs onLeaseChange exactly once"
run_full "$c" lease take dev 5 deploy
run_full "$c" lease wait dev 5            # holds and waits: two removals, one change
run_full "$c" lease release-all 5
assert_eq "exit" 0 "$status"
assert_eq "one change" 1 "$(changes)"
assert_eq "names the issue" "change #5 " "$(cat "$CHANGE_LOG")"

case_desc="release-all with nothing to remove runs no onLeaseChange"
run_full "$c" lease release-all 5
assert_eq "exit" 0 "$status"
assert_contains "says so" "holds and waits for nothing" "$out"
assert_eq "changes" 0 "$(changes)"

case_desc="a no-op release runs no onLeaseChange"
run_full "$c" lease release dev 7
assert_contains "no-op says so" "not leased" "$out"
assert_eq "changes" 0 "$(changes)"

case_desc="a refused take runs no onLeaseChange"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease take dev 8 other
assert_eq "exit" 1 "$status"
assert_eq "changes" 0 "$(changes)"

# A failing onLeaseChange changes nothing the caller sees.
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
good_out=$out
o2=$(origin_with)
c2=$(clone_of "$o2")
case_desc="a failing onLeaseChange is not fatal"
export CHANGE_FAILS=1
run_full "$c2" lease take dev 7 deploy
unset CHANGE_FAILS
assert_eq "exit" 0 "$status"
assert_eq "stdout byte-identical" "$good_out" "$out"
assert_eq "one could-not line" 1 "$(printf '%s\n' "$err" | grep -c 'hooks.onLeaseChange failed' || true)"
assert_contains "its reason" "Resource not accessible by integration" "$err"

case_desc="no onLeaseChange configured runs nothing and says nothing"
o=$(origin_with "$(jq 'del(.hooks)' <<<"$default_config")")
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_eq "changes" 0 "$(changes)"
assert_not_contains "silent" "onLeaseChange" "$err"

# --- decisions read origin, not an unpushed local row ---------------------------------------------

# Makes origin refuse every push to the intake branch.
refuse_intake() {
    cat > "$1/.git/hooks/pre-receive" <<'HOOK'
#!/bin/sh
while read old new ref; do [ "$ref" = refs/heads/codeo/intake ] && exit 1; done
exit 0
HOOK
    chmod +x "$1/.git/hooks/pre-receive"
}

o=$(origin_with)
c=$(clone_of "$o")
refuse_intake "$o"
case_desc="a refused push is never reported as already waiting"
run_full "$c" lease wait dev 9
assert_eq "exit" 3 "$status"
assert_contains "push failed" "PUSH FAILED" "$err"
assert_contains "refused by the hook" "declined" "$err"
run_full "$c" lease wait dev 9
assert_eq "retry exit" 3 "$status"
assert_eq "no already" 0 "$(grep -c 'already waiting' <<<"$out" || true)"
assert_eq "origin has no lease" "" "$(leases_on "$o")"
assert_eq "changes" 0 "$(changes)"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease wait dev 9
assert_eq "lands once the hook is gone" 0 "$status"
assert_contains "waiting" "is waiting for dev" "$out"
assert_eq "one change" 1 "$(changes)"

case_desc="an honest already-waiting still short-circuits"
run_full "$c" lease wait dev 9
assert_eq "exit" 0 "$status"
assert_contains "already" "already waiting" "$out"
assert_eq "changes" 0 "$(changes)"

o=$(origin_with)
c=$(clone_of "$o")
refuse_intake "$o"
case_desc="a refused push is never reported as already holds"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 3 "$status"
assert_contains "push failed" "PUSH FAILED" "$err"
assert_contains "refused by the hook" "declined" "$err"
run_full "$c" lease take dev 7 deploy
assert_eq "retry exit" 3 "$status"
assert_eq "no already" 0 "$(grep -c 'already holds' <<<"$out" || true)"
assert_eq "origin has no lease" "" "$(leases_on "$o")"
assert_eq "changes" 0 "$(changes)"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease take dev 7 deploy
assert_eq "lands once the hook is gone" 0 "$status"
assert_contains "took" "took dev" "$out"
assert_eq "one change" 1 "$(changes)"
assert_eq "origin has the lease" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

o=$(fresh_repo)
c=$(clone_of "$o")
case_desc="the first lease ever creates the intake branch"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "took" "took dev" "$out"
assert_eq "origin has the lease" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

case_desc="offline: every lease verb fails naming origin, list warns and answers"
git -C "$c" remote set-url origin "$scratch_root/nowhere"
for verb in "take dev 7 deploy" "take terraform 7 tf" "wait dev 9" "release dev 7" "release-all 7"; do
    # shellcheck disable=SC2086
    run_full "$c" lease $verb
    assert_matches "$verb fails" '^[1-9]' "$status"
    assert_contains "$verb names origin" "origin is unreachable" "$err"
    # take dev dies earlier, fetching the base branch; every other verb reaches tip()'s strict branch.
    [[ $verb == "take dev 7 deploy" ]] ||
        assert_contains "$verb is strict" "no lease decision is made from a stale ref" "$err"
done
run_full "$c" lease list
assert_eq "list exit" 0 "$status"
assert_contains "stale warning" "which may be stale" "$err"
assert_contains "still lists" "== dev — held" "$out"
run_full "$c" lease list --tsv
assert_eq "tsv exit" 0 "$status"
assert_eq "tsv stdout is rows only" "held	dev	7" "$(cut -f1-3 <<<"$out")"
assert_contains "tsv warns on stderr" "which may be stale" "$err"

case_desc="two clones: a release decided offline is refused, and origin keeps the lease"
o=$(origin_with)
c1=$(clone_of "$o")
c2=$(clone_of "$o")
run_full "$c1" lease take dev 7 deploy
run_full "$c1" lease release dev 7
# c2's ref now says dev is free; c1 retakes it, so that ref is stale in the misleading direction.
run_full "$c2" lease list
assert_contains "c2 sees dev free" "no leases" "$out$err"
run_full "$c1" lease take dev 7 deploy
git -C "$c2" remote set-url origin "$scratch_root/nowhere"
run_full "$c2" lease release dev 7
assert_matches "release fails" '^[1-9]' "$status"
assert_contains "release is strict" "no lease decision is made from a stale ref" "$out$err"
assert_eq "never not-leased" 0 "$(grep -c 'not leased' <<<"$out$err" || true)"
run_full "$c2" lease release-all 7
assert_matches "release-all fails" '^[1-9]' "$status"
assert_contains "release-all is strict" "no lease decision is made from a stale ref" "$out$err"
assert_eq "never nothing" 0 "$(grep -c 'holds and waits for nothing' <<<"$out$err" || true)"
assert_contains "origin still holds" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

case_desc="a reachable origin with no intake branch is not unreachable: the first take still lands"
o=$(fresh_repo)
c=$(clone_of "$o")
run_full "$c" lease take terraform 7 x
assert_eq "exit" 0 "$status"
assert_contains "took" "took terraform" "$out"

o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
refuse_intake "$o"
case_desc="a refused release is never reported as not leased"
run_full "$c" lease release dev 7
assert_eq "exit" 3 "$status"
assert_contains "push failed" "PUSH FAILED" "$err"
run_full "$c" lease release dev 7
assert_eq "retry exit" 3 "$status"
assert_eq "no not-leased" 0 "$(grep -c 'not leased' <<<"$out" || true)"
assert_contains "origin still holds" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease release dev 7
assert_eq "lands" 0 "$status"
assert_contains "released" "released dev" "$out"
assert_eq "origin freed" "" "$(leases_on "$o")"

o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
case_desc="a release by the wrong issue dies naming the holder"
run_full "$c" lease release dev 8
assert_eq "exit" 1 "$status"
assert_contains "names the holder" "dev is leased to #7, not #8 — only its holder releases it" "$err"
assert_eq "changes" 0 "$(changes)"
assert_not_contains "no revoke" "revoke" "$(cat "$HOOK_LOG")"

o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 7
refuse_intake "$o"
case_desc="a refused release-all is never reported as done"
for round in first second; do
    run_full "$c" lease release-all 7
    assert_eq "$round exit" 3 "$status"
    assert_eq "$round no done line" 0 "$(grep -c 'holds and waits for nothing' <<<"$out" || true)"
done
assert_contains "origin still holds" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
assert_contains "origin still waits" ".codeo/intake/leases/waiting/dev-7.md" "$(leases_on "$o")"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease release-all 7
assert_eq "lands" 0 "$status"
assert_contains "done" "holds and waits for nothing" "$out"
assert_eq "origin freed" "" "$(leases_on "$o")"

o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease wait dev 7
assert_eq "wait lands" 0 "$status"
refuse_intake "$o"
case_desc="a refused waiting-row removal in release-all is never reported as done"
for round in first second; do
    run_full "$c" lease release-all 7
    assert_eq "$round exit" 3 "$status"
    assert_contains "$round push failed" "PUSH FAILED" "$err"
    assert_eq "$round no done line" 0 "$(grep -c 'holds and waits for nothing' <<<"$out" || true)"
done
assert_contains "origin still waits" ".codeo/intake/leases/waiting/dev-7.md" "$(leases_on "$o")"
assert_eq "no changes" 0 "$(changes)"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease release-all 7
assert_eq "lands" 0 "$status"
assert_contains "done" "holds and waits for nothing" "$out"
assert_eq "origin freed" "" "$(leases_on "$o")"
assert_eq "one change" 1 "$(changes)"

# --- a refused lease push leaves nothing behind ---------------------------------------------------

# The lease files this clone's own intake branch holds; nothing when it has no such branch.
local_leases() { git -C "$1" ls-tree -r --name-only refs/heads/codeo/intake -- .codeo/intake/leases 2>/dev/null || true; }

o=$(origin_with)
c=$(clone_of "$o")
refuse_intake "$o"
case_desc="a refused take leaves the local branch where origin is"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 3 "$status"
assert_contains "says nothing was kept" "none was kept locally" "$err"
assert_eq "local holds no lease" "" "$(local_leases "$c")"
case_desc="refused take, release, then wait: the abandoned take never lands"
run_full "$c" lease release dev 7
assert_eq "release exit" 0 "$status"
assert_contains "not leased" "not leased" "$out"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease wait dev 9
assert_eq "wait exit" 0 "$status"
assert_eq "origin has only the wait" ".codeo/intake/leases/waiting/dev-9.md" "$(leases_on "$o")"

o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
refuse_intake "$o"
case_desc="refused release-all, take, then wait: the abandoned removal never lands"
run_full "$c" lease release-all 7
assert_eq "release-all exit" 3 "$status"
assert_eq "local still holds" ".codeo/intake/leases/dev.md" "$(local_leases "$c")"
run_full "$c" lease take dev 7 deploy
assert_eq "take exit" 0 "$status"
assert_contains "already holds" "already holds" "$out"
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease wait dev 9
assert_eq "wait exit" 0 "$status"
assert_eq "origin holds and waits" $'.codeo/intake/leases/dev.md\n.codeo/intake/leases/waiting/dev-9.md' "$(leases_on "$o")"

o=$(origin_with)
c=$(clone_of "$o")
refuse_intake "$o"
case_desc="refused take, release-all, then wait: only the wait lands"
run_full "$c" lease take dev 7 deploy
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease release-all 7
assert_eq "release-all exit" 0 "$status"
assert_contains "nothing to release" "holds and waits for nothing" "$out"
run_full "$c" lease wait dev 7
assert_eq "origin has only the wait" ".codeo/intake/leases/waiting/dev-7.md" "$(leases_on "$o")"

o=$(origin_with)
c=$(clone_of "$o")
refuse_intake "$o"
case_desc="refused wait, release-all, then take: only the lease lands"
run_full "$c" lease wait dev 9
rm "$o/.git/hooks/pre-receive"
run_full "$c" lease release-all 9
assert_eq "release-all exit" 0 "$status"
run_full "$c" lease take dev 7 deploy
assert_eq "origin has only the lease" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

# --- the configured resources ---------------------------------------------------------------------

o=$(origin_with)
c=$(clone_of "$o")
# origin's main moves on; this clone's branch is now one commit behind it.
echo more > "$o/more.txt"
git -C "$o" add more.txt
git -C "$o" commit -q -m "main moves on"

case_desc="a resource other than the environment's needs neither the base branch nor a hook"
run_full "$c" lease take terraform 120 "build.tf"
assert_eq "exit" 0 "$status"
assert_contains "took" "intake: #120 took terraform" "$out"
assert_eq "origin has the lease" ".codeo/intake/leases/terraform.md" "$(leases_on "$o")"
assert_eq "no hook" "" "$(cat "$HOOK_LOG")"
run_full "$c" lease take slnx 120 "x"
assert_eq "slnx exit" 0 "$status"
run_full "$c" lease release terraform 120
assert_eq "release ran no hook" "" "$(cat "$HOOK_LOG")"
run_full "$c" lease release slnx 120
assert_eq "released" "" "$(leases_on "$o")"

case_desc="the environment resource still requires the base branch"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_contains "the message" "this branch does not contain origin/main — merge it in first, then take dev" "$err"
assert_eq "the lease is removed" "" "$(leases_on "$o")"
assert_eq "no hook ran" "" "$(cat "$HOOK_LOG")"

case_desc="the environment resource names a base branch origin does not have, not a dead network"
cfg_before=$(cat "$c/.codeo/config.json")
jq '.baseBranch = "mian"' <<<"$cfg_before" > "$c/.codeo/config.json"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the branch" "branch mian does not exist on origin" "$err"
assert_not_contains "not unreachable" "unreachable" "$err"
printf '%s\n' "$cfg_before" > "$c/.codeo/config.json"

case_desc="the environment resource reports an unreachable origin as such"
origin_url=$(git -C "$c" remote get-url origin)
git -C "$c" remote set-url origin "$scratch_root/no-such-origin"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_contains "says unreachable" "origin is unreachable" "$err"
git -C "$c" remote set-url origin "$origin_url"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="parameterised_resource_accepts_a_suffix"
run_full "$c" lease take migrations:Clips 7 "schema"
assert_eq "take exit" 0 "$status"
assert_contains "took" "took migrations:Clips" "$out"
run_full "$c" lease wait migrations:Clips 9
assert_eq "wait exit" 0 "$status"
assert_eq "origin files" $'.codeo/intake/leases/migrations_Clips.md\n.codeo/intake/leases/waiting/migrations_Clips-9.md' "$(leases_on "$o")"
run_full "$c" lease list --tsv
assert_matches "held row" "^held${tab}migrations:Clips${tab}7${tab}tester${tab}${since}${tab}box-a"$'\n' "$out"$'\n'
assert_matches "waiting row" "waiting${tab}migrations:Clips${tab}9${tab}tester${tab}${since}" "$out"
run_full "$c" lease list
assert_contains "held header" "== migrations:Clips — held" "$out"
assert_contains "waiting header" "== migrations:Clips-9 — waiting" "$out"
for r in migrations migrations: "migrations:a/b"; do
    run_full "$c" lease take "$r" 7 x
    assert_eq "[$r] is refused" 1 "$status"
    assert_contains "[$r] message" "unknown resource $r; configured:" "$err"
done

case_desc="a second take is refused naming the holder"
run_full "$c" lease take migrations:Clips 8 other
assert_eq "exit" 1 "$status"
assert_contains "holder" "migrations:Clips is leased to #7" "$err"

case_desc="a hyphenated resource lists whole, waiting row included"
run_full "$c" lease wait k8s-base 9
run_full "$c" lease list --tsv
assert_contains "k8s-base kept" "waiting${tab}k8s-base${tab}9" "$out"

case_desc="unknown_resource_lists_the_configured_ones"
for r in postgres terraform:x; do
    for verb in "take $r 7 x" "wait $r 7" "release $r 7" "check $r 7"; do
        # shellcheck disable=SC2086
        run_full "$c" lease $verb
        assert_eq "[$verb] exit" 1 "$status"
        assert_contains "[$verb] message" "unknown resource $r; configured: dev, terraform, postman, slnx, k8s-base, migrations:<name>, skill:<name>" "$err"
    done
done
o_none=$(origin_with "$(jq 'del(.resources)' <<<"$no_env_config")")
c_none=$(clone_of "$o_none")
run_full "$c_none" lease take dev 7 x
assert_eq "no resources: exit" 1 "$status"
assert_contains "no resources: message" "unknown resource dev; configured: none" "$err"

case_desc="release-all frees every resource"
run_full "$c" lease take terraform 7 build
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait terraform 7
run_full "$c" lease release-all 7
assert_eq "exit" 0 "$status"
assert_eq "one change" 1 "$(changes)"
assert_contains "the environment's release revoked" "revoke #7 dev" "$(cat "$HOOK_LOG")"
assert_eq "only the other issue's waits remain" $'.codeo/intake/leases/waiting/k8s-base-9.md\n.codeo/intake/leases/waiting/migrations_Clips-9.md' "$(leases_on "$o")"

# --- the environment hooks ------------------------------------------------------------------------

export HOOK_ORIGIN
fresh_env() { o=$(origin_with "${1:-}"); c=$(clone_of "$o"); HOOK_ORIGIN=$o; }

case_desc="hooks_see_the_lease_published"
fresh_env
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_eq "order and state" $'start #7 dev published override=\npreflight #7 dev published override=\nactivate #7 dev published override=' "$(cat "$HOOK_LOG")"
assert_contains "took" "intake: #7 took dev" "$out"
assert_eq "kept" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
assert_eq "one change" 1 "$(changes)"

case_desc="failing_hook_removes_the_lease_and_revokes"
for hook in start preflight activate; do
    fresh_env
    run_full "$c" lease wait dev 7
    HOOK_FAIL=$hook run_full "$c" lease take dev 7 deploy
    assert_eq "$hook: exit" 1 "$status"
    assert_contains "$hook: says which" "dev refused — the $hook hook exited 4" "$err"
    assert_contains "$hook: the hook's reason" "$hook: the environment did not answer" "$err"
    case $hook in
        start) want="start revoke" ;;
        preflight) want="start preflight revoke" ;;
        *) want="start preflight activate revoke" ;;
    esac
    assert_eq "$hook: hooks run" "$want" "$(hooks_run)"
    assert_eq "$hook: revoked after the lease was removed" "revoke #7 dev unpublished override=" "$(tail -n 1 "$HOOK_LOG")"
    assert_eq "$hook: no lease, and the own wait is not restored" "" "$(leases_on "$o")"
    assert_contains "$hook: the removal is its own commit" "release dev" "$(git -C "$o" log --format=%s codeo/intake | head -n 1)"
    assert_eq "$hook: local branch agrees with origin" "$(git -C "$o" rev-parse codeo/intake)" "$(git -C "$c" rev-parse refs/heads/codeo/intake)"
done

case_desc="preflight_failure_refuses_even_under_override"
fresh_env
HOOK_FAIL=preflight run_full "$c" lease take dev 7 deploy --override "the check is wrong"
assert_eq "exit" 1 "$status"
assert_contains "the hook's reason" "preflight: the environment did not answer" "$err"
assert_contains "the refusal" "dev refused — the preflight hook exited 4" "$err"
assert_contains "the override does not cover it" "--override does not cover a failing hook" "$err"
assert_eq "no lease left" "" "$(leases_on "$o")"
assert_eq "the hook saw the override" "preflight #7 dev published override=the check is wrong" "$(sed -n 2p "$HOOK_LOG")"

case_desc="unpublish_failure_names_the_release_command"
fresh_env
HOOK_FAIL=preflight HOOK_REFUSE_AT=preflight run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_contains "the refusal" "dev refused — the preflight hook exited 4" "$err"
assert_contains "the release command" "intake.sh lease release dev 7" "$err"
assert_eq "still revoked" "start preflight revoke" "$(hooks_run)"
assert_eq "the lease is still on origin" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
rm -f "$o/.git/hooks/pre-receive"
run_full "$c" lease release dev 7
assert_eq "the named command frees it" 0 "$status"
assert_eq "freed" "" "$(leases_on "$o")"

case_desc="a push refused runs no hook and no revoke"
fresh_env
refuse_intake "$o"
run_full "$c" lease take dev 7 deploy
assert_eq "push refused: exit" 3 "$status"
assert_eq "push refused: no hook at all" "" "$(cat "$HOOK_LOG")"
fresh_env
run_full "$c" lease take dev 7 deploy
assert_eq "granted: exit" 0 "$status"
assert_not_contains "granted: no revoke" "revoke" "$(cat "$HOOK_LOG")"
fresh_env
run_full "$c" lease take dev 7 deploy
run_full "$c" lease take dev 8 other
assert_eq "refused before any hook: exit" 1 "$status"
assert_eq "refused before any hook: no hook" "" "$(cat "$HOOK_LOG")"
run_full "$c" lease release dev 7
assert_eq "a release revokes" "revoke #7 dev unpublished override=" "$(cat "$HOOK_LOG")"
HOOK_FAIL=revoke run_full "$c" lease release dev 7
assert_eq "a failing revoke on a no-op release: exit" 0 "$status"
assert_contains "a failing revoke says so" "the revoke hook exited 4" "$err"

case_desc="two_takers_one_wins_runs_no_hooks_for_the_loser"
for round in 1 2 3 4 5; do
    fresh_env
    c2=$(clone_of "$o")
    : > "$HOOK_LOG"
    # Issue 7 from $c, issue 8 from $c2, both at once; whichever push lands first holds the lease.
    (cd "$c" && PATH="$stub_bin:$PATH" CODEO_MACHINE=box-a bash "$intake" lease take dev 7 deploy >"$scratch_root/race7.out" 2>"$scratch_root/race7.err") &
    pid7=$!
    (cd "$c2" && PATH="$stub_bin:$PATH" CODEO_MACHINE=box-a bash "$intake" lease take dev 8 deploy >"$scratch_root/race8.out" 2>"$scratch_root/race8.err") &
    pid8=$!
    s7=0 s8=0
    wait "$pid7" || s7=$?
    wait "$pid8" || s8=$?
    assert_eq "round $round: exactly one exit 0" 1 "$(( (s7 == 0) + (s8 == 0) ))"
    assert_eq "round $round: the other exit 1" 1 "$(( (s7 == 1) + (s8 == 1) ))"
    assert_eq "round $round: the hooks ran once, for the winner only" "start preflight activate" "$(hooks_run)"
    assert_not_contains "round $round: no revoke" "revoke" "$(cat "$HOOK_LOG")"
    assert_eq "round $round: one lease on origin" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
    winner=7
    ((s7 == 0)) || winner=8
    assert_contains "round $round: the lease is the winner's" "issue:   #$winner" "$(lease_text)"
    assert_eq "round $round: every hook ran for the winner" 3 "$(grep -c "#$winner dev published" "$HOOK_LOG" || true)"
done

# The kill walks /proc to find the take's own shell, so the signal cases run only where it exists.
proc_only() {
    [[ $(uname -s) == Linux && -r /proc/self/stat ]] && return 0
    echo "SKIP: $case_desc — the hook walks /proc, Linux only"
    return 1
}
for sig in TERM:143 INT:130; do
    case_desc="interrupted_take_removes_the_lease (${sig%:*} during activate)"
    if proc_only; then
        fresh_env
        HOOK_KILL_AT=activate HOOK_KILL=${sig%:*} run_full "$c" lease take dev 7 deploy
        assert_eq "exit" "${sig#*:}" "$status"
        assert_eq "revoked" "start preflight activate revoke" "$(hooks_run)"
        assert_eq "the lease is removed" "" "$(leases_on "$o")"
    fi
done
case_desc="a holder's re-take interrupted during activate keeps its activation"
if proc_only; then
    fresh_env
    run_full "$c" lease take dev 7 deploy
    HOOK_KILL_AT=activate HOOK_KILL=TERM run_full "$c" lease take dev 7 deploy
    assert_eq "exit" 143 "$status"
    assert_not_contains "no revoke" "revoke" "$(cat "$HOOK_LOG")"
    assert_eq "lease untouched" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
fi

case_desc="a re-take by the holder runs the hooks, and a failure leaves the lease"
fresh_env
run_full "$c" lease take dev 7 deploy
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_eq "the hooks ran again" "start preflight activate" "$(hooks_run)"
HOOK_FAIL=preflight run_full "$c" lease take dev 7 deploy
assert_eq "refused: exit" 1 "$status"
assert_contains "unchanged" "#7 still holds dev — the lease is unchanged" "$err"
assert_eq "no revoke" "start preflight" "$(hooks_run)"
assert_eq "lease still on origin" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

case_desc="no_environment_configured_runs_no_hook"
for cfg in "$no_env_config" "$no_resource_config"; do
    fresh_env "$cfg"
    # Behind the base branch: with no environment there is nothing to check it against.
    echo more > "$o/more.txt"
    git -C "$o" add more.txt
    git -C "$o" commit -q -m "main moves on"
    run_full "$c" lease take dev 7 deploy
    assert_eq "take exit" 0 "$status"
    assert_contains "took" "#7 took dev" "$out"
    assert_eq "take ran no hook" "" "$(cat "$HOOK_LOG")"
    assert_eq "onLeaseChange still runs" 1 "$(changes)"
    run_full "$c" lease release dev 7
    assert_eq "release exit" 0 "$status"
    assert_eq "release ran no hook" "" "$(cat "$HOOK_LOG")"
    run_full "$c" lease take dev 7 deploy --override "x"
    assert_eq "--override is refused" 1 "$status"
    assert_contains "--override says why" "--override applies only to the environment resource" "$err"
done

case_desc="override publishes with an override line"
fresh_env
run_full "$c" lease take dev 7 deploy --override "the image predates the mode"
assert_eq "exit" 0 "$status"
assert_eq "last line" "override: the image predates the mode" "$(lease_text | tail -n 1)"
assert_contains "announced" "intake: #7 took dev WITH OVERRIDE: the image predates the mode" "$out"
assert_eq "one change" 1 "$(changes)"

case_desc="--override needs a reason"
fresh_env
run_full "$c" lease take dev 7 deploy --override
assert_eq "exit" 1 "$status"
assert_eq "the lease is removed" "" "$(leases_on "$o")"

case_desc="a resource other than the environment's rejects --override and runs no hook"
fresh_env
HOOK_FAIL=preflight run_full "$c" lease take terraform 7 deploy
assert_eq "no hook: exit" 0 "$status"
assert_eq "no hook ran" "" "$(cat "$HOOK_LOG")"
run_full "$c" lease take postman 7 deploy --override "x"
assert_eq "override exit" 1 "$status"
assert_contains "says why" "--override applies only to the environment resource (dev): postman has no preflight" "$err"
assert_eq "no postman lease" ".codeo/intake/leases/terraform.md" "$(leases_on "$o")"

case_desc="a holder re-take with the override records it on the lease"
fresh_env
run_full "$c" lease take dev 7 deploy
run_full "$c" lease take dev 7 deploy --override "the image predates the mode"
assert_eq "exit" 0 "$status"
assert_contains "already holds" "intake: #7 already holds dev" "$out"
assert_contains "announced" "WITH OVERRIDE: the image predates the mode" "$out"
assert_eq "last line" "override: the image predates the mode" "$(lease_text | tail -n 1)"
assert_contains "issue kept" "issue:   #7" "$(lease_text)"
assert_contains "purpose kept" "purpose: deploy" "$(lease_text)"
run_full "$c" lease take dev 7 deploy --override "second reason"
assert_eq "one override line" 1 "$(lease_text | grep -c '^override:')"
assert_eq "replaced" "override: second reason" "$(lease_text | tail -n 1)"

case_desc="a holder re-take without the override drops the lease's stale override line"
fresh_env
run_full "$c" lease take dev 7 deploy --override "the image predates the mode"
assert_eq "override recorded" 1 "$(lease_text | grep -c '^override:')"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "says so" "intake: the hooks pass without --override — dropped the lease's override line" "$out"
assert_eq "override gone" 0 "$(lease_text | grep -c '^override:')"
assert_contains "issue kept" "issue:   #7" "$(lease_text)"
assert_contains "purpose kept" "purpose: deploy" "$(lease_text)"
tip_before=$(git -C "$o" rev-parse codeo/intake)
run_full "$c" lease take dev 7 deploy
assert_eq "no override line, no republish" "$tip_before" "$(git -C "$o" rev-parse codeo/intake)"
assert_not_contains "nothing dropped" "dropped" "$out"

# --- a take is refused while an earlier wait has right of way -------------------------------------

# Rewrites a waiting row's since: line on origin's intake branch, to age it.
wait_since() {
    local origin=$1 resource=$2 n=$3 iso=$4 t
    t=$(mktemp -d "$scratch_root/ws.XXXXXX")
    git clone -q -b codeo/intake "$origin" "$t"
    edit_in_place "s/^since:.*/since:   $iso/" "$t/.codeo/intake/leases/waiting/$resource-$n.md"
    git -C "$t" add -A
    if ! git -C "$t" diff --cached --quiet; then
        git -C "$t" commit -q -m "age $resource-$n"
        git -C "$t" push -q origin codeo/intake
    fi
    rm -rf "$t"
}

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a take is refused while an earlier wait has right of way"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
run_full "$c" lease release dev 7
run_full "$c" lease take dev 5 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#9's turn" "$err"
assert_contains "says until when" "keeps right of way until" "$err"
assert_eq "origin holds nothing" ".codeo/intake/leases/waiting/dev-9.md" "$(leases_on "$o")"
run_full "$c" lease take dev 9 deploy
assert_eq "the head takes it" 0 "$status"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a later waiter is refused behind an earlier one"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
run_full "$c" lease wait dev 5
wait_since "$o" dev 9 "$(iso_in -60)"
run_full "$c" lease release dev 7
run_full "$c" lease take dev 5 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#9's turn" "$err"
run_full "$c" lease take dev 9 deploy
assert_eq "the head takes it" 0 "$status"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a wait recorded with the same instant keeps the order origin accepted"
run_full "$c" lease wait dev 9
run_full "$c" lease wait dev 5
same=$(date -u +%Y-%m-%dT%H:%M:%SZ)
wait_since "$o" dev 9 "$same"
wait_since "$o" dev 5 "$same"
run_full "$c" lease take dev 5 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the first accepted" "#9's turn" "$err"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a holder's re-take ignores the queue"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "already holds" "already holds" "$out"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="the queue binds a resource other than the environment's too"
run_full "$c" lease take postman 7 run
run_full "$c" lease wait postman 9
run_full "$c" lease release postman 7
run_full "$c" lease take postman 5 run
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#9's turn" "$err"

# A `date` whose `-u +%s` reads the real now plus <seconds>, so a queue's hours can pass without
# waiting; every other call goes to the real date, so commit times and ISO formatting stay real.
real_date=$(command -v date)
clock_bin="$scratch_root/clock-bin"
clock_saved_path=$PATH
clock_ahead() {
    mkdir -p "$clock_bin"
    cat > "$clock_bin/date" <<STUB
#!/usr/bin/env bash
if [[ "\$*" == "-u +%s" ]]; then echo \$((\$($real_date -u +%s) + $1)); else exec $real_date "\$@"; fi
STUB
    chmod +x "$clock_bin/date"
    PATH="$clock_bin:$clock_saved_path"
}
clock_reset() { PATH=$clock_saved_path; }

# Three issues in the queue: #7 held dev and released it, #9 has waited 2 minutes and #5 1 minute.
queue_of_two() {
    o=$(origin_with)
    c=$(clone_of "$o")
    run_full "$c" lease take dev 7 deploy
    run_full "$c" lease wait dev 9
    run_full "$c" lease wait dev 5
    wait_since "$o" dev 9 "$(iso_in -120)"
    wait_since "$o" dev 5 "$(iso_in -60)"
    run_full "$c" lease release dev 7
}

queue_of_two
case_desc="the second waiter's hour starts when the first's ends"
clock_ahead $((3600 + 60))
run_full "$c" lease take dev 8 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the second waiter" "#5's turn" "$err"
run_full "$c" lease take dev 5 deploy
clock_reset
assert_eq "exit" 0 "$status"
assert_contains "dropped the lapsed first wait" "dropped #9's wait for dev" "$out"

queue_of_two
case_desc="every waiter is served in order before anyone else"
clock_ahead $((2 * 3600 + 60))
run_full "$c" lease take dev 8 deploy
clock_reset
assert_eq "exit" 0 "$status"
assert_contains "dropped the first wait" "dropped #9's wait for dev" "$out"
assert_contains "dropped the second wait" "dropped #5's wait for dev" "$out"
assert_eq "origin holds only the lease" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

queue_of_two
case_desc="a waiter whose own hour has passed is refused behind the next live waiter"
clock_ahead $((3600 + 60))
run_full "$c" lease take dev 9 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the next waiter" "#5's turn" "$err"
run_full "$c" lease take dev 5 deploy
clock_reset
assert_eq "exit" 0 "$status"
assert_contains "dropped the lapsed wait" "dropped #9's wait for dev" "$out"

# A date that reads 00:30 UTC today for `date -u +%s`: an empty row once parsed as today's midnight
# and looked live for the first hour of the UTC day.
midnight_bin="$scratch_root/midnight-bin"
mkdir -p "$midnight_bin"
cat > "$midnight_bin/date" <<STUB
#!/usr/bin/env bash
if [[ "\$*" == "-u +%s" ]]; then echo \$((\$($real_date -u +%s) / 86400 * 86400 + 1800)); else exec $real_date "\$@"; fi
STUB
chmod +x "$midnight_bin/date"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a take with no waiters succeeds even just after midnight UTC"
saved_path=$PATH
PATH="$midnight_bin:$PATH"
run_full "$c" lease take postman 5 run
PATH=$saved_path
assert_eq "exit" 0 "$status"
assert_contains "took it" "#5 took postman" "$out"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a waiting row with a malformed since is ignored"
run_full "$c" lease wait postman 9
wait_since "$o" postman 9 "not-a-date"
run_full "$c" lease take postman 5 run
assert_eq "exit" 0 "$status"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a wait recorded while the lease was held is not aged by the holder's time"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
wait_since "$o" dev 9 "2026-01-01T00:00:00Z"
run_full "$c" lease release dev 7
run_full "$c" lease take dev 5 deploy
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#9's turn" "$err"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a take is allowed once the head's right of way has ended"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
wait_since "$o" dev 9 "2026-01-01T00:00:00Z"
run_full "$c" lease release dev 7
CODEO_LEASE_GRACE_SECONDS=0 run_full "$c" lease take dev 5 deploy
assert_eq "exit" 0 "$status"
assert_contains "reports the drop" "dropped #9's wait for dev" "$out$err"
assert_eq "origin holds only the lease" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"

case_desc="an expired wait is dropped in the take's own commit"
assert_eq "one commit" "docs(codeo): lease dev for #5" "$(git -C "$o" log -1 --format=%s codeo/intake)"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a resource never held starts the clock at the wait itself"
run_full "$c" lease wait postman 9
wait_since "$o" postman 9 "2026-01-01T00:00:00Z"
run_full "$c" lease take postman 5 run
assert_eq "exit" 0 "$status"
assert_contains "reports the drop" "dropped #9's wait for postman" "$out$err"
assert_eq "origin holds only the lease" ".codeo/intake/leases/postman.md" "$(leases_on "$o")"

row_since() { git -C "$1" show "codeo/intake:.codeo/intake/leases/waiting/$2.md" | sed -n 's/^since: *//p'; }

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a lapsed wait on a free lease is renewed, not reported as already waiting"
run_full "$c" lease wait dev 9
wait_since "$o" dev 9 "$(iso_in -7200)"
before=$(row_since "$o" dev-9)
clock_ahead $((3600 + 60))
run_full "$c" lease wait dev 9
clock_reset
assert_eq "exit" 0 "$status"
assert_contains "says renewed" "renewed" "$out"
assert_not_contains "not already waiting" "already waiting" "$out"
if [[ $(row_since "$o" dev-9) == "$before" ]]; then
    echo "FAIL: $case_desc — since: still [$before]"
    failures=$((failures + 1))
fi

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a wait on a held lease is never renewed"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
before=$(row_since "$o" dev-9)
clock_ahead $((3600 + 60))
run_full "$c" lease wait dev 9
clock_reset
assert_eq "exit" 0 "$status"
assert_contains "already waiting" "already waiting" "$out"
assert_eq "since unchanged" "$before" "$(row_since "$o" dev-9)"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="a live wait is still already waiting"
run_full "$c" lease wait dev 9
before=$(row_since "$o" dev-9)
run_full "$c" lease wait dev 9
assert_eq "exit" 0 "$status"
assert_contains "already waiting" "already waiting" "$out"
assert_eq "since unchanged" "$before" "$(row_since "$o" dev-9)"

# --- lease check: exit 0 holds, 1 does not, 2 origin cannot be asked -----------------------------
o=$(origin_with)
c=$(clone_of "$o")
case_desc="check: the holder holds"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease check dev 7
assert_eq "exit" 0 "$status"

case_desc="check: another issue is told who holds"
run_full "$c" lease check dev 8
assert_eq "exit" 1 "$status"
assert_contains "names the holder" "#8 does not hold dev (held by #7)" "$err"

case_desc="check: a released lease is not held"
run_full "$c" lease release dev 7
run_full "$c" lease check dev 7
assert_eq "exit" 1 "$status"
assert_contains "says not held" "#7 does not hold dev (not held)" "$err"

case_desc="check: no argument and no lock is refused"
run_full "$c" lease check dev
assert_eq "exit" 1 "$status"
assert_contains "says so" "no workflow here" "$err"

case_desc="check: no argument reads the issue from .codeo/active"
run_full "$c" lease take dev 7 deploy
printf 'issue:   7\nbranch:  feat/x\n' > "$c/.codeo/active"
run_full "$c" lease check dev
assert_eq "exit" 0 "$status"
rm -f "$c/.codeo/active"

case_desc="check: an unreachable origin is exit 2"
git -C "$c" remote set-url origin "$scratch_root/nowhere"
run_full "$c" lease check dev 7
assert_eq "exit" 2 "$status"
assert_contains "says so" "origin is unreachable" "$err"

# A `git` that fails every fetch and otherwise runs the real one: origin still answers, but the ref
# cannot be refreshed.
real_git=$(command -v git)
fail_fetch_bin="$scratch_root/fail-fetch-bin"
mkdir -p "$fail_fetch_bin"
cat > "$fail_fetch_bin/git" <<STUB
#!/usr/bin/env bash
if [[ "\${1:-}" == fetch ]]; then exit 1; fi
exec $real_git "\$@"
STUB
chmod +x "$fail_fetch_bin/git"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="check: a branch deleted on origin is not held, not the last holder"
run_full "$c" lease take dev 7 deploy
git -C "$o" branch -q -D codeo/intake
run_full "$c" lease check dev 7
assert_eq "exit" 1 "$status"
assert_contains "says not held" "#7 does not hold dev (not held)" "$err"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="check: a fetch that fails while origin answers is exit 2, not the stale ref"
run_full "$c" lease take dev 7 deploy
saved_path=$PATH
PATH="$fail_fetch_bin:$PATH"
run_full "$c" lease check dev 7
PATH=$saved_path
assert_eq "exit" 2 "$status"
assert_contains "says so" "could not refresh" "$err"

case_desc="lease verbs refuse an unusable config in one line"
o=$(origin_with)
c=$(clone_of "$o")
echo '{not json' > "$c/.codeo/config.json"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_eq "one line" 1 "$(printf '%s\n' "$err" | wc -l | tr -d ' ')"
assert_contains "names it" "config.json: invalid JSON" "$err"

case_desc="skill_resource_serialises_one_skill"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take skill:close 1 x
assert_eq "take close exit" 0 "$status"
run_full "$c" lease take skill:close 2 y
assert_eq "second close exit" 1 "$status"
assert_contains "holder" "skill:close is leased to #1" "$err"
run_full "$c" lease take skill:plan 2 y
assert_eq "other skill exit" 0 "$status"
run_full "$c" lease take skill 2 y
assert_eq "bare skill exit" 1 "$status"
assert_contains "bare skill refused" "unknown resource skill" "$err"

case_desc="the_repo_declares_the_skill_resource"
declared=no
jq -e '.resources[] | select(.name == "skill" and .parameterised == true and (.paths | index("skills/**")) and (.paths | index("tests/*-skill.test.sh")))' "$plugin_root/.codeo/config.json" >/dev/null && declared=yes
assert_eq "skill resource declared" yes "$declared"


# --- who holds a lease: login and checkout -----------------------------------------------------

lease_on() { git -C "$o" show "codeo/intake:.codeo/intake/leases/$1.md" 2>/dev/null || true; }

case_desc="lease_records_by_and_checkout"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "by" "by:      tester" "$(lease_on dev)"
assert_contains "checkout" "checkout: box-a" "$(lease_on dev)"
run_full "$c" lease wait dev 9
assert_contains "wait checkout" "checkout: box-a" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/waiting/dev-9.md)"

case_desc="release_by_other_login_refused"
o=$(origin_with)
c=$(clone_of "$o")
LEASE_LOGIN=alice run_full "$c" lease take dev 7 deploy
before=$(lease_on dev)
LEASE_LOGIN=bob run_full "$c" lease release dev 7
assert_eq "exit" 1 "$status"
assert_contains "line" "intake: dev is held by alice in box-a (#7) — only the holder releases it, or steals it once it is stale" "$err"
assert_eq "unchanged" "$before" "$(lease_on dev)"
assert_eq "revoke not run" "" "$(hooks_run)"

case_desc="login_comparison_ignores_case"
LEASE_LOGIN=Alice run_full "$c" lease release dev 7
assert_eq "exit" 0 "$status"
assert_eq "freed" "" "$(leases_on "$o")"

case_desc="release_by_other_checkout_refused"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
before=$(lease_on dev)
CHECKOUT=box-b run_full "$c" lease release dev 7
assert_eq "exit" 1 "$status"
assert_contains "line" "dev is held by tester in box-a (#7)" "$err"
assert_eq "unchanged" "$before" "$(lease_on dev)"
run_full "$c" lease release dev 7
assert_eq "holder releases" 0 "$status"

case_desc="retake_other_checkout_refused_and_runs_no_hooks"
o=$(origin_with)
c=$(clone_of "$o")
HOOK_ORIGIN=$o
run_full "$c" lease take dev 7 deploy
before=$(lease_on dev)
CHECKOUT=box-b run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_eq "no hooks" "" "$(cat "$HOOK_LOG")"
assert_eq "no change hook" 0 "$(changes)"
assert_matches "line" "intake: #7 holds dev — taken by tester in box-a since ${since}; this is tester in box-b\. Its recorded owner can take it over with: intake\.sh lease steal dev 7 \"<reason>\"" "$err"
assert_eq "unchanged" "$before" "$(lease_on dev)"
LEASE_LOGIN=carol run_full "$c" lease take dev 7 deploy
assert_eq "other login exit" 1 "$status"
assert_eq "other login no hooks" "" "$(cat "$HOOK_LOG")"

case_desc="holder_retake_still_runs_hooks"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "already holds" "already holds dev" "$out"
assert_eq "hooks" "start preflight activate" "$(hooks_run)"

case_desc="release_all_leaves_foreign_holder_exit_1"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take terraform 7 x
CHECKOUT=box-b run_full "$c" lease take postman 7 y
CHECKOUT=box-b run_full "$c" lease release-all 7
assert_eq "exit" 1 "$status"
assert_contains "line" "terraform is held by tester in box-a (#7)" "$err"
assert_contains "terraform stays" "terraform.md" "$(leases_on "$o")"
assert_eq "own released" 0 "$(leases_on "$o" | grep -c postman || true)"
assert_not_contains "no all-clear" "holds and waits for nothing" "$out"

case_desc="check_other_checkout_exit_1"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
run_full "$c" lease check dev 7
assert_eq "holder exit" 0 "$status"
CHECKOUT=box-b run_full "$c" lease check dev 7
assert_eq "exit" 1 "$status"
assert_contains "names holder" "tester in box-a" "$err"
LEASE_LOGIN=bob run_full "$c" lease check dev 7
assert_eq "other login exit" 1 "$status"

case_desc="check_gates_a_deploy_on_the_holding_checkout"
deploy_sh="$scratch_root/deploy.sh"
printf '#!/usr/bin/env bash\nbash "%s" lease check dev 7 || exit $?\necho deployed\n' "$intake" > "$deploy_sh"
run_deploy() { (cd "$c" && CODEO_MACHINE=${CHECKOUT:-box-a} PATH="$stub_bin:$PATH" bash "$deploy_sh" 2>&1) || return $?; }
dep_status=0
dep_out=$(run_deploy) || dep_status=$?
assert_eq "holder deploys" 0 "$dep_status"
assert_contains "deployed" "deployed" "$dep_out"
dep_status=0
dep_out=$(CHECKOUT=box-b run_deploy) || dep_status=$?
assert_eq "second checkout blocked" 1 "$dep_status"
assert_not_contains "no deploy" "deployed" "$dep_out"

case_desc="old_lease_without_checkout_compares_login_only"
o=$(origin_with)
c=$(clone_of "$o")
t=$(mktemp -d "$scratch_root/old.XXXXXX")
git clone -q -b codeo/intake "$o" "$t"
mkdir -p "$t/.codeo/intake/leases"
printf 'issue:   #7\nbranch:  feat/x\nby:      tester\nsince:   2026-01-01T00:00:00Z\npurpose: p\n' > "$t/.codeo/intake/leases/terraform.md"
git -C "$t" add -f -A
git -C "$t" commit -q -m old
git -C "$t" push -q origin codeo/intake
run_full "$c" lease list --tsv
assert_matches "old lease 6th column empty" "^held${tab}terraform${tab}7${tab}tester${tab}2026-01-01T00:00:00Z${tab}\$" "$(printf '%s\n' "$out" | sed -n 1p)"
CHECKOUT=box-b run_full "$c" lease check terraform 7
assert_eq "check from another checkout needs no login or checkout" 0 "$status"
CHECKOUT=box-b run_full "$c" lease take terraform 7 x
assert_eq "same login retake" 0 "$status"
LEASE_LOGIN=bob run_full "$c" lease release terraform 7
assert_eq "other login refused" 1 "$status"
CHECKOUT=box-b run_full "$c" lease release terraform 7
assert_eq "same login any checkout releases" 0 "$status"


# A lease an old codeo (1.0.14 or earlier) wrote: by: is the committer's email, no checkout:.
old_email_lease() { # <origin>
    local t
    t=$(mktemp -d "$scratch_root/old.XXXXXX")
    git clone -q -b codeo/intake "$1" "$t"
    mkdir -p "$t/.codeo/intake/leases"
    printf 'issue:   #7\nbranch:  feat/x\nby:      Old@Example.com\nsince:   2026-01-01T00:00:00Z\npurpose: p\n' > "$t/.codeo/intake/leases/terraform.md"
    git -C "$t" add -f -A
    git -C "$t" commit -q -m old
    git -C "$t" push -q origin codeo/intake
    rm -rf "$t"
}

case_desc="old_lease_with_email_by_is_not_released_by_its_own_caller"
o=$(origin_with)
c=$(clone_of "$o")
old_email_lease "$o"
git -C "$c" config user.email old@example.com
LEASE_LOGIN=alice run_full "$c" lease release terraform 7
assert_eq "the committer's email is not a holder" 1 "$status"
assert_contains "names lease steal" "lease steal" "$err"
assert_contains "says it predates holder checkouts" "predates holder checkouts" "$err"
assert_eq "still held" "issue:   #7" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md | head -n 1)"

case_desc="release_of_an_old_lease_held_by_a_login_names_the_holder"
o=$(origin_with)
c=$(clone_of "$o")
old_email_lease "$o"
t=$(mktemp -d "$scratch_root/oldlogin.XXXXXX")
git clone -q -b codeo/intake "$o" "$t"
edit_in_place 's/^by: .*/by:      bob/' "$t/.codeo/intake/leases/terraform.md"
git -C "$t" add -f -A
git -C "$t" commit -q -m login
git -C "$t" push -q origin codeo/intake
rm -rf "$t"
LEASE_LOGIN=alice run_full "$c" lease release terraform 7
assert_eq "a login that is not the caller" 1 "$status"
assert_contains "names the holder" "terraform is held by bob (#7) — only the holder releases it, or steals it once it is stale" "$err"
assert_eq "no predates line for a login" "" "$(grep -F "predates holder checkouts" <<<"$err")"

case_desc="old_lease_with_email_by_is_not_retaken_by_its_own_author"
o=$(origin_with)
c=$(clone_of "$o")
old_email_lease "$o"
git -C "$c" config user.email old@example.com
LEASE_LOGIN=alice run_full "$c" lease take terraform 7 x
assert_eq "exit" 1 "$status"
assert_contains "names steal" "steal" "$err"
assert_eq "still the old record" "Old@Example.com" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md | sed -n 's/^by: *//p')"

case_desc="release_by_other_issue_same_caller_names_the_issue_mismatch"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
run_full "$c" lease release dev 8
assert_eq "exit" 1 "$status"
assert_contains "mismatch line" "intake: dev is leased to #7, not #8 — only its holder releases it" "$err"
LEASE_LOGIN=bob run_full "$c" lease release dev 8
assert_contains "other login keeps new line" "dev is held by tester in box-a (#7)" "$err"

case_desc="no_login_refuses_write_verbs"
o=$(origin_with)
c=$(clone_of "$o")
for verb in "take dev 7 deploy" "wait dev 7" "release dev 7" "release-all 7"; do
    # shellcheck disable=SC2086
    LEASE_NO_LOGIN=1 run_full "$c" lease $verb
    assert_eq "$verb exit" 1 "$status"
    assert_contains "$verb codeo line" "codeo: cannot tell who you are" "$err"
done
assert_eq "nothing published" "" "$(leases_on "$o")"
assert_eq "no hooks" "" "$(cat "$HOOK_LOG")"

case_desc="list_tsv_has_checkout_column"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
CHECKOUT=box-b run_full "$c" lease list --tsv
assert_matches "held" "^held${tab}dev${tab}7${tab}tester${tab}${since}${tab}box-a\$" "$(printf '%s\n' "$out" | sed -n 1p)"
assert_matches "waiting" "^waiting${tab}dev${tab}9${tab}tester${tab}${since}${tab}box-a\$" "$(printf '%s\n' "$out" | sed -n 2p)"

# --- the queue is ordered by what origin accepted, not by what the writers stamped ----------------

o=$(origin_with)
c=$(clone_of "$o")
case_desc="queue_order_ignores_since"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 8
run_full "$c" lease wait dev 9
wait_since "$o" dev 8 "2099-01-01T00:00:00Z"
wait_since "$o" dev 9 "2000-01-01T00:00:00Z"
run_full "$c" lease release dev 7
run_full "$c" lease take dev 9 deploy
assert_eq "the later-accepted wait is refused" 1 "$status"
assert_contains "names #8" "#8's turn" "$err"
run_full "$c" lease take dev 8 deploy
assert_eq "the first accepted takes it" 0 "$status"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="future_since_cannot_extend_right_of_way"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 8
wait_since "$o" dev 8 "$(iso_in 31536000)"
run_full "$c" lease release dev 7
run_full "$c" lease take dev 5 deploy
assert_eq "still protected inside the grace" 1 "$status"
clock_ahead $((3600 + 60))
run_full "$c" lease take dev 5 deploy
clock_reset
assert_eq "a year-ahead stamp ends with the grace" 0 "$status"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="past_since_cannot_jump_the_queue"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
run_full "$c" lease wait dev 8
wait_since "$o" dev 8 "2000-01-01T00:00:00Z"
run_full "$c" lease release dev 7
run_full "$c" lease take dev 8 deploy
assert_eq "exit" 1 "$status"
assert_contains "names #9" "#9's turn" "$err"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="existing_grace_cases_unchanged"
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
run_full "$c" lease wait dev 5
run_full "$c" lease release dev 7
run_full "$c" lease take dev 3 deploy
assert_eq "head has right of way" 1 "$status"
assert_contains "names the head" "#9's turn" "$err"
clock_ahead $((3600 + 60))
run_full "$c" lease take dev 3 deploy
clock_reset
assert_eq "head lapsed, the next waiter follows" 1 "$status"
assert_contains "names the next" "#5's turn" "$err"
clock_ahead $((7200 + 60))
run_full "$c" lease take dev 3 deploy
clock_reset
assert_eq "both lapsed" 0 "$status"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="renewed_wait_keeps_its_queue_position"
run_full "$c" lease wait dev 9
run_full "$c" lease wait dev 5
clock_ahead $((3600 + 60))
run_full "$c" lease wait dev 9
clock_reset
assert_contains "renewed" "renewed" "$out"
run_full "$c" lease take dev 3 deploy
assert_eq "exit" 1 "$status"
assert_contains "the renewed wait is still first" "#9's turn" "$err"

o=$(origin_with)
c=$(clone_of "$o")
case_desc="re_added_wait_gets_a_new_position"
run_full "$c" lease wait dev 9
run_full "$c" lease wait dev 5
run_full "$c" lease release-all 9
run_full "$c" lease wait dev 9
run_full "$c" lease take dev 3 deploy
assert_eq "exit" 1 "$status"
assert_contains "the earlier-recorded wait is first" "#5's turn" "$err"


# --- lease steal -------------------------------------------------------------------------------


# A clone on a branch origin does not have, so the holder's branch counts for nothing.
steal_world() { # <resource> [holder issue]
    o=$(origin_with)
    c=$(clone_of "$o")
    HOOK_ORIGIN=$o
    git -C "$c" checkout -q -b feat/x
    LEASE_LOGIN=alice CHECKOUT=box-a run_full "$c" lease take "$1" "${2:-7}" deploy
}
# Rewrites a held lease's since: on origin, to age it.
age_lease() { # <origin> <lease file stem> <iso>
    local t
    t=$(mktemp -d "$scratch_root/al.XXXXXX")
    git clone -q -b codeo/intake "$1" "$t"
    edit_in_place "s/^since:.*/since:   $3/" "$t/.codeo/intake/leases/$2.md"
    git -C "$t" add -A
    git -C "$t" commit -q -m "age $2"
    git -C "$t" push -q origin codeo/intake
    rm -rf "$t"
}
# Plants a live signal on origin, as live.sh beat would publish it.
plant_signal() { # <origin> <issue> <login> <machine> [age seconds]
    local sha
    sha=$(git -C "$1" commit-tree "$(git -C "$1" hash-object -t tree /dev/null)" \
        -m "$(printf 'codeo live signal\n\nissue: %s\nuser: %s\nmachine: %s\nhost: local\nbeat: %s\n' "$2" "$3" "$4" "$(($(date +%s) - ${5:-0}))")")
    git -C "$1" update-ref "refs/codeo/live/$2/$3/$4" "$sha"
}
steal() { # <issue> <reason> [resource]  — as bob in box-b
    LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease steal "${3:-terraform}" "$1" "$2"
}
stolen_files() { git -C "$o" ls-tree -r --name-only codeo/intake -- .codeo/intake/leases/stolen; }
old=2000-01-01T00:00:00Z

case_desc="old_lease_with_email_by_can_be_stolen_by_age"
o=$(origin_with); c=$(clone_of "$o"); HOOK_ORIGIN=$o
git -C "$c" checkout -q -b feat/x
old_email_lease "$o"
steal 9 "the old holder is gone"
assert_eq "exit" 0 "$status"
assert_contains "holder now #9" "issue:   #9" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md)"

case_desc="old_lease_with_email_by_is_not_live"
o=$(origin_with); c=$(clone_of "$o"); HOOK_ORIGIN=$o
git -C "$c" checkout -q -b feat/x
old_email_lease "$o"
plant_signal "$o" 7 alice box-a 30
steal 9 "a signal does not make an email a holder"
assert_eq "exit" 0 "$status"
assert_contains "holder now #9" "issue:   #9" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md)"

case_desc="steal_not_held_refused"
o=$(origin_with); c=$(clone_of "$o")
steal 9 "it is idle"
assert_eq "exit" 1 "$status"
assert_contains "line" "terraform is not held" "$err"
assert_eq "nothing written" "" "$(leases_on "$o")"

case_desc="steal_own_refused"
steal_world terraform 7
LEASE_LOGIN=alice CHECKOUT=box-a run_full "$c" lease steal terraform 7 "mine already"
assert_eq "exit" 1 "$status"
assert_contains "line" "#7 already holds terraform" "$err"

case_desc="steal_needs_reason"
steal_world terraform 7
age_lease "$o" terraform "$old"
steal 9 ""
assert_eq "empty exit" 1 "$status"
assert_contains "empty line" "reason" "$err"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease steal terraform 9
assert_eq "missing exit" 1 "$status"
assert_eq "still held by 7" "issue:   #7" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md | head -n 1)"

case_desc="steal_refused_for_live_holder"
steal_world terraform 7
age_lease "$o" terraform "$old"
plant_signal "$o" 7 alice box-a 30
steal 9 "gone quiet"
assert_eq "exit" 1 "$status"
assert_contains "line" "#7 by alice in box-a is live" "$err"
assert_contains "who" "alice on box-a" "$err"
assert_eq "no record" "" "$(stolen_files)"
case_desc="steal_ignores_another_machines_signal"
plant_signal "$o" 7 alice box-z 30
git -C "$o" update-ref -d refs/codeo/live/7/alice/box-a
steal 9 "gone quiet"
assert_eq "other machine does not hold it up" 0 "$status"

case_desc="steal_refused_when_signals_unreadable"
steal_world terraform 7
age_lease "$o" terraform "$old"
intake=$stub_intake LIVE_FETCH_FAILS=1 steal 9 "gone quiet"
intake=$real_intake
assert_eq "exit" 1 "$status"
assert_contains "line" "cannot read the live signals" "$err"
assert_contains "reason" "origin said no" "$err"
assert_eq "no record" "" "$(stolen_files)"

case_desc="steal_refused_within_stale_bound"
steal_world terraform 7
steal 9 "impatient"
assert_eq "exit" 1 "$status"
assert_matches "line" "not stale until [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z" "$err"
assert_eq "no record" "" "$(stolen_files)"
case_desc="steal_branch_tip_counts_as_a_sign_of_life"
age_lease "$o" terraform "$old"
git -C "$c" push -q origin feat/x
steal 9 "impatient"
assert_eq "exit" 1 "$status"
assert_contains "evidence" "feat/x" "$err"
case_desc="steal_old_branch_tip_does_not"
git -C "$c" commit -q --allow-empty -m old --date="$old"
GIT_COMMITTER_DATE="$old" git -C "$c" commit -q --amend --allow-empty --no-edit --date="$old"
git -C "$c" push -q -f origin feat/x
steal 9 "impatient"
assert_eq "exit" 0 "$status"

case_desc="steal_reads_an_impossible_since_as_no_sign_of_life"
steal_world terraform 7
age_lease "$o" terraform 2099-02-30T00:00:00Z
steal 9 "the since: is not a time"
assert_eq "exit" 0 "$status"
assert_contains "holder now #9" "issue:   #9" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md)"

case_desc="steal_allowed_when_stale"
steal_world terraform 7
age_lease "$o" terraform "$old"
before=$(git -C "$o" rev-parse codeo/intake)
run_full "$c" lease wait terraform 9
before=$(git -C "$o" rev-parse codeo/intake)
CODEO_LEASE_STALE_SECONDS=100 steal 9 "the session died"
assert_eq "exit" 0 "$status"
assert_contains "line" "#9 stole terraform from #7" "$out"
assert_eq "one commit" 1 "$(git -C "$o" rev-list --count "$before..codeo/intake")"
text=$(lease_on terraform)
assert_contains "issue" "issue:   #9" "$text"
assert_contains "by" "by:      bob" "$text"
assert_contains "checkout" "checkout: box-b" "$text"
assert_contains "stolen-from" "stolen-from: #7 by alice in box-a" "$text"
assert_matches "record name" "^\.codeo/intake/leases/stolen/terraform-9-[0-9]{8}T[0-9]{6}Z\.md$" "$(stolen_files)"
rec=$(git -C "$o" show "codeo/intake:$(stolen_files)")
assert_contains "record reason" "the session died" "$rec"
assert_contains "record resource" "terraform" "$rec"
assert_contains "record holder" "#7 by alice in box-a" "$rec"
assert_contains "record since" "$old" "$rec"
assert_contains "record evidence" "since" "$rec"
assert_not_contains "own wait dropped" "waiting/terraform-9.md" "$(leases_on "$o")"
assert_eq "one change" 1 "$(changes)"
run_full "$c" lease list
assert_contains "list shows it" "stolen-from: #7 by alice in box-a" "$out"

case_desc="stolen_record_survives_release"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease release terraform 9
assert_eq "release exit" 0 "$status"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease release-all 9
assert_matches "record kept" "terraform-9-" "$(stolen_files)"
assert_not_contains "lease gone" "terraform.md" "$(leases_on "$o" | grep -v stolen)"

case_desc="steal_by_owner_skips_age_not_live"
steal_world terraform 7
printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
intake=$stub_intake LOCK_VERIFY_RC=0 LEASE_LOGIN=alice CHECKOUT=box-b run_full "$c" lease steal terraform 7 "my other box died"
intake=$real_intake
assert_eq "owner exit" 0 "$status"
assert_contains "stolen-from" "stolen-from: #7 by alice in box-a" "$(lease_on terraform)"
steal_world terraform 7
printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
plant_signal "$o" 7 alice box-a 30
intake=$stub_intake LOCK_VERIFY_RC=0 LEASE_LOGIN=alice CHECKOUT=box-b run_full "$c" lease steal terraform 7 "my other box died"
intake=$real_intake
assert_eq "live still refused" 1 "$status"
assert_contains "live line" "is live" "$err"
steal_world terraform 7
printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
intake=$stub_intake LOCK_VERIFY_RC=1 LEASE_LOGIN=alice CHECKOUT=box-b run_full "$c" lease steal terraform 7 "not verified"
intake=$real_intake
assert_eq "unverified owner is bound by age" 1 "$status"
assert_contains "age line" "not stale until" "$err"

case_desc="steal_respects_queue"
steal_world terraform 7
age_lease "$o" terraform "$old"
LEASE_LOGIN=carol CHECKOUT=box-c run_full "$c" lease wait terraform 5
steal 9 "mine now"
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#5's turn" "$err"
assert_eq "no record" "" "$(stolen_files)"

case_desc="steal_respects_queue_after_grace"
steal_world terraform 7
age_lease "$o" terraform "$old"
LEASE_LOGIN=carol CHECKOUT=box-c run_full "$c" lease wait terraform 5
sleep 3
CODEO_LEASE_GRACE_SECONDS=1 steal 9 "mine now"
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#5's turn" "$err"
assert_eq "no record" "" "$(stolen_files)"
CODEO_LEASE_GRACE_SECONDS=1 steal 5 "my turn"
assert_eq "the head steals" 0 "$status"

case_desc="steal_by_owner_is_not_held_by_the_queue"
steal_world terraform 7
printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
LEASE_LOGIN=carol CHECKOUT=box-c run_full "$c" lease wait terraform 5
sleep 3
intake=$stub_intake LOCK_VERIFY_RC=0 CODEO_LEASE_GRACE_SECONDS=1 LEASE_LOGIN=alice CHECKOUT=box-b run_full "$c" lease steal terraform 7 "my other box died"
intake=$real_intake
assert_eq "owner exit" 0 "$status"
assert_contains "stolen-from" "stolen-from: #7 by alice in box-a" "$(lease_on terraform)"

case_desc="steal_by_same_issue_non_owner_meets_the_queue"
steal_world terraform 7
printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
age_lease "$o" terraform "$old"
LEASE_LOGIN=carol CHECKOUT=box-c run_full "$c" lease wait terraform 5
sleep 3
intake=$stub_intake LOCK_VERIFY_RC=1 CODEO_LEASE_GRACE_SECONDS=1 LEASE_LOGIN=alice CHECKOUT=box-b run_full "$c" lease steal terraform 7 "not verified"
intake=$real_intake
assert_eq "non-owner exit" 1 "$status"
assert_contains "names the head" "#5's turn" "$err"

case_desc="steal_drops_callers_wait"
steal_world terraform 7
age_lease "$o" terraform "$old"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease wait terraform 9
assert_contains "waiting" "waiting/terraform-9.md" "$(leases_on "$o")"
steal 9 "my turn"
assert_eq "exit" 0 "$status"
assert_not_contains "wait gone" "waiting/terraform-9.md" "$(leases_on "$o")"

case_desc="steal_environment_runs_hooks_once"
steal_world dev 7
age_lease "$o" dev "$old"
steal 9 "env abandoned" dev
assert_eq "exit" 0 "$status"
assert_eq "hooks" "start preflight activate" "$(hooks_run)"
assert_contains "published first" "start #9 dev published" "$(cat "$HOOK_LOG")"
assert_eq "one change" 1 "$(changes)"
assert_contains "holds" "stolen-from: #7 by alice in box-a" "$(lease_on dev)"

case_desc="steal_hook_failure_releases_and_keeps_record"
steal_world dev 7
age_lease "$o" dev "$old"
HOOK_FAIL=activate steal 9 "env abandoned" dev
assert_eq "exit" 1 "$status"
assert_eq "hooks then revoke" "start preflight activate revoke" "$(hooks_run)"
assert_not_contains "lease released" "dev.md" "$(leases_on "$o" | grep -v stolen)"
assert_matches "record stays" "dev-9-" "$(stolen_files)"

case_desc="steal_environment_is_not_run_by_a_loser"
steal_world dev 7
steal 9 "too early" dev
assert_eq "exit" 1 "$status"
assert_eq "no hooks" "" "$(cat "$HOOK_LOG")"

case_desc="two_simultaneous_steals_one_wins"
for round in 1 2 3 4 5; do
    o=$(origin_with)
    c1=$(clone_of "$o"); c2=$(clone_of "$o")
    for cc in "$c1" "$c2"; do git -C "$cc" checkout -q -b feat/x; done
    LEASE_LOGIN=alice CHECKOUT=box-a run_full "$c1" lease take terraform 7 deploy
    age_lease "$o" terraform "$old"
    rm -f "$scratch_root"/sim.*
    (cd "$c1" && LEASE_LOGIN=bob CODEO_MACHINE=box-b PATH="$stub_bin:$PATH" bash "$intake" lease steal terraform 8 "first" >"$scratch_root/sim.o1" 2>"$scratch_root/sim.e1" || rc=$?; echo ${rc:-0} >"$scratch_root/sim.r1") &
    (cd "$c2" && LEASE_LOGIN=carol CODEO_MACHINE=box-c PATH="$stub_bin:$PATH" bash "$intake" lease steal terraform 9 "second" >"$scratch_root/sim.o2" 2>"$scratch_root/sim.e2" || rc=$?; echo ${rc:-0} >"$scratch_root/sim.r2") &
    wait
    r1=$(cat "$scratch_root/sim.r1"); r2=$(cat "$scratch_root/sim.r2")
    assert_eq "round $round exactly one wins" "0 1" "$( (( r1 < r2 )) && echo "$r1 $r2" || echo "$r2 $r1")"
    winner=$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md | sed -n 's/^issue: *#//p')
    [[ $r1 == 0 ]] && want=8 || want=9
    assert_eq "round $round the winner holds it" "$want" "$winner"
    assert_eq "round $round one record" 1 "$(git -C "$o" ls-tree -r --name-only codeo/intake -- .codeo/intake/leases/stolen | wc -l | tr -d ' ')"
done


# --- lease steal: review fixes ------------------------------------------------------------------

case_desc="unknown_verb_prints_usage_and_creates_nothing"
o=$(origin_with); c=$(clone_of "$o")
run_full "$c" lease bogus
assert_eq "exit" 1 "$status"
assert_contains "usage names steal" 'steal <resource> <N> "<reason>"' "$err"
assert_eq "no stray file" "" "$(ls "$c" | grep -x reason || true)"

# A git that fails the fetch and the ls-remote of one branch, whatever else happens.
gitfail_bin="$scratch_root/gitfail-bin"
mkdir -p "$gitfail_bin"
real_git=$(command -v git)
cat > "$gitfail_bin/git" <<STUB
#!/usr/bin/env bash
if [[ -n \${GIT_FAIL_BRANCH:-} && "\$*" == *"refs/heads/\$GIT_FAIL_BRANCH"* && ( "\$1" == fetch || "\$1" == ls-remote ) ]]; then
    echo "fatal: unable to access origin" >&2; exit 128
fi
exec $real_git "\$@"
STUB
chmod +x "$gitfail_bin/git"

case_desc="steal_refused_when_the_branch_cannot_be_read"
steal_world terraform 7
age_lease "$o" terraform "$old"
git -C "$c" push -q origin feat/x
saved_path=$PATH
PATH="$gitfail_bin:$PATH"
GIT_FAIL_BRANCH=feat/x steal 9 "looks idle"
PATH=$saved_path
assert_eq "exit" 1 "$status"
assert_contains "line" "could not read feat/x on origin" "$err"
assert_eq "no record" "" "$(stolen_files)"

case_desc="steal_absent_branch_counts_for_nothing"
steal_world terraform 7
age_lease "$o" terraform "$old"
PATH="$gitfail_bin:$PATH"
GIT_FAIL_BRANCH=some-other-branch steal 9 "looks idle"
PATH=$saved_path
assert_eq "exit" 0 "$status"

case_desc="stolen_record_names_are_unique_within_one_second"
fixed_bin="$scratch_root/fixed-bin"
mkdir -p "$fixed_bin"
cat > "$fixed_bin/date" <<STUB
#!/usr/bin/env bash
if [[ "\$*" == "-u +%Y%m%dT%H%M%SZ" ]]; then echo 20300101T000000Z; else exec $real_date "\$@"; fi
STUB
chmod +x "$fixed_bin/date"
steal_world terraform 7
PATH="$fixed_bin:$PATH"
age_lease "$o" terraform "$old"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease steal terraform 9 "first"
assert_eq "first exit" 0 "$status"
age_lease "$o" terraform "$old"
LEASE_LOGIN=carol CHECKOUT=box-c run_full "$c" lease steal terraform 5 "second"
assert_eq "second exit" 0 "$status"
age_lease "$o" terraform "$old"
LEASE_LOGIN=bob CHECKOUT=box-b run_full "$c" lease steal terraform 9 "third"
assert_eq "third exit" 0 "$status"
PATH=$saved_path
assert_eq "three distinct records" 3 "$(stolen_files | wc -l | tr -d ' ')"
assert_eq "both of #9's kept" 2 "$(stolen_files | grep -c 'terraform-9-20300101T000000Z')"


# --- final review: labels agree in a hosted web session; abort_take survives a failed build ----------

case_desc="steal_refused_for_a_live_holder_in_a_web_session_with_a_local_lock"
o=$(origin_with); c=$(clone_of "$o"); HOOK_ORIGIN=$o
git -C "$c" checkout -q -b feat/x
printf 'issue: 7\nbranch: feat/x\nhost: local\n' > "$c/.codeo/active"
web_env=(env -u CODEO_MACHINE LEASE_LOGIN=alice CLAUDE_CODE_REMOTE=true CLAUDE_CODE_REMOTE_SESSION_ID=cse_abcdef0123456789 PATH="$stub_bin:$PATH")
(cd "$c" && "${web_env[@]}" bash "$intake" lease take terraform 7 deploy >/dev/null 2>&1)
assert_matches "lease recorded the web label" "checkout: web-abcdef01" "$(lease_on terraform)"
(cd "$c" && "${web_env[@]}" bash "$plugin_root/scripts/live.sh" beat --force >/dev/null 2>&1) || true
age_lease "$o" terraform "$old"
steal 9 "gone quiet"
assert_eq "exit" 1 "$status"
assert_contains "refused as live" "is live" "$err"
assert_eq "no record" "" "$(stolen_files)"

case_desc="abort_take_revokes_even_when_its_removal_cannot_be_built"
fail_commit_bin="$scratch_root/failcommit-bin"
mkdir -p "$fail_commit_bin"
cat > "$fail_commit_bin/git" <<STUB
#!/usr/bin/env bash
if [[ "\$1" == commit-tree && "\$*" == *"a hook refused it"* ]]; then echo "fatal: cannot commit" >&2; exit 128; fi
exec $real_git "\$@"
STUB
chmod +x "$fail_commit_bin/git"
o=$(origin_with); c=$(clone_of "$o"); HOOK_ORIGIN=$o
saved_path=$PATH
PATH="$fail_commit_bin:$PATH"
HOOK_FAIL=activate run_full "$c" lease take dev 7 deploy
PATH=$saved_path
assert_eq "exit" 1 "$status"
assert_eq "revoke still ran" "start preflight activate revoke" "$(hooks_run)"
assert_contains "release line" "release it with: intake.sh lease release dev 7" "$err"

# --- fix round A (#196): same-identity racers, check's identity failure, abort_take ---------------

for variant in ok fail same_second; do
    fresh_env
    c2=$(clone_of "$o")
    race_dir=$scratch_root/race-$variant
    rm -rf "$race_dir"; mkdir -p "$race_dir/bin"
    sleep_pre="sleep 1.1  # a later second, so the two commits are not byte-identical"
    extra_path=
    if [[ $variant == same_second ]]; then
        # Both takers build in the very same second: same parent, tree, author, committer and
        # date, so only what each process adds of its own keeps the two commits apart.
        sleep_pre=:
        mkdir -p "$race_dir/fake"
        printf "#!/usr/bin/env bash\nif [[ \"\$*\" == \"-u +%%Y-%%m-%%dT%%H:%%M:%%SZ\" ]]; then echo 2030-01-01T00:00:00Z; else exec %s \"\$@\"; fi\n" "$real_date" > "$race_dir/fake/date"
        chmod +x "$race_dir/fake/date"
        extra_path=$race_dir/fake:
        export GIT_AUTHOR_DATE="2030-01-01T00:00:00Z" GIT_COMMITTER_DATE="2030-01-01T00:00:00Z"
    fi
    # The loser's first push is preceded by a winner with the very same login and checkout, taking
    # the same issue with a slow activate: it publishes, then is still inside its hooks when the
    # loser's push is refused and the loser reads the holder again.
    cat > "$race_dir/bin/git" <<STUB
#!/usr/bin/env bash
if [[ "\$1" == push && ! -e "$race_dir/raced" ]]; then
    touch "$race_dir/raced"; $sleep_pre
    ( cd "$c" && PATH="$extra_path$stub_bin:$PATH" HOOK_SLEEP_AT=activate HOOK_SLEEP=2 CODEO_MACHINE=box-a bash "$intake" lease take dev 7 deploy >"$race_dir/w.out" 2>"$race_dir/w.err"; echo \$? > "$race_dir/w.rc" ) &
    for _ in \$(seq 100); do
        $real_git -C "$o" cat-file -e codeo/intake:.codeo/intake/leases/dev.md 2>/dev/null && break
        sleep 0.1
    done
fi
exec $real_git "\$@"
STUB
    chmod +x "$race_dir/bin/git"
    : > "$HOOK_LOG"
    status=0
    if [[ $variant == fail ]]; then export HOOK_FAIL=activate; fi
    (cd "$c2" && PATH="$race_dir/bin:$extra_path$stub_bin:$PATH" CODEO_MACHINE=box-a bash "$intake" lease take dev 7 deploy >"$race_dir/l.out" 2>"$race_dir/l.err") || status=$?
    for _ in $(seq 100); do [[ -e $race_dir/w.rc ]] && break; sleep 0.1; done
    unset HOOK_FAIL GIT_AUTHOR_DATE GIT_COMMITTER_DATE
    winner_rc=$(cat "$race_dir/w.rc" 2>/dev/null || echo none)
    case_desc="same_identity_racer ($variant)"
    assert_eq "loser exit" 1 "$status"
    assert_contains "loser says why" "a concurrent take by the same login and checkout won dev" "$(cat "$race_dir/l.err")"
    assert_not_contains "loser reports no success" "already holds" "$(cat "$race_dir/l.out")"
    if [[ $variant != fail ]]; then
        assert_eq "winner exit" 0 "$winner_rc"
        assert_eq "hooks ran once" "start preflight activate" "$(hooks_run)"
        assert_eq "lease held" ".codeo/intake/leases/dev.md" "$(leases_on "$o")"
    else
        assert_eq "winner exit" 1 "$winner_rc"
        assert_eq "one revoke, from the winner" "start preflight activate revoke" "$(hooks_run)"
        assert_eq "no lease on origin" "" "$(leases_on "$o")"
    fi
done

case_desc="check_exits_2_when_identity_cannot_be_resolved"
fresh_env
run_full "$c" lease take dev 7 deploy
LEASE_NO_LOGIN=1 run_full "$c" lease check dev 7
assert_eq "exit" 2 "$status"
assert_contains "codeo line" "codeo: cannot tell who you are" "$err"
assert_contains "intake line" "intake: cannot tell who is asking" "$err"

case_desc="a_failed_steal_fires_onLeaseChange_for_the_removal"
steal_world dev 7
age_lease "$o" dev "$old"
HOOK_FAIL=activate steal 9 "env abandoned" dev
assert_eq "exit" 1 "$status"
assert_eq "one change, for the removal" "change #9 dev" "$(cat "$CHANGE_LOG")"

case_desc="a_failed_take_that_dropped_a_wait_fires_onLeaseChange"
fresh_env
run_full "$c" lease wait dev 7
HOOK_FAIL=activate run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_eq "one change" "change #7 dev" "$(cat "$CHANGE_LOG")"

case_desc="a_failed_take_with_an_identical_net_state_fires_nothing"
fresh_env
HOOK_FAIL=activate run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_eq "no change" 0 "$(changes)"

case_desc="abort_take_leaves_a_lease_another_checkout_now_holds"
fresh_env
HOOK_REWRITE_AT=activate HOOK_FAIL=activate run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_contains "the new holder's lease stays" "checkout: box-z" "$(lease_text)"
assert_not_contains "no removal claimed" "was removed" "$err"
assert_eq "no change fired" 0 "$(changes)"

# --- fix round A2 (#196): the take refusal of an old lease, and a lost steal by the issue's owner ---

case_desc="take_refusal_of_an_old_lease_names_no_empty_checkout"
fresh_env
LEASE_LOGIN=carol run_full "$c" lease take dev 7 deploy
t=$(mktemp -d "$scratch_root/old.XXXXXX")
git clone -q -b codeo/intake "$o" "$t"
edit_in_place '/^checkout:/d' "$t/.codeo/intake/leases/dev.md"
git -C "$t" commit -qam "old lease: no checkout"
git -C "$t" push -q origin codeo/intake
rm -rf "$t"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_matches "line" "taken by carol since ${since}; this is tester in box-a" "$err"
assert_not_contains "no empty checkout" " in  since" "$err"
assert_eq "no hooks" "" "$(cat "$HOOK_LOG")"
# A lease that does record a checkout still names it.
fresh_env
LEASE_LOGIN=carol CHECKOUT=box-z run_full "$c" lease take dev 7 deploy
run_full "$c" lease take dev 7 deploy
assert_contains "checkout named" "taken by carol in box-z since" "$err"

for variant in distinct same_second; do
    case_desc="steal_owner_racer ($variant)"
    steal_world dev 7
    c2=$(clone_of "$o")
    git -C "$c2" checkout -q -b feat/x
    printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
    printf 'issue: 7\nhost: local\n' > "$c2/.codeo/active"
    race_dir=$scratch_root/steal-race-$variant
    rm -rf "$race_dir"; mkdir -p "$race_dir/bin"
    sleep_pre="sleep 1.1"
    extra_path=
    if [[ $variant == same_second ]]; then
        sleep_pre=:
        mkdir -p "$race_dir/fake"
        printf "#!/usr/bin/env bash\nif [[ \"\$*\" == \"-u +%%Y-%%m-%%dT%%H:%%M:%%SZ\" ]]; then echo 2030-01-01T00:00:00Z; else exec %s \"\$@\"; fi\n" "$real_date" > "$race_dir/fake/date"
        chmod +x "$race_dir/fake/date"
        extra_path=$race_dir/fake:
        export GIT_AUTHOR_DATE="2030-01-01T00:00:00Z" GIT_COMMITTER_DATE="2030-01-01T00:00:00Z"
    fi
    # Before the loser's first push, the issue's other checkout steals the lease and sits in its slow activate.
    cat > "$race_dir/bin/git" <<STUB
#!/usr/bin/env bash
if [[ "\$1" == push && ! -e "$race_dir/raced" ]]; then
    touch "$race_dir/raced"; $sleep_pre
    ( cd "$c" && PATH="$extra_path$stub_bin:$PATH" HOOK_SLEEP_AT=activate HOOK_SLEEP=2 CODEO_MACHINE=box-b LEASE_LOGIN=alice LOCK_VERIFY_RC=0 bash "$stub_intake" lease steal dev 7 "box died" >"$race_dir/w.out" 2>"$race_dir/w.err"; echo \$? > "$race_dir/w.rc" ) &
    for _ in \$(seq 100); do
        grep -q 'checkout: box-b' <($real_git -C "$o" show codeo/intake:.codeo/intake/leases/dev.md 2>/dev/null) && break
        sleep 0.1
    done
fi
exec $real_git "\$@"
STUB
    chmod +x "$race_dir/bin/git"
    : > "$HOOK_LOG"
    status=0
    (cd "$c2" && PATH="$race_dir/bin:$extra_path$stub_bin:$PATH" CODEO_MACHINE=box-c LEASE_LOGIN=alice LOCK_VERIFY_RC=0 bash "$stub_intake" lease steal dev 7 "box died" >"$race_dir/l.out" 2>"$race_dir/l.err") || status=$?
    for _ in $(seq 100); do [[ -e $race_dir/w.rc ]] && break; sleep 0.1; done
    unset GIT_AUTHOR_DATE GIT_COMMITTER_DATE
    assert_eq "loser exit" 1 "$status"
    assert_eq "winner exit" 0 "$(cat "$race_dir/w.rc" 2>/dev/null || echo none)"
    assert_eq "loser line" "intake: a concurrent steal or take by #7 won dev — it runs its own hooks; look at who holds it with: intake.sh lease list" "$(tail -n 1 "$race_dir/l.err")"
    assert_eq "hooks ran once" "start preflight activate" "$(hooks_run)"
    assert_eq "one stolen record" 1 "$(stolen_files | grep -c . || true)"
    assert_contains "winner holds" "checkout: box-b" "$(lease_on dev)"
done

case_desc="steal_owner_survives_an_unrelated_commit_on_the_intake_branch"
steal_world dev 7
c3=$(clone_of "$o")
printf 'issue: 7\nhost: local\n' > "$c/.codeo/active"
race_dir=$scratch_root/steal-unrelated
rm -rf "$race_dir"; mkdir -p "$race_dir/bin"
# Before the steal's first push, another issue records a wait for another resource: the push is refused, the lease unchanged.
cat > "$race_dir/bin/git" <<STUB
#!/usr/bin/env bash
if [[ "\$1" == push && ! -e "$race_dir/raced" ]]; then
    touch "$race_dir/raced"
    ( cd "$c3" && PATH="$stub_bin:\${PATH#$race_dir/bin:}" LEASE_LOGIN=carol CODEO_MACHINE=box-d bash "$intake" lease wait terraform 9 >/dev/null 2>&1 )
fi
exec $real_git "\$@"
STUB
chmod +x "$race_dir/bin/git"
: > "$HOOK_LOG"
status=0
(cd "$c" && PATH="$race_dir/bin:$stub_bin:$PATH" CODEO_MACHINE=box-b LEASE_LOGIN=alice LOCK_VERIFY_RC=0 bash "$stub_intake" lease steal dev 7 "box died" >"$race_dir/o" 2>"$race_dir/e") || status=$?
assert_eq "exit" 0 "$status"
assert_not_contains "no false race line" "concurrent steal" "$(cat "$race_dir/e")"
assert_eq "hooks ran once" "start preflight activate" "$(hooks_run)"
assert_eq "one stolen record" 1 "$(stolen_files | grep -c . || true)"
assert_contains "caller holds" "checkout: box-b" "$(lease_on dev)"

# --- F2 (#194): a lease record with no readable issue line is unreadable, not free -------------------

# Publishes a dev lease with by: and checkout: but no issue: line, as another engineer's checkout.
unreadable_world() {
    fresh_env
    t=$(mktemp -d "$scratch_root/unreadable.XXXXXX")
    git clone -q -b codeo/intake "$o" "$t"
    mkdir -p "$t/.codeo/intake/leases"
    printf 'by:      carol\ncheckout: box-z\nsince:   2030-01-01T00:00:00Z\n' > "$t/.codeo/intake/leases/dev.md"
    git -C "$t" add -f .codeo/intake/leases/dev.md
    git -C "$t" commit -qm "a lease with no issue line"
    git -C "$t" push -q origin codeo/intake
    rm -rf "$t"
    before=$(git -C "$o" rev-parse codeo/intake)
}

for verb in take check release; do
    case_desc="a_lease_without_an_issue_line_is_not_free ($verb)"
    unreadable_world
    case $verb in
        take) run_full "$c" lease take dev 9 x ;;
        check) run_full "$c" lease check dev 9 ;;
        release) run_full "$c" lease release dev 9 ;;
    esac
    assert_eq "exit" 2 "$status"
    assert_contains "says unreadable" "dev's lease record is unreadable — nothing was changed" "$err"
    assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"
    assert_eq "no hooks" "" "$(cat "$HOOK_LOG")"
    assert_eq "no change hook" 0 "$(changes)"
done

# unreadable_world's record is also unreadable to the other callers of holder: steal, release-all,
# wait and the lease list. Each refuses (or shows the record as unreadable) and changes nothing.
for verb in steal wait release-all; do
    case_desc="an_unreadable_lease_is_refused_not_skipped ($verb)"
    unreadable_world
    case $verb in
        steal) LEASE_LOGIN=alice run_full "$c" lease steal dev 9 "box died" ;;
        wait) run_full "$c" lease wait dev 9 ;;
        release-all) run_full "$c" lease release-all 9 ;;
    esac
    assert_eq "exit" 2 "$status"
    assert_contains "says unreadable" "dev's lease record is unreadable — nothing was changed" "$err"
    assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"
    assert_eq "no hooks" "" "$(cat "$HOOK_LOG")"
    assert_eq "no change hook" 0 "$(changes)"
done

case_desc="release_all_changes_nothing_when_a_later_lease_is_unreadable"
unreadable_world
run_full "$c" lease take terraform 9 x
before=$(git -C "$o" rev-parse codeo/intake)
run_full "$c" lease release-all 9
assert_eq "exit" 2 "$status"
assert_contains "names the resource" "dev's lease record is unreadable" "$err"
assert_eq "the readable lease stays too" "$before" "$(git -C "$o" rev-parse codeo/intake)"

case_desc="list_shows_an_unreadable_record_rather_than_skipping_it"
unreadable_world
run_full "$c" lease list --tsv
assert_eq "exit" 0 "$status"
assert_eq "tsv row" "held${tab}dev${tab}unreadable" "$(cut -f1-3 <<<"$out")"
run_full "$c" lease list
assert_eq "exit" 0 "$status"
assert_contains "human header" "== dev — held (lease record unreadable)" "$out"

# --- G7 (#194): release-all and wait need the issue's verified owner ------------------------------

case_desc="release_all_refused_for_another_engineers_issue"
o=$(origin_with)
c=$(clone_of "$o")
LEASE_LOGIN=alice run_full "$c" lease take terraform 7 x
LEASE_LOGIN=alice run_full "$c" lease wait dev 7
before=$(git -C "$o" rev-parse codeo/intake)
LEASE_LOGIN=bob LOCK_VERIFY_RC=1 run_full "$c" lease release-all 7
assert_eq "exit" 1 "$status"
assert_contains "line" "intake: #7 is not yours to change — lock: the verified login is not this issue's owner" "$err"
assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"
assert_contains "wait file stays" "waiting/dev-7.md" "$(leases_on "$o")"
assert_contains "lease stays" "terraform.md" "$(leases_on "$o")"
case_desc="release_all_refused_when_the_lock_names_another_issue"
printf 'issue: 8\n' > "$c/.codeo/active"
NO_LOCK=1 LOCK_VERIFY_RC=0 run_full "$c" lease release-all 7
assert_eq "exit" 1 "$status"
assert_contains "line" "intake: #7 is not yours to change" "$err"
rm -f "$c/.codeo/active"
NO_LOCK=1 LOCK_VERIFY_RC=0 run_full "$c" lease release-all 7
assert_eq "no lock exit" 1 "$status"
assert_contains "no lock line" "intake: #7 is not yours to change" "$err"
assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"

case_desc="wait_refused_for_another_engineers_issue"
o=$(origin_with)
c=$(clone_of "$o")
LEASE_LOGIN=alice run_full "$c" lease wait dev 9
before=$(git -C "$o" rev-parse codeo/intake)
LEASE_LOGIN=bob LOCK_VERIFY_RC=1 run_full "$c" lease wait dev 9
assert_eq "exit" 1 "$status"
assert_contains "line" "intake: #9 is not yours to change — " "$err"
assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"
assert_contains "wait stays" "waiting/dev-9.md" "$(leases_on "$o")"
assert_eq "no change hook" 0 "$(changes)"

for verb in release-all wait; do
    case_desc="hosted_${verb//-/_}_after_override_passes"
    o=$(origin_with); c=$(clone_of "$o")
    mkdir -p "$c/.codeo/7"
    printf '# Init\n\n## Notes\n\n- 2026-12-05 — override: alice over unverified: "x"\n' > "$c/.codeo/7/init.md"
    if [[ $verb == wait ]]; then args=(lease wait dev 7); else args=(lease release-all 7); fi
    LOCK_VERIFY_HOSTED=1 run_full "$c" "${args[@]}"
    assert_eq "exit" 0 "$status"

    case_desc="hosted_${verb//-/_}_without_override_refuses"
    o=$(origin_with); c=$(clone_of "$o")
    mkdir -p "$c/.codeo/7"
    printf '# Init\n\n## Notes\n\n' > "$c/.codeo/7/init.md"
    LOCK_VERIFY_HOSTED=1 run_full "$c" "${args[@]}"
    assert_eq "exit" 1 "$status"
    assert_contains "line" "is not yours to change" "$err"
done

# A hosted web session: GET /user is refused and the login is the unverified CODEO_GITHUB_LOGIN. take,
# release and steal then need a recorded override naming it, as release-all and wait do.
hosted() { LEASE_NO_LOGIN=1 CLAUDE_CODE_REMOTE=true CODEO_GITHUB_LOGIN=${HOSTED_LOGIN:-alice} LOCK_VERIFY_HOSTED=1 "$@"; }
hosted_world() {
    o=$(origin_with); c=$(clone_of "$o")
    mkdir -p "$c/.codeo/7"
    printf '# Init\n\n## Notes\n\n' > "$c/.codeo/7/init.md"
    if [[ ${1:-} == override ]]; then
        printf '# Init\n\n## Notes\n\n- 2026-12-05 — override: %s over unverified: "x"\n' "${2:-alice}" > "$c/.codeo/7/init.md"
    fi
}
hosted_args() {
    case $1 in
        take) args=(lease take dev 7 x) ;;
        release) args=(lease release dev 7) ;;
        steal) args=(lease steal dev 7 "holder gone") ;;
    esac
}
hosted_setup() {
    # release and steal act on a lease already held: by #7 for release, by #8 (long quiet) for steal.
    case $1 in
        release) LEASE_LOGIN=alice run_full "$c" lease take dev 7 x ;;
        steal)
            LEASE_LOGIN=alice run_full "$c" lease take dev 8 x
            ;;
    esac
}

for verb in take release steal; do
    case_desc="hosted_${verb}_without_override_refuses"
    hosted_world; hosted_args "$verb"; hosted_setup "$verb"
    before=$(git -C "$o" rev-parse codeo/intake)
    CODEO_LEASE_STALE_SECONDS=0 hosted run_full "$c" "${args[@]}"
    assert_eq "exit" 1 "$status"
    assert_contains "line" "is not yours to change" "$err"
    assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"

    case_desc="hosted_${verb}_after_override_passes"
    hosted_world override alice; hosted_args "$verb"; hosted_setup "$verb"
    before=$(git -C "$o" rev-parse codeo/intake)
    CODEO_LEASE_STALE_SECONDS=0 hosted run_full "$c" "${args[@]}"
    assert_eq "exit" 0 "$status"
    [[ $before != "$(git -C "$o" rev-parse codeo/intake)" ]] || assert_eq "origin moved" moved unchanged
    # A steal's positive outcome: the lease it took over is archived under stolen/.
    [[ $verb != steal ]] || assert_contains "stolen record" "stolen/dev-" "$(leases_on "$o")"
done

case_desc="hosted_take_with_another_logins_override_refuses"
hosted_world override bob; hosted_args take
before=$(git -C "$o" rev-parse codeo/intake)
hosted run_full "$c" "${args[@]}"
assert_eq "exit" 1 "$status"
assert_contains "line" "is not yours to change" "$err"
assert_eq "origin unchanged" "$before" "$(git -C "$o" rev-parse codeo/intake)"

case_desc="release_all_by_the_owner_still_works"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take terraform 7 x
run_full "$c" lease wait dev 7
assert_eq "wait exit" 0 "$status"
LOCK_VERIFY_RC=0 run_full "$c" lease release-all 7
assert_eq "exit" 0 "$status"
assert_eq "all gone" "" "$(leases_on "$o")"

# --- a take reports what happened to its lease, whatever its push said ----------------------------

case_desc="take_whose_push_reported_failure_but_landed_runs_the_hooks_once"
fresh_env
landed=$scratch_root/landed; : > "$landed"
PATH="$lands_bin:$PATH" LEASE_PUSH_LANDS=$landed run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "took" "#7 took dev" "$out"
assert_eq "the hooks ran once, in order" "start preflight activate" "$(hooks_run)"
assert_contains "the lease is held" "issue:   #7" "$(lease_text)"
assert_matches "the lease carries its nonce" "(^|"$'\n'")take: +[0-9]+-[0-9]+-[0-9]+("$'\n'"|$)" "$(lease_text)"
assert_eq "one change" 1 "$(changes)"

case_desc="take_of_another_resource_whose_push_landed_prints_took_without_hooks"
fresh_env
landed=$scratch_root/landed; : > "$landed"
PATH="$lands_bin:$PATH" LEASE_PUSH_LANDS=$landed run_full "$c" lease take terraform 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "took" "#7 took terraform" "$out"
assert_eq "no hook" "" "$(cat "$HOOK_LOG")"

case_desc="take_that_loses_the_lease_while_its_hooks_run_fails"
fresh_env
HOOK_REWRITE_AT=activate run_full "$c" lease take dev 7 deploy
assert_eq "exit" 1 "$status"
assert_contains "the line" "lost the lease while its hooks ran" "$err"
assert_not_contains "no took" "took" "$out"
assert_contains "the new holder's lease stays" "checkout: box-z" "$(lease_text)"
assert_eq "revoked" "revoke #7 dev" "$(tail -n 1 "$HOOK_LOG" | cut -d' ' -f1-3)"
assert_eq "no change fired" 0 "$(changes)"

case_desc="take_of_a_lease_without_a_take_field_is_unchanged"
fresh_env
run_full "$c" lease take dev 7 deploy
t=$(mktemp -d "$scratch_root/old.XXXXXX")
git clone -q -b codeo/intake "$o" "$t"
edit_in_place '/^take:/d' "$t/.codeo/intake/leases/dev.md"
git -C "$t" commit -qam "old lease: no take"
git -C "$t" push -q origin codeo/intake
rm -rf "$t"
run_full "$c" lease take dev 7 deploy
assert_eq "exit" 0 "$status"
assert_contains "already holds" "#7 already holds dev" "$out"
assert_not_contains "no took" "took" "$out"
run_full "$c" lease check dev 7
assert_eq "check exit" 0 "$status"
run_full "$c" lease list
assert_contains "list shows it" "dev" "$out"

case_desc="steal_refusal_while_held_names_no_moving_time"
steal_world terraform 7
age_lease "$o" terraform "$old"
LEASE_LOGIN=carol CHECKOUT=box-c run_full "$c" lease wait terraform 5
steal 9 "mine now"
assert_eq "exit" 1 "$status"
assert_contains "names the head" "#5's turn" "$err"
assert_contains "says what holds" "keeps right of way while the lease is held" "$err"
assert_not_contains "no until-time" "right of way until" "$err"
assert_not_contains "no ended-time" "T" "${err#*keeps right of way}"

case_desc="a_release_stamped_in_the_future_gives_no_more_than_the_grace"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
GIT_COMMITTER_DATE="$(iso_in 86400)" run_full "$c" lease release dev 7
assert_eq "release exit" 0 "$status"
run_full "$c" lease take dev 5 deploy
assert_eq "exit" 1 "$status"
until_iso=$(sed -n "s/.*keeps right of way until \\([0-9T:Z-]*\\);.*/\\1/p" <<<"$err")
assert_matches "names a time" '^[0-9]{4}-' "$until_iso"
limit=$(( $(date -u +%s) + 3600 + 5 ))
if (( $(iso_epoch "${until_iso:-1970-01-01T00:00:00Z}") > limit )); then
    assert_eq "right of way ends within the grace" "<= $limit" "$until_iso"
fi

# --- no GNU-only date flag: the same exits and times with a BSD-like date first on PATH --------------------

# A `date` that refuses -d, a `sed` that refuses -i and the I flag, and no sha256sum (tests/portable-helpers.sh).
bsd_dir="$scratch_root/bsd-stubs"
make_bsd_stubs "$bsd_dir"
bsd_on() { PATH=$(bsd_path "$bsd_dir"); }
bsd_off() { PATH=$saved_path; }
saved_path=$PATH

case_desc="no_gnu_date_take_and_wait"
o=$(origin_with)
c=$(clone_of "$o")
bsd_on
run_full "$c" lease take dev 7 deploy
bsd_off
assert_eq "take exit" 0 "$status"
assert_contains "took it" "#7 took dev" "$out"
bsd_on
run_full "$c" lease wait dev 9
bsd_off
assert_eq "wait exit" 0 "$status"

case_desc="no_gnu_date_queue_refusal_names_an_end_time"
o=$(origin_with)
c=$(clone_of "$o")
run_full "$c" lease take dev 7 deploy
run_full "$c" lease wait dev 9
wait_since "$o" dev 9 "$(iso_in -60)"
run_full "$c" lease release dev 7
run_full "$c" lease take dev 5 deploy
plain_status=$status plain_err=$err
assert_eq "plain exit" 1 "$plain_status"
assert_matches "plain names an end time" "keeps right of way until [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z" "$plain_err"
bsd_on
run_full "$c" lease take dev 5 deploy
bsd_off
assert_eq "stubbed exit" "$plain_status" "$status"
assert_eq "stubbed refusal text" "$plain_err" "$err"

case_desc="no_gnu_date_steal_refusal_names_the_sign_of_life"
steal_world terraform 7
age_lease "$o" terraform "$(iso_in -60)"
steal 9 "impatient"
plain_status=$status plain_err=$err
assert_eq "plain exit" 1 "$plain_status"
assert_matches "plain line" "last showed a sign of life at [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z .* not stale until [0-9]{4}-" "$plain_err"
bsd_on
steal 9 "impatient"
bsd_off
assert_eq "stubbed exit" "$plain_status" "$status"
assert_eq "stubbed text" "$plain_err" "$err"

case_desc="no_gnu_date_stale_steal_succeeds"
steal_world terraform 7
age_lease "$o" terraform "$old"
bsd_on
steal 9 "the old holder is gone"
bsd_off
assert_eq "exit" 0 "$status"
assert_contains "holder now #9" "issue:   #9" "$(git -C "$o" show codeo/intake:.codeo/intake/leases/terraform.md)"

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
