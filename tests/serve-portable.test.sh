#!/usr/bin/env bash
# Guards the portability of the host service and its client: macOS runs the forced command with /bin/bash 3.2 and
# BSD tools, so each script may use only bash 3.2 and BSD constructs (the scan of tests/cmd-mode.test.sh), and
# `start` follows the container script's log without GNU tail's --pid. Each case is a function named in the final
# cases=( ... ) array; add a case by writing a function and listing it. Later tasks add scripts to `scripts`.
#
#   bash tests/serve-portable.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
serve="$repo/.devcontainer/codeo-serve.sh"
bash_abs=$(command -v bash)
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

# The scripts that run on the macOS host.
scripts=(
    "$repo/.devcontainer/codeo-serve.sh"
    "$repo/.devcontainer/codeo-pool.sh"
    "$repo/.devcontainer/scripts/home-launch.sh"
)

# scripts_use_only_bash_3_2_and_bsd_constructs: the scan of script_uses_only_bash_3_2_and_bsd_constructs in
# tests/cmd-mode.test.sh, plus the constructs this service had: tail --pid, tail -F and array literals.
scripts_use_only_bash_3_2_and_bsd_constructs() {
    local target code pat hit
    local fixed=('declare -A' 'declare -n' 'local -n' 'mapfile' 'readarray' 'coproc' '&>' '|&' ';&' ';;&'
        '[[ -v' 'readlink -f' 'sed -i' 'stat -c' 'date -d' 'xargs -r' '=(' '$EPOCHSECONDS' '$BASHPID' # gnu-free: ok
        '--pid' 'tail -F' 'local -a x=(')
    for target in "${scripts[@]}"; do
        # Whole-line comments and blank lines are dropped; a trailing comment is still scanned.
        code=$(grep -vE '^[[:space:]]*(#|$)' "$target") || code=''
        for pat in "${fixed[@]}"; do
            hit=$(printf '%s\n' "$code" | grep -nF -- "$pat") || hit=''
            [[ -z "$hit" ]] || fail "${target##*/} uses '$pat' (bash 4+ or GNU-only): $hit"
        done
        hit=$(printf '%s\n' "$code" | grep -nE '(^|[^[:alnum:]_-])grep -P') || hit='' # gnu-free: ok
        [[ -z "$hit" ]] || fail "${target##*/} uses 'grep -P' (bash 4+ or GNU-only): $hit"
        hit=$(printf '%s\n' "$code" | grep -nE '\$\{[^}]*(,,|\^\^)') || hit=''
        [[ -z "$hit" ]] || fail "${target##*/} uses a case-conversion expansion (bash 4+): $hit"
        hit=$(printf '%s\n' "$code" | grep -nE '\[\[.*=~[[:space:]]*["'"'"']') || hit=''
        [[ -z "$hit" ]] || fail "${target##*/} quotes a [[ =~ ]] pattern (bash 3.2 matches it literally): $hit"
        grep -qxF 'set -euo pipefail' <<<"$code" || fail "${target##*/} has no 'set -euo pipefail' line"
    done
}

# t_start_follows_the_log_without_tail_pid: a start prints the container script's lines and leaves no tail running.
t_start_follows_the_log_without_tail_pid() {
    local home=$scratch/home ctl=$scratch/ctl tmp=$scratch/tmp out rc=0
    mkdir -p "$scratch/bin" "$home" "$ctl" "$tmp"
    # gh answers `api user -q .login` from STUB_LOGIN (the caller's GitHub login).
    printf '#!/bin/bash\n[[ -n "${STUB_LOGIN:-}" ]] || exit 1\necho "$STUB_LOGIN"\n' >"$scratch/bin/gh"
    chmod +x "$scratch/bin/gh"
    cat >"$scratch/bin/docker" <<'STUB'
#!/bin/bash
case "$1" in
    inspect) exit 1 ;;
    exec) exit 0 ;;
esac
STUB
    cat >"$scratch/bin/git" <<'STUB'
#!/bin/bash
exit 0
STUB
    cat >"$home/codeo-container.sh" <<'STUB'
#!/bin/bash
printf 'one\ntwo\nthree\n'
STUB
    chmod +x "$scratch/bin/docker" "$scratch/bin/git" "$home/codeo-container.sh"
    printf 'repo_url=https://example.invalid/codeo.git\ncontainer_script=%s\nowner=tester\n' "$home/codeo-container.sh" >"$home/serve.conf"
    out=$(SSH_ORIGINAL_COMMAND='start 5 feat/5-x' CODEO_SERVE_HOME="$home" CODEO_SERVE_LOCK_TRIES=3 CODEO_SERVE_LOCK_SLEEP=0 \
        TMPDIR=$tmp PATH="$scratch/bin:$PATH" "$bash_abs" "$serve" request 2>&1) || rc=$?
    [[ "$rc" == 0 ]] || fail "rc=$rc out=$out"
    [[ "$out" == $'one\ntwo\nthree\nserve: started codeo-tester-9bba5c53-5' ]] || fail "out=$out"
    # ps, not pgrep: a straggler is a tail whose arguments name this case's temp directory.
    local stragglers
    stragglers=$(ps -o pid=,args= -e 2>/dev/null | grep -F "tail -n +1 -f $tmp" | grep -vF 'grep -F' || true)
    [[ -z "$stragglers" ]] || fail "a tail process is still running: $stragglers"
}

# Both service test files pass with neither hostname nor pgrep on PATH (CODEO_PORTABLE_INNER stops the inner run from recursing).
t_the_service_tests_pass_without_hostname_and_pgrep() {
    # shellcheck source=fixtures/path-without.sh
    source "$repo/tests/fixtures/path-without.sh"
    local mirror out rc=0 f
    mirror=$(path_without "$scratch/nohp" hostname pgrep)
    for f in serve.test.sh serve-portable.test.sh; do
        rc=0
        out=$(CODEO_PORTABLE_INNER=1 PATH="$mirror" "$bash_abs" "$repo/tests/$f" 2>&1) || rc=$?
        [[ "$rc" == 0 ]] || fail "$f without hostname and pgrep: rc=$rc $out"
    done
}

cases=(
    scripts_use_only_bash_3_2_and_bsd_constructs
    t_start_follows_the_log_without_tail_pid
)
if [[ -z "${CODEO_PORTABLE_INNER:-}" ]]; then cases+=(t_the_service_tests_pass_without_hostname_and_pgrep); fi

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
