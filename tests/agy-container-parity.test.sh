#!/usr/bin/env bash
# Regression tests for #749: Antigravity (agy) container parity:
#   - Turbo / auto-accept defaults and terminal title command seeded in ~/.gemini/antigravity-cli/settings.json
#   - Safe trustedWorkspaces merge in agy mode without clobbering user settings or invalid JSON
#   - Interactive agy --remote-control shell wrapper in agy-mode containers
#   - agy session-title.sh ConversationService titling, manual-rename preservation, shared ledger,
#     silent failure when unavailable, and hooks.json + hooks/session-title.sh wiring
#
#   bash tests/agy-container-parity.test.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=portable-helpers.sh
source "$repo/tests/portable-helpers.sh"
# shellcheck source=fixtures/system-mirror.sh
source "$repo/tests/fixtures/system-mirror.sh"

scratch=$(mktemp -d "${TMPDIR:-/tmp}/codeo-agy-parity.XXXXXX")
trap 'rm -rf "$scratch"' EXIT

bash_abs=$(command -v bash)
pty_run="$scratch/pty_run"
make_pty_run "$pty_run" "$bash_abs"
mirror="$scratch/sys"
system_mirror "$mirror"

failures=0
current=""

fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

# setup_clone <name>: build a minimal container clone with real devcontainer-start.sh, window-title.sh,
# container-name.sh, session-title.sh, host-mode.sh, and stubbed plugins.sh/image-check.sh/codeo-root.sh/gh/agy.
setup_clone() {
    local name=$1
    local base="$scratch/$name"
    c_home="$base/home"
    c_clone="$base/myproj-home"
    c_bin="$base/bin"
    mkdir -p "$c_home" "$c_clone/.devcontainer/scripts" "$c_clone/.codeo" "$c_bin"

    git -C "$c_clone" -c init.defaultBranch=main init -q
    git -C "$c_clone" config user.name "Test"
    git -C "$c_clone" config user.email "test@example.com"
    printf '{"schema":1,"codename":"myproj","repo":{"owner":"o","name":"r"},"baseBranch":"main"}\n' >"$c_clone/.codeo/config.json"
    git -C "$c_clone" add .codeo/config.json
    git -C "$c_clone" commit -q -m init

    cp "$repo/.devcontainer/scripts/devcontainer-start.sh" "$c_clone/.devcontainer/scripts/"
    cp "$repo/.devcontainer/scripts/window-title.sh" "$c_clone/.devcontainer/scripts/"
    cp "$repo/.devcontainer/scripts/container-name.sh" "$c_clone/.devcontainer/scripts/"
    cp "$repo/.devcontainer/scripts/session-title.sh" "$c_clone/.devcontainer/scripts/"
    cp "$repo/.devcontainer/scripts/host-mode.sh" "$c_clone/.devcontainer/scripts/"
    printf '#!/usr/bin/env bash\nexit 0\n' >"$c_clone/.devcontainer/scripts/plugins.sh"
    printf '#!/usr/bin/env bash\nexit 0\n' >"$c_clone/.devcontainer/scripts/image-check.sh"
    printf '#!/usr/bin/env bash\nexit 1\n' >"$c_clone/.devcontainer/scripts/codeo-root.sh"
    chmod +x "$c_clone/.devcontainer/scripts/"*.sh

    cat >"$c_bin/gh" <<'SH'
#!/usr/bin/env bash
case "${1:-} ${2:-}" in
    "auth status") echo "Logged in; Token scopes: 'repo', 'project'"; exit 0 ;;
    "auth setup-git") exit 0 ;;
esac
exit 0
SH
    chmod +x "$c_bin/gh"
}

run_start() {
    local mode=${1:-agy}
    ds_out=""
    ds_rc=0
    ds_out=$(
        cd "$c_clone" && env -i \
            HOME="$c_home" \
            PATH="$c_bin:$mirror" \
            CODEO_HOST_MODE="$mode" \
            CODEO_CMD_MODE=1 \
            CODEO_GITCONFIG_WAIT=0 \
            GIT_CONFIG_GLOBAL="$c_home/.gitconfig-vol" \
            GIT_CONFIG_NOSYSTEM=1 \
            GIT_AUTHOR_NAME="Test" \
            GIT_AUTHOR_EMAIL="test@example.com" \
            bash "$c_clone/.devcontainer/scripts/devcontainer-start.sh" 2>&1
    ) || ds_rc=$?
}

t_fresh_agy_start_seeds_turbo_title_trust_and_wrapper() {
    setup_clone fresh
    run_start agy
    ((ds_rc == 0)) || { fail "devcontainer-start exited $ds_rc: $ds_out"; return 0; }

    local sf="$c_home/.gemini/antigravity-cli/settings.json"
    [[ -f "$sf" ]] || { fail "settings.json not created at $sf"; return 0; }

    jq -e '
        .agentMode == "accept-edits"
        and .toolPermission == "always-proceed"
        and .artifactReviewPolicy == "always-proceed"
        and .title.type == "command"
        and .title.command == "bash .devcontainer/scripts/window-title.sh --print"
        and (.permissions.deny | index("read_file(/home/dev/.config/gh)")) != null
        and (.permissions.deny | index("read_file(/home/dev/.config/gh/**)")) != null
        and (.permissions.deny | index("read_file(/home/dev/.gemini/antigravity-cli/antigravity-oauth-token*)")) != null
        and (.permissions.deny | index("command(rm -rf)")) != null
        and (.permissions.ask | index("command(sudo)")) != null
        and (.permissions.ask | index("command(git push)")) == null
        and (.permissions.ask | index("command(gh)")) == null
    ' "$sf" >/dev/null || fail "seeded settings.json fields wrong: $(cat "$sf")"

    local resolved_clone
    resolved_clone=$(cd "$c_clone" && pwd -P)
    jq -e --arg p "$resolved_clone" '(.trustedWorkspaces | type == "array") and ((.trustedWorkspaces | index($p)) != null)' "$sf" >/dev/null \
        || fail "trustedWorkspaces missing $resolved_clone: $(cat "$sf")"

    [[ -f "$c_home/.config/codeo/agy-rc.sh" ]] || fail "agy-rc.sh not installed"
    grep -qF '# codeo: agy-remote-control' "$c_home/.bashrc" || fail ".bashrc does not source agy-rc.sh"

    # Re-running is idempotent: no duplicate trustedWorkspaces or .bashrc marker lines.
    run_start agy
    ((ds_rc == 0)) || fail "second run exited $ds_rc: $ds_out"
    local tw_count rc_count
    tw_count=$(jq -r --arg p "$resolved_clone" '[.trustedWorkspaces[] | select(. == $p)] | length' "$sf")
    [[ "$tw_count" == 1 ]] || fail "trustedWorkspaces duplicated ($tw_count): $(cat "$sf")"
    rc_count=$(grep -cF '# codeo: agy-remote-control' "$c_home/.bashrc" || true)
    [[ "$rc_count" == 1 ]] || fail ".bashrc marker duplicated ($rc_count)"
}

t_existing_user_settings_preserved_and_invalid_json_untouched() {
    setup_clone preserve
    local sf="$c_home/.gemini/antigravity-cli/settings.json"
    mkdir -p "$(dirname "$sf")"
    printf '{"agentMode":"request-review","permissions":{"allow":["command(make)"]},"trustedWorkspaces":["/other"]}\n' >"$sf"

    run_start agy
    ((ds_rc == 0)) || fail "run with existing settings exited $ds_rc: $ds_out"
    local resolved_clone
    resolved_clone=$(cd "$c_clone" && pwd -P)
    jq -e --arg p "$resolved_clone" '
        .agentMode == "request-review"
        and .permissions.allow == ["command(make)"]
        and (.trustedWorkspaces | index("/other")) != null
        and (.trustedWorkspaces | index($p)) != null
    ' "$sf" >/dev/null || fail "existing user settings clobbered or merge failed: $(cat "$sf")"

    # Invalid JSON is left untouched with a TODO.
    printf '{not valid json\n' >"$sf"
    run_start agy
    [[ "$(cat "$sf")" == '{not valid json' ]] || fail "invalid settings.json was modified"
    grep -qF 'is not valid JSON and was left alone' <<<"$ds_out" || fail "missing invalid-JSON TODO: $ds_out"

    # Non-array trustedWorkspaces is left untouched with a TODO.
    printf '{"trustedWorkspaces":"nope"}\n' >"$sf"
    run_start agy
    [[ "$(cat "$sf")" == '{"trustedWorkspaces":"nope"}' ]] || fail "non-array trustedWorkspaces file was modified"
    grep -qF 'trustedWorkspaces value that is not an array' <<<"$ds_out" || fail "missing non-array TODO: $ds_out"
}

t_agy_remote_control_wrapper_interactive_vs_subcommands_and_flags() {
    setup_clone rcwrap
    run_start agy
    ((ds_rc == 0)) || { fail "devcontainer-start exited $ds_rc: $ds_out"; return 0; }

    local log="$scratch/rcwrap/calls.log"
    cat >"$c_bin/agy" <<SH
#!/usr/bin/env bash
printf '%s\n' "\$*" >>"$log"
SH
    chmod +x "$c_bin/agy"

    local d="$scratch/rcwrap/drv"
    mkdir -p "$d"
    cat >"$d/run.sh" <<DRV
set -euo pipefail
export PATH="$c_bin:$mirror"
source "$c_home/.config/codeo/agy-rc.sh"
agy
agy --model pro --resume abc123
agy --remote-control --model pro
agy --no-remote-control
CODEO_AGY_REMOTE_CONTROL=0 agy
agy -p "hello"
agy --print "hello"
agy --prompt "hello"
agy --version
agy --help
agy usage
agy plugin list
agy remote-control status
agy login
agy help
DRV
    "$pty_run" "$d/tty" "$bash_abs $d/run.sh" </dev/null >/dev/null 2>&1 || fail "PTY wrapper driver failed"

    local want
    want=$(cat <<'EOF'
--remote-control
--remote-control --model pro --resume abc123
--remote-control --model pro
--no-remote-control

-p hello
--print hello
--prompt hello
--version
--help
usage
plugin list
remote-control status
login
help
EOF
)
    local got
    got=$(cat "$log" 2>/dev/null || true)
    [[ "$got" == "$want" ]] || fail "wrapper args mismatch:\n--- want ---\n$want\n--- got ---\n$got"

    # Non-TTY invocation passes through without --remote-control.
    : >"$log"
    "$bash_abs" -c "PATH='$c_bin:$mirror'; source '$c_home/.config/codeo/agy-rc.sh'; agy --model pro" </dev/null >/dev/null 2>&1
    [[ "$(cat "$log")" == "--model pro" ]] || fail "non-TTY invocation should not inject --remote-control, got: $(cat "$log")"
}

t_agy_session_title_updates_conversation_preserves_manual_rename_and_fails_silently() {
    setup_clone title
    local mock_dir="$scratch/title/mock"
    mkdir -p "$mock_dir"
    local cur_title="$mock_dir/current-title"
    local upd_log="$mock_dir/updates.log"
    local curl_fail="$mock_dir/curl-fail"
    : >"$cur_title"
    : >"$upd_log"

    cat >"$c_bin/curl" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
[[ ! -e "$MOCK_FAIL" ]] || exit 7
url="" body=""
while (($# > 0)); do
    case "$1" in
        -d) body=$2; shift 2 ;;
        -H | -X | --max-time) shift 2 ;;
        -*) shift ;;
        *) url=$1; shift ;;
    esac
done
case "$url" in
    */GetConversation)
        t=$(cat "$MOCK_TITLE" 2>/dev/null || true)
        jq -cn --arg t "$t" '{annotations:{title:$t}}'
        ;;
    */UpdateConversation)
        t=$(jq -r '.annotations.title // ""' <<<"$body")
        printf '%s\n' "$t" >"$MOCK_TITLE"
        printf '%s\n' "$t" >>"$MOCK_LOG"
        jq -cn --arg t "$t" '{annotations:{title:$t}}'
        ;;
    *) exit 22 ;;
esac
SH
    chmod +x "$c_bin/curl"

    run_title_hook() {
        local json=$1 via_plugin=${2:-0}
        local script="$c_clone/.devcontainer/scripts/session-title.sh"
        [[ "$via_plugin" == 1 ]] && script="$repo/hooks/session-title.sh"
        st_out="" st_err="" st_rc=0
        local errf="$mock_dir/stderr"
        st_out=$(
            env -i \
                HOME="$c_home" \
                PATH="$c_bin:$mirror" \
                REMOTE_CONTAINERS=true \
                ANTIGRAVITY_LS_ADDRESS="${LS_ADDR:-127.0.0.1:12345}" \
                ANTIGRAVITY_CSRF_TOKEN="${CSRF_TOK:-tok123}" \
                ANTIGRAVITY_CONVERSATION_ID="${ENV_CID:-}" \
                MOCK_TITLE="$cur_title" \
                MOCK_LOG="$upd_log" \
                MOCK_FAIL="$curl_fail" \
                bash "$script" <<<"$json" 2>"$errf"
        ) || st_rc=$?
        st_err=$(cat "$errf")
    }

    local cid1="492229fa-21bb-49df-abf6-2c41d19df42a"
    local cid2="abcdef12-0000-4000-8000-000000000002"

    # 1. Fresh agy conversation via plugin hook wrapper (hooks/session-title.sh).
    ENV_CID="$cid1" run_title_hook "{\"hookEventName\":\"SessionStart\",\"cwd\":\"$c_clone\"}" 1
    ((st_rc == 0)) || fail "fresh SessionStart exited $st_rc"
    [[ -z "$st_out" && -z "$st_err" ]] || fail "fresh SessionStart wrote output: out=[$st_out] err=[$st_err]"
    [[ "$(cat "$cur_title")" == "myproj [home] · 00-492229fa" ]] || fail "expected 'myproj [home] · 00-492229fa', got '$(cat "$cur_title")'"
    jq -e '.["window.title"] == "myproj [home]"' "$c_clone/.vscode/settings.json" >/dev/null || fail "window-title not refreshed"

    # 2. Repeated PreInvocation with same title makes no redundant UpdateConversation call.
    local before_lines
    before_lines=$(wc -l <"$upd_log")
    ENV_CID="$cid1" run_title_hook '{"hookEventName":"PreInvocation"}' 0
    ((st_rc == 0)) || fail "repeat PreInvocation exited $st_rc"
    [[ "$(wc -l <"$upd_log")" == "$before_lines" ]] || fail "redundant UpdateConversation sent"

    # 3. Lock change retitles to [#42] while preserving sequence number 00.
    printf 'issue:   42\nbranch:  feat/42-demo\n' >"$c_clone/.codeo/active"
    ENV_CID="$cid1" run_title_hook "{\"hookEventName\":\"PreInvocation\",\"conversationId\":\"$cid1\"}" 0
    ((st_rc == 0)) || fail "lock-change PreInvocation exited $st_rc"
    [[ "$(cat "$cur_title")" == "myproj [#42] · 00-492229fa" ]] || fail "lock-change title wrong: '$(cat "$cur_title")'"
    jq -e '.["window.title"] == "myproj [#42]"' "$c_clone/.vscode/settings.json" >/dev/null || fail "window-title not updated to [#42]"

    # 4. Manual rename is preserved (no UpdateConversation).
    printf 'Custom user title\n' >"$cur_title"
    before_lines=$(wc -l <"$upd_log")
    ENV_CID="$cid1" run_title_hook '{"hookEventName":"PreInvocation"}' 0
    ((st_rc == 0)) || fail "manual-rename PreInvocation exited $st_rc"
    [[ "$(cat "$cur_title")" == "Custom user title" ]] || fail "manual rename was overwritten"
    [[ "$(wc -l <"$upd_log")" == "$before_lines" ]] || fail "UpdateConversation called on manually renamed session"

    # 5. Second conversation gets sequence 01 in the shared session-seq ledger.
    : >"$cur_title"
    ENV_CID="" run_title_hook "{\"hookEventName\":\"SessionStart\",\"conversationId\":\"$cid2\"}" 0
    ((st_rc == 0)) || fail "second conversation exited $st_rc"
    [[ "$(cat "$cur_title")" == "myproj [#42] · 01-abcdef12" ]] || fail "expected sequence 01, got '$(cat "$cur_title")'"

    # 6. Unavailable ConversationService exits 0 silently with empty stdout/stderr.
    : >"$curl_fail"
    ENV_CID="$cid2" run_title_hook '{"hookEventName":"PreInvocation"}' 0
    ((st_rc == 0)) || fail "failed curl exited $st_rc"
    [[ -z "$st_out" && -z "$st_err" ]] || fail "failed curl wrote output: out=[$st_out] err=[$st_err]"
    rm -f "$curl_fail"

    LS_ADDR="" ENV_CID="$cid2" run_title_hook '{"hookEventName":"PreInvocation"}' 0
    ((st_rc == 0)) || fail "missing LS_ADDRESS exited $st_rc"
    [[ -z "$st_out" && -z "$st_err" ]] || fail "missing LS_ADDRESS wrote output: out=[$st_out] err=[$st_err]"
}

t_hooks_json_registers_session_title_without_breaking_existing_hooks() {
    local hj="$repo/hooks.json"
    jq -e '
        (.codeo.SessionStart | map(.command) | any(contains("hooks/session-title.sh")))
        and (.codeo.PreInvocation | map(.command) | any(contains("hooks/session-title.sh")))
        and (.codeo.PreInvocation | map(.command) | any(contains("hooks/live-signal.sh")))
        and (.codeo.PreToolUse | map(.hooks[].command) | any(contains("hooks/subagent-model.sh")))
        and (.codeo.PreToolUse | map(.hooks[].command) | any(contains("hooks/home-guard.sh")))
        and (.codeo.PostToolUse | map(.hooks[].command) | any(contains("hooks/live-signal.sh")))
        and (.codeo.Stop | map(.command) | any(contains("hooks/live-signal.sh")))
    ' "$hj" >/dev/null || fail "hooks.json missing expected hooks"

    if command -v agy >/dev/null 2>&1; then
        local rc=0 out
        out=$(agy plugin validate "$repo" --json 2>&1) || rc=$?
        ((rc == 0)) || fail "agy plugin validate failed (exit $rc): $out"
    fi
}

for fn in \
    t_fresh_agy_start_seeds_turbo_title_trust_and_wrapper \
    t_existing_user_settings_preserved_and_invalid_json_untouched \
    t_agy_remote_control_wrapper_interactive_vs_subcommands_and_flags \
    t_agy_session_title_updates_conversation_preserves_manual_rename_and_fails_silently \
    t_hooks_json_registers_session_title_without_breaking_existing_hooks; do
    current=$fn
    "$fn"
done

if ((failures > 0)); then
    printf '%d failure(s)\n' "$failures"
    exit 1
fi
echo "ok: agy-container-parity.test.sh"
