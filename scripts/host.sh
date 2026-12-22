#!/usr/bin/env bash
# Queries the active host runtime mode, cross-engine opt-in status, plugin root, and host-adapted
# subagent models.
#
#   host.sh mode           print "claude" or "agy" (exit 2 on invalid CODEO_HOST_MODE)
#   host.sh cross-engine   print "on" or "off" (exit 2 on invalid CODEO_CROSS_ENGINE / review.crossEngine)
#   host.sh agy-allowed    exit 0 ("allowed") when agy may be invoked; exit 16 (and print the single-engine
#                          message on stderr) when blocked in single-engine claude mode; exit 2 on bad setting
#   host.sh plugin-root    print the resolved codeo plugin root without requiring CLAUDE_PLUGIN_ROOT
#   host.sh models         print subagent=<model> and reviewer=<model> for the active host mode
set -euo pipefail

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../lib/env.sh
source "$plugin_root/lib/env.sh"
# shellcheck source=../lib/engine.sh
source "$plugin_root/lib/engine.sh"

usage() {
    echo "usage: host.sh mode | cross-engine | agy-allowed | plugin-root | models" >&2
    exit 2
}

cmd_models() {
    local mode sub rev
    mode=$(codeo_host_mode) || exit $?
    if [[ "$mode" == agy ]]; then
        sub=$(codeo_cfg .models.agy.subagent 2>/dev/null) || {
            sub=$(codeo_cfg .models.subagent 2>/dev/null) || sub=sonnet
            sub=$(codeo_agy_model_for "$sub")
        }
        rev=$(codeo_cfg .models.agy.reviewer 2>/dev/null) || {
            rev=$(codeo_cfg .models.reviewer 2>/dev/null) || rev=opus
            rev=$(codeo_agy_model_for "$rev")
        }
    else
        sub=$(codeo_cfg .models.subagent 2>/dev/null) || sub=sonnet
        rev=$(codeo_cfg .models.reviewer 2>/dev/null) || rev=opus
    fi
    printf 'subagent=%s\nreviewer=%s\n' "$sub" "$rev"
}

case "${1:-}" in
    mode)
        [[ $# -eq 1 ]] || usage
        codeo_host_mode
        ;;
    cross-engine)
        [[ $# -eq 1 ]] || usage
        codeo_cross_engine_status
        ;;
    agy-allowed)
        [[ $# -eq 1 ]] || usage
        rc=0
        codeo_agy_allowed || rc=$?
        if ((rc == 0)); then
            echo "allowed"
            exit 0
        elif ((rc == 1)); then
            codeo_agy_single_engine_msg >&2
            exit 16
        fi
        exit "$rc"
        ;;
    plugin-root)
        [[ $# -eq 1 ]] || usage
        codeo_plugin_root_resolve
        ;;
    models)
        [[ $# -eq 1 ]] || usage
        cmd_models
        ;;
    *) usage ;;
esac
