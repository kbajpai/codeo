#!/usr/bin/env bash
# Host runtime mode (claude vs agy) and single-engine isolation policy. Source after lib/env.sh;
# safe under `set -euo pipefail`, does nothing at source time.
#
# Environment variables:
#   CODEO_HOST_MODE       optional override: "claude" or "agy". When unset, "agy" is selected if any
#                         ANTIGRAVITY_* variable is set in the environment, else "claude".
#   CODEO_CROSS_ENGINE    optional per-session opt-in for cross-engine agy calls from claude mode:
#                         1/true/yes/on/allow enables; 0/false/no/off disables (beats config).
#   CODEO_AGY_PLUGINS_DIR optional override for agy's installed plugins directory (default
#                         $HOME/.gemini/config/plugins; tests only).
#
# Config keys (.codeo/config.json):
#   review.crossEngine    boolean, default false: validated if present, but NEVER authorizes cross-engine
#                         calls on its own; cross-engine execution requires explicit user-local opt-in via
#                         CODEO_CROSS_ENGINE=1 or ${XDG_CONFIG_HOME:-$HOME/.config}/codeo/review.json
#                         ({"crossEngine": true}).
#   models.agy.subagent   optional agy subagent model tier (flash_lite, flash, pro, inherit).
#   models.agy.reviewer   optional agy QC reviewer model tier (flash_lite, flash, pro, inherit).
#
# Functions:
#   codeo_host_mode            print "claude" or "agy"; exit 2 on invalid CODEO_HOST_MODE
#   codeo_cross_engine_status  print "on" or "off"; exit 2 on invalid CODEO_CROSS_ENGINE or review.crossEngine
#   codeo_cross_engine_enabled return 0 when cross-engine is on, 1 when off, 2 on invalid setting
#   codeo_agy_allowed          return 0 when agy may be invoked (agy mode, or claude mode with cross-engine on),
#                              1 when blocked by single-engine claude mode, 2 on invalid setting
#   codeo_agy_single_engine_msg print the canonical single-engine refusal line
#   codeo_claude_allowed       return 0 when headless claude may be invoked (claude mode, or agy mode with
#                              cross-engine on), 1 when blocked by single-engine agy mode, 2 on invalid setting
#   codeo_claude_single_engine_msg print the canonical single-engine agy refusal line
#   codeo_backend_allowed <agy|claude>  dispatch to codeo_agy_allowed or codeo_claude_allowed
#   codeo_backend_single_engine_msg <agy|claude>  print the single-engine refusal line for the backend
#   codeo_agy_model_for <tier> map a Claude tier (haiku/sonnet/opus) to agy's tier (flash_lite/flash/pro),
#                              or pass an agy model tier/name through unchanged
#   codeo_agy_plugins_dir      print the agy installed plugins directory
#   codeo_plugin_root_resolve  print the codeo plugin root without requiring CLAUDE_PLUGIN_ROOT

codeo_agy_plugins_dir() {
    printf '%s\n' "${CODEO_AGY_PLUGINS_DIR:-${HOME:-}/.gemini/config/plugins}"
}

codeo_host_mode() {
    local val=${CODEO_HOST_MODE:-}
    if [[ -n "$val" ]]; then
        case "$val" in
            claude | agy) printf '%s\n' "$val"; return 0 ;;
            *)
                echo "codeo: CODEO_HOST_MODE must be claude or agy (got '$val')" >&2
                return 2
                ;;
        esac
    fi
    # Spike #362 A10/A11: agy exports ANTIGRAVITY_* variables into both hooks and skill shells.
    if [[ -n "${ANTIGRAVITY_AGENT:-}${ANTIGRAVITY_CONVERSATION_ID:-}${ANTIGRAVITY_PROJECT_ID:-}${ANTIGRAVITY_CLI:-}" ]]; then
        printf 'agy\n'
        return 0
    fi
    local var
    while IFS= read -r var; do
        case "$var" in
            ANTIGRAVITY_*)
                if [[ -n "${!var:-}" ]]; then
                    printf 'agy\n'
                    return 0
                fi
                ;;
        esac
    done < <(compgen -e 2>/dev/null || true)
    printf 'claude\n'
}

codeo_review_user_config_file() {
    local base=${XDG_CONFIG_HOME:-}
    [[ "$base" == /* ]] || base=""
    if [[ -z "$base" ]]; then
        [[ -n "${HOME:-}" ]] || return 1
        base=$HOME/.config
    fi
    while [[ "$base" == */ && "$base" != / ]]; do base=${base%/}; done
    printf '%s/codeo/review.json\n' "$base"
}

codeo_cross_engine_status() {
    local env_val=${CODEO_CROSS_ENGINE:-}
    if [[ -n "$env_val" ]]; then
        case "$env_val" in
            1 | true | yes | on | allow) printf 'on\n'; return 0 ;;
            0 | false | no | off) printf 'off\n'; return 0 ;;
            *)
                echo "codeo: CODEO_CROSS_ENGINE must be 1/true/yes/on or 0/false/no/off (got '$env_val')" >&2
                return 2
                ;;
        esac
    fi
    # Validate working-tree review.crossEngine type if present, but never let repo config grant cross-engine execution.
    local cfg_file="${CODEO_STATE_DIR:-}/config.json" cfg_val=absent
    if [[ -n "${CODEO_PROJECT_ROOT:-}" && -f "$cfg_file" ]] && jq empty "$cfg_file" >/dev/null 2>&1; then
        cfg_val=$(jq -r 'if (.review | type) != "object" or (.review.crossEngine == null) then "absent"
            elif (.review.crossEngine | type) == "boolean" then (.review.crossEngine | tostring)
            else "bad" end' "$cfg_file" 2>/dev/null || echo "absent")
    fi
    if [[ "$cfg_val" == bad ]]; then
        echo "codeo: review.crossEngine must be true or false" >&2
        return 2
    fi
    # User-local opt-in file: ${XDG_CONFIG_HOME:-$HOME/.config}/codeo/review.json -> {"crossEngine": true}.
    local user_file="" user_val=absent
    user_file=$(codeo_review_user_config_file 2>/dev/null) || user_file=""
    if [[ -n "$user_file" && -f "$user_file" ]]; then
        if ! jq -e 'type == "object"' "$user_file" >/dev/null 2>&1; then
            echo "codeo: $user_file is not a valid JSON object" >&2
            return 2
        fi
        user_val=$(jq -r 'if .crossEngine == null then "absent"
            elif (.crossEngine | type) == "boolean" then (.crossEngine | tostring)
            else "bad" end' "$user_file" 2>/dev/null || echo "bad")
        case "$user_val" in
            true) printf 'on\n'; return 0 ;;
            false | absent) printf 'off\n'; return 0 ;;
            *)
                echo "codeo: $user_file: crossEngine must be true or false" >&2
                return 2
                ;;
        esac
    fi
    printf 'off\n'
    return 0
}

codeo_cross_engine_enabled() {
    local st rc=0
    st=$(codeo_cross_engine_status) || rc=$?
    ((rc == 0)) || return "$rc"
    [[ "$st" == on ]]
}

codeo_agy_single_engine_msg() {
    printf '%s\n' 'codeo: single-engine claude mode is active; cross-engine agy calls are off by default (set CODEO_CROSS_ENGINE=1 or {"crossEngine": true} in ~/.config/codeo/review.json to opt in)'
}

codeo_agy_allowed() {
    local mode rc=0
    mode=$(codeo_host_mode) || rc=$?
    ((rc == 0)) || return "$rc"
    if [[ "$mode" == agy ]]; then
        return 0
    fi
    codeo_cross_engine_enabled
}

codeo_claude_single_engine_msg() {
    printf '%s\n' 'codeo: single-engine agy mode is active; cross-engine claude calls are off by default (set CODEO_CROSS_ENGINE=1 or {"crossEngine": true} in ~/.config/codeo/review.json to opt in)'
}

codeo_claude_allowed() {
    local mode rc=0
    mode=$(codeo_host_mode) || rc=$?
    ((rc == 0)) || return "$rc"
    if [[ "$mode" == claude ]]; then
        return 0
    fi
    codeo_cross_engine_enabled
}

codeo_backend_allowed() {
    case "${1:-agy}" in
        agy) codeo_agy_allowed ;;
        claude) codeo_claude_allowed ;;
        *)
            echo "codeo: unknown review backend '${1:-}' (expected agy or claude)" >&2
            return 2
            ;;
    esac
}

codeo_backend_single_engine_msg() {
    case "${1:-agy}" in
        agy) codeo_agy_single_engine_msg ;;
        claude) codeo_claude_single_engine_msg ;;
    esac
}

codeo_agy_model_for() {
    case "${1:-}" in
        haiku) printf 'flash_lite\n' ;;
        sonnet) printf 'flash\n' ;;
        opus) printf 'pro\n' ;;
        "") printf 'flash\n' ;;
        *) printf '%s\n' "$1" ;;
    esac
}

codeo_plugin_root_resolve() {
    local d
    for d in "${CLAUDE_PLUGIN_ROOT:-}" "${PLUGIN_ROOT:-}"; do
        if [[ -n "$d" && -f "$d/lib/env.sh" ]]; then
            (cd "$d" 2>/dev/null && pwd) && return 0
        fi
    done
    local agy_dir
    agy_dir="$(codeo_agy_plugins_dir)/codeo"
    if [[ -f "$agy_dir/lib/env.sh" ]]; then
        (cd "$agy_dir" 2>/dev/null && pwd) && return 0
    fi
    if command -v agy >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
        d=$(agy plugin list --json 2>/dev/null | jq -r '.[] | select(.name == "codeo") | .path // empty' 2>/dev/null | head -n 1 || true)
        if [[ -n "$d" && -f "$d/lib/env.sh" ]]; then
            (cd "$d" 2>/dev/null && pwd) && return 0
        fi
    fi
    if [[ -n "${CODEO_PLUGIN_ROOT:-}" && -f "$CODEO_PLUGIN_ROOT/lib/env.sh" ]]; then
        (cd "$CODEO_PLUGIN_ROOT" 2>/dev/null && pwd) && return 0
    fi
    d=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd) || return 1
    [[ -f "$d/lib/env.sh" ]] || return 1
    printf '%s\n' "$d"
}
