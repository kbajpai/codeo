#!/usr/bin/env bash
# Exercises hooks/subagent-model.sh by feeding it the PreToolUse JSON a session would, against
# scratch git repos. The hook must judge the project named by the JSON's cwd, never the process cwd.
#
#   subagent-model.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
hook="$plugin_root/hooks/subagent-model.sh"

scratch_root=$(mktemp -d)
trap 'rm -rf "$scratch_root"' EXIT
export HOME="$scratch_root/home"
mkdir -p "$HOME"
unset PLUGIN_ROOT ANTIGRAVITY_CONVERSATION_ID

failures=0
case_desc=
assert_eq() {
    if [[ $2 != "$3" ]]; then
        echo "FAIL: $case_desc — $1: want [$2] got [$3]"
        failures=$((failures + 1))
    fi
}
assert_contains() {
    if [[ $3 != *"$2"* ]]; then
        echo "FAIL: $case_desc — $1: want substring [$2] in [$3]"
        failures=$((failures + 1))
    fi
}

# A scratch project; $2 non-empty seeds a config with that models block, $3 non-empty takes the lock.
project() {
    local dir="$scratch_root/$1"
    git init -q "$dir"
    mkdir -p "$dir/.codeo"
    if [[ -n ${2:-} ]]; then
        jq -n --argjson m "$2" '{schema: 1, repo: {owner: "o", name: "n"}, baseBranch: "main", models: $m}' \
            >"$dir/.codeo/config.json"
    fi
    if [[ -n ${3:-} ]]; then echo 1 >"$dir/.codeo/active"; fi
    printf '%s\n' "$dir"
}

# run_hook <project dir> <tool_input json>: prints the hook's stdout; always runs from elsewhere.
run_hook() {
    jq -n --arg cwd "$1" --argjson ti "$2" '{cwd: $cwd, tool_input: $ti}' |
        (cd "$scratch_root" && bash "$hook")
}
decision() { if [[ -z $1 ]]; then echo allow; else jq -r ".hookSpecificOutput.permissionDecision // \"allow\"" <<<"$1"; fi; }

case_desc=hook_allows_everything_without_a_lock
p=$(project nolock '' '')
out=$(run_hook "$p" '{"subagent_type":"fork"}')
assert_eq "fork" allow "$(decision "$out")"
out=$(run_hook "$p" '{"model":"opus","description":"anything"}')
assert_eq "opus" allow "$(decision "$out")"
out=$(run_hook "$scratch_root" '{"subagent_type":"fork"}')
assert_eq "outside a repo" allow "$(decision "$out")"

case_desc=hook_denies_a_fork_while_locked
p=$(project forklock '' x)
out=$(run_hook "$p" '{"subagent_type":"fork","model":"sonnet"}')
assert_eq "fork" deny "$(decision "$out")"
assert_contains "reason" "forks inherit" "$out"
assert_contains "self-contained" "codeo" "$out"

case_desc=hook_allows_sonnet_while_locked
p=$(project sonnet '' x)
out=$(run_hook "$p" '{"model":"sonnet","subagent_type":"general-purpose"}')
assert_eq "sonnet" allow "$(decision "$out")"
out=$(run_hook "$p" '{"model":"claude-sonnet-5-5"}')
assert_eq "full id" allow "$(decision "$out")"
out=$(run_hook "$p" '{"subagent_type":"general-purpose"}')
assert_eq "no model" deny "$(decision "$out")"
assert_contains "no model reason" "inherit the skill model" "$out"

case_desc=hook_allows_opus_only_for_a_qc_review_description
out=$(run_hook "$p" '{"model":"opus","description":"QC review: diff"}')
assert_eq "qc review" allow "$(decision "$out")"
out=$(run_hook "$p" '{"model":"opus","description":"Explore the code"}')
assert_eq "other opus" deny "$(decision "$out")"
assert_contains "reason" 'got \"opus\"' "$out"
out=$(run_hook "$p" '{"model":"haiku","description":"QC review: diff"}')
assert_eq "haiku reviewer" deny "$(decision "$out")"
q=$(project badcfg '' x)
echo '{not json' >"$q/.codeo/config.json"
out=$(run_hook "$q" '{"model":"opus","description":"QC review: x"}' 2>/dev/null)
assert_eq "unusable config falls back to defaults" allow "$(decision "$out")"
out=$(run_hook "$q" '{"model":"sonnet"}' 2>/dev/null)
assert_eq "unusable config, sonnet" allow "$(decision "$out")"

case_desc=hook_honours_configured_models
p=$(project custom '{"subagent":"haiku","reviewer":"sonnet"}' x)
out=$(run_hook "$p" '{"model":"haiku"}')
assert_eq "configured subagent" allow "$(decision "$out")"
out=$(run_hook "$p" '{"model":"claude-haiku-5-5"}')
assert_eq "configured full id" allow "$(decision "$out")"
out=$(run_hook "$p" '{"model":"sonnet"}')
assert_eq "default no longer allowed" deny "$(decision "$out")"
out=$(run_hook "$p" '{"model":"sonnet","description":"QC review: x"}')
assert_eq "configured reviewer" allow "$(decision "$out")"
out=$(run_hook "$p" '{"model":"opus","description":"QC review: x"}')
assert_eq "default reviewer no longer allowed" deny "$(decision "$out")"
assert_contains "names configured model" 'must pass model \"haiku\"' "$out"

case_desc=subagent_model_says_so_when_the_config_cannot_be_read
q=$(project badcfg2 '' x)
echo '{not json' >"$q/.codeo/config.json"
out=$(run_hook "$q" '{"model":"sonnet"}' 2>/dev/null)
assert_eq "valid json, allow" allow "$(decision "$out")"
assert_eq "message" "codeo: subagent-model: not checking" "$(jq -r '.systemMessage | .[0:35]' <<<"$out")"
out=$(run_hook "$q" '{"model":"opus","description":"Explore"}' 2>/dev/null)
assert_eq "a deny carries it too" deny "$(decision "$out")"
assert_contains "deny message" "not checking" "$out"
p=$(project goodcfg '{"reviewer":"opus"}' x)
out=$(run_hook "$p" '{"model":"sonnet"}')
assert_eq "an unset key is normal and silent" "" "$out"
p=$(project nocfg '' x)
out=$(run_hook "$p" '{"model":"sonnet"}')
assert_eq "no config is silent" "" "$out"

case_desc=subagent_model_reports_missing_jq
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"
no_jq=$(path_without "$scratch_root/nojq" jq)
rc=0
out=$(printf '{"cwd":"%s","tool_input":{"model":"opus"}}\n' "$p" | PATH="$no_jq" bash "$hook") || rc=$?
assert_eq "missing jq exits 0" 0 "$rc"
assert_contains "missing jq systemMessage" "codeo: subagent-model: not checking — jq is not installed" "$out"

if [[ $failures -gt 0 ]]; then
    echo "$failures assertion(s) failed" >&2
    exit 1
fi
echo "all cases passed"
