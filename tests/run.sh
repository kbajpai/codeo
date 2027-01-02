#!/usr/bin/env bash
# Runs every tests/*.test.sh whose name contains any of the optional patterns (all by default), each
# file once however many patterns match it, printing the output of each failing file and exiting
# non-zero if any failed. A pattern that matches no file exits 1 naming it. A pattern is a substring of
# the file name; one that starts with ^ matches only names that start with the rest (^inflight selects
# inflight.test.sh, not gnu-free-inflight.test.sh).
#
#   run.sh [--shard <k>/<N>] [--list] [pattern...]
#
# Files are dispatched largest first, so the long ones start early and do not trail the run. A file's
# weight is the seconds tests/weights.tsv lists for it (name, TAB, integer), else its size in bytes
# divided by 1000; ties go by name. --list prints the files that would run, in that order, and runs
# nothing. --shard k/N keeps bin k of a greedy deal of those files into N bins (invalid: exit 2). A
# missing table, comments, stale names and malformed lines are ignored without a word.
#
# Every CODEO_* variable except CODEO_TEST_JOBS, CODEO_TEST_TIMES, CODEO_TEST_PROGRESS and CODEO_TEST_TIMEOUT
# (this runner's own knobs; CODEO_TEST_TIMES, CODEO_TEST_PROGRESS and CODEO_TEST_TIMEOUT are unset before any
# test file runs so tests stay hermetic) is unset first, along with caller git configuration and repo/override/identity variables
# (GIT_CONFIG_GLOBAL is pinned to /dev/null, GIT_CONFIG_NOSYSTEM to 1, GIT_SSH_COMMAND to false, and
# GIT_TERMINAL_PROMPT to 0, matching tests/git-env.sh; issues #624, #725).
# CODEO_GOLDEN_DIR is one of them: tests/replay.test.sh replays only its synthetic directory here. To replay
# a project's golden data, run CODEO_GOLDEN_DIR=<dir> bash tests/replay.test.sh directly.
set -euo pipefail
while IFS= read -r _var; do
    case "$_var" in
        CODEO_TEST_JOBS | CODEO_TEST_TIMES | CODEO_TEST_PROGRESS | CODEO_TEST_TIMEOUT) ;;
        CODEO_* | ANTIGRAVITY_* | GIT_CONFIG | GIT_CONFIG_* | \
        GIT_DIR | GIT_WORK_TREE | GIT_COMMON_DIR | GIT_INDEX_FILE | \
        GIT_OBJECT_DIRECTORY | GIT_ALTERNATE_OBJECT_DIRECTORIES | \
        GIT_NAMESPACE | GIT_PREFIX | GIT_SUPER_PREFIX | \
        GIT_TEMPLATE_DIR | GIT_CEILING_DIRECTORIES | \
        GIT_DEFAULT_HASH | GIT_DEFAULT_REF_FORMAT | \
        GIT_EXTERNAL_DIFF | GIT_DIFF_OPTS | GIT_ATTR_SOURCE | \
        GIT_SSH | GIT_SSH_COMMAND | GIT_TERMINAL_PROMPT | \
        GIT_AUTHOR_NAME | GIT_AUTHOR_EMAIL | GIT_AUTHOR_DATE | \
        GIT_COMMITTER_NAME | GIT_COMMITTER_EMAIL | GIT_COMMITTER_DATE)
            unset "$_var"
            ;;
    esac
done < <(compgen -e)
unset _var
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_NOSYSTEM=1
export GIT_SSH_COMMAND=false
export GIT_TERMINAL_PROMPT=0
test_times="${CODEO_TEST_TIMES:-}"
unset CODEO_TEST_TIMES
progress="${CODEO_TEST_PROGRESS:-}"
unset CODEO_TEST_PROGRESS
test_timeout="${CODEO_TEST_TIMEOUT:-600}"
unset CODEO_TEST_TIMEOUT
if [[ ! "$test_timeout" =~ ^[1-9][0-9]*$ ]]; then
    echo "run.sh: CODEO_TEST_TIMEOUT must be a positive integer of seconds; got '$test_timeout'" >&2
    exit 2
fi

dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
patterns=()
list_only=0
shard_set=0
shard=''
while [[ $# -gt 0 ]]; do
    case "$1" in
        --list) list_only=1; shift ;;
        --shard)
            [[ $# -ge 2 ]] || { echo "run.sh: --shard takes <k>/<N>, with 1 <= k <= N" >&2; exit 2; }
            shard_set=1 shard="$2"; shift 2 ;;
        --shard=*) shard_set=1 shard="${1#--shard=}"; shift ;;
        *) patterns+=("$1"); shift ;;
    esac
done

shard_k=1 shard_n=1
if [[ "$shard_set" -eq 1 ]]; then
    if [[ "$shard" =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] && [[ "${BASH_REMATCH[1]}" -le "${BASH_REMATCH[2]}" ]]; then
        shard_k="${BASH_REMATCH[1]}" shard_n="${BASH_REMATCH[2]}"
    else
        echo "run.sh: --shard takes <k>/<N>, with 1 <= k <= N; got '$shard'" >&2
        exit 2
    fi
fi

# Files run in parallel (CODEO_TEST_JOBS workers, default one per CPU: nproc, else sysctl -n
# hw.ncpu on macOS, else 2). Each file's output goes to its own log, so a passing file stays quiet
# and a failing one is replayed below.
cpu_count() {
    local n
    n=$(nproc 2>/dev/null) || n=''
    [[ "$n" =~ ^[1-9][0-9]*$ ]] && { echo "$n"; return; }
    n=$(sysctl -n hw.ncpu 2>/dev/null) || n=''
    [[ "$n" =~ ^[1-9][0-9]*$ ]] && { echo "$n"; return; }
    echo 2
}
jobs="${CODEO_TEST_JOBS:-$(cpu_count)}"
logs=$(mktemp -d)
mkdir -p "$logs/xdg" "$logs/.done"
export XDG_CONFIG_HOME="$logs/xdg"
trap 'rm -rf "$logs"' EXIT

# name_matches <name> <pattern>: substring, or prefix when the pattern starts with ^.
name_matches() {
    case "$2" in
        '^'*) [[ "$1" == "${2#?}"* ]] ;;
        *) [[ "$1" == *"$2"* ]] ;;
    esac
}

files=()
for file in "$dir"/*.test.sh; do
    [[ -e "$file" ]] || continue
    name=$(basename "$file")
    keep=1
    if [[ "${#patterns[@]}" -gt 0 ]]; then
        keep=0
        for pattern in "${patterns[@]}"; do
            if name_matches "$name" "$pattern"; then keep=1; fi
        done
    fi
    [[ "$keep" -eq 1 ]] || continue
    files+=("$file")
done
# A pattern that matches nothing is a mistake, not a pass.
unmatched=0
for pattern in ${patterns[@]+"${patterns[@]}"}; do
    hit=0
    for file in ${files[@]+"${files[@]}"}; do
        if name_matches "$(basename "$file")" "$pattern"; then hit=1; fi
    done
    if [[ "$hit" -eq 0 ]]; then
        echo "no tests matched '$pattern'" >&2
        unmatched=1
    fi
done
if [[ "$unmatched" -eq 1 || "${#files[@]}" -eq 0 ]]; then
    [[ "$unmatched" -eq 1 ]] || echo "no tests matched ''" >&2
    exit 1
fi

# schedule: the matched files as "<weight>TAB<name>", largest first, ties by name. A weight is the seconds
# tests/weights.tsv lists for the name, else the file's size in bytes divided by 1000. Table lines for a
# file that is gone, comments and lines without an integer weight are skipped without a word, as is a
# missing table, so renaming or splitting a test never breaks the run.
schedule() {
    local file
    for file in "${files[@]}"; do
        printf '%s\t%s\n' "$(basename "$file")" "$(wc -c <"$file" | tr -d ' ')"
    done | awk -F'\t' -v OFS='\t' -v wf="$dir/weights.tsv" '
        BEGIN { while ((getline line < wf) > 0) { split(line, f, "\t"); if (f[1] !~ /^#/ && f[2] ~ /^[0-9]+$/) w[f[1]] = f[2] } }
        { print ($1 in w ? w[$1] : int($2 / 1000)), $1 }' |
        LC_ALL=C sort -t "$(printf '\t')" -k1,1nr -k2,2
}

# A shard is the files a greedy deal gives bin k: each file, largest first, goes to the lightest of the N bins
# (the lowest-numbered on a tie); a weight under 1 counts as 1, so equal weights still spread out.
selected=$(schedule | awk -F'\t' -v k="$shard_k" -v n="$shard_n" '
    BEGIN { for (i = 1; i <= n; i++) load[i] = 0 }
    { best = 1; for (i = 2; i <= n; i++) if (load[i] < load[best]) best = i
      load[best] += ($1 < 1 ? 1 : $1); if (best == k) print }')
ordered=()
while IFS= read -r name; do
    if [[ -n "$name" ]]; then ordered+=("$dir/${name#*$'\t'}"); fi
done <<<"$selected"

if [[ "$list_only" -eq 1 ]]; then
    for file in ${ordered[@]+"${ordered[@]}"}; do basename "$file"; done
    exit 0
fi
ran="${#ordered[@]}"

_kill_tree() {
    local sig=$1 pid=$2 child
    if command -v pgrep >/dev/null 2>&1; then
        for child in $(pgrep -P "$pid" 2>/dev/null || true); do
            _kill_tree "$sig" "$child"
        done
    fi
    kill "-$sig" "$pid" 2>/dev/null || true
}

_run_with_timeout() {
    local secs=$1 bin=""
    shift
    if command -v timeout >/dev/null 2>&1; then
        bin=timeout
    elif command -v gtimeout >/dev/null 2>&1; then
        bin=gtimeout
    fi
    if [[ -n "$bin" ]]; then
        if setsid --wait true </dev/null >/dev/null 2>&1; then
            (
                trap '' TTIN TTOU
                exec setsid --wait "$bin" -k 5 "$secs" "$@"
            )
        else
            (
                trap '' TTIN TTOU
                exec "$bin" -k 5 "$secs" "$@"
            )
        fi
        return $?
    fi
    local flag cmd_pid wd_pid rc=0
    flag=$(mktemp "${TMPDIR:-/tmp}/codeo-test-tmo.XXXXXX")
    (
        trap '' TTIN TTOU
        if setsid --wait true </dev/null >/dev/null 2>&1; then
            exec setsid --wait "$@"
        fi
        exec "$@"
    ) &
    cmd_pid=$!
    (
        spid=
        trap '[ -z "${spid:-}" ] || kill "$spid" 2>/dev/null || true; exit 0' TERM INT
        sleep "$secs" &
        spid=$!
        wait "$spid" 2>/dev/null || exit 0
        spid=
        printf '1\n' >"$flag"
        _kill_tree TERM "$cmd_pid"
        kill -0 "$cmd_pid" 2>/dev/null || exit 0
        sleep 5 &
        spid=$!
        wait "$spid" 2>/dev/null || exit 0
        spid=
        _kill_tree KILL "$cmd_pid"
    ) &
    wd_pid=$!
    wait "$cmd_pid" || rc=$?
    _kill_tree TERM "$wd_pid"
    wait "$wd_pid" 2>/dev/null || true
    if [[ -s "$flag" ]]; then
        rm -f -- "$flag"
        return 124
    fi
    rm -f -- "$flag"
    return "$rc"
}

run_one() {
    local name t0 rc=0 secs res n _f tmo=$5
    name=$(basename "$1")
    t0=$(date +%s)
    _run_with_timeout "$tmo" bash "$1" >"$2/$name.log" 2>&1 </dev/null || rc=$?
    secs=$(( $(date +%s) - t0 ))
    if ((rc == 124 || (rc == 137 && secs >= tmo))); then
        printf 'run.sh: %s timed out after %ss\n' "$name" "$tmo" >>"$2/$name.log"
    fi
    if ((rc != 0)); then
        : >"$2/$name.failed"
        res=FAIL
    else
        res=ok
    fi
    if [[ -n "${6:-}" ]]; then
        echo "$secs" >"$2/$name.secs"
    fi
    if [[ "${4:-}" == 1 ]]; then
        if command -v flock >/dev/null 2>&1; then
            (
                flock 9
                : >"$2/.done/$name"
                n=0
                for _f in "$2/.done"/*; do [[ -e "$_f" ]] && n=$((n + 1)); done
                printf '[%d/%d] %s %s (%ds)\n' "$n" "$3" "$name" "$res" "$secs"
            ) 9>>"$2/.progress.flock"
        else
            while ! mkdir "$2/.progress.lock" 2>/dev/null; do
                read -r -t 0.02 _ <> <(:) 2>/dev/null || sleep 1
            done
            : >"$2/.done/$name"
            n=0
            for _f in "$2/.done"/*; do [[ -e "$_f" ]] && n=$((n + 1)); done
            printf '[%d/%d] %s %s (%ds)\n' "$n" "$3" "$name" "$res" "$secs"
            rmdir "$2/.progress.lock" 2>/dev/null || true
        fi
    fi
}
export -f _kill_tree _run_with_timeout run_one

if [[ "$ran" -gt 0 ]]; then
    printf '%s\0' "${ordered[@]}" | xargs -0 -P "$jobs" -I{} bash -c 'run_one "$1" "$2" "$3" "$4" "$5" "$6"' _ {} "$logs" "$ran" "$progress" "$test_timeout" "$test_times"
fi

# CODEO_TEST_TIMES=<non-empty>: print the ten slowest files (seconds, slowest first, ties by name) and totals.
if [[ -n "$test_times" ]]; then
    echo "run.sh: slowest files:"
    total=0
    timing=''
    for file in ${ordered[@]+"${ordered[@]}"}; do
        name=$(basename "$file")
        secs=0
        [[ -e "$logs/$name.secs" ]] && secs=$(cat "$logs/$name.secs")
        total=$((total + secs))
        timing="$timing$secs $name"$'\n'
    done
    # sort to a variable first, so no later stage closes a pipe that sort is still writing to
    timing=$(printf '%s' "$timing" | LC_ALL=C sort -k1,1nr -k2,2)
    while read -r secs name; do
        if [[ -n "$name" ]]; then echo "${secs}s $name"; fi
    done < <(printf '%s\n' "$timing" | awk 'NR <= 10')
    echo "run.sh: files $ran, workers $jobs, total file seconds $total"
fi

failed=()
for file in "${files[@]}"; do
    name=$(basename "$file")
    if [[ -e "$logs/$name.failed" ]]; then
        failed+=("$name")
        printf '=== FAIL: %s\n%s\n' "$name" "$(cat "$logs/$name.log")"
    fi
done

if [[ "${#failed[@]}" -gt 0 ]]; then
    echo "failed: ${failed[*]}" >&2
    exit 1
fi
echo "all cases passed"
