#!/usr/bin/env bash
# Exercises #558: dual-host plugin manifests (Claude Code + Antigravity/agy), agy hook adapters
# (home-guard, subagent-model, live-signal), host-neutral plugin-root resolution, and isolated
# single-engine host modes (claude vs agy) with explicit cross-engine opt-in across host.sh,
# review.sh, wiki.sh, gate.sh, doctor.sh, and all 12 skills.
#
#   agy-host-mode.test.sh
#       Exits non-zero and names every failing assertion; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

export HOME="$scratch/home"
export TMPDIR="$scratch/tmp"
export XDG_CONFIG_HOME="$scratch/xdg"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
mkdir -p "$HOME" "$TMPDIR" "$XDG_CONFIG_HOME"
unset CODEO_HOST_MODE CODEO_CROSS_ENGINE CODEO_AGY_PLUGINS_DIR CODEO_REVIEW_DEFAULT \
    CLAUDE_PLUGIN_ROOT PLUGIN_ROOT
for _v in $(compgen -e); do
    case $_v in ANTIGRAVITY_*) unset "$_v" ;; esac
done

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
assert_lacks() {
    if [[ $3 == *"$2"* ]]; then
        echo "FAIL: $case_desc — $1: unexpected substring [$2] in [$3]"
        failures=$((failures + 1))
    fi
}

# 1. Dual plugin layout (root plugin.json + hooks.json alongside .claude-plugin/plugin.json + hooks/hooks.json).
case_desc=dual_plugin_layout
assert_eq "root plugin.json exists" 0 "$([[ -f "$plugin_root/plugin.json" ]]; echo $?)"
assert_eq "root hooks.json exists" 0 "$([[ -f "$plugin_root/hooks.json" ]]; echo $?)"
assert_eq "claude plugin.json exists" 0 "$([[ -f "$plugin_root/.claude-plugin/plugin.json" ]]; echo $?)"
assert_eq "claude hooks.json exists" 0 "$([[ -f "$plugin_root/hooks/hooks.json" ]]; echo $?)"
assert_eq "manifest versions match" \
    "$(jq -r .version "$plugin_root/.claude-plugin/plugin.json")" \
    "$(jq -r .version "$plugin_root/plugin.json")"
assert_eq "manifest names match" \
    "$(jq -r .name "$plugin_root/.claude-plugin/plugin.json")" \
    "$(jq -r .name "$plugin_root/plugin.json")"
assert_eq "root hooks.json valid JSON" 0 "$(jq -e '.codeo.PreToolUse and .codeo.PreInvocation and .codeo.PostToolUse and .codeo.Stop' "$plugin_root/hooks.json" >/dev/null 2>&1; echo $?)"
assert_lacks "root hooks.json avoids legacy PLUGIN_ROOT warning" '${PLUGIN_ROOT}' "$(cat "$plugin_root/hooks.json")"
# Live agy plugin validate when agy CLI is installed (skips cleanly on hosts without agy).
if command -v agy >/dev/null 2>&1; then
    v_rc=0
    v_out=$(agy plugin validate "$plugin_root" --json 2>&1) || v_rc=$?
    assert_eq "agy plugin validate exit 0" 0 "$v_rc"
    assert_eq "agy sees 13 skills" 13 "$(jq -r '.components.skills' <<<"$v_out" 2>/dev/null || echo err)"
    assert_eq "agy sees 1 hook bundle" 1 "$(jq -r '.components.hooks' <<<"$v_out" 2>/dev/null || echo err)"
fi

# 2. All 13 skills carry host-neutral plugin-root & single-engine guidance.
case_desc=all_13_skills_host_neutral
skill_count=0
for sf in "$plugin_root"/skills/*/SKILL.md; do
    skill_count=$((skill_count + 1))
    sbody=$(<"$sf")
    assert_contains "$(basename "$(dirname "$sf")") host preamble" "**Host runtime & plugin root.**" "$sbody"
    assert_contains "$(basename "$(dirname "$sf")") plugin root fallback" ".gemini/config/plugins/codeo" "$sbody"
    assert_contains "$(basename "$(dirname "$sf")") cross-engine opt-in" "CODEO_CROSS_ENGINE=1" "$sbody"
done
assert_eq "13 skills checked" 13 "$skill_count"

# 3. scripts/host.sh: mode detection, cross-engine opt-in, plugin-root resolution without CLAUDE_PLUGIN_ROOT, models.
case_desc=host_sh_mode_and_resolution
repo="$scratch/repo"
git init -q -b main "$repo"
mkdir -p "$repo/.codeo"
printf '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"main"}\n' >"$repo/.codeo/config.json"

assert_eq "default mode is claude" "claude" "$(cd "$repo" && bash "$plugin_root/scripts/host.sh" mode)"
assert_eq "ANTIGRAVITY_AGENT detects agy" "agy" "$(cd "$repo" && ANTIGRAVITY_AGENT=1 bash "$plugin_root/scripts/host.sh" mode)"
assert_eq "CODEO_HOST_MODE overrides" "agy" "$(cd "$repo" && CODEO_HOST_MODE=agy bash "$plugin_root/scripts/host.sh" mode)"
assert_eq "CODEO_HOST_MODE=claude overrides ANTIGRAVITY_*" "claude" "$(cd "$repo" && ANTIGRAVITY_AGENT=1 CODEO_HOST_MODE=claude bash "$plugin_root/scripts/host.sh" mode)"
rc=0
(cd "$repo" && CODEO_HOST_MODE=bogus bash "$plugin_root/scripts/host.sh" mode >/dev/null 2>&1) || rc=$?
assert_eq "invalid CODEO_HOST_MODE exit 2" 2 "$rc"

assert_eq "default cross-engine off" "off" "$(cd "$repo" && bash "$plugin_root/scripts/host.sh" cross-engine)"
assert_eq "CODEO_CROSS_ENGINE=1 enables" "on" "$(cd "$repo" && CODEO_CROSS_ENGINE=1 bash "$plugin_root/scripts/host.sh" cross-engine)"
# Working-tree review.crossEngine: true must NOT authorize cross-engine execution on its own.
printf '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"main","review":{"crossEngine":true}}\n' >"$repo/.codeo/config.json"
assert_eq "working-tree review.crossEngine=true stays off" "off" "$(cd "$repo" && bash "$plugin_root/scripts/host.sh" cross-engine)"
# User-local ~/.config/codeo/review.json opt-in enables cross-engine, and CODEO_CROSS_ENGINE=0 beats it.
mkdir -p "$XDG_CONFIG_HOME/codeo"
printf '{"crossEngine":true}\n' >"$XDG_CONFIG_HOME/codeo/review.json"
assert_eq "user-local review.json enables" "on" "$(cd "$repo" && bash "$plugin_root/scripts/host.sh" cross-engine)"
assert_eq "CODEO_CROSS_ENGINE=0 beats user-local review.json" "off" "$(cd "$repo" && CODEO_CROSS_ENGINE=0 bash "$plugin_root/scripts/host.sh" cross-engine)"
rm -f "$XDG_CONFIG_HOME/codeo/review.json"
printf '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"main"}\n' >"$repo/.codeo/config.json"

# Plugin root resolves without CLAUDE_PLUGIN_ROOT set (via agy plugins dir or script location).
agy_plugs="$scratch/agy-plugins"
mkdir -p "$agy_plugs/codeo/lib"
printf '#!/usr/bin/env bash\n' >"$agy_plugs/codeo/lib/env.sh"
printf '{"name":"codeo","version":"1.6.0"}\n' >"$agy_plugs/codeo/plugin.json"
resolved=$(cd "$repo" && CODEO_AGY_PLUGINS_DIR="$agy_plugs" env -u CLAUDE_PLUGIN_ROOT -u PLUGIN_ROOT -u CODEO_PLUGIN_ROOT bash "$plugin_root/scripts/host.sh" plugin-root)
assert_eq "plugin-root resolves agy install without CLAUDE_PLUGIN_ROOT" "$(cd "$agy_plugs/codeo" && pwd)" "$resolved"
resolved_self=$(cd "$repo" && CODEO_AGY_PLUGINS_DIR="$scratch/no-such-dir" env -u CLAUDE_PLUGIN_ROOT -u PLUGIN_ROOT -u CODEO_PLUGIN_ROOT bash "$plugin_root/scripts/host.sh" plugin-root)
assert_eq "plugin-root falls back to script root" "$(cd "$plugin_root" && pwd)" "$resolved_self"

# Host-adapted models.
assert_eq "claude default models" $'subagent=sonnet\nreviewer=opus' "$(cd "$repo" && bash "$plugin_root/scripts/host.sh" models)"
assert_eq "agy mapped default models" $'subagent=flash\nreviewer=pro' "$(cd "$repo" && CODEO_HOST_MODE=agy bash "$plugin_root/scripts/host.sh" models)"
printf '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"main","models":{"agy":{"subagent":"flash_lite","reviewer":"inherit"}}}\n' >"$repo/.codeo/config.json"
assert_eq "agy explicit models.agy.*" $'subagent=flash_lite\nreviewer=inherit' "$(cd "$repo" && CODEO_HOST_MODE=agy bash "$plugin_root/scripts/host.sh" models)"
printf '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"main"}\n' >"$repo/.codeo/config.json"

# 4. agy hook adapters: home-guard.sh, subagent-model.sh, live-signal.sh.
case_desc=agy_hook_home_guard
hrepo="$scratch/home-repo"
git init -q -b main "$hrepo"
mkdir -p "$hrepo/.devcontainer/scripts" "$hrepo/.codeo"
cat >"$hrepo/.devcontainer/scripts/role.sh" <<'EOF'
#!/usr/bin/env bash
echo home
EOF
chmod +x "$hrepo/.devcontainer/scripts/role.sh"
echo hi >"$hrepo/README.md"
git -C "$hrepo" add -A && git -C "$hrepo" commit -q -m init

# agy edit_file on project file -> {"decision":"deny","reason":...}
out=$(jq -n --arg cwd "$hrepo" --arg p "$hrepo/README.md" \
    '{hookEventName:"PreToolUse",cwd:$cwd,workspacePaths:[$cwd],toolCall:{name:"edit_file",args:{Path:$p}}}' |
    bash "$plugin_root/hooks/home-guard.sh")
assert_eq "agy edit_file denied" "deny" "$(jq -r '.decision // ""' <<<"$out")"
assert_contains "agy edit_file reason" "CODEO_HOME_EDITS=allow" "$(jq -r '.reason // ""' <<<"$out")"
assert_eq "agy deny has no Claude hookSpecificOutput" "null" "$(jq -r '.hookSpecificOutput // "null"' <<<"$out")"

# agy write_file inside .codeo/intake/ -> allowed (empty stdout); .codeo/active & .codeo/config.json -> denied
out=$(jq -n --arg cwd "$hrepo" --arg p "$hrepo/.codeo/intake/notes.md" \
    '{hookEventName:"PreToolUse",cwd:$cwd,workspacePaths:[$cwd],toolCall:{name:"write_file",args:{Path:$p}}}' |
    bash "$plugin_root/hooks/home-guard.sh")
assert_eq "agy write_file in .codeo/intake allowed" "" "$out"

out=$(jq -n --arg cwd "$hrepo" --arg p "$hrepo/.codeo/active" \
    '{hookEventName:"PreToolUse",cwd:$cwd,workspacePaths:[$cwd],toolCall:{name:"write_file",args:{Path:$p}}}' |
    bash "$plugin_root/hooks/home-guard.sh")
assert_eq "agy write_file to .codeo/active denied" "deny" "$(jq -r '.decision // ""' <<<"$out")"

# agy multi_replace_file_content on project file -> denied
out=$(jq -n --arg cwd "$hrepo" --arg p "$hrepo/README.md" \
    '{hookEventName:"PreToolUse",cwd:$cwd,workspacePaths:[$cwd],toolCall:{name:"multi_replace_file_content",args:{TargetFile:$p}}}' |
    bash "$plugin_root/hooks/home-guard.sh")
assert_eq "agy multi_replace_file_content denied" "deny" "$(jq -r '.decision // ""' <<<"$out")"

# agy run_command with gh pr merge -> denied even with CODEO_HOME_EDITS=allow
out=$(jq -n --arg cwd "$hrepo" \
    '{hookEventName:"PreToolUse",cwd:$cwd,workspacePaths:[$cwd],toolCall:{name:"run_command",args:{CommandLine:"gh pr merge 12"}}}' |
    CODEO_HOME_EDITS=allow bash "$plugin_root/hooks/home-guard.sh")
assert_eq "agy run_command gh pr merge denied" "deny" "$(jq -r '.decision // ""' <<<"$out")"

# agy run_command with git push -> denied
out=$(jq -n --arg cwd "$hrepo" \
    '{hookEventName:"PreToolUse",cwd:$cwd,toolCall:{name:"run_command",args:{CommandLine:"git push origin main"}}}' |
    bash "$plugin_root/hooks/home-guard.sh")
assert_eq "agy run_command git push denied" "deny" "$(jq -r '.decision // ""' <<<"$out")"

# agy run_command read-only -> allowed
out=$(jq -n --arg cwd "$hrepo" \
    '{hookEventName:"PreToolUse",cwd:$cwd,toolCall:{name:"run_command",args:{CommandLine:"git status"}}}' |
    bash "$plugin_root/hooks/home-guard.sh")
assert_eq "agy run_command git status allowed" "" "$out"

case_desc=agy_hook_subagent_model
srepo="$scratch/sub-repo"
git init -q -b main "$srepo"
mkdir -p "$srepo/.codeo"
printf '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"main"}\n' >"$srepo/.codeo/config.json"
echo 1 >"$srepo/.codeo/active"

# Default mapped agy models: subagent=flash, reviewer=pro
out=$(jq -n --arg cwd "$srepo" \
    '{hookEventName:"PreToolUse",cwd:$cwd,toolCall:{name:"invoke_subagent",args:{TypeName:"research",Role:"Codebase Researcher",Model:"flash",Prompt:"check"}}}' |
    bash "$plugin_root/hooks/subagent-model.sh")
assert_eq "agy subagent flash allowed" "" "$out"

out=$(jq -n --arg cwd "$srepo" \
    '{hookEventName:"PreToolUse",cwd:$cwd,toolCall:{name:"invoke_subagent",args:{TypeName:"research",Role:"Codebase Researcher",Model:"pro",Prompt:"check"}}}' |
    bash "$plugin_root/hooks/subagent-model.sh")
assert_eq "agy non-QC pro denied" "deny" "$(jq -r '.decision // ""' <<<"$out")"
assert_contains "agy deny names flash" 'Model "flash"' "$(jq -r '.reason // ""' <<<"$out")"

out=$(jq -n --arg cwd "$srepo" \
    '{hookEventName:"PreToolUse",cwd:$cwd,toolCall:{name:"invoke_subagent",args:{TypeName:"research",Role:"QC review: diff",Model:"pro",Prompt:"review"}}}' |
    bash "$plugin_root/hooks/subagent-model.sh")
assert_eq "agy QC review pro allowed" "" "$out"

out=$(jq -n --arg cwd "$srepo" \
    '{hookEventName:"PreToolUse",cwd:$cwd,toolCall:{name:"invoke_subagent",args:{TypeName:"research",Role:"Explorer",Prompt:"no model"}}}' |
    bash "$plugin_root/hooks/subagent-model.sh")
assert_eq "agy omitted Model denied when flash required" "deny" "$(jq -r '.decision // ""' <<<"$out")"

# Explicit models.agy.subagent=inherit allows omitted Model
printf '{"schema":1,"repo":{"owner":"o","name":"r"},"baseBranch":"main","models":{"agy":{"subagent":"inherit","reviewer":"pro"}}}\n' >"$srepo/.codeo/config.json"
out=$(jq -n --arg cwd "$srepo" \
    '{hookEventName:"PreToolUse",cwd:$cwd,toolCall:{name:"invoke_subagent",args:{TypeName:"research",Role:"Explorer",Prompt:"inherit ok"}}}' |
    bash "$plugin_root/hooks/subagent-model.sh")
assert_eq "agy models.agy.subagent=inherit allows omitted Model" "" "$out"

case_desc=agy_hook_live_signal
lplug="$scratch/live-plug"
mkdir -p "$lplug/hooks" "$lplug/scripts"
cp "$plugin_root/hooks/live-signal.sh" "$lplug/hooks/live-signal.sh"
cat >"$lplug/scripts/live.sh" <<'EOF'
#!/usr/bin/env bash
echo "$1" >>"$LIVE_LOG"
EOF
chmod +x "$lplug/scripts/live.sh"
lrepo="$scratch/live-repo"
git init -q -b main "$lrepo"
mkdir -p "$lrepo/.codeo"
echo 1 >"$lrepo/.codeo/active"
l_log="$scratch/live.log"
: >"$l_log"

jq -n --arg cwd "$lrepo" '{hookEventName:"PreInvocation",workspacePaths:[$cwd]}' |
    LIVE_LOG="$l_log" bash "$lplug/hooks/live-signal.sh" beat
# beat runs in background: brief wait for log write
for _ in 1 2 3 4 5 6 7 8 9 10; do [[ -s "$l_log" ]] && break; sleep 0.05; done
assert_contains "agy PreInvocation beats" "beat" "$(cat "$l_log")"

: >"$l_log"
jq -n --arg cwd "$lrepo" '{hookEventName:"Stop",cwd:$cwd,fullyIdle:false}' |
    LIVE_LOG="$l_log" bash "$lplug/hooks/live-signal.sh" clear
assert_eq "agy Stop fullyIdle=false skips clear" "" "$(cat "$l_log")"

jq -n --arg cwd "$lrepo" '{hookEventName:"Stop",cwd:$cwd,fullyIdle:true}' |
    LIVE_LOG="$l_log" bash "$lplug/hooks/live-signal.sh" clear
assert_eq "agy Stop fullyIdle=true clears" "clear" "$(cat "$l_log")"

# 5. Single-engine claude mode blocks cross-engine agy in review.sh, wiki.sh, gate.sh, and doctor.sh.
case_desc=single_engine_claude_blocks_agy
mkdir -p "$scratch/stubbin"
ln -sf "$plugin_root/tests/fixtures/agy/stub-agy.sh" "$scratch/stubbin/stub-agy"
export PATH="$scratch/stubbin:$PATH"
stub_agy="stub-agy"
s2="$scratch/se-repo"
git init -q -b main "$s2"
mkdir -p "$s2/.codeo"
jq -n --arg c "$stub_agy" '{schema:1,repo:{owner:"o",name:"r"},baseBranch:"main",review:{agy:{command:$c}}}' >"$s2/.codeo/config.json"
echo hi >"$s2/README.md"
git -C "$s2" add -A && git -C "$s2" commit -q -m init
inp="$scratch/input.md"
echo "hello" >"$inp"
agy_log="$scratch/se-agy.log"
: >"$agy_log"

# review.sh manifest & run blocked (exit 16) in default claude mode (qc, map, tests); agy never invoked.
for pt in qc map tests; do
    rc=0
    err=$(cd "$s2" && AGY_STUB_MODE=ok AGY_STUB_LOG="$agy_log" bash "$plugin_root/scripts/review.sh" manifest "$pt" "$inp" 2>&1 >/dev/null) || rc=$?
    assert_eq "claude default $pt manifest exit 16" 16 "$rc"
    assert_contains "claude default $pt manifest msg" "single-engine claude mode is active" "$err"
    assert_contains "claude default $pt opt-in hint" "CODEO_CROSS_ENGINE=1" "$err"
done
assert_eq "agy not called on manifest" "" "$(cat "$agy_log")"

rc=0
err=$(cd "$s2" && AGY_STUB_MODE=ok AGY_STUB_LOG="$agy_log" bash "$plugin_root/scripts/review.sh" run qc "$inp" 2>&1 >/dev/null) || rc=$?
assert_eq "claude default run exit 16" 16 "$rc"
assert_eq "agy not called on run" "" "$(cat "$agy_log")"

# wiki.sh manifest & generate blocked (exit 16) in default claude mode.
wstage="$scratch/wstage"
mkdir -p "$wstage"
echo "# Home" >"$wstage/source-readme.md"
printf -- '- Home: Main page\n' >"$wstage/pages.md"
rc=0
err=$(cd "$s2" && AGY_STUB_MODE=ok AGY_STUB_LOG="$agy_log" bash "$plugin_root/scripts/wiki.sh" manifest "$wstage" 2>&1 >/dev/null) || rc=$?
assert_eq "claude default wiki manifest exit 16" 16 "$rc"
assert_contains "claude default wiki manifest msg" "single-engine claude mode is active" "$err"
rc=0
err=$(cd "$s2" && AGY_STUB_MODE=ok AGY_STUB_LOG="$agy_log" bash "$plugin_root/scripts/wiki.sh" generate "$wstage" 2>&1 >/dev/null) || rc=$?
assert_eq "claude default wiki generate exit 16" 16 "$rc"
assert_eq "agy not called on wiki" "" "$(cat "$agy_log")"

# gate.sh review_pr skips/refuses cleanly in single-engine claude mode without invoking review.sh.
gate_se_out=$(
    cd "$s2"
    # shellcheck source=../scripts/gate.sh
    source "$plugin_root/scripts/gate.sh"
    g_pr_review=advisory
    gate_pr_number=99
    gate_state="$scratch/gstate"
    mkdir -p "$gate_state/logs/99"
    review_pr 2>&1
    echo "RES=$RES_review"
)
assert_contains "gate advisory single-engine notice" "single-engine claude mode is active" "$gate_se_out"
assert_contains "gate advisory marks advisory-not-run" "RES=advisory-not-run" "$gate_se_out"

# review.sh default ignores CODEO_REVIEW_DEFAULT=agy|both in claude single-engine mode.
out=$(cd "$s2" && CODEO_REVIEW_DEFAULT=agy bash "$plugin_root/scripts/review.sh" default 2>"$scratch/def.err")
assert_eq "default returns unset in single-engine claude" "unset" "$out"
assert_contains "default warns single-engine" "single-engine claude mode is active" "$(cat "$scratch/def.err")"

# Explicit opt-in CODEO_CROSS_ENGINE=1 restores manifest/run/default in claude mode.
rc=0
out=$(cd "$s2" && CODEO_CROSS_ENGINE=1 AGY_STUB_MODE=ok bash "$plugin_root/scripts/review.sh" manifest qc "$inp" 2>/dev/null) || rc=$?
assert_eq "opt-in manifest exit 0" 0 "$rc"
assert_contains "opt-in manifest lists input" "input.md" "$out"
assert_eq "opt-in default echoes agy" "agy" "$(cd "$s2" && CODEO_CROSS_ENGINE=1 CODEO_REVIEW_DEFAULT=agy bash "$plugin_root/scripts/review.sh" default)"

# Native agy host mode runs review.sh without CODEO_CROSS_ENGINE.
rc=0
out=$(cd "$s2" && CODEO_HOST_MODE=agy AGY_STUB_MODE=ok bash "$plugin_root/scripts/review.sh" manifest qc "$inp" 2>/dev/null) || rc=$?
assert_eq "agy host mode manifest exit 0" 0 "$rc"
assert_contains "agy host mode manifest lists input" "input.md" "$out"

# 6. doctor.sh in claude default mode never invokes agy; in agy mode validates agy plugins without claude.
case_desc=doctor_single_engine_and_agy_mode
drepo="$scratch/doc-repo"
git init -q -b main "$drepo"
mkdir -p "$drepo/.codeo"
jq -n --arg c "$stub_agy" '{schema:1,repo:{owner:"o",name:"r"},baseBranch:"main",plugin:{repo:"o/codeo",ref:"v1.6.0"},review:{agy:{command:$c}}}' >"$drepo/.codeo/config.json"
: >"$agy_log"
dout=$(cd "$drepo" && AGY_STUB_MODE=ok AGY_STUB_LOG="$agy_log" bash "$plugin_root/scripts/doctor.sh" 2>&1 || true)
assert_contains "claude doctor skips agy probe" "ok agy: skipped (single-engine claude mode" "$dout"
assert_eq "claude doctor never invoked agy" "" "$(cat "$agy_log")"

# agy mode doctor: checks agy plugin-pin & agy superpowers dir without ~/.claude/plugins/installed_plugins.json
mkdir -p "$agy_plugs/superpowers/skills"
printf '{"name":"superpowers","version":"1.0.0"}\n' >"$agy_plugs/superpowers/plugin.json"
dout_agy=$(cd "$drepo" && CODEO_HOST_MODE=agy CODEO_AGY_PLUGINS_DIR="$agy_plugs" CODEO_PLUGINS_FILE="$scratch/nonexistent.json" \
    AGY_STUB_MODE=ok bash "$plugin_root/scripts/doctor.sh" 2>&1 || true)
assert_contains "agy doctor plugin-pin ok" "ok plugin-pin: this plugin is 1.6.0, as plugin.ref pins" "$dout_agy"
assert_contains "agy doctor superpowers ok" "ok superpowers: installed (agy)" "$dout_agy"
assert_contains "agy doctor agy row ok" "ok agy: installed; sign-in yes; model default" "$dout_agy"

rm -rf "$agy_plugs/superpowers"
dout_agy_nosp=$(cd "$drepo" && CODEO_HOST_MODE=agy CODEO_AGY_PLUGINS_DIR="$agy_plugs" CODEO_PLUGINS_FILE="$scratch/nonexistent.json" \
    AGY_STUB_MODE=ok bash "$plugin_root/scripts/doctor.sh" 2>&1 || true)
assert_contains "agy doctor missing superpowers suggests agy install" "agy plugin install https://github.com/obra/superpowers" "$dout_agy_nosp"

# Installed agy codeo differs from the pin, in either direction: in a container name plugins.sh (another project's
# container may have installed it into the shared folder). On a host, an older one names install.sh --engine agy and
# a newer one moves the pin, as under claude.
case_desc=doctor_agy_newer_than_pin_names_plugins_sh
: >"$scratch/dockerenv"
agy_pin_row() { # <plugin.ref> <dockerenv file>
    jq --arg r "$1" '.plugin.ref = $r' "$drepo/.codeo/config.json" >"$drepo/.codeo/config.tmp"
    mv "$drepo/.codeo/config.tmp" "$drepo/.codeo/config.json"
    { cd "$drepo" && CODEO_HOST_MODE=agy CODEO_AGY_PLUGINS_DIR="$agy_plugs" CODEO_PLUGINS_FILE="$scratch/nonexistent.json" \
        CODEO_DOCKERENV=$2 CODEO_CONTAINERENV="$scratch/no-containerenv" \
        AGY_STUB_MODE=ok bash "$plugin_root/scripts/doctor.sh" 2>&1 || true; } | grep ' plugin-pin: ' || true
}
for ref in v1.5.0 v1.7.0; do
    row=$(agy_pin_row "$ref" "$scratch/dockerenv")
    assert_contains "$ref in a container fails" "fail plugin-pin: this plugin is 1.6.0 but plugin.ref pins ${ref#v}; " "$row"
    assert_contains "$ref in a container names the other container" "another project's container may have installed it" "$row"
    assert_contains "$ref in a container names plugins.sh" "run CODEO_HOST_MODE=agy bash .devcontainer/scripts/plugins.sh" "$row"
    assert_lacks "$ref in a container does not move the pin" "move it forward" "$row"
    row=$(agy_pin_row "$ref" "$scratch/no-dockerenv")
    assert_contains "$ref on a host fails" "fail plugin-pin: this plugin is 1.6.0 but plugin.ref pins ${ref#v}; " "$row"
    if [[ $ref == v1.5.0 ]]; then
        assert_contains "$ref on a host moves the pin" "move it forward" "$row"
        assert_contains "$ref on a host names the running release" "set plugin.ref to v1.6.0" "$row"
        assert_lacks "$ref on a host does not downgrade" "install.sh" "$row"
    else
        assert_contains "$ref on a host names install.sh" "/o/codeo/main/install.sh | bash -s -- --plugin-only --version $ref --engine agy" "$row"
        assert_lacks "$ref on a host skips .claude/settings.json" ".claude/settings.json" "$row"
        assert_lacks "$ref on a host skips plugins.sh" "plugins.sh" "$row"
    fi
done

if [[ $failures -gt 0 ]]; then
    echo "$failures assertion(s) failed" >&2
    exit 1
fi
echo "all cases passed"
