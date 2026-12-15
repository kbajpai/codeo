#!/usr/bin/env bash
# Reads the per-repository record of headless agy runs: one JSON line per success in
# <git common dir>/codeo/agy-runs.jsonl, shared by every linked worktree. A sourced library: it sets no shell
# options and has no top-level effects. Needs git and jq.
#
#   codeo_agy_runs_file [dir]            prints the absolute path of the record of the repository containing dir
#                                        (default .); exit 1, no output, outside a repository
#   codeo_agy_rows <session> <since> [<end>]
#                                        prints one JSON array of token rows (lib/agy-rows.jq) for the session's
#                                        runs with since <= ts <= end ([] without a file, session or run);
#                                        <end> empty: no upper bound

_codeo_agy_lib=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

codeo_agy_runs_file() {
    local top common
    top=$(cd "${1:-.}" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null) || return 1
    [[ -n $top ]] || return 1
    common=$(cd "$top" && cd "$(git rev-parse --git-common-dir)" && pwd -P) || return 1
    printf '%s/codeo/agy-runs.jsonl\n' "$common"
}

codeo_agy_rows() {
    local sid=${1-} since=${2-} end=${3-} file
    if [[ -z $sid ]] || ! file=$(codeo_agy_runs_file) || [[ ! -f $file ]]; then
        echo '[]'
        return 0
    fi
    jq -nR -L "$_codeo_agy_lib" -f "$_codeo_agy_lib/agy-rows.jq" \
        --arg sid "$sid" --arg since "$since" --arg end "$end" <"$file"
}
