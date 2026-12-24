#!/usr/bin/env bash
# Resolves and inspects Antigravity (agy) session transcripts (transcript_full.jsonl and subagent
# transcripts) for scripts/usage.sh, scripts/clock.sh, and hooks/live-signal.sh.
# Sourced library: sets no shell options and has no top-level effects. Needs jq (and git for
# hook-recorded paths).

# codeo_agy_transcripts_file [dir]: prints <git common dir>/codeo/agy-transcripts.tsv.
codeo_agy_transcripts_file() {
    local top common
    top=$(cd "${1:-.}" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null) || return 1
    [[ -n $top ]] || return 1
    common=$(cd "$top" && cd "$(git rev-parse --git-common-dir)" && pwd -P) || return 1
    printf '%s/codeo/agy-transcripts.tsv\n' "$common"
}

# codeo_agy_transcript_record <hook-json> [dir]: best-effort records conversationId, rootConversationId,
# and transcriptPath from an agy hook payload into <git common dir>/codeo/agy-transcripts.tsv.
codeo_agy_transcript_record() {
    local payload=${1-} dir=${2:-.} cid root_cid tpath rec
    [[ -n $payload ]] || return 0
    IFS=$'\t' read -r cid root_cid tpath < <(
        jq -r '[(.conversationId // ""), (.rootConversationId // ""), (.transcriptPath // "")] | @tsv' \
            <<<"$payload" 2>/dev/null
    ) || return 0
    [[ -n $tpath ]] || return 0
    rec=$(codeo_agy_transcripts_file "$dir") || return 0
    mkdir -p "${rec%/*}" 2>/dev/null || return 0
    if [[ -f $rec ]] && grep -Fqx -- "$(printf '%s\t%s\t%s' "$cid" "$root_cid" "$tpath")" "$rec" 2>/dev/null; then
        return 0
    fi
    printf '%s\t%s\t%s\n' "$cid" "$root_cid" "$tpath" >>"$rec" 2>/dev/null || true
}

# codeo_agy_mode_active: returns 0 when usage.sh / clock.sh should parse agy transcripts instead of
# Claude Code transcripts. Explicit CODEO_HOST_MODE always wins; when unset, an active
# CLAUDE_CODE_SESSION_ID stays in claude mode even if ANTIGRAVITY_* is inherited in the shell.
codeo_agy_mode_active() {
    local explicit=${CODEO_HOST_MODE:-}
    if [[ -n $explicit ]]; then
        [[ $explicit == agy ]]
        return $?
    fi
    if [[ -n ${CLAUDE_CODE_SESSION_ID:-} ]]; then
        return 1
    fi
    local mode
    mode=$(codeo_host_mode 2>/dev/null) || return 1
    [[ $mode == agy ]]
}

# codeo_agy_transcript_resolve: prints the active agy session's transcript path (transcript_full.jsonl
# preferred, transcript.jsonl fallback) without reading ~/.claude/. Returns 1 when none is found.
codeo_agy_transcript_resolve() {
    local p cid rec line l_cid l_root l_path found="" base
    if [[ -n ${ANTIGRAVITY_TRANSCRIPT_PATH:-} && -r ${ANTIGRAVITY_TRANSCRIPT_PATH} ]]; then
        printf '%s\n' "$ANTIGRAVITY_TRANSCRIPT_PATH"
        return 0
    fi

    cid=${ANTIGRAVITY_CONVERSATION_ID:-${ANTIGRAVITY_ROOT_CONVERSATION_ID:-}}

    if rec=$(codeo_agy_transcripts_file 2>/dev/null) && [[ -r $rec ]]; then
        while IFS=$'\t' read -r l_cid l_root l_path; do
            [[ -n $l_path && -r $l_path ]] || continue
            if [[ -n $cid ]]; then
                [[ $l_cid == "$cid" ]] && found=$l_path
            else
                if [[ -z $l_root || $l_cid == "$l_root" ]]; then
                    found=$l_path
                fi
            fi
        done <"$rec"
        if [[ -n $found ]]; then
            printf '%s\n' "$found"
            return 0
        fi
    fi

    if [[ -n $cid ]]; then
        for base in "${ANTIGRAVITY_APP_DATA_DIR:-}" \
            "${HOME:-}/.gemini/antigravity-cli" \
            "${HOME:-}/.gemini/antigravity"; do
            [[ -n $base ]] || continue
            for p in "$base/brain/$cid/.system_generated/logs/transcript_full.jsonl" \
                "$base/brain/$cid/.system_generated/logs/transcript.jsonl"; do
                if [[ -r $p ]]; then
                    printf '%s\n' "$p"
                    return 0
                fi
            done
        done
    fi
    return 1
}

# codeo_agy_subagent_paths <main-transcript> [<cid>]: prints one readable subagent transcript path per
# line (deduplicated, excluding <main-transcript>).
codeo_agy_subagent_paths() {
    local main=${1-} cid=${2:-} seen=$'\n' p rec l_cid l_root l_path dir brain_root sub_id
    [[ -n $main && -r $main ]] || return 0
    seen+="$main"$'\n'
    dir=$(dirname "$main")

    emit_if_new() {
        local cand=$1
        [[ -n $cand && -r $cand ]] || return 0
        if [[ $seen != *$'\n'"$cand"$'\n'* ]]; then
            seen+="$cand"$'\n'
            printf '%s\n' "$cand"
        fi
    }

    # 1. Hook-recorded subagent transcripts under this root conversation.
    if [[ -n $cid ]] && rec=$(codeo_agy_transcripts_file 2>/dev/null) && [[ -r $rec ]]; then
        while IFS=$'\t' read -r l_cid l_root l_path; do
            [[ -n $l_path ]] || continue
            if [[ $l_root == "$cid" && $l_cid != "$cid" ]]; then
                emit_if_new "$l_path"
            fi
        done <"$rec"
    fi

    # 2. Sibling subagents/*.jsonl directory next to the main transcript.
    if [[ -d $dir/subagents ]]; then
        for p in "$dir"/subagents/*.jsonl; do
            [[ -e $p ]] || continue
            emit_if_new "$p"
        done
    fi

    # 3. Subagent conversation IDs referenced in the parent transcript under the same brain/ root.
    if [[ $main == */brain/*/.system_generated/logs/* ]]; then
        brain_root=${main%%/brain/*}/brain
        while IFS= read -r sub_id; do
            [[ -n $sub_id && $sub_id != "$cid" ]] || continue
            for p in "$brain_root/$sub_id/.system_generated/logs/transcript_full.jsonl" \
                "$brain_root/$sub_id/.system_generated/logs/transcript.jsonl"; do
                if [[ -r $p ]]; then
                    emit_if_new "$p"
                    break
                fi
            done
        done < <(jq -nR '
            [inputs | try fromjson catch empty | select(type == "object")] |
            [ .[] | (
                (.subagent_conversation_id // .subagentConversationId // empty),
                ((.tool_calls // [])[]? | (.conversationId // .conversation_id // .result.conversationId // .args.conversationId // empty)),
                ((.content // "") | tostring | scan("\"conversationId\"\\s*:\\s*\"([A-Za-z0-9_-]+)\"") | .[0])
              ) ] | unique[]' <"$main" 2>/dev/null || true)
    fi
}

# codeo_agy_skill_since <transcript> <skill>: prints the latest ISO-8601 timestamp invoking
# /codeo:<skill> (or reading skills/<skill>/SKILL.md) in an agy JSONL transcript.
codeo_agy_skill_since() {
    local transcript=$1 skill=$2
    jq -nR --arg cmd "/codeo:$skill" \
        --arg xml "<command-name>/codeo:$skill</command-name>" \
        --arg slash "/$skill" \
        --arg skill_phrase "use the \"$skill\" skill" \
        --arg skill_path "/skills/$skill/SKILL.md" '
        [inputs | try fromjson catch empty | select(type == "object")] |
        [ .[] |
          select(
            (((.type // "") == "USER_INPUT" or (.source // "") == "USER_EXPLICIT") and (
                ((.content // "") | tostring) as $c |
                ($c | contains($xml)) or
                ($c | contains($cmd)) or
                ($c | contains($skill_phrase)) or
                ($c | contains($skill_path)) or
                ($c | test("(^|\\s)" + $slash + "(\\s|$)"))
            )) or
            (any((.tool_calls // [])[]?;
                ((.name // "") == "read_file" or (.name // "") == "Read") and
                (((.args // .input // {}) | (.Path // .path // .file_path // "") | tostring) | endswith($skill_path))
            ))
          ) | (.created_at // .timestamp // .ts // empty)
        ] | max // empty' <"$transcript" 2>/dev/null
}

# codeo_agy_jsonl_to_array <file...>: parses one or more JSONL files into a single JSON array of
# objects, silently skipping blank or malformed lines so a truncated line never aborts a workflow.
codeo_agy_jsonl_to_array() {
    if (($# == 0)); then
        printf '[]\n'
        return 0
    fi
    cat "$@" 2>/dev/null | jq -nR '[inputs | try fromjson catch empty | select(type == "object")]'
}
