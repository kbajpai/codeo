#!/usr/bin/env bash
# The optional second reviewer: agy (the Antigravity CLI) beside the /codeo:qc code reviewer.
#
#   review.sh settings          print the review.agy.* settings, one name=value per line:
#                               command, model, effort, timeout, repoContext
#   review.sh status            print installed=<yes|no>, sign-in=<yes|no|unknown>, model=<name|default>
#                               and claude-model=<yes|no>; always exits 0
#   review.sh run <point> <file>...
#                               send the files to agy for a review at <point> (qc, plan, issue or
#                               triage); agy sees only those files, copied into a scratch directory
#                               outside the repository, and, with repoContext, the committed tree
#
# Settings come from .codeo/config.json under review.agy: command (default agy), model and effort
# (default empty: agy's own), timeout (seconds, a positive integer, default 600) and repoContext
# (true or false, default false).
# Exit codes: 0 success; 2 a usage error or a setting that is not valid; 13 agy failed (until the
# result is checked); 15 an input refused; 1 any other failure.
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lib/env.sh"

usage() {
    echo "usage: review.sh settings | status | run <point> <file>..." >&2
    exit 2
}

bad_setting() {
    echo "codeo: $*" >&2
    exit 2
}

# agy_setting <key> <default>: review.agy.<key>, or the default when absent. A boolean false is a
# value, not an absence, so it is read with jq's own default rather than codeo_cfg's empty test.
agy_setting() {
    local value
    value=$(codeo_cfg ".review.agy.$1 // empty" || true)
    printf '%s\n' "${value:-$2}"
}

settings() {
    local command model effort timeout repo_context
    command=$(agy_setting command agy)
    model=$(agy_setting model "")
    effort=$(agy_setting effort "")
    timeout=$(agy_setting timeout 600)
    [[ "$timeout" =~ ^[1-9][0-9]*$ ]] || bad_setting "review.agy.timeout must be a positive integer"
    # jq's // treats false as absent, so read the key's own text.
    repo_context=$(codeo_cfg '.review.agy.repoContext | if . == null then "false" elif type == "boolean" then tostring else "bad" end' || true)
    [[ "$repo_context" == true || "$repo_context" == false ]] || bad_setting "review.agy.repoContext must be true or false"
    printf 'command=%s\nmodel=%s\neffort=%s\ntimeout=%s\nrepoContext=%s\n' \
        "$command" "$model" "$effort" "$timeout" "$repo_context"
}

# status: never fails. The sign-in probe is `agy usage` (exit 0 signed in, 1 signed out, no model
# call) under timeout 20. A probe that exits non-zero but not by the timeout is read as "no": a
# command that fails everything cannot be used to review, which is what the answer is for. Only a
# timeout (124) or a probe that could not run (126, 127) is "unknown", as is an absent command.
status() {
    local command model installed=no signin=unknown claude=no rc=0
    command=$(agy_setting command agy)
    model=$(agy_setting model "")
    if [[ "$command" == */* ]]; then
        [[ -x "$command" && -f "$command" ]] && installed=yes
    elif command -v -- "$command" > /dev/null 2>&1; then
        installed=yes
    fi
    if [[ "$installed" == yes ]]; then
        timeout 20 "$command" usage > /dev/null 2>&1 < /dev/null || rc=$?
        case "$rc" in
            0) signin=yes ;;
            124 | 126 | 127) signin=unknown ;;
            *) signin=no ;;
        esac
    fi
    shopt -s nocasematch
    [[ "$model" =~ (^|[^a-z])(claude|opus|sonnet|haiku) ]] && claude=yes
    shopt -u nocasematch
    printf 'installed=%s\nsign-in=%s\nmodel=%s\nclaude-model=%s\n' \
        "$installed" "$signin" "${model:-default}" "$claude"
}

# The files that are the workflow's own record, or that carry its header, never leave the machine.
dossier_names=" init.md issue.md plan.md implement.md qc.md close.md triage.md cleanup.md "

# refuse <path> <why>: exit 15 before agy is touched.
refuse() {
    echo "codeo: agy not run: refused input — $1: $2" >&2
    exit 15
}

header_re='^[[:space:]]*# Issue #[0-9]+ — [[:alnum:]_ -]+[[:space:]]*$'

# guard_path <path>: refuse a file inside a .codeo directory or a dossier by name, as passed or as
# resolved. Anything else unusable is a usage error.
guard_path() {
    local path=$1 real name
    [[ -f "$path" && -r "$path" ]] || bad_setting "not a readable file: $path"
    real=$(realpath -- "$path")
    case "/$real/" in
        */.codeo/*) refuse "$path" "it is inside a .codeo directory" ;;
    esac
    for name in "$(basename -- "$path")" "$(basename -- "$real")"; do
        [[ "$dossier_names" != *" $name "* ]] || refuse "$path" "its name is a workflow dossier file's"
    done
}

# has_header <path>: true when a line (CR, LF or CRLF ended) is a dossier's header line.
has_header() {
    # grep -c reads everything: an early-exit grep -q would SIGPIPE tr and fail the pipeline open.
    # Anything but a clean answer (tr ok, grep 0 or 1, a number) counts as a header, so it fails closed.
    local res n tr_rc grep_rc
    res=$(
        set +e
        tr '\r' '\n' < "$1" 2> /dev/null | LC_ALL=C grep -acE -- "$header_re" 2> /dev/null
        printf ' %s %s' "${PIPESTATUS[0]}" "${PIPESTATUS[1]}"
    )
    read -r n tr_rc grep_rc <<< "${res//$'\n'/}"
    [[ "$n" =~ ^[0-9]+$ && "$tr_rc" == 0 && ( "$grep_rc" == 0 || "$grep_rc" == 1 ) ]] || return 0
    [[ "$n" -gt 0 ]]
}

# guard_header <path> <label>: refuse a file that carries a dossier's header line.
guard_header() {
    ! has_header "$1" || refuse "$2" "it has a workflow dossier's header line, or could not be checked"
}

# strip_dossiers <dir>: remove from the repository copy everything the input guard would refuse, and
# every symlink (which could lead out of the copy). It fails closed: whatever could not be removed
# is found again by a second pass, and that refuses the run.
strip_dossiers() {
    local dir=$1 name f
    find "$dir" -type l -delete
    find "$dir" -name .codeo -prune -exec rm -rf {} +
    for name in $dossier_names; do
        find "$dir" -type f -name "$name" -delete
    done
    while IFS= read -r -d '' f; do
        ! has_header "$f" || rm -f -- "$f" || true
    done < <(find "$dir" -type f -print0)
    while IFS= read -r -d '' f; do
        ! has_header "$f" || refuse "${f#"$dir"/}" "it has a workflow dossier's header line and could not be removed from the repository copy"
    done < <(find "$dir" -type f -print0)
    [[ -z "$(find "$dir" \( -type l -o -name .codeo \) -print -quit)" ]] || refuse "$dir" "a link or .codeo directory could not be removed from the repository copy"
}

scratch=
out_file=
child=
cleanup() {
    if [[ -n "$child" ]]; then
        kill -TERM -- "-$child" 2> /dev/null || kill -TERM "$child" 2> /dev/null || true
        for _ in $(seq 20); do
            kill -0 "$child" 2> /dev/null || break
            sleep 0.1
        done
        kill -KILL -- "-$child" 2> /dev/null || kill -KILL "$child" 2> /dev/null || true
        wait "$child" 2> /dev/null || true
        child=
    fi
    [[ -z "$scratch" ]] || rm -rf -- "$scratch"
    [[ -z "$out_file" ]] || rm -f -- "$out_file"
}

run() {
    local point=${1:-} command timeout repo_context key value f base bytes
    [[ $# -ge 2 ]] || usage
    shift
    case "$point" in
        qc | plan | issue | triage) ;;
        *) bad_setting "unknown review point: $point (use qc, plan, issue or triage)" ;;
    esac
    local -A seen=()
    for f in "$@"; do
        guard_path "$f"
        base=$(basename -- "$f")
        [[ "$base" != *[[:space:]]* ]] || bad_setting "a file name with a space is not accepted: $f"
        [[ -z "${seen[$base]:-}" ]] || bad_setting "two inputs are named $base"
        seen[$base]=1
    done
    while IFS="=" read -r key value; do
        case "$key" in
            command) command=$value ;;
            timeout) timeout=$value ;;
            repoContext) repo_context=$value ;;
        esac
    done < <(settings)

    trap cleanup EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    scratch=$(mktemp -d)
    out_file=$(mktemp)
    mkdir "$scratch/input"
    local total=0 repo_files=0 repo_bytes=0
    local -a lines=()
    # Copy first, then judge and measure the copy: what was checked is what is sent.
    for f in "$@"; do
        base=$(basename -- "$f")
        cp -- "$(realpath -- "$f")" "$scratch/input/$base"
        guard_header "$scratch/input/$base" "$f"
        bytes=$(wc -c < "$scratch/input/$base")
        total=$((total + bytes))
        lines+=("review:   $base  $bytes bytes")
    done
    if [[ "$repo_context" == true ]]; then
        mkdir "$scratch/repo"
        (cd "$(git rev-parse --show-toplevel)" && git archive --format=tar HEAD -- . ':(exclude).codeo' | tar -x -C "$scratch/repo")
        strip_dossiers "$scratch/repo"
        repo_files=$(find "$scratch/repo" -type f | wc -l)
        repo_bytes=$(find "$scratch/repo" -type f -printf '%s\n' | awk '{ s += $1 } END { print s + 0 }')
        total=$((total + repo_bytes))
        lines+=("review:   repository copy: $repo_files files, $repo_bytes bytes")
    fi
    {
        echo "review: sending to agy ($point):"
        printf '%s\n' "${lines[@]}"
        echo "review:   total $total bytes"
    } >&2

    local rc=0
    local -a group=()
    if command -v setsid > /dev/null 2>&1; then
        group=(setsid)
        local help
        help=$(setsid --help 2>&1 || true)
        [[ "$help" != *--wait* ]] || group+=(--wait)
    fi
    (cd "$scratch" && exec "${group[@]}" "$command" --print=review) > "$out_file" 2>&1 < /dev/null &
    child=$!
    wait "$child" || rc=$?
    child=
    [[ $rc -eq 0 ]] || exit 13
    jq '.structured_output' < "$out_file" || exit 13
}

case "${1:-}" in
    run)
        shift
        run "$@"
        ;;
    status)
        [[ $# -eq 1 ]] || usage
        status
        ;;
    settings)
        [[ $# -eq 1 ]] || usage
        settings
        ;;
    *)
        usage
        ;;
esac
