#!/usr/bin/env bash
# The optional second reviewer: agy (the Antigravity CLI) beside the /codeo:qc code reviewer.
#
#   review.sh settings          print the review.agy.* settings, one name=value per line:
#                               command, model, effort, timeout, repoContext
#   review.sh status            print installed=<yes|no>, sign-in=<yes|no|unknown>, model=<name|default>
#                               and claude-model=<yes|no>; always exits 0
#   review.sh run <point> <file>...   (not yet implemented)
#
# Settings come from .codeo/config.json under review.agy: command (default agy), model and effort
# (default empty: agy's own), timeout (seconds, a positive integer, default 600) and repoContext
# (true or false, default false).
# Exit codes: 0 success; 2 a usage error or a setting that is not valid; 1 any other failure.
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

case "${1:-}" in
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
