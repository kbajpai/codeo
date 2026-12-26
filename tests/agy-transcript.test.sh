#!/usr/bin/env bash
# Exercises Antigravity (agy) transcript parsing in scripts/usage.sh, scripts/clock.sh,
# lib/agy-transcript.sh, lib/clock-agy.jq, and hooks/live-signal.sh (#567).
#
#   agy-transcript.test.sh
#       Exits non-zero and names failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
usage="$plugin_root/scripts/usage.sh"
clock="$plugin_root/scripts/clock.sh"
hook="$plugin_root/hooks/live-signal.sh"

scratch_root=$(mktemp -d)
trap 'rm -rf "$scratch_root"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

ver=$(jq -r .version "$plugin_root/.claude-plugin/plugin.json")
stamp="codeo $ver · "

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

mkrepo() {
    mkdir -p "$1"
    git -C "$1" init -q
    git -C "$1" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
}

# Build a fixture agy brain directory under ~/.gemini/antigravity-cli/brain/<cid>/.
make_fixture_brain() {
    local home=$1 cid=$2 sub_cid=$3
    local pdir="$home/.gemini/antigravity-cli/brain/$cid/.system_generated/logs"
    local sdir="$home/.gemini/antigravity-cli/brain/$sub_cid/.system_generated/logs"
    mkdir -p "$pdir" "$sdir"

    # Parent transcript:
    # - Earlier turn before /codeo:qc (100k tokens — must be excluded)
    # - /codeo:qc invocation at 01:00:00Z
    # - Model response 1 (01:00:10Z) with tokens + run_command (tools, 15s)
    # - GENERIC tool result at 01:00:25Z
    # - Model response 2 (01:00:30Z) OMITTING token fields (Spike #362 A15) + run_command git fetch (network, 10s)
    # - GENERIC tool result at 01:00:40Z
    # - Model response 3 (01:00:45Z) with tokens + invoke_subagent referencing sub_cid (model, 20s)
    # - GENERIC subagent result at 01:01:05Z (carrying subagent conversationId)
    # - Model response 4 (01:01:10Z) with tokens, no tool_calls (waits for engineer, 30s)
    # - USER_INPUT at 01:01:40Z (engineer replied)
    # - Model response 5 (01:01:50Z) with tokens, no tool_calls (then idle 120s until 01:03:50Z)
    cat <<EOF >"$pdir/transcript_full.jsonl"
{"step_index":0,"type":"USER_INPUT","source":"USER_EXPLICIT","status":"DONE","created_at":"2026-01-01T00:00:00Z","content":"earlier question"}
{"step_index":1,"type":"PLANNER_RESPONSE","source":"MODEL","status":"DONE","created_at":"2026-01-01T00:00:05Z","model":"gemini-4-neon-high","input_tokens":100000,"cache_read_tokens":50000,"output_tokens":1000,"tool_calls":[]}
{"step_index":2,"type":"USER_INPUT","source":"USER_EXPLICIT","status":"DONE","created_at":"2026-01-01T01:00:00Z","content":"/codeo:qc"}
{"step_index":3,"type":"PLANNER_RESPONSE","source":"MODEL","status":"DONE","created_at":"2026-01-01T01:00:10Z","model":"gemini-4-neon-high","input_tokens":2000,"cache_read_tokens":4000,"output_tokens":300,"tool_calls":[{"name":"run_command","args":{"CommandLine":"bash tests/run.sh"}}]}
{"step_index":4,"type":"GENERIC","source":"MODEL","status":"DONE","created_at":"2026-01-01T01:00:25Z","content":"ok"}
{"step_index":5,"type":"PLANNER_RESPONSE","source":"MODEL","status":"DONE","created_at":"2026-01-01T01:00:30Z","model":"gemini-4-neon-high","tool_calls":[{"name":"run_command","args":{"CommandLine":"git fetch origin"}}]}
{"step_index":6,"type":"GENERIC","source":"MODEL","status":"DONE","created_at":"2026-01-01T01:00:40Z","content":"fetched"}
{"step_index":7,"type":"PLANNER_RESPONSE","source":"MODEL","status":"DONE","created_at":"2026-01-01T01:00:45Z","model":"gemini-4-neon-high","input_tokens":1000,"cache_read_tokens":2000,"output_tokens":200,"tool_calls":[{"name":"invoke_subagent","args":{"TypeName":"research","Role":"Reviewer"}}]}
{"step_index":8,"type":"GENERIC","source":"MODEL","status":"DONE","created_at":"2026-01-01T01:01:05Z","content":"{\"conversationId\":\"$sub_cid\",\"status\":\"done\"}"}
{"step_index":9,"type":"PLANNER_RESPONSE","source":"MODEL","status":"DONE","created_at":"2026-01-01T01:01:10Z","model":"gemini-4-neon-high","input_tokens":1000,"cache_read_tokens":1000,"output_tokens":100,"tool_calls":[]}
{"step_index":10,"type":"USER_INPUT","source":"USER_EXPLICIT","status":"DONE","created_at":"2026-01-01T01:01:40Z","content":"looks good"}
{"step_index":11,"type":"PLANNER_RESPONSE","source":"MODEL","status":"DONE","created_at":"2026-01-01T01:01:50Z","model":"gemini-4-neon-high","input_tokens":1000,"cache_read_tokens":1000,"output_tokens":400,"tool_calls":[]}
EOF

    # Subagent transcript using a different schema (nested .usage + modelName + timestamp, plus one
    # response line without tokens and one corrupt trailing line that must be skipped cleanly).
    cat <<'EOF' >"$sdir/transcript_full.jsonl"
{"id":"sub-1","timestamp":"2026-01-01T01:00:50Z","modelName":"models/gemini-4-pro","usage":{"inputTokens":3000,"cacheReadInputTokens":1000,"outputTokens":500}}
{"id":"sub-2","timestamp":"2026-01-01T01:00:55Z","modelName":"models/gemini-4-pro","content":"no tokens on this line"}
{"id":"sub-3","timestamp":"2026-01-01T01:01:00Z","modelName":"models/gemini-4-pro","usage":{"input_tokens":2000,"cache_read_tokens":1000,"output_tokens":500}}
{truncated-json-line
EOF
}

# --- Case 1: usage.sh in agy mode reads parent + subagent transcripts without ~/.claude/ ---
case_desc=usage_parses_parent_and_subagent_agy_transcripts
h1="$scratch_root/h1"
r1="$scratch_root/r1"
mkrepo "$r1"
make_fixture_brain "$h1" conv-parent-1 conv-sub-1
out=$(cd "$r1" && env -u CLAUDE_CODE_SESSION_ID HOME="$h1" CLAUDE_CONFIG_DIR="$h1/no-claude" \
    CODEO_HOST_MODE=agy ANTIGRAVITY_CONVERSATION_ID=conv-parent-1 bash "$usage" qc)
assert_eq "starts with version stamp" "$stamp" "${out:0:${#stamp}}"
# Parent in window: 5k in + 8k cached / 1k out; Subagent: 5k in + 2k cached / 1k out
assert_contains "parent model tokens" "gemini-4-neon-high 5k in + 8k cached / 1k out" "$out"
assert_contains "subagent model tokens" "gemini-4-pro 5k in + 2k cached / 1k out" "$out"
if [[ $out == *"100k"* ]]; then
    echo "FAIL: $case_desc — tokens before /codeo:qc were counted: $out"
    failures=$((failures + 1))
fi

# --- Case 2: clock.sh snap, log, and table in agy mode ---
case_desc=clock_snap_log_table_in_agy_mode
snap=$(cd "$r1" && env -u CLAUDE_CODE_SESSION_ID HOME="$h1" CLAUDE_CONFIG_DIR="$h1/no-claude" \
    CODEO_HOST_MODE=agy ANTIGRAVITY_CONVERSATION_ID=conv-parent-1 \
    CODEO_CLOCK_NOW=2026-01-01T01:03:50Z bash "$clock" snap qc)
assert_eq "skill" "qc" "$(jq -r .skill <<<"$snap")"
assert_eq "wall 230s" "230" "$(jq -r .wall <<<"$snap")"
assert_eq "tools 15s" "15" "$(jq -r .buckets.tools <<<"$snap")"
assert_eq "network 10s" "10" "$(jq -r .buckets.network <<<"$snap")"
assert_eq "engineer 30s" "30" "$(jq -r .buckets.engineer <<<"$snap")"
assert_eq "idle 120s" "120" "$(jq -r .buckets.idle <<<"$snap")"
assert_eq "model 55s" "55" "$(jq -r .buckets.model <<<"$snap")"
assert_eq "main token total 14000" "14000" "$(jq -r '[.tokens[] | select(.scope == "main") | .total] | add' <<<"$snap")"
assert_eq "subagent token total 8000" "8000" "$(jq -r '[.tokens[] | select(.scope == "subagents") | .total] | add' <<<"$snap")"
assert_eq "all token total 22000" "22000" "$(jq -r '[.tokens[] | select(.scope == "all") | .total] | add' <<<"$snap")"

log_line=$(cd "$r1" && bash "$clock" log - <<<"$snap")
assert_contains "log has model" "model 0m55s" "$log_line"
assert_contains "log has tools" "tools 0m15s" "$log_line"
assert_contains "log has network" "network 0m10s" "$log_line"
assert_contains "log has engineer" "engineer 0m30s" "$log_line"
assert_contains "log has idle" "idle 2m00s" "$log_line"
assert_contains "log has wall" "wall 3m50s" "$log_line"

tbl=$(cd "$r1" && bash "$clock" table - --force <<<"$snap")
assert_contains "table heading" "/codeo:qc" "$tbl"
assert_contains "table tokens" "22k" "$tbl"

# --- Case 3: hook-recorded transcriptPath resolves both parent and subagent ---
case_desc=hook_recorded_transcript_path_resolves
h3="$scratch_root/h3"
r3="$scratch_root/r3"
mkrepo "$r3"
mkdir -p "$h3/custom-logs"
cp "$h1/.gemini/antigravity-cli/brain/conv-parent-1/.system_generated/logs/transcript_full.jsonl" "$h3/custom-logs/parent.jsonl"
cp "$h1/.gemini/antigravity-cli/brain/conv-sub-1/.system_generated/logs/transcript_full.jsonl" "$h3/custom-logs/sub.jsonl"
jq -nc --arg cwd "$r3" --arg tp "$h3/custom-logs/parent.jsonl" \
    '{hookEventName:"PreInvocation",cwd:$cwd,conversationId:"hook-p",rootConversationId:"hook-p",transcriptPath:$tp}' \
    | bash "$hook" beat
jq -nc --arg cwd "$r3" --arg tp "$h3/custom-logs/sub.jsonl" \
    '{hookEventName:"PreInvocation",cwd:$cwd,conversationId:"hook-s",rootConversationId:"hook-p",transcriptPath:$tp}' \
    | bash "$hook" beat
out3=$(cd "$r3" && env -u CLAUDE_CODE_SESSION_ID HOME="$h3" CODEO_HOST_MODE=agy \
    ANTIGRAVITY_CONVERSATION_ID=hook-p bash "$usage" qc)
assert_contains "hook parent tokens" "gemini-4-neon-high 5k in + 8k cached / 1k out" "$out3"
assert_contains "hook subagent tokens" "gemini-4-pro 5k in + 2k cached / 1k out" "$out3"

# --- Case 4: missing or completely malformed agy transcript degrades cleanly ---
case_desc=missing_or_malformed_agy_transcript_degrades_cleanly
h4="$scratch_root/h4"
mkdir -p "$h4"
rc=0
err=$(cd "$r1" && env -u CLAUDE_CODE_SESSION_ID -u ANTIGRAVITY_CONVERSATION_ID -u ANTIGRAVITY_ROOT_CONVERSATION_ID \
    -u ANTIGRAVITY_TRANSCRIPT_PATH -u ANTIGRAVITY_APP_DATA_DIR HOME="$h4" CODEO_HOST_MODE=agy \
    bash "$usage" qc --since 2026-01-01T01:00:00Z 2>&1 >/dev/null) || rc=$?
assert_eq "missing transcript exits 1" 1 "$rc"
assert_contains "missing transcript message" "no agy transcript found" "$err"

bad_file="$h4/corrupt.jsonl"
printf 'not json at all\n{broken\n' >"$bad_file"
out_bad=$(cd "$r1" && env -u CLAUDE_CODE_SESSION_ID HOME="$h4" CODEO_HOST_MODE=agy \
    ANTIGRAVITY_TRANSCRIPT_PATH="$bad_file" bash "$usage" qc --since 2026-01-01T01:00:00Z)
assert_eq "malformed transcript yields nothing recorded" "${stamp}nothing recorded since 2026-01-01T01:00:00Z" "$out_bad"

snap_bad=$(cd "$r1" && env -u CLAUDE_CODE_SESSION_ID HOME="$h4" CODEO_HOST_MODE=agy \
    ANTIGRAVITY_TRANSCRIPT_PATH="$bad_file" CODEO_CLOCK_NOW=2026-01-01T01:00:30Z \
    bash "$clock" snap qc --since 2026-01-01T01:00:00Z)
assert_eq "malformed clock snap wall 30s" "30" "$(jq -r .wall <<<"$snap_bad")"
assert_eq "malformed clock snap model null (unmeasured)" "null" "$(jq -r .buckets.model <<<"$snap_bad")"

# --- Case 5: claude mode regression even when ANTIGRAVITY_AGENT is inherited ---
case_desc=claude_mode_preserved_when_session_id_set
h5="$scratch_root/h5"
mkdir -p "$h5/claude/projects/p"
{
    jq -nc '{type:"user",timestamp:"2026-01-01T01:00:00Z",message:{content:"<command-name>/codeo:qc</command-name>"}}'
    jq -nc '{type:"assistant",timestamp:"2026-01-01T01:00:10Z",message:{id:"m1",model:"claude-sonnet-5-5",usage:{input_tokens:4000,output_tokens:200}}}'
} >"$h5/claude/projects/p/claude-sess.jsonl"
out5=$(env -u CODEO_HOST_MODE ANTIGRAVITY_AGENT=1 CLAUDE_CODE_SESSION_ID=claude-sess \
    CLAUDE_CONFIG_DIR="$h5/claude" HOME="$h5" bash "$usage" qc)
assert_contains "claude transcript used" "sonnet-5-5 4k in + 0 cached / 200 out" "$out5"

if ((failures > 0)); then
    echo "$failures assertion(s) failed" >&2
    exit 1
fi
echo "all cases passed"
