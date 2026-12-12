# shellcheck shell=bash
# The judgements tests/serve-live.sh makes of the service's ping and second-start answers, by
# setup. Sourced: no set options, no top-level commands.

# ping_setup <rc> <out>: prints single (a line exactly "serve: ok") or pool (a line exactly
# "local: serve: ok") when rc is 0; otherwise prints nothing and returns 1.
ping_setup() {
    local rc=$1 out=$2 line single_line='serve: ok' pool_line='local: serve: ok'
    [[ "$rc" == 0 ]] || return 1
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" == "$pool_line" ]]; then
            echo pool
            return 0
        fi
    done <<<"$out"
    while IFS= read -r line || [[ -n "$line" ]]; do
        if [[ "$line" == "$single_line" ]]; then
            echo single
            return 0
        fi
    done <<<"$out"
    return 1
}

# second_start_ok <setup> <rc> <out> <issue> <container>: 0 when the second start was answered as
# that setup answers it: exit 1 and, single, "serve: failed:"; pool, the client's own refusal.
second_start_ok() {
    local setup=$1 rc=$2 out=$3 issue=$4 container=$5 line re
    [[ "$rc" == 1 ]] || return 1
    case "$setup" in
    single)
        [[ "$out" == *'serve: failed:'* ]]
        return
        ;;
    pool)
        re="^home-launch: refused: #${issue} is already on [a-z][a-z0-9-]* \\(${container} (running|stopped)\\)\$"
        while IFS= read -r line || [[ -n "$line" ]]; do
            if [[ "$line" =~ $re ]]; then return 0; fi
        done <<<"$out"
        return 1
        ;;
    *) return 1 ;;
    esac
}
