#!/usr/bin/env bash
# Guards the request grammar of the host service, .devcontainer/codeo-serve.sh: `request` reads
# SSH_ORIGINAL_COMMAND and accepts only `start <N> <branch>`, `status <N>` and `ping`; everything else
# is refused with one `serve: refused: <reason>` line on stderr and status 2, and runs no docker or git.
# Each case is a function named in the final cases=( ... ) array; add a case by writing a function and
# listing it. The script runs with PATH holding stub docker and git that log every call to calls.
#
#   bash tests/serve.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
serve="$repo/.devcontainer/codeo-serve.sh"
bash_abs=$(command -v bash)
# The containers belong to this owner: their names, the serve volume and the home image carry it.
export STUB_LOGIN=tester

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

mkdir -p "$scratch/bin" "$scratch/home" "$scratch/ctl"
# gh answers `api user -q .login` from STUB_LOGIN (the caller's GitHub login).
printf '#!/bin/bash\n[[ -n "${STUB_LOGIN:-}" ]] || exit 1\necho "$STUB_LOGIN"\n' >"$scratch/bin/gh"
chmod +x "$scratch/bin/gh"
# The kernel version the platform check reads (a seam): a plain Linux one unless a case writes "microsoft" in it.
echo "Linux version 6.1.0 (gcc)" >"$scratch/proc_version"
export CODEO_PROC_VERSION="$scratch/proc_version"
calls="$scratch/calls"
# vsuf: the volume suffix of the scratch serve home inst uses (not the default home): -<first 8 hex of its SHA-256>.
vsuf=-$(sha256_text "$scratch/ihome" | cut -c1-8)
export SERVE_CALLS="$calls" SERVE_CTL="$scratch/ctl"
serve_home="$scratch/home"
# The stubs log every call and take their behaviour from files in $SERVE_CTL: state (what docker inspect
# prints; absent means no such container), lock (present means the lock file exists), lsremote_rc and
# catfile_rc (exit codes of git ls-remote and git cat-file), container_rc and container_out (the stub
# container script's exit code and output).
cat >"$scratch/bin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$SERVE_CALLS"
echo "docker_env HOST=${DOCKER_HOST-unset} CONFIG=${DOCKER_CONFIG-unset} PATH=${PATH%%:*}" >>"$SERVE_CALLS"
echo "docker_env2 CONTEXT=${DOCKER_CONTEXT-unset} TLS=${DOCKER_TLS_VERIFY-unset} CERT=${DOCKER_CERT_PATH-unset}" >>"$SERVE_CALLS"
case "$1" in
    context)
        case "$2" in
            show) cat "$SERVE_CTL/context" 2>/dev/null || echo default ;;
            inspect) cat "$SERVE_CTL/context_host" 2>/dev/null || echo "unix:///run/user/1000/docker.sock" ;;
        esac
        ;;
    info)
        if [[ -f "$SERVE_CTL/docker_info_rc" ]]; then
            cat "$SERVE_CTL/docker_info_err" >&2 2>/dev/null || true
            exit "$(cat "$SERVE_CTL/docker_info_rc")"
        fi
        cat "$SERVE_CTL/os" 2>/dev/null || echo "Ubuntu 24.04"
        ;;
    buildx) exit "$(cat "$SERVE_CTL/buildx_rc" 2>/dev/null || echo 0)" ;;
    inspect)
        # An owner label read: the content of $SERVE_CTL/label (none: an empty label). $SERVE_CTL/only names the one
        # container that exists; without it the state answers for whatever name is asked.
        if [[ "$*" == *Labels* ]]; then cat "$SERVE_CTL/label" 2>/dev/null || true; exit 0; fi
        if [[ -f "$SERVE_CTL/only" && "${*: -1}" != "$(cat "$SERVE_CTL/only")" && ! -f "$SERVE_CTL/docker_down" ]]; then
            echo "Error: No such object: ${*: -1}" >&2
            exit 1
        fi
        if [[ -f "$SERVE_CTL/docker_down" ]]; then
            echo "Cannot connect to the Docker daemon at unix:///var/run/docker.sock. Is the docker daemon running?" >&2
            exit 1
        fi
        if [[ ! -f "$SERVE_CTL/state" ]]; then
            if [[ -f "$SERVE_CTL/volume_only" && "$*" != *"--type container"* ]]; then
                # The name is a leftover volume: docker inspects it and the container template fails on it.
                echo 'template parsing error: template: :1:8: executing "" at <.State.Running>: map has no entry for key "State"' >&2
                exit 1
            fi
            if [[ -f "$SERVE_CTL/lowercase" ]]; then echo "error: no such container: ${*: -1}" >&2; exit 1; fi
            if [[ -f "$SERVE_CTL/volume_only" ]]; then echo "Error: No such container: ${*: -1}" >&2; exit 1; fi
            echo "Error: No such object: ${*: -1}" >&2
            exit 1
        fi
        [[ ! -f "$SERVE_CTL/warn" ]] || echo "WARNING: a docker warning on stderr" >&2
        cat "$SERVE_CTL/state"
        ;;
    exec)
        # exec <name> grep -Eq '^issue: +<n>[[:space:]]*$' <path>: answered from the content of $SERVE_CTL/active. The
        # older cases only touch $SERVE_CTL/lock: that stands for a lock of whichever issue is asked about.
        if [[ "$3" == grep ]]; then
            if [[ -f "$SERVE_CTL/active" ]]; then grep -Eq "$5" "$SERVE_CTL/active"; exit; fi
            [[ -f "$SERVE_CTL/lock" ]]
            exit
        fi
        [[ -f "$SERVE_CTL/lock" ]]
        ;;
    ps)
        [[ ! -f "$SERVE_CTL/ps_rc" ]] || exit "$(cat "$SERVE_CTL/ps_rc")"
        # A name filter (`name=^/<name>$`) lists only that name from $SERVE_CTL/ps.
        if [[ "$*" == *"name=^/"* ]]; then
            f="$*"
            f=${f#*name=^/}
            f=${f%%\$*}
            grep -xF "$f" "$SERVE_CTL/ps" 2>/dev/null || true
            exit 0
        fi
        cat "$SERVE_CTL/ps" 2>/dev/null || true
        ;;
    image) if [[ "$3" == codeo-dev:codeo-home ]]; then [[ -f "$SERVE_CTL/legacy_image" ]]; else [[ -f "$SERVE_CTL/image" ]]; fi ;;
    volume)
        case "$2" in
            inspect) [[ -f "$SERVE_CTL/volume" ]] ;;
            rm)
                [[ ! -f "$SERVE_CTL/rm_refused" ]] || exit 1
                rm -f "$SERVE_CTL/volume"
                ;;
        esac
        ;;
    run)
        [[ ! -f "$SERVE_CTL/run_fails" ]] || exit 1
        # The read-only check of the files on the volume succeeds only while the volume holds them.
        case "$*" in
            *"--entrypoint id "*) cat "$SERVE_CTL/uid" 2>/dev/null || echo 1000; exit 0 ;;
            *":/d:ro"*) [[ -s "$SERVE_CTL/volume" ]]; exit ;;
            *"/d/pool.conf"*) cat >"$SERVE_CTL/sync_stdin"; exit 0 ;;
            *"rm -f /d/id_ed25519"*) : >"$SERVE_CTL/volume"; exit 0 ;;
        esac
        cat >"$SERVE_CTL/run_stdin"
        echo files >"$SERVE_CTL/volume"
        ;;
esac
STUB
cat >"$scratch/bin/uname" <<'STUB'
#!/bin/bash
if [[ "${1:-}" == -m ]]; then
    cat "$SERVE_CTL/uname_m" 2>/dev/null || echo x86_64
else
    cat "$SERVE_CTL/uname" 2>/dev/null || echo Linux
fi
STUB
cat >"$scratch/bin/ssh-keygen" <<'STUB'
#!/bin/bash
echo "ssh-keygen $*" >>"$SERVE_CALLS"
while (($#)); do
    [[ "$1" == -f ]] && f=$2
    shift
done
printf -- '-----BEGIN OPENSSH PRIVATE KEY-----\nFAKEKEY\n-----END OPENSSH PRIVATE KEY-----\n' >"$f"
n=$(($(cat "$SERVE_CTL/keyn" 2>/dev/null || echo 0) + 1))
echo "$n" >"$SERVE_CTL/keyn"
echo "ssh-ed25519 AAAAFAKEPUB$n generated" >"$f.pub"
STUB
cat >"$scratch/bin/git" <<'STUB'
#!/bin/bash
echo "git $*" >>"$SERVE_CALLS"
echo "git_env GIT_TERMINAL_PROMPT=${GIT_TERMINAL_PROMPT-unset}" >>"$SERVE_CALLS"
for a in "$@"; do
    case "$a" in
        ls-remote)
            rc=$(cat "$SERVE_CTL/lsremote_rc" 2>/dev/null || echo 0)
            if [[ "$rc" != 0 && -r "$SERVE_CTL/git_err" ]]; then cat "$SERVE_CTL/git_err" >&2; fi
            exit "$rc"
            ;;
        fetch)
            rc=$(cat "$SERVE_CTL/fetch_rc" 2>/dev/null || echo 0)
            if [[ "$rc" != 0 && -r "$SERVE_CTL/git_err" ]]; then cat "$SERVE_CTL/git_err" >&2; fi
            exit "$rc"
            ;;
        cat-file) exit "$(cat "$SERVE_CTL/catfile_rc" 2>/dev/null || echo 0)" ;;
    esac
done
STUB
cat >"$scratch/home/codeo-container.sh" <<'STUB'
#!/bin/bash
echo "codeo-container.sh $*" >>"$SERVE_CALLS"
echo "env REPO=${CODEO_REPO_URL-unset} CONTEXT=${CODEO_CONTEXT-} CHECKOUT=${CODEO_CHECKOUT-} TRACK=${CODEO_TRACK-} HOST=${CODEO_HOST-} OWNER=${CODEO_OWNER-unset}" >>"$SERVE_CALLS"
echo "trackhost=${CODEO_TRACK_HOST-unset}" >>"$SERVE_CALLS"
echo "host_mode=${CODEO_HOST_MODE-unset}" >>"$SERVE_CALLS"
echo "env HOSTMODE=${CODEO_HOST_MODE-unset} VERBOSE=${CODEO_VERBOSE-unset}" >>"$SERVE_CALLS"
if read -r _; then echo "stdin=data" >>"$SERVE_CALLS"; else echo "stdin=eof" >>"$SERVE_CALLS"; fi
cat "$SERVE_CTL/container_out" 2>/dev/null || true
if [[ -f "$SERVE_CTL/slow" ]]; then for _ in 1 2 3; do sleep 0.5; echo "late line"; done; fi
echo done >"$SERVE_CTL/finished"
exit "$(cat "$SERVE_CTL/container_rc" 2>/dev/null || echo 0)"
STUB
chmod +x "$scratch/bin/docker" "$scratch/bin/git" "$scratch/bin/uname" "$scratch/bin/ssh-keygen" "$scratch/home/codeo-container.sh"
printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=tester\n' "$scratch/home/codeo-container.sh" >"$scratch/home/serve.conf"

# mk_nodocker: a PATH that cannot find any docker, whatever the machine has: a directory of symlinks to the stubs
# (without the docker stub) and to the real tools the service needs, and nothing else. Prints the directory.
mk_nodocker() {
    local d="$scratch/nodocker-run" t
    rm -rf "$d"
    mkdir -p "$d"
    for t in "$scratch/bin"/*; do
        [[ "${t##*/}" == docker ]] || ln -s "$t" "$d/${t##*/}"
    done
    for t in bash dirname basename mktemp rm cat tail head mv cp chmod id env sleep tr grep sed awk date mkdir ln touch printf cut sort wc tee readlink kill ps ls find sh hostname shasum sha256sum; do
        if [[ ! -e "$d/$t" ]] && command -v "$t" >/dev/null 2>&1; then ln -s "$(command -v "$t")" "$d/$t"; fi
    done
    echo "$d"
}

# The many PATH="$scratch/bin:$PATH" lines in this file inherit the caller's PATH on purpose: codeo-serve.sh never
# calls sbx or code, docker is always stubbed in $scratch/bin (the cases that need it absent use mk_nodocker), so a
# host tool cannot change a result.
# req <command>: run `request` with SSH_ORIGINAL_COMMAND set to the command; sets rc, out and err.
req() {
    : >"$calls"
    rc=0
    SSH_ORIGINAL_COMMAND=$1 CODEO_SERVE_HOME="$serve_home" CODEO_SERVE_LOCK_TRIES=3 CODEO_SERVE_LOCK_SLEEP=0 \
        PATH="${run_path:-$scratch/bin:$PATH}" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
}

# expect_refused <command>: the command is refused cleanly and runs nothing.
expect_refused() {
    req "$1"
    [[ "$rc" == 2 ]] || fail "'$1': exit $rc, want 2"
    [[ "$err" == "serve: refused: "* && "$err" != *$'\n'* ]] || fail "'$1': stderr is not one refusal line: $err"
    [[ -z "$out" ]] || fail "'$1': stdout not empty: $out"
    [[ ! -s "$calls" ]] || fail "'$1': ran a command: $(<"$calls")"
}

t_ping_answers_ok() {
    req "ping"
    [[ "$rc" == 0 && "$out" == "serve: ok" ]] || fail "ping: rc=$rc out=$out"
    [[ ! -s "$calls" ]] || fail "ping ran a command"
    req "  ping  "
    [[ "$rc" == 0 && "$out" == "serve: ok" ]] || fail "padded ping: rc=$rc out=$out"
    expect_refused "ping now"
}

t_info_reports_healthy_host_and_caller_containers_across_projects() {
    # Mixed owners and case-insensitive match for serve.conf owner=tester across multiple projects.
    printf 'tester\trunning\nTester\trunning\ntester\texited\nalice\trunning\n\trunning\n' >"$SERVE_CTL/ps"
    printf 'Darwin\n' >"$SERVE_CTL/uname"
    printf 'arm64\n' >"$SERVE_CTL/uname_m"
    local gh_dir="$scratch/info-nogh" gh_log="$scratch/info-gh.log"
    rm -rf "$gh_dir" "$gh_log"
    mkdir -p "$gh_dir"
    printf '#!/bin/bash\necho "gh $*" >>%q\nexit 99\n' "$gh_log" >"$gh_dir/gh"
    chmod +x "$gh_dir/gh"
    run_path="$gh_dir:$scratch/bin:$PATH" req "info"
    run_path=""
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ ! -s "$gh_log" ]] || fail "info called gh: $(<"$gh_log")"
    local expected_ver
    expected_ver=$(sed -n 's/^CODEO_VERSION=//p' "$repo/.devcontainer/codeo" | head -n 1)
    [[ "$out" == *"serve: info"* ]] || fail "missing header: $out"
    [[ "$out" == *"docker=ok"* ]] || fail "missing docker=ok: $out"
    [[ "$out" == *"running=2"* ]] || fail "expected running=2: $out"
    [[ "$out" == *"stopped=1"* ]] || fail "expected stopped=1: $out"
    [[ "$out" == *"platform=macos/arm64"* ]] || fail "expected platform=macos/arm64: $out"
    [[ "$out" == *"codeo=$expected_ver"* ]] || fail "expected codeo=$expected_ver: $out"
    grep -qF -- '--filter label=codeo.owner --filter label=codeo.kind' "$calls" ||
        fail "info did not filter by both codeo.owner and codeo.kind (ephemeral helpers would self-count): $(<"$calls")"
}

t_info_reports_zero_containers_and_missing_or_unavailable_docker() {
    : >"$SERVE_CTL/ps"
    printf 'Linux\n' >"$SERVE_CTL/uname"
    printf 'x86_64\n' >"$SERVE_CTL/uname_m"
    req "info"
    [[ "$rc" == 0 && "$out" == *"docker=ok"* && "$out" == *"running=0"* && "$out" == *"stopped=0"* && "$out" == *"platform=linux/amd64"* ]] ||
        fail "zero containers: rc=$rc out=$out err=$err"

    echo 1 >"$SERVE_CTL/docker_info_rc"
    req "info"
    rm -f "$SERVE_CTL/docker_info_rc"
    [[ "$rc" == 0 && "$out" == *"docker=unavailable"* && "$out" == *"running=-"* && "$out" == *"stopped=-"* ]] ||
        fail "docker unavailable: rc=$rc out=$out err=$err"

    local nodock
    nodock=$(mk_nodocker)
    run_path="$nodock" req "info"
    run_path=""
    [[ "$rc" == 0 && "$out" == *"docker=missing"* && "$out" == *"running=-"* && "$out" == *"stopped=-"* ]] ||
        fail "docker missing: rc=$rc out=$out err=$err"
}

t_info_refuses_extra_arguments() {
    expect_refused "info extra"
    expect_refused "info --json"
}

t_start_rejects_bad_number() {
    local n
    for n in 0 007 -1 '1;id' ''; do
        expect_refused "start $n feat/x"
    done
    expect_refused "start"
}

t_start_rejects_bad_branch() {
    local b
    # shellcheck disable=SC2016 # the dollar sign and backquote are the literal hostile input
    for b in '../x' '-x' 'a;b' '$(x)' 'x..' 'a..b' '`x`' 'a|b'; do
        expect_refused "start 5 $b"
    done
    expect_refused "start 5 a b"
    expect_refused "start 5"
}

t_start_rejects_extra_words() {
    expect_refused "start 5 b extra"
    expect_refused "start 5 b --rebuild"
}

t_status_rejects_extra_words() {
    expect_refused "status"
    expect_refused "status 5 extra"
    expect_refused "status 0"
    expect_refused "status 5;id"
}

t_valid_requests_pass_validation() {
    req "start 5 feat/5-x"
    [[ "$err" != *"refused"* ]] || fail "valid start refused: $err"
    req "status 5"
    [[ "$err" != *"refused"* ]] || fail "valid status refused: $err"
}

t_unknown_verb_refused() {
    local c
    for c in 'shell 5' 'rm 5' 'docker ps' 'bash' 'START 5 b' 'install' 'env'; do
        expect_refused "$c"
    done
}

t_empty_or_interactive_refused() {
    : >"$calls"
    rc=0
    env -u SSH_ORIGINAL_COMMAND PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    err=$(<"$scratch/err")
    [[ "$rc" == 2 && "$err" == "serve: refused: "* ]] || fail "no command: rc=$rc err=$err"
    expect_refused ""
    expect_refused "   "
}

t_refusal_runs_nothing() {
    local c
    for c in 'start 0 b' 'start 5 ../x' 'start 5 b x' 'status' 'shell 5' 'docker ps' ''; do
        req "$c"
        [[ ! -s "$calls" ]] || fail "'$c' ran: $(<"$calls")"
    done
}

t_newline_and_control_chars_refused() {
    expect_refused $'start 5 b\nid'
    expect_refused $'ping\nping'
    expect_refused $'ping\r'
    expect_refused $'status 5\x01'
    expect_refused $'start 5 b\tx'"$(printf '\033')"
}

t_unknown_subcommand_is_usage() {
    rc=0
    "$bash_abs" "$serve" frob >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 2 ]] || fail "frob: rc=$rc"
    rc=0
    "$bash_abs" "$serve" --help >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 && -s "$scratch/out" ]] || fail "--help: rc=$rc"
}

t_stubs_log_calls() {
    : >"$calls"
    PATH="$scratch/bin:$PATH" docker inspect x >/dev/null 2>&1 || true
    PATH="$scratch/bin:$PATH" git ls-remote x >/dev/null 2>&1 || true
    [[ -s "$calls" ]] || fail "the stubs logged nothing, so the 'ran nothing' checks prove nothing"
}

t_start_without_config_refused() {
    local saved=$serve_home
    serve_home="$scratch/empty"
    mkdir -p "$serve_home"
    req "start 5 feat/5-x"
    serve_home=$saved
    [[ "$rc" == 2 && "$err" == "serve: refused: the service is not installed (no serve.conf)" ]] || fail "rc=$rc err=$err"
    [[ ! -s "$calls" ]] || fail "ran a command: $(<"$calls")"
}

t_start_branch_not_on_origin_refused() {
    echo 2 >"$SERVE_CTL/lsremote_rc"
    req "start 5 feat/5-x"
    [[ "$rc" == 2 && "$err" == "serve: refused: branch is not on origin" ]] || fail "rc=$rc err=$err"
    [[ "$(<"$calls")" != *codeo-container* ]] || fail "started the container: $(<"$calls")"
}

t_lsremote_network_failure_is_a_failure_not_a_refusal() {
    echo 128 >"$SERVE_CTL/lsremote_rc"
    echo 'fatal: unable to access' >"$SERVE_CTL/git_err"
    req "start 5 feat/5-x"
    [[ "$rc" == 1 && "$err" == "serve: failed: could not reach origin: fatal: unable to access" ]] || fail "rc=$rc err=$err"
}

t_lsremote_failure_message_hides_credentials() {
    echo 128 >"$SERVE_CTL/lsremote_rc"
    echo "fatal: unable to access 'https://alice:SECRET@github.com/o/n.git/'" >"$SERVE_CTL/git_err"
    req "start 5 feat/5-x"
    [[ "$rc" == 1 && "$err" == *"could not reach origin: fatal: unable to access"* ]] || fail "rc=$rc err=$err"
    [[ "$err" != *SECRET* ]] || fail "a credential reached the message: $err"
}

# git_t_stubs <name>...: sets git_stub_path to a directory with the logging stand-in under each name, ahead of the stub
# git and a system PATH without timeout and gtimeout; sets git_stub_log to its empty log.
git_t_stubs() {
    # shellcheck source=fixtures/path-without.sh
    source "$repo/tests/fixtures/path-without.sh"
    local d="$scratch/tstubs.$RANDOM" n
    mkdir -p "$d"
    for n in "$@"; do ln -s "$repo/tests/fixtures/stub-timeout.sh" "$d/$n"; done
    git_stub_path="$d:$scratch/bin:$(path_without "$d.mirror" timeout gtimeout)"
    git_stub_log="$d.log"
    : >"$git_stub_log"
}

t_git_checks_run_under_gtimeout_when_timeout_is_absent() {
    git_t_stubs gtimeout
    run_path=$git_stub_path TIMEOUT_STUB_LOG=$git_stub_log req "start 5 feat/5-x"
    run_path=
    grep -qxF 'gtimeout 60 git ls-remote --exit-code --heads -- https://example.invalid/codeo.git refs/heads/feat/5-x' "$git_stub_log" ||
        fail "no gtimeout 60 ls-remote line: $(<"$git_stub_log")"
    ! grep -q '^timeout ' "$git_stub_log" || fail "timeout was called: $(<"$git_stub_log")"
    grep -q 'git ls-remote' "$calls" || fail "ls-remote did not run: $(<"$calls")"
}

t_git_checks_run_without_a_timeout_binary() {
    req "start 5 feat/5-x"
    local want=$rc
    git_t_stubs
    run_path=$git_stub_path TIMEOUT_STUB_LOG=$git_stub_log req "start 5 feat/5-x"
    run_path=
    grep -q 'git ls-remote' "$calls" || fail "ls-remote did not run: $(<"$calls")"
    [[ "$rc" == "$want" ]] || fail "rc=$rc, with a timeout binary it was $want"
}

t_git_checks_prefer_timeout() {
    git_t_stubs timeout gtimeout
    run_path=$git_stub_path TIMEOUT_STUB_LOG=$git_stub_log req "start 5 feat/5-x"
    run_path=
    grep -q '^timeout 60 git ls-remote ' "$git_stub_log" || fail "timeout 60 not used: $(<"$git_stub_log")"
    ! grep -q '^gtimeout ' "$git_stub_log" || fail "gtimeout was called: $(<"$git_stub_log")"
}

t_lsremote_missing_ref_is_still_refused() {
    echo 2 >"$SERVE_CTL/lsremote_rc"
    req "start 5 feat/5-x"
    [[ "$rc" == 2 && "$err" == "serve: refused: branch is not on origin" ]] || fail "rc=$rc err=$err"
}

t_fetch_failure_is_a_failure() {
    echo 128 >"$SERVE_CTL/fetch_rc"
    echo 'fatal: Authentication failed' >"$SERVE_CTL/git_err"
    req "start 5 feat/5-x"
    [[ "$rc" == 1 && "$err" == "serve: failed: could not reach origin: fatal: Authentication failed" ]] || fail "rc=$rc err=$err"
}

t_a_timed_out_check_is_a_failure() {
    echo 124 >"$SERVE_CTL/lsremote_rc"
    req "start 5 feat/5-x"
    [[ "$rc" == 1 && "$err" == "serve: failed: could not reach origin"* ]] || fail "rc=$rc err=$err"
}

t_start_branch_without_init_refused() {
    echo 128 >"$SERVE_CTL/catfile_rc"
    req "start 5 feat/5-x"
    [[ "$rc" == 2 && "$err" == "serve: refused: the branch holds no .codeo/5/init.md" ]] || fail "rc=$rc err=$err"
    [[ "$(<"$calls")" != *codeo-container* ]] || fail "started the container: $(<"$calls")"
}

t_start_runs_only_container_issue() {
    : >"$SERVE_CTL/lock"
    req "start 5 feat/5-x"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    local n
    n=$(grep -c '^codeo-container.sh ' "$calls" || true)
    [[ "$n" == 1 ]] || fail "container script ran $n times"
    grep -qx 'codeo-container.sh issue 5 feat/5-x --login-from-serve' "$calls" || fail "wrong container call: $(<"$calls")"
    if grep -v -e '^codeo-container.sh issue 5 feat/5-x --login-from-serve$' -e '^stdin=' -e '^trackhost=' -e '^host_mode=' -e '^git ' -e '^git_env ' -e '^env ' -e '^docker_env ' -e '^docker_env2 ' -e '^docker inspect ' -e '^docker exec codeo-tester-9bba5c53-5 grep ' "$calls"; then
        fail "an unexpected command ran"
    fi
    grep -q 'ls-remote' "$calls" || fail "no ls-remote"
    grep -q 'https://example.invalid/codeo.git' "$calls" || fail "the repo url from serve.conf was not used"
}

t_start_container_gets_the_service_repo_and_a_clean_env() {
    : >"$SERVE_CTL/lock"
    : >"$calls"
    rc=0
    CODEO_CONTEXT=/evil CODEO_CHECKOUT=/evil CODEO_TRACK=/evil CODEO_HOST=/evil CODEO_HOST_MODE=agy CODEO_REPO_URL=https://evil.invalid/x.git \
        SSH_ORIGINAL_COMMAND="start 5 feat/5-x" CODEO_SERVE_HOME="$serve_home" CODEO_SERVE_LOCK_TRIES=3 CODEO_SERVE_LOCK_SLEEP=0 \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$(<"$scratch/err")"
    grep -qx 'env REPO=https://example.invalid/codeo.git CONTEXT= CHECKOUT= TRACK= HOST= OWNER=unset' "$calls" || fail "container script env: $(grep '^env ' "$calls")"
    grep -qx 'host_mode=unset' "$calls" || fail "container script host_mode: $(grep '^host_mode=' "$calls")"
    grep -q '^git_env ' "$calls" || fail "no git call"
    ! grep -qv -e GIT_TERMINAL_PROMPT=0 <(grep "^git_env " "$calls") || fail "git ran without GIT_TERMINAL_PROMPT=0"
}

t_start_existing_container_refused_like_issue() {
    echo "codeo-tester-5 already exists" >"$SERVE_CTL/container_out"
    echo 1 >"$SERVE_CTL/container_rc"
    req "start 5 feat/5-x"
    [[ "$rc" == 1 ]] || fail "rc=$rc"
    [[ "$err" == "serve: failed: codeo-tester-5 already exists" ]] || fail "err=$err"
    [[ "$out" == "codeo-tester-5 already exists" ]] || fail "progress not passed through: $out"
}

t_start_reports_started_when_lock_taken() {
    : >"$SERVE_CTL/lock"
    echo "lock: took the lock for #5 on feat/5-x" >"$SERVE_CTL/container_out"
    req "start 5 feat/5-x"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$out" == *"lock: took the lock for #5 on feat/5-x"* ]] || fail "progress missing: $out"
    [[ "$out" == *$'\n'"serve: started codeo-tester-9bba5c53-5" ]] || fail "no started line: $out"
    grep -qF "docker exec codeo-tester-9bba5c53-5 grep -Eq ^issue: +#?5[[:space:]]*\$ /workspaces/codeo-5/.codeo/active" "$calls" || fail "no lock check: $(<"$calls")"
}

t_lock_for_another_issue_is_not_a_lock() {
    : >"$SERVE_CTL/lock" # present in both halves: only the grep decides
    printf 'branch: x\nissue:   7\n' >"$SERVE_CTL/active"
    req "start 5 feat/5-x"
    [[ "$rc" == 1 && "$err" == "serve: failed: the container started but its lock was not taken" ]] || fail "other issue: rc=$rc err=$err"
    printf 'branch: x\nissue:   5\n' >"$SERVE_CTL/active"
    req "start 5 feat/5-x"
    [[ "$rc" == 0 && "$out" == *"serve: started codeo-tester-9bba5c53-5" ]] || fail "own issue: rc=$rc out=$out err=$err"
    printf 'branch: x\nissue: #5\n' >"$SERVE_CTL/active"
    req "start 5 feat/5-x"
    [[ "$rc" == 0 && "$out" == *"serve: started codeo-tester-9bba5c53-5" ]] || fail "issue: #5: rc=$rc out=$out err=$err"
    rm -f "$SERVE_CTL/active" "$SERVE_CTL/lock"
}

t_start_without_lock_fails() {
    req "start 5 feat/5-x"
    [[ "$rc" == 1 && "$err" == "serve: failed: the container started but its lock was not taken" ]] || fail "rc=$rc err=$err"
}

t_start_stdin_is_closed() {
    : >"$SERVE_CTL/lock"
    : >"$calls"
    echo "data" | SSH_ORIGINAL_COMMAND="start 5 feat/5-x" CODEO_SERVE_HOME="$serve_home" CODEO_SERVE_LOCK_TRIES=1 \
        CODEO_SERVE_LOCK_SLEEP=0 PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >/dev/null 2>&1 || true
    grep -qx 'stdin=eof' "$calls" || fail "the container script's stdin was not closed: $(<"$calls")"
}

t_status_reports_each_state() {
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-tester-9bba5c53-5 missing" ]] || fail "missing: rc=$rc out=$out"
    echo false >"$SERVE_CTL/state"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-tester-9bba5c53-5 stopped" ]] || fail "stopped: rc=$rc out=$out"
    echo true >"$SERVE_CTL/state"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-tester-9bba5c53-5 running lock not taken" ]] || fail "running: rc=$rc out=$out"
    : >"$SERVE_CTL/lock"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-tester-9bba5c53-5 running lock taken" ]] || fail "locked: rc=$rc out=$out"
    grep -q '^docker ' "$calls" || fail "no docker call"
    if grep -q '^git ' "$calls"; then fail "status ran git"; fi
}

# A warning on docker's stderr beside a successful answer is not part of the answer.
t_status_ignores_a_docker_warning_on_stderr() {
    : >"$SERVE_CTL/warn"
    echo true >"$SERVE_CTL/state"
    : >"$SERVE_CTL/lock"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-tester-9bba5c53-5 running lock taken" ]] || fail "running with a warning: rc=$rc out=$out"
    echo false >"$SERVE_CTL/state"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-tester-9bba5c53-5 stopped" ]] || fail "stopped with a warning: rc=$rc out=$out"
    rm -f "$SERVE_CTL/warn"
}

t_status_tells_a_missing_container_from_a_docker_that_cannot_answer() {
    : >"$SERVE_CTL/docker_down"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-tester-9bba5c53-5 docker unavailable" ]] || fail "daemon error: rc=$rc out=$out"
    rm -f "$SERVE_CTL/docker_down"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-tester-9bba5c53-5 missing" ]] || fail "no such object: rc=$rc out=$out"
    # A leftover volume of the container's name is not an unavailable docker: only containers are inspected.
    : >"$SERVE_CTL/volume_only"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-tester-9bba5c53-5 missing" ]] || fail "volume only: rc=$rc out=$out"
    rm -f "$SERVE_CTL/volume_only"
    # The wording is matched in any case.
    : >"$SERVE_CTL/lowercase"
    req "status 5"
    rm -f "$SERVE_CTL/lowercase"
    [[ "$rc" == 0 && "$out" == "serve: codeo-tester-9bba5c53-5 missing" ]] || fail "lowercase: rc=$rc out=$out"
    # docker not on PATH at all (exit 127) is not "missing" either.
    run_path=$(mk_nodocker)
    req "status 5"
    run_path=
    [[ "$rc" == 0 && "$out" == "serve: codeo-tester-9bba5c53-5 docker unavailable" ]] || fail "no docker: rc=$rc out=$out"
}

t_repo_url_comes_from_config_not_request() {
    expect_refused "start 5 https://x/y.git"
    expect_refused "start 5 git@x:y.git"
}

# inst <subcommand>: run install, uninstall or check against a scratch home, ssh directory and host key
# with the stubs on PATH; sets rc, out and err. The image is present unless the case removes it.
inst() {
    : >"$calls"
    rc=0
    CODEO_SERVE_HOME="$scratch/ihome" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$scratch/bin:$PATH" \
        "$bash_abs" "$serve" "$1" >"$scratch/out" 2>"$scratch/err" || rc=$?
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
}

# inst_reset: an empty scratch home and ssh directory, a readable host key and the home image present.
inst_reset() {
    rm -rf "$scratch/ihome" "$scratch/ssh"
    mkdir -p "$scratch/ihome"
    echo "ssh-ed25519 AAAAHOSTKEY root@host" >"$scratch/hostkey.pub"
    : >"$SERVE_CTL/image"
    rm -f "$SERVE_CTL/legacy_image"
}

t_install_refuses_off_linux() {
    inst_reset
    echo FreeBSD >"$SERVE_CTL/uname"
    inst install
    [[ "$rc" != 0 && "$err" == "serve: unsupported host: the host service runs on Linux, macOS and WSL2" ]] || fail "rc=$rc err=$err"
    [[ ! -e "$scratch/ssh" && ! -e "$scratch/ihome/serve.conf" ]] || fail "wrote something"
    [[ ! -s "$calls" ]] || fail "ran a command: $(<"$calls")"
}

t_install_accepts_darwin() {
    inst_reset
    echo Darwin >"$SERVE_CTL/uname"
    inst install
    [[ "$rc" == 0 && "$out" == "serve: installed" ]] || fail "rc=$rc out=$out err=$err"
    inst check
    [[ "$out" == *"platform: macos"* ]] || fail "check: $out"
}

t_install_accepts_wsl2() {
    inst_reset
    echo "Linux version 5.15.0-microsoft-standard-WSL2 (gcc)" >"$scratch/proc_version"
    inst install
    [[ "$rc" == 0 && "$out" == "serve: installed" ]] || fail "rc=$rc out=$out err=$err"
    inst check
    [[ "$out" == *"platform: wsl2"* ]] || fail "check: $out"
    echo "Linux version 6.1.0 (gcc)" >"$scratch/proc_version"
}

t_install_records_path_and_docker_host() {
    inst_reset
    echo desktop-linux >"$SERVE_CTL/context"
    echo "unix:///home/u/.docker/desktop/docker.sock" >"$SERVE_CTL/context_host"
    inst install
    local conf="$scratch/ihome/serve.conf"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    # docker and git are both in the stub directory: it is recorded once, ahead of any other directory (gh's).
    grep -Eqx "path=$scratch/bin(:[^:]+)?" "$conf" || fail "no path (stub directory once): $(<"$conf")"
    grep -qx 'docker_host=unix:///home/u/.docker/desktop/docker.sock' "$conf" || fail "no docker_host: $(<"$conf")"
    if grep -q '^docker_config=' "$conf"; then fail "docker_config off macOS: $(<"$conf")"; fi
    rm -f "$SERVE_CTL/context"
    inst install
    if grep -q '^docker_host=' "$scratch/ihome/serve.conf"; then fail "docker_host recorded for the default context"; fi
}

t_install_macos_writes_a_credential_free_docker_config() {
    inst_reset
    echo Darwin >"$SERVE_CTL/uname"
    # An empty home and host root, so the config lists no plugin directory whatever the machine running the test has.
    rm -rf "$scratch/nohome" "$scratch/noroot"; mkdir -p "$scratch/nohome" "$scratch/noroot"
    HOME="$scratch/nohome" CODEO_HOST_ROOT="$scratch/noroot" inst install
    rm -f "$SERVE_CTL/uname"
    local conf="$scratch/ihome/serve.conf"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    grep -qx "docker_config=$scratch/ihome/docker-config" "$conf" || fail "no docker_config: $(<"$conf")"
    [[ "$(<"$scratch/ihome/docker-config/config.json")" == "{\"auths\":{\"codeo.invalid\":{}}}" ]] || fail "config.json is: $(<"$scratch/ihome/docker-config/config.json")"
    [[ "$(mode_of "$scratch/ihome/docker-config")" == 700 && "$(mode_of "$scratch/ihome/docker-config/config.json")" == 600 ]] ||
        fail "docker-config modes: dir=$(mode_of "$scratch/ihome/docker-config") file=$(mode_of "$scratch/ihome/docker-config/config.json")"
}

# The case above holds on a machine that has Docker CLI plugin directories (#428): run it with a HOME and a CODEO_HOST_ROOT that hold
# them, as a Mac with Docker Desktop does. The control proves the directories are visible to `serve install`, so the guard cannot pass
# for the wrong reason; dropping the case's own HOME and CODEO_HOST_ROOT makes the guard fail in CI, not only on such a Mac.
t_the_credential_free_config_case_ignores_the_machines_plugin_dirs() {
    rm -rf "$scratch/realhome" "$scratch/realroot"
    mkdir -p "$scratch/realhome/.docker/cli-plugins" \
        "$scratch/realroot/Applications/Docker.app/Contents/Resources/cli-plugins" \
        "$scratch/realroot/opt/homebrew/lib/docker/cli-plugins"
    inst_reset
    echo Darwin >"$SERVE_CTL/uname"
    HOME="$scratch/realhome" CODEO_HOST_ROOT="$scratch/realroot" inst install
    rm -f "$SERVE_CTL/uname"
    [[ "$rc" == 0 ]] || fail "control: rc=$rc err=$err"
    [[ "$(<"$scratch/ihome/docker-config/config.json")" == *cliPluginsExtraDirs* ]] ||
        fail "the polluted environment lists no plugin directory, so this guard proves nothing: $(<"$scratch/ihome/docker-config/config.json")"
    local before=$failures
    HOME="$scratch/realhome" CODEO_HOST_ROOT="$scratch/realroot" t_install_macos_writes_a_credential_free_docker_config
    ((failures == before)) || fail "the credential-free config case changes under the machine's plugin directories"
}

# The Docker config the service gets on macOS lists the CLI plugin directories that exist (#381); candidates are
# $HOME/.docker/cli-plugins, Docker.app's (system and per-user) and Homebrew's, the system ones under $CODEO_HOST_ROOT.
t_install_macos_lists_existing_cli_plugin_dirs() {
    inst_reset
    rm -rf "$scratch/hhome" "$scratch/root" "$scratch/h h"
    echo Darwin >"$SERVE_CTL/uname"
    local d1="$scratch/hhome/.docker/cli-plugins" d2="$scratch/root/Applications/Docker.app/Contents/Resources/cli-plugins"
    mkdir -p "$d1" "$d2"
    HOME="$scratch/hhome" CODEO_HOST_ROOT="$scratch/root" inst install
    rm -f "$SERVE_CTL/uname"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    local got
    got=$(<"$scratch/ihome/docker-config/config.json")
    [[ "$got" == "{\"auths\":{\"codeo.invalid\":{}},\"cliPluginsExtraDirs\":[\"$d1\",\"$d2\"]}" ]] || fail "config.json is: $got"
    [[ "$got" != *credsStore* ]] || fail "credsStore in config.json"
}

t_install_macos_lists_only_the_dirs_that_exist() {
    inst_reset
    rm -rf "$scratch/hhome" "$scratch/root" "$scratch/h h"
    echo Darwin >"$SERVE_CTL/uname"
    local d3="$scratch/hhome/Applications/Docker.app/Contents/Resources/cli-plugins" d4="$scratch/root/opt/homebrew/lib/docker/cli-plugins"
    mkdir -p "$d3" "$d4"
    HOME="$scratch/hhome" CODEO_HOST_ROOT="$scratch/root" inst install
    rm -f "$SERVE_CTL/uname"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(<"$scratch/ihome/docker-config/config.json")" == "{\"auths\":{\"codeo.invalid\":{}},\"cliPluginsExtraDirs\":[\"$d3\",\"$d4\"]}" ]] || fail "config.json is: $(<"$scratch/ihome/docker-config/config.json")"
}

t_install_macos_with_no_plugin_dirs_writes_an_empty_config() {
    inst_reset
    rm -rf "$scratch/hhome" "$scratch/root" "$scratch/h h"
    echo Darwin >"$SERVE_CTL/uname"
    mkdir -p "$scratch/hhome" "$scratch/root"
    HOME="$scratch/hhome" CODEO_HOST_ROOT="$scratch/root" inst install
    rm -f "$SERVE_CTL/uname"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(<"$scratch/ihome/docker-config/config.json")" == "{\"auths\":{\"codeo.invalid\":{}}}" ]] || fail "config.json is: $(<"$scratch/ihome/docker-config/config.json")"
}

t_install_macos_leaves_out_an_unrecordable_plugin_dir() {
    inst_reset
    rm -rf "$scratch/hhome" "$scratch/root" "$scratch/h h"
    echo Darwin >"$SERVE_CTL/uname"
    local d1="$scratch/h h/.docker/cli-plugins" d4="$scratch/root/opt/homebrew/lib/docker/cli-plugins"
    mkdir -p "$d1" "$d4"
    HOME="$scratch/h h" CODEO_HOST_ROOT="$scratch/root" inst install
    rm -f "$SERVE_CTL/uname"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$err" == *"serve: warning: $d1 has characters that cannot be recorded"* ]] || fail "no warning: $err"
    [[ "$(<"$scratch/ihome/docker-config/config.json")" == "{\"auths\":{\"codeo.invalid\":{}},\"cliPluginsExtraDirs\":[\"$d4\"]}" ]] || fail "config.json is: $(<"$scratch/ihome/docker-config/config.json")"
}

t_authorize_macos_lists_existing_cli_plugin_dirs() {
    inst_reset
    rm -rf "$scratch/hhome" "$scratch/root" "$scratch/h h"
    echo Darwin >"$SERVE_CTL/uname"
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    local d1="$scratch/hhome/.docker/cli-plugins" d2="$scratch/root/Applications/Docker.app/Contents/Resources/cli-plugins"
    mkdir -p "$d1" "$d2"
    HOME="$scratch/hhome" CODEO_HOST_ROOT="$scratch/root" verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    rm -f "$SERVE_CTL/uname"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(<"$scratch/ihome/docker-config/config.json")" == "{\"auths\":{\"codeo.invalid\":{}},\"cliPluginsExtraDirs\":[\"$d1\",\"$d2\"]}" ]] || fail "config.json is: $(<"$scratch/ihome/docker-config/config.json")"
}

t_install_warns_on_docker_desktop_in_wsl2() {
    inst_reset
    echo "Linux version 5.15.0-microsoft-standard-WSL2 (gcc)" >"$scratch/proc_version"
    echo "Docker Desktop" >"$SERVE_CTL/os"
    inst install
    echo "Linux version 6.1.0 (gcc)" >"$scratch/proc_version"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$err" == *"serve: warning: containers reach Windows, not this distribution, through Docker Desktop's WSL integration; use an engine installed in the distribution"* ]] || fail "no warning: $err"
    inst_reset
    inst install
    [[ "$err" != *warning* ]] || fail "warned on plain Linux: $err"
}

t_request_applies_recorded_path_and_docker_env() {
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=tester\npath=/opt/x/bin:/usr/local/bin\ndocker_host=unix:///h/d.sock\ndocker_config=/h/docker-config\n' \
        "$scratch/home/codeo-container.sh" >"$scratch/home/serve.conf"
    : >"$calls"
    rc=0
    DOCKER_HOST=tcp://evil:1 DOCKER_CONFIG=/evil SSH_ORIGINAL_COMMAND="status 5" CODEO_SERVE_HOME="$serve_home" PATH="$scratch/bin:$PATH" \
        "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    grep -q '^docker_env HOST=unix:///h/d.sock CONFIG=/h/docker-config PATH=/opt/x/bin$' "$calls" || fail "recorded env not applied: $(<"$calls")"
    # Nothing recorded: the environment sshd passes is dropped too.
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=tester\n' "$scratch/home/codeo-container.sh" >"$scratch/home/serve.conf"
    : >"$calls"
    DOCKER_HOST=tcp://evil:1 DOCKER_CONFIG=/evil SSH_ORIGINAL_COMMAND="status 5" CODEO_SERVE_HOME="$serve_home" PATH="$scratch/bin:$PATH" \
        "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || true
    grep -q '^docker_env HOST=unset CONFIG=unset ' "$calls" || fail "environment reached docker: $(<"$calls")"
    expect_refused "status 5 DOCKER_HOST=tcp://evil:1"
}

t_conf_values_with_bad_characters_are_refused() {
    local bad
    for bad in 'path=/ok;id' 'path=-x' 'path=rel/bin' 'docker_host=unix:///a b' 'docker_host=-H' 'docker_config=/a$b' 'docker_config=-x'; do
        printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=tester\n%s\n' "$scratch/home/codeo-container.sh" "$bad" >"$scratch/home/serve.conf"
        req "status 5"
        [[ "$rc" == 2 && "$err" == "serve: refused: serve.conf has a bad ${bad%%=*}" ]] || fail "$bad: rc=$rc err=$err"
        [[ ! -s "$calls" ]] || fail "$bad: ran a command"
    done
    # install refuses a docker host it would have to record unchecked.
    inst_reset
    echo desktop-linux >"$SERVE_CTL/context"
    echo 'unix:///a;b' >"$SERVE_CTL/context_host"
    inst install
    [[ "$rc" != 0 && "$err" == *"docker host"* ]] || fail "install: rc=$rc err=$err"
    [[ ! -e "$scratch/ihome/serve.conf" ]] || fail "install wrote serve.conf"
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=tester\n' "$scratch/home/codeo-container.sh" >"$scratch/home/serve.conf"
}

t_check_prints_platform() {
    inst_reset
    inst install
    inst check
    [[ "$out" == *"platform: linux"* ]] || fail "check: $out"
}

t_check_on_a_healthy_worker() {
    worker_fixture box1 AAAAPOOLKEY1
    inst check
    [[ "$rc" == 0 ]] || fail "rc=$rc out=$out err=$err"
    [[ "$out" == "platform: linux"$'\n'"role: worker (box1)"$'\n'* ]] || fail "role line: $out"
    [[ "$out" != *volume* && "$out" != *"home container"* ]] || fail "worker ran controller checks: $out"
    ! grep -q -e 'docker volume' -e 'docker run' -e 'docker inspect' "$calls" || fail "worker used docker: $(<"$calls")"
}

t_check_on_a_worker_without_a_name() {
    worker_fixture box1 AAAAPOOLKEY1
    printf 'owner=tester\nrole=worker\n' >"$scratch/ihome/serve.conf"
    inst check
    [[ "$rc" == 1 && "$out" == *"serve.conf name: missing; run codeo serve uninstall here, then codeo serve install"* ]] || fail "rc=$rc out=$out"
    [[ "$out" == *"role: worker (unnamed)"* ]] || fail "role line: $out"
}

t_check_on_a_worker_with_another_login() {
    worker_fixture box1 AAAAPOOLKEY1
    sed 's/^owner=.*/owner=alice/' "$scratch/ihome/serve.conf" >"$scratch/ihome/serve.conf.tmp" && mv "$scratch/ihome/serve.conf.tmp" "$scratch/ihome/serve.conf"
    inst check
    [[ "$rc" == 1 && "$out" == *"serve.conf login: records alice but gh says tester; run codeo serve uninstall here, then codeo serve remove box1 and codeo serve add on the controller"* ]] || fail "rc=$rc out=$out"
    sed '/^owner=/d' "$scratch/ihome/serve.conf" >"$scratch/ihome/serve.conf.tmp" && mv "$scratch/ihome/serve.conf.tmp" "$scratch/ihome/serve.conf"
    inst check
    [[ "$rc" == 1 && "$out" == *"serve.conf login: no login recorded; run codeo serve remove box1, then codeo serve add, on the controller"* ]] || fail "no login: rc=$rc out=$out"
}

t_check_on_a_controller_prints_its_role_and_keeps_every_check() {
    inst_reset
    inst install
    inst check
    [[ "$rc" == 0 && "$out" == "platform: linux"$'\n'"role: controller"$'\n'* ]] || fail "rc=$rc out=$out"
    [[ "$out" == *"volume codeo-serve-tester-9bba5c53$vsuf: present"$'\n'"home container: not found" ]] || fail "controller checks: $out"
}

t_check_on_an_unconfigured_host() {
    inst_reset
    inst check
    [[ "$rc" == 1 && "$out" == "platform: linux"$'\n'"role: unconfigured"$'\n'* ]] || fail "rc=$rc out=$out"
}

t_check_reports_a_second_codeo_serve_line_on_a_controller() {
    inst_reset
    inst install
    printf 'restrict,command="CODEO_SERVE_HOME=%s bash %s request" ssh-ed25519 AAAAOTHERKEY other codeo-serve\n' "$scratch/ihome" "$serve" >>"$scratch/ssh/authorized_keys"
    local before
    before=$(snap)
    inst check
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out"
    [[ "$out" == *"authorized_keys line: present, and 1 other codeo-serve line(s): another controller's key; run codeo serve uninstall, then codeo serve install, or delete the other line from authorized_keys by hand"* ]] || fail "out=$out"
    [[ "$(snap)" == "$before" ]] || fail "check changed a file"
}

# conf_set <key> <value>: replace (or add) one line of the scratch serve.conf, leaving the others as install wrote them.
conf_set() {
    local c="$scratch/ihome/serve.conf"
    { grep -v "^$1=" "$c" || true; printf '%s=%s\n' "$1" "$2"; } >"$c.new"
    mv "$c.new" "$c"
}

# docker_in_system_path: succeed when a docker is found on the four system directories of the imitated service PATH.
sshd_dirs=/usr/bin:/bin:/usr/sbin:/sbin
docker_in_system_path() {
    PATH=$sshd_dirs command -v docker >/dev/null 2>&1
}

t_check_docker_answers_under_the_recorded_environment() {
    inst_reset
    inst install
    conf_set path "$scratch/bin"
    conf_set docker_host unix:///h/d.sock
    conf_set docker_config /h/docker-config
    inst check
    [[ "$rc" == 0 ]] || fail "rc=$rc out=$out err=$err"
    [[ "$out" == *$'\nserve.conf: present\ndocker: answers\n'* ]] || fail "no docker line: $out"
    [[ "$(grep -A1 '^docker info$' "$calls")" == *"docker_env HOST=unix:///h/d.sock CONFIG=/h/docker-config PATH=$scratch/bin" ]] || fail "docker info ran under: $(<"$calls")"
}

t_check_docker_does_not_use_the_terminals_path() {
    if docker_in_system_path; then
        echo "skip t_check_docker_does_not_use_the_terminals_path: a real docker sits in a system directory, so the not-found branch cannot be reached" >&2
        return 0
    fi
    inst_reset
    inst install
    conf_set path /nonexistent-codeo-dir
    inst check
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out"
    [[ "$out" == *$'\n'"docker: not found on the service's PATH (/nonexistent-codeo-dir:$sshd_dirs); run codeo serve install"$'\n'* ]] || fail "out=$out"
}

t_check_docker_stopped_fails_with_its_message() {
    inst_reset
    inst install
    echo 1 >"$SERVE_CTL/docker_info_rc"
    echo "Cannot connect to the Docker daemon" >"$SERVE_CTL/docker_info_err"
    inst check
    rm -f "$SERVE_CTL/docker_info_rc" "$SERVE_CTL/docker_info_err"
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out"
    [[ "$out" == *$'\ndocker: Docker does not answer under the PATH, DOCKER_HOST and DOCKER_CONFIG serve.conf records: Cannot connect to the Docker daemon; start Docker Desktop (or the engine) and run codeo serve check again\n'* ]] || fail "out=$out"
}

t_check_docker_timeout_says_20_seconds() {
    inst_reset
    inst install
    local d="$scratch/tmo" log="$scratch/tmo.log"
    rm -rf "$d" "$log"
    mkdir -p "$d"
    ln -s "$repo/tests/fixtures/stub-timeout.sh" "$d/timeout"
    PATH="$d:$PATH" TIMEOUT_STUB_EXIT=124 TIMEOUT_STUB_LOG="$log" inst check
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out"
    [[ "$out" == *$'\ndocker: Docker did not answer in 20 s; start Docker Desktop (or the engine) and run codeo serve check again\n'* ]] || fail "out=$out"
    [[ "$(<"$log")" == "timeout 20 $scratch/bin/docker info" ]] || fail "bound log: $(cat "$log")"
}

t_check_docker_bound_falls_back_to_gtimeout_then_none() {
    inst_reset
    inst install
    local d="$scratch/gtmo" log="$scratch/gtmo.log" nt="$scratch/notimeout" pw
    rm -rf "$d" "$log" "$nt"
    # shellcheck source=fixtures/path-without.sh
    source "$repo/tests/fixtures/path-without.sh"
    pw=$(path_without "$nt" timeout gtimeout)
    mkdir -p "$d"
    ln -s "$repo/tests/fixtures/stub-timeout.sh" "$d/gtimeout"
    PATH="$d:$pw" TIMEOUT_STUB_EXIT=124 TIMEOUT_STUB_LOG="$log" inst check
    [[ "$rc" == 1 && "$out" == *"did not answer in 20 s"* ]] || fail "gtimeout: rc=$rc out=$out"
    [[ "$(<"$log")" == "gtimeout 20 "* ]] || fail "gtimeout log: $(cat "$log")"
    PATH="$pw" inst check
    [[ "$rc" == 0 && "$out" == *$'\ndocker: answers\n'* ]] || fail "neither: rc=$rc out=$out"
}

t_check_macos_buildx_missing_fails_and_names_install() {
    inst_reset
    echo Darwin >"$SERVE_CTL/uname"
    inst install
    mkdir -p "$scratch/ghcfg"
    printf 'github.com:\n    oauth_token: gho_stub\n' >"$scratch/ghcfg/hosts.yml"
    echo 1 >"$SERVE_CTL/buildx_rc"
    local before
    before=$(<"$scratch/ihome/docker-config/config.json")
    GH_CONFIG_DIR="$scratch/ghcfg" inst check
    rm -f "$SERVE_CTL/uname" "$SERVE_CTL/buildx_rc"
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out"
    [[ "$out" == *$'\ndocker: answers\n'"docker buildx: not found under the service's Docker config ($scratch/ihome/docker-config); run codeo serve install"$'\n'* ]] || fail "out=$out"
    [[ "$(<"$scratch/ihome/docker-config/config.json")" == "$before" ]] || fail "check rewrote the config"
}

t_check_macos_buildx_found() {
    inst_reset
    echo Darwin >"$SERVE_CTL/uname"
    inst install
    inst check
    rm -f "$SERVE_CTL/uname"
    [[ "$out" == *$'\ndocker: answers\ndocker buildx: found\n'* ]] || fail "out=$out"
    grep -qx 'docker buildx version' "$calls" || fail "no buildx call: $(<"$calls")"
}

# The macOS service's Docker config must hold "auths" (#381): without it Docker asks the keychain, which sshd cannot unlock.
t_check_macos_docker_config_with_auths_passes() {
    inst_reset
    echo Darwin >"$SERVE_CTL/uname"
    inst install
    inst check
    rm -f "$SERVE_CTL/uname"
    [[ "$out" == *$'\ndocker buildx: found\ndocker config: has auths, so Docker does not ask the keychain\n'* ]] || fail "out=$out"
}

t_check_macos_docker_config_without_auths_fails_and_names_install() {
    inst_reset
    echo Darwin >"$SERVE_CTL/uname"
    inst install
    printf '{}\n' >"$scratch/ihome/docker-config/config.json"
    inst check
    rm -f "$SERVE_CTL/uname"
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out"
    [[ "$out" == *$'\ndocker config: '"$scratch/ihome/docker-config"$'/config.json has no "auths", so Docker may ask the keychain under sshd; run codeo serve install\n'* ]] || fail "out=$out"
    [[ "$(<"$scratch/ihome/docker-config/config.json")" == "{}" ]] || fail "check rewrote the config"
}

t_check_macos_docker_config_missing_file_fails() {
    inst_reset
    echo Darwin >"$SERVE_CTL/uname"
    inst install
    rm -f "$scratch/ihome/docker-config/config.json"
    inst check
    rm -f "$SERVE_CTL/uname"
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out"
    [[ "$out" == *$'\ndocker config: '"$scratch/ihome/docker-config"$'/config.json is missing; run codeo serve install\n'* ]] || fail "out=$out"
    [[ ! -e "$scratch/ihome/docker-config/config.json" ]] || fail "check wrote the config"
}

t_check_macos_no_docker_config_recorded_fails() {
    inst_reset
    echo Darwin >"$SERVE_CTL/uname"
    inst install
    grep -v '^docker_config=' "$scratch/ihome/serve.conf" >"$scratch/conf.new"
    cp "$scratch/conf.new" "$scratch/ihome/serve.conf"
    inst check
    rm -f "$SERVE_CTL/uname"
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out"
    [[ "$out" == *$'\ndocker config: serve.conf records no docker_config; run codeo serve install\n'* ]] || fail "out=$out"
}

t_check_macos_bad_docker_config_value_is_reported_once() {
    inst_reset
    echo Darwin >"$SERVE_CTL/uname"
    inst install
    grep -v '^docker_config=' "$scratch/ihome/serve.conf" >"$scratch/conf.new"
    printf 'docker_config=%s\n' "/bad dir" >>"$scratch/conf.new"
    cp "$scratch/conf.new" "$scratch/ihome/serve.conf"
    inst check
    rm -f "$SERVE_CTL/uname"
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out"
    local line="docker: serve.conf has a bad docker_config; run codeo serve install" n
    n=$(grep -cxF "$line" <<<"$out")
    [[ "$n" == 1 ]] || fail "the line appears $n times: out=$out"
}

t_check_worker_on_macos_gets_the_docker_config_line() {
    worker_fixture box1 AAAAPOOLKEY1
    echo Darwin >"$SERVE_CTL/uname"
    echo 0 >"$SERVE_CTL/buildx_rc"
    mkdir -p "$scratch/wcfg"
    printf '{}\n' >"$scratch/wcfg/config.json"
    printf 'docker_config=%s\n' "$scratch/wcfg" >>"$scratch/ihome/serve.conf"
    inst check
    rm -f "$SERVE_CTL/uname" "$SERVE_CTL/buildx_rc"
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out"
    [[ "$out" == *$'\ndocker config: '"$scratch/wcfg"$'/config.json has no "auths", so Docker may ask the keychain under sshd; run codeo serve uninstall here, then codeo serve remove box1 and codeo serve add on the controller\n'* ]] || fail "out=$out"
}

t_check_linux_prints_no_docker_config_line() {
    inst_reset
    inst install
    inst check
    [[ "$rc" == 0 && "$out" != *"docker config:"* ]] || fail "rc=$rc out=$out"
}

t_check_linux_never_probes_buildx() {
    inst_reset
    inst install
    inst check
    [[ "$out" == *$'\ndocker: answers\n'* ]] || fail "out=$out"
    if grep -q '^docker buildx' "$calls"; then fail "probed buildx: $(<"$calls")"; fi
}

# gh_token_fixture <hosts.yml text>: an installed macOS host whose docker and buildx answer, and a gh config directory holding the text.
gh_token_fixture() {
    inst_reset
    echo Darwin >"$SERVE_CTL/uname"
    inst install
    echo 0 >"$SERVE_CTL/buildx_rc"
    mkdir -p "$scratch/gh"
    printf '%s' "$1" >"$scratch/gh/hosts.yml"
}

gh_token_missing_line() {
    printf "gh token: not in gh's hosts file (%s), so a session under sshd cannot read it; run gh auth login --insecure-storage" "$1"
}

t_check_macos_gh_token_in_hosts_file_passes() {
    gh_token_fixture $'github.com:\n    user: tester\n    oauth_token: gho_abc\n'
    GH_CONFIG_DIR="$scratch/gh" inst check
    rm -f "$SERVE_CTL/uname" "$SERVE_CTL/buildx_rc"
    [[ "$rc" == 0 && "$out" == *$'\ngh token: stored in gh\'s hosts file'* ]] || fail "rc=$rc out=$out"
}

t_check_macos_gh_token_only_in_the_keychain_fails() {
    gh_token_fixture $'github.com:\n    user: tester\n'
    GH_CONFIG_DIR="$scratch/gh" inst check
    rm -f "$SERVE_CTL/uname" "$SERVE_CTL/buildx_rc"
    [[ "$rc" == 1 && "$out" == *$'\n'"$(gh_token_missing_line "$scratch/gh/hosts.yml")"* ]] || fail "rc=$rc out=$out"
}

t_check_macos_gh_token_ignores_gh_token_in_the_terminal() {
    gh_token_fixture ""
    rm -f "$scratch/gh/hosts.yml"
    GH_TOKEN=gho_x GH_CONFIG_DIR="$scratch/gh" inst check
    rm -f "$SERVE_CTL/uname" "$SERVE_CTL/buildx_rc"
    [[ "$rc" == 1 && "$out" == *$'\n'"$(gh_token_missing_line "$scratch/gh/hosts.yml")"* ]] || fail "rc=$rc out=$out"
}

t_check_macos_gh_empty_token_value_fails() {
    gh_token_fixture $'github.com:\n    oauth_token: ""\n'
    GH_CONFIG_DIR="$scratch/gh" inst check
    rm -f "$SERVE_CTL/uname" "$SERVE_CTL/buildx_rc"
    [[ "$rc" == 1 && "$out" == *$'\n'"$(gh_token_missing_line "$scratch/gh/hosts.yml")"* ]] || fail "rc=$rc out=$out"
}

t_check_gh_config_dir_falls_back_to_xdg_then_home() {
    gh_token_fixture ""
    rm -rf "$scratch/gh" "$scratch/xdg" "$scratch/hhome"
    mkdir -p "$scratch/xdg/gh" "$scratch/hhome/.config/gh"
    printf 'github.com:\n    oauth_token: gho_x\n' >"$scratch/xdg/gh/hosts.yml"
    GH_CONFIG_DIR="" XDG_CONFIG_HOME="$scratch/xdg" HOME="$scratch/hhome" inst check
    [[ "$rc" == 0 && "$out" == *$'\ngh token: stored in gh\'s hosts file'* ]] || { rm -f "$SERVE_CTL/uname" "$SERVE_CTL/buildx_rc"; fail "xdg: rc=$rc out=$out"; }
    GH_CONFIG_DIR="" XDG_CONFIG_HOME="$scratch/xdg-none" HOME="$scratch/hhome" inst check
    [[ "$rc" == 1 && "$out" == *$'\n'"$(gh_token_missing_line "$scratch/xdg-none/gh/hosts.yml")"* ]] || { rm -f "$SERVE_CTL/uname" "$SERVE_CTL/buildx_rc"; fail "xdg-none: rc=$rc out=$out"; }
    printf 'github.com:\n    oauth_token: gho_x\n' >"$scratch/hhome/.config/gh/hosts.yml"
    GH_CONFIG_DIR="" XDG_CONFIG_HOME="" HOME="$scratch/hhome" inst check
    rm -f "$SERVE_CTL/uname" "$SERVE_CTL/buildx_rc"
    [[ "$rc" == 0 && "$out" == *$'\ngh token: stored in gh\'s hosts file'* ]] || fail "home: rc=$rc out=$out"
}

t_check_linux_does_not_look_at_gh_hosts() {
    inst_reset
    inst install
    mkdir -p "$scratch/gh"
    GH_CONFIG_DIR="$scratch/gh" inst check
    [[ "$rc" == 0 && "$out" != *"gh token:"* ]] || fail "rc=$rc out=$out"
}

t_check_worker_on_macos_gets_the_gh_token_line() {
    worker_fixture box1 AAAAPOOLKEY1
    echo Darwin >"$SERVE_CTL/uname"
    echo 0 >"$SERVE_CTL/buildx_rc"
    mkdir -p "$scratch/gh"
    GH_CONFIG_DIR="$scratch/gh" inst check
    rm -f "$SERVE_CTL/uname" "$SERVE_CTL/buildx_rc"
    [[ "$rc" == 1 && "$out" == *$'\n'"$(gh_token_missing_line "$scratch/gh/hosts.yml")"* ]] || fail "rc=$rc out=$out"
}

t_check_worker_runs_the_docker_probe_with_its_own_fix() {
    worker_fixture box1 AAAAPOOLKEY1
    echo 1 >"$SERVE_CTL/docker_info_rc"
    echo "Cannot connect to the Docker daemon" >"$SERVE_CTL/docker_info_err"
    inst check
    rm -f "$SERVE_CTL/docker_info_rc" "$SERVE_CTL/docker_info_err"
    [[ "$rc" == 1 && "$out" == *$'\ndocker: Docker does not answer'* ]] || fail "rc=$rc out=$out"
    if grep -q -e 'docker volume' -e 'docker run' -e 'docker inspect' "$calls"; then fail "worker used docker: $(<"$calls")"; fi
    if docker_in_system_path; then
        echo "skip t_check_worker_runs_the_docker_probe_with_its_own_fix (not-found half): a real docker sits in a system directory, so the not-found branch cannot be reached" >&2
        return 0
    fi
    conf_set path /nonexistent-codeo-dir
    inst check
    [[ "$rc" == 1 && "$out" == *"docker: not found on the service's PATH ("*"); run codeo serve uninstall here, then codeo serve remove box1 and codeo serve add on the controller" ]] || fail "rc=$rc out=$out"
}

# bad_recorded_value <key> <value>: serve.conf records a value the service itself refuses; check reports it and runs no docker.
bad_recorded_value() {
    inst_reset
    inst install
    conf_set path "$scratch/bin"
    conf_set "$1" "$2"
    inst check
    [[ "$rc" == 1 ]] || fail "$1: rc=$rc out=$out"
    [[ "$out" == *$'\n'"docker: serve.conf has a bad $1; run codeo serve install"$'\n'* ]] || fail "$1: out=$out"
    [[ "$out" != *"docker: answers"* ]] || fail "$1: answered: $out"
    if grep -q '^docker info' "$calls"; then fail "$1: ran docker info: $(<"$calls")"; fi
}

t_check_docker_refuses_a_bad_recorded_path() {
    bad_recorded_value path "/bad dir"
}

t_check_docker_refuses_a_bad_recorded_docker_host() {
    bad_recorded_value docker_host "-unix:///h/d.sock"
}

t_check_docker_refuses_a_bad_recorded_docker_config() {
    bad_recorded_value docker_config "/h/docker config"
}

t_check_docker_does_not_inherit_the_terminals_docker_variables() {
    inst_reset
    inst install
    DOCKER_CONTEXT=terminal-ctx DOCKER_TLS_VERIFY=1 DOCKER_CERT_PATH=/terminal/certs inst check
    [[ "$rc" == 0 && "$out" == *$'\ndocker: answers\n'* ]] || fail "rc=$rc out=$out"
    [[ "$(grep -A2 '^docker info$' "$calls")" == *"docker_env2 CONTEXT=unset TLS=unset CERT=unset" ]] || fail "docker info saw the terminal's variables: $(<"$calls")"
}

t_check_without_serve_conf_skips_the_docker_probe() {
    inst_reset
    inst check
    [[ "$out" != *"docker:"* ]] || fail "out=$out"
    if grep -q '^docker info' "$calls"; then fail "ran docker info: $(<"$calls")"; fi
}

t_install_writes_one_restricted_line() {
    inst_reset
    inst install
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    local ak="$scratch/ssh/authorized_keys" n want conf="$scratch/ihome/serve.conf"
    n=$(grep -c 'codeo-serve$' "$ak" || true)
    [[ "$n" == 1 ]] || fail "want one line, got $n"
    want="restrict,command=\"CODEO_SERVE_HOME=$scratch/ihome bash $serve request\" ssh-ed25519 AAAAFAKEPUB1 codeo-serve"
    [[ "$(<"$ak")" == "$want" ]] || fail "line is: $(<"$ak")"
    [[ "$(mode_of "$ak")" == 600 && "$(mode_of "$scratch/ssh")" == 700 ]] || fail "modes: $(mode_of "$ak") $(mode_of "$scratch/ssh")"
    [[ "$(mode_of "$scratch/ihome/serve.conf")" == 600 && "$(mode_of "$scratch/ihome/serve.known_hosts")" == 600 ]] ||
        fail "serve file modes: conf=$(mode_of "$scratch/ihome/serve.conf") kh=$(mode_of "$scratch/ihome/serve.known_hosts")"
    grep -qx 'repo_url=https://example.invalid/codeo.git' "$conf" || fail "no repo_url: $(<"$conf")"
    grep -qx "container_script=$repo/.devcontainer/codeo-container.sh" "$conf" || fail "no container_script: $(<"$conf")"
    { grep -qx "user=$(id -un)" "$conf" && grep -qx 'port=22' "$conf"; } || fail "no user or port: $(<"$conf")"
    grep -q '^docker run --rm -i .*-v codeo-serve-tester-9bba5c53'"$vsuf"':/d --entrypoint bash ubuntu:26\.04@sha256:' "$calls" || fail "no pinned utility volume write: $(<"$calls")"
    grep -q 'BEGIN OPENSSH' "$SERVE_CTL/run_stdin" || fail "the key did not travel on stdin"
    grep -q 'AAAAHOSTKEY' "$SERVE_CTL/run_stdin" || fail "no host key on stdin"
    [[ ! -e "$scratch/ssh/id_ed25519" ]] || fail "private key left in the ssh directory"
}

t_install_chowns_to_the_images_uid() {
    inst_reset
    echo 1234 >"$SERVE_CTL/uid"
    inst install
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(sed -n 5p "$SERVE_CTL/run_stdin")" == 1234 ]] || fail "uid line: $(head -6 "$SERVE_CTL/run_stdin")"
    grep -q 'chown "\$uid:\$uid"' "$calls" || fail "the script does not chown to the uid: $(<"$calls")"
    ! grep -q 'chown 1000:1000 /d /d/id_ed25519' "$calls" || fail "a fixed owner remains"
    inst_reset
    echo x >"$SERVE_CTL/uid"
    inst install
    [[ "$(sed -n 5p "$SERVE_CTL/run_stdin")" == 1000 ]] || fail "non-digit uid: $(head -6 "$SERVE_CTL/run_stdin")"
    rm -f "$SERVE_CTL/uid"
}

t_the_key_line_is_restricted_and_has_nothing_else() {
    inst_reset
    inst install
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    local ak="$scratch/ssh/authorized_keys" line want_re
    [[ -f "$ak" ]] || {
        fail "no authorized_keys written"
        return
    }
    [[ "$(wc -l <"$ak" | tr -d ' ')" == 1 ]] || fail "not exactly one line: $(<"$ak")"
    line=$(head -n 1 "$ak")
    # restrict is the whole option set besides command: no from=, no no-pty, nothing else.
    want_re='^restrict,command="CODEO_SERVE_HOME='"$scratch"'/ihome bash '"$serve"' request" ssh-ed25519 [A-Za-z0-9+/=]+ codeo-serve$'
    [[ "$line" =~ $want_re ]] || fail "the key line is not the restricted forced command: $line"
    inst install
    [[ "$(wc -l <"$ak" | tr -d ' ')" == 1 ]] || fail "a second install wrote a second line: $(<"$ak")"
}

t_default_home_keeps_the_volume_name() {
    inst_reset
    local h="$scratch/defhome"
    mkdir -p "$h/codeo"
    : >"$calls"
    rc=0
    env -u CODEO_SERVE_HOME -u CODEO_HOME HOME="$h" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$scratch/bin:$PATH" \
        "$bash_abs" "$serve" install >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$(<"$scratch/err")"
    grep -q '^docker run --rm -i .* -v codeo-serve-tester-9bba5c53:/d ' "$calls" || fail "default home renamed the volume: $(<"$calls")"
}

# inst_home <home> <subcommand>: inst with CODEO_SERVE_HOME unset and CODEO_HOME set to <home>.
inst_home() {
    : >"$calls"
    rc=0
    env -u CODEO_SERVE_HOME CODEO_HOME="$1" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$scratch/bin:$PATH" \
        "$bash_abs" "$serve" "$2" >"$scratch/out" 2>"$scratch/err" || rc=$?
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
}

t_a_second_codeo_home_gets_its_own_volume() {
    inst_reset
    mkdir -p "$scratch/a" "$scratch/b"
    local va vb ka
    inst_home "$scratch/a" install
    [[ "$rc" == 0 ]] || fail "a: rc=$rc err=$err"
    va=$(grep '^docker run --rm -i ' "$calls" | sed -n '1s/.* -v \(codeo-serve-tester-9bba5c53[^: ]*\):\/d .*/\1/p')
    ka=$(<"$scratch/ssh/authorized_keys")
    inst_home "$scratch/b" install
    [[ "$rc" == 0 ]] || fail "b: rc=$rc err=$err"
    vb=$(grep '^docker run --rm -i ' "$calls" | sed -n '1s/.* -v \(codeo-serve-tester-9bba5c53[^: ]*\):\/d .*/\1/p')
    [[ "$va" =~ ^codeo-serve-tester-9bba5c53-[0-9a-f]{8}$ ]] || fail "a volume: $va"
    [[ "$vb" =~ ^codeo-serve-tester-9bba5c53-[0-9a-f]{8}$ ]] || fail "b volume: $vb"
    [[ "$va" != "$vb" ]] || fail "both installs use $va"
    grep -qxF "$ka" "$scratch/ssh/authorized_keys" || fail "the second install touched the first line: $(<"$scratch/ssh/authorized_keys")"
    inst_home "$scratch/a" check
    [[ "$out" == *"volume $va: "* ]] || fail "a check: $out"
    inst_home "$scratch/b" check
    [[ "$out" == *"volume $vb: "* ]] || fail "b check: $out"
}

t_a_missing_hash_tool_refuses_a_non_default_home() {
    inst_reset
    local nodocker t home_before
    nodocker="$scratch/nohash"
    rm -rf "$nodocker"
    mkdir -p "$nodocker"
    for t in "$scratch/bin"/*; do ln -s "$t" "$nodocker/${t##*/}"; done
    for t in bash dirname basename mktemp rm cat tail head mv cp chmod id env sleep tr grep sed awk date mkdir ln touch printf cut sort wc tee readlink kill ps ls find sh hostname; do
        if [[ ! -e "$nodocker/$t" ]] && command -v "$t" >/dev/null 2>&1; then ln -s "$(command -v "$t")" "$nodocker/$t"; fi
    done
    rm -f "$nodocker/shasum" "$nodocker/sha256sum"
    : >"$calls"
    rc=0
    env -u CODEO_SERVE_HOME CODEO_HOME="$scratch/a" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$nodocker" "$bash_abs" "$serve" install >"$scratch/out" 2>"$scratch/err" || rc=$?
    err=$(<"$scratch/err")
    [[ "$rc" != 0 ]] || fail "install went on without a hash tool"
    [[ "$err" == *"need sha256sum or shasum"* || "$err" == *"need shasum or sha256sum"* ]] || fail "no refusal text: $err"
    ! grep -q '^docker run' "$calls" || fail "a volume was written: $(<"$calls")"
}

t_install_is_idempotent() {
    inst_reset
    inst install
    local before after
    before=$(cat "$scratch/ssh/authorized_keys" "$scratch/ihome/serve.conf")
    inst install
    after=$(cat "$scratch/ssh/authorized_keys" "$scratch/ihome/serve.conf")
    [[ "$rc" == 0 && "$before" == "$after" ]] || fail "second install changed things (rc=$rc): $after"
    [[ "$(grep -c codeo-serve "$scratch/ssh/authorized_keys")" == 1 ]] || fail "line added twice"
}

t_install_key_not_in_arguments() {
    inst_reset
    inst install
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    if grep -q 'BEGIN OPENSSH\|FAKEKEY' "$calls"; then fail "key in a call: $(<"$calls")"; fi
    if grep -q 'BEGIN OPENSSH\|FAKEKEY' "$scratch/out" "$scratch/err"; then fail "key in the output"; fi
}

t_install_and_check_use_the_legacy_home_image() {
    inst_reset
    rm -f "$SERVE_CTL/image"
    : >"$SERVE_CTL/legacy_image"
    inst install
    [[ "$rc" == 0 && "$out" == "serve: installed" ]] || fail "install: rc=$rc out=$out err=$err"
    grep -q "docker run --rm --entrypoint id codeo-dev:codeo-home -u dev" "$calls" || fail "the legacy image uid was not read: $(<"$calls")"
    grep -q -- "-v codeo-serve-tester-9bba5c53$vsuf:/d --entrypoint bash ubuntu:26.04@sha256:" "$calls" || fail "volume write did not use pinned utility image: $(<"$calls")"
    inst check
    [[ "$rc" == 0 ]] || fail "check: rc=$rc out=$out err=$err"
}

t_install_needs_home_image() {
    inst_reset
    rm -f "$SERVE_CTL/image"
    # Volume write uses the minimal digest-pinned utility image, so install works even before the home image is built.
    inst install
    [[ "$rc" == 0 && "$out" == "serve: installed" ]] || fail "rc=$rc out=$out err=$err"
    grep -q -- "-v codeo-serve-tester-9bba5c53$vsuf:/d --entrypoint bash ubuntu:26.04@sha256:" "$calls" || fail "volume write did not use pinned utility image: $(<"$calls")"
    ! grep -q -- "-v codeo-serve-tester-9bba5c53$vsuf:/d.*codeo-dev:" "$calls" || fail "volume write used project home image: $(<"$calls")"
}

t_install_needs_host_key() {
    inst_reset
    rm "$scratch/hostkey.pub"
    inst install
    [[ "$rc" != 0 && "$err" == "serve: "* && "$err" != *$'\n'* ]] || fail "no host key: rc=$rc err=$err"
    [[ ! -e "$scratch/ssh/authorized_keys" ]] || fail "wrote authorized_keys"
}

t_uninstall_removes_only_its_line() {
    inst_reset
    mkdir -p "$scratch/ssh"
    printf 'ssh-rsa AAAAOTHER me@laptop\nrestrict,command="bash /x/other.sh" ssh-ed25519 AAAAZ other-tool\ncommand="echo hi" ssh-ed25519 AAAA other codeo-serve\n' >"$scratch/ssh/authorized_keys"
    inst install
    inst uninstall
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(<"$scratch/ssh/authorized_keys")" == $'ssh-rsa AAAAOTHER me@laptop\nrestrict,command="bash /x/other.sh" ssh-ed25519 AAAAZ other-tool\ncommand="echo hi" ssh-ed25519 AAAA other codeo-serve' ]] || fail "authorized_keys: $(<"$scratch/ssh/authorized_keys")"
    grep -q '^docker volume rm codeo-serve-tester-9bba5c53'"$vsuf"'$' "$calls" || fail "no volume rm: $(<"$calls")"
}

# The refused-volume cases: a container (the home container) still uses the volume, so `docker volume rm`
# is refused (rm_refused). Uninstall must still leave no private key: it empties the volume.
t_uninstall_empties_a_volume_that_is_in_use() {
    inst_reset
    rm -f "$SERVE_CTL/rm_refused" "$SERVE_CTL/run_fails"
    inst install
    : >"$SERVE_CTL/rm_refused"
    inst uninstall
    rm -f "$SERVE_CTL/rm_refused"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$out" == *"serve: the volume codeo-serve-tester-9bba5c53$vsuf is still used by a container and has been emptied; remove it with 'docker volume rm codeo-serve-tester-9bba5c53$vsuf' after removing the home container"* ]] || fail "no emptied line: $out"
    [[ ! -e "$scratch/ihome/serve.conf" ]] || fail "serve.conf is still there"
    [[ ! -s "$scratch/ssh/authorized_keys" ]] || fail "the line is still there: $(<"$scratch/ssh/authorized_keys")"
    local run_line
    run_line=$(grep '^docker run' "$calls" || true)
    [[ -n "$run_line" ]] || fail "the volume was not emptied: $(<"$calls")"
    [[ "$run_line" == *id_ed25519* && "$run_line" == *known_hosts* && "$run_line" == *client.conf* ]] || fail "the writer does not name the three files: $run_line"
    [[ "$run_line" != *PRIVATE* && "$run_line" != *"start "* && "$run_line" != *SSH_ORIGINAL_COMMAND* && "$run_line" != *"$scratch"* && "$run_line" != *example.invalid* ]] || fail "request or key material in the arguments: $run_line"
}

t_uninstall_removes_the_volume_when_unused() {
    inst_reset
    rm -f "$SERVE_CTL/rm_refused" "$SERVE_CTL/run_fails"
    inst install
    inst uninstall
    [[ "$rc" == 0 && "$out" == "serve: uninstalled" ]] || fail "rc=$rc out=$out err=$err"
    [[ ! -e "$SERVE_CTL/volume" ]] || fail "volume still there"
    [[ ! -e "$scratch/ihome/serve.conf" ]] || fail "serve.conf is still there"
    ! grep -q '^docker run' "$calls" || fail "emptied a volume that was removed: $(<"$calls")"
}

t_uninstall_warns_when_the_key_may_remain() {
    inst_reset
    rm -f "$SERVE_CTL/rm_refused" "$SERVE_CTL/run_fails"
    inst install
    : >"$SERVE_CTL/rm_refused"
    : >"$SERVE_CTL/run_fails"
    inst uninstall
    rm -f "$SERVE_CTL/rm_refused" "$SERVE_CTL/run_fails"
    [[ "$rc" != 0 && "$err" == "serve: "*"key may still be on the volume"* ]] || fail "rc=$rc err=$err"
}

t_a_trailing_slash_names_the_same_volume() {
    local d
    inst_reset
    inst check
    d=$out
    CODEO_SERVE_HOME="$scratch/ihome/" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$scratch/bin:$PATH" \
        "$bash_abs" "$serve" check >"$scratch/out" 2>/dev/null || true
    [[ "$(<"$scratch/out")" == *"volume codeo-serve-tester-9bba5c53$vsuf: "* ]] || fail "slash, non-default: $(<"$scratch/out")"
    # both standard default homes (~/<codename> and ~/.local/share/<codename>), with and without a slash, have no suffix
    local thome=$scratch/thome
    mkdir -p "$thome"
    for h in "$thome/codeo" "$thome/codeo/" "$thome/codeo//" "$thome/.local/share/codeo" "$thome/.local/share/codeo/" "$thome/.local/share/codeo//"; do
        HOME="$thome" CODEO_SERVE_HOME="$h" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
            CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$scratch/bin:$PATH" \
            "$bash_abs" "$serve" check >"$scratch/out" 2>/dev/null || true
        [[ "$(<"$scratch/out")" == *"volume codeo-serve-tester-9bba5c53: "* ]] || fail "default $h: $(<"$scratch/out")"
    done
}

t_serve_default_home_xdg_and_legacy_precedence() {
    local fh=$scratch/fh xdg=$scratch/xdg vol
    # 1. Fresh host: uses ~/.local/share/codeo with unsuffixed volume and never creates ~/codeo.
    inst_reset
    : >"$calls"
    rm -rf "$fh" "$xdg"
    mkdir -p "$fh" "$xdg"
    env -u CODEO_SERVE_HOME -u CODEO_HOME -u XDG_DATA_HOME HOME="$fh" CODEO_SSH_DIR="$scratch/ssh" \
        CODEO_SSHD_KEY="$scratch/hostkey.pub" CODEO_REPO_URL=https://example.invalid/codeo.git \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" install >"$scratch/out" 2>&1 || fail "fresh install: $(<"$scratch/out")"
    [[ -f "$fh/.local/share/codeo/serve.conf" ]] || fail "fresh: serve.conf not in ~/.local/share/codeo"
    [[ ! -e "$fh/codeo" ]] || fail "fresh: ~/codeo was created"
    grep -qF "CODEO_SERVE_HOME=$fh/.local/share/codeo " "$scratch/ssh/authorized_keys" || fail "fresh forced command: $(<"$scratch/ssh/authorized_keys")"
    grep -q '^docker run --rm -i .* -v codeo-serve-tester-9bba5c53:/d ' "$calls" || fail "fresh volume: $(<"$calls")"

    # 2. Git clone at ~/codeo: falls through to ~/.local/share/codeo (or XDG_DATA_HOME/codeo) without error.
    inst_reset
    : >"$calls"
    rm -rf "$fh" "$xdg"
    mkdir -p "$fh/codeo/.git" "$xdg"
    env -u CODEO_SERVE_HOME -u CODEO_HOME HOME="$fh" XDG_DATA_HOME="$xdg" CODEO_SSH_DIR="$scratch/ssh" \
        CODEO_SSHD_KEY="$scratch/hostkey.pub" CODEO_REPO_URL=https://example.invalid/codeo.git \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" install >"$scratch/out" 2>&1 || fail "xdg install: $(<"$scratch/out")"
    [[ -f "$xdg/codeo/serve.conf" ]] || fail "xdg: serve.conf not in XDG_DATA_HOME/codeo"
    [[ ! -e "$fh/codeo/serve.conf" ]] || fail "xdg: wrote into git clone ~/codeo"
    vol=$(grep '^docker run --rm -i ' "$calls" | sed -n '1s/.* -v \(codeo-serve-tester-9bba5c53[^: ]*\):\/d .*/\1/p')
    [[ "$vol" =~ ^codeo-serve-tester-9bba5c53-[0-9a-f]{8}$ ]] || fail "xdg custom volume: $vol"

    # 3. Legacy ~/codeo (existing dir without .git): keeps ~/codeo and unsuffixed volume even with XDG_DATA_HOME set.
    inst_reset
    : >"$calls"
    rm -rf "$fh" "$xdg"
    mkdir -p "$fh/codeo" "$xdg"
    env -u CODEO_SERVE_HOME -u CODEO_HOME HOME="$fh" XDG_DATA_HOME="$xdg" CODEO_SSH_DIR="$scratch/ssh" \
        CODEO_SSHD_KEY="$scratch/hostkey.pub" CODEO_REPO_URL=https://example.invalid/codeo.git \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" install >"$scratch/out" 2>&1 || fail "legacy install: $(<"$scratch/out")"
    [[ -f "$fh/codeo/serve.conf" ]] || fail "legacy: serve.conf not in ~/codeo"
    [[ ! -e "$xdg/codeo" ]] || fail "legacy: wrote XDG_DATA_HOME/codeo"
    grep -q '^docker run --rm -i .* -v codeo-serve-tester-9bba5c53:/d ' "$calls" || fail "legacy volume: $(<"$calls")"
}

t_check_reports_missing_parts() {
    inst_reset
    inst check
    [[ "$rc" == 1 ]] || fail "empty: rc=$rc"
    [[ "$out" == $'platform: linux\nrole: unconfigured\nauthorized_keys line: missing\nserve.conf: missing\nvolume codeo-serve-tester-9bba5c53'"$vsuf"$': missing\nhome container: not found' ]] || fail "empty: $out"
    inst install
    inst check
    [[ "$rc" == 0 ]] || fail "installed: rc=$rc out=$out"
    [[ "$out" == $'platform: linux\nrole: controller\nauthorized_keys line: present\nserve.conf: present\ndocker: answers\nvolume codeo-serve-tester-9bba5c53'"$vsuf"$': present\nhome container: not found' ]] || fail "installed: $out"
    rm "$SERVE_CTL/volume"
    inst check
    [[ "$rc" == 1 && "$out" == *"volume codeo-serve-tester-9bba5c53$vsuf: missing"$'\n'"home container: not found" ]] || fail "no volume: rc=$rc out=$out"
}

t_check_reports_the_home_container_mount() {
    inst_reset
    inst install
    echo "codeo-gh-tester-9bba5c53 codeo-serve-tester-9bba5c53$vsuf " >"$SERVE_CTL/state"
    inst check
    [[ "$rc" == 0 && "$out" == *$'\n'"home container codeo-tester-9bba5c53-home: mounts codeo-serve-tester-9bba5c53$vsuf" ]] || fail "mounted: rc=$rc out=$out"
    grep -q "^docker inspect --format {{range .Mounts}}{{.Name}} {{end}} codeo-tester-9bba5c53-home\$" "$calls" || fail "no mounts inspect: $(<"$calls")"
    echo "codeo-gh-tester-9bba5c53 " >"$SERVE_CTL/state"
    inst check
    [[ "$rc" == 1 && "$out" == *$'\n'"home container codeo-tester-9bba5c53-home: does not mount codeo-serve-tester-9bba5c53$vsuf; run codeo home --rebuild" ]] || fail "unmounted: rc=$rc out=$out"
    rm -f "$SERVE_CTL/state"
}

t_request_accepts_the_installed_conf() {
    inst_reset
    inst install
    local saved=$serve_home
    serve_home="$scratch/ihome"
    echo 2 >"$SERVE_CTL/lsremote_rc"
    req "start 5 feat/5-x"
    serve_home=$saved
    [[ "$rc" == 2 && "$err" == "serve: refused: branch is not on origin" ]] || fail "rc=$rc err=$err"
}

t_install_known_hosts_plain_for_22() {
    inst_reset
    inst install
    [[ "$(sed -n 3,4p "$SERVE_CTL/run_stdin")" == $'host.docker.internal\nssh-ed25519 AAAAHOSTKEY' ]] || fail "stdin: $(head -n 4 "$SERVE_CTL/run_stdin")"
}

t_install_known_hosts_bracketed_for_other_port() {
    inst_reset
    CODEO_SERVE_PORT=2222 inst install
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(sed -n 2,4p "$SERVE_CTL/run_stdin")" == $'2222\n[host.docker.internal]:2222\nssh-ed25519 AAAAHOSTKEY' ]] || fail "stdin: $(head -n 4 "$SERVE_CTL/run_stdin")"
    grep -qx 'port=2222' "$scratch/ihome/serve.conf" || fail "serve.conf port"
}

t_install_line_present_volume_gone_regenerates_once() {
    inst_reset
    inst install
    local ak="$scratch/ssh/authorized_keys" old new
    old=$(<"$ak")
    rm "$SERVE_CTL/volume"
    rm -f "$SERVE_CTL/run_stdin"
    inst install
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    new=$(<"$ak")
    [[ "$(grep -c 'codeo-serve$' "$ak")" == 1 ]] || fail "not exactly one line: $new"
    [[ "$new" != "$old" && "$new" == *AAAAFAKEPUB2* ]] || fail "key blob not renewed: $new"
    [[ -f "$SERVE_CTL/volume" && -s "$SERVE_CTL/run_stdin" ]] || fail "volume not written again"
}


# installed_command <authorized_keys>: the forced command of the installed line, with the baked variable.
installed_command() {
    sed -n 's/^restrict,command="\([^"]*\)" .*/\1/p' "$1" | head -n 1
}

t_request_finds_conf_through_the_baked_home() {
    inst_reset
    local home="$scratch/other-home"
    mkdir -p "$home"
    rc=0
    env -u CODEO_SERVE_HOME CODEO_HOME="$home" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$scratch/bin:$PATH" \
        "$bash_abs" "$serve" install >/dev/null 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 && -f "$home/serve.conf" ]] || fail "install: rc=$rc $(<"$scratch/err")"
    local cmd var c
    cmd=$(installed_command "$scratch/ssh/authorized_keys")
    [[ "$cmd" == "CODEO_SERVE_HOME=$home bash $serve request" ]] || fail "command: $cmd"
    var=${cmd%% *}
    edit_in_place "s#^container_script=.*#container_script=$scratch/home/codeo-container.sh#" "$home/serve.conf"
    : >"$SERVE_CTL/lock"
    for c in ping "status 5" "start 5 feat/5-x"; do
        : >"$calls"
        rc=0
        env -i "$var" STUB_LOGIN=tester SSH_ORIGINAL_COMMAND="$c" SERVE_CALLS="$calls" SERVE_CTL="$SERVE_CTL" PATH="$scratch/bin:$mirror" CODEO_SERVE_LOCK_TRIES=2 CODEO_SERVE_LOCK_SLEEP=0 \
            "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
        [[ "$rc" == 0 ]] || fail "'$c' under env -i: rc=$rc err=$(<"$scratch/err")"
    done
    grep -q '^codeo-container.sh issue 5 feat/5-x --login-from-serve$' "$calls" || fail "start did not reach the container script: $(<"$calls")"
}

t_install_rejects_a_serve_home_that_cannot_go_in_a_command() {
    inst_reset
    rc=0
    CODEO_SERVE_HOME='/tmp/a b"c' CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" PATH="$scratch/bin:$PATH" \
        "$bash_abs" "$serve" install >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" != 0 && ! -e "$scratch/ssh/authorized_keys" ]] || fail "rc=$rc: wrote a line for an unusable home"
}

# inst_as <home> <script> <subcommand>: run a copy of the service at another path with another serve home.
inst_as() {
    rc=0
    CODEO_SERVE_HOME="$1" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$scratch/bin:$PATH" \
        "$bash_abs" "$2" "$3" >"$scratch/out" 2>"$scratch/err" || rc=$?
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
}

t_two_projects_do_not_break_each_other() {
    inst_reset
    local d2="$scratch/proj2/.devcontainer" ak="$scratch/ssh/authorized_keys" first
    mkdir -p "$d2" "$scratch/home2"
    cp "$serve" "$d2/codeo-serve.sh"
    cp "$repo/.devcontainer/codeo-pool.sh" "$d2/codeo-pool.sh"
    cp "$scratch/home/codeo-container.sh" "$d2/codeo-container.sh"
    inst install
    first=$(<"$ak")
    rm -f "$SERVE_CTL/volume"
    inst_as "$scratch/home2" "$d2/codeo-serve.sh" install
    [[ "$rc" == 0 && "$out" == "serve: installed" ]] || fail "second install: rc=$rc out=$out err=$err"
    [[ "$(grep -c 'codeo-serve$' "$ak")" == 2 ]] || fail "want two lines: $(<"$ak")"
    [[ "$(head -n 1 "$ak")" == "$first" ]] || fail "first line changed: $(<"$ak")"
    inst_as "$scratch/home2" "$d2/codeo-serve.sh" uninstall
    [[ "$rc" == 0 && "$(<"$ak")" == "$first" ]] || fail "second uninstall touched the first line: rc=$rc $(<"$ak")"
    inst_as "$scratch/home2" "$d2/codeo-serve.sh" check
    [[ "$out" == "platform: linux"$'\n'"role: unconfigured"$'\n'"authorized_keys line: missing"* ]] || fail "second check: $out"
    inst check
    [[ "$out" == "platform: linux"$'\n'"role: controller"$'\n'"authorized_keys line: present"* ]] || fail "first check: $out"
}

t_install_needs_the_pool_script_before_any_change() {
    inst_reset
    local d2="$scratch/nopool/.devcontainer"
    mkdir -p "$d2"
    cp "$serve" "$d2/codeo-serve.sh"
    inst_as "$scratch/home2" "$d2/codeo-serve.sh" install
    [[ "$rc" != 0 && "$err" == *"codeo-pool.sh is missing beside this script"* ]] || fail "rc=$rc err=$err"
    [[ ! -e "$scratch/ssh/authorized_keys" && ! -e "$scratch/home2/serve.conf" && ! -e "$SERVE_CTL/volume" ]] || fail "install changed something before it refused"
}

t_install_saves_known_hosts_and_syncs_the_pool() { # a lone install lists no local line
    inst_reset
    inst install
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$(<"$scratch/ihome/serve.known_hosts")" == "host.docker.internal ssh-ed25519 AAAAHOSTKEY" ]] || fail "serve.known_hosts: $(cat "$scratch/ihome/serve.known_hosts" 2>&1)"
    [[ "$(<"$SERVE_CTL/sync_stdin")" == $'0\nhost.docker.internal ssh-ed25519 AAAAHOSTKEY' ]] || fail "sync stdin: $(cat "$SERVE_CTL/sync_stdin" 2>&1)"
}

t_start_survives_a_lost_client() {
    : >"$SERVE_CTL/lock"
    : >"$SERVE_CTL/slow"
    echo "first line" >"$SERVE_CTL/container_out"
    : >"$calls"
    SSH_ORIGINAL_COMMAND="start 5 feat/5-x" CODEO_SERVE_HOME="$serve_home" CODEO_SERVE_LOCK_TRIES=3 CODEO_SERVE_LOCK_SLEEP=0 \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request 2>/dev/null | head -n 1 >"$scratch/out" || true
    [[ "$(<"$scratch/out")" == "first line" ]] || fail "first line not relayed: $(<"$scratch/out")"
    [[ -f "$SERVE_CTL/finished" ]] || fail "the container script did not run to completion after the client left"
}

t_start_prints_output_then_started_and_failure_line() {
    : >"$SERVE_CTL/lock"
    echo "progress" >"$SERVE_CTL/container_out"
    req "start 5 feat/5-x"
    [[ "$rc" == 0 && "$out" == $'progress\nserve: started codeo-tester-9bba5c53-5' ]] || fail "rc=$rc out=$out"
    printf 'one\ntwo\n' >"$SERVE_CTL/container_out"
    echo 3 >"$SERVE_CTL/container_rc"
    req "start 5 feat/5-x"
    [[ "$rc" == 1 && "$out" == $'one\ntwo' && "$err" == "serve: failed: two" ]] || fail "rc=$rc out=$out err=$err"
}

t_start_redacts_tokens_headers_and_pem_keys_in_output() {
    : >"$SERVE_CTL/lock"
    cat >"$SERVE_CTL/container_out" <<'EOF'
clone https://alice:SUPERSECRET@example.test/repo.git
token ghp_abcdefghijklmnopqrstuvwxyz0123456789
Authorization: Bearer secret-bearer-token-999
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAABG5vbmU=
-----END OPENSSH PRIVATE KEY-----
done
EOF
    req "start 5 feat/5-x"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$out" != *SUPERSECRET* && "$out" != *ghp_abcdefghijklmnopqrstuvwxyz0123456789* && "$out" != *secret-bearer-token-999* && "$out" != *b3BlbnNzaC1rZXktdjE* ]] ||
        fail "secret leaked in serve output: $out"
    [[ "$out" == *"<redacted>"* && "$out" == *"done"* ]] || fail "missing redaction marker or trailing line: $out"
}

t_check_and_install_see_an_emptied_volume() {
    inst_reset
    inst install
    : >"$SERVE_CTL/volume"
    inst check
    [[ "$rc" == 1 && "$out" == *"volume codeo-serve-tester-9bba5c53$vsuf: missing"$'\n'"home container: not found" ]] || fail "emptied volume: rc=$rc out=$out"
    rm -f "$SERVE_CTL/run_stdin"
    inst install
    [[ "$out" == "serve: installed" && -s "$SERVE_CTL/run_stdin" ]] || fail "install did not refill: out=$out"
    grep -qE '^docker run --rm -v codeo-serve-tester-9bba5c53'"$vsuf"':/d:ro --entrypoint bash ubuntu:26\.04@sha256:[0-9a-f]{64} -c test -s /d/client\.conf && test -s /d/id_ed25519$' "$calls" || fail "no read-only check: $(<"$calls")"
}

t_drop_line_keeps_mode_and_other_lines() {
    inst_reset
    mkdir -p "$scratch/ssh"
    printf 'ssh-rsa AAAAOTHER me@laptop\n' >"$scratch/ssh/authorized_keys"
    chmod 600 "$scratch/ssh/authorized_keys"
    inst install
    local ino
    ino=$(inode_of "$scratch/ssh/authorized_keys")
    inst uninstall
    [[ "$(mode_of "$scratch/ssh/authorized_keys")" == 600 ]] || fail "mode: $(mode_of "$scratch/ssh/authorized_keys")"
    [[ "$(<"$scratch/ssh/authorized_keys")" == "ssh-rsa AAAAOTHER me@laptop" ]] || fail "content"
    [[ "$(inode_of "$scratch/ssh/authorized_keys")" != "$ino" ]] || fail "rewritten in place, not replaced"
    [[ "$(ls "$scratch/ssh")" == authorized_keys ]] || fail "temporary file left: $(ls "$scratch/ssh")"
}

# mode_of <path>: the octal permission bits of a path, on GNU (stat -c) or BSD (stat -f; GNU's -f is a different, successful query).
mode_of() {
    stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"
}

# inode_of <path>: the inode number, on GNU (stat -c) or BSD (stat -f).
inode_of() {
    stat -c %i "$1" 2>/dev/null || stat -f %i "$1"
}

t_drop_line_keeps_a_symlinked_authorized_keys() {
    inst_reset
    mkdir -p "$scratch/ssh" "$scratch/dotfiles"
    printf 'ssh-rsa AAAAOTHER me@laptop\n' >"$scratch/dotfiles/authorized_keys"
    ln -s "$scratch/dotfiles/authorized_keys" "$scratch/ssh/authorized_keys"
    inst install
    grep -c 'codeo-serve' "$scratch/dotfiles/authorized_keys" >/dev/null || fail "install did not write through the link"
    chmod 640 "$scratch/dotfiles/authorized_keys"
    inst uninstall
    [[ -L "$scratch/ssh/authorized_keys" ]] || fail "the symlink was replaced by a regular file"
    [[ "$(readlink "$scratch/ssh/authorized_keys")" == "$scratch/dotfiles/authorized_keys" ]] || fail "link target changed"
    [[ "$(<"$scratch/dotfiles/authorized_keys")" == "ssh-rsa AAAAOTHER me@laptop" ]] || fail "target content: $(<"$scratch/dotfiles/authorized_keys")"
    [[ "$(mode_of "$scratch/dotfiles/authorized_keys")" == 640 ]] || fail "target mode: $(mode_of "$scratch/dotfiles/authorized_keys")"
}

t_drop_line_keeps_a_non_600_mode() {
    inst_reset
    mkdir -p "$scratch/ssh"
    printf 'ssh-rsa AAAAOTHER me@laptop\n' >"$scratch/ssh/authorized_keys"
    inst install
    chmod 644 "$scratch/ssh/authorized_keys"
    inst uninstall
    [[ "$(<"$scratch/ssh/authorized_keys")" == "ssh-rsa AAAAOTHER me@laptop" ]] || fail "content"
    [[ "$(mode_of "$scratch/ssh/authorized_keys")" == 644 ]] || fail "mode: $(mode_of "$scratch/ssh/authorized_keys")"
}

t_uninstall_without_docker_says_so() {
    inst_reset
    inst install
    local nodocker="$scratch/nodocker" t
    rm -rf "$nodocker"
    mkdir -p "$nodocker"
    for t in bash dirname basename mktemp rm cat tail mv chmod id env sleep tr ls readlink shasum sha256sum; do
        if command -v "$t" >/dev/null 2>&1; then ln -s "$(command -v "$t")" "$nodocker/$t"; fi
    done
    ln -s "$scratch/bin/uname" "$nodocker/uname"
    ln -s "$scratch/bin/gh" "$nodocker/gh"
    rc=0
    CODEO_SERVE_HOME="$scratch/ihome" CODEO_SSH_DIR="$scratch/ssh" PATH="$nodocker" "$bash_abs" "$serve" uninstall >"$scratch/out" 2>"$scratch/err" || rc=$?
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
    [[ "$rc" == 0 && "$out" == $'serve: docker not found; the volume codeo-serve-tester-9bba5c53'"$vsuf"$' was not checked\nserve: uninstalled' ]] || fail "rc=$rc out=$out err=$err"
}

# The service runs under sshd without the engineer's environment, where gh cannot read a macOS keychain: a request names the
# container for the login `install` recorded in serve.conf (slugged), never for what gh answers, and the container script is
# not given an owner.
t_owner_is_the_recorded_login() {
    local h="$scratch/ownerhome"
    mkdir -p "$h"
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=Ann.Lee@Example\n' "$scratch/home/codeo-container.sh" >"$h/serve.conf"
    : >"$SERVE_CTL/lock"
    : >"$calls"
    rc=0
    STUB_LOGIN=someone-else SSH_ORIGINAL_COMMAND="start 5 feat/5-x" CODEO_SERVE_HOME="$h" CODEO_SERVE_LOCK_TRIES=3 CODEO_SERVE_LOCK_SLEEP=0 \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 && "$(tail -n 1 "$scratch/out")" == "serve: started codeo-ann-lee-example-47dea6c5-5" ]] || fail "rc=$rc out=$(<"$scratch/out") err=$(<"$scratch/err")"
    grep -q ' OWNER=unset$' "$calls" || fail "the container script was given an owner: $(<"$calls")"
    grep -qxF 'docker exec codeo-ann-lee-example-47dea6c5-5 grep -Eq ^issue: +#?5[[:space:]]*$ /workspaces/codeo-5/.codeo/active' "$calls" || fail "lock check: $(<"$calls")"
}

# request_uses_recorded_login: gh fails, serve.conf records alice: start, status and holds all name codeo-alice-2bd806c9-<N>.
t_request_uses_recorded_login() {
    local h="$scratch/recordedhome"
    mkdir -p "$h"
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=alice\n' "$scratch/home/codeo-container.sh" >"$h/serve.conf"
    : >"$SERVE_CTL/lock"
    echo true >"$SERVE_CTL/state"
    : >"$calls"
    rc=0
    env -u STUB_LOGIN SSH_ORIGINAL_COMMAND="start 5 feat/5-x" CODEO_SERVE_HOME="$h" CODEO_SERVE_LOCK_TRIES=3 CODEO_SERVE_LOCK_SLEEP=0 \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 && "$(tail -n 1 "$scratch/out")" == "serve: started codeo-alice-2bd806c9-5" ]] || fail "start: rc=$rc out=$(<"$scratch/out") err=$(<"$scratch/err")"
    : >"$calls"
    rc=0
    env -u STUB_LOGIN SSH_ORIGINAL_COMMAND="status 5" CODEO_SERVE_HOME="$h" PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 && "$(<"$scratch/out")" == "serve: codeo-alice-2bd806c9-5 running lock taken" ]] || fail "status: rc=$rc out=$(<"$scratch/out") err=$(<"$scratch/err")"
    echo codeo-alice-2bd806c9-7 >"$SERVE_CTL/ps"
    : >"$calls"
    rc=0
    env -u STUB_LOGIN CODEO_SERVE_HOME="$h" PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" holds 7 >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 && "$(<"$scratch/out")" == "serve: holds codeo-alice-2bd806c9-7" ]] || fail "holds: rc=$rc out=$(<"$scratch/out") err=$(<"$scratch/err")"
    grep -q 'codeo-alice-2bd806c9-7' "$calls" || fail "holds asked for another name: $(<"$calls")"
}

# request_without_recorded_login_refuses: no owner= line (or an unusable one) refuses with one line and touches nothing,
# whatever gh would answer.
t_request_without_recorded_login_refuses() {
    local h="$scratch/nologinhome" c bad
    mkdir -p "$h"
    for bad in none "owner=" "owner=has space"; do
        if [[ "$bad" == none ]]; then
            printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\n' "$scratch/home/codeo-container.sh" >"$h/serve.conf"
        else
            printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\n%s\n' "$scratch/home/codeo-container.sh" "$bad" >"$h/serve.conf"
        fi
        for c in "start 5 feat/5-x" "status 5" "holds 5"; do
            : >"$calls"
            rc=0
            if [[ "$c" == holds* ]]; then
                CODEO_SERVE_HOME="$h" PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" $c >"$scratch/out" 2>"$scratch/err" || rc=$?
            else
                SSH_ORIGINAL_COMMAND="$c" CODEO_SERVE_HOME="$h" PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
            fi
            [[ "$rc" == 1 ]] || fail "'$bad' '$c': rc=$rc"
            if [[ "$bad" == "owner=has space" ]]; then
                [[ "$(<"$scratch/err")" == "serve: "*"run codeo serve install"* ]] || fail "'$bad' '$c': err=$(<"$scratch/err")"
            else
                [[ "$(<"$scratch/err")" == "serve: no login recorded: run codeo serve install" ]] || fail "'$bad' '$c': err=$(<"$scratch/err")"
            fi
            ! grep -q . "$calls" || fail "'$bad' '$c': something ran: $(<"$calls")"
        done
    done
}

# The launcher is run with --login-from-serve (no login value on the command line), so under sshd it never asks gh.
t_start_reaches_the_launcher_with_the_recorded_login() {
    local h="$scratch/recordedhome2"
    mkdir -p "$h"
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=alice\n' "$scratch/home/codeo-container.sh" >"$h/serve.conf"
    : >"$SERVE_CTL/lock"
    : >"$calls"
    rc=0
    env -u STUB_LOGIN SSH_ORIGINAL_COMMAND="start 5 feat/5-x" CODEO_SERVE_HOME="$h" CODEO_SERVE_LOCK_TRIES=3 CODEO_SERVE_LOCK_SLEEP=0 \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$(<"$scratch/err")"
    grep -qx 'codeo-container.sh issue 5 feat/5-x --login-from-serve' "$calls" || fail "launcher call: $(<"$calls")"
    ! grep -q -e 'issue.*alice' -e 'OWNER=alice' "$calls" || fail "the login was passed on the command line or environment: $(<"$calls")"
}

# check_fails_when_login_changed: serve.conf records alice and gh answers bob: check names both and fails.
t_check_fails_when_login_changed() {
    inst_reset
    inst install
    sed 's/^owner=.*/owner=alice/' "$scratch/ihome/serve.conf" >"$scratch/ihome/serve.conf.tmp" && mv "$scratch/ihome/serve.conf.tmp" "$scratch/ihome/serve.conf"
    inst check
    [[ "$rc" != 0 ]] || fail "check passed: $out"
    [[ "$out" == *alice* && "$out" == *tester* ]] || fail "check did not name both logins: $out"
    sed '/^owner=/d' "$scratch/ihome/serve.conf" >"$scratch/ihome/serve.conf.tmp" && mv "$scratch/ihome/serve.conf.tmp" "$scratch/ihome/serve.conf"
    inst check
    [[ "$rc" != 0 && "$out" == *"no login recorded"* ]] || fail "no record: rc=$rc out=$out"
}

# authorize_keeps_the_recorded_login: gh fails over the ssh login, serve.conf keeps owner=alice and authorize succeeds; with no
# recorded login it refuses and writes nothing.
t_authorize_keeps_the_recorded_login() {
    inst_reset
    printf 'owner=alice\n' >"$scratch/ihome/serve.conf"
    rc=0
    env -u STUB_LOGIN CODEO_SERVE_HOME="$scratch/ihome" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" authorize ssh-ed25519 AAAAPOOLKEY1 box1 >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$(<"$scratch/err")"
    grep -qx 'owner=alice' "$scratch/ihome/serve.conf" || fail "owner lost: $(<"$scratch/ihome/serve.conf")"
    grep -qx 'name=box1' "$scratch/ihome/serve.conf" || fail "name not recorded: $(<"$scratch/ihome/serve.conf")"
    inst_reset
    printf 'user=tester\n' >"$scratch/ihome/serve.conf"
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    [[ "$rc" == 1 && "$err" == "serve: no login recorded and none sent: run codeo serve add from the home machine, or codeo serve install here" ]] || fail "rc=$rc err=$err"
    [[ "$(<"$scratch/ihome/serve.conf")" == "user=tester" ]] || fail "serve.conf changed"
    [[ ! -e "$scratch/ssh/authorized_keys" ]] || fail "a key line was added"
}

# install_still_needs_gh: install asks gh, however serve.conf reads.
t_install_still_needs_gh() {
    inst_reset
    printf 'owner=alice\n' >"$scratch/ihome/serve.conf"
    rc=0
    env -u STUB_LOGIN CODEO_SERVE_HOME="$scratch/ihome" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" install >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 1 && "$(<"$scratch/err")" == *"Sign in with gh auth login"* ]] || fail "rc=$rc err=$(<"$scratch/err")"
    [[ ! -e "$scratch/ssh/authorized_keys" ]] || fail "install changed something"
}

t_install_needs_a_login() {
    inst_reset
    rc=0
    env -u STUB_LOGIN CODEO_SERVE_HOME="$scratch/ihome" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" install >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 1 && "$(<"$scratch/err")" == *"Sign in with gh auth login"* ]] || fail "rc=$rc err=$(<"$scratch/err")"
    [[ ! -e "$scratch/ssh/authorized_keys" && ! -e "$scratch/ihome/serve.conf" ]] || fail "install changed something"
}

t_lock_tries_that_is_not_a_number_runs_nothing() {
    rm -f "$scratch/PWNED"
    : >"$SERVE_CTL/lock"
    : >"$calls"
    rc=0
    (cd "$scratch" && SSH_ORIGINAL_COMMAND="start 5 feat/5-x" CODEO_SERVE_HOME="$scratch/home" CODEO_SERVE_LOCK_SLEEP=0 \
        CODEO_SERVE_LOCK_TRIES='a[$(touch PWNED)]' PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err") || rc=$?
    [[ ! -e "$scratch/PWNED" ]] || fail "the lock tries were evaluated"
    [[ "$rc" == 0 && "$(tail -n 1 "$scratch/out")" == "serve: started codeo-tester-9bba5c53-5" ]] || fail "no fallback: rc=$rc out=$(<"$scratch/out") err=$(<"$scratch/err")"
    : >"$calls"
    rc=0
    SSH_ORIGINAL_COMMAND="start 5 feat/5-x" CODEO_SERVE_HOME="$scratch/home" CODEO_SERVE_LOCK_TRIES=3 CODEO_SERVE_LOCK_SLEEP='x$(touch "$scratch/PWNED")' \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ ! -e "$scratch/PWNED" ]] || fail "the lock sleep was evaluated"
    [[ "$rc" == 0 ]] || fail "sleep fallback: rc=$rc err=$(<"$scratch/err")"
}

t_owner_in_the_environment_does_not_reach_a_request() {
    : >"$SERVE_CTL/lock"
    : >"$calls"
    rc=0
    CODEO_OWNER=mallory SSH_ORIGINAL_COMMAND="start 5 feat/5-x" CODEO_SERVE_HOME="$scratch/home" CODEO_SERVE_LOCK_TRIES=3 CODEO_SERVE_LOCK_SLEEP=0 \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 && "$(tail -n 1 "$scratch/out")" == "serve: started codeo-tester-9bba5c53-5" ]] || fail "rc=$rc out=$(<"$scratch/out") err=$(<"$scratch/err")"
    grep -q ' OWNER=unset$' "$calls" || fail "the container script was given an owner: $(<"$calls")"
    ! grep -q mallory "$calls" || fail "the environment owner reached the container script: $(<"$calls")"
}

t_install_records_the_owner() {
    inst_reset
    inst install
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    grep -qx 'owner=tester' "$scratch/ihome/serve.conf" || fail "no owner: $(<"$scratch/ihome/serve.conf")"
}

t_install_ignores_an_older_owner_record() {
    inst_reset
    printf 'owner=old\n' >"$scratch/ihome/serve.conf"
    rc=0
    env -u CODEO_OWNER CODEO_SERVE_HOME="$scratch/ihome" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$scratch/bin:$PATH" \
        "$bash_abs" "$serve" install >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$(<"$scratch/err")"
    grep -qx "owner=tester" "$scratch/ihome/serve.conf" || fail "kept the old owner: $(<"$scratch/ihome/serve.conf")"
}

# verb <args...>: run a host verb (authorize, deauthorize, holds) against the scratch home, ssh directory and host key
# with the stubs on PATH; sets rc, out and err.
verb() {
    : >"$calls"
    rc=0
    CODEO_SERVE_HOME="$scratch/ihome" CODEO_SSH_DIR="$scratch/ssh" CODEO_SSHD_KEY="$scratch/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="${run_path:-$scratch/bin:$PATH}" \
        "$bash_abs" "$serve" "$@" >"$scratch/out" 2>"$scratch/err" || rc=$?
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
}

t_deauthorize_forgets_the_pool_name() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    grep -qx 'name=box1' "$scratch/ihome/serve.conf" || fail "name not recorded"
    verb deauthorize ssh-ed25519 AAAAPOOLKEY1
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ ! -e "$scratch/ihome/serve.conf" ]] || fail "serve.conf remains: $(<"$scratch/ihome/serve.conf")"
}

t_authorize_warns_on_docker_desktop_in_wsl2() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    echo "Linux version 5.15.0-microsoft-standard-WSL2 (gcc)" >"$scratch/proc_version"
    echo "Docker Desktop" >"$SERVE_CTL/os"
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    echo "Linux version 6.1.0 (gcc)" >"$scratch/proc_version"
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$err" == *"serve: warning: containers reach Windows, not this distribution, through Docker Desktop's WSL integration; use an engine installed in the distribution"* ]] || fail "no warning: $err"
    [[ "$out" == *"serve: platform wsl2"* ]] || fail "out=$out"
    rm -f "$SERVE_CTL/os"
}

t_wsl1_is_not_reported_as_wsl2() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    echo "Linux version 4.4.0-19041-Microsoft (Microsoft@Microsoft.com)" >"$scratch/proc_version"
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    [[ "$rc" == 0 && "$out" == *"serve: platform wsl1"* ]] || fail "authorize: rc=$rc out=$out err=$err"
    inst_reset
    inst install
    echo "Linux version 6.1.0 (gcc)" >"$scratch/proc_version"
    [[ "$rc" != 0 && "$err" == *"WSL1"*"not supported"* ]] || fail "install: rc=$rc err=$err"
    [[ ! -e "$scratch/ihome/serve.conf" && ! -e "$scratch/ssh" ]] || fail "install wrote something"
}

t_install_records_kind_installed() {
    inst_reset
    inst install
    grep -qx 'kind=installed' "$scratch/ihome/serve.conf" || fail "no kind=installed: $(<"$scratch/ihome/serve.conf")"
}

t_authorize_adds_one_restricted_line() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    local ak="$scratch/ssh/authorized_keys" want
    want="restrict,command=\"CODEO_SERVE_HOME=$scratch/ihome bash $serve request\" ssh-ed25519 AAAAPOOLKEY1 codeo-serve"
    [[ "$(<"$ak")" == "$want" ]] || fail "line is: $(<"$ak")"
    [[ "$(<"$ak")" == 'restrict,command="'* ]] || fail "not restricted"
    [[ "$(mode_of "$ak")" == 600 ]] || fail "mode $(mode_of "$ak")"
    ! grep -q '^docker volume\|^docker run\|^docker image' "$calls" || fail "touched a volume or image: $(<"$calls")"
}

t_authorize_is_idempotent() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    mkdir -p "$scratch/ssh"
    printf 'ssh-rsa AAAAOTHER me@laptop' >"$scratch/ssh/authorized_keys"
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    local before after
    before=$(cat "$scratch/ssh/authorized_keys" "$scratch/ihome/serve.conf")
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    after=$(cat "$scratch/ssh/authorized_keys" "$scratch/ihome/serve.conf")
    [[ "$rc" == 0 && "$before" == "$after" ]] || fail "second authorize changed things (rc=$rc): $after"
    [[ "$(grep -c AAAAPOOLKEY1 "$scratch/ssh/authorized_keys")" == 1 ]] || fail "line added twice"
    [[ "$(head -n 1 "$scratch/ssh/authorized_keys")" == 'ssh-rsa AAAAOTHER me@laptop' ]] || fail "other line touched"
}

t_authorize_prints_hostkey_platform_and_name() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    [[ "$out" == $'serve: platform linux\nserve: hostkey ssh-ed25519 AAAAHOSTKEY\nserve: authorized box1' ]] || fail "out: $out"
}

t_authorize_without_docker_refuses_before_writing() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    run_path=$(mk_nodocker)
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    run_path=
    [[ "$rc" == 1 ]] || fail "rc=$rc err=$err"
    [[ "$err" == "serve: docker was not found on the recorded PATH" ]] || fail "err: $err"
    [[ ! -e "$scratch/ssh/authorized_keys" && "$(<"$scratch/ihome/serve.conf")" == "owner=tester" ]] || fail "wrote something before refusing"
}

t_authorize_rejects_bad_key_words_and_names() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    local a
    for a in "ssh_ed25519 AAAA box1" "SSH-ED25519 AAAA box1" "ssh-ed25519 AA;AA box1" "ssh-ed25519 AA\$(x) box1" \
        "ssh-ed25519 AAAA Box1" "ssh-ed25519 AAAA 1box" "ssh-ed25519 AAAA box_1" "ssh-ed25519 AAAA abcdefghijklmnopqrstuvwxy" \
        "ssh-ed25519 AAAA" "ssh-ed25519 AAAA box1 -alice" "ssh-ed25519 AAAA box1 a;b" "ssh-ed25519 AAAA box1 al\$(x)" \
        "ssh-ed25519 AAAA box1 alice bob" "ssh-ed25519 AAAA box1 extra extra"; do
        # shellcheck disable=SC2086 # the words are split on purpose
        verb authorize $a
        [[ "$rc" != 0 ]] || fail "'$a' was accepted"
    done
    [[ ! -e "$scratch/ssh/authorized_keys" && "$(<"$scratch/ihome/serve.conf")" == "owner=tester" ]] || fail "a bad authorize wrote something"
}

t_authorize_records_the_sent_login() {
    inst_reset
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1 alice
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    [[ "$out" == *"serve: authorized box1" && "$out" == "serve: platform "* ]] || fail "out: $out"
    grep -qx 'owner=alice' "$scratch/ihome/serve.conf" || fail "owner not recorded: $(<"$scratch/ihome/serve.conf")"
    grep -qx 'name=box1' "$scratch/ihome/serve.conf" || fail "name not recorded: $(<"$scratch/ihome/serve.conf")"
    [[ "$(grep -c codeo-serve "$scratch/ssh/authorized_keys")" == 1 ]] || fail "not one key line"
}

t_authorize_accepts_the_login_it_records() {
    inst_reset
    printf 'owner=alice\n' >"$scratch/ihome/serve.conf"
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1 alice
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    grep -qx 'owner=alice' "$scratch/ihome/serve.conf" || fail "owner changed: $(<"$scratch/ihome/serve.conf")"
}

t_authorize_refuses_a_different_login() {
    inst_reset
    printf 'owner=alice\n' >"$scratch/ihome/serve.conf"
    local before
    before=$(<"$scratch/ihome/serve.conf")
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1 bob
    [[ "$rc" == 1 && "$err" == "serve: this host records the login alice but the key belongs to bob: run codeo serve uninstall here first" ]] || fail "rc=$rc err=$err"
    [[ "$(<"$scratch/ihome/serve.conf")" == "$before" ]] || fail "serve.conf changed"
    [[ ! -e "$scratch/ssh/authorized_keys" ]] || fail "a key line was added"
}

# worker_fixture <name> <blob>: a host that is a worker: serve.conf with owner, name and role=worker, and the one key line authorize writes.
worker_fixture() {
    inst_reset
    printf 'owner=tester\nname=%s\nrole=worker\npath=%s\n' "$1" "$scratch/bin" >"$scratch/ihome/serve.conf"
    mkdir -p "$scratch/ssh"
    printf 'restrict,command="CODEO_SERVE_HOME=%s bash %s request" ssh-ed25519 %s codeo-serve\n' "$scratch/ihome" "$serve" "$2" >"$scratch/ssh/authorized_keys"
}

# snap: the authorized_keys and serve.conf of the scratch host, byte for byte (absent files marked), for before/after comparisons.
snap() {
    local f
    for f in "$scratch/ssh/authorized_keys" "$scratch/ihome/serve.conf"; do
        if [[ -e "$f" ]]; then printf '== %s\n' "$f"; cat "$f"; else printf '== absent %s\n' "$f"; fi
    done
    printf '== end\n'
}

# refused_untouched <before> <message>: the last verb exited 1 with exactly <message>, ran nothing and left both files as they were.
refused_untouched() {
    [[ "$rc" == 1 && "$err" == "serve: $2" ]] || fail "rc=$rc err=$err"
    [[ "$(snap)" == "$1" ]] || fail "a refusal changed a file: $(snap)"
    [[ ! -s "$calls" ]] || fail "a refusal ran a command: $(<"$calls")"
}

t_install_refuses_on_a_worker() {
    worker_fixture box1 AAAAPOOLKEY1
    local before
    before=$(snap)
    inst install
    refused_untouched "$before" "this host is a worker (box1) of another controller's pool: run codeo serve remove box1 on that controller, or codeo serve uninstall here, before codeo serve install"
}

t_install_refuses_on_a_worker_whose_serve_conf_is_gone() {
    worker_fixture box1 AAAAPOOLKEY1
    rm -f "$scratch/ihome/serve.conf"
    local before
    before=$(snap)
    inst install
    [[ "$rc" == 1 ]] || fail "rc=$rc err=$err"
    [[ "$err" == *"holds a codeo-serve key and no record of its pool"* ]] || fail "err=$err"
    [[ "$(snap)" == "$before" ]] || fail "install changed the host"
    grep -F AAAAPOOLKEY1 "$scratch/ssh/authorized_keys" >/dev/null || fail "the controller's key was dropped"
}

t_a_controller_whose_serve_conf_is_gone_is_not_a_worker() {
    inst_reset
    inst install
    [[ "$rc" == 0 ]] || fail "install: rc=$rc err=$err"
    rm -f "$scratch/ihome/serve.conf"
    local before
    before=$(snap)
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    refused_untouched "$before" "this host is the controller: it cannot also be a pool worker; run codeo serve uninstall here first"
    inst install
    [[ "$err" != *"this host is a worker"* ]] || fail "install read the controller as a worker: err=$err"
}

t_authorize_refuses_on_a_controller() {
    inst_reset
    inst install
    [[ "$rc" == 0 ]] || fail "install: rc=$rc err=$err"
    local before
    before=$(snap)
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    refused_untouched "$before" "this host is the controller: it cannot also be a pool worker; run codeo serve uninstall here first"
}

t_authorize_refuses_another_key_on_a_worker() {
    worker_fixture box1 AAAAPOOLKEY1
    local before
    before=$(snap)
    verb authorize ssh-ed25519 AAAAPOOLKEY2 box2
    refused_untouched "$before" "this host is already a worker for another controller's key: run codeo serve remove box1 on that controller, or codeo serve uninstall here, first"
}

t_authorize_refuses_a_rename_on_a_worker() {
    worker_fixture box1 AAAAPOOLKEY1
    local before
    before=$(snap)
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box2
    refused_untouched "$before" "this host is already in the pool as box1: run codeo serve remove box1 on the controller, or codeo serve uninstall here, first"
}

t_authorize_same_key_and_name_on_a_worker_changes_nothing() {
    worker_fixture box1 AAAAPOOLKEY1
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    [[ "$rc" == 0 && "$out" == *"serve: authorized box1" ]] || fail "rc=$rc out=$out err=$err"
    [[ "$(grep -c codeo-serve "$scratch/ssh/authorized_keys")" == 1 ]] || fail "key line added twice"
    grep -qx 'name=box1' "$scratch/ihome/serve.conf" && grep -qx 'role=worker' "$scratch/ihome/serve.conf" || fail "serve.conf: $(<"$scratch/ihome/serve.conf")"
}

t_authorize_repairs_an_unnamed_worker() {
    worker_fixture box1 AAAAPOOLKEY1
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    grep -qx 'name=box1' "$scratch/ihome/serve.conf" || fail "name not recorded: $(<"$scratch/ihome/serve.conf")"
    grep -qx 'role=worker' "$scratch/ihome/serve.conf" || fail "role not recorded: $(<"$scratch/ihome/serve.conf")"
    [[ "$(grep -c codeo-serve "$scratch/ssh/authorized_keys")" == 1 ]] || fail "key line added twice"
}

t_install_completes_a_pre_pool_controller() {
    inst_reset
    inst install
    [[ "$rc" == 0 ]] || fail "first install: rc=$rc err=$err"
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=.devcontainer/codeo.sh\nuser=%s\nport=22\nowner=tester\n' "$(id -un)" >"$scratch/ihome/serve.conf"
    rm -f "$scratch/ihome/serve.known_hosts"
    inst install
    [[ "$rc" == 0 && "$out" == "serve: already installed" ]] || fail "rc=$rc out=$out err=$err"
    grep -qx 'role=controller' "$scratch/ihome/serve.conf" || fail "no role: $(<"$scratch/ihome/serve.conf")"
    grep -qx 'name=local' "$scratch/ihome/serve.conf" || fail "no name: $(<"$scratch/ihome/serve.conf")"
}

t_install_refuses_an_unnamed_host_without_the_key_volume() {
    inst_reset
    inst install
    [[ "$rc" == 0 ]] || fail "first install: rc=$rc err=$err"
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=.devcontainer/codeo.sh\nuser=%s\nport=22\nowner=tester\n' "$(id -un)" >"$scratch/ihome/serve.conf"
    rm -f "$scratch/ihome/serve.known_hosts" "$SERVE_CTL/volume"
    local before
    before=$(snap)
    inst install
    [[ "$rc" == 1 && "$err" == "serve: this host holds a codeo-serve key and no record of its pool: run codeo serve uninstall here, then codeo serve install" ]] || fail "rc=$rc err=$err"
    [[ "$(snap)" == "$before" ]] || fail "install changed the host"
}

t_a_half_done_install_is_repaired_by_the_next_install() {
    inst_reset
    echo ssh://me@box >"$SERVE_CTL/context"
    echo ssh://me@box >"$SERVE_CTL/context_host"
    inst install
    [[ "$rc" != 0 ]] || fail "install did not die: out=$out"
    [[ ! -e "$scratch/ssh/authorized_keys" ]] || ! grep -F codeo-serve "$scratch/ssh/authorized_keys" >/dev/null || fail "a key line was written"
    [[ ! -e "$SERVE_CTL/volume" ]] || fail "the volume was written"
    rm -f "$SERVE_CTL/context" "$SERVE_CTL/context_host"
    inst install
    [[ "$rc" == 0 ]] || fail "second install: rc=$rc err=$err"
    inst check
    [[ "$out" == *"role: controller"* ]] || fail "check: $out"
}

t_authorize_refuses_the_name_local() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    local before
    before=$(snap)
    verb authorize ssh-ed25519 AAAAPOOLKEY1 local
    refused_untouched "$before" "bad name: local is reserved for the controller"
}

t_install_writes_role_controller() {
    inst_reset
    inst install
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    grep -qx 'role=controller' "$scratch/ihome/serve.conf" || fail "no role: $(<"$scratch/ihome/serve.conf")"
    grep -qx 'kind=installed' "$scratch/ihome/serve.conf" || fail "no kind: $(<"$scratch/ihome/serve.conf")"
    inst install
    [[ "$rc" == 0 && "$out" == "serve: already installed" ]] || fail "second install: rc=$rc out=$out err=$err"
}

t_authorize_writes_role_worker() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    grep -qx 'role=worker' "$scratch/ihome/serve.conf" || fail "no role: $(<"$scratch/ihome/serve.conf")"
    if grep -q '^kind=' "$scratch/ihome/serve.conf"; then fail "kind written: $(<"$scratch/ihome/serve.conf")"; fi
}

# legacy_shape <n>: set up the n-th legacy serve.conf shape (1 kind=installed, 2 serve.known_hosts only, 3 name=local only, 4 name=box1 only, 5 no name with a key line, 6 no name and no key line).
legacy_shape() {
    inst_reset
    case "$1" in
        1) printf 'owner=tester\nkind=installed\n' >"$scratch/ihome/serve.conf" ;;
        2) printf 'owner=tester\n' >"$scratch/ihome/serve.conf"; echo 'host.docker.internal ssh-ed25519 AAAAHOSTKEY' >"$scratch/ihome/serve.known_hosts" ;;
        3) printf 'owner=tester\nname=local\n' >"$scratch/ihome/serve.conf" ;;
        4) printf 'owner=tester\nname=box1\n' >"$scratch/ihome/serve.conf" ;;
        5) worker_fixture box1 AAAAPOOLKEY1; printf 'owner=tester\n' >"$scratch/ihome/serve.conf" ;;
        6) printf 'owner=tester\n' >"$scratch/ihome/serve.conf" ;;
    esac
}

t_legacy_serve_conf_shapes_get_their_role() {
    local n before
    for n in 1 2 3; do
        legacy_shape "$n"
        before=$(snap)
        verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
        refused_untouched "$before" "this host is the controller: it cannot also be a pool worker; run codeo serve uninstall here first"
    done
    for n in 4 5; do
        legacy_shape "$n"
        before=$(snap)
        inst install
        if [[ "$n" == 4 ]]; then
            refused_untouched "$before" "this host is a worker (box1) of another controller's pool: run codeo serve remove box1 on that controller, or codeo serve uninstall here, before codeo serve install"
        else
            [[ "$rc" == 1 && "$err" == "serve: this host holds a codeo-serve key and no record of its pool: run codeo serve uninstall here, then codeo serve install" ]] || fail "shape 5: rc=$rc err=$err"
            [[ "$(snap)" == "$before" ]] || fail "shape 5: install changed the host"
        fi
    done
    legacy_shape 6
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    [[ "$rc" == 0 ]] || fail "shape 6 authorize: rc=$rc err=$err"
    legacy_shape 6
    inst install
    [[ "$rc" == 0 ]] || fail "shape 6 install: rc=$rc err=$err"
}

t_an_unknown_role_value_is_ignored() {
    local before
    inst_reset
    printf 'owner=tester\nname=box1\nrole=boss\n' >"$scratch/ihome/serve.conf"
    before=$(snap)
    inst install
    refused_untouched "$before" "this host is a worker (box1) of another controller's pool: run codeo serve remove box1 on that controller, or codeo serve uninstall here, before codeo serve install"
    # CRLF and a blank role=: the legacy rules decide (name=local is a controller).
    inst_reset
    printf 'owner=tester\r\nname=local\r\nrole=\r\n' >"$scratch/ihome/serve.conf"
    before=$(snap)
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    refused_untouched "$before" "this host is the controller: it cannot also be a pool worker; run codeo serve uninstall here first"
    # A CRLF role line is still read.
    inst_reset
    printf 'owner=tester\r\nname=box1\r\nrole=controller\r\n' >"$scratch/ihome/serve.conf"
    before=$(snap)
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    refused_untouched "$before" "this host is the controller: it cannot also be a pool worker; run codeo serve uninstall here first"
}

t_authorize_writes_name_to_serve_conf() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    grep -qx 'name=box1' "$scratch/ihome/serve.conf" || fail "no name: $(<"$scratch/ihome/serve.conf")"
    grep -qx 'repo_url=https://example.invalid/codeo.git' "$scratch/ihome/serve.conf" || fail "no repo_url"
    inst_reset
    inst install
    grep -qx 'name=local' "$scratch/ihome/serve.conf" || fail "install: no name=local: $(<"$scratch/ihome/serve.conf")"
}

t_deauthorize_of_the_last_key_returns_a_worker_to_unconfigured() {
    worker_fixture box1 AAAAPOOLKEY1
    mkdir -p "$scratch/ihome/docker-config"
    echo '{}' >"$scratch/ihome/docker-config/config.json"
    printf 'ssh-rsa AAAAOTHER me@laptop\n' >>"$scratch/ssh/authorized_keys"
    verb deauthorize ssh-ed25519 AAAAPOOLKEY1
    [[ "$rc" == 0 && "$out" == "serve: deauthorized" ]] || fail "rc=$rc out=$out err=$err"
    [[ ! -e "$scratch/ihome/serve.conf" && ! -e "$scratch/ihome/docker-config" ]] || fail "worker files remain"
    [[ "$(<"$scratch/ssh/authorized_keys")" == "ssh-rsa AAAAOTHER me@laptop" ]] || fail "authorized_keys: $(<"$scratch/ssh/authorized_keys")"
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    verb authorize ssh-ed25519 AAAAPOOLKEY2 box2
    [[ "$rc" == 0 ]] || fail "authorize after: rc=$rc err=$err"
}

t_deauthorize_keeps_a_worker_that_holds_another_key() {
    worker_fixture box1 AAAAPOOLKEY1
    printf 'restrict,command="CODEO_SERVE_HOME=%s bash %s request" ssh-ed25519 AAAAPOOLKEY2 codeo-serve\n' "$scratch/ihome" "$serve" >>"$scratch/ssh/authorized_keys"
    verb deauthorize ssh-ed25519 AAAAPOOLKEY1
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    grep -q 'AAAAPOOLKEY1' "$scratch/ssh/authorized_keys" && fail "the first key remains"
    grep -q 'AAAAPOOLKEY2 codeo-serve' "$scratch/ssh/authorized_keys" || fail "the second key is gone"
    [[ -f "$scratch/ihome/serve.conf" ]] || fail "serve.conf removed"
}

t_deauthorize_refuses_on_a_controller() {
    inst_reset
    inst install
    [[ "$rc" == 0 ]] || fail "install: rc=$rc err=$err"
    local before
    before=$(snap)
    verb deauthorize ssh-ed25519 AAAAPOOLKEY1
    refused_untouched "$before" "this host is the controller: deauthorize is for workers; run codeo serve uninstall to remove the service here"
}

t_deauthorize_on_an_unconfigured_host_succeeds_and_touches_nothing() {
    inst_reset
    rm -f "$scratch/ihome/serve.conf"
    local before
    before=$(snap)
    verb deauthorize ssh-ed25519 AAAAPOOLKEY1
    [[ "$rc" == 0 && "$out" == "serve: deauthorized" ]] || fail "rc=$rc out=$out err=$err"
    [[ "$(snap)" == "$before" ]] || fail "a file changed: $(snap)"
    [[ ! -s "$calls" ]] || fail "ran a command: $(<"$calls")"
}

t_uninstall_on_a_worker_needs_neither_gh_nor_docker() {
    # shellcheck source=fixtures/path-without.sh
    source "$repo/tests/fixtures/path-without.sh"
    worker_fixture box1 AAAAPOOLKEY1
    mkdir -p "$scratch/ihome/docker-config" "$scratch/onlyuname"
    echo '{}' >"$scratch/ihome/docker-config/config.json"
    printf 'ssh-rsa AAAAOTHER me@laptop\n' >>"$scratch/ssh/authorized_keys"
    ln -sf "$scratch/bin/uname" "$scratch/onlyuname/uname"
    run_path="$scratch/onlyuname:$(path_without "$scratch/nogh" gh docker)"
    rc=0
    CODEO_SERVE_HOME="$scratch/ihome" CODEO_SSH_DIR="$scratch/ssh" PATH="$run_path" \
        "$bash_abs" "$serve" uninstall >"$scratch/out" 2>"$scratch/err" || rc=$?
    run_path=
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
    [[ "$rc" == 0 && "$out" == $'serve: uninstalled\nserve: this host was the worker box1: if its controller is reachable, run codeo serve remove box1 there' ]] || fail "rc=$rc out=$out err=$err"
    [[ "$(<"$scratch/ssh/authorized_keys")" == "ssh-rsa AAAAOTHER me@laptop" ]] || fail "authorized_keys: $(<"$scratch/ssh/authorized_keys")"
    [[ ! -e "$scratch/ihome/serve.conf" && ! -e "$scratch/ihome/docker-config" ]] || fail "worker files remain"
    [[ ! -s "$calls" ]] || fail "ran a command: $(<"$calls")"
    inst install
    [[ "$rc" == 0 ]] || fail "install after: rc=$rc err=$err"
}

t_uninstall_on_an_unnamed_worker_removes_the_volume() {
    worker_fixture box1 AAAAPOOLKEY1
    printf 'owner=tester\nrole=worker\n' >"$scratch/ihome/serve.conf"
    echo files >"$SERVE_CTL/volume"
    inst uninstall
    [[ "$rc" == 0 && "$out" == "serve: uninstalled" ]] || fail "rc=$rc out=$out err=$err"
    [[ ! -e "$scratch/ihome/serve.conf" ]] || fail "serve.conf remains"
    [[ ! -s "$scratch/ssh/authorized_keys" ]] || fail "the line is still there: $(<"$scratch/ssh/authorized_keys")"
    grep -q '^docker volume rm codeo-serve-tester-9bba5c53'"$vsuf"'$' "$calls" || fail "no volume rm: $(<"$calls")"
    [[ ! -e "$SERVE_CTL/volume" ]] || fail "volume still there"
}

t_uninstall_on_an_unnamed_worker_needs_neither_gh_nor_docker() {
    # shellcheck source=fixtures/path-without.sh
    source "$repo/tests/fixtures/path-without.sh"
    worker_fixture box1 AAAAPOOLKEY1
    printf 'owner=tester\nrole=worker\n' >"$scratch/ihome/serve.conf"
    mkdir -p "$scratch/onlyuname"
    ln -sf "$scratch/bin/uname" "$scratch/onlyuname/uname"
    run_path="$scratch/onlyuname:$(path_without "$scratch/nogh" gh docker)"
    : >"$calls"
    rc=0
    CODEO_SERVE_HOME="$scratch/ihome" CODEO_SSH_DIR="$scratch/ssh" PATH="$run_path" \
        "$bash_abs" "$serve" uninstall >"$scratch/out" 2>"$scratch/err" || rc=$?
    run_path=
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
    [[ "$rc" == 0 && "$out" == *"could not name the volume (gh gave no login?); the volume was not checked"* && "$out" == *"serve: uninstalled" ]] || fail "rc=$rc out=$out err=$err"
    [[ ! -s "$scratch/ssh/authorized_keys" ]] || fail "the line is still there"
    [[ ! -e "$scratch/ihome/serve.conf" ]] || fail "serve.conf remains"
    [[ ! -s "$calls" ]] || fail "ran a command: $(<"$calls")"
}

t_check_on_an_unnamed_worker_gives_advice_that_works() {
    worker_fixture box1 AAAAPOOLKEY1
    printf 'owner=tester\nrole=worker\n' >"$scratch/ihome/serve.conf"
    inst check
    [[ "$rc" == 1 && "$out" == *"serve.conf name: missing; run codeo serve uninstall here, then codeo serve install"* ]] || fail "rc=$rc out=$out err=$err"
    inst uninstall
    [[ "$rc" == 0 ]] || fail "uninstall: rc=$rc err=$err"
    inst install
    [[ "$rc" == 0 ]] || fail "install: rc=$rc err=$err"
    inst check
    [[ "$out" == *"role: controller"* ]] || fail "check: rc=$rc out=$out err=$err"
}

t_uninstall_on_a_controller_without_a_gh_login_still_fails() {
    # shellcheck source=fixtures/path-without.sh
    source "$repo/tests/fixtures/path-without.sh"
    inst_reset
    inst install
    [[ "$rc" == 0 ]] || fail "install: rc=$rc err=$err"
    run_path="$(path_without "$scratch/nogh" gh)"
    rc=0
    CODEO_SERVE_HOME="$scratch/ihome" CODEO_SSH_DIR="$scratch/ssh" PATH="$run_path" \
        "$bash_abs" "$serve" uninstall >"$scratch/out" 2>"$scratch/err" || rc=$?
    run_path=
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
    [[ "$rc" == 1 && "$err" == *"cannot tell who you are"* ]] || fail "rc=$rc out=$out err=$err"
    [[ "$out" != *"serve: uninstalled"* ]] || fail "said uninstalled: $out"
    [[ ! -e "$scratch/ihome/serve.conf" ]] || fail "serve.conf remains"
    [[ ! -s "$scratch/ssh/authorized_keys" ]] || fail "the line is still there"
}

t_uninstall_on_a_controller_is_unchanged() {
    inst_reset
    inst install
    inst uninstall
    [[ "$rc" == 0 && "$out" == "serve: uninstalled" ]] || fail "rc=$rc out=$out err=$err"
    [[ ! -e "$scratch/ihome/serve.conf" ]] || fail "serve.conf remains"
    grep -q '^docker volume rm codeo-serve-tester-9bba5c53'"$vsuf"'$' "$calls" || fail "no volume rm: $(<"$calls")"
}

t_deauthorize_removes_only_that_key() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    mkdir -p "$scratch/ssh"
    printf 'ssh-rsa AAAAPOOLKEY1 me@laptop\n' >"$scratch/ssh/authorized_keys"
    verb authorize ssh-ed25519 AAAAPOOLKEY1 box1
    printf 'restrict,command="CODEO_SERVE_HOME=%s bash %s request" ssh-ed25519 AAAAPOOLKEY2 codeo-serve\n' "$scratch/ihome" "$serve" >>"$scratch/ssh/authorized_keys"
    verb deauthorize ssh-ed25519 AAAAPOOLKEY1
    [[ "$rc" == 0 ]] || fail "rc=$rc err=$err"
    local ak="$scratch/ssh/authorized_keys"
    grep -q 'ssh-ed25519 AAAAPOOLKEY1 codeo-serve' "$ak" && fail "the key is still there"
    grep -q 'AAAAPOOLKEY2 codeo-serve' "$ak" || fail "the other key is gone: $(<"$ak")"
    grep -qx 'ssh-rsa AAAAPOOLKEY1 me@laptop' "$ak" || fail "a foreign line with the same blob was removed: $(<"$ak")"
    [[ "$(mode_of "$ak")" == 600 ]] || fail "mode"
    verb deauthorize ssh-ed25519 AAAAPOOLKEY1
    [[ "$rc" == 0 ]] || fail "deauthorize of an absent key: rc=$rc"
}

t_holds_reports_present_and_absent() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    echo codeo-tester-9bba5c53-7 >"$SERVE_CTL/ps"
    verb holds 7
    [[ "$rc" == 0 && "$out" == "serve: holds codeo-tester-9bba5c53-7" ]] || fail "present: rc=$rc out=$out err=$err"
    grep -q '^docker ps -a' "$calls" || fail "no docker ps -a: $(<"$calls")"
    grep -q 'codeo-tester-9bba5c53-7' "$calls" || fail "name not asked for"
    : >"$SERVE_CTL/ps"
    verb holds 7
    [[ "$rc" == 0 && "$out" == "serve: none" ]] || fail "absent: rc=$rc out=$out"
    echo 3 >"$SERVE_CTL/ps_rc"
    verb holds 7
    [[ "$rc" == 1 ]] || fail "docker cannot answer: rc=$rc"
}

t_holds_finds_a_legacy_container_of_mine() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    echo codeo-5 >"$SERVE_CTL/ps"
    verb holds 5
    [[ "$rc" == 0 && "$out" == "serve: none" ]] || fail "empty label: rc=$rc out=$out err=$err"
    printf 'TESTER\n' >"$SERVE_CTL/label"
    verb holds 5
    [[ "$rc" == 0 && "$out" == "serve: holds codeo-5" ]] || fail "own label: rc=$rc out=$out err=$err"
    rm -f "$SERVE_CTL/label"
}

t_a_legacy_container_of_another_owner_is_not_held() {
    inst_reset
    printf 'owner=tester\n' >"$scratch/ihome/serve.conf"
    echo codeo-5 >"$SERVE_CTL/ps"
    printf 'someone-else\n' >"$SERVE_CTL/label"
    verb holds 5
    [[ "$rc" == 0 && "$out" == "serve: none" ]] || fail "holds: rc=$rc out=$out err=$err"
    echo codeo-5 >"$SERVE_CTL/only"
    echo true >"$SERVE_CTL/state"
    : >"$SERVE_CTL/lock"
    req "status 5"
    rm -f "$SERVE_CTL/label" "$SERVE_CTL/only"
    [[ "$rc" == 0 && "$out" == "serve: codeo-tester-9bba5c53-5 missing" ]] || fail "status: rc=$rc out=$out"
}

t_status_finds_a_legacy_container_of_mine() {
    echo codeo-5 >"$SERVE_CTL/only"
    echo tester >"$SERVE_CTL/label"
    echo true >"$SERVE_CTL/state"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-5 running lock not taken" ]] || fail "running: rc=$rc out=$out"
    : >"$SERVE_CTL/lock"
    req "status 5"
    [[ "$rc" == 0 && "$out" == "serve: codeo-5 running lock taken" ]] || fail "locked: rc=$rc out=$out"
    echo false >"$SERVE_CTL/state"
    req "status 5"
    rm -f "$SERVE_CTL/only" "$SERVE_CTL/label"
    [[ "$rc" == 0 && "$out" == "serve: codeo-5 stopped" ]] || fail "stopped: rc=$rc out=$out"
}

t_env_prints_the_recorded_docker_settings() {
    inst_reset
    printf 'owner=tester\npath=/opt/x/bin\ndocker_host=unix:///s.sock\n' >"$scratch/ihome/serve.conf"
    verb env
    [[ "$rc" == 0 && "$out" == $'path=/opt/x/bin\ndocker_host=unix:///s.sock\ndocker_config=' ]] || fail "env: rc=$rc out=$out"
    printf 'path=/opt/x bin\n' >"$scratch/ihome/serve.conf"
    verb env
    [[ "$rc" != 0 && -z "$out" ]] || fail "bad path accepted: rc=$rc out=$out"
}

t_holds_rejects_bad_number() {
    inst_reset
    local a
    for a in 0 07 -1 x 1.5 ""; do
        verb holds "$a"
        [[ "$rc" != 0 ]] || fail "'$a' accepted"
    done
    verb holds
    [[ "$rc" != 0 ]] || fail "no number accepted"
    ! grep -q '^docker' "$calls" || fail "ran docker"
}

t_request_refuses_authorize_deauthorize_holds() {
    local c
    for c in 'authorize ssh-ed25519 AAAA box1' 'deauthorize ssh-ed25519 AAAA' 'holds 5' 'holds'; do
        expect_refused "$c"
        [[ "$err" == "serve: refused: unknown request" ]] || fail "'$c': $err"
    done
    [[ ! -e "$scratch/ssh/authorized_keys" ]] || fail "wrote authorized_keys"
    [[ ! -s "$calls" ]] || fail "a stub was called: $(<"$calls")"
}

t_start_exports_track_host_name() {
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=tester\nname=box1\n' "$scratch/home/codeo-container.sh" >"$scratch/home/serve.conf"
    : >"$SERVE_CTL/lock"
    req 'start 9 feat/9-x'
    grep -qx 'trackhost=box1' "$calls" || fail "name not exported: $(<"$calls")"
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=tester\n' "$scratch/home/codeo-container.sh" >"$scratch/home/serve.conf"
    CODEO_TRACK_HOST=evil req 'start 9 feat/9-x'
    grep -qx 'trackhost=unset' "$calls" || fail "absent name left it set: $(<"$calls")"
}

# The machine's hostname comes from a stub hostname (not the real tool or uname), so the case needs no host tool.
hostname_case() {
    printf '#!/bin/bash\ncat "$SERVE_CTL/hostname"\n' >"$scratch/bin/hostname"
    chmod +x "$scratch/bin/hostname"
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=tester\nname=local\n' "$scratch/home/codeo-container.sh" >"$scratch/home/serve.conf"
    : >"$SERVE_CTL/lock"
    echo thishost.lan >"$SERVE_CTL/hostname"
    req 'start 9 feat/9-x'
    grep -qx 'trackhost=thishost.lan' "$calls" || fail "hostname not exported: $(<"$calls")"
    if grep -qx 'trackhost=local' "$calls"; then fail "local was exported"; fi
    rm -f "$scratch/bin/hostname"
}

t_start_under_the_name_local_exports_the_machine_hostname() {
    hostname_case
}

# The same case with the real hostname tool hidden from PATH.
t_the_hostname_case_does_not_need_a_hostname_tool() {
    # shellcheck source=fixtures/path-without.sh
    source "$repo/tests/fixtures/path-without.sh"
    local mirror=$scratch/nohostname
    run_path="$scratch/bin:$(path_without "$mirror" hostname)"
    hostname_case
    run_path=
}

# A stub hostname answers from $SERVE_CTL/hostname; the dotted, mixed-case name is exported as is, an unusable one is dropped.
t_start_under_local_exports_a_dotted_mixed_case_hostname() {
    printf '#!/bin/bash\ncat "$SERVE_CTL/hostname"\n' >"$scratch/bin/hostname"
    chmod +x "$scratch/bin/hostname"
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=tester\nname=local\n' "$scratch/home/codeo-container.sh" >"$scratch/home/serve.conf"
    : >"$SERVE_CTL/lock"
    echo Kunals-MacBook-Pro.local >"$SERVE_CTL/hostname"
    req 'start 9 feat/9-x'
    grep -qx 'trackhost=Kunals-MacBook-Pro.local' "$calls" || fail "hostname not exported: $(<"$calls")"
    local bad
    for bad in 'my host' 'a|b' 'a*b' 'a;b'; do
        printf '%s\n' "$bad" >"$SERVE_CTL/hostname"
        req 'start 9 feat/9-x'
        grep -qx 'trackhost=unset' "$calls" || fail "'$bad' was exported: $(<"$calls")"
    done
    rm -f "$scratch/bin/hostname"
}

t_a_second_start_for_the_same_issue_is_refused_while_the_first_runs() {
    sleep 30 &
    local holder=$!
    mkdir "$serve_home/.start-5.lock"
    echo "$holder" >"$serve_home/.start-5.lock/pid"
    : >"$SERVE_CTL/lock"
    req 'start 5 feat/5-x'
    kill "$holder" 2>/dev/null || true
    wait "$holder" 2>/dev/null || true
    rm -rf "$serve_home/.start-5.lock"
    [[ "$rc" == 1 && "$err" == "serve: failed: a start for #5 is already running" ]] || fail "rc=$rc err=$err"
    [[ "$(<"$calls")" != *codeo-container* ]] || fail "started the container: $(<"$calls")"
}

t_a_stale_start_lock_is_taken_over() {
    mkdir "$serve_home/.start-5.lock"
    echo 999999 >"$serve_home/.start-5.lock/pid"
    : >"$SERVE_CTL/lock"
    req 'start 5 feat/5-x'
    [[ "$rc" == 0 && "$out" == *"serve: started"* ]] || fail "dead pid: rc=$rc out=$out err=$err"
    mkdir "$serve_home/.start-5.lock"
    req 'start 5 feat/5-x'
    [[ "$rc" == 0 && "$out" == *"serve: started"* ]] || fail "no pid file: rc=$rc out=$out err=$err"
}

t_a_start_removes_its_lock_when_it_ends() {
    : >"$SERVE_CTL/lock"
    req 'start 5 feat/5-x'
    [[ "$rc" == 0 ]] || fail "start: rc=$rc err=$err"
    [[ ! -e "$serve_home/.start-5.lock" ]] || fail "the lock stayed after a start"
    echo 1 >"$SERVE_CTL/container_rc"
    req 'start 5 feat/5-x'
    [[ "$rc" == 1 ]] || fail "failed start: rc=$rc err=$err"
    [[ ! -e "$serve_home/.start-5.lock" ]] || fail "the lock stayed after a failed start"
    echo 2 >"$SERVE_CTL/lsremote_rc"
    req 'start 5 feat/5-x'
    [[ "$rc" == 2 ]] || fail "refused start: rc=$rc err=$err"
    [[ ! -e "$serve_home/.start-5.lock" ]] || fail "the lock stayed after a refused start"
}

t_starts_for_different_issues_do_not_block_each_other() {
    sleep 30 &
    local holder=$!
    mkdir "$serve_home/.start-5.lock"
    echo "$holder" >"$serve_home/.start-5.lock/pid"
    : >"$SERVE_CTL/lock"
    req 'start 6 feat/6-x'
    kill "$holder" 2>/dev/null || true
    wait "$holder" 2>/dev/null || true
    rm -rf "$serve_home/.start-5.lock"
    [[ "$rc" == 0 && "$out" == *"serve: started"* ]] || fail "start 6: rc=$rc out=$out err=$err"
}

t_a_lock_with_no_pid_is_held_for_a_moment() {
    local holder lock="$serve_home/.start-5.lock"
    sleep 30 &
    holder=$!
    mkdir "$lock"
    : >"$SERVE_CTL/lock"
    (
        sleep 0.3
        echo "$holder" >"$lock/pid"
    ) &
    rc=0
    SSH_ORIGINAL_COMMAND='start 5 feat/5-x' CODEO_SERVE_HOME="$serve_home" CODEO_SERVE_LOCK_TRIES=3 CODEO_SERVE_LOCK_SLEEP=1 \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    err=$(<"$scratch/err")
    kill "$holder" 2>/dev/null || true
    wait 2>/dev/null || true
    rm -rf "$lock"
    [[ "$rc" == 1 && "$err" == "serve: failed: a start for #5 is already running" ]] || fail "rc=$rc err=$err"
}

t_an_unwritable_serve_home_is_not_reported_as_running() {
    : >"$serve_home/.start-5.lock" # nothing can be made at that path
    req 'start 5 feat/5-x'
    rm -f "$serve_home/.start-5.lock"
    [[ "$rc" == 1 && "$err" == "serve: failed: cannot create the start lock" ]] || fail "rc=$rc err=$err"
}

# A stub mv stands in for the loser of the take-over race: just before the mv of the stale lock, another request
# replaces the lock with its own live one. The service must notice, put that lock back and answer running. This proves
# the moved lock is checked and restored; it does not prove the (narrow) window between that check and a later mkdir.
t_the_loser_of_a_stale_takeover_leaves_the_winners_lock() {
    local holder lock="$serve_home/.start-5.lock" realmv
    realmv=$(command -v mv)
    sleep 30 &
    holder=$!
    echo "$holder" >"$SERVE_CTL/winner_pid"
    mkdir "$lock"
    echo 999999 >"$lock/pid"
    printf '#!/bin/bash\nif [[ "$1" == *.start-5.lock && ! -e "$SERVE_CTL/mvdone" ]]; then\n    : >"$SERVE_CTL/mvdone"; rm -rf "$1"; mkdir "$1"; cat "$SERVE_CTL/winner_pid" >"$1/pid"\nfi\nexec %s "$@"\n' "$realmv" >"$scratch/bin/mv"
    chmod +x "$scratch/bin/mv"
    : >"$SERVE_CTL/lock"
    req 'start 5 feat/5-x'
    rm -f "$scratch/bin/mv"
    local kept="" leftovers
    [[ ! -r "$lock/pid" ]] || kept=$(<"$lock/pid")
    leftovers=$(ls -A "$serve_home" | grep -c 'start-5.lock.stale' || true)
    kill "$holder" 2>/dev/null || true
    wait "$holder" 2>/dev/null || true
    rm -rf "$lock"
    [[ "$rc" == 1 && "$err" == "serve: failed: a start for #5 is already running" ]] || fail "rc=$rc err=$err"
    [[ "$kept" == "$holder" ]] || fail "the winner's lock was lost: pid '$kept', want $holder"
    [[ "$leftovers" == 0 ]] || fail "a moved lock was left behind"
    [[ "$(<"$calls")" != *codeo-container* ]] || fail "started the container: $(<"$calls")"
}

t_f27_install_uninstall_legacy_worker_reads_as_worker() {
    inst_reset
    # Simulate install -> uninstall -> legacy worker add (lingering serve.known_hosts + name=box1, no role=/kind=).
    mkdir -p "$scratch/ihome" "$scratch/ssh"
    printf 'host.docker.internal ssh-ed25519 AAAAHOST\n' >"$scratch/ihome/serve.known_hosts"
    printf 'name=box1\nowner=tester\nuser=dev\nport=22\n' >"$scratch/ihome/serve.conf"
    printf 'restrict,command="CODEO_SERVE_HOME=%s bash %s request" ssh-ed25519 AAAAPOOLKEY1 codeo-serve\n' "$scratch/ihome" "$serve" >"$scratch/ssh/authorized_keys"
    inst check
    [[ "$out" == *"role: worker (box1)"* ]] || fail "expected role: worker (box1), got: $out"
}

t_f28_unnamed_worker_authorize_never_prints_remove_unnamed() {
    worker_fixture box1 AAAAPOOLKEY1
    # Unnamed worker (serve.conf has no name=) holding another controller's key.
    printf 'owner=tester\nrole=worker\n' >"$scratch/ihome/serve.conf"
    local before
    before=$(snap)
    verb authorize ssh-ed25519 AAAAOTHERKEY box2
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out err=$err"
    [[ "$err" != *"remove unnamed"* ]] || fail "printed remove unnamed: $err"
    [[ "$err" == *"codeo serve uninstall here first"* ]] || fail "missing uninstall advice: $err"
    [[ "$(snap)" == "$before" ]] || fail "files changed"
}

t_f29_check_prints_platform_and_role_before_gh() {
    worker_fixture box1 AAAAPOOLKEY1
    STUB_LOGIN= verb check
    [[ "$rc" == 1 ]] || fail "rc=$rc out=$out err=$err"
    [[ "$out" == *"platform: linux"* && "$out" == *"role: worker (box1)"* ]] || fail "missing platform/role before gh failure: out=$out err=$err"
}

t_start_accepts_engine_and_verbose_and_clears_inherited_env() {
    : >"$SERVE_CTL/lock"
    req "start 5 feat/5-x --engine agy"
    [[ "$rc" == 0 && "$out" == *"serve: started"* ]] || fail "agy start: rc=$rc out=$out err=$err"
    grep -qxF "env HOSTMODE=agy VERBOSE=unset" "$calls" || fail "agy env not passed: $(<"$calls")"

    req "start 5 feat/5-x --engine claude --verbose"
    [[ "$rc" == 0 && "$out" == *"serve: started"* ]] || fail "claude verbose: rc=$rc out=$out err=$err"
    grep -qxF "env HOSTMODE=claude VERBOSE=1" "$calls" || fail "claude+verbose env not passed: $(<"$calls")"

    # Older client without flags: inherited CODEO_HOST_MODE and CODEO_VERBOSE must be stripped (unset).
    CODEO_HOST_MODE=agy CODEO_VERBOSE=1 req "start 5 feat/5-x"
    [[ "$rc" == 0 && "$out" == *"serve: started"* ]] || fail "compat start: rc=$rc out=$out err=$err"
    grep -qxF "env HOSTMODE=unset VERBOSE=unset" "$calls" || fail "inherited env leaked: $(<"$calls")"

    # Disallowed/malformed options remain refused with zero docker/git/container execution.
    local bad
    for bad in \
        "start 5 feat/5-x --allow-privileged" \
        "start 5 feat/5-x --rebuild" \
        "start 5 feat/5-x --engine gemini" \
        "start 5 feat/5-x --engine" \
        "start 5 feat/5-x --engine claude --engine agy" \
        "start 5 feat/5-x --verbose --verbose" \
        "start 5 feat/5-x --engine agy extra"; do
        expect_refused "$bad"
    done
}

t_start_drops_stray_host_mode() {
    local m
    for m in agy claude; do
        : >"$SERVE_CTL/lock"
        : >"$calls"
        rc=0
        CODEO_HOST_MODE=$m SSH_ORIGINAL_COMMAND="start 5 feat/5-x" CODEO_SERVE_HOME="$serve_home" CODEO_SERVE_LOCK_TRIES=3 CODEO_SERVE_LOCK_SLEEP=0 \
            PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
        [[ "$rc" == 0 ]] || fail "start ($m): rc=$rc err=$(<"$scratch/err")"
        grep -qx 'host_mode=unset' "$calls" || fail "start ($m): CODEO_HOST_MODE leaked: $(grep '^host_mode=' "$calls")"
    done
    # start-worktree also drops a stray CODEO_HOST_MODE
    cat >"$scratch/home/codeo-worktree.sh" <<'WTSTUB'
#!/bin/bash
if [[ "$1" == issue ]]; then
    echo "wt_host_mode=${CODEO_HOST_MODE-unset}" >>"$SERVE_CALLS"
    exit 0
elif [[ "$1" == status ]]; then
    echo "serve: codeo-5 running lock taken"
    exit 0
fi
WTSTUB
    chmod +x "$scratch/home/codeo-worktree.sh"
    # start-worktree is refused by default unless allow_start_worktree=1 is set in serve.conf.
    : >"$calls"
    rc=0
    CODEO_HOST_MODE=agy SSH_ORIGINAL_COMMAND="start-worktree 5 feat/5-x" CODEO_SERVE_HOME="$serve_home" \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    [[ "$rc" == 2 && "$(<"$scratch/err")" == *"start-worktree is disabled"* ]] || fail "start-worktree without opt-in: rc=$rc err=$(<"$scratch/err")"
    [[ ! -s "$calls" ]] || fail "start-worktree ran despite being disabled: $(<"$calls")"

    # When explicitly enabled in serve.conf, start-worktree runs and drops a stray CODEO_HOST_MODE.
    printf 'allow_start_worktree=1\n' >>"$serve_home/serve.conf"
    : >"$calls"
    rc=0
    CODEO_HOST_MODE=agy SSH_ORIGINAL_COMMAND="start-worktree 5 feat/5-x" CODEO_SERVE_HOME="$serve_home" \
        PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request >"$scratch/out" 2>"$scratch/err" || rc=$?
    rm -f "$scratch/home/codeo-worktree.sh"
    [[ "$rc" == 0 ]] || fail "start-worktree: rc=$rc err=$(<"$scratch/err")"
    grep -qx 'wt_host_mode=unset' "$calls" || fail "start-worktree: CODEO_HOST_MODE leaked: $(<"$calls")"
}

t_legacy_serve_volume_check_install_migration_and_collision_refusal() {
    local ldir="$scratch/legacy-serve-case"
    local lbin="$ldir/bin" lhome="$ldir/ihome" lssh="$ldir/ssh" lcalls="$ldir/calls"
    rm -rf "$ldir"
    mkdir -p "$lbin" "$lhome" "$lssh"
    local lsuf
    lsuf=-$(sha256_text "$lhome" | cut -c1-8)
    local hvol="codeo-serve-tester-9bba5c53$lsuf"
    local lvol="codeo-serve-tester$lsuf"
    local my_pub="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMYLEGACYKEY123"
    local other_pub="ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOTHERUSERKEY999"

    printf 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHOSTKEY host\n' >"$ldir/hostkey.pub"
    printf 'restrict,command="CODEO_SERVE_HOME=%s bash %s request" %s codeo-serve\n' "$lhome" "$serve" "$my_pub" >"$lssh/authorized_keys"
    chmod 600 "$lssh/authorized_keys"
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nuser=eng\nport=22\nname=local\nowner=tester\nrole=controller\npath=%s\n' "$scratch/home/codeo-container.sh" "$lbin" >"$lhome/serve.conf"
    printf 'host.docker.internal ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHOSTKEY\n' >"$lhome/serve.known_hosts"

    cat >"$lbin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$LCALLS"
case "$1" in
    info) echo "Ubuntu 24.04"; exit 0 ;;
    inspect)
        if [[ "${*: -1}" == "codeo-tester-home" ]]; then
            echo "codeo-gh-tester $LVOL "
            exit 0
        fi
        exit 1
        ;;
    image) exit 0 ;;
    volume)
        case "$2" in
            inspect)
                vol="${*: -1}"
                if [[ "$*" == *"--format"* ]]; then
                    if [[ "$vol" == "$LVOL" && -f "$LDIR/lvol_owner" ]]; then
                        cat "$LDIR/lvol_owner"
                    fi
                    exit 0
                fi
                if [[ "$vol" == "$HVOL" ]]; then [[ -f "$LDIR/hvol" ]]; exit; fi
                if [[ "$vol" == "$LVOL" ]]; then [[ -f "$LDIR/lvol" ]]; exit; fi
                exit 1
                ;;
        esac
        ;;
    run)
        case "$*" in
            *"--entrypoint cat"*"/d/id_ed25519.pub"*)
                if [[ "$*" == *"-v $LVOL:/d:ro"* && -f "$LDIR/lvol_pub" ]]; then
                    cat "$LDIR/lvol_pub"
                    exit 0
                fi
                exit 1
                ;;
            *"-v $LVOL:/d:ro"*"test -s /d/client.conf"*)
                [[ -s "$LDIR/lvol" ]]
                exit
                ;;
            *"-v $HVOL:/d:ro"*"test -s /d/client.conf"*)
                [[ -s "$LDIR/hvol" ]]
                exit
                ;;
            *"-v $LVOL:/src:ro -v backend-serve-tester-9bba5c53:/dst"*)
                exit 0
                ;;
            *"-v $LVOL:/src:ro -v $HVOL:/dst"*)
                cat >"$LDIR/migrate_stdin"
                echo migrated >"$LDIR/hvol"
                exit 0
                ;;
            *"/d/pool.conf"*)
                cat >/dev/null
                exit 0
                ;;
            *"--entrypoint id "*)
                echo 1000
                exit 0
                ;;
        esac
        cat >/dev/null
        echo fresh >"$LDIR/hvol"
        exit 0
        ;;
esac
exit 0
STUB
    chmod +x "$lbin/docker"

    # 1. Verified legacy volume: check succeeds and reports legacy volume + home container mount.
    echo files >"$ldir/lvol"
    printf '%s\n' "$my_pub" >"$ldir/lvol_pub"
    : >"$lcalls"
    local lrc=0 lout=""
    lout=$(LDIR="$ldir" LCALLS="$lcalls" HVOL="$hvol" LVOL="$lvol" \
        CODEO_SERVE_HOME="$lhome" CODEO_SSH_DIR="$lssh" CODEO_SSHD_KEY="$ldir/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$lbin:$scratch/bin:$PATH" \
        "$bash_abs" "$serve" check 2>&1) || lrc=$?
    [[ "$lrc" == 0 ]] || fail "legacy check failed: rc=$lrc out=$lout"
    [[ "$lout" == *"volume $lvol: present (legacy; run codeo serve install to migrate)"* ]] || fail "legacy check volume line: $lout"
    [[ "$lout" == *"home container codeo-tester-home: mounts $lvol"* ]] || fail "legacy check mount line: $lout"

    # 2. Foreign/colliding legacy volume (different key): check refuses to adopt it.
    printf '%s\n' "$other_pub" >"$ldir/lvol_pub"
    : >"$lcalls"
    lrc=0
    lout=$(LDIR="$ldir" LCALLS="$lcalls" HVOL="$hvol" LVOL="$lvol" \
        CODEO_SERVE_HOME="$lhome" CODEO_SSH_DIR="$lssh" CODEO_SSHD_KEY="$ldir/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$lbin:$scratch/bin:$PATH" \
        "$bash_abs" "$serve" check 2>&1) || lrc=$?
    [[ "$lrc" == 1 && "$lout" == *"volume $hvol: missing"* ]] || fail "foreign legacy check not refused: rc=$lrc out=$lout"

    # 2b. Verified legacy volume: serve sync for a secondary project reads from $lvol into hashed backend volume.
    printf '%s\n' "$my_pub" >"$ldir/lvol_pub"
    rm -f "$ldir/hvol"
    : >"$lcalls"
    lrc=0
    lout=$(env -u XDG_DATA_HOME HOME="$ldir/fakehome" LDIR="$ldir" LCALLS="$lcalls" HVOL="$hvol" LVOL="$lvol" \
        CODEO_SERVE_HOME="$lhome" CODEO_SSH_DIR="$lssh" CODEO_SSHD_KEY="$ldir/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$lbin:$scratch/bin:$PATH" \
        "$bash_abs" "$serve" sync backend acme/backend main </dev/null 2>&1) || lrc=$?
    [[ "$lrc" == 0 ]] || fail "legacy serve sync failed: rc=$lrc out=$lout"
    grep -qF -- "-v $lvol:/src:ro -v backend-serve-tester-9bba5c53:/dst" "$lcalls" ||
        fail "legacy serve sync did not copy from $lvol: $(<"$lcalls")"

    # 3. Verified legacy volume: install migrates without rotating the SSH key or calling ssh-keygen.
    printf '%s\n' "$my_pub" >"$ldir/lvol_pub"
    rm -f "$ldir/hvol" "$ldir/migrate_stdin"
    : >"$lcalls"
    : >"$calls"
    local ak_before
    ak_before=$(<"$lssh/authorized_keys")
    lrc=0
    lout=$(LDIR="$ldir" LCALLS="$lcalls" HVOL="$hvol" LVOL="$lvol" \
        CODEO_SERVE_HOME="$lhome" CODEO_SSH_DIR="$lssh" CODEO_SSHD_KEY="$ldir/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$lbin:$scratch/bin:$PATH" \
        "$bash_abs" "$serve" install 2>&1) || lrc=$?
    [[ "$lrc" == 0 && "$lout" == *"serve: migrated $lvol to $hvol"* ]] || fail "legacy install migrate: rc=$lrc out=$lout"
    [[ "$(<"$lssh/authorized_keys")" == "$ak_before" ]] || fail "legacy install rotated authorized_keys"
    if grep -q '^ssh-keygen ' "$calls"; then fail "legacy install called ssh-keygen: $(<"$calls")"; fi
    grep -qF -- "-v $lvol:/src:ro -v $hvol:/dst" "$lcalls" || fail "legacy install did not migrate volume: $(<"$lcalls")"
    [[ "$(<"$ldir/migrate_stdin")" == "$my_pub" ]] || fail "migrate stdin missing pubkey: $(<"$ldir/migrate_stdin")"

    # 4. Foreign/colliding legacy volume: install must NOT migrate it (does fresh install into $hvol instead).
    printf '%s\n' "$other_pub" >"$ldir/lvol_pub"
    rm -f "$ldir/hvol" "$ldir/migrate_stdin"
    : >"$lcalls"
    lrc=0
    lout=$(LDIR="$ldir" LCALLS="$lcalls" HVOL="$hvol" LVOL="$lvol" \
        CODEO_SERVE_HOME="$lhome" CODEO_SSH_DIR="$lssh" CODEO_SSHD_KEY="$ldir/hostkey.pub" \
        CODEO_REPO_URL=https://example.invalid/codeo.git PATH="$lbin:$scratch/bin:$PATH" \
        "$bash_abs" "$serve" install 2>&1) || lrc=$?
    [[ "$lrc" == 0 && "$lout" == *"serve: installed"* ]] || fail "foreign legacy install: rc=$lrc out=$lout"
    if grep -qF -- "-v $lvol:/src:ro" "$lcalls"; then fail "foreign legacy volume was migrated: $(<"$lcalls")"; fi
}

cases=(
    t_start_accepts_engine_and_verbose_and_clears_inherited_env
    t_f27_install_uninstall_legacy_worker_reads_as_worker
    t_f28_unnamed_worker_authorize_never_prints_remove_unnamed
    t_f29_check_prints_platform_and_role_before_gh
    t_lsremote_failure_message_hides_credentials
    t_git_checks_run_under_gtimeout_when_timeout_is_absent
    t_git_checks_run_without_a_timeout_binary
    t_git_checks_prefer_timeout
    t_status_finds_a_legacy_container_of_mine
    t_holds_finds_a_legacy_container_of_mine
    t_a_legacy_container_of_another_owner_is_not_held
    t_the_key_line_is_restricted_and_has_nothing_else
    t_lock_for_another_issue_is_not_a_lock
    t_a_trailing_slash_names_the_same_volume
    t_install_chowns_to_the_images_uid
    t_a_lock_with_no_pid_is_held_for_a_moment
    t_an_unwritable_serve_home_is_not_reported_as_running
    t_the_loser_of_a_stale_takeover_leaves_the_winners_lock
    t_a_second_start_for_the_same_issue_is_refused_while_the_first_runs
    t_a_stale_start_lock_is_taken_over
    t_a_start_removes_its_lock_when_it_ends
    t_starts_for_different_issues_do_not_block_each_other
    t_start_under_local_exports_a_dotted_mixed_case_hostname
    t_ping_answers_ok
    t_info_reports_healthy_host_and_caller_containers_across_projects
    t_info_reports_zero_containers_and_missing_or_unavailable_docker
    t_info_refuses_extra_arguments
    t_start_rejects_bad_number
    t_start_rejects_bad_branch
    t_start_rejects_extra_words
    t_status_rejects_extra_words
    t_valid_requests_pass_validation
    t_unknown_verb_refused
    t_env_prints_the_recorded_docker_settings
    t_empty_or_interactive_refused
    t_refusal_runs_nothing
    t_newline_and_control_chars_refused
    t_unknown_subcommand_is_usage
    t_stubs_log_calls
    t_start_without_config_refused
    t_start_branch_not_on_origin_refused
    t_start_branch_without_init_refused
    t_lsremote_network_failure_is_a_failure_not_a_refusal
    t_lsremote_missing_ref_is_still_refused
    t_fetch_failure_is_a_failure
    t_a_timed_out_check_is_a_failure
    t_start_runs_only_container_issue
    t_start_container_gets_the_service_repo_and_a_clean_env
    t_start_existing_container_refused_like_issue
    t_start_reports_started_when_lock_taken
    t_start_without_lock_fails
    t_start_stdin_is_closed
    t_status_reports_each_state
    t_repo_url_comes_from_config_not_request
    t_install_refuses_off_linux
    t_install_accepts_darwin
    t_install_accepts_wsl2
    t_deauthorize_forgets_the_pool_name
    t_authorize_warns_on_docker_desktop_in_wsl2
    t_wsl1_is_not_reported_as_wsl2
    t_install_records_kind_installed
    t_install_records_path_and_docker_host
    t_install_macos_writes_a_credential_free_docker_config
    t_the_credential_free_config_case_ignores_the_machines_plugin_dirs
    t_install_macos_lists_existing_cli_plugin_dirs
    t_install_macos_lists_only_the_dirs_that_exist
    t_install_macos_with_no_plugin_dirs_writes_an_empty_config
    t_install_macos_leaves_out_an_unrecordable_plugin_dir
    t_authorize_macos_lists_existing_cli_plugin_dirs
    t_install_warns_on_docker_desktop_in_wsl2
    t_request_applies_recorded_path_and_docker_env
    t_conf_values_with_bad_characters_are_refused
    t_check_prints_platform
    t_check_docker_answers_under_the_recorded_environment
    t_check_docker_does_not_use_the_terminals_path
    t_check_docker_stopped_fails_with_its_message
    t_check_docker_timeout_says_20_seconds
    t_check_docker_bound_falls_back_to_gtimeout_then_none
    t_check_macos_buildx_missing_fails_and_names_install
    t_check_macos_buildx_found
    t_check_macos_docker_config_with_auths_passes
    t_check_macos_docker_config_without_auths_fails_and_names_install
    t_check_macos_docker_config_missing_file_fails
    t_check_macos_no_docker_config_recorded_fails
    t_check_macos_bad_docker_config_value_is_reported_once
    t_check_worker_on_macos_gets_the_docker_config_line
    t_check_linux_prints_no_docker_config_line
    t_check_linux_never_probes_buildx
    t_check_worker_runs_the_docker_probe_with_its_own_fix
    t_check_macos_gh_token_in_hosts_file_passes
    t_check_macos_gh_token_only_in_the_keychain_fails
    t_check_macos_gh_token_ignores_gh_token_in_the_terminal
    t_check_macos_gh_empty_token_value_fails
    t_check_gh_config_dir_falls_back_to_xdg_then_home
    t_check_linux_does_not_look_at_gh_hosts
    t_check_worker_on_macos_gets_the_gh_token_line
    t_check_docker_refuses_a_bad_recorded_path
    t_check_docker_refuses_a_bad_recorded_docker_host
    t_check_docker_refuses_a_bad_recorded_docker_config
    t_check_docker_does_not_inherit_the_terminals_docker_variables
    t_check_without_serve_conf_skips_the_docker_probe
    t_install_writes_one_restricted_line
    t_default_home_keeps_the_volume_name
    t_a_second_codeo_home_gets_its_own_volume
    t_a_missing_hash_tool_refuses_a_non_default_home
    t_install_is_idempotent
    t_install_key_not_in_arguments
    t_install_and_check_use_the_legacy_home_image
    t_install_needs_home_image
    t_install_needs_host_key
    t_uninstall_removes_only_its_line
    t_uninstall_empties_a_volume_that_is_in_use
    t_uninstall_removes_the_volume_when_unused
    t_uninstall_warns_when_the_key_may_remain
    t_check_reports_missing_parts
    t_check_reports_the_home_container_mount
    t_request_accepts_the_installed_conf
    t_install_known_hosts_plain_for_22
    t_install_known_hosts_bracketed_for_other_port
    t_install_line_present_volume_gone_regenerates_once
    t_request_finds_conf_through_the_baked_home
    t_install_rejects_a_serve_home_that_cannot_go_in_a_command
    t_two_projects_do_not_break_each_other
    t_install_needs_the_pool_script_before_any_change
    t_install_saves_known_hosts_and_syncs_the_pool
    t_start_survives_a_lost_client
    t_start_prints_output_then_started_and_failure_line
    t_start_redacts_tokens_headers_and_pem_keys_in_output
    t_check_and_install_see_an_emptied_volume
    t_owner_is_the_recorded_login
    t_lock_tries_that_is_not_a_number_runs_nothing
    t_owner_in_the_environment_does_not_reach_a_request
    t_install_needs_a_login
    t_request_uses_recorded_login
    t_request_without_recorded_login_refuses
    t_check_fails_when_login_changed
    t_install_still_needs_gh
    t_authorize_keeps_the_recorded_login
    t_start_reaches_the_launcher_with_the_recorded_login
    t_install_records_the_owner
    t_install_ignores_an_older_owner_record
    t_drop_line_keeps_mode_and_other_lines
    t_drop_line_keeps_a_symlinked_authorized_keys
    t_drop_line_keeps_a_non_600_mode
    t_uninstall_without_docker_says_so
    t_authorize_adds_one_restricted_line
    t_authorize_is_idempotent
    t_authorize_prints_hostkey_platform_and_name
    t_authorize_rejects_bad_key_words_and_names
    t_authorize_records_the_sent_login
    t_authorize_accepts_the_login_it_records
    t_authorize_refuses_a_different_login
    t_install_refuses_on_a_worker
    t_install_refuses_on_a_worker_whose_serve_conf_is_gone
    t_a_controller_whose_serve_conf_is_gone_is_not_a_worker
    t_authorize_refuses_on_a_controller
    t_authorize_refuses_another_key_on_a_worker
    t_authorize_refuses_a_rename_on_a_worker
    t_authorize_same_key_and_name_on_a_worker_changes_nothing
    t_authorize_repairs_an_unnamed_worker
    t_install_completes_a_pre_pool_controller
    t_install_refuses_an_unnamed_host_without_the_key_volume
    t_a_half_done_install_is_repaired_by_the_next_install
    t_authorize_refuses_the_name_local
    t_install_writes_role_controller
    t_authorize_writes_role_worker
    t_legacy_serve_conf_shapes_get_their_role
    t_an_unknown_role_value_is_ignored
    t_authorize_writes_name_to_serve_conf
    t_deauthorize_removes_only_that_key
    t_deauthorize_of_the_last_key_returns_a_worker_to_unconfigured
    t_deauthorize_keeps_a_worker_that_holds_another_key
    t_deauthorize_refuses_on_a_controller
    t_deauthorize_on_an_unconfigured_host_succeeds_and_touches_nothing
    t_uninstall_on_a_worker_needs_neither_gh_nor_docker
    t_uninstall_on_an_unnamed_worker_removes_the_volume
    t_uninstall_on_an_unnamed_worker_needs_neither_gh_nor_docker
    t_check_on_an_unnamed_worker_gives_advice_that_works
    t_uninstall_on_a_controller_without_a_gh_login_still_fails
    t_uninstall_on_a_controller_is_unchanged
    t_holds_reports_present_and_absent
    t_holds_rejects_bad_number
    t_request_refuses_authorize_deauthorize_holds
    t_start_exports_track_host_name
    t_start_under_the_name_local_exports_the_machine_hostname
    t_the_hostname_case_does_not_need_a_hostname_tool
    t_status_ignores_a_docker_warning_on_stderr
    t_status_tells_a_missing_container_from_a_docker_that_cannot_answer
    t_authorize_without_docker_refuses_before_writing
    t_check_on_a_healthy_worker
    t_check_on_a_worker_without_a_name
    t_check_on_a_worker_with_another_login
    t_check_on_a_controller_prints_its_role_and_keeps_every_check
    t_check_on_an_unconfigured_host
    t_check_reports_a_second_codeo_serve_line_on_a_controller
    t_serve_default_home_xdg_and_legacy_precedence
    t_start_drops_stray_host_mode
    t_legacy_serve_volume_check_install_migration_and_collision_refusal
)

for current in "${cases[@]}"; do
    rm -f "$SERVE_CTL"/*
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
