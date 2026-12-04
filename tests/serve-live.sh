#!/usr/bin/env bash
# Live end-to-end check of the host launch service (.devcontainer/codeo-serve.sh and
# .devcontainer/scripts/home-launch.sh) on a real Linux host. Not part of tests/run.sh (the name is
# not *.test.sh). It installs the service, starts a throwaway container from the home image, and
# exercises ping, refusals, the missing engine and the key that refuses a shell.
#
# Needs: Linux; docker; ssh-keygen; a running sshd the containers can reach at host.docker.internal;
# `codeo` on PATH (or CODEO_BIN); the home image codeo-dev:codeo-<owner>-home (run `codeo home` once).
# <owner> is the owner slug (CODEO_OWNER, else owner= in serve.conf, else `id -un`, lowercased, runs of
# anything but a-z and 0-9 one -, trimmed, at most 24 characters). The service volume is codeo-serve-<owner>
# and an issue container is codeo-<owner>-<issue>.
#
#   bash tests/serve-live.sh
#       Prints "ok <what>", "FAIL <what>: <detail>" or "skip <what>: <why>" per check, then a summary.
#
# Environment (all optional):
#   CODEO_BIN         the codeo command (default: codeo from PATH, else the clone's codeo-serve.sh)
#   CODEO_LIVE_ISSUE  } both set: also start this issue's real container on this branch (the branch
#   CODEO_LIVE_BRANCH } must be on origin and hold .codeo/<issue>/init.md). Unset: that check is skipped.
#   CODEO_LIVE_KEEP   1: do not run `serve uninstall` at the end
#
# An install the engineer already had is never removed: when `serve install` answers "already
# installed", the run leaves it alone (no uninstall, no post-uninstall check). Only when this run did
# the install is it uninstalled at the end, on every exit path (an early exit, a failed docker run,
# Ctrl-C or SIGTERM included), unless CODEO_LIVE_KEEP=1.
#
# The real-start check leaves codeo-<owner>-<issue> running; remove it yourself with `codeo rm <issue>`.
#
# Exit status: 0 every check passed (skips are not failures); 1 a check failed or a precondition is missing.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
launch="$root/.devcontainer/scripts/home-launch.sh"
serve_sh="$root/.devcontainer/codeo-serve.sh"
image=""
serve_volume=""
owner=""
cname="codeo-serve-live-$$"
serve_dir=/home/dev/.config/codeo-serve
issue=${CODEO_LIVE_ISSUE:-}
branch=${CODEO_LIVE_BRANCH:-}

fails=0
passes=0
skips=0
attempted_issue=""
installed_by_us=0
cleaned=0
out=""
rc=0

pass() { echo "ok $1"; passes=$((passes + 1)); }
fail() { echo "FAIL $1: $2"; fails=$((fails + 1)); }
skip() { echo "skip $1: $2"; skips=$((skips + 1)); }

# shellcheck disable=SC2329  # called through run and check_run
# serve_cmd <args...>: run the service's install/uninstall/check through codeo or the script.
serve_cmd() {
    if [[ -n "${CODEO_BIN:-}" ]]; then
        "$CODEO_BIN" serve "$@"
    elif command -v codeo >/dev/null 2>&1; then
        codeo serve "$@"
    else
        bash "$serve_sh" "$@"
    fi
}

# run <args...>: run a command, keeping its output (stderr included) in $out and its status in $rc.
run() {
    set +e
    out=$("$@" 2>&1)
    rc=$?
    set -e
}

# launch_in_home <args...>: run the clone's home-launch.sh in the throwaway container as dev.
launch_in_home() {
    run docker exec -i -u dev "$cname" bash -s -- "$@" <"$launch"
}

# check_run <what> <expected-rc> <expected-pattern> <command...>: run, then check status and output.
check_run() {
    local what=$1 want_rc=$2 pattern=$3
    shift 3
    run "$@"
    if [[ "$rc" -ne "$want_rc" ]]; then
        fail "$what" "exit $rc, expected $want_rc; command: $*; output: $out"
    elif ! grep -Eq -- "$pattern" <<<"$out"; then
        fail "$what" "output lacks /$pattern/; command: $*; output: $out"
    else
        pass "$what"
    fi
}

rm_container() {
    docker rm -f "$cname" >/dev/null 2>&1 || true
}

# shellcheck disable=SC2329  # called from the traps
# cleanup: runs once on any exit path. Removes the throwaway container first, then uninstalls the
# service when this run installed it (not with CODEO_LIVE_KEEP=1). Never changes the exit status.
cleanup() {
    ((cleaned == 0)) || return 0
    cleaned=1
    rm_container
    if ((installed_by_us == 1)) && [[ "${CODEO_LIVE_KEEP:-}" != 1 ]]; then
        installed_by_us=0
        serve_cmd uninstall >/dev/null 2>&1 || echo "note: could not run 'serve uninstall' in cleanup; run it yourself" >&2
    fi
    return 0
}
trap cleanup EXIT
trap 'cleanup; exit 130' INT
trap 'cleanup; exit 143' TERM

# owner_raw / owner_slug / init_names: keep in step with .devcontainer/codeo-serve.sh (which cannot be sourced here).
# shellcheck disable=SC2329  # called through init_names
owner_raw() {
    local o=${CODEO_OWNER:-} conf key value
    conf="${CODEO_SERVE_HOME:-${CODEO_HOME:-$HOME/codeo}}/serve.conf"
    if [[ -z "$o" && -r "$conf" && -f "$conf" ]]; then
        while IFS='=' read -r key value || [[ -n "$key" ]]; do
            if [[ "$key" == owner ]]; then
                o=$value
                break
            fi
        done <"$conf"
    fi
    if [[ -z "$o" ]]; then o=$(id -un 2>/dev/null) || o=""; fi
    [[ -n "$o" && "$o" != *[[:cntrl:]]* ]] || return 1
    printf '%s\n' "$o"
}
# shellcheck disable=SC2329  # called through init_names
owner_slug() {
    local s
    s=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | tr -cs '[:lower:][:digit:]' '-') || s=""
    s=${s#-}
    s=${s%-}
    s=${s:0:24}
    s=${s%-}
    [[ -n "$s" ]] || return 1
    printf '%s\n' "$s"
}
# init_names: set owner, serve_volume and image the way init_names in codeo-serve.sh does.
init_names() {
    local raw
    raw=$(owner_raw) && owner=$(owner_slug "$raw") || return 1
    serve_volume="codeo-serve-$owner"
    image="codeo-dev:codeo-$owner-home"
}

summary() {
    echo "summary: $passes ok, $fails FAIL, $skips skip"
    if [[ -n "$attempted_issue" ]]; then
        echo "note: if codeo-$owner-$attempted_issue exists, remove it with: codeo rm $attempted_issue"
    fi
    if ((fails > 0)); then exit 1; fi
    exit 0
}

# 1. preconditions: one clear FAIL and stop.
need() {
    fail "precondition" "$1"
    summary
}
[[ "$(uname -s)" == Linux ]] || need "this must run on a Linux host"
init_names || need "cannot tell who the containers belong to: set CODEO_OWNER"
command -v docker >/dev/null 2>&1 || need "docker is not installed"
docker info >/dev/null 2>&1 || need "docker does not answer (docker info failed)"
command -v ssh-keygen >/dev/null 2>&1 || need "ssh-keygen is not installed"
docker image inspect "$image" >/dev/null 2>&1 || need "the image $image does not exist; run 'codeo home' once"
[[ -f "$launch" && -f "$serve_sh" ]] || need "the clone lacks .devcontainer/codeo-serve.sh or scripts/home-launch.sh"
pass "preconditions"

# 2. install, then check.
check_run "serve install" 0 '^serve: (installed|already installed)' serve_cmd install
if ! grep -q 'already installed' <<<"$out"; then installed_by_us=1; fi
check_run "serve check after install" 0 "volume $serve_volume: present" serve_cmd check

# 3. the throwaway home container, and ping through it.
run docker run -d --rm --name "$cname" -v "$serve_volume:$serve_dir:ro" \
    --add-host=host.docker.internal:host-gateway "$image" sleep infinity
if ((rc != 0)); then
    fail "start throwaway container" "docker run exited $rc: $out"
    summary
fi
pass "start throwaway container $cname"
launch_in_home ping
if ((rc == 0)) && grep -q '^serve: ok' <<<"$out"; then
    pass "ping answers serve: ok"
else
    fail "ping answers serve: ok" "exit $rc, output: $out (is sshd running and reachable from containers?)"
fi

# 4. refusals: the client refuses malformed words before ssh (a missing serve dir would give exit 3
# if ssh were reached), the service refuses a branch that is not on origin and starts nothing.
run docker exec -i -u dev -e CODEO_SERVE_DIR=/nonexistent "$cname" bash -s -- start abc feat/x <"$launch"
if ((rc == 1)) && grep -q 'home-launch: refused:' <<<"$out"; then
    pass "bad number refused by the client"
else
    fail "bad number refused by the client" "exit $rc, output: $out"
fi
run docker exec -i -u dev -e CODEO_SERVE_DIR=/nonexistent "$cname" bash -s -- start 5 'bad branch;id' <"$launch"
if ((rc == 1)) && grep -q 'home-launch: refused:' <<<"$out"; then
    pass "bad branch refused by the client"
else
    fail "bad branch refused by the client" "exit $rc, output: $out"
fi
launch_in_home start 999999 does-not-exist-branch
if ((rc == 1)) && grep -q 'serve: refused:.*branch is not on origin' <<<"$out"; then
    pass "unknown branch refused by the service"
else
    fail "unknown branch refused by the service" "exit $rc, output: $out"
fi
run docker ps -a --filter "name=codeo-$owner-999999" --format '{{.Names}}'
if ((rc == 0)) && [[ -z "$out" ]]; then
    pass "no codeo-$owner-999999 container was created"
else
    fail "no codeo-$owner-999999 container was created" "docker ps -a said: $out"
fi

# 5. the real start, only when asked.
if [[ -n "$issue" && -n "$branch" ]]; then
    if [[ ! "$issue" =~ ^[1-9][0-9]*$ ]]; then
        fail "real start" "CODEO_LIVE_ISSUE must be a positive integer, got: $issue"
    else
        attempted_issue=$issue
        launch_in_home start "$issue" "$branch"
        if ((rc == 0)) && grep -q '^serve: started ' <<<"$out"; then
            pass "start $issue $branch reports serve: started"
            run docker ps --filter "name=^codeo-$owner-$issue\$" --filter status=running --format '{{.Names}}'
            if [[ "$out" == "codeo-$owner-$issue" ]]; then
                pass "docker ps shows codeo-$owner-$issue running"
            else
                fail "docker ps shows codeo-$owner-$issue running" "docker ps said: $out"
            fi
            launch_in_home status "$issue"
            if ((rc == 0)) && grep -q 'running' <<<"$out" && grep -q 'lock taken' <<<"$out"; then
                pass "status $issue says running, lock taken"
            else
                fail "status $issue says running, lock taken" "exit $rc, output: $out"
            fi
            run docker inspect --format '{{.Id}} {{.State.StartedAt}}' "codeo-$owner-$issue"
            before=$out
            launch_in_home start "$issue" "$branch"
            if ((rc == 1)) && grep -q 'serve: failed:' <<<"$out"; then
                pass "second start fails with serve: failed:"
            else
                fail "second start fails with serve: failed:" "exit $rc, output: $out"
            fi
            run docker inspect --format '{{.Id}} {{.State.StartedAt}}' "codeo-$owner-$issue"
            if [[ "$out" == "$before" ]]; then
                pass "second start did not rebuild the container"
            else
                fail "second start did not rebuild the container" "before: $before, after: $out"
            fi
        else
            fail "start $issue $branch reports serve: started" "exit $rc, output: $out"
        fi
    fi
else
    skip "real start" "CODEO_LIVE_ISSUE and CODEO_LIVE_BRANCH are not both set"
fi

# 6. the home container has no engine.
run docker exec -u dev "$cname" bash -c 'command -v docker'
if ((rc != 0)) && [[ -z "$out" ]]; then
    pass "no docker command in the home container"
else
    fail "no docker command in the home container" "command -v docker gave exit $rc: $out"
fi
run docker exec -u dev "$cname" test -e /var/run/docker.sock
if ((rc != 0)); then
    pass "no /var/run/docker.sock in the home container"
else
    fail "no /var/run/docker.sock in the home container" "the socket exists"
fi

# 7. the key refuses a shell: the forced command runs, never `id`.
# shellcheck disable=SC2016  # the script is for the container's shell
shell_probe='
d=$1
read_key() { grep "^$1=" "$d/client.conf" | head -n 1 | cut -d= -f2-; }
u=$(read_key user); h=$(read_key host); p=$(read_key port)
exec ssh -i "$d/id_ed25519" -o BatchMode=yes -o IdentitiesOnly=yes -o ConnectTimeout=5 \
    -o StrictHostKeyChecking=yes -o "UserKnownHostsFile=$d/known_hosts" -p "$p" "$u@$h" id </dev/null
'
run docker exec -u dev "$cname" bash -c "$shell_probe" probe "$serve_dir"
if grep -Eq 'uid=[0-9]+' <<<"$out"; then
    fail "the key refuses a shell" "ssh ran id and got a uid line: $out"
elif grep -q 'serve: refused:' <<<"$out"; then
    pass "the key refuses a shell (forced command answered serve: refused:)"
else
    fail "the key refuses a shell" "exit $rc, expected a serve: refused: line; output: $out"
fi

# 8. cleanup: the throwaway container goes now; the service goes unless asked to stay.
rm_container
if docker ps -a --format '{{.Names}}' | grep -qx "$cname"; then
    fail "throwaway container removed" "$cname is still there"
else
    pass "throwaway container removed"
fi
if [[ "${CODEO_LIVE_KEEP:-}" == 1 ]]; then
    skip "serve uninstall" "CODEO_LIVE_KEEP=1"
elif ((installed_by_us == 0)); then
    skip "uninstall" "the service was installed before this run, leaving it"
else
    installed_by_us=0
    check_run "serve uninstall" 0 '^serve: uninstalled' serve_cmd uninstall
    run serve_cmd check
    if ((rc != 0)); then
        pass "serve check fails after uninstall"
    else
        fail "serve check fails after uninstall" "check still exited 0: $out"
    fi
fi
summary
