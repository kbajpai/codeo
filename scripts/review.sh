#!/usr/bin/env bash
# The optional second reviewer: agy (the Antigravity CLI) beside the /codeo:qc code reviewer.
#
#   review.sh settings          print the review.agy.* settings, one name=value per line:
#                               command, model, effort, timeout, repoContext
#   review.sh status            (not yet implemented)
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

case "${1:-}" in
    settings)
        [[ $# -eq 1 ]] || usage
        settings
        ;;
    *)
        usage
        ;;
esac
