#!/usr/bin/env bash
# Tests for priority/load-aware pool scheduling, controller fallback tier, live load metrics in codeo-serve.sh info,
# `codeo serve add` scheduling flags, `codeo serve set`, `codeo-pool.sh pick`, fast parallel offline skip,
# and `codeo issue` controller-fallback auto-dispatch (#622).
#
#   bash tests/pool-scheduling.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"
# shellcheck source=fixtures/path-without.sh
source "$(dirname "${BASH_SOURCE[0]}")/fixtures/path-without.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
serve_sh="$repo/.devcontainer/codeo-serve.sh"
pool_sh="$repo/.devcontainer/codeo-pool.sh"
codeo_sh="$repo/.devcontainer/codeo"
bash_abs=$(command -v bash)

failures=0
current=""

fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

mkdir -p "$scratch/bin" "$scratch/ctl" "$scratch/vol" "$scratch/home"
base_path=$(path_without "$scratch/sys" agy claude)
export PS_CTL="$scratch/ctl"
export PS_VOL="$scratch/vol"
export PS_BASH="$bash_abs"

# Stub docker: answers info, volume inspect, image inspect, ps, and runs probe_script locally with /d mapped to $PS_VOL.
cat >"$scratch/bin/docker" <<'STUB'
#!/bin/bash
echo "docker $*" >>"$PS_CTL/docker.log"
case "$1" in
    info)
        [[ ! -f "$PS_CTL/docker_info_fail" ]] || exit 1
        exit 0
        ;;
    ps)
        [[ ! -f "$PS_CTL/docker_ps_out" ]] || cat "$PS_CTL/docker_ps_out"
        exit 0
        ;;
    volume)
        case "$2" in
            inspect) [[ ! -f "$PS_CTL/volume_missing" ]] ;;
            *) exit 0 ;;
        esac
        ;;
    image)
        [[ ! -f "$PS_CTL/image_missing" ]]
        ;;
    run)
        if [[ "$*" == *"probe_script"* || "$*" == *"ssh -F /dev/null"* ]]; then
            script_arg="${!#}"
            rewritten=$(printf '%s\n' "$script_arg" | sed -e "s#/d/#$PS_VOL/#g")
            exec "$PS_BASH" -c "$rewritten"
        fi
        # serve sync / add helper containers (write pool.conf, read public key, etc.)
        if [[ "$*" == *"id_ed25519"* && "$*" == *"ssh-keygen"* ]]; then
            echo "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAITestKey"
            exit 0
        fi
        if [[ "$*" == *"cat > /d/pool.conf"* || "$*" == *"pool.conf"* ]]; then
            # Best-effort capture of stdin if any.
            cat >"$PS_CTL/last_sync_stdin" 2>/dev/null || true
            exit 0
        fi
        exit 0
        ;;
esac
exit 0
STUB

# Stub ssh: logs every invocation and answers per address + request word from $PS_CTL.
cat >"$scratch/bin/ssh" <<'STUB'
#!/bin/bash
log_line="ssh"
for a in "$@"; do log_line="$log_line [$a]"; done
printf '%s\n' "$log_line" >>"$PS_CTL/ssh.log"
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
if [[ -f "$PS_CTL/delay_${addr}" ]]; then
    sleep "$(cat "$PS_CTL/delay_${addr}")"
fi
if [[ -f "$PS_CTL/hang_${addr}" ]]; then
    exec sleep 30
fi
if [[ -f "$PS_CTL/err_${key}" ]]; then
    cat "$PS_CTL/err_${key}" >&2
elif [[ -f "$PS_CTL/err_${addr}" ]]; then
    cat "$PS_CTL/err_${addr}" >&2
fi
if [[ -f "$PS_CTL/out_${key}" ]]; then
    cat "$PS_CTL/out_${key}"
elif [[ -f "$PS_CTL/out_${addr}" ]]; then
    cat "$PS_CTL/out_${addr}"
fi
if [[ -f "$PS_CTL/rc_${key}" ]]; then
    exit "$(cat "$PS_CTL/rc_${key}")"
fi
if [[ -f "$PS_CTL/rc_${addr}" ]]; then
    exit "$(cat "$PS_CTL/rc_${addr}")"
fi
exit 0
STUB

cat >"$scratch/bin/gh" <<'STUB'
#!/bin/bash
case "$1 $2" in
    "api user") echo "tester"; exit 0 ;;
esac
exit 0
STUB

chmod +x "$scratch/bin/docker" "$scratch/bin/ssh" "$scratch/bin/gh"

reset_env() {
    rm -rf "$PS_CTL" "$PS_VOL" "$scratch/serve_home"
    mkdir -p "$PS_CTL" "$PS_VOL" "$scratch/serve_home"
    printf 'repo_url=https://github.com/kbajpai/codeo.git\nuser=eng\nport=22\nowner=tester\nname=local\nrole=controller\nkind=installed\n' >"$scratch/serve_home/serve.conf"
    printf 'host.docker.internal ssh-ed25519 LOCALKEY\n' >"$scratch/serve_home/serve.known_hosts"
    printf 'FAKEKEY\n' >"$PS_VOL/id_ed25519"
    printf 'host.docker.internal ssh-ed25519 LOCALKEY\n' >"$PS_VOL/known_hosts"
}

run_pool() {
    rc=0
    CODEO_SERVE_HOME="$scratch/serve_home" PATH="$scratch/bin:$PATH" "$bash_abs" "$pool_sh" "$@" >"$scratch/out" 2>"$scratch/err" || rc=$?
    out=$(<"$scratch/out")
    err=$(<"$scratch/err")
}

t_serve_info_reports_live_load_metrics_on_linux() {
    reset_env
    printf 'tester\trunning\ntester\trunning\ntester\texited\n' >"$PS_CTL/docker_ps_out"
    printf '3.00 2.10 1.50 2/300 12345\n' >"$scratch/fake_loadavg"
    # Provide deterministic nproc=12 stub.
    cat >"$scratch/bin/nproc" <<'STUB'
#!/bin/bash
echo 12
STUB
    chmod +x "$scratch/bin/nproc"
    local info_out info_rc=0
    info_out=$(CODEO_SERVE_HOME="$scratch/serve_home" CODEO_PROC_LOADAVG="$scratch/fake_loadavg" \
        PATH="$scratch/bin:$PATH" SSH_ORIGINAL_COMMAND="info" "$bash_abs" "$serve_sh" request 2>"$scratch/err") || info_rc=$?
    rm -f "$scratch/bin/nproc"
    [[ "$info_rc" -eq 0 ]] || fail "serve info rc=$info_rc err=$(<"$scratch/err")"
    grep -qxF 'serve: info' <<<"$info_out" || fail "missing header: $info_out"
    grep -qxF 'docker=ok' <<<"$info_out" || fail "missing docker=ok: $info_out"
    grep -qxF 'running=2' <<<"$info_out" || fail "missing running=2: $info_out"
    grep -qxF 'stopped=1' <<<"$info_out" || fail "missing stopped=1: $info_out"
    if [[ "$(uname -s)" == Linux ]]; then
        grep -qxF 'cores=12' <<<"$info_out" || fail "missing cores=12: $info_out"
        grep -qxF 'load1=3.00' <<<"$info_out" || fail "missing load1=3.00: $info_out"
        grep -qxF 'load_norm=0.25' <<<"$info_out" || fail "missing load_norm=0.25: $info_out"
    else
        grep -q '^cores=' <<<"$info_out" || fail "missing cores= line: $info_out"
        grep -q '^load1=' <<<"$info_out" || fail "missing load1= line: $info_out"
        grep -q '^load_norm=' <<<"$info_out" || fail "missing load_norm= line: $info_out"
    fi
}

t_pick_prefers_least_loaded_primary_worker_over_controller_fallback() {
    reset_env
    cat >"$scratch/serve_home/pool.conf" <<'CONF'
spark eng 10.0.0.2 22 caps=linux,docker priority=10 max_containers=4 max_load=0.85
i9 eng 10.0.0.3 22 caps=linux,docker priority=10 max_containers=6 max_load=0.85
CONF
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.10.0\ncores=8\nload1=0.05\nload_norm=0.01\n' >"$PS_CTL/out_host.docker.internal_info"
    printf 'serve: info\ndocker=ok\nrunning=2\nstopped=0\nplatform=linux/arm64\ncodeo=1.10.0\ncores=16\nload1=8.00\nload_norm=0.50\n' >"$PS_CTL/out_10.0.0.2_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.10.0\ncores=20\nload1=2.00\nload_norm=0.10\n' >"$PS_CTL/out_10.0.0.3_info"

    run_pool pick --caps linux
    [[ "$rc" -eq 0 && "$out" == "i9" ]] || fail "expected i9, got rc=$rc out=$out err=$err"
    [[ -z "$err" ]] || fail "unexpected stderr on primary pick: $err"

    # When i9 has higher load than spark, spark wins.
    printf 'serve: info\ndocker=ok\nrunning=3\nstopped=0\nplatform=linux/amd64\ncodeo=1.10.0\ncores=20\nload1=15.00\nload_norm=0.75\n' >"$PS_CTL/out_10.0.0.3_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/arm64\ncodeo=1.10.0\ncores=16\nload1=1.60\nload_norm=0.10\n' >"$PS_CTL/out_10.0.0.2_info"
    run_pool pick --caps linux
    [[ "$rc" -eq 0 && "$out" == "spark" ]] || fail "expected spark when i9 loaded, got rc=$rc out=$out err=$err"
}

t_pick_spills_over_to_local_when_primary_workers_down_or_overloaded() {
    reset_env
    cat >"$scratch/serve_home/pool.conf" <<'CONF'
i9 eng 10.0.0.3 22 priority=5 max_containers=4 max_load=0.80
spark eng 10.0.0.2 22 priority=10 max_containers=2 max_load=0.80
CONF
    # i9 is offline (dual-boot Windows), spark is over max_containers (2/2), local is healthy fallback.
    echo 255 >"$PS_CTL/rc_10.0.0.3"
    printf 'ssh: connect to host 10.0.0.3 port 22: No route to host\n' >"$PS_CTL/err_10.0.0.3"
    printf 'serve: info\ndocker=ok\nrunning=2\nstopped=0\nplatform=linux/arm64\ncodeo=1.10.0\ncores=16\nload1=1.60\nload_norm=0.10\n' >"$PS_CTL/out_10.0.0.2_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.10.0\ncores=8\nload1=0.40\nload_norm=0.05\n' >"$PS_CTL/out_host.docker.internal_info"

    run_pool pick
    [[ "$rc" -eq 0 && "$out" == "local" ]] || fail "expected local spillover, got rc=$rc out=$out err=$err"
    [[ "$err" == *"pool: spilling over to local (primary workers unavailable:"* ]] || fail "missing spillover notice: $err"
    [[ "$err" == *"i9 down"* ]] || fail "missing i9 down reason: $err"
    [[ "$err" == *"spark 2/2 containers"* ]] || fail "missing spark threshold reason: $err"

    # Also test max_load threshold spillover.
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/arm64\ncodeo=1.10.0\ncores=16\nload1=14.40\nload_norm=0.90\n' >"$PS_CTL/out_10.0.0.2_info"
    run_pool pick
    [[ "$rc" -eq 0 && "$out" == "local" ]] || fail "expected local spillover on load, got rc=$rc out=$out err=$err"
    [[ "$err" == *"spark load 0.90>=0.80"* ]] || fail "missing load threshold reason: $err"
}

t_pick_honors_explicit_host_override_and_linux_worker_format_target() {
    reset_env
    cat >"$scratch/serve_home/pool.conf" <<'CONF'
studio eng 10.0.0.4 22 caps=macos,xcode priority=5
i9 eng 10.0.0.3 2222 caps=linux,docker priority=10
CONF
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=macos/arm64\ncodeo=1.10.0\ncores=12\nload1=0.60\nload_norm=0.05\n' >"$PS_CTL/out_10.0.0.4_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.10.0\ncores=20\nload1=1.00\nload_norm=0.05\n' >"$PS_CTL/out_10.0.0.3_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.10.0\ncores=8\nload1=0.40\nload_norm=0.05\n' >"$PS_CTL/out_host.docker.internal_info"

    # Explicit --host local always selects local regardless of fallback tier.
    run_pool pick --host local
    [[ "$rc" -eq 0 && "$out" == "local" && -z "$err" ]] || fail "--host local failed: rc=$rc out=$out err=$err"

    # --linux-worker --format target excludes macos and local, returning i9 target with port.
    run_pool pick --linux-worker --format target
    [[ "$rc" -eq 0 && "$out" == $'i9\teng@10.0.0.3\t2222' ]] || fail "--linux-worker target failed: rc=$rc out=$out err=$err"

    # If i9 is offline, --linux-worker exits non-zero (never picks studio or local).
    echo 255 >"$PS_CTL/rc_10.0.0.3"
    run_pool pick --linux-worker --format target
    [[ "$rc" -ne 0 ]] || fail "--linux-worker should fail when only macos/local are up: out=$out"
}

t_serve_set_updates_local_and_workers_and_validates_values() {
    reset_env
    printf 'i9 eng 10.0.0.3 22 caps=linux\n' >"$scratch/serve_home/pool.conf"

    # Update local to active with priority 15 and thresholds.
    run_pool set local --active --priority 15 --max-containers 3 --max-load 0.75
    [[ "$rc" -eq 0 ]] || fail "set local rc=$rc err=$err"
    grep -qxF 'controller_role=active' "$scratch/serve_home/serve.conf" || fail "missing controller_role=active"
    grep -qxF 'priority=15' "$scratch/serve_home/serve.conf" || fail "missing priority=15"
    grep -qxF 'max_containers=3' "$scratch/serve_home/serve.conf" || fail "missing max_containers=3"
    grep -qxF 'max_load=0.75' "$scratch/serve_home/serve.conf" || fail "missing max_load=0.75"

    # Switch local back to fallback and clear thresholds.
    run_pool set local --fallback --priority default --max-containers none --max-load 0
    [[ "$rc" -eq 0 ]] || fail "set local clear rc=$rc err=$err"
    grep -qxF 'controller_role=fallback' "$scratch/serve_home/serve.conf" || fail "missing controller_role=fallback"
    ! grep -q '^priority=' "$scratch/serve_home/serve.conf" || fail "priority was not cleared"
    ! grep -q '^max_containers=' "$scratch/serve_home/serve.conf" || fail "max_containers was not cleared"
    ! grep -q '^max_load=' "$scratch/serve_home/serve.conf" || fail "max_load was not cleared"

    # Update worker i9 in pool.conf while preserving caps=linux.
    run_pool set i9 --priority 5 --max-containers 8 --max-load 0.90
    [[ "$rc" -eq 0 ]] || fail "set i9 rc=$rc err=$err"
    grep -qxF 'i9 eng 10.0.0.3 22 caps=linux priority=5 max_containers=8 max_load=0.90' "$scratch/serve_home/pool.conf" ||
        fail "unexpected pool.conf line: $(<"$scratch/serve_home/pool.conf")"

    # Validation rejects invalid values and unknown hosts.
    run_pool set i9 --priority 0
    [[ "$rc" -eq 1 ]] || fail "expected rc=1 for priority 0, got $rc"
    run_pool set i9 --max-load -1
    [[ "$rc" -eq 1 ]] || fail "expected rc=1 for negative max-load, got $rc"
    run_pool set nosuch --priority 5
    [[ "$rc" -eq 1 ]] || fail "expected rc=1 for unknown host, got $rc"
}

t_offline_dual_boot_worker_skipped_fast_in_parallel() {
    reset_env
    cat >"$scratch/serve_home/pool.conf" <<'CONF'
i9 eng 10.0.0.3 22 priority=5
spark eng 10.0.0.2 22 priority=10
CONF
    : >"$PS_CTL/hang_10.0.0.3"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/arm64\ncodeo=1.10.0\ncores=16\nload1=0.80\nload_norm=0.05\n' >"$PS_CTL/out_10.0.0.2_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.10.0\ncores=8\nload1=0.40\nload_norm=0.05\n' >"$PS_CTL/out_host.docker.internal_info"

    local t0=$SECONDS elapsed
    CODEO_POOL_TIMEOUT=2 CODEO_POOL_CONNECT_TIMEOUT=1 run_pool pick
    elapsed=$((SECONDS - t0))
    [[ "$rc" -eq 0 && "$out" == "spark" ]] || fail "expected spark when i9 hangs, got rc=$rc out=$out err=$err"
    ((elapsed < 6)) || fail "took ${elapsed}s (expected bounded parallel skip)"
    grep -qF '[-o] [ConnectTimeout=1] [-o] [ConnectionAttempts=1]' "$PS_CTL/ssh.log" ||
        fail "missing ConnectTimeout=1 and ConnectionAttempts=1: $(<"$PS_CTL/ssh.log")"
}

t_codeo_issue_auto_dispatches_when_controller_marked_fallback() {
    reset_env
    printf 'controller_role=fallback\n' >>"$scratch/serve_home/serve.conf"
    printf 'i9 eng 10.0.0.3 22 priority=5\n' >"$scratch/serve_home/pool.conf"
    local chome="$scratch/codeo_home"
    mkdir -p "$chome"
    # Stub codeo-pool.sh inside $chome to verify `codeo issue` delegates to pick + start.
    cat >"$chome/codeo-pool.sh" <<'STUB'
#!/bin/bash
echo "pool_stub $*" >>"$PS_CTL/codeo_pool.log"
case "$1" in
    pick) echo "i9"; exit 0 ;;
    start) echo "started-remote:$*"; exit 0 ;;
    holder) exit 3 ;;
esac
exit 0
STUB
    cat >"$chome/codeo-container.sh" <<'STUB'
#!/bin/bash
echo "container_stub $*" >>"$PS_CTL/codeo_container.log"
exit 0
STUB
    for s in codeo-sandbox.sh codeo-host.sh codeo-track.sh; do
        printf '#!/bin/bash\nexit 0\n' >"$chome/$s"
    done
    chmod +x "$chome/codeo-pool.sh" "$chome/codeo-container.sh" "$chome/codeo-sandbox.sh" "$chome/codeo-host.sh" "$chome/codeo-track.sh"

    local out_i err_i rc_i=0
    out_i=$(CODEO_HOME="$chome" CODEO_SERVE_HOME="$scratch/serve_home" CODEO_NO_MAN_PAGE=1 \
        CODEO_HOST_MODE="" ANTIGRAVITY_AGENT="" ANTIGRAVITY_CONVERSATION_ID="" \
        PATH="$scratch/bin:$base_path" "$bash_abs" "$codeo_sh" issue 42 feat/42-test 2>"$scratch/err") || rc_i=$?
    err_i=$(<"$scratch/err")
    [[ "$rc_i" -eq 0 ]] || fail "codeo issue auto-dispatch rc=$rc_i out=$out_i err=$err_i"
    grep -qF 'pool_stub pick' "$PS_CTL/codeo_pool.log" || fail "codeo issue did not call pool pick: $(cat "$PS_CTL/codeo_pool.log" 2>/dev/null)"
    grep -qF 'pool_stub start --runtime container --engine claude i9 42 feat/42-test' "$PS_CTL/codeo_pool.log" || fail "codeo issue did not dispatch to i9: $(cat "$PS_CTL/codeo_pool.log" 2>/dev/null)"
    [[ ! -s "$PS_CTL/codeo_container.log" ]] || fail "codeo issue ran local container script unexpectedly"
}

t_codeo_issue_and_serve_hosts_agree_on_controller_role() {
    local mode chome out_i err_i rc_i hosts_tier want_tier want_dispatch extra_args
    for mode in default fallback active prio10 prio11 host_local no_workers comments_only; do
        reset_env
        printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.12.1\ncores=8\nload1=0.40\nload_norm=0.05\n' >"$PS_CTL/out_host.docker.internal_info"
        printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.12.1\ncores=20\nload1=1.00\nload_norm=0.05\n' >"$PS_CTL/out_10.0.0.3_info"
        extra_args=()
        case "$mode" in
            default)
                printf 'i9 eng 10.0.0.3 22 priority=5\n' >"$scratch/serve_home/pool.conf"
                want_tier=fallback
                want_dispatch=1
                ;;
            fallback)
                printf 'controller_role=fallback\n' >>"$scratch/serve_home/serve.conf"
                printf 'i9 eng 10.0.0.3 22 priority=5\n' >"$scratch/serve_home/pool.conf"
                want_tier=fallback
                want_dispatch=1
                ;;
            active)
                printf 'controller_role=active\n' >>"$scratch/serve_home/serve.conf"
                printf 'i9 eng 10.0.0.3 22 priority=5\n' >"$scratch/serve_home/pool.conf"
                want_tier=active
                want_dispatch=0
                ;;
            prio10)
                printf 'priority=10\n' >>"$scratch/serve_home/serve.conf"
                printf 'i9 eng 10.0.0.3 22 priority=5\n' >"$scratch/serve_home/pool.conf"
                want_tier=p10
                want_dispatch=0
                ;;
            prio11)
                printf 'priority=11\n' >>"$scratch/serve_home/serve.conf"
                printf 'i9 eng 10.0.0.3 22 priority=5\n' >"$scratch/serve_home/pool.conf"
                want_tier=p11
                want_dispatch=1
                ;;
            host_local)
                printf 'i9 eng 10.0.0.3 22 priority=5\n' >"$scratch/serve_home/pool.conf"
                want_tier=fallback
                want_dispatch=0
                extra_args=(--host local)
                ;;
            no_workers)
                want_tier=local
                want_dispatch=0
                ;;
            comments_only)
                printf '# only a comment\n   \n' >"$scratch/serve_home/pool.conf"
                want_tier=local
                want_dispatch=0
                ;;
        esac

        # 1. Verify `codeo serve hosts` (`codeo-pool.sh hosts`) reports the expected TIER for local.
        CODEO_PROGRESS=0 run_pool hosts
        [[ "$rc" -eq 0 ]] || fail "$mode: hosts rc=$rc err=$err"
        hosts_tier=$(awk '$1 == "local" { print $4; exit }' <<<"$out")
        [[ "$hosts_tier" == "$want_tier" ]] || fail "$mode: hosts TIER='$hosts_tier', want '$want_tier' (out: $out)"

        # 2. Verify `codeo issue 42 feat/42-test` agrees with `codeo serve hosts`.
        chome="$scratch/codeo_home_$mode"
        rm -rf "$chome"
        mkdir -p "$chome"
        cat >"$chome/codeo-pool.sh" <<'STUB'
#!/bin/bash
echo "pool_stub $*" >>"$PS_CTL/codeo_pool.log"
case "$1" in
    pick) echo "i9"; exit 0 ;;
    start) echo "started-remote:$*"; exit 0 ;;
    holder) exit 3 ;;
esac
exit 0
STUB
        cat >"$chome/codeo-container.sh" <<'STUB'
#!/bin/bash
echo "container_stub $*" >>"$PS_CTL/codeo_container.log"
exit 0
STUB
        for s in codeo-sandbox.sh codeo-host.sh codeo-track.sh; do
            printf '#!/bin/bash\nexit 0\n' >"$chome/$s"
        done
        chmod +x "$chome/codeo-pool.sh" "$chome/codeo-container.sh" "$chome/codeo-sandbox.sh" "$chome/codeo-host.sh" "$chome/codeo-track.sh"

        rc_i=0
        out_i=$(CODEO_HOME="$chome" CODEO_SERVE_HOME="$scratch/serve_home" CODEO_NO_MAN_PAGE=1 \
            CODEO_HOST_MODE="" ANTIGRAVITY_AGENT="" ANTIGRAVITY_CONVERSATION_ID="" \
            PATH="$scratch/bin:$base_path" "$bash_abs" "$codeo_sh" issue 42 feat/42-test ${extra_args[@]+"${extra_args[@]}"} 2>"$scratch/err") || rc_i=$?
        err_i=$(<"$scratch/err")
        [[ "$rc_i" -eq 0 ]] || fail "$mode: codeo issue rc=$rc_i out=$out_i err=$err_i"

        if [[ "$want_dispatch" == 1 ]]; then
            grep -qF 'pool_stub pick' "$PS_CTL/codeo_pool.log" ||
                fail "$mode: codeo issue did not call pool pick: $(cat "$PS_CTL/codeo_pool.log" 2>/dev/null)"
            grep -qF 'pool_stub start --runtime container --engine claude i9 42 feat/42-test' "$PS_CTL/codeo_pool.log" ||
                fail "$mode: codeo issue did not dispatch to i9: $(cat "$PS_CTL/codeo_pool.log" 2>/dev/null)"
            [[ ! -s "$PS_CTL/codeo_container.log" ]] ||
                fail "$mode: codeo issue ran local container script unexpectedly"
        else
            ! grep -qF 'pool_stub pick' "$PS_CTL/codeo_pool.log" 2>/dev/null ||
                fail "$mode: codeo issue called pool pick unexpectedly: $(cat "$PS_CTL/codeo_pool.log" 2>/dev/null)"
            grep -qF 'container_stub issue 42 feat/42-test' "$PS_CTL/codeo_container.log" ||
                fail "$mode: codeo issue did not start locally: $(cat "$PS_CTL/codeo_container.log" 2>/dev/null)"
        fi
    done
}

t_pick_all_returns_ranked_healthy_linux_workers() {
    reset_env
    cat >"$scratch/serve_home/pool.conf" <<'CONF'
studio eng 10.0.0.4 22 caps=macos,xcode priority=5
offline eng 10.0.0.9 22 caps=linux priority=5
ubuntu eng 10.0.0.5 2222 caps=linux,docker priority=10 max_containers=4 max_load=0.85
spark eng 10.0.0.2 22 caps=linux,docker priority=10 max_containers=4 max_load=0.85
heavy eng 10.0.0.7 22 caps=linux,docker priority=10 max_containers=2 max_load=0.85
slow eng 10.0.0.6 22 caps=linux priority=20 max_containers=4 max_load=0.85
CONF
    echo 255 >"$PS_CTL/rc_10.0.0.9"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=macos/arm64\ncodeo=1.13.0\ncores=12\nload1=0.10\nload_norm=0.01\n' >"$PS_CTL/out_10.0.0.4_info"
    printf 'serve: info\ndocker=ok\nrunning=1\nstopped=0\nplatform=linux/amd64\ncodeo=1.13.0\ncores=16\nload1=6.40\nload_norm=0.40\n' >"$PS_CTL/out_10.0.0.5_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/arm64\ncodeo=1.13.0\ncores=16\nload1=1.60\nload_norm=0.10\n' >"$PS_CTL/out_10.0.0.2_info"
    printf 'serve: info\ndocker=ok\nrunning=2\nstopped=0\nplatform=linux/amd64\ncodeo=1.13.0\ncores=16\nload1=1.60\nload_norm=0.10\n' >"$PS_CTL/out_10.0.0.7_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.13.0\ncores=8\nload1=0.40\nload_norm=0.05\n' >"$PS_CTL/out_10.0.0.6_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.13.0\ncores=8\nload1=0.05\nload_norm=0.01\n' >"$PS_CTL/out_host.docker.internal_info"

    run_pool pick --linux-worker --format target --all
    local want_target
    want_target=$(printf 'spark\teng@10.0.0.2\t22\nubuntu\teng@10.0.0.5\t2222\nslow\teng@10.0.0.6\t22\nheavy\teng@10.0.0.7\t22')
    [[ "$rc" -eq 0 && "$out" == "$want_target" ]] || fail "--all target mismatch: rc=$rc out=[$out] want=[$want_target] err=$err"

    run_pool pick --linux-worker --all
    local want_names=$'spark\nubuntu\nslow\nheavy'
    [[ "$rc" -eq 0 && "$out" == "$want_names" ]] || fail "--all name mismatch: rc=$rc out=[$out] want=[$want_names] err=$err"
}

t_pick_rotates_equal_load_workers_and_preserves_load_precedence() {
    reset_env
    cat >"$scratch/serve_home/pool.conf" <<'CONF'
spark eng 10.0.0.2 22 caps=linux,docker priority=10 max_containers=4 max_load=0.85
ubuntu eng 10.0.0.5 2222 caps=linux,docker priority=10 max_containers=4 max_load=0.85
CONF
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/arm64\ncodeo=1.13.0\ncores=16\nload1=1.60\nload_norm=0.10\n' >"$PS_CTL/out_10.0.0.2_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.13.0\ncores=16\nload1=1.60\nload_norm=0.10\n' >"$PS_CTL/out_10.0.0.5_info"
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/amd64\ncodeo=1.13.0\ncores=8\nload1=0.40\nload_norm=0.05\n' >"$PS_CTL/out_host.docker.internal_info"

    # Single-host pick rotates across equally loaded, same-priority workers.
    run_pool pick
    [[ "$rc" -eq 0 && "$out" == "spark" ]] || fail "pick 1: want spark, got rc=$rc out=$out err=$err"
    run_pool pick
    [[ "$rc" -eq 0 && "$out" == "ubuntu" ]] || fail "pick 2: want ubuntu, got rc=$rc out=$out err=$err"
    run_pool pick
    [[ "$rc" -eq 0 && "$out" == "spark" ]] || fail "pick 3: want spark, got rc=$rc out=$out err=$err"

    # Explicit --host bypasses rotation and does not alter cursor (next pick still moves to ubuntu).
    run_pool pick --host spark
    [[ "$rc" -eq 0 && "$out" == "spark" ]] || fail "--host spark: rc=$rc out=$out err=$err"
    run_pool pick
    [[ "$rc" -eq 0 && "$out" == "ubuntu" ]] || fail "pick after --host: want ubuntu, got rc=$rc out=$out err=$err"

    # --linux-worker --all rotates the first-selected worker across consecutive calls.
    rm -f "$scratch/serve_home/pool-pick.cursor"
    run_pool pick --linux-worker --all
    [[ "$rc" -eq 0 && "$out" == $'spark\nubuntu' ]] || fail "--all 1: want spark/ubuntu, got rc=$rc out=[$out] err=$err"
    run_pool pick --linux-worker --all
    [[ "$rc" -eq 0 && "$out" == $'ubuntu\nspark' ]] || fail "--all 2: want ubuntu/spark, got rc=$rc out=[$out] err=$err"
    run_pool pick --linux-worker --format target --all
    local want_t
    want_t=$(printf 'spark\teng@10.0.0.2\t22\nubuntu\teng@10.0.0.5\t2222')
    [[ "$rc" -eq 0 && "$out" == "$want_t" ]] || fail "--all target 3: got rc=$rc out=[$out] want=[$want_t]"

    # Differing load scores always prefer the least-loaded worker regardless of cursor.
    printf 'serve: info\ndocker=ok\nrunning=0\nstopped=0\nplatform=linux/arm64\ncodeo=1.13.0\ncores=16\nload1=1.60\nload_norm=0.10\n' >"$PS_CTL/out_10.0.0.2_info"
    printf 'serve: info\ndocker=ok\nrunning=1\nstopped=0\nplatform=linux/amd64\ncodeo=1.13.0\ncores=16\nload1=8.00\nload_norm=0.50\n' >"$PS_CTL/out_10.0.0.5_info"
    run_pool pick
    [[ "$rc" -eq 0 && "$out" == "spark" ]] || fail "loaded pick 1: want spark, got rc=$rc out=$out"
    run_pool pick
    [[ "$rc" -eq 0 && "$out" == "spark" ]] || fail "loaded pick 2: want spark even after cursor=spark, got rc=$rc out=$out"
    run_pool pick --linux-worker --all
    [[ "$rc" -eq 0 && "$out" == $'spark\nubuntu' ]] || fail "loaded --all: want spark/ubuntu, got rc=$rc out=[$out]"
}

cases=(
    t_serve_info_reports_live_load_metrics_on_linux
    t_pick_prefers_least_loaded_primary_worker_over_controller_fallback
    t_pick_spills_over_to_local_when_primary_workers_down_or_overloaded
    t_pick_honors_explicit_host_override_and_linux_worker_format_target
    t_serve_set_updates_local_and_workers_and_validates_values
    t_offline_dual_boot_worker_skipped_fast_in_parallel
    t_codeo_issue_auto_dispatches_when_controller_marked_fallback
    t_codeo_issue_and_serve_hosts_agree_on_controller_role
    t_pick_all_returns_ranked_healthy_linux_workers
    t_pick_rotates_equal_load_workers_and_preserves_load_precedence
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
