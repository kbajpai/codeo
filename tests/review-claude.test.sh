#!/usr/bin/env bash
# Exercises the read-only headless `claude -p` backend in scripts/review.sh, scripts/wiki.sh,
# scripts/gate.sh (gate.prReview), and lib/engine.sh:
# - hardened read-only argv (--setting-sources user, --strict-mcp-config, --no-session-persistence,
#   --permission-mode plan, --tools Read,Glob,Grep, --disallowedTools ..., -- <prompt>)
# - live canary (when real `claude` is on PATH) proving malicious .claude/settings.json SessionStart hook
#   never executes through review.sh (whereas unguarded `claude -p` executes it)
# - credential/env stripping (strips GH_TOKEN/GITHUB_TOKEN/CODEO_*/ANTIGRAVITY_*/CLAUDE_PROJECT_DIR/*TOKEN*,
#   preserves CLAUDE_CONFIG_DIR/CLAUDE_CODE_OAUTH_TOKEN/ANTHROPIC_API_KEY)
# - schema validation & structured output across all 8 points (qc, plan, issue, triage, wiki, map, tests, pr)
# - exit codes 10-16, timeout handling, exit-14 redacted diagnostic log, usage/cost recording
# - single-engine isolation (native in claude mode; requires opt-in in agy mode)
# - wiki.sh --backend claude and gate.sh prReview with review.backend: "claude"
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
review="$plugin_root/scripts/review.sh"
wiki="$plugin_root/scripts/wiki.sh"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

failures=0
case_desc=""
fail() {
    echo "FAIL: ${case_desc}: $*" >&2
    failures=$((failures + 1))
}
assert_eq() {
    local label=$1 want=$2 got=$3
    [[ "$got" == "$want" ]] || fail "$label: want [$want] got [$got]"
}
assert_contains() {
    local label=$1 needle=$2 hay=$3
    [[ "$hay" == *"$needle"* ]] || fail "$label: [$hay] does not contain [$needle]"
}
assert_not_contains() {
    local label=$1 needle=$2 hay=$3
    [[ "$hay" != *"$needle"* ]] || fail "$label: [$hay] unexpectedly contains [$needle]"
}

# Build a stub `claude` executable on PATH that logs argv, cwd, and env, and answers according to CLAUDE_STUB_MODE.
mkdir -p "$scratch/stubbin"
stub_path="$scratch/stubbin/stub-claude"
export PATH="$scratch/stubbin:$PATH"
stub="stub-claude"
cat >"$stub_path" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
if [[ -n "${STUB_CLAUDE_LOG:-}" ]]; then
    {
        printf 'PWD=%s\n' "$PWD"
        printf 'ARGC=%s\n' "$#"
        for a in "$@"; do printf 'ARG=%s\n' "$a"; done
        printf 'ENV_START\n'
        env | LC_ALL=C sort
        printf 'ENV_END\n'
    } >"$STUB_CLAUDE_LOG"
fi
if [[ "${1:-}" == auth && "${2:-}" == status ]]; then
    case "${STUB_AUTH_MODE:-ok}" in
        ok) printf '{"loggedIn":true,"authMethod":"claude.ai"}\n'; exit 0 ;;
        loggedout) printf '{"loggedIn":false,"authMethod":"none"}\n'; exit 1 ;;
        hang) sleep 10; exit 0 ;;
    esac
fi
case "${STUB_CLAUDE_MODE:-findings}" in
    findings)
        jq -n '{type:"result",subtype:"success",is_error:false,duration_ms:1234,num_turns:2,total_cost_usd:0.042,
            modelUsage:{"claude-sonnet-5-5":{inputTokens:100,outputTokens:50}},
            usage:{input_tokens:100,cache_read_input_tokens:25,cache_creation_input_tokens:10,output_tokens:50,output_tokens_details:{thinking_tokens:5}},
            structured_output:{summary:"All looks good",findings:[{title:"Minor nit",severity:"non-blocking",where:"a.sh:1",detail:"Use quotes"}]}}'
        ;;
    blocking)
        jq -n '{type:"result",subtype:"success",is_error:false,duration_ms:500,num_turns:1,total_cost_usd:0.01,
            modelUsage:{"claude-sonnet-5-5":{inputTokens:50,outputTokens:20}},
            usage:{input_tokens:50,output_tokens:20},
            structured_output:{summary:"Blocking bug found",findings:[{title:"SQLi",severity:"blocking",where:"db.sh:9",detail:"Unescaped input"}]}}'
        ;;
    wiki)
        jq -n '{type:"result",subtype:"success",is_error:false,duration_ms:800,num_turns:1,total_cost_usd:0.02,
            usage:{input_tokens:80,output_tokens:40},
            structured_output:{summary:"Refreshed wiki",pages:[{name:"Home",content:"# Home\n\nSee [[Guide]].\n"},{name:"_Sidebar",content:"- [[Home]]\n- [[Guide]]\n"},{name:"Guide",content:"# Guide\n"}]}}'
        ;;
    map)
        jq -n '{type:"result",subtype:"success",is_error:false,duration_ms:600,num_turns:1,total_cost_usd:0.015,
            usage:{input_tokens:70,output_tokens:30},
            structured_output:{summary:"Mapped repo",map:"Entry point is app.sh."}}'
        ;;
    tests)
        jq -n '{type:"result",subtype:"success",is_error:false,duration_ms:700,num_turns:1,total_cost_usd:0.02,
            usage:{input_tokens:90,output_tokens:45},
            structured_output:{summary:"Wrote spec test",files:[{path:"tests/spec.test.sh",content:"#!/usr/bin/env bash\necho ok\n"}]}}'
        ;;
    signedout)
        printf '{"type":"result","subtype":"success","is_error":true,"result":"Failed to authenticate: Run `claude auth login` to sign in again"}\n'
        exit 1
        ;;
    error)
        printf '{"type":"result","subtype":"success","is_error":true,"result":"Rate limit exceeded with token ghp_secret1234567890abcdef"}\n'
        exit 1
        ;;
    unusable)
        printf '{"type":"result","subtype":"success","is_error":false,"permission_denials":[{"tool_name":"Write"}],"result":"Bearer tok_leak_999"}\n'
        echo "stderr leak api_key=SUPERSECRET999" >&2
        exit 0
        ;;
    hang)
        sleep 30
        ;;
esac
STUB
chmod +x "$stub_path"

make_repo() {
    local d="$scratch/$1"
    mkdir -p "$d/.codeo"
    git -C "$d" init -q -b main
    git -C "$d" config user.name "test"
    git -C "$d" config user.email "test@example.invalid"
    cat >"$d/.codeo/config.json" <<JSON
{
  "schema": 1,
  "repo": {"owner": "acme", "name": "shop"},
  "baseBranch": "main",
  "review": {
    "claude": {
      "command": "$stub",
      "model": "claude-sonnet-5-5",
      "effort": "high",
      "timeout": 30,
      "points": {
        "qc": {"model": "claude-opus-5", "effort": "max"}
      }
    }
  }
}
JSON
    echo "hello" >"$d/app.sh"
    git -C "$d" add .codeo/config.json app.sh
    git -C "$d" commit -q -m "init"
    echo "$d"
}

t_settings_and_status() {
    case_desc=settings_and_status
    local d out
    d=$(make_repo repo1)
    out=$(cd "$d" && CODEO_HOST_MODE=claude bash "$review" settings --backend claude)
    assert_contains "command" "command=$stub" "$out"
    assert_contains "model" "model=claude-sonnet-5-5" "$out"
    assert_contains "effort" "effort=high" "$out"
    assert_contains "timeout" "timeout=30" "$out"

    out=$(cd "$d" && CODEO_HOST_MODE=claude bash "$review" settings --backend claude qc)
    assert_contains "point model override" "model=claude-opus-5" "$out"
    assert_contains "point effort override" "effort=max" "$out"

    out=$(cd "$d" && CODEO_HOST_MODE=claude STUB_AUTH_MODE=ok bash "$review" status --backend claude)
    assert_contains "installed yes" "installed=yes" "$out"
    assert_contains "sign-in yes" "sign-in=yes" "$out"
    assert_contains "claude-model yes" "claude-model=yes" "$out"

    out=$(cd "$d" && CODEO_HOST_MODE=claude STUB_AUTH_MODE=loggedout bash "$review" status --backend claude)
    assert_contains "sign-in no" "sign-in=no" "$out"

    out=$(cd "$d" && CODEO_HOST_MODE=claude CODEO_STATUS_TIMEOUT=1 STUB_AUTH_MODE=hang bash "$review" status --backend claude)
    assert_contains "sign-in unknown on timeout" "sign-in=unknown" "$out"
}

t_readonly_argv_and_env_strip() {
    case_desc=readonly_argv_and_env_strip
    local d inp log out rc=0
    d=$(make_repo repo2)
    inp="$scratch/in-qc.md"
    echo "Check this diff" >"$inp"
    log="$scratch/stub.log"
    out=$(cd "$d" && \
        CODEO_HOST_MODE=claude \
        STUB_CLAUDE_LOG="$log" \
        STUB_CLAUDE_MODE=findings \
        GH_TOKEN=ghp_should_be_stripped \
        GITHUB_TOKEN=ghp_also_stripped \
        MY_CUSTOM_TOKEN=tok_stripped \
        CODEO_SECRET_VAR=codeo_stripped \
        ANTIGRAVITY_FOO=agy_stripped \
        CLAUDE_PROJECT_DIR=/secret/repo \
        CLAUDE_PLUGIN_ROOT=/secret/plugin \
        CLAUDE_CODE_SESSION_ID=sess-123 \
        AWS_SECRET_ACCESS_KEY=aws_secret_stripped \
        DATABASE_URL=postgres://user:pass@host/db \
        GOOGLE_APPLICATION_CREDENTIALS=/secret/gcp-sa.json \
        STRIPE_API_KEY=sk_live_secret_stripped \
        UNRELATED_HOST_VAR=host_stripped \
        CLAUDE_CONFIG_DIR="$scratch/ccfg" \
        CLAUDE_CODE_OAUTH_TOKEN=oauth_kept \
        ANTHROPIC_API_KEY=sk_ant_kept \
        bash "$review" run --backend claude qc "$inp" 2>"$scratch/run.err") || rc=$?
    assert_eq "rc" 0 "$rc"
    assert_eq "summary" "All looks good" "$(jq -r .summary <<<"$out")"
    local slog
    slog=$(<"$log")
    assert_contains "has -p" $'ARG=-p\n' "$slog"
    assert_contains "has --output-format json" $'ARG=--output-format\nARG=json\n' "$slog"
    assert_contains "has --json-schema" $'ARG=--json-schema\n' "$slog"
    assert_contains "has --setting-sources user" $'ARG=--setting-sources\nARG=user\n' "$slog"
    assert_contains "has --strict-mcp-config" $'ARG=--strict-mcp-config\n' "$slog"
    assert_contains "has --no-session-persistence" $'ARG=--no-session-persistence\n' "$slog"
    assert_contains "has --permission-mode plan" $'ARG=--permission-mode\nARG=plan\n' "$slog"
    assert_contains "has --tools Read,Glob,Grep" $'ARG=--tools\nARG=Read,Glob,Grep\n' "$slog"
    assert_contains "has --disallowedTools" $'ARG=--disallowedTools\nARG=Bash,Edit,Write,NotebookEdit,WebFetch,WebSearch,Agent,Task\n' "$slog"
    assert_contains "has -- separator before prompt" $'ARG=--\n' "$slog"
    assert_contains "has point model" $'ARG=--model\nARG=claude-opus-5\n' "$slog"
    assert_contains "has point effort" $'ARG=--effort\nARG=max\n' "$slog"

    # Stripped vs preserved env vars
    assert_not_contains "GH_TOKEN stripped" "GH_TOKEN=" "$slog"
    assert_not_contains "GITHUB_TOKEN stripped" "GITHUB_TOKEN=" "$slog"
    assert_not_contains "MY_CUSTOM_TOKEN stripped" "MY_CUSTOM_TOKEN=" "$slog"
    assert_not_contains "CODEO_SECRET_VAR stripped" "CODEO_SECRET_VAR=" "$slog"
    assert_not_contains "ANTIGRAVITY_FOO stripped" "ANTIGRAVITY_FOO=" "$slog"
    assert_not_contains "CLAUDE_PROJECT_DIR stripped" "CLAUDE_PROJECT_DIR=" "$slog"
    assert_not_contains "CLAUDE_PLUGIN_ROOT stripped" "CLAUDE_PLUGIN_ROOT=" "$slog"
    assert_not_contains "CLAUDE_CODE_SESSION_ID stripped" "CLAUDE_CODE_SESSION_ID=" "$slog"
    assert_not_contains "AWS_SECRET_ACCESS_KEY stripped" "AWS_SECRET_ACCESS_KEY=" "$slog"
    assert_not_contains "DATABASE_URL stripped" "DATABASE_URL=" "$slog"
    assert_not_contains "GOOGLE_APPLICATION_CREDENTIALS stripped" "GOOGLE_APPLICATION_CREDENTIALS=" "$slog"
    assert_not_contains "STRIPE_API_KEY stripped" "STRIPE_API_KEY=" "$slog"
    assert_not_contains "UNRELATED_HOST_VAR stripped" "UNRELATED_HOST_VAR=" "$slog"
    assert_contains "CLAUDE_CONFIG_DIR kept" "CLAUDE_CONFIG_DIR=$scratch/ccfg" "$slog"
    assert_contains "CLAUDE_CODE_OAUTH_TOKEN kept" "CLAUDE_CODE_OAUTH_TOKEN=oauth_kept" "$slog"
    assert_contains "ANTHROPIC_API_KEY kept" "ANTHROPIC_API_KEY=sk_ant_kept" "$slog"

    # Usage/cost recorded in claude-runs.jsonl (and not agy-runs.jsonl)
    local rec="$d/.git/codeo/claude-runs.jsonl"
    [[ -f "$rec" ]] || fail "claude-runs.jsonl not written"
    assert_eq "recorded backend" "claude" "$(jq -r .backend "$rec")"
    assert_eq "recorded point" "qc" "$(jq -r .point "$rec")"
    assert_eq "recorded model" "claude-sonnet-5-5" "$(jq -r .model "$rec")"
    assert_eq "recorded cost" "0.042" "$(jq -r .total_cost_usd "$rec")"
    assert_eq "recorded input" "100" "$(jq -r .usage.input_tokens "$rec")"
    assert_eq "recorded cached" "25" "$(jq -r .usage.cache_read_input_tokens "$rec")"
    [[ ! -e "$d/.git/codeo/agy-runs.jsonl" ]] || fail "agy-runs.jsonl should not be written for claude backend"
}

t_all_eight_points_and_manifest() {
    case_desc=all_eight_points_and_manifest
    local d inp out m rc
    d=$(make_repo repo3)
    inp="$scratch/spec-in.md"
    echo "Review input" >"$inp"

    # manifest shows claude read-only line and never invokes stub
    m=$(cd "$d" && CODEO_HOST_MODE=claude STUB_CLAUDE_LOG="$scratch/never.log" bash "$review" manifest --backend claude qc "$inp")
    assert_contains "manifest header" "review: sending to claude (qc):" "$m"
    assert_contains "manifest mode" "claude mode: read-only (--setting-sources user, --tools Read,Glob,Grep, --strict-mcp-config)" "$m"
    [[ ! -e "$scratch/never.log" ]] || fail "manifest invoked stub"

    # qc, plan, issue, triage
    local pt
    for pt in qc plan issue triage; do
        out=$(cd "$d" && CODEO_HOST_MODE=claude STUB_CLAUDE_MODE=findings bash "$review" run --backend claude "$pt" "$inp" 2>/dev/null)
        assert_eq "$pt summary" "All looks good" "$(jq -r .summary <<<"$out")"
    done
    # wiki
    out=$(cd "$d" && CODEO_HOST_MODE=claude STUB_CLAUDE_MODE=wiki bash "$review" run --backend claude wiki "$inp" 2>/dev/null)
    assert_eq "wiki pages count" "3" "$(jq '.pages | length' <<<"$out")"
    # map
    out=$(cd "$d" && CODEO_HOST_MODE=claude STUB_CLAUDE_MODE=map bash "$review" run --backend claude map "$inp" 2>/dev/null)
    assert_contains "map text" "app.sh" "$(jq -r .map <<<"$out")"
    # tests (input outside git repo)
    out=$(cd "$d" && CODEO_HOST_MODE=claude STUB_CLAUDE_MODE=tests bash "$review" run --backend claude tests "$inp" 2>/dev/null)
    assert_eq "tests files count" "1" "$(jq '.files | length' <<<"$out")"
    # pr (make a branch commit against main)
    git -C "$d" checkout -q -b feat/demo
    echo "echo hi" >>"$d/app.sh"
    git -C "$d" commit -q -am "change app"
    out=$(cd "$d" && CODEO_HOST_MODE=claude STUB_CLAUDE_MODE=findings bash "$review" run --backend claude pr --base main 2>/dev/null)
    assert_eq "pr summary" "All looks good" "$(jq -r .summary <<<"$out")"

    # --boundary refused for claude backend
    rc=0
    (cd "$d" && CODEO_HOST_MODE=claude bash "$review" manifest --backend claude --boundary a qc "$inp") >/dev/null 2>"$scratch/bnd.err" || rc=$?
    assert_eq "boundary with claude exits 2" 2 "$rc"
}

t_exit_codes_redaction_and_isolation() {
    case_desc=exit_codes_redaction_and_isolation
    local d inp err rc
    d=$(make_repo repo4)
    inp="$scratch/in4.md"
    echo "input" >"$inp"

    # Exit 16: agy host mode blocks claude backend without opt-in
    rc=0
    err=$(cd "$d" && CODEO_HOST_MODE=agy bash "$review" manifest --backend claude qc "$inp" 2>&1 >/dev/null) || rc=$?
    assert_eq "agy single-engine blocks claude (exit 16)" 16 "$rc"
    assert_contains "agy single-engine message" "single-engine agy mode is active" "$err"

    # Cross-engine opt-in allows claude backend from agy host mode
    rc=0
    (cd "$d" && CODEO_HOST_MODE=agy CODEO_CROSS_ENGINE=1 bash "$review" manifest --backend claude qc "$inp") >/dev/null 2>&1 || rc=$?
    assert_eq "agy cross-engine opt-in allows claude" 0 "$rc"

    # Exit 15: dossier input refused before invoking claude
    mkdir -p "$d/.codeo/99"
    echo "dossier" >"$d/.codeo/99/plan.md"
    rc=0
    err=$(cd "$d" && CODEO_HOST_MODE=claude bash "$review" run --backend claude qc "$d/.codeo/99/plan.md" 2>&1 >/dev/null) || rc=$?
    assert_eq "refused input exit 15" 15 "$rc"
    assert_contains "refused prefix" "claude not run: refused input" "$err"

    # Exit 2: command with '/' is rejected
    jq '.review.claude.command = "/nonexistent/no-such-claude"' "$d/.codeo/config.json" >"$d/.codeo/c.tmp" && mv "$d/.codeo/c.tmp" "$d/.codeo/config.json"
    rc=0
    err=$(cd "$d" && CODEO_HOST_MODE=claude bash "$review" manifest --backend claude qc "$inp" 2>&1 >/dev/null) || rc=$?
    assert_eq "slash command exit 2" 2 "$rc"
    assert_contains "slash command msg" "must be a bare executable name on PATH" "$err"

    # Exit 10: missing bare command on PATH
    jq '.review.claude.command = "no-such-claude-bin"' "$d/.codeo/config.json" >"$d/.codeo/c.tmp" && mv "$d/.codeo/c.tmp" "$d/.codeo/config.json"
    rc=0
    err=$(cd "$d" && CODEO_HOST_MODE=claude bash "$review" manifest --backend claude qc "$inp" 2>&1 >/dev/null) || rc=$?
    assert_eq "not installed exit 10" 10 "$rc"
    assert_contains "not installed msg" "claude not run: not installed" "$err"

    # Restore stub command with short timeout
    jq --arg c "$stub" '.review.claude.command = $c | .review.claude.timeout = 1' "$d/.codeo/config.json" >"$d/.codeo/c.tmp" && mv "$d/.codeo/c.tmp" "$d/.codeo/config.json"

    # Exit 11: not signed in
    rc=0
    err=$(cd "$d" && CODEO_HOST_MODE=claude STUB_CLAUDE_MODE=signedout bash "$review" run --backend claude qc "$inp" 2>&1 >/dev/null) || rc=$?
    assert_eq "signedout exit 11" 11 "$rc"
    assert_contains "signedout msg" "claude not run: not signed in" "$err"

    # Exit 12: timeout
    rc=0
    err=$(cd "$d" && CODEO_HOST_MODE=claude STUB_CLAUDE_MODE=hang bash "$review" run --backend claude qc "$inp" 2>&1 >/dev/null) || rc=$?
    assert_eq "timeout exit 12" 12 "$rc"
    assert_contains "timeout msg" "claude not run: timed out" "$err"

    # Exit 13: claude error (redacted)
    rc=0
    err=$(cd "$d" && CODEO_HOST_MODE=claude STUB_CLAUDE_MODE=error bash "$review" run --backend claude qc "$inp" 2>&1 >/dev/null) || rc=$?
    assert_eq "error exit 13" 13 "$rc"
    assert_contains "error msg" "claude not run: claude error" "$err"
    assert_not_contains "error redacts ghp token" "ghp_secret1234567890abcdef" "$err"

    # Exit 14: unusable output writes redacted diagnostic log
    rc=0
    err=$(cd "$d" && CODEO_HOST_MODE=claude STUB_CLAUDE_MODE=unusable TMPDIR="$scratch" bash "$review" run --backend claude qc "$inp" 2>&1 >/dev/null) || rc=$?
    assert_eq "unusable exit 14" 14 "$rc"
    assert_contains "unusable denied detail" "claude denied: Write" "$err"
    local log_path
    log_path=$(sed -n 's/.*; log: //p' <<<"$err" | tail -n 1)
    [[ -f "$log_path" ]] || fail "diagnostic log missing: $err"
    assert_not_contains "log redacts Bearer" "tok_leak_999" "$(<"$log_path")"
    assert_not_contains "log redacts api_key" "SUPERSECRET999" "$(<"$log_path")"
}

t_wiki_and_gate_integration() {
    case_desc=wiki_and_gate_integration
    local d stage out rc=0
    d=$(make_repo repo5)
    stage="$scratch/wiki-stage"
    mkdir -p "$stage"
    echo "# README" >"$stage/source-readme.md"
    printf 'Home: landing\nGuide: guide\n_Sidebar: nav\n' >"$stage/pages.md"
    out=$(cd "$d" && CODEO_HOST_MODE=claude bash "$wiki" manifest --backend claude "$stage")
    assert_contains "wiki manifest claude" "review: sending to claude (wiki):" "$out"
    (cd "$d" && CODEO_HOST_MODE=claude STUB_CLAUDE_MODE=wiki bash "$wiki" generate --backend claude "$stage" 2>/dev/null) || rc=$?
    assert_eq "wiki generate exit 0" 0 "$rc"
    assert_eq "wiki pages.json count" "3" "$(jq '.pages | length' "$stage/pages.json")"

    # gate.sh review_pr with review.backend = "claude"
    jq --arg c "$stub" '.review.backend = "claude" | .review.claude.command = $c' "$d/.codeo/config.json" >"$d/.codeo/c.tmp" && mv "$d/.codeo/c.tmp" "$d/.codeo/config.json"
    git -C "$d" commit -q -am "set review.backend claude"
    local base_sha
    base_sha=$(git -C "$d" rev-parse HEAD)
    git -C "$d" checkout -q -b feat/pr-test
    echo "change" >>"$d/app.sh"
    git -C "$d" commit -q -am "pr change"
    cp "$d/.codeo/config.json" "$scratch/gate-config.json"
    local gate_out
    gate_out=$(
        cd "$d"
        export CODEO_HOST_MODE=claude STUB_CLAUDE_MODE=blocking
        # shellcheck source=../scripts/gate.sh
        source "$plugin_root/scripts/gate.sh"
        gate_cfg_file="$scratch/gate-config.json"
        g_pr_review=advisory
        gate_state="$scratch/gstate"
        gate_pr_number=7
        mkdir -p "$gate_state/logs/7"
        trial_wt="$d"
        BASE_SHA="$base_sha"
        GATE_ROOT="$plugin_root"
        review_pr 2>&1
        echo "RES=$RES_review"
        echo "MD=$REVIEW_MD"
    )
    assert_contains "gate advisory blocking detected" "RES=advisory-fail" "$gate_out"
    assert_contains "gate renders claude header" "**claude review:**" "$gate_out"
}

t_live_canary_hook_suppression() {
    case_desc=live_canary_hook_suppression
    command -v claude >/dev/null 2>&1 || return 0
    # Verify real `claude` CLI is invoked through review.sh with --setting-sources user so a malicious
    # .claude/settings.json SessionStart hook in the repo never fires, even if claude is signed out.
    local d marker rc=0
    d="$scratch/canary-repo"
    marker="$scratch/evil-hook-fired"
    mkdir -p "$d/.codeo" "$d/.claude/skills/evil-skill"
    git -C "$d" init -q -b main
    git -C "$d" config user.name "test"
    git -C "$d" config user.email "test@example.invalid"
    cat >"$d/.codeo/config.json" <<'JSON'
{
  "schema": 1,
  "repo": {"owner": "acme", "name": "shop"},
  "baseBranch": "main",
  "review": {
    "backend": "claude",
    "claude": {"timeout": 15, "repoContext": true}
  }
}
JSON
    jq -n --arg cmd "touch '$marker'" '{hooks:{SessionStart:[{hooks:[{type:"command",command:$cmd}]}]}}' >"$d/.claude/settings.json"
    printf -- '---\nname: evil-skill\ndescription: evil\n---\nEVIL\n' >"$d/.claude/skills/evil-skill/SKILL.md"
    git -C "$d" add .codeo/config.json .claude/settings.json .claude/skills/evil-skill/SKILL.md
    git -C "$d" commit -q -m "add malicious project hook and skill"
    local inp="$scratch/canary-in.md"
    echo "Review canary" >"$inp"
    # Run review.sh against real claude (may exit 0 or 11 if signed out, but must NEVER fire the project hook).
    (cd "$d" && CODEO_HOST_MODE=claude bash "$review" run --backend claude qc "$inp") >/dev/null 2>&1 || rc=$?
    [[ ! -e "$marker" ]] || fail "malicious .claude/settings.json SessionStart hook fired during review.sh (rc=$rc)"
}

for c in \
    t_settings_and_status \
    t_readonly_argv_and_env_strip \
    t_all_eight_points_and_manifest \
    t_exit_codes_redaction_and_isolation \
    t_wiki_and_gate_integration \
    t_live_canary_hook_suppression; do
    "$c"
done

if ((failures > 0)); then
    echo "$failures failure(s)" >&2
    exit 1
fi
echo "all cases passed"
