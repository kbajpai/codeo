#!/usr/bin/env bash
# Portable tests for `codeo serve hosts` status table, parallel probing via the serve key, fallback to ping
# on older workers, unprobed fallback when the controller cannot use the key, `--plain`, and the TTY spinner (#601).
#
#   bash tests/serve-hosts.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
pool="$repo/.devcontainer/codeo-pool.sh"
bash_abs=$(command -v bash)

# shellcheck source=portable-helpers.sh
source "$repo/tests/portable-helpers.sh"

failures=0
current=""

fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

mkdir -p "$scratch/bin" "$scratch/ctl" "$scratch/vol"
export SH_CTL="$scratch/ctl"
export SH_VOL="$scratch/vol"
export SH_BIN="$scratch/bin"
export SH_BASH="$bash_abs"
home="$scratch/home"

# gh stub: fails loudly and logs if ever called; `serve hosts` must never call gh.
cat >"$scratch/bin/gh" <<'STUB'
#!/bin/bash
echo "gh $*" >>"$SH_CTL/gh.log"
exit 99
STUB

# docker stub: checks info/volume/image and runs probe_script locally with /d mapped to $SH_VOL.
cat >"$scratch/bin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$SH_CTL/docker.log"
case "$1" in
    info)
        [[ ! -f "$SH_CTL/docker_info_fail" ]] || exit 1
        exit 0
        ;;
    volume)
        case "$2" in
            inspect) [[ ! -f "$SH_CTL/volume_missing" ]] ;;
            *) exit 0 ;;
        esac
        ;;
    image)
        [[ ! -f "$SH_CTL/image_missing" ]]
        ;;
    run)
        [[ ! -f "$SH_CTL/probe_run_rc" ]] || exit "$(cat "$SH_CTL/probe_run_rc")"
        # The last argument is probe_script (use ${!#} for Bash 3.2 compatibility on macOS).
        script_arg="${!#}"
        rewritten=$(printf '%s\n' "$script_arg" | sed -e "s#/d/#$SH_VOL/#g")
        exec "$SH_BASH" -c "$rewritten"
        ;;
esac
STUB

# ssh stub: logs every invocation atomically and answers per target address + request word from $SH_CTL.
cat >"$scratch/bin/ssh" <<'STUB'
#!/bin/bash
log_line="ssh"
for a in "$@"; do log_line="$log_line [$a]"; done
printf '%s\n' "$log_line" >>"$SH_CTL/ssh.log"
target="" req=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        -F|-i|-o|-p) shift 2 ;;
        --) shift; target=${1:-}; req=${2:-}; break ;;
        *) shift ;;
    esac
done
addr=${target#*@}
key="${addr}_${req}"
if [[ -f "$SH_CTL/delay_${addr}" ]]; then
    sleep "$(cat "$SH_CTL/delay_${addr}")"
fi
if [[ -f "$SH_CTL/hang_${addr}" ]]; then
    exec sleep 30
fi
if [[ -f "$SH_CTL/err_${key}" ]]; then
    cat "$SH_CTL/err_${key}" >&2
elif [[ -f "$SH_CTL/err_${addr}" ]]; then
    cat "$SH_CTL/err_${addr}" >&2
fi
if [[ -f "$SH_CTL/out_${key}" ]]; then
    cat "$SH_CTL/out_${key}"
elif [[ -f "$SH_CTL/out_${addr}" ]]; then
    cat "$SH_CTL/out_${addr}"
fi
if [[ -f "$SH_CTL/rc_${key}" ]]; then
    exit "$(cat "$SH_CTL/rc_${key}")"
fi
if [[ -f "$SH_CTL/rc_${addr}" ]]; then
    exit "$(cat "$SH_CTL/rc_${addr}")"
fi
exit 0
STUB

chmod +x "$scratch/bin/gh" "$scratch/bin/docker" "$scratch/bin/ssh"

reset_env() {
    rm -rf "$home" "$SH_CTL" "$SH_VOL"
    mkdir -p "$home" "$SH_CTL" "$SH_VOL"
    printf 'repo_url=x\nuser=eng\nport=22\nowner=tester\nname=local\nrole=controller\nkind=installed\n' >"$home/serve.conf"
    printf 'host.docker.internal ssh-ed25519 LOCALKEY\n' >"$home/serve.known_hosts"
    printf 'FAKEKEY\n' >"$SH_VOL/id_ed25519"
    printf 'host.docker.internal ssh-ed25519 LOCALKEY\n' >"$SH_VOL/known_hosts"
}

run_hosts() {
    rc=0
    CODEO_SERVE_HOME="$home" PATH="$scratch/bin:$PATH" "$bash_abs" "$pool" hosts "$@" >"$scratch/out" 2>"$scratch/err" || rc=$?
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
}

# mk_nodocker_path: PATH containing our stubs except docker, plus standard utilities.
mk_nodocker_path() {
    local d="$scratch/nodocker" t
    rm -rf "$d"
    mkdir -p "$d"
    for t in gh ssh; do ln -s "$scratch/bin/$t" "$d/$t"; done
    for t in bash awk sed tr grep cat rm mv cp mktemp dirname basename printf head tail wc cut sort sleep env sh shasum sha256sum uname; do
        if [[ ! -e "$d/$t" ]] && command -v "$t" >/dev/null 2>&1; then
            ln -s "$(command -v "$t")" "$d/$t"
        fi
    done
    printf '%s\n' "$d"
}

t_healthy_table_columns_alignment_and_key_only_auth() {
    reset_env
    printf 'mac eng 10.0.0.2 2222 caps=macos,xcode\nlinux2 eng 10.0.0.3 22\n' >"$home/pool.conf"
    printf 'serve: info\ndocker=ok\nrunning=2\nstopped=1\nplatform=linux/amd64\ncodeo=1.8.0\ncores=8\nload1=2.00\nload_norm=0.25\n' >"$SH_CTL/out_host.docker.internal_info"
    printf 'serve: info\ndocker=ok\nrunning=1\nstopped=0\nplatform=macos/arm64\ncodeo=1.8.0\ncores=12\nload1=1.20\nload_norm=0.10\n' >"$SH_CTL/out_10.0.0.2_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.7.9\n' >"$SH_CTL/out_10.0.0.3_info"

    run_hosts
    [[ "$rc" -eq 0 ]] || fail "rc=$rc err=$err"
    [[ -z "$err" ]] || fail "unexpected stderr on non-TTY: $err"
    [[ ! -s "$SH_CTL/gh.log" ]] || fail "called gh: $(<"$SH_CTL/gh.log")"

    local l1 l2 l3 l4
    l1=$(sed -n '1p' <<<"$out")
    l2=$(sed -n '2p' <<<"$out")
    l3=$(sed -n '3p' <<<"$out")
    l4=$(sed -n '4p' <<<"$out")
    [[ "$l1" == HOST*TARGET*ROLE*TIER*STATUS*DOCKER*CONTAINERS*LOAD*PLATFORM*CODEO ]] || fail "bad header: $l1"
    [[ "$l2" == local*"eng@host.docker.internal:22"*"controller"*"fallback"*"up"*"ok"*"2 running, 1 stopped"*"0.25/8c"*"linux/amd64"*"1.8.0" ]] || fail "bad local row: $l2"
    [[ "$l3" == mac*"eng@10.0.0.2:2222"*"worker"*"primary"*"up"*"ok"*"1 running"*"0.10/12c"*"macos/arm64"*"1.8.0" ]] || fail "bad mac row: $l3"
    [[ "$l4" == linux2*"eng@10.0.0.3:22"*"worker"*"primary"*"up"*"ok"*"0"*"-"*"linux/amd64"*"1.7.9" ]] || fail "bad linux2 row: $l4"

    # No trailing spaces on any line.
    if grep -q '[[:space:]]$' <<<"$out"; then fail "trailing spaces in table:\n$out"; fi

    # Verify ssh used the serve key and IdentitiesOnly=yes (never engineer SSH login).
    grep -qF "[-F] [/dev/null] [-i] [$SH_VOL/id_ed25519] [-o] [UserKnownHostsFile=$SH_VOL/known_hosts] [-o] [StrictHostKeyChecking=yes] [-o] [IdentitiesOnly=yes] [-o] [BatchMode=yes]" "$SH_CTL/ssh.log" ||
        fail "ssh did not use serve key strictly: $(<"$SH_CTL/ssh.log")"
    grep -qF "[-o] [ConnectionAttempts=1]" "$SH_CTL/ssh.log" || fail "ssh did not pass ConnectionAttempts=1: $(<"$SH_CTL/ssh.log")"
    grep -qF "[-p] [2222] [--] [eng@10.0.0.2] [info]" "$SH_CTL/ssh.log" || fail "custom port 2222 not passed: $(<"$SH_CTL/ssh.log")"
    # Defense-in-depth: probe container clears inherited codeo.owner label so it cannot self-count on local.
    grep -qF -- '--label codeo.owner=' "$SH_CTL/docker.log" || fail "probe container did not clear codeo.owner label: $(<"$SH_CTL/docker.log")"
}

t_mixed_failures_older_worker_ping_fallback_and_docker_down() {
    reset_env
    cat >"$home/pool.conf" <<'CONF'
down1 eng 10.0.0.2 22
slow1 eng 10.0.0.3 22
refused1 eng 10.0.0.4 22
authref eng 10.0.0.5 22
nodock eng 10.0.0.6 22
oldw eng 10.0.0.7 22
stoppedonly eng 10.0.0.8 22
CONF
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.8.0\n' >"$SH_CTL/out_host.docker.internal_info"
    echo 255 >"$SH_CTL/rc_10.0.0.2"
    printf 'ssh: connect to host 10.0.0.2 port 22: Connection refused\n' >"$SH_CTL/err_10.0.0.2"
    : >"$SH_CTL/hang_10.0.0.3"
    echo 2 >"$SH_CTL/rc_10.0.0.4_info"
    printf 'serve: refused: bad key\n' >"$SH_CTL/err_10.0.0.4_info"
    echo 255 >"$SH_CTL/rc_10.0.0.5"
    printf 'eng@10.0.0.5: Permission denied (publickey).\n' >"$SH_CTL/err_10.0.0.5"
    printf 'serve: info\ndocker=unavailable\nrunning=-\nstopped=-\nplatform=linux/amd64\ncodeo=1.8.0\n' >"$SH_CTL/out_10.0.0.6_info"
    echo 2 >"$SH_CTL/rc_10.0.0.7_info"
    printf 'serve: refused: unknown request\n' >"$SH_CTL/err_10.0.0.7_info"
    printf 'serve: ok\n' >"$SH_CTL/out_10.0.0.7_ping"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=3\nplatform=linux/arm64\ncodeo=1.8.0\n' >"$SH_CTL/out_10.0.0.8_info"

    CODEO_POOL_TIMEOUT=1 run_hosts
    [[ "$rc" -eq 0 ]] || fail "rc=$rc err=$err"
    grep -Eq '^local[[:space:]]+eng@host\.docker\.internal:22[[:space:]]+controller[[:space:]]+fallback[[:space:]]+up[[:space:]]+ok[[:space:]]+0[[:space:]]+-[[:space:]]+linux/amd64[[:space:]]+1\.8\.0$' <<<"$out" || fail "local row: $out"
    grep -Eq '^down1[[:space:]]+eng@10\.0\.0\.2:22[[:space:]]+worker[[:space:]]+primary[[:space:]]+down[[:space:]]+-[[:space:]]+-[[:space:]]+-[[:space:]]+-[[:space:]]+-$' <<<"$out" || fail "down1 row: $out"
    grep -Eq '^slow1[[:space:]]+eng@10\.0\.0\.3:22[[:space:]]+worker[[:space:]]+primary[[:space:]]+timeout[[:space:]]+-[[:space:]]+-[[:space:]]+-[[:space:]]+-[[:space:]]+-$' <<<"$out" || fail "slow1 row: $out"
    grep -Eq '^refused1[[:space:]]+eng@10\.0\.0\.4:22[[:space:]]+worker[[:space:]]+primary[[:space:]]+refused[[:space:]]+-[[:space:]]+-[[:space:]]+-[[:space:]]+-[[:space:]]+-$' <<<"$out" || fail "refused1 row: $out"
    grep -Eq '^authref[[:space:]]+eng@10\.0\.0\.5:22[[:space:]]+worker[[:space:]]+primary[[:space:]]+refused[[:space:]]+-[[:space:]]+-[[:space:]]+-[[:space:]]+-[[:space:]]+-$' <<<"$out" || fail "authref row: $out"
    grep -Eq '^nodock[[:space:]]+eng@10\.0\.0\.6:22[[:space:]]+worker[[:space:]]+primary[[:space:]]+up[[:space:]]+unavailable[[:space:]]+-[[:space:]]+-[[:space:]]+linux/amd64[[:space:]]+1\.8\.0$' <<<"$out" || fail "nodock row: $out"
    grep -Eq '^oldw[[:space:]]+eng@10\.0\.0\.7:22[[:space:]]+worker[[:space:]]+primary[[:space:]]+up[[:space:]]+-[[:space:]]+-[[:space:]]+-[[:space:]]+-[[:space:]]+-$' <<<"$out" || fail "oldw row: $out"
    grep -Eq '^stoppedonly[[:space:]]+eng@10\.0\.0\.8:22[[:space:]]+worker[[:space:]]+primary[[:space:]]+up[[:space:]]+ok[[:space:]]+3 stopped[[:space:]]+-[[:space:]]+linux/arm64[[:space:]]+1\.8\.0$' <<<"$out" || fail "stoppedonly row: $out"
}

t_parallel_probing_finishes_in_one_timeout_window() {
    reset_env
    cat >"$home/pool.conf" <<'CONF'
h1 eng 10.0.0.2 22
h2 eng 10.0.0.3 22
h3 eng 10.0.0.4 22
CONF
    : >"$SH_CTL/hang_host.docker.internal"
    : >"$SH_CTL/hang_10.0.0.2"
    : >"$SH_CTL/hang_10.0.0.3"
    : >"$SH_CTL/hang_10.0.0.4"

    local t0=$SECONDS elapsed
    CODEO_POOL_TIMEOUT=2 run_hosts
    elapsed=$((SECONDS - t0))
    [[ "$rc" -eq 0 ]] || fail "rc=$rc err=$err"
    # 4 hung hosts with 2s timeout would take >=8s sequentially; parallel should finish well under 6s.
    ((elapsed < 6)) || fail "took ${elapsed}s for 4 hung hosts with CODEO_POOL_TIMEOUT=2 (expected parallel)"
    [[ "$(grep -c 'timeout' <<<"$out")" -eq 4 ]] || fail "expected 4 timeout rows: $out"
}

t_unprobed_when_controller_cannot_use_key() {
    local case_name
    for case_name in docker_down volume_missing image_missing key_missing probe_run_fail no_serve_conf; do
        reset_env
        printf 'w1 eng 10.0.0.2 22\n' >"$home/pool.conf"
        case "$case_name" in
            docker_down) : >"$SH_CTL/docker_info_fail" ;;
            volume_missing) : >"$SH_CTL/volume_missing" ;;
            image_missing) : >"$SH_CTL/image_missing" ;;
            key_missing) rm -f "$SH_VOL/id_ed25519" ;;
            probe_run_fail) echo 125 >"$SH_CTL/probe_run_rc" ;;
            no_serve_conf) rm -f "$home/serve.conf" "$home/serve.known_hosts" ;;
        esac
        run_hosts
        [[ "$rc" -eq 0 ]] || fail "$case_name: rc=$rc err=$err"
        grep -q '^HOST' <<<"$out" || fail "$case_name: missing table header: $out"
        grep -Eq '^w1[[:space:]]+eng@10\.0\.0\.2:22[[:space:]]+worker[[:space:]]+primary[[:space:]]+unprobed[[:space:]]+-[[:space:]]+-[[:space:]]+-[[:space:]]+-[[:space:]]+-$' <<<"$out" ||
            fail "$case_name: missing unprobed row: $out"
        [[ "$err" == "pool: could not probe hosts: "* ]] || fail "$case_name: expected stderr reason, got: $err"
        [[ ! -s "$SH_CTL/gh.log" ]] || fail "$case_name: called gh"
    done

    # Docker missing completely from PATH.
    reset_env
    printf 'w1 eng 10.0.0.2 22\n' >"$home/pool.conf"
    local ndp
    ndp=$(mk_nodocker_path)
    rc=0
    CODEO_SERVE_HOME="$home" PATH="$ndp" "$bash_abs" "$pool" hosts >"$scratch/out" 2>"$scratch/err" || rc=$?
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
    [[ "$rc" -eq 0 ]] || fail "docker_missing: rc=$rc err=$err"
    grep -q 'unprobed' <<<"$out" || fail "docker_missing: missing unprobed: $out"
    [[ "$err" == *"docker is not installed"* ]] || fail "docker_missing: unexpected stderr: $err"
}

t_unconfigured_empty_worker_refused_bad_pool_and_plain() {
    # Unconfigured host with no pool.conf -> prints nothing, exit 0.
    reset_env
    rm -f "$home/serve.conf" "$home/serve.known_hosts" "$home/pool.conf"
    run_hosts
    [[ "$rc" -eq 0 && -z "$out" && -z "$err" ]] || fail "empty unconfigured: rc=$rc out=$out err=$err"

    # Worker host -> refused, exit 1.
    reset_env
    printf 'repo_url=x\nuser=eng\nport=22\nowner=tester\nname=box\nrole=worker\n' >"$home/serve.conf"
    run_hosts
    [[ "$rc" -eq 1 && "$err" == *"this host is a worker (box)"* && -z "$out" ]] || fail "worker: rc=$rc out=$out err=$err"
    run_hosts --plain
    [[ "$rc" -eq 1 && "$err" == *"this host is a worker (box)"* && -z "$out" ]] || fail "worker --plain: rc=$rc out=$out err=$err"

    # Bad pool.conf -> fails exit 1.
    reset_env
    printf 'BAD eng 10.0.0.2 22\n' >"$home/pool.conf"
    run_hosts
    [[ "$rc" -eq 1 && -z "$out" ]] || fail "bad pool.conf: rc=$rc out=$out"
    run_hosts --plain
    [[ "$rc" -eq 1 && -z "$out" ]] || fail "bad pool.conf --plain: rc=$rc out=$out"

    # --plain probes nothing (no docker or ssh calls) and preserves caps.
    reset_env
    printf 'w1 eng 10.0.0.2 2222 caps=macos,xcode\n' >"$home/pool.conf"
    run_hosts --plain
    [[ "$rc" -eq 0 && -z "$err" ]] || fail "--plain: rc=$rc err=$err"
    [[ "$out" == $'local eng@host.docker.internal:22\nw1 eng@10.0.0.2:2222 [macos,xcode]' ]] || fail "--plain out: $out"
    [[ ! -s "$SH_CTL/docker.log" ]] || fail "--plain called docker: $(<"$SH_CTL/docker.log")"
    [[ ! -s "$SH_CTL/ssh.log" ]] || fail "--plain called ssh: $(<"$SH_CTL/ssh.log")"
    [[ ! -s "$SH_CTL/gh.log" ]] || fail "--plain called gh: $(<"$SH_CTL/gh.log")"
}

t_tty_spinner_no_color_and_progress_off() {
    local pty="$scratch/pty_run"
    if ! make_pty_run "$pty" "$bash_abs" 2>/dev/null; then
        return 0
    fi

    reset_env
    printf 'w1 eng 10.0.0.2 22\n' >"$home/pool.conf"
    printf 'serve: info\ndocker=ok\nrunning=1\nstopped=0\nplatform=linux/amd64\ncodeo=1.8.0\n' >"$SH_CTL/out_host.docker.internal_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=macos/arm64\ncodeo=1.8.0\n' >"$SH_CTL/out_10.0.0.2_info"
    printf '0.6\n' >"$SH_CTL/delay_10.0.0.2"

    # 1. UTF-8 TTY with color: spinner frames + cursor hide/show + clean stdout table.
    local tr_utf8="$scratch/tty_utf8" stdout_utf8="$scratch/stdout_utf8"
    TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8 NO_COLOR= CODEO_PROGRESS= \
        "$pty" "$tr_utf8" "CODEO_SERVE_HOME='$home' PATH='$scratch/bin:$PATH' '$bash_abs' '$pool' hosts >'$stdout_utf8'" >/dev/null 2>&1 || true
    grep -q 'probing 2 pool hosts' "$tr_utf8" || fail "UTF-8 TTY missing spinner label: $(cat -v "$tr_utf8")"
    grep -Eq '◰|◳|◲|◱' "$tr_utf8" || fail "UTF-8 TTY missing quadrant spinner glyph: $(cat -v "$tr_utf8")"
    grep -qF $'\033[?25l' "$tr_utf8" || fail "UTF-8 TTY did not hide cursor"
    grep -qF $'\033[?25h' "$tr_utf8" || fail "UTF-8 TTY did not restore cursor"
    grep -q '^HOST' "$stdout_utf8" || fail "UTF-8 TTY stdout missing table: $(cat "$stdout_utf8")"
    ! grep -q $'\033' "$stdout_utf8" || fail "UTF-8 TTY stdout contained ANSI escapes"

    # 2. NO_COLOR=1 on TTY: zero ANSI escape sequences.
    local tr_nc="$scratch/tty_nc" stdout_nc="$scratch/stdout_nc"
    TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8 NO_COLOR=1 CODEO_PROGRESS= \
        "$pty" "$tr_nc" "CODEO_SERVE_HOME='$home' PATH='$scratch/bin:$PATH' '$bash_abs' '$pool' hosts >'$stdout_nc'" >/dev/null 2>&1 || true
    grep -q 'probing 2 pool hosts' "$tr_nc" || fail "NO_COLOR TTY missing spinner label: $(cat -v "$tr_nc")"
    ! grep -q $'\033' "$tr_nc" || fail "NO_COLOR TTY emitted ANSI escapes: $(cat -v "$tr_nc")"

    # 3. CODEO_PROGRESS=0 on TTY: completely silent stderr.
    local tr_off="$scratch/tty_off" stdout_off="$scratch/stdout_off"
    TERM=xterm-256color LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8 NO_COLOR= CODEO_PROGRESS=0 \
        "$pty" "$tr_off" "CODEO_SERVE_HOME='$home' PATH='$scratch/bin:$PATH' '$bash_abs' '$pool' hosts >'$stdout_off'" >/dev/null 2>&1 || true
    ! grep -q 'probing 2 pool hosts' "$tr_off" || fail "CODEO_PROGRESS=0 emitted spinner: $(cat -v "$tr_off")"
    grep -q '^HOST' "$stdout_off" || fail "CODEO_PROGRESS=0 stdout missing table"

    # 4. ASCII fallback on LC_ALL=C / TERM=dumb TTY: no UTF-8 quadrant glyphs.
    local tr_ascii="$scratch/tty_ascii" stdout_ascii="$scratch/stdout_ascii"
    TERM=dumb LC_ALL=C LANG=C NO_COLOR=1 CODEO_PROGRESS= \
        "$pty" "$tr_ascii" "CODEO_SERVE_HOME='$home' PATH='$scratch/bin:$PATH' '$bash_abs' '$pool' hosts >'$stdout_ascii'" >/dev/null 2>&1 || true
    grep -q 'probing 2 pool hosts' "$tr_ascii" || fail "ASCII TTY missing spinner label: $(cat -v "$tr_ascii")"
    ! grep -Eq '◰|◳|◲|◱' "$tr_ascii" || fail "ASCII TTY emitted UTF-8 glyphs"

    # 5. CODEO_PROGRESS=1 on non-TTY: plain progress line on stderr, clean stdout table.
    rc=0
    CODEO_PROGRESS=1 CODEO_SERVE_HOME="$home" PATH="$scratch/bin:$PATH" "$bash_abs" "$pool" hosts >"$scratch/out" 2>"$scratch/err" || rc=$?
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
    [[ "$rc" -eq 0 ]] || fail "CODEO_PROGRESS=1 non-TTY rc=$rc"
    [[ "$err" == *"probing 2 pool hosts..."* ]] || fail "CODEO_PROGRESS=1 non-TTY stderr: $err"
    ! grep -q $'\033' <<<"$err" || fail "CODEO_PROGRESS=1 non-TTY emitted ANSI escapes"
    grep -q '^HOST' <<<"$out" || fail "CODEO_PROGRESS=1 non-TTY stdout missing table"
}

cases=(
    t_healthy_table_columns_alignment_and_key_only_auth
    t_mixed_failures_older_worker_ping_fallback_and_docker_down
    t_parallel_probing_finishes_in_one_timeout_window
    t_unprobed_when_controller_cannot_use_key
    t_unconfigured_empty_worker_refused_bad_pool_and_plain
    t_tty_spinner_no_color_and_progress_off
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
