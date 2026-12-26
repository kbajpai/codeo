#!/usr/bin/env bash
# Guards the host record the launchers write: .devcontainer/codeo-container.sh puts codeo-host.sh's
# record into the container's home through stdin (docker exec -i), once, and never fails a launch
# over it. Each case is a function named in the final cases=( ... ) array; add a case by writing a
# function and listing it. The script runs with PATH holding only a stub docker that logs every call,
# answers inspect and exec (the record's presence comes from the rec_rc file, the stdin of
# `exec -i ... cat` is saved to rec_stdin).
#
#   bash tests/host-launch.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo_root() { cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd; }
repo=$(repo_root)
container_script="$repo/.devcontainer/codeo-container.sh"
host_script="$repo/.devcontainer/codeo-host.sh"
bash_abs=$(command -v bash)

failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# shellcheck source=fixtures/system-mirror.sh
source "$repo/tests/fixtures/system-mirror.sh"
# shellcheck source=portable-helpers.sh
source "$repo/tests/portable-helpers.sh"
mirror="$scratch/system"
system_mirror "$mirror"

# hl_setup <name>: a scratch directory hl_dir with a stub docker in bin/. Files: state (missing,
# stopped or running), rec_rc (the status of `test -s` on the record: 1 = none yet, 0 = present),
# write_rc (status of the record write; a failing write saves nothing), inspect_rc and inspect_out (what
# `inspect --format {{.Config.Image}}` exits with and prints; default codeo-dev:<name>), calls (every call), rec_stdin (the last record written).
hl_setup() {
    hl_dir="$scratch/$1"
    mkdir -p "$hl_dir/bin"
    printf '%s' "$mirror" >"$hl_dir/mirror"
    for hl_tool in shasum sha256sum cut sed; do if hl_path=$(command -v "$hl_tool"); then ln -sf "$hl_path" "$hl_dir/bin/$hl_tool"; fi; done
    : >"$hl_dir/calls"
    echo "${2:-missing}" >"$hl_dir/state"
    echo 1 >"$hl_dir/rec_rc"
    echo 0 >"$hl_dir/write_rc"
    echo 0 >"$hl_dir/inspect_rc"
    cat >"$hl_dir/bin/docker" <<'STUB'
#!/bin/bash
d=${0%/bin/docker}
echo "$*" >>"$d/calls"
state=$(<"$d/state")
case "$1" in
    inspect)
        if [[ "$*" == "inspect --format {{.Config.Image}} "* ]]; then
            if [[ -f "$d/inspect_out" ]]; then printf "%s\n" "$(<"$d/inspect_out")"; else echo "codeo-dev:$4"; fi
            exit "$(<"$d/inspect_rc")"
        fi
        case "$*" in
            *codeo.owner*) echo tester; exit 0 ;;
            *codeo.repo*) echo kbajpai/codeo; exit 0 ;;
        esac
        case "$state" in
            missing) exit 1 ;;
            running) echo true ;;
            *) echo false ;;
        esac
        ;;
    image)
        case "$*" in
            *codeo.owner*) echo tester ;;
            *codeo.repo*) echo kbajpai/codeo ;;
        esac
        exit 0 ;;
    volume) case "$2" in inspect) exit 1 ;; esac ;;
    run | start) echo running >"$d/state" ;;
    rm) echo missing >"$d/state" ;;
    exec)
        case "$*" in
            *"test -s"*)
                # A saved record is judged by the real command text; otherwise rec_rc answers.
                if [[ -f "$d/home/.codeo-host" ]]; then PATH=$(<"$d/mirror") HOME="$d/home" bash -c "$5"; exit $?; fi
                exit "$(<"$d/rec_rc")" ;;
            "exec -i "*" cat > "*)
                while IFS= read -r line || [[ -n "$line" ]]; do echo "$line"; done >"$d/rec_stdin"
                rc=$(<"$d/write_rc")
                if ((rc == 0)); then mkdir -p "$d/home"; cp "$d/rec_stdin" "$d/home/.codeo-host"; echo 0 >"$d/rec_rc"; fi
                exit "$rc"
                ;;
            *" test -d "*) exit 0 ;;
        esac
        ;;
esac
exit 0
STUB
    chmod +x "$hl_dir/bin/docker"
    ln -sf "$(command -v tr)" "$hl_dir/bin/tr"
    # gh answers `api user -q .login` from STUB_LOGIN (the caller's GitHub login); id -un answers tester.
    printf '#!/bin/bash\n[[ "$1" != auth ]] || exit 1\n[[ -n "${STUB_LOGIN:-}" ]] || exit 1\necho "$STUB_LOGIN"\n' >"$hl_dir/bin/gh"
    printf '#!/bin/bash\necho tester\n' >"$hl_dir/bin/id"
    chmod +x "$hl_dir/bin/gh" "$hl_dir/bin/id"
    # A track script that does nothing, so the tracker never touches the network.
    printf '%s\n' 'exit 0' >"$hl_dir/track.sh"
}

# hl_run <args...>: run the launcher with only the stub on PATH; sets hl_rc, hl_err. HL_HOST sets
# CODEO_HOST (default the real codeo-host.sh).
hl_run() {
    hl_rc=0
    : >"$hl_dir/gitconfig"
    env -i ${CODEO_HOME:+CODEO_HOME="$CODEO_HOME"} PATH="$hl_dir/bin" HOME="$hl_dir" GIT_CONFIG_GLOBAL="$hl_dir/gitconfig" \
        STUB_LOGIN=tester CODEO_TRACK="$hl_dir/track.sh" CODEO_HOST="${HL_HOST-$host_script}" \
        "$bash_abs" "$container_script" "$@" >"$hl_dir/out" 2>"$hl_dir/err" || hl_rc=$?
    hl_err=$(<"$hl_dir/err")
}

# hl_record_writes: how many times the record was written.
hl_record_writes() { grep -c '^exec -i .* cat > ' "$hl_dir/calls" || true; }

t_home_creation_writes_the_record_once() {
    hl_setup creation
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    [[ "$(hl_record_writes)" == 1 ]] || fail "expected one record write: $(<"$hl_dir/calls")"
    local first
    first=$(head -n 1 "$hl_dir/rec_stdin" 2>/dev/null || true)
    [[ "$first" == '# codeo host record'* ]] || fail "the record starts with: $first"
    grep -q '^source=host-command$' "$hl_dir/rec_stdin" || fail 'the record lacks source=host-command'
    ! grep -q 'after_creation' "$hl_dir/rec_stdin" || fail 'a fresh creation has after_creation'
    grep -q '^container=codeo-tester-9bba5c53-home$' "$hl_dir/rec_stdin" || fail 'the record lacks container=codeo-tester-9bba5c53-home'
    grep -q '^image=codeo-dev:codeo-tester-9bba5c53-home$' "$hl_dir/rec_stdin" || fail 'the record lacks the image'
}

t_second_run_does_not_rewrite() {
    hl_setup second
    hl_run home
    cp "$hl_dir/rec_stdin" "$hl_dir/first_record"
    : >"$hl_dir/calls"
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "second home exited $hl_rc: $hl_err"
    [[ "$(hl_record_writes)" == 0 ]] || fail "the record was rewritten: $(<"$hl_dir/calls")"
    cmp -s "$hl_dir/first_record" "$hl_dir/rec_stdin" || fail 'the saved record changed'
    [[ -z "$hl_err" ]] || fail "second run printed: $hl_err"
}

t_running_container_without_record_gets_a_late_one() {
    hl_setup late running
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    [[ "$(hl_record_writes)" == 1 ]] || fail 'expected one record write'
    grep -q '^after_creation=yes$' "$hl_dir/rec_stdin" || fail 'a late record lacks after_creation=yes'
    grep -q '^source=host-command$' "$hl_dir/rec_stdin" || fail 'the late record lacks source=host-command'
}

t_late_container_image_is_read_not_assumed() {
    hl_setup lateimg running
    echo custom:7 >"$hl_dir/inspect_out"
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    grep -qx 'image=custom:7' "$hl_dir/rec_stdin" || fail "image: $(grep '^image=' "$hl_dir/rec_stdin" || true)"
}

t_late_container_image_unreadable_is_unknown() {
    hl_setup lateunk running
    echo 1 >"$hl_dir/inspect_rc"
    : >"$hl_dir/inspect_out"
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    grep -qx 'image=unknown: the image was not read from the container' "$hl_dir/rec_stdin" || fail "image: $(grep '^image=' "$hl_dir/rec_stdin" || true)"
    hl_setup lateempty running
    : >"$hl_dir/inspect_out"
    hl_run home
    grep -qx 'image=unknown: the image was not read from the container' "$hl_dir/rec_stdin" || fail "empty output: $(grep '^image=' "$hl_dir/rec_stdin" || true)"
}

t_creation_record_never_inspects_the_image() {
    hl_setup creationimg
    echo custom:7 >"$hl_dir/inspect_out"
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    ! grep -q 'Config.Image' "$hl_dir/calls" || fail "inspect read the image: $(<"$hl_dir/calls")"
    grep -qx 'image=codeo-dev:codeo-tester-9bba5c53-home' "$hl_dir/rec_stdin" || fail 'the creation record lost the image argument'
}

t_rebuilt_container_gets_a_normal_record() {
    hl_setup rebuild running
    hl_run home --rebuild
    [[ "$hl_rc" == 0 ]] || fail "home --rebuild exited $hl_rc: $hl_err"
    local calls
    calls=$(<"$hl_dir/calls")
    [[ "$calls" == *'rm -f codeo-tester-9bba5c53-home'* ]] || fail "no docker rm -f: $calls"
    [[ "$(hl_record_writes)" == 1 ]] || fail "expected one record write: $calls"
    ! grep -q 'after_creation' "$hl_dir/rec_stdin" || fail 'a rebuilt container record is marked late'
    grep -q '^source=host-command$' "$hl_dir/rec_stdin" || fail 'the rebuilt record lacks source=host-command'
}

t_shell_on_a_stopped_container_starts_it_then_records() {
    hl_setup shell stopped
    hl_run shell home
    [[ "$hl_rc" == 0 ]] || fail "shell exited $hl_rc: $hl_err"
    local start_line write_line
    start_line=$(grep -n '^start codeo-tester-9bba5c53-home' "$hl_dir/calls" | head -n 1 | cut -d: -f1 || true)
    write_line=$(grep -n '^exec -i .* cat > ' "$hl_dir/calls" | head -n 1 | cut -d: -f1 || true)
    [[ -n "$start_line" && -n "$write_line" ]] || fail "no start or no write: $(<"$hl_dir/calls")"
    [[ -z "$start_line" || -z "$write_line" ]] || ((start_line < write_line)) || fail 'the record was written before the start'
    grep -q '^after_creation=yes$' "$hl_dir/rec_stdin" || fail 'the shell record lacks after_creation=yes'
}

t_missing_codeo_host_prints_one_note_and_still_creates() {
    hl_setup nohost
    HL_HOST="$hl_dir/nope.sh" hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    [[ "$(hl_record_writes)" == 0 ]] || fail 'a record was written without codeo-host.sh'
    [[ "$(grep -c 'note: codeo-host.sh is not beside this script' "$hl_dir/err")" == 1 ]] || fail "expected one note: $hl_err"
    grep -q '^run ' "$hl_dir/calls" || fail 'the container was not created'
    grep -q 'devcontainer-start.sh' "$hl_dir/calls" || fail 'the start script did not run'
}

t_capture_failure_never_fails_the_launch() {
    hl_setup capfail
    printf '%s\n' 'exit 3' >"$hl_dir/host.sh"
    HL_HOST="$hl_dir/host.sh" hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    [[ "$(grep -c 'codeo-container: note:' "$hl_dir/err")" == 1 ]] || fail "expected one note: $hl_err"
    [[ "$(hl_record_writes)" == 0 ]] || fail 'a record was written after a failed capture'
    grep -q 'devcontainer-start.sh' "$hl_dir/calls" || fail 'the start script did not run'
    # A failing write is a note too.
    hl_setup writefail
    echo 1 >"$hl_dir/write_rc"
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home with a failing write exited $hl_rc: $hl_err"
    [[ "$(grep -c 'codeo-container: note:' "$hl_dir/err")" == 1 ]] || fail "expected one note for the write: $hl_err"
    [[ ! -e "$hl_dir/home/.codeo-host" ]] || fail 'a failed write saved a record'
}

t_the_record_is_passed_through_stdin_not_on_the_command_line() {
    hl_setup stdin
    hl_run home
    local key
    for key in captured= host_name= host_user= host_os= host_arch= lan_ip= wifi= 'codeo host record'; do
        ! grep -qF -- "$key" "$hl_dir/calls" || fail "docker's argv carries $key: $(<"$hl_dir/calls")"
    done
    grep -q '^host_os=' "$hl_dir/rec_stdin" || fail 'the record on stdin lacks host_os'
}


# pv_setup <name>: a scratch directory pv_dir for the private-repository cases: a stub docker (logs every argv to calls;
# `exec` records its argv and GH_TOKEN to docker-env, the one place a token may appear; a remote-context export fails
# when export_fail exists, with a message on stderr; `build -t` records its context to build-ctx and whether that
# context holds a Dockerfile), a stub git (logs to gcalls; its environment goes to git-env; ls-remote answers a commit;
# clone makes <dest>/.devcontainer/Dockerfile unless git_fail exists) and a gh that knows no token.
pv_setup() {
    pv_dir="$scratch/$1"
    mkdir -p "$pv_dir/bin" "$pv_dir/tmp"
    : >"$pv_dir/calls"
    : >"$pv_dir/gcalls"
    : >"$pv_dir/docker-env"
    : >"$pv_dir/git-env"
    echo missing >"$pv_dir/state"
    cat >"$pv_dir/bin/docker" <<'STUB'
#!/bin/bash
d=${0%/bin/docker}
echo "$*" >>"$d/calls"
state=$(<"$d/state")
case "$1" in
    inspect)
        case "$*" in
            *codeo.owner*) echo tester; exit 0 ;;
            *codeo.repo*) echo kbajpai/codeo; exit 0 ;;
        esac
        case "$state" in
            missing) exit 1 ;;
            running) echo true ;;
            *) echo false ;;
        esac ;;
    image)
        case "$*" in
            *codeo.owner*) echo tester ;;
            *codeo.repo*) echo kbajpai/codeo ;;
            *" --format "*) ;;
            *) [[ -e "$d/image" ]] || exit 1 ;;
        esac
        exit 0 ;;
    volume)
        case "$2" in
            inspect) exit 1 ;;
            create)
                [[ ! -e "$d/warn_volume" ]] || echo 'WARNING: from volume create' >&2
                if [[ -e "$d/fail_volume" ]]; then [[ ! -s "$d/fail_volume" ]] || echo "$(<"$d/fail_volume")" >&2; exit 1; fi ;;
        esac ;;
    run) echo running >"$d/state"; echo cid0123456789ab ;;
    start) echo running >"$d/state" ;;
    rm)
        if [[ -e "$d/fail_rm" ]]; then [[ ! -s "$d/fail_rm" ]] || echo "$(<"$d/fail_rm")" >&2; exit 1; fi
        echo missing >"$d/state" ;;
    build)
        case "$*" in
            *" -o type=local,dest="*)
                IFS= read -r -d "" _ || true
                if [[ -e "$d/export_fail" ]]; then echo "export denied: repository not found" >&2; exit 1; fi
                all=$*
                dest=${all##*dest=}
                dest=${dest%% *}
                mkdir -p "$dest"
                { [[ -e "${dest%/*}/.export.err" ]] && echo beside; [[ -e "$dest/.export.err" ]] && echo inside; } >"$d/held-where" || true
                [[ ! -e "$d/export_warn" ]] || echo "WARNING: build progress line" >&2
                [[ ! -e "$d/export_buildkit_warn" ]] || printf '%s\n' '#9 4.123 warning: unused variable' "#9 5.0 WARNING: Running pip as the 'root' user" 'warning: real notice' >&2
                printf 'FROM scratch\n' >"$dest/Dockerfile"
                exit 0 ;;
        esac
        if [[ -f "$d/build_noise" ]]; then printf '%s\n' '#6 CACHED' '#7 CACHED' '#8 exporting layers' 'fetch https://user:secret@example.test/r.git' >&2; fi
        if [[ -f "$d/build_delay" ]]; then sleep "$(<"$d/build_delay")"; fi
        if [[ -f "$d/build_fail_lines" ]]; then
            i=1
            n=$(<"$d/build_fail_lines")
            while ((i <= n)); do echo "noise line $i" >&2; i=$((i + 1)); done
            # build_hang: hold the build until the case writes release (a TERM reaches the script's trap only after it).
            if [[ -f "$d/build_hang" ]]; then
                i=0
                while [[ ! -f "$d/release" ]] && ((i < 100)); do sleep 0.1; i=$((i + 1)); done
            fi
            exit 1
        fi
        for last; do :; done
        { echo "$last"; [[ -f "$last/Dockerfile" ]] && echo has-dockerfile; } >"$d/build-ctx"
        : >"$d/image" ;;
    exec)
        { echo "$*"; echo "GH_TOKEN=${GH_TOKEN-unset}"; } >>"$d/docker-env"
        case "$*" in
            *devcontainer-start.sh*)
                if [[ -f "$d/start_plugins" ]]; then
                    echo 'plugins: installed superpowers' >&2
                    echo 'plugins: superpowers is not installed: check the network, then re-run this script' >&2
                    echo 'plugins: refusing o/r@x: bad ref' >&2
                    echo 'plugins: superpowers, codeo x' >&2
                    echo 'devcontainer-start: TODO — plugins.sh did not finish: fix what it printed above, then re-run' >&2
                fi
                if [[ -f "$d/start_todo" ]]; then
                    echo 'devcontainer-start: TODO — Claude Code is not logged in: run claude auth login' >&2
                    echo 'devcontainer-start: what is left to do, in this order:' >&2
                    echo '  1. run claude auth login' >&2
                    echo 'devcontainer-start: ready'
                fi
                exit 0 ;;
            *"test -s"*) exit 0 ;;
            *" chown "*)
                if [[ -e "$d/fail_chown" ]]; then [[ ! -s "$d/fail_chown" ]] || echo "$(<"$d/fail_chown")" >&2; exit 1; fi ;;
            *" test -d "*) [[ -e "$d/clone" ]] || exit 1 ;;
            *" clone "*)
                if [[ -e "$d/clone_unauth_fail" && "$*" != *" -e GH_TOKEN "* ]]; then exit 1; fi
                : >"$d/clone" ;;
        esac ;;
esac
exit 0
STUB
    cat >"$pv_dir/bin/git" <<'STUB'
#!/bin/bash
d=${0%/bin/git}
echo "$*" >>"$d/gcalls"
{ printf '%s | GH_TOKEN=%s |' "$1" "${GH_TOKEN-unset}"; for v in ${!GIT_CONFIG_*}; do printf ' %s=%s' "$v" "${!v}"; done; echo; } >>"$d/git-env"
case "$1" in
    config) exit 1 ;;
    ls-remote) printf '0123456789abcdef0123456789abcdef01234567\trefs/heads/main\n' ;;
    clone)
        [[ ! -e "$d/git_fail" ]] || { echo "fatal: repository not found" >&2; exit 128; }
        for last; do :; done
        mkdir -p "$last/.devcontainer"
        printf 'FROM scratch\nRUN true\n' >"$last/.devcontainer/Dockerfile" ;;
esac
exit 0
STUB
    # `gh auth token` prints the contents of $pv_dir/gh_token when that file exists; any other `gh auth` fails.
    cat >"$pv_dir/bin/gh" <<'STUB'
#!/bin/bash
d=${0%/bin/gh}
if [[ "$1" == auth ]]; then
    if [[ "$2" == token && -s "$d/gh_token" ]]; then cat "$d/gh_token"; exit 0; fi
    exit 1
fi
echo tester
STUB
    printf '#!/bin/bash\necho tester\n' >"$pv_dir/bin/id"
    printf '%s\n' 'exit 0' >"$pv_dir/track.sh"
    chmod +x "$pv_dir/bin/docker" "$pv_dir/bin/git" "$pv_dir/bin/gh" "$pv_dir/bin/id"
}

# pv_run <token> <args...>: run the launcher against an explicit remote with the stubs and the system mirror on PATH;
# <token> is the GH_TOKEN it holds (empty for none). Sets pv_rc and pv_err.
pv_run() {
    local tok=$1
    shift
    pv_rc=0
    : >"$pv_dir/gitconfig"
    env -i ${tok:+GH_TOKEN="$tok"} ${PV_VERBOSE:+CODEO_VERBOSE="$PV_VERBOSE"} CODEO_REPO_URL=https://github.com/kbajpai/codeo.git TMPDIR="$pv_dir/tmp" \
        PATH="$pv_dir/bin:$mirror" HOME="$pv_dir" GIT_CONFIG_GLOBAL="$pv_dir/gitconfig" \
        CODEO_TRACK="$pv_dir/track.sh" CODEO_HOST="$host_script" "$bash_abs" "$container_script" "$@" \
        >"$pv_dir/out" 2>"$pv_dir/err" || pv_rc=$?
    pv_err=$(<"$pv_dir/err")
}

pv_tok=ghp_SECRETtoken123

t_private_remote_ref_uses_the_helper() {
    pv_setup refhelper
    pv_run "$pv_tok" home
    [[ "$pv_rc" == 0 ]] || fail "home exited $pv_rc: $pv_err"
    local line
    line=$(grep '^ls-remote ' "$pv_dir/git-env" | head -1) || true
    [[ "$line" == *"GH_TOKEN=$pv_tok"* ]] || fail "ls-remote did not run under the token: $line"
    [[ "$line" == *'GIT_CONFIG_COUNT=2'* && "$line" == *'GIT_CONFIG_KEY_0=credential.https://github.com.helper'* ]] || fail "ls-remote has no scoped helper: $line"
    grep -qF 'ls-remote https://github.com/kbajpai/codeo.git refs/heads/main' "$pv_dir/gcalls" || fail "ls-remote argv changed: $(<"$pv_dir/gcalls")"
}

t_private_build_falls_back_to_a_host_clone() {
    pv_setup fallback
    : >"$pv_dir/export_fail"
    pv_run "$pv_tok" home
    [[ "$pv_rc" == 0 ]] || fail "home exited $pv_rc: $pv_err"
    grep -q '^clone --depth 1 --filter=blob:none --sparse --branch main https://github.com/kbajpai/codeo.git ' "$pv_dir/gcalls" || fail "no sparse clone: $(<"$pv_dir/gcalls")"
    grep -q '^-C .*/src sparse-checkout set .devcontainer$' "$pv_dir/gcalls" || fail "no sparse-checkout: $(<"$pv_dir/gcalls")"
    local ctx sha build
    ctx=$(head -n1 "$pv_dir/build-ctx")
    [[ "$ctx" == */src/.devcontainer ]] || fail "build context is $ctx"
    [[ "$(sed -n 2p "$pv_dir/build-ctx")" == has-dockerfile ]] || fail "the context held no Dockerfile when docker build ran"
    sha=$(printf 'FROM scratch\nRUN true\n' | sha256sum | cut -d' ' -f1)
    build=$(grep '^build -t ' "$pv_dir/calls")
    [[ "$build" == *"--label codeo.dockerfile.sha256=$sha "* ]] || fail "no Dockerfile hash label: $build"
    [[ "$build" == *'--label codeo.ref='*' --label codeo.owner=tester --label codeo.repo=kbajpai/codeo '* ]] || fail "labels changed: $build"
    [[ ! -e "$ctx" && -z "$(ls -A "$pv_dir/tmp")" ]] || fail "the clone's temporary directory is left: $(ls -A "$pv_dir/tmp")"
}

t_private_build_hides_the_failed_export() {
    pv_setup hidden
    : >"$pv_dir/export_fail"
    pv_run "$pv_tok" home
    [[ "$pv_err" != *'export denied'* ]] || fail "the failed export was shown though the host clone worked: $pv_err"
    pv_setup shown
    : >"$pv_dir/export_fail"
    : >"$pv_dir/git_fail"
    PV_VERBOSE=1 pv_run "$pv_tok" home
    [[ "$pv_err" == *'export denied'* ]] || fail "the failed export was hidden though the host clone failed too: $pv_err"
    [[ "$pv_err" != *"$pv_tok"* ]] || fail "the token is on stderr"
    [[ -z "$(ls -A "$pv_dir/tmp")" ]] || fail "a temporary directory is left: $(ls -A "$pv_dir/tmp")"
}

t_private_build_shows_the_held_stderr_of_a_good_export() {
    pv_setup warn
    : >"$pv_dir/export_warn"
    pv_run "$pv_tok" home
    [[ "$pv_rc" == 0 ]] || fail "home exited $pv_rc: $pv_err"
    [[ "$pv_err" == *'WARNING: build progress line'* ]] || fail "the stderr of a successful export was lost: $pv_err"
    ! grep -q '^clone' "$pv_dir/gcalls" || fail "git cloned though docker's export worked"
    [[ "$(<"$pv_dir/held-where")" == beside ]] || fail "the held stderr is not beside the export destination: $(<"$pv_dir/held-where")"
    [[ -z "$(ls -A "$pv_dir/tmp")" ]] || fail "a temporary directory is left: $(ls -A "$pv_dir/tmp")"
    ! grep -q "$pv_tok" "$pv_dir/out" "$pv_dir/err" || fail "the token is on stdout or stderr"
}

# pv_logs: the codeo-container-log files left in this case's TMPDIR.
pv_logs() { find "$pv_dir/tmp" -name 'codeo-container-log.*' 2>/dev/null; }

t_quiet_success_shows_only_actionable_lines() {
    pv_setup quiet
    : >"$pv_dir/build_noise"
    : >"$pv_dir/start_todo"
    pv_run "" issue 7 feat/x --yes
    [[ "$pv_rc" == 0 ]] || fail "issue exited $pv_rc: $pv_err"
    [[ "$pv_err" == *'devcontainer-start: TODO — Claude Code is not logged in: run claude auth login'* ]] || fail "no TODO line: $pv_err"
    [[ "$pv_err" == *'devcontainer-start: what is left to do, in this order:'* ]] || fail "no what-is-left line: $pv_err"
    [[ "$pv_err" == *$'\n  1. run claude auth login'* ]] || fail "no numbered line: $pv_err"
    [[ "$pv_err" == *'codeo-container: building'* ]] || fail "the script's own building line is gone: $pv_err"
    [[ "$pv_err" != *'#6 CACHED'* && "$pv_err" != *'#8 exporting layers'* ]] || fail "build noise on stderr: $pv_err"
    grep -qx 'cid0123456789ab' "$pv_dir/out" || fail "the container id left stdout: $(<"$pv_dir/out")"
    grep -qx 'devcontainer-start: ready' "$pv_dir/out" || fail "the ready line left stdout: $(<"$pv_dir/out")"
    [[ -z "$(pv_logs)" ]] || fail "a log is left: $(pv_logs)"
}

t_quiet_success_shows_warning_lines() {
    pv_setup quietwarn
    : >"$pv_dir/export_warn"
    pv_run "$pv_tok" home
    [[ "$pv_rc" == 0 ]] || fail "home exited $pv_rc: $pv_err"
    [[ "$pv_err" == *'WARNING: build progress line'* ]] || fail "the WARNING line was swallowed: $pv_err"
    [[ -z "$(pv_logs)" ]] || fail "a log is left: $(pv_logs)"
}

t_quiet_success_hides_buildkit_warning_lines() {
    pv_setup quietbk
    : >"$pv_dir/export_buildkit_warn"
    pv_run "$pv_tok" home
    [[ "$pv_rc" == 0 ]] || fail "home exited $pv_rc: $pv_err"
    [[ "$pv_err" == *'warning: real notice'* ]] || fail "the real warning was swallowed: $pv_err"
    [[ "$pv_err" != *'unused variable'* && "$pv_err" != *'Running pip'* ]] || fail "a BuildKit progress line was shown: $pv_err"
}

t_quiet_success_shows_plugins_failure_lines_only() {
    pv_setup quietplug
    : >"$pv_dir/start_plugins"
    pv_run "" issue 7 feat/x --yes
    [[ "$pv_rc" == 0 ]] || fail "issue exited $pv_rc: $pv_err"
    [[ "$pv_err" == *'devcontainer-start: TODO — plugins.sh did not finish: fix what it printed'* ]] || fail "no TODO line: $pv_err"
    [[ "$pv_err" == *'plugins: superpowers is not installed: check the network'* ]] || fail "the plugins failure is hidden: $pv_err"
    [[ "$pv_err" == *'plugins: refusing o/r@x: bad ref'* ]] || fail "the refusing line is hidden: $pv_err"
    [[ "$pv_err" != *'installed superpowers'* && "$pv_err" != *'plugins: superpowers, codeo'* ]] || fail "a plugins success line is shown: $pv_err"
}

t_quiet_failure_prints_a_short_log_whole_and_removes_it() {
    pv_setup shortfail
    echo 10 >"$pv_dir/build_fail_lines"
    pv_run "" issue 7 feat/x --yes
    [[ "$pv_rc" != 0 ]] || fail 'a failed build exited 0'
    [[ "$pv_rc" == 1 ]] || fail "the build's status was $pv_rc, not 1"
    [[ "$pv_err" == *'codeo-container: output of the failed run:'* ]] || fail "no header: $pv_err"
    local i
    for i in 1 2 3 4 5 6 7 8 9 10; do
        [[ "$pv_err" == *"noise line $i"$'\n'* || "$pv_err" == *"noise line $i" ]] || fail "noise line $i is not shown: $pv_err"
    done
    [[ -z "$(pv_logs)" ]] || fail "a short log is left: $(pv_logs)"
}

t_quiet_failure_keeps_a_long_log_and_names_it() {
    pv_setup longfail
    echo 100 >"$pv_dir/build_fail_lines"
    pv_run "" issue 7 feat/x --yes
    [[ "$pv_rc" == 1 ]] || fail "the build's status was $pv_rc, not 1"
    [[ "$pv_err" == *'noise line 100'* && "$pv_err" == *'noise line 61'* ]] || fail "the last 40 lines are not shown: $pv_err"
    [[ "$pv_err" != *'noise line 60'$'\n'* && "$pv_err" != *'noise line 1'$'\n'* ]] || fail "more than the last 40 lines are shown"
    local path
    path=$(sed -n 's/^codeo-container: the full output is kept in //p' "$pv_dir/err")
    [[ -n "$path" ]] || fail "the kept path is not named: $pv_err"
    [[ -f "$path" ]] || fail "the named file does not exist: $path"
    [[ "$(grep -c '^noise line ' "$path" || true)" == 100 ]] || fail "the kept log does not hold all 100 lines"
}

t_quiet_failure_ends_with_the_reason() {
    # A long capture: the last stderr line is the stub docker's own last line, and the kept-path line is above the tail.
    pv_setup lastlong
    echo 100 >"$pv_dir/build_fail_lines"
    pv_run "" issue 7 feat/x --yes
    local last kept_n tail_n
    last=$(sed -n '$p' "$pv_dir/err")
    [[ "$last" == 'noise line 100' ]] || fail "the last line is not the build's last line: $last"
    kept_n=$(grep -n '^codeo-container: the full output is kept in ' "$pv_dir/err" | head -n 1) || true
    tail_n=$(grep -n '^noise line 61$' "$pv_dir/err" | head -n 1) || true
    [[ -n "$kept_n" && -n "$tail_n" && "${kept_n%%:*}" -lt "${tail_n%%:*}" ]] || fail "the kept-path line is not above the tail: $pv_err"
    # A die after a short capture: the message is printed again as the last line, after the output.
    pv_setup lastdie
    : >"$pv_dir/build_noise"
    : >"$pv_dir/clone_unauth_fail"
    pv_run "" issue 7 feat/x --yes
    [[ "$pv_rc" == 1 ]] || fail "the clone failure exited $pv_rc, not 1: $pv_err"
    last=$(sed -n '$p' "$pv_dir/err")
    [[ "$last" == 'codeo-container: could not clone branch feat/x of '* ]] || fail "the last line is not the die message: $last"
    [[ "$(grep -c '^codeo-container: could not clone branch' "$pv_dir/err" || true)" == 2 ]] || fail "the message is not shown first and last: $pv_err"
    [[ "$pv_err" == *'codeo-container: output of the failed run:'* ]] || fail "no dump after the message: $pv_err"
    # A die with an empty capture prints the message once.
    pv_setup lastdie0
    : >"$pv_dir/clone_unauth_fail"
    pv_run "" issue 7 feat/x --yes
    [[ "$(grep -c '^codeo-container: could not clone branch' "$pv_dir/err" || true)" == 1 ]] || fail "the message is repeated without a dump: $pv_err"
}

# The docker steps after a build name themselves when they fail; the captured log is not empty, so cap_exit repeats it.
t_quiet_failed_rm_names_the_step() {
    pv_setup failrm
    : >"$pv_dir/build_noise"
    echo running >"$pv_dir/state"
    echo 'Error response from daemon: boom' >"$pv_dir/fail_rm"
    pv_run "" issue 7 feat/x --rebuild --yes
    [[ "$pv_rc" == 1 ]] || fail "the rm failure exited $pv_rc, not 1: $pv_err"
    last=$(sed -n '$p' "$pv_dir/err")
    [[ "$last" == 'codeo-container: could not remove the old container codeo-tester-9bba5c53-7: Error response from daemon: boom' ]] || fail "last line: $last"
}

t_quiet_failed_volume_create_names_the_step() {
    pv_setup failvolume
    : >"$pv_dir/build_noise"
    echo 'Error: no space https://u:s3cret@example.test/x' >"$pv_dir/fail_volume"
    pv_run "" issue 7 feat/x --yes
    [[ "$pv_rc" == 1 ]] || fail "the volume failure exited $pv_rc, not 1: $pv_err"
    last=$(sed -n '$p' "$pv_dir/err")
    [[ "$last" == 'codeo-container: could not create the volume codeo-tester-9bba5c53-7: Error: no space https://<redacted>@example.test/x' ]] || fail "last line: $last"
    [[ "$pv_err" != *s3cret* ]] || fail "the credential is on stderr: $pv_err"
}

t_quiet_failed_chown_names_the_step() {
    pv_setup failchown
    : >"$pv_dir/build_noise"
    : >"$pv_dir/fail_chown"
    pv_run "" issue 7 feat/x --yes
    [[ "$pv_rc" == 1 ]] || fail "the chown failure exited $pv_rc, not 1: $pv_err"
    last=$(sed -n '$p' "$pv_dir/err")
    [[ "$last" == 'codeo-container: could not give dev the ownership of /workspaces and /home/dev/.gemini in codeo-tester-9bba5c53-7' ]] || fail "last line: $last"
}

t_docker_step_keeps_a_success_warning() {
    pv_setup warnvolume
    : >"$pv_dir/build_noise"
    : >"$pv_dir/warn_volume"
    pv_run "" issue 7 feat/x --yes
    [[ "$pv_rc" == 0 ]] || fail "issue exited $pv_rc: $pv_err"
    grep -qx 'WARNING: from volume create' "$pv_dir/err" || fail "the warning is lost: $pv_err"
}

t_quiet_log_never_holds_a_credential() {
    pv_setup nocred
    : >"$pv_dir/build_noise"
    echo 100 >"$pv_dir/build_fail_lines"
    pv_run "" issue 7 feat/x --yes
    [[ "$pv_err" != *'user:secret@'* ]] || fail "the credential is on stderr: $pv_err"
    [[ -n "$(pv_logs)" ]] || fail 'the long log was not kept'
    ! grep -rq secret "$pv_dir/tmp" || fail "a credential reached a file under TMPDIR"
    grep -rq 'fetch https://<redacted>@example.test/r.git' "$pv_dir/tmp" || fail 'the redacted line is not in the log'
}

t_verbose_streams_everything_live() {
    pv_setup verbose
    : >"$pv_dir/build_noise"
    PV_VERBOSE=1 pv_run "" issue 7 feat/x --yes
    [[ "$pv_rc" == 0 ]] || fail "issue exited $pv_rc: $pv_err"
    [[ "$pv_err" == *'#6 CACHED'* && "$pv_err" == *'#8 exporting layers'* ]] || fail "noise is not streamed: $pv_err"
    [[ -z "$(pv_logs)" ]] || fail "a log was created under CODEO_VERBOSE=1"
    pv_setup verbose0
    : >"$pv_dir/build_noise"
    PV_VERBOSE=0 pv_run "" issue 7 feat/x --yes
    [[ "$pv_err" != *'#6 CACHED'* ]] || fail "CODEO_VERBOSE=0 streamed: $pv_err"
}

t_quiet_interrupt_keeps_a_long_log() {
    pv_setup interrupt
    echo 100 >"$pv_dir/build_fail_lines"
    : >"$pv_dir/build_hang"
    : >"$pv_dir/gitconfig"
    env -i CODEO_REPO_URL=https://github.com/kbajpai/codeo.git PATH="$pv_dir/bin:$mirror" TMPDIR="$pv_dir/tmp" HOME="$pv_dir" GIT_CONFIG_GLOBAL="$pv_dir/gitconfig" \
        CODEO_TRACK="$pv_dir/track.sh" CODEO_HOST="$host_script" "$bash_abs" "$container_script" issue 7 feat/x --yes \
        >"$pv_dir/out" 2>"$pv_dir/err" &
    local pid=$! tries=0 rc=0
    # The stub holds the build once it has written its lines; wait for the log to exist (sed buffers its writes, so the
    # lines themselves reach it only when the build ends), then interrupt.
    while [[ "$tries" -lt 100 ]] && [[ -z "$(pv_logs)" ]]; do
        sleep 0.1
        tries=$((tries + 1))
    done
    sleep 0.5
    kill -TERM "$pid"
    : >"$pv_dir/release"
    wait "$pid" || rc=$?
    [[ "$rc" == 143 ]] || fail "TERM exited $rc, not 143"
    pv_err=$(<"$pv_dir/err")
    local path
    path=$(sed -n 's/^codeo-container: the full output is kept in //p' "$pv_dir/err")
    [[ -n "$path" && -f "$path" ]] || fail "the log is not kept and named: $pv_err"
}

t_standalone_stdout_is_untouched() {
    pv_setup stdoutq
    : >"$pv_dir/build_noise"
    : >"$pv_dir/start_todo"
    pv_run "" issue 7 feat/x --yes
    cp "$pv_dir/out" "$scratch/out-quiet"
    pv_setup stdoutv
    : >"$pv_dir/build_noise"
    : >"$pv_dir/start_todo"
    PV_VERBOSE=1 pv_run "" issue 7 feat/x --yes
    cmp -s "$scratch/out-quiet" "$pv_dir/out" || fail "stdout differs between quiet and verbose: $(diff "$scratch/out-quiet" "$pv_dir/out" || true)"
}

t_public_build_keeps_the_remote_context() {
    pv_setup public
    pv_run "$pv_tok" home
    [[ "$pv_rc" == 0 ]] || fail "home exited $pv_rc: $pv_err"
    ! grep -q '^clone' "$pv_dir/gcalls" || fail "git cloned though docker's export worked: $(<"$pv_dir/gcalls")"
    [[ -z "$(ls -A "$pv_dir/tmp")" ]] || fail "a temporary directory is left"
    pv_setup nofallback
    : >"$pv_dir/export_fail"
    PV_VERBOSE=1 pv_run "" home
    [[ "$pv_err" == *'export denied'* ]] || fail "with no token the failed export is shown as before: $pv_err"
    ! grep -q '^clone' "$pv_dir/gcalls" || fail "git cloned with no token"
}

t_private_clone_forwards_the_token_by_name() {
    pv_setup forward
    # The token comes only from `gh auth token`: neither GH_TOKEN nor GITHUB_TOKEN is in the launcher's environment,
    # so the exec's GH_TOKEN can only be there because the code sets it for that one command.
    printf '%s\n' "$pv_tok" >"$pv_dir/gh_token"
    # Container lacks its own credentials, so the first unauthenticated clone fails and triggers the host-token fallback.
    : >"$pv_dir/clone_unauth_fail"
    pv_run "" home
    [[ "$pv_rc" == 0 ]] || fail "home exited $pv_rc: $pv_err"
    local call
    call=$(grep ' -e GH_TOKEN ' "$pv_dir/calls") || true
    [[ "$call" == 'exec -e GH_TOKEN -e GIT_CONFIG_NOSYSTEM=1 -e GIT_CONFIG_GLOBAL=/dev/null -e GIT_CONFIG_KEY_0=credential.https://github.com.helper -e GIT_CONFIG_VALUE_0= -e GIT_CONFIG_KEY_1=credential.https://github.com.helper -e GIT_CONFIG_VALUE_1=!gh auth git-credential -e GIT_CONFIG_COUNT=2 codeo-tester-9bba5c53-home git -c http.proxy= -c http.sslVerify=true -c core.hooksPath=/dev/null -c core.fsmonitor=false clone --branch main https://github.com/kbajpai/codeo.git /workspaces/codeo-home' ]] || fail "clone argv: $call"
    grep -qx "GH_TOKEN=$pv_tok" "$pv_dir/docker-env" || fail "the exec's environment lacks the token: $(<"$pv_dir/docker-env")"
    ! grep -qF "$pv_tok" "$pv_dir/calls" || fail "docker's argv carries the token"
    ! grep -qF "$pv_tok" "$pv_dir/gcalls" || fail "git's argv carries the token"
    # The docker run and docker build calls carry the token in no form: not by name, not as a secret, a build
    # argument or a label.
    local line n=0
    while IFS= read -r line; do
        n=$((n + 1))
        [[ "$line" != *"GH_TOKEN"* && "$line" != *"GITHUB_TOKEN"* ]] || fail "a docker run/build call names a token variable: $line"
        [[ "$line" != *"--secret"* && "$line" != *"--build-arg"* ]] || fail "a docker run/build call has a secret or build argument: $line"
        [[ "$line" != *"$pv_tok"* ]] || fail "a docker run/build call carries the token: $line"
        [[ "$line" != *"--label"*"token"* && "$line" != *"-l "*"token"* ]] || fail "a docker run/build call labels a token: $line"
    done < <(grep -E '^(run|build) ' "$pv_dir/calls" || true)
    [[ $n -ge 1 ]] || fail "no docker run or build call was logged: $(<"$pv_dir/calls")"
}

t_private_clone_uses_container_credentials_first() {
    pv_setup container-first
    printf '%s\n' "$pv_tok" >"$pv_dir/gh_token"
    pv_run "" home
    [[ "$pv_rc" == 0 ]] || fail "home exited $pv_rc: $pv_err"
    ! grep -q -- '-e GH_TOKEN' "$pv_dir/calls" || fail "host token was forwarded though container credentials worked: $(<"$pv_dir/calls")"
    ! grep -qx "GH_TOKEN=$pv_tok" "$pv_dir/docker-env" || fail "host token entered docker exec environment"
}

t_no_token_clone_argv_unchanged() {
    pv_setup notoken
    pv_run "" home
    [[ "$pv_rc" == 0 ]] || fail "home exited $pv_rc: $pv_err"
    [[ "$(grep ' git clone ' "$pv_dir/calls")" == 'exec codeo-tester-9bba5c53-home git clone --branch main https://github.com/kbajpai/codeo.git /workspaces/codeo-home' ]] || fail "clone argv: $(grep ' git clone ' "$pv_dir/calls")"
    ! grep -q 'GIT_CONFIG\|GH_TOKEN=[^u]' "$pv_dir/docker-env" || fail "docker's environment changed: $(<"$pv_dir/docker-env")"
    ! grep -q 'GIT_CONFIG_COUNT=2' "$pv_dir/git-env" || fail "git got a helper with no token: $(<"$pv_dir/git-env")"
}

t_no_credential_in_any_docker_argument() {
    local mode
    for mode in export fallback; do
        pv_setup "argv-$mode"
        if [[ "$mode" == fallback ]]; then : >"$pv_dir/export_fail"; fi
        pv_run "$pv_tok" home
        ! grep -qF "$pv_tok" "$pv_dir/calls" || fail "$mode: a docker argument carries the token: $(<"$pv_dir/calls")"
        ! grep -qE -- '--build-arg|--secret|GH_TOKEN=|GITHUB_TOKEN' "$pv_dir/calls" || fail "$mode: build-arg, secret or token variable in docker's argv"
        ! grep -qF "$pv_tok" "$pv_dir/gcalls" || fail "$mode: git's argv carries the token"
        ! grep -q "$pv_tok" "$pv_dir/out" "$pv_dir/err" || fail "$mode: the token is on stdout or stderr"
    done
}

sandbox_script="$repo/.sbx/codeo-sandbox.sh"

# sx_setup <name> [state]: a scratch directory sx_dir with stub sbx and git in bin/ and a clone codeo-7
# in work/. Files: sandboxes (what `sbx ls` prints), rec_rc (status of `test -s` on the record), write_rc,
# version (what `sbx version` prints), version_rc, calls, rec_stdin.
sx_setup() {
    sx_dir="$scratch/$1"
    mkdir -p "$sx_dir/bin" "$sx_dir/work/codeo-tester-9bba5c53-7/.git"
    printf 'owner=tester\nrepo=github.com/kbajpai/codeo\n' >"$sx_dir/work/.meta-codeo-tester-9bba5c53-7"
    printf '%s' "$mirror" >"$sx_dir/mirror"
    : >"$sx_dir/calls"
    if [[ "${2:-missing}" == running ]]; then echo 'codeo-tester-9bba5c53-7 claude running' >"$sx_dir/sandboxes"; else : >"$sx_dir/sandboxes"; fi
    echo 1 >"$sx_dir/rec_rc"
    echo 0 >"$sx_dir/write_rc"
    echo 'sbx version v0.54.1 3df896d5784200e8dfe6dca28ebd7102fe064169' >"$sx_dir/version"
    echo 0 >"$sx_dir/version_rc"
    echo 'docker.io/sbx/claude@sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef' >"$sx_dir/pin"
    cat >"$sx_dir/bin/sbx" <<'STUB'
#!/bin/bash
d=${0%/bin/sbx}
echo "$*" >>"$d/calls"
case "$1" in
    ls) cat "$d/sandboxes" ;;
    version) cat "$d/version"; exit "$(<"$d/version_rc")" ;;
    exec)
        case "$*" in
            *"test -s"*)
                # A saved record is judged by the real command text; otherwise rec_rc answers.
                if [[ -f "$d/home/.codeo-host" ]]; then PATH=$(<"$d/mirror") HOME="$d/home" bash -c "$5"; exit $?; fi
                exit "$(<"$d/rec_rc")" ;;
            "exec -i "*" cat > "*)
                while IFS= read -r line || [[ -n "$line" ]]; do echo "$line"; done >"$d/rec_stdin"
                rc=$(<"$d/write_rc")
                if ((rc == 0)); then mkdir -p "$d/home"; cp "$d/rec_stdin" "$d/home/.codeo-host"; echo 0 >"$d/rec_rc"; fi
                exit "$rc" ;;
            *container-name.sh*) echo codeo-7 ;;
            *"git config --get remote.origin.url") echo https://github.com/kbajpai/codeo.git ;;
        esac ;;
esac
exit 0
STUB
    cat >"$sx_dir/bin/git" <<'STUB'
#!/bin/bash
if [[ "$*" == *"branch --show-current"* ]]; then echo fix/x; fi
if [[ "$*" == *"config --get remote.origin.url"* ]]; then echo https://github.com/kbajpai/codeo.git; fi
exit 0
STUB
    printf '#!/bin/bash\n[[ "$1" != auth ]] || exit 1\necho tester\n' >"$sx_dir/bin/gh"
    chmod +x "$sx_dir/bin/sbx" "$sx_dir/bin/git" "$sx_dir/bin/gh"
    printf '%s\n' 'exit 0' >"$sx_dir/track.sh"
}

# sx_run: run `codeo-sandbox.sh issue 7 fix/x` with only the stubs and the mirror on PATH; sets sx_rc, sx_err.
sx_run() {
    sx_rc=0
    : >"$sx_dir/gitconfig"
    env -i PATH="$sx_dir/bin:$mirror" HOME="$sx_dir" GIT_CONFIG_GLOBAL="$sx_dir/gitconfig" \
        CODEO_TRACK="$sx_dir/track.sh" CODEO_HOST="${HL_HOST-$host_script}" CODEO_SBX_IMAGE="$sx_dir/pin" \
        "$bash_abs" -c 'cd "$1" && shift && exec "$@"' _ "$sx_dir/work" "$bash_abs" "$sandbox_script" issue 7 fix/x \
        >"$sx_dir/out" 2>"$sx_dir/err" || sx_rc=$?
    sx_err=$(<"$sx_dir/err")
}

# sx_record_writes: how many times the record was written.
sx_record_writes() { grep -c '^exec -i .* cat > ' "$sx_dir/calls" || true; }

t_sandbox_creation_writes_the_record() {
    sx_setup sbxcreate
    sx_run
    [[ "$sx_rc" == 0 ]] || fail "issue exited $sx_rc: $sx_err"
    [[ "$(sx_record_writes)" == 1 ]] || fail "expected one record write: $(<"$sx_dir/calls")"
    [[ "$(head -n 1 "$sx_dir/rec_stdin" 2>/dev/null || true)" == '# codeo host record'* ]] || fail 'the record does not start with the comment line'
    grep -q '^source=sandbox$' "$sx_dir/rec_stdin" || fail 'the record lacks source=sandbox'
    ! grep -q 'after_creation' "$sx_dir/rec_stdin" || fail 'a fresh creation has after_creation'
    grep -q '^container=codeo-tester-9bba5c53-7$' "$sx_dir/rec_stdin" || fail 'the record lacks container=codeo-tester-9bba5c53-7'
    grep -q '^image=docker.io/sbx/claude@sha256:0123' "$sx_dir/rec_stdin" || fail 'the record lacks the pinned image'
    local key
    for key in captured= host_name= host_user= host_os= lan_ip= wifi= 'codeo host record'; do
        ! grep -qF -- "$key" "$sx_dir/calls" || fail "an sbx argv carries $key: $(<"$sx_dir/calls")"
    done
}

t_existing_record_is_kept() {
    sx_setup sbxkept running
    echo 0 >"$sx_dir/rec_rc"
    sx_run
    [[ "$sx_rc" == 0 ]] || fail "issue exited $sx_rc: $sx_err"
    [[ "$(sx_record_writes)" == 0 ]] || fail "the record was rewritten: $(<"$sx_dir/calls")"
    [[ -z "$sx_err" ]] || fail "a run with a record printed: $sx_err"
}

t_late_record_for_an_existing_sandbox() {
    sx_setup sbxlate running
    sx_run
    [[ "$sx_rc" == 0 ]] || fail "issue exited $sx_rc: $sx_err"
    [[ "$(sx_record_writes)" == 1 ]] || fail 'expected one record write'
    grep -q '^after_creation=yes$' "$sx_dir/rec_stdin" || fail 'a late record lacks after_creation=yes'
    grep -q '^source=sandbox$' "$sx_dir/rec_stdin" || fail 'the late record lacks source=sandbox'
    grep -qx 'image=unknown: the image pin is not read for an existing sandbox' "$sx_dir/rec_stdin" || fail "the late record's image: $(grep '^image=' "$sx_dir/rec_stdin")"
}

t_engine_line_names_sbx() {
    sx_setup sbxengine
    sx_run
    grep -q '^engine=sbx v0.54.1$' "$sx_dir/rec_stdin" || fail "engine line: $(grep '^engine=' "$sx_dir/rec_stdin" || true)"
    # Only the first line of a multi-line version counts.
    sx_setup sbxengine2 running
    printf '%s\n' 'sbx version v1.2' 'build abc' >"$sx_dir/version"
    sx_run
    grep -q '^engine=sbx v1.2$' "$sx_dir/rec_stdin" || fail "multi-line engine: $(grep '^engine=' "$sx_dir/rec_stdin" || true)"
    # Real macOS output: a blank first line, then indented text.
    sx_setup sbxengine6 running
    printf '\n  sbx version v0.54.1 3df896d5784200e8dfe6dca28ebd7102fe064169\n' >"$sx_dir/version"
    sx_run
    grep -q '^engine=sbx v0.54.1$' "$sx_dir/rec_stdin" || fail "blank-first-line version: $(grep '^engine=' "$sx_dir/rec_stdin" || true)"
    # A whitespace-only first line is skipped too.
    sx_setup sbxengine7 running
    printf '  \t \n0.9.1\nbuild abc\n' >"$sx_dir/version"
    sx_run
    grep -q '^engine=sbx 0.9.1$' "$sx_dir/rec_stdin" || fail "blank-spaces first line: $(grep '^engine=' "$sx_dir/rec_stdin" || true)"
    # A bare version number is kept as is.
    sx_setup sbxengine5 running
    echo 0.9.1 >"$sx_dir/version"
    sx_run
    grep -q '^engine=sbx 0.9.1$' "$sx_dir/rec_stdin" || fail "bare version: $(grep '^engine=' "$sx_dir/rec_stdin" || true)"
    # Glob characters in the version text stay literal: the work directory holds files.
    sx_setup sbxglob1 running
    : >"$sx_dir/work/afile"; : >"$sx_dir/work/bfile"
    echo 'sbx version v0.54.1 *' >"$sx_dir/version"
    sx_run
    grep -qxF 'engine=sbx v0.54.1' "$sx_dir/rec_stdin" || fail "glob after version: $(grep '^engine=' "$sx_dir/rec_stdin" || true)"
    sx_setup sbxglob2 running
    : >"$sx_dir/work/afile"; : >"$sx_dir/work/bfile"
    echo 'sbx version *' >"$sx_dir/version"
    sx_run
    grep -qxF 'engine=sbx *' "$sx_dir/rec_stdin" || fail "bare glob version: $(grep '^engine=' "$sx_dir/rec_stdin" || true)"
    # A failing or silent `sbx version` leaves just sbx.
    sx_setup sbxengine3 running
    echo 1 >"$sx_dir/version_rc"
    sx_run
    grep -q '^engine=sbx$' "$sx_dir/rec_stdin" || fail "failed version: $(grep '^engine=' "$sx_dir/rec_stdin" || true)"
    sx_setup sbxengine4 running
    : >"$sx_dir/version"
    sx_run
    grep -q '^engine=sbx$' "$sx_dir/rec_stdin" || fail "silent version: $(grep '^engine=' "$sx_dir/rec_stdin" || true)"
}

t_missing_script_notes_once() {
    sx_setup sbxnohost
    HL_HOST="$sx_dir/nope.sh" sx_run
    [[ "$sx_rc" == 0 ]] || fail "issue exited $sx_rc: $sx_err"
    [[ "$(sx_record_writes)" == 0 ]] || fail 'a record was written without codeo-host.sh'
    [[ "$(grep -c 'codeo-sandbox: note: codeo-host.sh is not beside this script' "$sx_dir/err")" == 1 ]] || fail "expected one note: $sx_err"
    grep -q 'devcontainer-start.sh' "$sx_dir/calls" || fail 'the start script did not run'
}

t_sandbox_capture_or_write_failure_never_fails_the_launch() {
    sx_setup sbxcapfail
    printf '%s\n' 'exit 3' >"$sx_dir/host.sh"
    HL_HOST="$sx_dir/host.sh" sx_run
    [[ "$sx_rc" == 0 ]] || fail "issue exited $sx_rc: $sx_err"
    [[ "$(grep -c 'codeo-sandbox: note:' "$sx_dir/err")" == 1 ]] || fail "expected one note: $sx_err"
    [[ "$(sx_record_writes)" == 0 ]] || fail 'a record was written after a failed capture'
    grep -q 'devcontainer-start.sh' "$sx_dir/calls" || fail 'the start script did not run'
    sx_setup sbxwritefail
    echo 1 >"$sx_dir/write_rc"
    sx_run
    [[ "$sx_rc" == 0 ]] || fail "issue with a failing write exited $sx_rc: $sx_err"
    [[ "$(grep -c 'codeo-sandbox: note:' "$sx_dir/err")" == 1 ]] || fail "expected one note for the write: $sx_err"
    [[ ! -e "$sx_dir/home/.codeo-host" ]] || fail 'a failed write saved a record'
    grep -q 'devcontainer-start.sh' "$sx_dir/calls" || fail 'the start script did not run after a failed write'
}

# hl_plant / sx_plant <lines...>: a saved record already in the stub environment (a placeholder or a real one).
hl_plant() { mkdir -p "$hl_dir/home"; printf '%s\n' "$@" >"$hl_dir/home/.codeo-host"; }
sx_plant() { mkdir -p "$sx_dir/home"; printf '%s\n' "$@" >"$sx_dir/home/.codeo-host"; }

t_placeholder_is_replaced_by_a_late_record() {
    hl_setup placeholder running
    hl_plant '# codeo host record' 'source=dev-container'
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    [[ "$(hl_record_writes)" == 1 ]] || fail "expected one record write: $(<"$hl_dir/calls")"
    grep -qx 'source=host-command' "$hl_dir/rec_stdin" || fail 'the written record lacks source=host-command'
    grep -qx 'after_creation=yes' "$hl_dir/rec_stdin" || fail 'the written record lacks after_creation=yes'
}

t_real_record_is_still_kept() {
    hl_setup realkept running
    hl_plant '# codeo host record' 'source=host-command'
    hl_run home
    [[ "$hl_rc" == 0 ]] || fail "home exited $hl_rc: $hl_err"
    [[ "$(hl_record_writes)" == 0 ]] || fail "a real record was rewritten: $(<"$hl_dir/calls")"
}

t_sandbox_placeholder_is_replaced() {
    sx_setup sbxplaceholder running
    sx_plant '# codeo host record' 'source=dev-container'
    sx_run
    [[ "$sx_rc" == 0 ]] || fail "issue exited $sx_rc: $sx_err"
    [[ "$(sx_record_writes)" == 1 ]] || fail "expected one record write: $(<"$sx_dir/calls")"
    grep -qx 'source=sandbox' "$sx_dir/rec_stdin" || fail 'the written record lacks source=sandbox'
    grep -qx 'after_creation=yes' "$sx_dir/rec_stdin" || fail 'the written record lacks after_creation=yes'
}

t_late_sandbox_image_is_an_honest_unknown() {
    sx_setup sbxhonest running
    sx_run
    grep -qx 'image=unknown: the image pin is not read for an existing sandbox' "$sx_dir/rec_stdin" || fail "image: $(grep '^image=' "$sx_dir/rec_stdin" || true)"
}

t_new_sandbox_image_is_the_pin() {
    sx_setup sbxpin
    sx_run
    grep -qx 'image=docker.io/sbx/claude@sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef' "$sx_dir/rec_stdin" || fail "image: $(grep '^image=' "$sx_dir/rec_stdin" || true)"
}

# hl_run_call <name>: the logged docker run call for that container.
hl_run_call() { grep "^run .* --name $1 " "$hl_dir/calls" || true; }

t_home_run_mounts_serve_volume_read_only() {
    hl_setup serve
    hl_run home
    local call
    call=$(hl_run_call codeo-tester-9bba5c53-home)
    [[ "$call" == *' -v codeo-serve-tester-9bba5c53:/home/dev/.config/codeo-serve:ro '* ]] || fail "no read-only serve volume: $call"
    [[ "$call" == *' --add-host=host.docker.internal:host-gateway '* ]] || fail "no host entry: $call"
}

t_home_run_mounts_the_volume_of_a_non_default_home() {
    hl_setup serve_a
    CODEO_HOME="$scratch/a" hl_run home
    local call want
    want=$(printf '%s' "$scratch/a" | sha256sum | cut -c1-8)
    call=$(hl_run_call codeo-tester-9bba5c53-home)
    [[ "$call" == *" -v codeo-serve-tester-9bba5c53-$want:/home/dev/.config/codeo-serve:ro "* ]] || fail "no suffixed volume: $call"
    hl_setup serve_plain
    hl_run home
    call=$(hl_run_call codeo-tester-9bba5c53-home)
    [[ "$call" == *' -v codeo-serve-tester-9bba5c53:/home/dev/.config/codeo-serve:ro '* ]] || fail "no plain volume: $call"
}

t_issue_run_has_neither() {
    hl_setup issue
    hl_run issue 7 feat/x
    local call
    call=$(hl_run_call codeo-tester-9bba5c53-7)
    [[ -n "$call" ]] || fail "no run call for codeo-tester-9bba5c53-7: $(<"$hl_dir/calls")"
    [[ "$call" != *codeo-serve* ]] || fail "issue run holds the serve volume: $call"
    [[ "$call" != *host.docker.internal* ]] || fail "issue run holds the host entry: $call"
}

t_home_run_has_no_socket() {
    hl_setup nosock
    hl_run home
    local call bad
    call=$(hl_run_call codeo-tester-9bba5c53-home)
    [[ -n "$call" ]] || fail 'no run call for codeo-tester-9bba5c53-home'
    for bad in docker.sock --privileged --pid=host; do
        [[ "$call" != *"$bad"* ]] || fail "home run holds $bad: $call"
    done
}

t_dockerfile_installs_openssh_client() {
    grep -qE '^[[:space:]]+[a-z0-9. -]*[[:space:]]openssh-client([[:space:]]|\\|$)' "$repo/.devcontainer/Dockerfile" \
        || fail 'the Dockerfile does not install openssh-client'
}

t_serve_live_documents_pool_and_platform() {
    local live="$repo/tests/serve-live.sh" out rc err
    bash -n "$live" || fail 'bash -n tests/serve-live.sh fails'
    out=$(bash "$live" --help 2>&1) && rc=0 || rc=$?
    [[ "$rc" -eq 0 ]] || fail "serve-live.sh --help exited $rc"
    local word
    for word in --pool --issue --branch platform; do
        grep -q -- "$word" <<<"$out" || fail "serve-live.sh --help does not mention $word"
    done
    err="$scratch/live.err"
    out=$(bash "$live" --no-such-flag 2>"$err") && rc=0 || rc=$?
    [[ "$rc" -eq 2 ]] || fail "an unknown flag exited $rc, expected 2"
    [[ -z "$out" ]] || fail "an unknown flag printed on stdout (a live action ran?): $out"
    grep -q '^usage:' "$err" || fail 'an unknown flag printed no usage line'
    local spec
    for spec in 'a b=u@h' 'a=u@h;id' '-a=u@h' 'a=-u@h' 'a=u@-h' 'a=u@' 'a==u@h' '=u@h' 'a=@h' 'a=u@h:0' 'a=u@h:65536' 'a=u@h:' 'A=u@h' 'a=u@h x' 'a=1u@h'; do
        out=$(bash "$live" --pool "$spec" 2>"$err") && rc=0 || rc=$?
        [[ "$rc" -eq 2 ]] || fail "--pool '$spec' exited $rc, expected 2"
        [[ -z "$out" ]] || fail "--pool '$spec' printed on stdout: $out"
        grep -q '^usage:' "$err" || fail "--pool '$spec' printed no usage line"
    done
}

# sl_run <STUB_LOGIN> <CODEO_SSHD_KEY> [<mirror-dir> [VAR=value ...]]: run tests/serve-live.sh under stubs (hl_setup's hl_dir); sets sl_out, sl_rc.
# codeo is a stub that exits 1 and prints nothing, so the platform line comes from uname.
sl_run() {
    local login_arg=$1 key_arg=$2 mdir=${3:-$mirror}
    shift 3 2>/dev/null || shift $#
    printf '#!/bin/bash\nexit 1\n' >"$hl_dir/bin/codeo"
    chmod +x "$hl_dir/bin/codeo"
    sl_out=$(env -i PATH="$hl_dir/bin:$mdir" HOME="$hl_dir" CODEO_BIN="$hl_dir/bin/codeo" STUB_LOGIN="$login_arg" CODEO_SSHD_KEY="$key_arg" "$@" \
        "$bash_abs" "$repo/tests/serve-live.sh" 2>&1) && sl_rc=0 || sl_rc=$?
}

# sl_expect_one_fail <regex>: the run failed once, with that FAIL line first and alone, before any check.
sl_expect_one_fail() {
    [[ $sl_rc == 1 ]] || fail "exit $sl_rc, expected 1: $sl_out"
    [[ "$(grep -c '^FAIL ' <<<"$sl_out")" == 1 ]] || fail "not exactly one FAIL line: $sl_out"
    grep -q "$1" <<<"$sl_out" || fail "no line matching $1: $sl_out"
    if grep -q '^ok preconditions' <<<"$sl_out"; then fail "printed ok preconditions: $sl_out"; fi
    if grep -q 'serve install' <<<"$sl_out"; then fail "ran serve install: $sl_out"; fi
    [[ "$(head -n 1 <<<"$sl_out")" == platform:* ]] || fail "first line is not platform: $sl_out"
    [[ "$(tail -n 1 <<<"$sl_out")" == 'summary: 0 ok, 1 FAIL'* ]] || fail "last line is not the summary: $sl_out"
}

t_serve_live_fails_once_without_a_gh_login() {
    hl_setup serve_live_nologin
    : >"$hl_dir/hostkey"
    sl_run '' "$hl_dir/hostkey"
    sl_expect_one_fail '^FAIL precondition: gh has no usable login'
    grep -q 'gh auth login' <<<"$sl_out" || fail "the FAIL does not name gh auth login: $sl_out"
}

t_serve_live_fails_once_without_gh() {
    local saved=("${system_hidden[@]}") nogh="$scratch/system-nogh"
    hl_setup serve_live_nogh
    : >"$hl_dir/hostkey"
    rm "$hl_dir/bin/gh"
    system_hidden+=(gh)
    system_mirror "$nogh"
    system_hidden=("${saved[@]}")
    sl_run tester "$hl_dir/hostkey" "$nogh"
    sl_expect_one_fail '^FAIL precondition: gh is not installed'
}

t_serve_live_fails_once_without_sshd() {
    hl_setup serve_live_nosshd
    sl_run tester "$hl_dir/no-such-key"
    sl_expect_one_fail '^FAIL precondition: the host key .*no-such-key is not readable'
    grep -q 'install sshd' <<<"$sl_out" || fail "the FAIL does not name the fix: $sl_out"
}

t_serve_live_reports_gh_first() {
    hl_setup serve_live_ghfirst
    sl_run '' "$hl_dir/no-such-key"
    sl_expect_one_fail '^FAIL precondition: gh has no usable login'
}

t_serve_live_owner_is_the_gh_login() {
    hl_setup serve_live_owner
    : >"$hl_dir/hostkey"
    printf '#!/bin/bash\n[[ "$1 $2" == "image inspect" ]] && exit 1\nexit 0\n' >"$hl_dir/bin/docker"
    printf '#!/bin/bash\necho unixuser\n' >"$hl_dir/bin/id"
    chmod +x "$hl_dir/bin/docker" "$hl_dir/bin/id"
    sl_run Octo-Cat "$hl_dir/hostkey" "$mirror" CODEO_OWNER=someone-else
    sl_expect_one_fail 'codeo-dev:codeo-octo-cat-3f933810-home'
    if grep -q 'unixuser' <<<"$sl_out"; then fail "the FAIL names the Unix user: $sl_out"; fi
    if grep -q 'someone-else' <<<"$sl_out"; then fail "the FAIL names CODEO_OWNER: $sl_out"; fi
}

t_serve_live_header_names_gh_and_sshd() {
    local out
    out=$(bash "$repo/tests/serve-live.sh" --help 2>&1) || fail 'serve-live.sh --help failed'
    grep -qF 'gh signed in' <<<"$out" || fail 'the header does not say gh signed in'
    grep -qF 'host key' <<<"$out" || fail 'the header does not name the host key'
    if grep -qF 'CODEO_OWNER' <<<"$out"; then fail 'the header still names CODEO_OWNER'; fi
    local ex
    ex=$(grep -A2 '^Exit status:' <<<"$out")
    grep -qF 'gh login' <<<"$ex" || fail 'the Exit status line does not name the gh login'
    grep -qF 'sshd' <<<"$ex" || fail 'the Exit status line does not name sshd'
    if [[ -f "$repo/changelog.d/335.md" ]]; then
        grep -qF '#335' "$repo/changelog.d/335.md" || fail 'changelog.d/335.md does not cite #335'
    else
        grep -qF '(#335)' "$repo/CHANGELOG.md" 2>/dev/null || fail 'neither changelog.d/335.md nor CHANGELOG.md cites (#335)'
    fi
}

t_serve_live_header_names_both_setups() {
    local out
    out=$(bash "$repo/tests/serve-live.sh" --help 2>&1) || fail 'serve-live.sh --help failed'
    grep -qF 'local: serve: ok' <<<"$out" || fail 'the header does not name local: serve: ok'
    grep -qF 'home-launch: refused: #<N> is already on' <<<"$out" || fail 'the header does not name the pool refusal'
    grep -qF 'serve-live-answers.sh' "$repo/tests/serve-live.sh" || fail 'serve-live.sh does not source serve-live-answers.sh'
    if grep -qF "grep -q '^serve: ok'" "$repo/tests/serve-live.sh"; then fail 'serve-live.sh still holds the single-wording ping check'; fi
}

t_serve_live_ping_setup() {
    local f="$repo/tests/fixtures/serve-live-answers.sh" got
    [[ -f "$f" ]] || { fail 'tests/fixtures/serve-live-answers.sh is missing'; return; }
    got=$(source "$f" && ping_setup 0 'serve: ok') || fail 'bare serve: ok was refused'
    [[ "$got" == single ]] || fail "bare serve: ok gave '$got', not single"
    got=$(source "$f" && ping_setup 0 'local: serve: ok') || fail 'local: serve: ok was refused'
    [[ "$got" == pool ]] || fail "local: serve: ok gave '$got', not pool"
    got=$(source "$f" && ping_setup 0 $'mac2: serve: ok\nlocal: serve: ok') || fail 'local: serve: ok among other host lines was refused'
    [[ "$got" == pool ]] || fail "local: serve: ok among other lines gave '$got', not pool"
    local rc out
    for case_ in '1|serve: ok' '0|local: did not answer' '0|'; do
        out=$(source "$f" && ping_setup "${case_%%|*}" "${case_#*|}") && rc=0 || rc=$?
        [[ "$rc" -eq 1 ]] || fail "ping_setup '$case_' returned $rc, not 1"
        [[ -z "$out" ]] || fail "ping_setup '$case_' printed '$out'"
    done
}

t_serve_live_second_start_is_judged_by_setup() {
    local f="$repo/tests/fixtures/serve-live-answers.sh" c setup rc out want
    [[ -f "$f" ]] || { fail 'tests/fixtures/serve-live-answers.sh is missing'; return; }
    local failed='serve: failed: codeo-tester-5 already exists (running)'
    local refused='home-launch: refused: #5 is already on local (codeo-tester-5 running)'
    local stopped='home-launch: refused: #5 is already on mac2 (codeo-tester-5 stopped)'
    local other='home-launch: refused: #6 is already on local (codeo-tester-6 running)'
    local cases_=(
        "0|single|1|$failed"
        "0|pool|1|$refused"
        "0|pool|1|$stopped"
        "1|pool|1|$failed"
        "1|single|1|$refused"
        "1|pool|1|$other"
        "1|single|0|$failed"
        "1|pool|0|$refused"
        "1|single|2|$failed"
        "1|pool|2|$refused"
        "1|bogus|1|$failed"
    )
    for c in "${cases_[@]}"; do
        want=${c%%|*}
        c=${c#*|}
        setup=${c%%|*}
        c=${c#*|}
        rc=${c%%|*}
        out=${c#*|}
        (source "$f" && second_start_ok "$setup" "$rc" "$out" 5 codeo-tester-5) && c=0 || c=$?
        [[ "$c" -eq "$want" ]] || fail "second_start_ok $setup rc=$rc '$out' returned $c, wanted $want"
    done
}

t_readme_documents_the_pool() {
    local readme="$repo/.devcontainer/README.md" sec word f setup_list
    for word in 'A pool of hosts' 'pool.conf' 'codeo serve add' 'skipped' 'is already on' 'Remote Login' 'not verified' 'command -v codeo' 'hosts tried in turn'; do
        grep -qF -- "$word" "$readme" || fail "the README lacks: $word"
    done
    if grep -qF 'This is **Linux only**' "$readme"; then fail 'the README still says Linux only'; fi
    if grep -qF 'the seven files' "$readme" "$repo/docs/updating.md"; then fail 'a page still says the seven files'; fi
    grep -qF 'CODEO_POOL_TIMEOUT' "$readme" || fail 'the README does not name CODEO_POOL_TIMEOUT'
    setup_list=$(awk '/^\*\*Setup\*\*/{on=1;next} /^\*\*Per platform/{on=0} on' "$readme")
    [[ "$setup_list" == *'--insecure-storage'* ]] || fail 'the numbered setup list does not name --insecure-storage'
    if grep -qF 'Several holders always stop' "$readme"; then fail 'the README still says several holders always stop'; fi
    if grep -qF 'codeo-dev:codeo-<owner>-home` when only that exists' "$readme"; then fail 'the README still names the owner image as the legacy one'; fi
    sec=$(awk '/^## A pool of hosts/{on=1;next} /^## /{on=0} on' "$readme")
    [[ "$(grep -c '^```mermaid' <<<"$sec")" -ge 2 ]] || fail 'the pool section holds fewer than two mermaid blocks'
    if [[ -f "$repo/changelog.d/268.md" ]]; then
        grep -qF '#268' "$repo/changelog.d/268.md" || fail 'changelog.d/268.md does not name #268'
    else
        grep -qF '#268' "$repo/CHANGELOG.md" 2>/dev/null || fail 'neither changelog.d/268.md nor CHANGELOG.md names #268'
    fi
    for f in first-workflow troubleshooting updating; do
        grep -qE 'codeo-pool\.sh|pool' "$repo/docs/$f.md" || fail "docs/$f.md does not mention the pool"
    done
}

t_readme_gives_one_answer_per_setup() {
    local readme="$repo/.devcontainer/README.md" para bullet
    para=$(grep -F 'already exists' "$readme" | grep -F 'codeo-container.sh' | grep -F 'stops with')
    [[ -n "$para" ]] || fail 'the What is refused paragraph holding already exists is missing'
    [[ "$para" == *'without a pool'* ]] || fail 'the What is refused paragraph does not name the setup without a pool'
    [[ "$para" == *'home-launch: refused: #<N> is already on'* ]] || fail 'the What is refused paragraph does not give the pool refusal'
    bullet=$(grep -F 'is already on <name>' "$readme" | grep -F 'Nothing is started')
    [[ -n "$bullet" ]] || fail 'the Rotation bullet holding is already on <name> is missing'
    [[ "$bullet" == *'without a pool'* ]] || fail 'the Rotation bullet does not name the setup without a pool'
    [[ "$bullet" == *'serve: failed:'* ]] || fail 'the Rotation bullet does not give serve: failed:'
    if [[ -f "$repo/changelog.d/334.md" ]]; then
        grep -qF '#334' "$repo/changelog.d/334.md" || fail 'changelog.d/334.md does not cite #334'
    else
        grep -qF '(#334)' "$repo/CHANGELOG.md" 2>/dev/null || fail 'neither changelog.d/334.md nor CHANGELOG.md cites (#334)'
    fi
}

t_standalone_tty_home_and_issue_show_build_spinner_and_erase() {
    command -v script >/dev/null 2>&1 || return 0
    local sub
    for sub in home issue; do
        pv_setup "tty-spin-$sub"
        echo 1.3 >"$pv_dir/build_delay"
        : >"$pv_dir/build_noise"
        : >"$pv_dir/gitconfig"
        make_pty_run "$pv_dir/pty_run" "$bash_abs"
        local args_str="home"
        [[ "$sub" == home ]] || args_str="issue 42 feat/42-demo --yes"
        cat >"$pv_dir/run.sh" <<RUN
#!/bin/bash
exec env -i CODEO_REPO_URL=https://github.com/kbajpai/codeo.git TMPDIR="$pv_dir/tmp" \\
    PATH="$pv_dir/bin:$mirror" HOME="$pv_dir" GIT_CONFIG_GLOBAL="$pv_dir/gitconfig" \\
    CODEO_TRACK="$pv_dir/track.sh" CODEO_HOST="$host_script" "$bash_abs" "$container_script" $args_str
RUN
        chmod +x "$pv_dir/run.sh"
        "$pv_dir/pty_run" "$pv_dir/tty" "$bash_abs $pv_dir/run.sh" </dev/null >/dev/null 2>&1 || fail "$sub pty run failed"
        grep -qE 'building image\.\.\. \([0-9]+s\)' "$pv_dir/tty" || fail "$sub tty transcript lacked build spinner: $(cat -v "$pv_dir/tty")"
        grep -q $'\033\[K' "$pv_dir/tty" || fail "$sub tty transcript did not erase spinner line: $(cat -v "$pv_dir/tty")"
        ! grep -qF '#6 CACHED' "$pv_dir/tty" || fail "$sub quiet tty leaked raw docker noise: $(cat -v "$pv_dir/tty")"
    done
}

t_standalone_non_tty_emits_no_ansi_or_cr() {
    local sub
    for sub in home issue; do
        pv_setup "nontty-spin-$sub"
        echo 1.1 >"$pv_dir/build_delay"
        : >"$pv_dir/build_noise"
        if [[ "$sub" == home ]]; then
            pv_run "" home
        else
            pv_run "" issue 42 feat/42-demo --yes
        fi
        [[ "$pv_rc" == 0 ]] || fail "$sub non-tty exited $pv_rc: $pv_err"
        ! grep -q $'\033' "$pv_dir/err" || fail "$sub non-tty stderr contained ANSI escape: $(cat -v "$pv_dir/err")"
        ! grep -q $'\r' "$pv_dir/err" || fail "$sub non-tty stderr contained CR: $(cat -v "$pv_dir/err")"
        ! grep -qF 'building image...' "$pv_dir/err" || fail "$sub non-tty stderr printed spinner: $pv_err"
    done
}

t_standalone_tty_progress_off_and_no_color() {
    command -v script >/dev/null 2>&1 || return 0
    pv_setup tty-progoff
    echo 1.1 >"$pv_dir/build_delay"
    : >"$pv_dir/gitconfig"
    make_pty_run "$pv_dir/pty_run" "$bash_abs"
    cat >"$pv_dir/run.sh" <<RUN
#!/bin/bash
exec env -i CODEO_PROGRESS=0 CODEO_REPO_URL=https://github.com/kbajpai/codeo.git TMPDIR="$pv_dir/tmp" \\
    PATH="$pv_dir/bin:$mirror" HOME="$pv_dir" GIT_CONFIG_GLOBAL="$pv_dir/gitconfig" \\
    CODEO_TRACK="$pv_dir/track.sh" CODEO_HOST="$host_script" "$bash_abs" "$container_script" home
RUN
    chmod +x "$pv_dir/run.sh"
    "$pv_dir/pty_run" "$pv_dir/tty" "$bash_abs $pv_dir/run.sh" </dev/null >/dev/null 2>&1 || fail "CODEO_PROGRESS=0 pty run failed"
    ! grep -qF 'building image...' "$pv_dir/tty" || fail "CODEO_PROGRESS=0 drew spinner: $(cat -v "$pv_dir/tty")"
    ! grep -q $'\033' "$pv_dir/tty" || fail "CODEO_PROGRESS=0 emitted ANSI escape: $(cat -v "$pv_dir/tty")"

    pv_setup tty-nocolor
    echo 1.3 >"$pv_dir/build_delay"
    : >"$pv_dir/gitconfig"
    make_pty_run "$pv_dir/pty_run" "$bash_abs"
    cat >"$pv_dir/run.sh" <<RUN
#!/bin/bash
exec env -i NO_COLOR=1 CODEO_REPO_URL=https://github.com/kbajpai/codeo.git TMPDIR="$pv_dir/tmp" \\
    PATH="$pv_dir/bin:$mirror" HOME="$pv_dir" GIT_CONFIG_GLOBAL="$pv_dir/gitconfig" \\
    CODEO_TRACK="$pv_dir/track.sh" CODEO_HOST="$host_script" "$bash_abs" "$container_script" home
RUN
    chmod +x "$pv_dir/run.sh"
    "$pv_dir/pty_run" "$pv_dir/tty" "$bash_abs $pv_dir/run.sh" </dev/null >/dev/null 2>&1 || fail "NO_COLOR pty run failed"
    grep -qE 'building image\.\.\.[[:space:]]+\([0-9]+s\)' "$pv_dir/tty" || fail "NO_COLOR tty transcript lacked build spinner: $(cat -v "$pv_dir/tty")"
    ! grep -q $'\033' "$pv_dir/tty" || fail "NO_COLOR tty emitted ANSI escape: $(cat -v "$pv_dir/tty")"
}

t_standalone_tty_verbose_streams_without_spinner() {
    command -v script >/dev/null 2>&1 || return 0
    pv_setup tty-verbose
    echo 1.1 >"$pv_dir/build_delay"
    : >"$pv_dir/build_noise"
    : >"$pv_dir/gitconfig"
    make_pty_run "$pv_dir/pty_run" "$bash_abs"
    cat >"$pv_dir/run.sh" <<RUN
#!/bin/bash
exec env -i CODEO_VERBOSE=1 CODEO_REPO_URL=https://github.com/kbajpai/codeo.git TMPDIR="$pv_dir/tmp" \\
    PATH="$pv_dir/bin:$mirror" HOME="$pv_dir" GIT_CONFIG_GLOBAL="$pv_dir/gitconfig" \\
    CODEO_TRACK="$pv_dir/track.sh" CODEO_HOST="$host_script" "$bash_abs" "$container_script" home
RUN
    chmod +x "$pv_dir/run.sh"
    "$pv_dir/pty_run" "$pv_dir/tty" "$bash_abs $pv_dir/run.sh" </dev/null >/dev/null 2>&1 || fail "verbose pty run failed"
    grep -qF '#6 CACHED' "$pv_dir/tty" || fail "verbose tty did not stream build output: $(cat -v "$pv_dir/tty")"
    ! grep -qF 'building image...' "$pv_dir/tty" || fail "verbose tty drew spinner: $(cat -v "$pv_dir/tty")"
}

cases=(
    t_home_creation_writes_the_record_once
    t_second_run_does_not_rewrite
    t_running_container_without_record_gets_a_late_one
    t_late_container_image_is_read_not_assumed
    t_late_container_image_unreadable_is_unknown
    t_creation_record_never_inspects_the_image
    t_rebuilt_container_gets_a_normal_record
    t_shell_on_a_stopped_container_starts_it_then_records
    t_missing_codeo_host_prints_one_note_and_still_creates
    t_capture_failure_never_fails_the_launch
    t_the_record_is_passed_through_stdin_not_on_the_command_line
    t_private_remote_ref_uses_the_helper
    t_private_build_falls_back_to_a_host_clone
    t_private_build_hides_the_failed_export
    t_private_build_shows_the_held_stderr_of_a_good_export
    t_quiet_success_shows_only_actionable_lines
    t_quiet_success_shows_warning_lines
    t_quiet_success_hides_buildkit_warning_lines
    t_quiet_success_shows_plugins_failure_lines_only
    t_quiet_failure_prints_a_short_log_whole_and_removes_it
    t_quiet_failure_keeps_a_long_log_and_names_it
    t_quiet_failure_ends_with_the_reason
    t_quiet_failed_rm_names_the_step
    t_quiet_failed_volume_create_names_the_step
    t_quiet_failed_chown_names_the_step
    t_docker_step_keeps_a_success_warning
    t_quiet_log_never_holds_a_credential
    t_verbose_streams_everything_live
    t_quiet_interrupt_keeps_a_long_log
    t_standalone_stdout_is_untouched
    t_standalone_tty_home_and_issue_show_build_spinner_and_erase
    t_standalone_non_tty_emits_no_ansi_or_cr
    t_standalone_tty_progress_off_and_no_color
    t_standalone_tty_verbose_streams_without_spinner
    t_public_build_keeps_the_remote_context
    t_private_clone_forwards_the_token_by_name
    t_private_clone_uses_container_credentials_first
    t_no_token_clone_argv_unchanged
    t_no_credential_in_any_docker_argument
    t_sandbox_creation_writes_the_record
    t_existing_record_is_kept
    t_late_record_for_an_existing_sandbox
    t_engine_line_names_sbx
    t_missing_script_notes_once
    t_sandbox_capture_or_write_failure_never_fails_the_launch
    t_placeholder_is_replaced_by_a_late_record
    t_real_record_is_still_kept
    t_sandbox_placeholder_is_replaced
    t_late_sandbox_image_is_an_honest_unknown
    t_new_sandbox_image_is_the_pin
    t_home_run_mounts_serve_volume_read_only
    t_home_run_mounts_the_volume_of_a_non_default_home
    t_issue_run_has_neither
    t_home_run_has_no_socket
    t_dockerfile_installs_openssh_client
    t_serve_live_documents_pool_and_platform
    t_serve_live_fails_once_without_a_gh_login
    t_serve_live_fails_once_without_gh
    t_serve_live_fails_once_without_sshd
    t_serve_live_reports_gh_first
    t_serve_live_owner_is_the_gh_login
    t_serve_live_header_names_gh_and_sshd
    t_serve_live_ping_setup
    t_serve_live_second_start_is_judged_by_setup
    t_serve_live_header_names_both_setups
    t_readme_documents_the_pool
    t_readme_gives_one_answer_per_setup
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
