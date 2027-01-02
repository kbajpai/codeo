#!/usr/bin/env bash
# Guards tests/update-live.sh, the live pool update run, under a stub codeo and a stub ssh: the order of the
# calls, what the log holds, the failures that give exit 1, the restore after an interrupted or failed run and
# the usage errors that run nothing. Add a case by writing a t_* function and listing it in cases=( ... ).
#
#   bash tests/update-live.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>" line per
# problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# The install directories searched on a worker, held apart so that no line writes them into a PATH (system-path.test.sh).
worker_dirs=/opt/homebrew/bin:/usr/local/bin
# shellcheck source=fixtures/system-mirror.sh
source "$repo/tests/fixtures/system-mirror.sh"
bash_abs=$(command -v bash)

failures=0
current=""

# A background bash inherits SIGINT as ignored, as under tests/run.sh with neither timeout nor gtimeout, and a
# signal ignored at entry cannot be trapped.
int_probe=0
bash -c 'trap "exit 42" INT; kill -INT $$; exit 0' || int_probe=$?
((int_probe == 42)) || echo "skip: SIGINT is ignored here, the INT cases cannot run"

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mirror="$scratch/system"
system_mirror "$mirror"

# setup <name> [<worker>...]: a fresh directory with stubs and a pool.conf of the workers (at <worker>.lan),
# each on v1.15.0. Sets dir.
setup() {
    dir="$scratch/$1"
    script="$repo/tests/update-live.sh"
    shift
    mkdir -p "$dir/bin" "$dir/serve" "$dir/state" "$dir/run"
    : >"$dir/calls"
    echo role=controller >"$dir/serve/serve.conf"
    printf '# pool\n\n' >"$dir/serve/pool.conf"
    local w
    for w in "$@"; do
        printf '%s dev %s.lan\n' "$w" "$w" >>"$dir/serve/pool.conf"
        echo 1.15.0 >"$dir/state/$w"
    done
    cat >"$dir/bin/codeo" <<'STUB'
#!/usr/bin/env bash
new=${STUB_NEW:-1.15.0}
if [[ "$*" == --version ]]; then echo "codeo $new"; exit 0; fi
echo "codeo $*" >>"$STUB_DIR/calls"
echo "${CODEO_SERVE_HOME:-}" >>"$STUB_DIR/homes"
h=${CODEO_SERVE_HOME:-${CODEO_HOME:-}}
for f in serve.conf pool.conf; do [[ ! -f "$h/$f" ]] || cat "$h/$f" >"$STUB_DIR/seen.$f"; done
{ command -v timeout; command -v gtimeout; } >>"$STUB_DIR/limits"
command -v ssh >"$STUB_DIR/ssh.path"
echo "out: $*"
echo "err: $*" >&2
# A step back that goes on on its worker after the call for it has ended, and finishes a second later.
late=""
if [[ -n "${STUB_LATE:-}" && "$*" == "update --host $STUB_LATE "* ]]; then
    late=1 v=$5
    : >"$STUB_DIR/busy.$3"
    (sleep 1; echo "${v#v}" >"$STUB_DIR/state/$3"; rm "$STUB_DIR/busy.$3") >/dev/null 2>&1 &
fi
if [[ -n "${STUB_NOCONNECT:-}" && "$*" == "update --host $STUB_NOCONNECT "* ]]; then
    echo "$3: failed: could not connect" >&2
    exit 1
fi
if [[ -n "${STUB_NOTE:-}" && ("$*" == update || "$*" == "update --host $STUB_NOTE") ]]; then
    echo "  $STUB_NOTE: codeo: note: could not update host plugin to v$new: boom" >&2
fi
if [[ -n "${STUB_SIGNAL_AFTER:-}" && "$*" == $STUB_SIGNAL_AFTER ]]; then
    : >"$STUB_DIR/signal_after_ok"
fi
if [[ -n "${STUB_FAIL:-}" && "$*" == $STUB_FAIL ]]; then exit 1; fi
if [[ -n "${STUB_SIGNAL:-}" && "$*" == $STUB_SIGNAL_AT && ! -e "$STUB_DIR/signalled" ]] &&
    [[ -z "${STUB_SIGNAL_AFTER:-}" || -e "$STUB_DIR/signal_after_ok" ]]; then
    : >"$STUB_DIR/signalled"
    if [[ -n "${STUB_SIGNAL_GROUP:-}" ]]; then
        kill -"$STUB_SIGNAL" -- "-$(<"$STUB_DIR/pid")"
    else
        kill -"$STUB_SIGNAL" "$(<"$STUB_DIR/pid")"
    fi
fi
# Signals to the run's whole process group during the restore, as a second Ctrl-C or a hangup sends them.
if [[ -n "${STUB_AGAIN:-}" && "$*" == update ]]; then
    pid=$(<"$STUB_DIR/pid")
    [[ "$(ps -o pgid= -p "$pid" | tr -d ' ')" == "$pid" ]] || { echo 'stub: the run leads no group' >&2; exit 9; }
    for s in $STUB_AGAIN; do
        kill -s "$s" -- "-$pid"
        sleep 0.3
    done
fi
# Break the run's stdout pipe mid-run: kill its reader.
if [[ -n "${STUB_BREAK_AT:-}" && "$*" == $STUB_BREAK_AT && ! -e "$STUB_DIR/broken" ]]; then
    : >"$STUB_DIR/broken"
    kill -KILL "$(<"$STUB_DIR/reader")"
    sleep 0.5
fi
case "$*" in
    "update --host "*)
        if [[ $# -ge 5 ]]; then
            v=$5
            [[ -n "$late" || "$3" == "${STUB_NOSTEP:-}" ]] || echo "${v#v}" >"$STUB_DIR/state/$3"
        else
            [[ "$3" == "${STUB_STUCK:-}" ]] || echo "$new" >"$STUB_DIR/state/$3"
        fi
        ;;
    "update --check")
        [[ -z "${STUB_CHECK_RC:-}" ]] || exit "$STUB_CHECK_RC"
        for f in "$STUB_DIR"/state/*; do [[ "$(<"$f")" == "$new" ]] || exit 100; done
        ;;
    "update --check --host "*)
        [[ -z "${STUB_CHECK_RC:-}" ]] || exit "$STUB_CHECK_RC"
        [[ "$(<"$STUB_DIR/state/$4")" == "$new" ]] || exit 100
        ;;
    update)
        for f in "$STUB_DIR"/state/*; do
            [[ "${f##*/}" == "${STUB_STUCK:-}" ]] || echo "$new" >"$f"
        done
        ;;
esac
exit 0
STUB
    cat >"$dir/bin/ssh" <<'STUB'
#!/usr/bin/env bash
echo "ssh $*" >>"$STUB_DIR/sshcalls"
for a in "$@"; do
    case $a in *@*.lan) w=${a#*@}; w=${w%.lan} ;; esac
done
if [[ "$w" == "${STUB_DOWN:-}" ]]; then echo "ssh: connect to host $w.lan: refused" >&2; exit 255; fi
last=${!#}
echo "Welcome to $w"
case $last in
    *pgrep*)
        # STUB_REAL_PROBE runs the probe here, against the processes of this machine.
        [[ -z "${STUB_REAL_PROBE:-}" ]] || exec bash -c "$last"
        if [[ "$w" == "${STUB_SIGNAL_ON_PROBE:-}" && ! -e "$STUB_DIR/probe_signalled" ]]; then
            : >"$STUB_DIR/probe_signalled"
            kill -TERM "$(<"$STUB_DIR/pid")"
        fi
        [[ "$w" != "${STUB_HANG_PROBE:-}" ]] || exec sleep 30
        if [[ "$w" == "${STUB_NOPGREP:-}" ]]; then echo update-live-probe=127
        elif [[ -e "$STUB_DIR/busy.$w" ]]; then echo update-live-probe=0
        else echo update-live-probe=1
        fi
        ;;
    *serve.conf*) [[ ! -f "$STUB_DIR/conf.$w" ]] || cat "$STUB_DIR/conf.$w" ;;
    *)
        [[ "$w" != "${STUB_HANG:-}" ]] || exec sleep 30
        # A worker's path= puts another codeo first.
        if [[ "$last" == *'PATH=/opt/w/bin:$PATH "$c" --version'* ]]; then echo 'codeo 9.9.9'
        else echo "codeo $(<"$STUB_DIR/state/$w")"
        fi
        ;;
esac
STUB
    chmod +x "$dir/bin/codeo" "$dir/bin/ssh"
}

# live [VAR=value ...] -- [<args>...]: run tests/update-live.sh in $dir/run; sets out, rc and log (the default
# log's content). With group=1 the run leads a process group of its own.
group=""
live() {
    local -a vars=()
    while [[ $# -gt 0 && "$1" != -- ]]; do vars+=("$1"); shift; done
    shift
    local -a cmd=(env -i PATH="$dir/bin:$mirror" HOME="$dir" STUB_DIR="$dir" CODEO_BIN="$dir/bin/codeo"
        CODEO_SERVE_HOME="$dir/serve" ${vars[@]+"${vars[@]}"}
        "$bash_abs" -c 'echo $$ >"$STUB_DIR/pid"; exec "$0" "$@"' "$bash_abs" "$script" "$@")
    # Job control gives a background job a group of its own; without it the job would ignore SIGINT, so only the
    # case that signals the group runs the script that way.
    out=$(
        cd "$dir/run" || exit
        if [[ -z "$group" ]]; then exec "${cmd[@]}" 2>&1; fi
        set -m
        "${cmd[@]}" 2>&1 &
        wait "$!"
    ) && rc=0 || rc=$?
    log=""
    if [[ -f "$dir/run/update-live.log" ]]; then log=$(<"$dir/run/update-live.log"); fi
}

# quick_limits: run a copy of the script whose time limits are seconds, not minutes.
quick_limits() {
    script="$dir/update-live.sh"
    sed -e 's/^drain_limit=.*/drain_limit=2/' -e 's/^drain_step=.*/drain_step=0.2/' -e 's/^read_limit=.*/read_limit=2/' \
        "$repo/tests/update-live.sh" >"$script"
}

has() { grep -qF -- "$1" <<<"$log" || fail "log lacks '$1': $log"; }
lacks() { if grep -qF -- "$1" <<<"$log"; then fail "log holds '$1': $log"; fi; }
want_rc() { [[ "$rc" -eq "$1" ]] || fail "exit $rc, expected $1: $out"; }
# want_calls <line>...: the codeo calls, --version aside, in order.
want_calls() {
    local want
    want=$(printf '%s\n' "$@")
    [[ "$(<"$dir/calls")" == "$want" ]] || fail "calls: $(<"$dir/calls") -- expected: $want"
}
step() { echo "codeo update --host $1 --version v1.14.1"; }

t_clean_run_calls_in_order_and_logs() {
    setup clean spark ubuntu
    live -- --from v1.14.1
    want_rc 0
    want_calls "$(step spark)" "$(step ubuntu)" 'codeo update --check' 'codeo update' 'codeo update --check'
    local s
    for s in 'update --host spark --version v1.14.1' 'out: update --check' 'err: update --check' 'exit status: 100' \
        'exit status: 0' 'worker spark before: codeo 1.15.0' 'worker spark stepped back: codeo 1.14.1' \
        'worker ubuntu after: codeo 1.15.0' 'controller after: codeo 1.15.0'; do
        has "$s"
    done
    lacks 'FAIL '
    lacks 'restoring'
    lacks 'restored'
    [[ "$out" == "$log" ]] || fail "stdout differs from the log: $out"
}

t_ssh_uses_the_options_codeo_uses() {
    setup sshopts spark
    printf 'mac dev mac.lan 2222\r\n' >>"$dir/serve/pool.conf"
    echo 1.15.0 >"$dir/state/mac"
    live -- --from 1.14.1
    want_rc 0
    local calls
    calls=$(<"$dir/sshcalls")
    local s
    for s in '-o BatchMode=yes' '-o ConnectTimeout=5' '-o ForwardAgent=no' '-o ClearAllForwardings=yes' \
        '-p 2222 -- dev@mac.lan' \
        "bash -lc 'export CODEO_NO_MAN_PAGE=1 GIT_OPTIONAL_LOCKS=0; d=\$HOME/.local/bin:$worker_dirs; c=\$(PATH=\$PATH:\$d; type -P codeo || true); PATH=\$d:\$PATH; export PATH; if [ -n \"\$c\" ]; then \"\$c\" --version; else (exit 127); fi'"; do
        grep -qF -- "$s" <<<"$calls" || fail "ssh calls lack '$s': $calls"
    done
}

# A worker's path= is searched for codeo before its login PATH, as codeo update searches it.
t_ssh_looks_codeo_up_on_the_workers_path() {
    setup sshpath spark
    printf 'path=/opt/tools\n' >"$dir/conf.spark"
    live -- --from v1.14.1
    local calls s
    calls=$(<"$dir/sshcalls")
    # shellcheck disable=SC2016 # the worker expands these
    for s in 'c=$(PATH=/opt/tools:$PATH:$d;' 'PATH=/opt/tools:$PATH "$c" --version'; do
        grep -qF -- "$s" <<<"$calls" || fail "ssh calls lack '$s': $calls"
    done
}

t_newer_release_passes() {
    setup newer spark
    live STUB_NEW=1.16.0 -- --from v1.15.0
    want_rc 0
    has 'worker spark after: codeo 1.16.0'
}

t_worker_left_behind_fails() {
    setup behind spark ubuntu
    live STUB_STUCK=spark -- --from v1.14.1
    want_rc 1
    has 'FAIL worker spark'
    has 'ok worker ubuntu'
}

t_first_check_must_exit_100() {
    setup check1 spark
    live STUB_CHECK_RC=0 -- --from v1.14.1
    want_rc 1
    has 'FAIL update --check before the update'
    has 'ok update --check after the update'
}

t_last_check_must_exit_0() {
    setup check2 spark
    live STUB_CHECK_RC=100 -- --from v1.14.1
    want_rc 1
    has 'ok update --check before the update'
    has 'FAIL update --check after the update'
}

t_failing_worker_does_not_stop_the_others() {
    setup down spark studio ubuntu
    quick_limits
    live STUB_DOWN=studio 'STUB_FAIL=update --host studio *' -- --from v1.14.1
    want_rc 1
    want_calls "$(step spark)" "$(step studio)" "$(step ubuntu)" 'codeo update --check' 'codeo update --host spark' 'codeo update --host ubuntu' 'codeo update --check'
    has 'FAIL worker studio before'
    has 'refused'
    has 'FAIL update --host studio'
    has 'ok worker ubuntu after'
}

t_failed_update_restores_and_names_the_command() {
    setup badupdate spark
    live STUB_FAIL=update -- --from v1.14.1
    want_rc 1
    want_calls "$(step spark)" 'codeo update --check' 'codeo update' 'codeo update --check' 'codeo update'
    has 'restore failed'
    has "CODEO_SERVE_HOME=$dir/serve $dir/bin/codeo update"
}

t_interrupted_run_restores() {
    local sig want sigs="TERM:143 HUP:129"
    ((int_probe != 42)) || sigs="INT:130 $sigs"
    for sig in $sigs; do
        want=${sig#*:}
        sig=${sig%:*}
        setup "sig$sig" spark ubuntu
        live "STUB_SIGNAL=$sig" "STUB_SIGNAL_AT=update --host spark *" -- --from v1.14.1
        want_rc "$want"
        want_calls "$(step spark)" 'codeo update' 'codeo update --check'
        has 'restored: codeo update succeeded'
        [[ "$(<"$dir/state/spark")" == 1.15.0 ]] || fail "$sig: spark not restored"
    done
}

t_more_signals_do_not_stop_the_restore() {
    local sigs="TERM HUP"
    ((int_probe != 42)) || sigs="INT INT $sigs"
    pool_setup again
    group=1
    live "TMPDIR=$dir/tmp" "STUB_AGAIN=$sigs" STUB_SIGNAL=TERM "STUB_SIGNAL_AT=update --host spark *" -- "${pool_args[@]}"
    group=""
    want_rc 143
    has 'received SIGTERM'
    has 'received SIGHUP'
    ((int_probe != 42)) || has 'received SIGINT'
    has 'restored: codeo update succeeded'
    has 'summary:'
    [[ "$(<"$dir/state/spark")" == 1.15.0 ]] || fail 'spark not restored'
    want_tmp_empty
}

# The run's stdout and stderr are a pipe whose reader dies during the first step back, then SIGTERM arrives.
t_broken_stdout_pipe_still_restores() {
    setup pipe spark ubuntu
    mkfifo "$dir/fifo"
    cat "$dir/fifo" >/dev/null &
    echo $! >"$dir/reader"
    disown
    rc=0
    (cd "$dir/run" && exec env -i PATH="$dir/bin:$mirror" HOME="$dir" STUB_DIR="$dir" CODEO_BIN="$dir/bin/codeo" \
        CODEO_SERVE_HOME="$dir/serve" STUB_SIGNAL=TERM "STUB_SIGNAL_AT=update --host spark *" \
        "STUB_BREAK_AT=update --host spark *" \
        "$bash_abs" -c 'echo $$ >"$STUB_DIR/pid"; exec "$0" "$@"' "$bash_abs" "$repo/tests/update-live.sh" \
        --from v1.14.1 >"$dir/fifo" 2>&1) || rc=$?
    log=$(<"$dir/run/update-live.log")
    [[ "$rc" -eq 143 ]] || fail "exit $rc, expected 143"
    want_calls "$(step spark)" 'codeo update' 'codeo update --check'
    has 'restored: codeo update succeeded'
    has 'summary:'
    [[ "$(<"$dir/state/spark")" == 1.15.0 ]] || fail 'spark not restored'
}

# A run killed outright leaves no chance to restore, so the command is in the log before the first step back.
t_restore_command_is_logged_before_the_step_back() {
    setup killed spark
    live STUB_SIGNAL=KILL "STUB_SIGNAL_AT=update --host spark *" -- --from v1.14.1
    want_rc 137
    has "CODEO_SERVE_HOME=$dir/serve $dir/bin/codeo update"
}

t_failed_after_check_gives_the_restore_command() {
    setup afterfail spark
    live STUB_STUCK=spark -- --from v1.14.1
    want_rc 1
    local after=${log#*update --check after the update}
    grep -qF -- "$dir/bin/codeo update" <<<"$after" || fail "no restore command after the failed checks: $log"
}

# Relative paths and spaces: the printed command is run from another directory.
t_restore_command_is_quoted_and_absolute() {
    local home var cmd
    for var in CODEO_SERVE_HOME CODEO_HOME; do
        setup "quoted$var" spark
        home="serve home; x"
        mv "$dir/serve" "$dir/$home"
        live CODEO_SERVE_HOME= "$var=../$home" CODEO_BIN=../bin/codeo STUB_FAIL=update -- --from v1.14.1
        want_rc 1
        cmd=$(sed -n 's/^FAIL restore: .*; run: //p' <<<"$log")
        : >"$dir/calls"
        rm -f "$dir/seen.pool.conf"
        (cd / && env -i PATH="$dir/bin:$mirror" HOME="$dir" STUB_DIR="$dir" "$bash_abs" -c "$cmd") >/dev/null 2>&1 ||
            fail "$var: the restore command failed: $cmd"
        want_calls 'codeo update'
        [[ "$(<"$dir/seen.pool.conf")" == *'spark dev spark.lan'* ]] || fail "$var: no pool.conf: $cmd"
    done
}

# codeo update runs the codeo of the worker's serve.conf path=, so that one's version is read; the first line wins,
# and a bad value means no settings.
t_version_is_read_with_the_workers_path() {
    setup wpath spark
    printf 'role=worker\npath=/opt/w/bin\r\npath=/opt/other\n' >"$dir/conf.spark"
    live -- --from v1.14.1
    has 'worker spark before: codeo 9.9.9'
    printf 'path=/opt/w/bin\ndocker_host=a b\n' >"$dir/conf.spark"
    rm "$dir/run/update-live.log"
    live -- --from v1.14.1
    has 'worker spark before: codeo 1.15.0'
}

# No timeout or gtimeout is on this PATH.
t_version_read_has_a_time_limit() {
    setup hang spark
    quick_limits
    local began=$SECONDS
    live STUB_HANG=spark -- --from v1.14.1
    want_rc 1
    has 'FAIL worker spark before: could not read codeo --version over ssh (exit status 124)'
    ((SECONDS - began < 45)) || fail "took $((SECONDS - began)) s"
}

t_step_back_that_does_nothing_fails() {
    setup nostep spark studio
    live STUB_NOSTEP=studio -- --from v1.14.1
    want_rc 1
    has 'FAIL worker studio stepped back: codeo 1.15.0, expected 1.14.1'
    has 'ok worker spark stepped back'
}

t_usage_errors_run_nothing() {
    setup usage spark
    local -a args
    local a
    for a in '' '--from' '--from latest' '--out x.log' '--from v1.14.1 --bogus' '--from v1.14.1 --out' \
        '--from v1.14.1 --out /nonexistent/x.log' '--from v1.0.13' '--from 0.9.0'; do
        read -r -a args <<<"$a"
        live -- ${args[@]+"${args[@]}"}
        want_rc 2
        [[ -z "$(<"$dir/calls")" && ! -e "$dir/sshcalls" ]] || fail "'$a' ran something"
    done
}

# v1.1.0 is the oldest release whose codeo update can be brought forward again.
t_oldest_release_that_can_update_is_accepted() {
    setup oldest spark
    live -- --from v1.1.0
    want_rc 0
}

# want_refused <detail>: exit 2 with nothing run and no log.
want_refused() {
    want_rc 2
    [[ -z "$(<"$dir/calls")" && ! -e "$dir/sshcalls" && ! -e "$dir/run/update-live.log" ]] || fail "$1 ran something"
}

# The role is the one serve_role of codeo decides; codeo refuses --host elsewhere, yet its plain update would
# still change the host.
t_only_a_controller_runs_without_pool() {
    local how
    for how in role=worker name=laptop ''; do
        setup "role$how" spark
        printf '%s\n' "$how" >"$dir/serve/serve.conf"
        live -- --from v1.14.1
        want_refused "serve.conf '$how'"
    done
    setup noconf spark
    rm "$dir/serve/serve.conf"
    live -- --from v1.14.1
    want_refused 'no serve.conf'
    : >"$dir/serve/serve.conf"
    : >"$dir/serve/serve.known_hosts"
    live -- --from v1.14.1
    want_rc 0
    for how in kind=installed name=local; do
        setup "role$how" spark
        echo "$how" >"$dir/serve/serve.conf"
        live -- --from v1.14.1
        want_rc 0
    done
}

t_raw_url_is_refused() {
    setup rawurl spark
    live CODEO_RAW_URL=https://example.invalid/x -- --from v1.14.1
    want_refused CODEO_RAW_URL
    live CODEO_RAW_URL=https://example.invalid/x -- --from v1.14.1 --pool spark=dev@spark.lan
    want_refused 'CODEO_RAW_URL with --pool'
}

t_no_workers_runs_nothing() {
    setup noworkers
    echo 'keep me' >"$dir/run/update-live.log"
    live -- --from v1.14.1
    want_rc 2
    [[ "$log" == 'keep me' ]] || fail "the old log was overwritten: $log"
    rm "$dir/serve/pool.conf"
    live -- --from v1.14.1
    want_rc 2
    [[ -z "$(<"$dir/calls")" ]] || fail "ran: $(<"$dir/calls")"
}

# After SIGKILL the log is the only record of the restore command.
t_rerun_keeps_the_earlier_log() {
    setup rerun spark
    echo 'keep me' >"$dir/run/update-live.log"
    live -- --from v1.14.1
    want_rc 0
    live -- --from v1.14.1
    want_rc 0
    [[ "$log" == 'keep me'$'\n'* ]] || fail "the earlier log is gone: $log"
    [[ "$(grep -c '^===== codeo update live run, ' <<<"$log")" -eq 2 ]] || fail "no header for each run: $log"
}

t_invalid_pool_line_fails() {
    setup badline spark
    echo 'broken' >>"$dir/serve/pool.conf"
    live -- --from v1.14.1
    want_rc 1
    has 'FAIL pool.conf line 4'
    has 'ok worker spark after'
}

t_pool_conf_is_found_as_codeo_finds_it() {
    setup homes spark
    mkdir -p "$dir/.local/share/codeo"
    mv "$dir/serve/pool.conf" "$dir/serve/serve.conf" "$dir/.local/share/codeo/"
    live CODEO_SERVE_HOME= -- --from v1.14.1
    want_rc 0
    mv "$dir/.local/share/codeo/pool.conf" "$dir/.local/share/codeo/serve.conf" "$dir/serve/"
    live CODEO_SERVE_HOME= "CODEO_HOME=$dir/serve" -- --from v1.14.1
    want_rc 0
}

t_out_names_the_log_and_no_environment_is_logged() {
    setup outfile spark
    live GH_TOKEN=sekret-token -- --from v1.14.1 --out other.log
    want_rc 0
    [[ -f "$dir/run/other.log" && ! -e "$dir/run/update-live.log" ]] || fail 'the log is not where --out said'
    log=$(<"$dir/run/other.log")
    has 'exit status: 100'
    lacks sekret-token
}

# pool_setup <name>: set up a fresh scratch directory with two --pool workers (spark and mac) and a private
# TMPDIR; the pool.conf of the real serve home lists another worker, which must not be used.
pool_setup() {
    setup "$1"
    mkdir -p "$dir/tmp"
    printf 'other dev other.lan\n' >"$dir/serve/pool.conf"
    rm "$dir/serve/serve.conf"
    echo 1.15.0 >"$dir/state/spark"
    echo 1.15.0 >"$dir/state/mac"
}
pool_args=(--from v1.14.1 --pool spark=dev@spark.lan --pool mac=me@mac.lan:2222)
want_tmp_empty() { [[ -z "$(ls -A "$dir/tmp")" ]] || fail "left in TMPDIR: $(ls -A "$dir/tmp")"; }

t_pool_builds_a_temporary_serve_home() {
    pool_setup pool
    local before
    before=$(<"$dir/serve/pool.conf")
    live "TMPDIR=$dir/tmp" -- "${pool_args[@]}"
    want_rc 0
    want_calls "$(step spark)" "$(step mac)" 'codeo update --check' 'codeo update' 'codeo update --check'
    [[ "$(<"$dir/seen.serve.conf")" == role=controller ]] || fail "serve.conf: $(<"$dir/seen.serve.conf")"
    [[ "$(<"$dir/seen.pool.conf")" == $'spark dev spark.lan 22\nmac me mac.lan 2222' ]] ||
        fail "pool.conf: $(<"$dir/seen.pool.conf")"
    grep -q "^$dir/tmp/" "$dir/homes" || fail "codeo saw no temporary home: $(<"$dir/homes")"
    if grep -qvF "$dir/tmp/" "$dir/homes"; then fail "a call used another home: $(<"$dir/homes")"; fi
    grep -qF -- '-p 2222 -- me@mac.lan' "$dir/sshcalls" || fail "ssh: $(<"$dir/sshcalls")"
    [[ "$(<"$dir/serve/pool.conf")" == "$before" && ! -e "$dir/serve/serve.conf" ]] || fail 'the real serve home changed'
    want_tmp_empty
}

t_pool_home_is_removed_after_the_restore() {
    pool_setup poolint
    live "TMPDIR=$dir/tmp" STUB_SIGNAL=TERM "STUB_SIGNAL_AT=update --host spark *" -- "${pool_args[@]}"
    want_rc 143
    want_calls "$(step spark)" 'codeo update' 'codeo update --check'
    has 'restored: codeo update succeeded'
    [[ "$(tail -n1 "$dir/homes")" == "$dir/tmp/"* ]] || fail "restore home: $(<"$dir/homes")"
    [[ "$(<"$dir/seen.pool.conf")" == *'mac me mac.lan 2222'* ]] || fail 'the restore saw no pool.conf'
    want_tmp_empty
}

# The printed command is run after the script has removed its temporary home.
t_pool_restore_command_works_after_removal() {
    pool_setup poolfail
    live "TMPDIR=$dir/tmp" STUB_FAIL=update -- "${pool_args[@]}"
    want_rc 1
    want_tmp_empty
    has 'restore failed'
    local cmd
    cmd=$(sed -n 's/^FAIL restore: .*; run: //p' <<<"$log")
    [[ -n "$cmd" ]] || fail "no restore command: $log"
    rm -f "$dir/seen.serve.conf" "$dir/seen.pool.conf"
    : >"$dir/calls"
    env -i PATH="$dir/bin:$mirror" HOME="$dir" TMPDIR="$dir/tmp" STUB_DIR="$dir" "$bash_abs" -c "$cmd" >/dev/null 2>&1 ||
        fail "the restore command failed: $cmd"
    want_calls 'codeo update'
    [[ "$(<"$dir/seen.serve.conf")" == role=controller ]] || fail 'restore command: no serve.conf'
    [[ "$(<"$dir/seen.pool.conf")" == $'spark dev spark.lan 22\nmac me mac.lan 2222' ]] ||
        fail "restore command pool.conf: $(<"$dir/seen.pool.conf")"
}

t_bad_pool_options_run_nothing() {
    pool_setup badpool
    local a
    local -a args
    for a in '--pool' '--pool spark' '--pool spark=spark.lan' '--pool local=dev@a.lan' '--pool Bad=dev@a.lan' \
        '--pool a=dev@-x' '--pool a=dev@a.lan:abc' '--pool a=dev@a.lan:70000' '--pool a=dev@a.lan --pool a=dev@b.lan'; do
        read -r -a args <<<"$a"
        live "TMPDIR=$dir/tmp" -- --from v1.14.1 "${args[@]}"
        want_rc 2
        [[ -z "$(<"$dir/calls")" && ! -e "$dir/sshcalls" ]] || fail "'$a' ran something"
        want_tmp_empty
    done
    live "TMPDIR=$dir/tmp" -- --from v1.14.1 --pool a=dev@a.lan --out /nonexistent/x.log
    want_rc 2
    want_tmp_empty
}

t_log_names_bash_and_time_limit() {
    setup limits spark
    printf '#!/usr/bin/env bash\nexit 0\n' >"$dir/bin/timeout"
    chmod +x "$dir/bin/timeout"
    live -- --from v1.14.1
    has "bash: $BASH_VERSION"
    has 'time limit: timeout --foreground'
    printf '#!/usr/bin/env bash\nexit 1\n' >"$dir/bin/timeout"
    cp "$dir/bin/timeout" "$dir/bin/gtimeout"
    echo 1.15.0 >"$dir/state/spark"
    live -- --from v1.14.1
    has 'time limit: gtimeout --foreground'
}

t_no_timeout_masks_both() {
    setup mask spark
    mkdir -p "$dir/tmp"
    printf '#!/usr/bin/env bash\nexit 0\n' >"$dir/bin/timeout"
    cp "$dir/bin/timeout" "$dir/bin/gtimeout"
    chmod +x "$dir/bin/timeout" "$dir/bin/gtimeout"
    live "TMPDIR=$dir/tmp" -- --from v1.14.1 --no-timeout
    want_rc 0
    want_calls "$(step spark)" 'codeo update --check' 'codeo update' 'codeo update --check'
    [[ -z "$(<"$dir/limits")" ]] || fail "codeo could find: $(<"$dir/limits")"
    [[ "$(<"$dir/ssh.path")" -ef "$dir/bin/ssh" || "$(<"$dir/ssh.path")" == "$dir/tmp/"*/ssh ]] ||
        fail "ssh: $(<"$dir/ssh.path")"
    has "bash: $BASH_VERSION"
    has "time limit: codeo's bash watchdog"
    lacks 'FAIL '
    want_tmp_empty
}

# path_without splits PATH on spaces, so a program in a directory with one is missing from the masked PATH.
t_no_timeout_keeps_the_programs_codeo_runs() {
    local tool
    for tool in claude agy docker; do
        setup "lost$tool" spark
        mkdir -p "$dir/with space" "$dir/tmp"
        printf '#!/usr/bin/env bash\nexit 0\n' >"$dir/with space/$tool"
        chmod +x "$dir/with space/$tool"
        live "TMPDIR=$dir/tmp" "PATH=$dir/with space:$dir/bin:$mirror" -- --from v1.14.1 --no-timeout
        want_rc 1
        has "FAIL --no-timeout: the masked PATH does not find the same $tool as"
        [[ -z "$(<"$dir/calls")" && ! -e "$dir/sshcalls" ]] || fail "$tool: ran something"
    done
}

# A BASH_ENV file puts gtimeout back on the PATH of every bash, codeo's included.
t_no_timeout_still_found_changes_nothing() {
    setup stillfound spark
    mkdir -p "$dir/extra" "$dir/tmp"
    printf '#!/usr/bin/env bash\nexit 0\n' >"$dir/extra/gtimeout"
    chmod +x "$dir/extra/gtimeout"
    echo "PATH=\$PATH:$dir/extra" >"$dir/benv"
    live "TMPDIR=$dir/tmp" "BASH_ENV=$dir/benv" -- --from v1.14.1 --no-timeout
    want_rc 1
    has 'FAIL --no-timeout'
    has "$dir/extra/gtimeout"
    [[ -z "$(<"$dir/calls")" && ! -e "$dir/sshcalls" ]] || fail "ran: $(<"$dir/calls")"
    want_tmp_empty
}

# The step back goes on on the worker after the interrupted call: a restore run at once would be undone by it.
t_restore_waits_for_a_step_back_still_running() {
    setup late spark
    live STUB_LATE=spark STUB_SIGNAL=TERM "STUB_SIGNAL_AT=update --host spark *" -- --from v1.14.1
    want_rc 143
    sleep 1.5
    [[ "$(<"$dir/state/spark")" == 1.15.0 ]] || fail "spark was left on $(<"$dir/state/spark")"
    has 'restored'
}

t_failed_step_back_is_waited_for_before_the_update() {
    setup latefail spark
    live STUB_LATE=spark 'STUB_FAIL=update --host spark *' -- --from v1.14.1
    want_rc 1
    sleep 1.5
    [[ "$(<"$dir/state/spark")" == 1.15.0 ]] || fail "spark was left on $(<"$dir/state/spark")"
    has 'ok worker spark after: 1.15.0'
    lacks 'FAIL restore'
}

t_worker_still_busy_or_unprobeable_is_not_restored() {
    local how
    for how in busy nopgrep; do
        setup "$how" spark ubuntu
        echo 1.14.1 >"$dir/state/ubuntu"
        quick_limits
        [[ "$how" != busy ]] || : >"$dir/busy.spark"
        live "STUB_NOPGREP=$([[ "$how" != nopgrep ]] || echo spark)" STUB_SIGNAL=TERM \
            "STUB_SIGNAL_AT=update --host spark *" -- --from v1.14.1
        want_rc 143
        has 'FAIL worker spark'
        has 'FAIL restore: '
        grep -q '^FAIL restore: .*not restored: spark;.*; run: .* update$' <<<"$log" || fail "$how: $log"
        lacks 'restored: codeo update succeeded'
        # F16: busy/unprobeable worker gets NO codeo update, while ubuntu IS restored via --host.
        want_calls "$(step spark)" 'codeo update --host ubuntu' 'codeo update --check --host ubuntu'
        [[ "$(<"$dir/state/ubuntu")" == 1.15.0 ]] || fail "$how: ubuntu was not restored"
    done
    # The same in a run that is not interrupted: busy spark gets no codeo update while ubuntu is updated via --host.
    setup busyfail spark ubuntu
    quick_limits
    : >"$dir/busy.spark"
    live 'STUB_FAIL=update --host spark *' -- --from v1.14.1
    want_rc 1
    grep -q '^FAIL restore: .*not restored: spark;.*; run: .* update$' <<<"$log" || fail "normal path: $log"
    ! grep -qxF 'codeo update' "$dir/calls" || fail "normal path sent pool-wide codeo update: $(<"$dir/calls")"
    ! grep -qxF 'codeo update --host spark' "$dir/calls" || fail "normal path sent update --host spark: $(<"$dir/calls")"
    grep -qxF 'codeo update --host ubuntu' "$dir/calls" || fail "normal path did not restore ubuntu: $(<"$dir/calls")"
}

t_restore_reads_every_version_again() {
    setup stuckrestore spark ubuntu
    echo 1.14.1 >"$dir/state/ubuntu"
    live STUB_STUCK=ubuntu STUB_SIGNAL=TERM "STUB_SIGNAL_AT=update --host spark *" -- --from v1.14.1
    want_rc 143
    has 'ok worker spark after restore: 1.15.0'
    has 'FAIL worker ubuntu after restore: codeo 1.14.1, expected 1.15.0'
    lacks 'worker ubuntu restored:'
    grep -q '^FAIL restore: .*not restored: ubuntu;.*; run: .* update$' <<<"$log" || fail "$log"
    lacks 'restored: codeo update succeeded'
}

# The probe runs for real here: it finds a process such as a worker's update, through bash, and not itself. The
# release is one no other run on this machine names.
t_probe_finds_a_running_step_back_and_not_itself() {
    if ! command -v pgrep >/dev/null 2>&1; then
        echo "skip $current: pgrep is not installed"
        return 0
    fi
    setup probe spark
    quick_limits
    local v="v9.$$.$RANDOM" decoy
    echo 'sleep 30; :' >"$dir/codeo"
    bash "$dir/codeo" --project codeo update --version "$v" -q &
    decoy=$!
    live STUB_REAL_PROBE=1 'STUB_FAIL=update --host spark *' -- --from "$v"
    has 'FAIL worker spark: still runs'
    pkill -P "$decoy" 2>/dev/null || true
    kill "$decoy" 2>/dev/null || true
    wait "$decoy" 2>/dev/null || true
    echo 1.15.0 >"$dir/state/spark"
    rm "$dir/run/update-live.log"
    live STUB_REAL_PROBE=1 'STUB_FAIL=update --host spark *' -- --from "$v"
    lacks 'still runs update'
    lacks 'cannot be probed'
    lacks 'FAIL restore'
}

# F13: a failed host plugin update on a worker (either via codeo: note stderr or --check exit 100) is not restored.
t_restore_fails_on_failed_host_plugin_update() {
    setup plugnote spark
    live STUB_NOTE=spark STUB_SIGNAL=TERM "STUB_SIGNAL_AT=update --host spark *" -- --from v1.14.1
    want_rc 143
    has 'FAIL worker spark restore: worker reported a failed update step'
    has 'FAIL restore: restore failed; not restored: spark'
    lacks 'restored: codeo update succeeded'

    setup plugcheck spark
    live STUB_CHECK_RC=100 STUB_SIGNAL=TERM "STUB_SIGNAL_AT=update --host spark *" -- --from v1.14.1
    want_rc 143
    has 'FAIL restore check: codeo update --check exited 100 after restore'
    has 'FAIL restore: '
    lacks 'restored: codeo update succeeded'
}

# F15: restore_command keeps XDG_DATA_HOME when active, and keeps CODEO_HOME alongside CODEO_SERVE_HOME and --pool.
t_restore_command_keeps_xdg_and_codeo_home() {
    local cmd
    setup xdg spark
    mkdir -p "$dir/xdg/codeo"
    mv "$dir/serve/pool.conf" "$dir/serve/serve.conf" "$dir/xdg/codeo/"
    live CODEO_SERVE_HOME= "XDG_DATA_HOME=$dir/xdg" STUB_FAIL=update -- --from v1.14.1
    want_rc 1
    cmd=$(sed -n 's/^FAIL restore: .*; run: //p' <<<"$log")
    grep -qF "XDG_DATA_HOME=$dir/xdg " <<<"$cmd" || fail "XDG_DATA_HOME missing from restore command: $cmd"

    setup bothhomes spark
    mkdir -p "$dir/codeo-home-dir"
    live "CODEO_HOME=$dir/codeo-home-dir" "CODEO_SERVE_HOME=$dir/serve" STUB_FAIL=update -- --from v1.14.1
    want_rc 1
    cmd=$(sed -n 's/^FAIL restore: .*; run: //p' <<<"$log")
    grep -qF "CODEO_HOME=$dir/codeo-home-dir " <<<"$cmd" || fail "CODEO_HOME missing alongside CODEO_SERVE_HOME: $cmd"
    grep -qF "CODEO_SERVE_HOME=$dir/serve " <<<"$cmd" || fail "CODEO_SERVE_HOME missing: $cmd"

    pool_setup poolhome
    mkdir -p "$dir/codeo-home-dir"
    live "TMPDIR=$dir/tmp" "CODEO_HOME=$dir/codeo-home-dir" STUB_FAIL=update -- "${pool_args[@]}"
    want_rc 1
    cmd=$(sed -n 's/^FAIL restore: .*; run: //p' <<<"$log")
    grep -qF "CODEO_HOME=$dir/codeo-home-dir " <<<"$cmd" || fail "CODEO_HOME missing with --pool: $cmd"
}

# F18: a log write failure during restore (such as /dev/full) does not abort restore, summary or tmp cleanup.
t_restore_survives_log_write_failure() {
    [[ -w /dev/full ]] || { echo "skip $current: /dev/full unavailable"; return 0; }
    pool_setup devfull
    live "TMPDIR=$dir/tmp" STUB_SIGNAL=TERM "STUB_SIGNAL_AT=update --host spark *" -- "${pool_args[@]}" --out /dev/full
    want_rc 143
    grep -qF 'restored: codeo update succeeded' <<<"$out" || fail "missing restored verdict on stdout: $out"
    grep -qF 'summary: ' <<<"$out" || fail "missing summary on stdout: $out"
    want_tmp_empty
}

# F19: an interrupt after settled workers were updated (restore_needed=0) still logs not restored via conclude().
t_interrupt_after_update_still_logs_unsettled() {
    setup lateint spark ubuntu
    quick_limits
    : >"$dir/busy.spark"
    live 'STUB_FAIL=update --host spark *' 'STUB_SIGNAL_AFTER=update --host ubuntu' \
        STUB_SIGNAL=TERM 'STUB_SIGNAL_AT=update --check' -- --from v1.14.1
    want_rc 143
    ! grep -qF 'restoring the workers' <<<"$log" || fail "restore ran even though restore_needed was 0: $log"
    grep -q '^FAIL restore: .*not restored: spark;' <<<"$log" || fail "missing not restored line after interrupt: $log"
}

# F20: settle respects drain_limit across multiple workers when the first hangs instead of overrunning per worker.
t_settle_respects_drain_limit_with_hanging_workers() {
    setup hangsettle spark ubuntu
    script="$dir/update-live.sh"
    sed -e 's/^drain_limit=.*/drain_limit=2/' -e 's/^drain_step=.*/drain_step=0.2/' -e 's/^read_limit=.*/read_limit=10/' \
        "$repo/tests/update-live.sh" >"$script"
    local began=$SECONDS
    live STUB_HANG_PROBE=spark 'STUB_FAIL=update --host *' -- --from v1.14.1
    local elapsed=$((SECONDS - began))
    ((elapsed < 10)) || fail "settle overran drain_limit=2 (took ${elapsed}s)"
    has 'FAIL worker spark'
    has 'FAIL worker ubuntu: still not probed within 2s'
}

# Interrupting during normal-path settle keeps maybe_busy intact so restore's settle still skips the busy worker.
t_interrupt_during_settle_still_skips_busy_worker() {
    setup midsettle spark ubuntu
    quick_limits
    : >"$dir/busy.spark"
    live 'STUB_FAIL=update --host spark *' STUB_SIGNAL_ON_PROBE=spark -- --from v1.14.1
    want_rc 143
    ! grep -qxF 'codeo update' "$dir/calls" || fail "sent pool-wide update to busy spark: $(<"$dir/calls")"
    ! grep -qxF 'codeo update --host spark' "$dir/calls" || fail "sent update --host spark to busy spark: $(<"$dir/calls")"
    grep -qxF 'codeo update --host ubuntu' "$dir/calls" || fail "did not restore settled ubuntu: $(<"$dir/calls")"
    grep -q '^FAIL restore: .*not restored: spark;' <<<"$log" || fail "missing not restored line: $log"
}

# F21: first signal sent to the script's process group (as Ctrl-C does) still restores cleanly.
t_process_group_first_signal_restores() {
    local sig want sigs="TERM:143"
    ((int_probe != 42)) || sigs="INT:130 $sigs"
    for sig in $sigs; do
        want=${sig#*:}
        sig=${sig%:*}
        setup "pgrp$sig" spark ubuntu
        group=1
        live "STUB_SIGNAL=$sig" STUB_SIGNAL_GROUP=1 "STUB_SIGNAL_AT=update --host spark *" -- --from v1.14.1
        group=""
        want_rc "$want"
        has 'restored: codeo update succeeded'
        [[ "$(<"$dir/state/spark")" == 1.15.0 ]] || fail "$sig: spark not restored"
    done
}

# F22: an --out filename starting with '-' is not parsed as an option by tee.
t_out_starting_with_dash_writes_log_and_stdout() {
    setup dashout spark
    live -- --from v1.14.1 --out -dash.log
    want_rc 0
    [[ -f "$dir/run/-dash.log" ]] || fail '-dash.log was not created'
    log=$(<"$dir/run/-dash.log")
    has 'out: update --check'
    grep -qF 'out: update --check' <<<"$out" || fail "stdout missing codeo output: $out"
}

# F24: a step back that never connected does not trigger settle wait or a bogus not-restored line.
t_unreachable_step_back_skips_settle() {
    setup noconn spark studio
    quick_limits
    live STUB_NOCONNECT=studio -- --from v1.14.1
    want_rc 1
    lacks 'waiting until no worker still runs'
    lacks 'not restored: studio'
    grep -qxF 'codeo update' "$dir/calls" || fail "expected normal pool update when no worker was unsettled: $(<"$dir/calls")"
}

cases=(
    t_clean_run_calls_in_order_and_logs
    t_ssh_uses_the_options_codeo_uses
    t_ssh_looks_codeo_up_on_the_workers_path
    t_newer_release_passes
    t_worker_left_behind_fails
    t_first_check_must_exit_100
    t_last_check_must_exit_0
    t_failing_worker_does_not_stop_the_others
    t_failed_update_restores_and_names_the_command
    t_interrupted_run_restores
    t_more_signals_do_not_stop_the_restore
    t_broken_stdout_pipe_still_restores
    t_restore_command_is_logged_before_the_step_back
    t_failed_after_check_gives_the_restore_command
    t_restore_command_is_quoted_and_absolute
    t_step_back_that_does_nothing_fails
    t_version_is_read_with_the_workers_path
    t_version_read_has_a_time_limit
    t_usage_errors_run_nothing
    t_oldest_release_that_can_update_is_accepted
    t_no_workers_runs_nothing
    t_only_a_controller_runs_without_pool
    t_raw_url_is_refused
    t_rerun_keeps_the_earlier_log
    t_invalid_pool_line_fails
    t_pool_conf_is_found_as_codeo_finds_it
    t_out_names_the_log_and_no_environment_is_logged
    t_pool_builds_a_temporary_serve_home
    t_pool_home_is_removed_after_the_restore
    t_pool_restore_command_works_after_removal
    t_bad_pool_options_run_nothing
    t_log_names_bash_and_time_limit
    t_no_timeout_masks_both
    t_no_timeout_keeps_the_programs_codeo_runs
    t_no_timeout_still_found_changes_nothing
    t_restore_waits_for_a_step_back_still_running
    t_failed_step_back_is_waited_for_before_the_update
    t_worker_still_busy_or_unprobeable_is_not_restored
    t_restore_reads_every_version_again
    t_probe_finds_a_running_step_back_and_not_itself
    t_restore_fails_on_failed_host_plugin_update
    t_restore_command_keeps_xdg_and_codeo_home
    t_restore_survives_log_write_failure
    t_interrupt_after_update_still_logs_unsettled
    t_settle_respects_drain_limit_with_hanging_workers
    t_interrupt_during_settle_still_skips_busy_worker
    t_process_group_first_signal_restores
    t_out_starting_with_dash_writes_log_and_stdout
    t_unreachable_step_back_skips_settle
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
