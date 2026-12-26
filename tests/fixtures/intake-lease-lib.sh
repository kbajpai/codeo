#!/usr/bin/env bash
# Sourced by tests/intake-lease*.test.sh (issue #421): the intake path, the portable helpers, the scratch root and
# HOME, the gh, git, hook and change stubs, the config builders, stub_plugin, stub_intake and real_intake, the case
# counters and assert_*, fresh_repo, origin_with, clone_of, the run_full-style runners. Defines functions and
# variables and runs no case. It sets the EXIT trap that removes the scratch root.

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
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
    # take, release, steal, wait and release-all all require the issue's verified owner: unless a case
    # says otherwise, this checkout's lock names the issue and the stubbed lock.sh verify passes
    # (LOCK_VERIFY_RC=1 or NO_LOCK=1 refuses it).
    local bin=$intake rc= saved=
    if [[ ${1:-} == lease ]]; then
        local n=
        case ${2:-} in
            take | release | wait | steal) n=${4:-} ;;
            release-all) n=${3:-} ;;
        esac
        if [[ -n $n && -z ${NO_LOCK:-} ]]; then
            # The case's own lock file, if any, comes back afterwards.
            saved=$scratch_root/active.saved
            rm -f "$saved"
            if [[ -f $clone/.codeo/active ]]; then cp "$clone/.codeo/active" "$saved"; else saved=none; fi
            mkdir -p "$clone/.codeo"
            printf 'issue: %s\n' "$n" > "$clone/.codeo/active"
        fi
        case ${2:-} in
            take | release | wait | steal | release-all)
                bin=$stub_intake
                rc=${LOCK_VERIFY_RC:-0}
                ;;
        esac
    fi
    out=$(cd "$clone" && CODEO_MACHINE=${CHECKOUT:-box-a} CODEO_INTAKE_BACKOFF=${CODEO_INTAKE_BACKOFF:-0} PATH="$stub_bin:$PATH" env ${rc:+LOCK_VERIFY_RC=$rc} bash "$bin" "$@" 2>"$err_file") || status=$?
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

# Helpers and values the cases of both parts use (#421): the first half of the cases and lease steal both
# need them, so they live here rather than in either part.

# fresh_env [config]: a new origin and clone for one case, with the hook script told where origin is.
export HOOK_ORIGIN
fresh_env() { o=$(origin_with "${1:-}"); c=$(clone_of "$o"); HOOK_ORIGIN=$o; }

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

lease_on() { git -C "$o" show "codeo/intake:.codeo/intake/leases/$1.md" 2>/dev/null || true; }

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

# The real date and git, for the stubs that wrap them and exec the real one for every other call.
real_date=$(command -v date)
real_git=$(command -v git)
