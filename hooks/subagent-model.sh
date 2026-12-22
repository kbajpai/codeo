#!/usr/bin/env bash
# PreToolUse guard that keeps a codeo workflow's subagents on the configured models under both
# Claude Code (Agent/Task) and Antigravity / agy (invoke_subagent). Outside a workflow (no
# .codeo/active) it allows everything: the rule is the workflow's, not the repo's. The lock is
# looked up from the session's cwd (or workspacePaths[0] under agy), so each issue's container is
# judged by its own lock, and a checkout that holds none is never restricted.
# Note on agy fail-open (Spike #362 A8): agy fails open on non-zero exit or non-JSON stdout, so
# this hook catches expected parse errors, never exits non-zero on normal paths, and emits strict
# {"decision":"deny","reason":...} for agy payloads.
set -uo pipefail

hook_host=claude
if [[ -n "${ANTIGRAVITY_CONVERSATION_ID:-}${PLUGIN_ROOT:-}" && -z "${CLAUDE_PLUGIN_ROOT:-}" ]]; then
    hook_host=agy
fi

if ! command -v jq >/dev/null 2>&1; then
    if [[ $hook_host == agy ]]; then
        printf '{"decision":"allow","reason":"codeo: subagent-model: not checking — jq is not installed"}\n'
    else
        printf '{"systemMessage":"codeo: subagent-model: not checking — jq is not installed"}\n'
    fi
    exit 0
fi

input=$(cat 2>/dev/null) || exit 0
[[ -n $input ]] || exit 0

payload_host=$(jq -r 'if (type == "object") and (has("hookEventName") or has("toolCall")) then "agy" else "claude" end' <<<"$input" 2>/dev/null) || exit 0
hook_host=$payload_host

cwd=$(jq -r '.cwd // .workspacePaths[0] // empty' <<<"$input" 2>/dev/null) || cwd=
root=$(git -C "${cwd:-.}" rev-parse --show-toplevel 2>/dev/null) || exit 0
[[ -f "$root/.codeo/active" ]] || exit 0

# lib/env.sh resolves the project from the process cwd, but this hook runs wherever the session's
# host started it, so cd to the project the JSON named before sourcing.
cd "$root" || exit 0
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../lib/env.sh
source "$here/lib/env.sh"
# shellcheck source=../lib/engine.sh
source "$here/lib/engine.sh"

# A missing or unusable config must never break the session's tool calls: fall back to defaults.
# The lookup runs in a subshell, so codeo_cfg's exit on a bad config only ends that subshell.
# An existing config that does not parse is the abnormal case; a key that is merely unset is normal.
notice=
if [[ -f "$root/.codeo/config.json" ]] && ! jq empty "$root/.codeo/config.json" >/dev/null 2>&1; then
    if [[ $hook_host == agy ]]; then
        notice="codeo: subagent-model: not checking against the configured models — .codeo/config.json cannot be read, so the defaults (flash, pro) apply"
    else
        notice="codeo: subagent-model: not checking against the configured models — .codeo/config.json cannot be read, so the defaults (sonnet, opus) apply"
    fi
fi

deny() {
    if [[ $hook_host == agy ]]; then
        local msg=$1
        [[ -z $notice ]] || msg="$notice; $msg"
        jq -n --arg r "$msg" '{decision: "deny", reason: $r}'
        exit 0
    fi
    jq -n --arg r "$1" --arg n "$notice" '{hookSpecificOutput: {hookEventName: "PreToolUse",
        permissionDecision: "deny", permissionDecisionReason: $r}} + (if $n == "" then {} else {systemMessage: $n} end)'
    exit 0
}

# allow: exits 0, saying so first when the config could not be read.
allow() {
    if [[ -n $notice ]]; then
        if [[ $hook_host == agy ]]; then
            jq -n --arg r "$notice" '{decision: "allow", reason: $r}'
        else
            jq -n --arg n "$notice" '{systemMessage: $n}'
        fi
    fi
    exit 0
}

if [[ $hook_host == agy ]]; then
    allowed=$(codeo_cfg .models.agy.subagent 2>/dev/null) || {
        base_sub=$(codeo_cfg .models.subagent 2>/dev/null) || base_sub=sonnet
        allowed=$(codeo_agy_model_for "$base_sub")
    }
    reviewer=$(codeo_cfg .models.agy.reviewer 2>/dev/null) || {
        base_rev=$(codeo_cfg .models.reviewer 2>/dev/null) || base_rev=opus
        reviewer=$(codeo_agy_model_for "$base_rev")
    }
    model=$(jq -r '.toolCall.args.Model // .toolCall.args.model // empty' <<<"$input" 2>/dev/null) || model=
    role=$(jq -r '.toolCall.args.Role // .toolCall.args.description // empty' <<<"$input" 2>/dev/null) || role=
    prompt=$(jq -r '.toolCall.args.Prompt // empty' <<<"$input" 2>/dev/null) || prompt=
    # invoke_subagent defaults Model to "inherit" when omitted.
    effective_model=${model:-inherit}
    is_qc=0
    case $role in
        "QC review:"* | "QC Reviewer"* | "QC reviewer"*) is_qc=1 ;;
    esac
    case $prompt in
        "QC review:"*) is_qc=1 ;;
    esac
    if [[ $effective_model == "$allowed" ]]; then
        allow
    elif [[ $effective_model == "$reviewer" && $is_qc -eq 1 ]]; then
        allow
    fi
    if [[ -z $model ]]; then
        model='nothing (defaults to "inherit")'
    fi
    deny "A codeo workflow is active: every agy subagent must pass Model \"$allowed\" (got \"$model\"). The one exception is the QC code reviewer: Model \"$reviewer\" with a Role or Prompt starting \"QC review:\"."
fi

allowed=$(codeo_cfg .models.subagent 2>/dev/null) || allowed=sonnet
reviewer=$(codeo_cfg .models.reviewer 2>/dev/null) || reviewer=opus

model=$(jq -r '.tool_input.model // empty' <<<"$input" 2>/dev/null) || model=
type=$(jq -r '.tool_input.subagent_type // empty' <<<"$input" 2>/dev/null) || type=
desc=$(jq -r '.tool_input.description // empty' <<<"$input" 2>/dev/null) || desc=

# A fork ignores `model` and always inherits the caller's, so no fork can be held to the model.
[[ $type == fork ]] && deny "A codeo workflow is active: forks inherit the skill's model. Dispatch a named subagent type with model \"$allowed\" instead."

case $model in
    "$allowed" | "claude-$allowed"-*) allow ;;
    "$reviewer" | "claude-$reviewer"-*) [[ $desc == "QC review:"* ]] && allow ;;
    '') model='nothing, so it would inherit the skill model' ;;
esac

deny "A codeo workflow is active: every subagent must pass model \"$allowed\" (got \"$model\"). The one exception is the QC code reviewer: model \"$reviewer\" with a description starting \"QC review:\"."
