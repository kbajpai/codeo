#!/usr/bin/env bash
# Live end-to-end check of the host launch service and its host pool (.devcontainer/codeo-serve.sh, codeo-pool.sh and
# .devcontainer/scripts/home-launch.sh) on a real Linux, macOS or WSL2 host. Not part of tests/run.sh (the name is
# not *.test.sh). It installs the service, starts a throwaway container from the home image, and
# exercises ping, refusals, the missing engine and the key that refuses a shell.
#
# Needs: Linux, macOS or WSL2; gh signed in (`gh api user` prints your login); docker; ssh-keygen; sshd installed, so
# that its host key /etc/ssh/ssh_host_ed25519_key.pub (CODEO_SSHD_KEY) exists, and running where the containers can
# reach it at host.docker.internal; `codeo` on PATH (or CODEO_BIN); the home image codeo-dev:codeo-<owner>-home (run
# `codeo home` once). A missing gh login or host key fails once, as a precondition.
# <owner> is the GitHub login that `gh api user` prints, slugged as the service slugs it (lowercased, runs of
# anything but a-z and 0-9 one -, trimmed, at most 24 characters). The service volume is codeo-serve-<owner>
# and an issue container is codeo-<owner>-<issue>.
#
#   bash tests/serve-live.sh [--pool <name>=<user>@<address>[:<port>]]... [--issue <N> --branch <branch>]
#                            [--issue2 <N> --branch2 <branch>]
#       Prints "ok <what>", "FAIL <what>: <detail>" or "skip <what>: <why>" per check, then a summary.
#       The first line is "platform: <p>", the platform line of `codeo serve check` (linux, macos or wsl2;
#       derived from uname when check cannot run), so a run on a Mac or in WSL2 says what it proved.
#
# Options (every one has a long form only; an unknown option exits 2 with a usage line, nothing run):
#   --pool <name>=<user>@<address>[:<port>]  a pool host to add with `codeo serve add` (repeatable)
#   --issue <N>, --branch <branch>           as CODEO_LIVE_ISSUE and CODEO_LIVE_BRANCH (an option wins)
#   --issue2 <N>, --branch2 <branch>         a second issue for the pool rotation check (below)
#   -h, --help                               print this help and exit 0
#
# Environment (all optional):
#   CODEO_BIN         the codeo command (default: codeo from PATH, else the clone's codeo-serve.sh)
#   CODEO_LIVE_ISSUE  } both set: also start this issue's real container on this branch (the branch
#   CODEO_LIVE_BRANCH } must be on origin and hold .codeo/<issue>/init.md). Unset: that check is skipped.
#   CODEO_LIVE_KEEP   1: do not run `serve uninstall` or `serve remove` at the end
#
# Cases without --pool (the host service alone):
#   preconditions; serve install; serve check; a throwaway home container; ping answers "serve: ok"
#   (or "local: serve: ok" on a host that has a pool);
#   a malformed number and a malformed branch refused by the client; an unknown branch refused by the
#   service with no container created; with an issue and a branch, the real start (docker ps, status,
#   a second start refused, the container not rebuilt); no docker command and no docker socket in the
#   home container; the forced-command key refuses a shell; cleanup.
#
# Cases on a macOS host only (after serve check; "skip macOS docker config" elsewhere), proving the service's
# Docker config under <serve home>/docker-config (CODEO_SERVE_HOME, else CODEO_HOME, else legacy ~/codeo or ${XDG_DATA_HOME:-~/.local/share}/codeo):
#   docker-config/config.json has no credsStore and holds "auths" (so Docker never asks the keychain), and names
#   ~/.docker/cli-plugins when that directory exists;
#   docker buildx answers under the service's config and the DOCKER_HOST that serve.conf records (docker_host=; none
#   when absent, whatever the terminal exports); a public build (FROM busybox:1.36) never calls the
#   credential helper (stand-ins docker-credential-desktop and docker-credential-osxkeychain first on PATH
#   write a marker and fail; the build uses --pull --no-cache so it really reaches the registry; the
#   probe image and temporary directories are removed on every exit path); serve check prints
#   "docker: answers", "docker buildx: found", "docker config: has auths" and "gh token: stored in gh's hosts file". The gh token line
#   needs a token kept in gh's hosts file: gh auth login --insecure-storage.
#
# The two setups answer differently, and the script holds each to its own wording. Without a pool a ping
# answers "serve: ok" and a second start fails with "serve: failed:". With a pool a ping answers
# "<name>: serve: ok" ("local: serve: ok" for this machine) and a second start is refused as
# "home-launch: refused: #<N> is already on <name> (<container> <state>)".
#
# Cases with --pool (after the install, before the throwaway container):
#   1. `codeo serve add <name> <user>@<address>[:<port>]` for each host; a host whose name is already
#      in the pool is skipped and never removed by this run.
#   2. `codeo serve hosts` lists each host.
#   3. `home-launch.sh ping` from the throwaway container answers "<name>: serve: ok" for every host.
#   4. With two or more hosts, an issue and a branch: the first start answers "home-launch: started on
#      <name>", `status <N>` run from the container says running on that host and missing on the others,
#      and `codeo-pool.sh holder <N>` resolves to that host.
#   5. With --issue2 and --branch2 as well: the second start lands on a different host than the first
#      (the rotation moves on; one issue cannot be started twice, so a second issue is needed), its
#      status says running there, and its holder is that host.
#   6. At the end `codeo serve remove <name>` for each host this run added, and `serve hosts` no longer
#      lists it. With CODEO_LIVE_KEEP=1 the hosts stay.
#   With one host the rotation checks (4 and 5) are skipped. In pool mode the single-host real-start
#   case is replaced by 4 and 5, because a pool answers per host.
#
# An install the engineer already had is never removed: when `serve install` answers "already
# installed", the run leaves it alone (no uninstall, no post-uninstall check). Only when this run did
# the install is it uninstalled at the end, on every exit path (an early exit, a failed docker run,
# Ctrl-C or SIGTERM included), unless CODEO_LIVE_KEEP=1. The same holds for the pool: only the hosts this
# run added are removed.
#
# The real-start checks leave codeo-<owner>-<issue> running; remove it yourself with `codeo rm <issue>`.
#
# When the run goes through the installed codeo (CODEO_BIN set or codeo on PATH), the launcher runs the copy it
# downloaded into $CODEO_HOME/codeo-serve.sh (default ~/.local/share/codeo or legacy ~/codeo), not the clone's; a differing copy fails a
# precondition (fix: cp .devcontainer/codeo-serve.sh $CODEO_HOME/codeo-serve.sh).
#
# Exit status: 0 every check passed (skips are not failures); 1 a check failed, or a precondition is missing
# (no usable gh login, sshd not installed: each fails once with one FAIL precondition: line and stops);
# 2 a usage error.
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=tests/fixtures/serve-live-answers.sh
source "$root/tests/fixtures/serve-live-answers.sh"
launch="$root/.devcontainer/scripts/home-launch.sh"
serve_sh="$root/.devcontainer/codeo-serve.sh"
image=""
setup=""         # single or pool, learned from the ping answer (no --pool run)
serve_volume=""
owner=""
login=""
hostkey=""
cname="codeo-serve-live-$$"
serve_dir=/home/dev/.config/codeo-serve
issue=${CODEO_LIVE_ISSUE:-}
branch=${CODEO_LIVE_BRANCH:-}
issue2=""
branch2=""
pool_specs=""    # newline-separated "<name> <user>@<address>[:<port>]" from --pool
pool_added=""    # space-separated names this run added (only those are removed)
pool_names=""    # space-separated names of every --pool host
pool_state=/tmp/codeo-pool-state-live

usage() {
    {
        echo 'usage: serve-live.sh [--pool <name>=<user>@<address>[:<port>]]... [--issue <N> --branch <branch>] [--issue2 <N> --branch2 <branch>]'
        echo "Try 'serve-live.sh --help' for more information."
    } >&2
    exit 2
}

# help_text: print the header comment (everything up to `set -euo pipefail`) without the leading "# ".
help_text() {
    sed -n '2,/^set -euo pipefail/p' "${BASH_SOURCE[0]}" | grep '^#' | sed 's/^# \{0,1\}//'
}

# valid_spec <spec>: name=user@address[:port] with the shapes codeo-pool.sh accepts, else return 1.
valid_spec() {
    local spec=$1 name user rest addr port=
    [[ "$spec" == *=*@* ]] || return 1
    name=${spec%%=*}
    rest=${spec#*=}
    user=${rest%%@*}
    addr=${rest#*@}
    [[ "$name" =~ ^[a-z][a-z0-9-]{0,23}$ ]] || return 1
    [[ "$user" =~ ^[A-Za-z_][A-Za-z0-9_.-]*$ ]] || return 1
    if [[ "$addr" =~ ^(.+):([0-9]+)$ ]]; then
        addr=${BASH_REMATCH[1]}
        port=${BASH_REMATCH[2]}
        ((10#$port >= 1 && 10#$port <= 65535)) || return 1
    fi
    [[ "$addr" =~ ^[A-Za-z0-9._:-]+$ && "$addr" != -* && "$addr" != *: ]] || return 1
    return 0
}

# parse_args <args...>: fill the options before anything runs.
parse_args() {
    local spec name
    while (($# > 0)); do
        case "$1" in
            -h | --help)
                help_text
                exit 0
                ;;
            --pool)
                (($# >= 2)) || usage
                spec=$2
                name=${spec%%=*}
                valid_spec "$spec" || usage
                pool_specs="${pool_specs}${name} ${spec#*=}"$'\n'
                pool_names="$pool_names $name"
                shift 2
                ;;
            --issue) (($# >= 2)) || usage; issue=$2; shift 2 ;;
            --branch) (($# >= 2)) || usage; branch=$2; shift 2 ;;
            --issue2) (($# >= 2)) || usage; issue2=$2; shift 2 ;;
            --branch2) (($# >= 2)) || usage; branch2=$2; shift 2 ;;
            *) usage ;;
        esac
    done
}
parse_args "$@"

fails=0
passes=0
skips=0
attempted_issue=""
second_issue_started=""
started_on=""
installed_by_us=0
cleaned=0
probe_dirs=""    # newline-separated temporary directories of the macOS credential-helper probe
probe_image=""   # the probe image tag, removed in cleanup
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
    run docker exec -i -u dev -e "CODEO_POOL_STATE=$pool_state" "$cname" bash -s -- "$@" <"$launch"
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

# shellcheck disable=SC2329  # called through cleanup
# pool_remove_added: `serve remove` each host this run added (not with CODEO_LIVE_KEEP=1); returns 0 always.
pool_remove_added() {
    local n
    [[ "${CODEO_LIVE_KEEP:-}" != 1 ]] || return 0
    for n in $pool_added; do
        serve_cmd remove "$n" >/dev/null 2>&1 || echo "note: could not run 'serve remove $n' in cleanup; run it yourself" >&2
    done
    pool_added=""
    return 0
}

# shellcheck disable=SC2329  # called through cleanup
# probe_remove: remove the credential-helper probe's image and temporary directories; returns 0 always.
probe_remove() {
    local d
    if [[ -n "$probe_image" ]]; then
        docker rmi -f "$probe_image" >/dev/null 2>&1 || true
        probe_image=""
    fi
    while IFS= read -r d; do
        [[ -z "$d" ]] || rm -rf "$d"
    done <<<"$probe_dirs"
    probe_dirs=""
    return 0
}

# shellcheck disable=SC2329  # called from the traps
# cleanup: runs once on any exit path. Removes the throwaway container first, then uninstalls the
# service when this run installed it (not with CODEO_LIVE_KEEP=1). Never changes the exit status.
cleanup() {
    ((cleaned == 0)) || return 0
    cleaned=1
    rm_container
    probe_remove
    pool_remove_added
    if ((installed_by_us == 1)) && [[ "${CODEO_LIVE_KEEP:-}" != 1 ]]; then
        installed_by_us=0
        serve_cmd uninstall >/dev/null 2>&1 || echo "note: could not run 'serve uninstall' in cleanup; run it yourself" >&2
    fi
    return 0
}
trap cleanup EXIT
trap 'cleanup; exit 130' INT
trap 'cleanup; exit 143' TERM

# owner_slug / init_names: keep in step with owner_raw and init_names in .devcontainer/codeo-serve.sh (which cannot be sourced
# here); both read the gh login only.
# shellcheck disable=SC2329  # called through init_names
owner_slug() {
    local lower s sum
    lower=$(printf '%s' "$1" | LC_ALL=C tr '[:upper:]' '[:lower:]') || lower=""
    s=$(printf '%s' "$lower" | LC_ALL=C tr -cs '[:lower:][:digit:]' '-') || s=""
    s=${s#-}
    s=${s%-}
    [[ -n "$s" ]] || return 1
    if command -v sha256sum >/dev/null 2>&1; then
        sum=$(printf '%s' "$lower" | sha256sum) || sum=""
    elif command -v shasum >/dev/null 2>&1; then
        sum=$(printf '%s' "$lower" | shasum -a 256) || sum=""
    else
        sum=""
    fi
    sum=${sum%% *}
    [[ -n "$sum" ]] || return 1
    s=${s:0:15}
    s=${s%-}
    printf '%s-%s\n' "$s" "${sum:0:8}"
}
# init_names: set owner, serve_volume and image the way init_names in codeo-serve.sh does.
init_names() {
    owner=$(owner_slug "$login") || return 1
    serve_volume="codeo-serve-$owner"
    image="codeo-dev:codeo-$owner-home"
}

summary() {
    echo "summary: $passes ok, $fails FAIL, $skips skip"
    if [[ -n "$attempted_issue" ]]; then
        echo "note: if codeo-$owner-$attempted_issue exists, remove it with: codeo rm $attempted_issue"
    fi
    if [[ -n "$second_issue_started" && "$second_issue_started" != "$attempted_issue" ]]; then
        echo "note: if codeo-$owner-$second_issue_started exists, remove it with: codeo rm $second_issue_started"
    fi
    if ((fails > 0)); then exit 1; fi
    exit 0
}

# 0. the platform, first: what `codeo serve check` says, else derived from uname.
print_platform() {
    local line
    run serve_cmd check
    line=$(grep -m1 '^platform:' <<<"$out" || true)
    if [[ -z "$line" ]]; then
        case "$(uname -s)" in
            Darwin) line="platform: macos" ;;
            Linux)
                if grep -qi microsoft /proc/version 2>/dev/null; then line="platform: wsl2"; else line="platform: linux"; fi
                ;;
            *) line="platform: $(uname -s | tr '[:upper:]' '[:lower:]')" ;;
        esac
        line="$line (derived from uname; serve check gave none)"
    fi
    echo "$line"
}
print_platform

# 1. preconditions: one clear FAIL and stop.
need() {
    fail "precondition" "$1"
    summary
}
case "$(uname -s)" in
    Linux | Darwin) ;;
    *) need "this must run on a Linux, macOS or WSL2 host" ;;
esac
command -v gh >/dev/null 2>&1 || need "gh is not installed; install it from https://cli.github.com and run 'gh auth login'"
login=$(gh api user -q .login 2>/dev/null </dev/null) || login=""
login=${login//$'\r'/}
if [[ -z "$login" || "$login" == *[[:space:]]* || "$login" == *[[:cntrl:]]* ]]; then
    need "gh has no usable login (gh api user printed none); run 'gh auth login' (on a Mac reached over ssh: gh auth login --insecure-storage)"
fi
init_names || need "cannot tell who the containers belong to: the GitHub login $login has no letters or digits"
command -v docker >/dev/null 2>&1 || need "docker is not installed"
docker info >/dev/null 2>&1 || need "docker does not answer (docker info failed)"
command -v ssh-keygen >/dev/null 2>&1 || need "ssh-keygen is not installed"
hostkey=${CODEO_SSHD_KEY:-/etc/ssh/ssh_host_ed25519_key.pub}
[[ -r "$hostkey" && -f "$hostkey" ]] || need "the host key $hostkey is not readable; install sshd (openssh-server) and start it once so it makes the key"
docker image inspect "$image" >/dev/null 2>&1 || need "the image $image does not exist; run 'codeo home' once"
[[ -f "$launch" && -f "$serve_sh" ]] || need "the clone lacks .devcontainer/codeo-serve.sh or scripts/home-launch.sh"
# The installed codeo runs <serve home>/codeo-serve.sh, so a stale copy would test the wrong code.
_default_codeo_home() {
    local xdg
    if [[ -n "${HOME:-}" && -d "$HOME/codeo" && ! -e "$HOME/codeo/.git" ]]; then
        printf '%s\n' "$HOME/codeo"
    elif [[ "${XDG_DATA_HOME:-}" == /* ]]; then
        xdg=$XDG_DATA_HOME
        while [[ "$xdg" == */ && "$xdg" != / ]]; do xdg=${xdg%/}; done
        printf '%s\n' "${xdg%/}/codeo"
    else
        printf '%s\n' "${HOME:-}/.local/share/codeo"
    fi
}
if [[ -n "${CODEO_BIN:-}" ]] || command -v codeo >/dev/null 2>&1; then
    installed_sh="${CODEO_HOME:-$(_default_codeo_home)}/codeo-serve.sh"
    case $installed_sh in /*) ;; *) installed_sh=$PWD/$installed_sh ;; esac
    if [[ -f "$installed_sh" ]] && ! cmp -s "$installed_sh" "$serve_sh"; then
        need "$installed_sh differs from the clone's .devcontainer/codeo-serve.sh, and codeo runs that copy, so this run would test the wrong code; fix: cp .devcontainer/codeo-serve.sh $installed_sh"
    fi
fi
pass "preconditions"

# 2. install, then check.
check_run "serve install" 0 '^serve: (installed|already installed)' serve_cmd install
if ! grep -q 'already installed' <<<"$out"; then installed_by_us=1; fi
check_run "serve check after install" 0 "volume $serve_volume: present" serve_cmd check

# 2a. macOS only: the service's Docker config keeps the CLI plugins and never names a credential helper.
macos_docker_config() {
    local home_d cfg bin ctx marker serve_home conf_host
    serve_home="${CODEO_SERVE_HOME:-${CODEO_HOME:-$(_default_codeo_home)}}"
    home_d="$serve_home/docker-config"
    # The engine may be reached through a Docker context: use the DOCKER_HOST serve.conf records, none when absent.
    conf_host=""
    if [[ -f "$serve_home/serve.conf" ]]; then
        conf_host=$(sed -n 's/^docker_host=//p' "$serve_home/serve.conf" | head -n 1)
    fi
    local -a host_env=(env -u DOCKER_HOST)
    if [[ -n "$conf_host" ]]; then host_env=(env "DOCKER_HOST=$conf_host"); fi
    cfg="$home_d/config.json"
    if [[ ! -f "$cfg" ]]; then
        fail "docker-config/config.json has no credsStore" "$cfg does not exist"
    elif grep -q 'credsStore' "$cfg"; then
        fail "docker-config/config.json has no credsStore" "$cfg names credsStore: $(cat "$cfg")"
    elif ! grep -q '"auths"' "$cfg"; then
        fail "docker-config/config.json has no credsStore" "$cfg has no \"auths\", so Docker may ask the keychain: $(cat "$cfg")"
    elif [[ -d "$HOME/.docker/cli-plugins" ]] && ! grep -qF -- "$HOME/.docker/cli-plugins" "$cfg"; then
        fail "docker-config/config.json has no credsStore" "$cfg does not list $HOME/.docker/cli-plugins: $(cat "$cfg")"
    else
        pass "docker-config/config.json has no credsStore"
    fi

    run "${host_env[@]}" "DOCKER_CONFIG=$home_d" docker buildx version
    if ((rc == 0)); then
        pass "docker buildx under the service's config"
    else
        fail "docker buildx under the service's config" "exit $rc with DOCKER_CONFIG=$home_d: $out"
    fi

    # A stand-in credential helper that leaves a marker and fails: a build of a public image must never call it.
    bin=$(mktemp -d)
    probe_dirs="${probe_dirs}${bin}"$'\n'
    ctx=$(mktemp -d)
    probe_dirs="${probe_dirs}${ctx}"$'\n'
    marker="$bin/called"
    # Under both names: with an empty config the CLI may fall back to its default helper, osxkeychain.
    printf '#!/bin/sh\ntouch "%s"\nexit 1\n' "$marker" >"$bin/docker-credential-desktop"
    cp "$bin/docker-credential-desktop" "$bin/docker-credential-osxkeychain"
    chmod +x "$bin/docker-credential-desktop" "$bin/docker-credential-osxkeychain"
    printf 'FROM busybox:1.36\n' >"$ctx/Dockerfile"
    probe_image="codeo-serve-live-probe-$$"
    run "${host_env[@]}" "PATH=$bin:$PATH" "DOCKER_CONFIG=$home_d" docker build -q --pull --no-cache -t "$probe_image" "$ctx"
    if ((rc != 0)); then
        fail "a public build never calls the credential helper" "docker build exited $rc: $out"
    elif [[ -e "$marker" ]]; then
        fail "a public build never calls the credential helper" "a docker-credential stand-in (desktop or osxkeychain) was called"
    else
        pass "a public build never calls the credential helper"
    fi
    probe_remove

    run serve_cmd check
    if ((rc != 0)); then
        fail "serve check prints the docker and gh lines" "exit $rc, output: $out"
    elif ! grep -q '^docker: answers' <<<"$out"; then
        fail "serve check prints the docker and gh lines" "no 'docker: answers'; output: $out"
    elif ! grep -q '^docker buildx: found' <<<"$out"; then
        fail "serve check prints the docker and gh lines" "no 'docker buildx: found'; output: $out"
    elif ! grep -q '^docker config: has auths' <<<"$out"; then
        fail "serve check prints the docker and gh lines" "no 'docker config: has auths'; output: $out"
    elif ! grep -q "^gh token: stored in gh's hosts file" <<<"$out"; then
        fail "serve check prints the docker and gh lines" "no gh token line (gh auth login --insecure-storage); output: $out"
    else
        pass "serve check prints the docker and gh lines"
    fi
}
if [[ "$(uname -s)" == Darwin ]]; then
    macos_docker_config
else
    skip "macOS docker config" "not a macOS host"
fi

# 2b. the pool: add each host, check `serve hosts` lists it. Only hosts this run added are remembered for removal.
pool_add() {
    local name spec
    while IFS=' ' read -r name spec; do
        [[ -n "$name" ]] || continue
        run serve_cmd add "$name" "$spec"
        if ((rc == 0)); then
            pool_added="$pool_added $name"
            pass "serve add $name"
        elif grep -q 'already in the pool' <<<"$out"; then
            skip "serve add $name" "already in the pool; this run leaves it alone and will not remove it"
        else
            fail "serve add $name" "exit $rc: $out"
        fi
    done <<<"$pool_specs"
    run serve_cmd hosts
    local n
    for n in $pool_names; do
        if ((rc == 0)) && grep -Eq "(^|[[:space:]])$n([[:space:]]|\$)" <<<"$out"; then
            pass "serve hosts lists $n"
        else
            fail "serve hosts lists $n" "exit $rc, output: $out"
        fi
    done
}
if [[ -n "$pool_names" ]]; then pool_add; fi

# 3. the throwaway home container, and ping through it.
run docker run -d --rm --name "$cname" -v "$serve_volume:$serve_dir:ro" \
    --add-host=host.docker.internal:host-gateway "$image" sleep infinity
if ((rc != 0)); then
    fail "start throwaway container" "docker run exited $rc: $out"
    summary
fi
pass "start throwaway container $cname"
launch_in_home ping
if [[ -n "$pool_names" ]]; then
    for n in $pool_names; do
        if ((rc == 0)) && grep -q "^$n: serve: ok" <<<"$out"; then
            pass "ping answers $n: serve: ok"
        else
            fail "ping answers $n: serve: ok" "exit $rc, output: $out"
        fi
    done
else
    setup=$(ping_setup "$rc" "$out") || setup=""
    if [[ "$setup" == single ]]; then
        pass "ping answers serve: ok"
    elif [[ "$setup" == pool ]]; then
        pass "ping answers local: serve: ok (this host has a pool)"
    else
        fail "ping answers serve: ok" "exit $rc, output: $out (is sshd running and reachable from containers?)"
    fi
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

# 4b. the pool rotation: two starts on different hosts, status on each, the holder.
pool_host_count=$(wc -w <<<"$pool_names" | tr -d ' ')
# pool_start <issue> <branch> <label>: start through the pool, set started_on to the host's name.
pool_start() {
    started_on=""
    attempted_issue=$1
    launch_in_home start "$1" "$2"
    if ((rc == 0)) && grep -q '^home-launch: started on ' <<<"$out"; then
        started_on=$(sed -n 's/^home-launch: started on //p' <<<"$out" | head -n 1)
        pass "$3: start $1 $2 reports started on $started_on"
    else
        fail "$3: start $1 $2 reports started on <name>" "exit $rc, output: $out"
        return 1
    fi
    launch_in_home status "$1"
    if grep -q "^$started_on: serve: .*running" <<<"$out"; then
        pass "$3: status $1 says running on $started_on"
    else
        fail "$3: status $1 says running on $started_on" "exit $rc, output: $out"
    fi
    local n
    for n in $pool_names; do
        [[ "$n" != "$started_on" ]] || continue
        if grep -q "^$n: serve: .*missing" <<<"$out"; then
            pass "$3: status $1 says missing on $n"
        else
            fail "$3: status $1 says missing on $n" "output: $out"
        fi
    done
    # stdout only: a "skipped <name>: did not answer" note goes to stderr and must not decide the comparison.
    set +e
    out=$(bash "$root/.devcontainer/codeo-pool.sh" holder "$1" 2>/dev/null)
    rc=$?
    set -e
    if ((rc == 0)) && [[ "$out" == "$started_on" ]]; then
        pass "$3: holder $1 resolves to $started_on"
    else
        fail "$3: holder $1 resolves to $started_on" "exit $rc, output: $out"
    fi
}
pool_rotation() {
    local first
    if ((pool_host_count < 2)); then
        skip "pool rotation" "fewer than two --pool hosts"
        return 0
    fi
    if [[ -z "$issue" || -z "$branch" ]]; then
        skip "pool rotation" "no --issue and --branch (or CODEO_LIVE_ISSUE and CODEO_LIVE_BRANCH)"
        return 0
    fi
    if [[ ! "$issue" =~ ^[1-9][0-9]*$ ]]; then
        fail "pool rotation" "the issue must be a positive integer, got: $issue"
        return 0
    fi
    started_on=""
    pool_start "$issue" "$branch" "first" || return 0
    first=$started_on
    if [[ -z "$issue2" || -z "$branch2" ]]; then
        skip "pool rotation, second start" "no --issue2 and --branch2 (one issue cannot be started twice)"
        return 0
    fi
    if [[ ! "$issue2" =~ ^[1-9][0-9]*$ ]]; then
        fail "pool rotation, second start" "--issue2 must be a positive integer, got: $issue2"
        return 0
    fi
    pool_start "$issue2" "$branch2" "second" || return 0
    if [[ "$started_on" != "$first" ]]; then
        pass "the two starts landed on different hosts ($first, $started_on)"
    else
        fail "the two starts landed on different hosts" "both landed on $first"
    fi
    second_issue_started=$issue2
}
if [[ -n "$pool_names" ]]; then pool_rotation; fi

# 5. the real start, only when asked (a pool replaces it with the rotation checks above).
if [[ -n "$pool_names" ]]; then
    skip "real start" "--pool given: the rotation checks cover the start"
elif [[ -n "$issue" && -n "$branch" ]]; then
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
            if [[ "${setup:-single}" == pool ]]; then second_wording="home-launch: refused:"; else second_wording="serve: failed:"; fi
            if second_start_ok "${setup:-single}" "$rc" "$out" "$issue" "codeo-$owner-$issue"; then
                pass "second start is refused ($second_wording)"
            else
                fail "second start is refused ($second_wording)" "exit $rc, output: $out"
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

# 7b. a caller without the key is refused: a key generated now, which the service never trusted, and no key at
# all, both end in "Permission denied" (exit 255) and the service never answers.
# shellcheck disable=SC2016  # the script is for the container's shell
keyless_probe='
d=$1
read_key() { grep "^$1=" "$d/client.conf" | head -n 1 | cut -d= -f2-; }
u=$(read_key user); h=$(read_key host); p=$(read_key port)
t=$(mktemp -d)
trap "rm -rf $t" EXIT
ssh-keygen -q -t ed25519 -N "" -f "$t/stranger"
opts="-o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$d/known_hosts -o PreferredAuthentications=publickey"
rc=0
SSH_AUTH_SOCK= ssh -F /dev/null $opts -i "$t/stranger" -o IdentitiesOnly=yes -p "$p" "$u@$h" ping </dev/null 2>&1 || rc=$?
echo "stranger-rc=$rc"
rc=0
SSH_AUTH_SOCK= ssh -F /dev/null $opts -o IdentityFile=none -o IdentitiesOnly=yes -p "$p" "$u@$h" ping </dev/null 2>&1 || rc=$?
echo "nokey-rc=$rc"
'
run docker exec -u dev "$cname" bash -c "$keyless_probe" probe "$serve_dir"
if grep -q 'serve: ok' <<<"$out"; then
    fail "a caller without the key is refused" "the service answered: $out"
elif [[ "$(grep -c 'Permission denied' <<<"$out")" -ge 2 ]] && grep -q 'stranger-rc=255' <<<"$out" && grep -q 'nokey-rc=255' <<<"$out"; then
    pass "a caller without the key is refused (a fresh key and no key: Permission denied, exit 255)"
else
    fail "a caller without the key is refused" "expected two Permission denied and exit 255 twice; output: $out"
fi

# 8. cleanup: the throwaway container goes now; the service goes unless asked to stay.
rm_container
if docker ps -a --format '{{.Names}}' | grep -qx "$cname"; then
    fail "throwaway container removed" "$cname is still there"
else
    pass "throwaway container removed"
fi
if [[ -n "$pool_added" && "${CODEO_LIVE_KEEP:-}" != 1 ]]; then
    for n in $pool_added; do
        check_run "serve remove $n" 0 "$n" serve_cmd remove "$n"
    done
    pool_added=""
    run serve_cmd hosts
    for n in $pool_names; do
        if grep -Eq "(^|[[:space:]])$n([[:space:]]|\$)" <<<"$out"; then
            fail "serve hosts no longer lists $n" "still listed: $out"
        fi
    done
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
