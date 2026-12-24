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

# codeo_agy_record <point> <agy-output-file> <configured-model>
#   Appends one line {ts, point, session, model, duration_seconds, num_turns, usage} to the record of the repository
#   containing the current directory, from agy's own JSON output: usage as agy printed it ({} when absent), model from
#   its .model, else the configured model, else "". The session is CLAUDE_CODE_SESSION_ID (or ""). One printf in
#   append mode, which is best effort for a short line, not a strict POSIX or NFS atomicity guarantee
#   (codeo_agy_rows skips a line that does not parse). Exit 0 when written; else exit 1 and one stderr line
#   `codeo: agy run not recorded: <why>` (not a repository, not writable, unreadable output). Callers under set -e
#   write `codeo_agy_record ... || true`.
codeo_agy_record() {
    local why
    if why=$(_codeo_agy_append "$@"); then
        return 0
    fi
    printf 'codeo: agy run not recorded: %s\n' "$why" >&2
    return 1
}

# _codeo_agy_append: the work of codeo_agy_record; prints the reason on stdout and returns 1 when it cannot write.
_codeo_agy_append() {
    local point=${1-} file=${2-} model=${3-} runs line
    runs=$(codeo_agy_runs_file) || {
        echo "not inside a git repository"
        return 1
    }
    line=$(jq -c --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg point "$point" \
        --arg session "${CLAUDE_CODE_SESSION_ID-}" --arg cfg "$model" '
        {ts: $ts, point: $point, session: $session,
         model: (if (.model | type) == "string" and .model != "" then .model else $cfg end),
         duration_seconds: (if (.duration_seconds | type) == "number" then .duration_seconds else 0 end),
         num_turns: (if (.num_turns | type) == "number" then .num_turns else 0 end),
         usage: (if (.usage | type) == "object" then .usage else {} end)}' "$file" 2>/dev/null) || {
        echo "agy's output could not be read"
        return 1
    }
    mkdir -p "${runs%/*}" 2>/dev/null || {
        echo "cannot create ${runs%/*}"
        return 1
    }
    { printf '%s\n' "$line" >>"$runs"; } 2>/dev/null || {
        echo "cannot write $runs"
        return 1
    }
}

# codeo_claude_runs_file [dir]: absolute path of the per-repository headless claude review record
# (<git common dir>/codeo/claude-runs.jsonl); exit 1 outside a repository.
codeo_claude_runs_file() {
    local top common
    top=$(cd "${1:-.}" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null) || return 1
    [[ -n $top ]] || return 1
    common=$(cd "$top" && cd "$(git rev-parse --git-common-dir)" && pwd -P) || return 1
    printf '%s/codeo/claude-runs.jsonl\n' "$common"
}

# codeo_claude_record <point> <claude-output-file> <configured-model>:
# Appends one JSON line {ts, point, backend, session, model, duration_seconds, num_turns, total_cost_usd, usage}
# to <git common dir>/codeo/claude-runs.jsonl. Never fails the caller when used as `codeo_claude_record ... || true`.
codeo_claude_record() {
    local why
    if why=$(_codeo_claude_append "$@"); then
        return 0
    fi
    printf 'codeo: claude run not recorded: %s\n' "$why" >&2
    return 1
}

_codeo_claude_append() {
    local point=${1-} file=${2-} model=${3-} runs line
    runs=$(codeo_claude_runs_file) || {
        echo "not inside a git repository"
        return 1
    }
    line=$(jq -c --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" --arg point "$point" \
        --arg session "${CLAUDE_CODE_SESSION_ID-}" --arg cfg "$model" '
        ((.modelUsage // {}) | if type == "object" then (keys[0] // "") else "" end) as $mu_model
        | (.usage // {} | if type == "object" then . else {} end) as $u
        | {ts: $ts, point: $point, backend: "claude", session: $session,
           model: (if $mu_model != "" then $mu_model elif (.model | type) == "string" and .model != "" then .model else $cfg end),
           duration_seconds: (if (.duration_ms | type) == "number" then (.duration_ms / 1000) elif (.duration_seconds | type) == "number" then .duration_seconds else 0 end),
           num_turns: (if (.num_turns | type) == "number" then .num_turns else 0 end),
           total_cost_usd: (if (.total_cost_usd | type) == "number" then .total_cost_usd else 0 end),
           usage: {
             input_tokens: ($u.input_tokens // 0),
             cache_read_input_tokens: ($u.cache_read_input_tokens // 0),
             cache_creation_input_tokens: ($u.cache_creation_input_tokens // 0),
             output_tokens: ($u.output_tokens // 0),
             thinking_tokens: (($u.output_tokens_details // {}) | if type == "object" then (.thinking_tokens // 0) else 0 end)
           }}' "$file" 2>/dev/null) || {
        echo "claude output could not be read"
        return 1
    }
    mkdir -p "${runs%/*}" 2>/dev/null || {
        echo "cannot create ${runs%/*}"
        return 1
    }
    { printf '%s\n' "$line" >>"$runs"; } 2>/dev/null || {
        echo "cannot write $runs"
        return 1
    }
}
