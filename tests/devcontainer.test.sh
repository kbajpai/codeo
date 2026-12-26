#!/usr/bin/env bash
# Guards the development container (.devcontainer/) and the config that points at it. Each case is a
# function named in the final cases=( ... ) array; add a case by writing a function and listing it.
# Today it checks .codeo/config.json: the codename, the plugin pin, and that the shell suite's paths
# cover .devcontainer/**. It also checks .devcontainer/devcontainer.json: it is valid JSON that runs as
# the dev user and names the Dockerfile and start script, caps memory, names the container after its
# clone folder alone (--name=${containerWorkspaceFolderBasename}, runArgs exactly that and the memory cap), mounts only the two named volumes, codeo-gh (the gh login) and codeo-git (the git config), and carries no bind mounts, secrets or localEnv (but for CODEO_HOST_MODE, the engine's name).
# It also checks .devcontainer/Dockerfile (over its non-comment lines): Ubuntu 26.04 with the tools codeo needs, user dev at UID 1000 with the
# gh config directory, and none of the tools the image deliberately leaves out. Finally it runs
# .devcontainer/scripts/plugins.sh in a scratch repo against stub claude and git executables: a fresh
# machine gets both plugins, a re-run changes nothing, a new pin reinstalls codeo, an unreachable pin
# leaves the installed codeo alone, a missing pin fails, and a very long plugin list is read whole.
# Last it runs .devcontainer/scripts/devcontainer-start.sh in a scratch repo against stub gh, claude,
# sudo and stat executables and a stub plugins.sh: it always exits 0, lists each login still to do in
# order, says "ready" when nothing is left, and takes ownership of a clone owned by someone else.
# The start-script cases also cover CODEO_CMD_MODE (no .vscode, no wait for a host ~/.gitconfig, the identity still seeded once).
# The start-script cases also cover a .codeo/active that names no issue: it is reported once, left untouched, and takes no lock.
# The devcontainer.json checks also cover the postStartCommand that re-runs window-title.sh (the
# window title) on every start; the start script's login checks are the ones listed just above.
# It also runs .devcontainer/scripts/session-title.sh against hook fixtures on stdin (home and lock titles,
# the prompt hook, an existing title kept, silent outside a dev container and on every failure) and
# checks that .claude/settings.json registers it. Its cmd-mode cases (CODEO_CMD_MODE=1 without REMOTE_CONTAINERS) title the session and write no .vscode. It also checks the scripts are committed executable, the
# settings-merge cases (not an object, symlink, mode, no temp file), the credential-variable advice, the
# core.fileMode probe, the prompt hook's retitling, the guarded hook command and the codeo-git volume.
# The identity step is covered too: the volume's missing user.name and user.email are filled from the host ~/.gitconfig, else GIT_AUTHOR_*, each on its own and never over a value already there, nothing else
# is copied, an empty or malformed host value falls through, the script waits for the host file only while a value is missing, and the TODO names the sources tried.
#
#   bash tests/devcontainer.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# The developer's own engine selection (the suite may run inside agy) must not reach any case; a case that wants one sets it.
unset CODEO_HOST_MODE CODEO_AGY_PLUGINS_DIR ANTIGRAVITY_AGENT ANTIGRAVITY_CONVERSATION_ID

repo_root() { cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd; }
repo=$(repo_root)

# isolate_git_config: git reads no config of the machine's (global, system or XDG), only empty ones in a scratch directory.
# HOME stays as it is: ds_run and pl_setup set their own.
iso_dir=$(mktemp -d)
isolate_git_config() {
    : >"$iso_dir/gitconfig-global"
    mkdir -p "$iso_dir/xdg"
    export GIT_CONFIG_GLOBAL="$iso_dir/gitconfig-global" GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$iso_dir/xdg"
}
isolate_git_config
# The engine is each case's own choice: a run from inside agy must not turn the claude cases into agy ones.
unset CODEO_HOST_MODE ANTIGRAVITY_AGENT ANTIGRAVITY_CONVERSATION_ID CODEO_AGY_PLUGINS_DIR

failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

config_has_codename_pin_and_suite_path() {
    local cfg="$repo/.codeo/config.json"
    jq -e '.codename == "codeo"' "$cfg" >/dev/null || fail 'codename is not "codeo"'
    jq -e '.plugin.repo == "kbajpai/codeo"' "$cfg" >/dev/null || fail 'plugin.repo is not kbajpai/codeo'
    jq -e '.plugin.ref | type == "string" and length > 0 and test("^\\S+$")' "$cfg" >/dev/null \
        || fail 'plugin.ref is not a non-empty string without whitespace'
    jq -e '.suites[] | select(.name == "tests" or .name == "shell") | .paths | index(".devcontainer/**")' "$cfg" >/dev/null \
        || fail 'tests suite paths lack .devcontainer/**'
    jq -e '.suites[] | select(.name == "tests" or .name == "shell") | .paths | index(".codeo/overlays/**")' "$cfg" >/dev/null \
        || fail 'tests suite paths lack .codeo/overlays/**'
}

dc_json() { printf '%s' "$repo/.devcontainer/devcontainer.json"; }

devcontainer_json_is_valid_and_runs_as_dev() {
    local f
    f=$(dc_json)
    jq -e . "$f" >/dev/null || fail 'devcontainer.json is missing or not valid JSON'
    jq -e '.remoteUser == "dev"' "$f" >/dev/null || fail 'remoteUser is not "dev"'
    jq -e '.build.dockerfile == "Dockerfile"' "$f" >/dev/null || fail 'build.dockerfile is not "Dockerfile"'
    jq -e '.postCreateCommand == "bash .devcontainer/scripts/devcontainer-start.sh"' "$f" >/dev/null \
        || fail 'postCreateCommand does not run devcontainer-start.sh'
}

# run_args_are_exact <file>: succeeds only when runArgs is exactly the name and the memory cap, nothing more.
run_args_are_exact() {
    # shellcheck disable=SC2016 # the ${...} is the text under test, not an expansion
    jq -e '.runArgs == ["--name=${containerWorkspaceFolderBasename}","--memory=4g"]' "$1" >/dev/null
}

run_args_cap_memory_only() {
    jq -e '.runArgs | (index("--memory=4g") != null) and (map(select(startswith("--cpus"))) | length == 0)' "$(dc_json)" >/dev/null \
        || fail 'runArgs does not carry --memory=4g, or it carries a --cpus entry'
}

run_args_name_the_container_after_its_clone() {
    # shellcheck disable=SC2016 # the ${...} is the text under test, not an expansion
    run_args_are_exact "$(dc_json)" \
        || fail 'runArgs is not exactly --name=${containerWorkspaceFolderBasename}, --memory=4g'
}

run_args_reject_an_extra_or_duplicate_entry() {
    local tmp extra
    tmp=$(mktemp -d)
    for extra in --memory=8g --cpus=1; do
        jq --arg e "$extra" '.runArgs += [$e]' "$(dc_json)" >"$tmp/devcontainer.json"
        if run_args_are_exact "$tmp/devcontainer.json"; then
            fail "runArgs with $extra appended was accepted as exact"
        fi
    done
    rm -rf "$tmp"
}

post_start_command_reruns_the_title() {
    jq -e '.postStartCommand == "bash .devcontainer/scripts/window-title.sh || true"' "$(dc_json)" >/dev/null \
        || fail 'postStartCommand is not "bash .devcontainer/scripts/window-title.sh || true"'
}

# devcontainer_json_lists_claude_and_antigravity: both devcontainer.json files (the checked-in seed and the template) list the Claude Code and Antigravity extensions.
devcontainer_json_lists_claude_and_antigravity() {
    local f
    for f in "$repo/.devcontainer/devcontainer.json" "$repo/templates/containers/.devcontainer/devcontainer.json"; do
        jq -e '.customizations.vscode.extensions | index("anthropic.claude-code") and index("Google.google-antigravity")' "$f" >/dev/null \
            || fail "$f does not list anthropic.claude-code and Google.google-antigravity"
    done
}

# devcontainer_metadata_filter_builds_the_label: the jq filter codeo-container.sh builds the devcontainer.metadata label with, run by the host's jq over both devcontainer.json files, gives remoteUser, workspaceFolder, the extensions, the settings and the title command.
devcontainer_metadata_filter_builds_the_label() {
    local f filter out
    filter=$(sed -n "s/^[[:space:]]*jq -c --arg wf \"\$folder\" '\(.*\)' <\"\$file\".*/\1/p" "$repo/templates/containers/.devcontainer/codeo-container.sh")
    [[ -n "$filter" ]] || { fail "found no host jq filter in codeo-container.sh"; return 0; }
    ! grep -q -- '--entrypoint jq' "$repo/templates/containers/.devcontainer/codeo-container.sh" \
        || fail "codeo-container.sh still executes jq inside container image"
    for f in "$repo/.devcontainer/devcontainer.json" "$repo/templates/containers/.devcontainer/devcontainer.json"; do
        out=$(jq -c --arg wf /workspaces/codeo-9 "$filter" "$f") || { fail "$f: the filter failed"; continue; }
        jq -e '.[0] | .remoteUser == "dev" and .workspaceFolder == "/workspaces/codeo-9"
            and (.customizations.vscode.extensions | index("anthropic.claude-code") and index("Google.google-antigravity"))
            and (.customizations.vscode.settings | type == "object" and length > 0)
            and (.postAttachCommand | test("window-title.sh"))' <<<"$out" >/dev/null || fail "$f: the label was: $out"
    done
}

# no_workspace_trust_setting_in_devcontainer_json: neither devcontainer.json touches VS Code's Workspace Trust.
no_workspace_trust_setting_in_devcontainer_json() {
    local f
    for f in "$repo/.devcontainer/devcontainer.json" "$repo/templates/containers/.devcontainer/devcontainer.json"; do
        if grep -q 'workspace.trust' "$f"; then
            fail "$f sets a workspace.trust setting"
        fi
    done
}

devcontainer_json_passes_the_host_mode() {
    local f
    for f in "$repo/.devcontainer/devcontainer.json" "$repo/templates/containers/.devcontainer/devcontainer.json"; do
        jq -e '.remoteEnv == {"CODEO_HOST_MODE": "${localEnv:CODEO_HOST_MODE}"}' "$f" >/dev/null \
            || fail "$f does not pass CODEO_HOST_MODE in remoteEnv"
    done
}

volumes_hold_the_gh_login_and_the_git_config() {
    # shellcheck disable=SC2016 # literal Dev Containers localEnv substitution
    jq -e '.mounts == ["source=codeo-gh-${localEnv:USER:shared},target=/home/dev/.config/gh,type=volume","source=codeo-git-${localEnv:USER:shared},target=/home/dev/.config/git,type=volume","source=codeo-gemini-${localEnv:USER:shared},target=/home/dev/.gemini,type=volume"]' "$(dc_json)" >/dev/null \
        || fail 'mounts is not the user-scoped codeo-gh, codeo-git and codeo-gemini volumes'
}

dockerfile_creates_and_cleans_gemini_dir() {
    local code
    code=$(dockerfile_code) || { fail 'Dockerfile unreadable'; return 0; }
    grep -q '/home/${USERNAME}/\.gemini' <<<"$code" || fail 'Dockerfile does not create /home/${USERNAME}/.gemini'
    grep -q 'find "/home/${USERNAME}/\.gemini" -mindepth 1 -maxdepth 1 -exec rm -rf {} +' <<<"$code" || fail 'Dockerfile does not strip build-time ~/.gemini state'
}

start_seeds_agy_settings_idempotently_and_never_clobbers_user_rules() {
    ds_setup agyseed || return 0
    ds_lock_ready
    ((ds_rc == 0)) || fail "first run exit $ds_rc: $ds_err"
    local sf="$ds_dir/home/.gemini/antigravity-cli/settings.json"
    [[ -f $sf ]] || { fail "settings.json not seeded at $sf"; return 0; }
    jq -e '(.permissions.deny | index("command(rm -rf)")) != null and (.permissions.ask | index("command(sudo)")) != null' "$sf" >/dev/null \
        || fail "seeded settings.json lacks baseline deny/ask rules: $(cat "$sf")"
    [[ ! -e "$ds_dir/home/.gemini/config/config.json" ]] || fail "touched ~/.gemini/config/config.json"
    # Existing user rules must never be overwritten on a second start.
    printf '{"permissions":{"allow":["command(make test)"]}}\n' > "$sf"
    ds_lock_ready
    ((ds_rc == 0)) || fail "second run exit $ds_rc: $ds_err"
    [[ "$(cat "$sf")" == '{"permissions":{"allow":["command(make test)"]}}' ]] || fail "clobbered user settings.json: $(cat "$sf")"
}

git_config_global_points_into_the_git_volume() {
    jq -e '.containerEnv == {"GIT_CONFIG_GLOBAL":"/home/dev/.config/git/config"}' "$(dc_json)" >/dev/null \
        || fail 'containerEnv is not {"GIT_CONFIG_GLOBAL":"/home/dev/.config/git/config"}'
}

no_bind_mounts_or_secrets() {
    local f text word
    f=$(dc_json)
    text=$(cat "$f") || { fail 'devcontainer.json is unreadable'; return 0; }
    # Only CODEO_HOST_MODE and USER (for shared-daemon volume scoping) may use localEnv; no other localEnv or bind mounts.
    text=${text/'"CODEO_HOST_MODE": "${localEnv:CODEO_HOST_MODE}"'/}
    text=${text//'${localEnv:USER:shared}'/}
    for word in type=bind secrets localEnv; do
        if grep -q -- "$word" <<<"$text"; then
            fail "devcontainer.json contains $word"
        fi
    done
}

# dockerfile_code: the Dockerfile with comment lines (first non-blank character #) removed.
dockerfile_code() {
    local f="$repo/.devcontainer/Dockerfile"
    [[ -r "$f" ]] || return 1
    grep -v '^[[:space:]]*#' "$f" || true
}

dockerfile_is_ubuntu_2604_with_the_tools() {
    local code first tool
    code=$(dockerfile_code) || { fail 'Dockerfile is missing or unreadable'; return 0; }
    first=$(grep -m1 '^FROM ' <<<"$code" || true)
    [[ "$first" == 'FROM ubuntu:26.04@${UBUNTU_DIGEST}' ]] || fail "first FROM is not ubuntu:26.04 pinned by UBUNTU_DIGEST (got: $first)"
    grep -qE '^ARG UBUNTU_DIGEST=sha256:[0-9a-f]{64}$' <<<"$code" || fail 'no ARG UBUNTU_DIGEST=sha256:<64 hex>'
    # git, jq and shellcheck must sit in the apt package list: a bare word, not part of a path or URL.
    for tool in git jq shellcheck; do
        if ! grep -qE "^[[:space:]]+[a-z0-9. -]*[[:space:]]$tool([[:space:]]|\\\\|$)" <<<"$code"; then
            fail "apt package list does not install $tool"
        fi
    done
    grep -q 'apt-get install .*[[:space:]]gh[[:space:]]*\\*$' <<<"$code" || fail 'no apt-get install of gh'
    grep -q 'https://cli.github.com/packages stable main' <<<"$code" || fail "gh's apt repository is not configured"
    grep -qE '^ARG CLAUDE_VERSION=[0-9]+\.[0-9]+\.[0-9]+$' <<<"$code" || fail 'no ARG CLAUDE_VERSION=<x.y.z>'
    grep -qE '^ARG CLAUDE_SHA256_AMD64=[0-9a-f]{64}$' <<<"$code" || fail 'no ARG CLAUDE_SHA256_AMD64=<64 hex>'
    grep -qE '^ARG CLAUDE_SHA256_ARM64=[0-9a-f]{64}$' <<<"$code" || fail 'no ARG CLAUDE_SHA256_ARM64=<64 hex>'
    grep -qF 'sha256sum -c -' <<<"$code" || fail 'the Claude Code download is not checked with sha256sum -c -'
    ! grep -qF 'claude.ai/install.sh' <<<"$code" || fail 'the Dockerfile still runs claude.ai/install.sh'
    grep -q '&& claude --version$' <<<"$code" || fail 'no claude --version check after the install'
}

dockerfile_trusts_the_gh_key_only_after_comparing_fingerprints() {
    local code awk_prog show_line cmp_line install_line
    code=$(dockerfile_code) || { fail 'Dockerfile is missing or unreadable'; return 0; }
    grep -qE '^ARG GH_APT_FINGERPRINTS=([0-9A-F]{40})(,[0-9A-F]{40})*$' <<<"$code" || fail 'no ARG GH_APT_FINGERPRINTS of comma-separated 40-hex fingerprints'
    grep -qF -- '-o /tmp/gh-keyring.gpg' <<<"$code" || fail 'the gh key is not downloaded to /tmp/gh-keyring.gpg'
    if grep -qF -- '-o /etc/apt/keyrings/githubcli-archive-keyring.gpg' <<<"$code"; then
        fail 'the gh key is downloaded straight into the trusted keyring'
    fi
    awk_prog='awk -F: '\''$1=="pub"{n=1} $1=="fpr"&&n{print $10;n=0}'\'
    grep -qF -- "$awk_prog" <<<"$code" || fail 'the fingerprint awk program is missing'
    show_line=$(grep -nF -- 'gpg --show-keys --with-colons' <<<"$code" | head -n1 | cut -d: -f1)
    # shellcheck disable=SC2016 # literal Dockerfile text
    cmp_line=$(grep -nF -- '[ "$fp" = "${GH_APT_FINGERPRINTS}" ]' <<<"$code" | head -n1 | cut -d: -f1)
    install_line=$(grep -nF -- 'install -m 0644 /tmp/gh-keyring.gpg /etc/apt/keyrings/githubcli-archive-keyring.gpg' <<<"$code" | head -n1 | cut -d: -f1)
    if [[ -z "$show_line" || -z "$cmp_line" || -z "$install_line" ]] || (( show_line >= cmp_line || cmp_line >= install_line )); then
        fail 'gpg --show-keys and the fingerprint compare do not come before the install of the gh key'
    fi
    grep -qF -- 'exit 1' <<<"$(sed -n "${cmp_line},${install_line}p" <<<"$code")" || fail 'no exit 1 between the gh fingerprint compare and the key install'
    grep -qF -- 'gh keyring: fingerprints are' <<<"$code" || fail 'the failure does not name both fingerprint sets'
}

dockerfile_creates_dev_uid_1000_and_the_gh_dir() {
    local code f
    code=$(dockerfile_code) || { fail 'Dockerfile is missing or unreadable'; return 0; }
    grep -q '^ARG USER_UID=1000$' <<<"$code" || fail 'no ARG USER_UID=1000'
    grep -q '^ARG USERNAME=dev$' <<<"$code" || fail 'no ARG USERNAME=dev'
    grep -q 'userdel.* ubuntu' <<<"$code" || fail 'no userdel of the ubuntu user'
    grep -q 'install -d -o.*\.config/gh' <<<"$code" || fail 'no install -d -o for .config/gh'
    local fcode
    for f in "$repo/.devcontainer/Dockerfile" "$repo/templates/containers/.devcontainer/Dockerfile"; do
        fcode=$(grep -v '^[[:space:]]*#' "$f" || true)
        if grep -qE 'NOPASSWD|/etc/sudoers\.d|\bsudo\b' <<<"$fcode"; then
            fail "$f still installs sudo or configures NOPASSWD sudoers"
        fi
    done
}

dockerfile_creates_the_git_config_dir() {
    local code
    code=$(dockerfile_code) || { fail 'Dockerfile is missing or unreadable'; return 0; }
    grep -q 'install -d -o.*\.config/git' <<<"$code" || fail 'no install -d -o for .config/git'
}

# Pins the premise the volume design rests on: with GIT_CONFIG_GLOBAL set, git --global writes there and leaves an existing ~/.gitconfig alone.
git_global_writes_land_in_the_volume_file() {
    local h
    h=$(mktemp -d) || { fail 'mktemp failed'; return 0; }
    mkdir -p "$h/.config/git"
    : > "$h/.gitconfig"
    HOME="$h" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$h/.config/git/config" git config --global user.name X \
        || fail 'git config --global failed'
    [[ $(git config --file "$h/.config/git/config" user.name 2>/dev/null || true) == X ]] || fail 'user.name did not land in the volume file'
    [[ ! -s "$h/.gitconfig" ]] || fail 'the home .gitconfig was written to'
    rm -rf "$h"
}

dockerfile_has_none_of_the_excluded_tools() {
    local code hit
    code=$(dockerfile_code) || { fail 'Dockerfile is missing or unreadable'; return 0; }
    hit=$(grep -iE 'dotnet|nodejs|npm|terraform|google-cloud|gcloud|postgresql|kubectl|docker\.io|docker-ce' <<<"$code" || true)
    if [[ -n "$hit" ]]; then
        fail "Dockerfile names an excluded tool: $hit"
    fi
}

# dockerfile_env_lines: every ENV instruction in the Dockerfile with its continuation lines, comments dropped.
dockerfile_env_lines() {
    dockerfile_code | awk '/^[[:space:]]*ENV[[:space:]]/ {on=1} on {print} on && !/\\[[:space:]]*$/ {on=0}'
}

dockerfile_env_uses_the_username_arg() {
    local env
    dockerfile_code >/dev/null || { fail 'Dockerfile is missing or unreadable'; return 0; }
    env=$(dockerfile_env_lines)
    if grep -q '/home/dev' <<<"$env"; then
        fail 'an ENV line hard-codes /home/dev'
    fi
    # shellcheck disable=SC2016  # the literal ${USERNAME} text is what is being matched
    grep -q 'CLAUDE_CONFIG_DIR=/home/${USERNAME}/\.claude' <<<"$env" || fail 'CLAUDE_CONFIG_DIR is not /home/${USERNAME}/.claude'
}

dockerfile_does_not_create_workspaces() {
    local hit
    hit=$(dockerfile_code | grep '/workspaces' || true)
    if [[ -n "$hit" ]]; then
        fail "Dockerfile mentions /workspaces: $hit"
    fi
}

pl_root=""
cleanup() { rm -rf "$iso_dir"; [[ -z $pl_root ]] || rm -rf "$pl_root"; }
trap cleanup EXIT

pl_sp_tag=v7.1.0
pl_sp_sha=522986dabe61efd8bee711a6ffe30df679cf6195
pl_sha_a=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
pl_sha_b=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb

# pl_setup <name> <config-plugin-json|none>: a scratch git repo holding plugins.sh and a config, with stub
# claude and git first on PATH. Sets pl_dir. State lives in $pl_dir/stub: `installed` (one name per line),
# `calls` (one line per claude call) and the marketplace file under $pl_dir/claude/plugins.
pl_setup() {
    local name=$1 plugin=$2 real_git
    [[ -n $pl_root ]] || pl_root=$(mktemp -d)
    pl_dir="$pl_root/$name"
    mkdir -p "$pl_dir/repo/.devcontainer/scripts" "$pl_dir/repo/.codeo" "$pl_dir/bin" "$pl_dir/stub" \
        "$pl_dir/claude/plugins" "$pl_dir/home"
    real_git=$(command -v git)
    git -C "$pl_dir/repo" init -q || { fail 'git init failed'; return 1; }
    cp "$repo/.devcontainer/scripts/plugins.sh" "$pl_dir/repo/.devcontainer/scripts/plugins.sh" \
        || { fail 'plugins.sh is missing'; return 1; }
    cp "$repo/.devcontainer/scripts/host-mode.sh" "$pl_dir/repo/.devcontainer/scripts/host-mode.sh" \
        || { fail 'host-mode.sh is missing'; return 1; }
    if [[ $plugin == none ]]; then
        echo '{"codename":"x"}' > "$pl_dir/repo/.codeo/config.json"
    else
        printf '{"codename":"x","plugin":%s}\n' "$plugin" > "$pl_dir/repo/.codeo/config.json"
    fi
    : > "$pl_dir/stub/installed"
    : > "$pl_dir/stub/calls"
    : > "$pl_dir/stub/pwds"
    mkdir -p "$pl_dir/repo/.claude"
    echo '{"enabledPlugins": {"codeo@codeo": true}}' > "$pl_dir/repo/.claude/settings.json"
    git -C "$pl_dir/repo" add -A
    git -C "$pl_dir/repo" -c user.name=Dev -c user.email=dev@example.com commit -q -m fixture \
        || { fail 'git commit failed'; return 1; }
    cat > "$pl_dir/bin/claude" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
echo "$*" >> "$STUB_DIR/calls"
echo "claude $*" >> "$STUB_DIR/order"
echo "$PWD" >> "$STUB_DIR/pwds"
market="$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json"
[[ -f $market ]] || echo '{}' > "$market"
case "$1 $2 ${3:-}" in
    "plugin list "*)
        cat "$STUB_DIR/installed"
        if [[ -n ${STUB_BIG_LIST:-} ]]; then
            awk 'BEGIN { for (i = 1; i <= 20000; i++) printf "filler-plugin-%05d@some-marketplace-with-a-long-name\n", i }'
        fi ;;
    "plugin marketplace add")
        if [[ $4 == *@* ]]; then
            repo_part=${4%@*}
            ref_part=${4#*@}
            key=codeo
            if [[ $repo_part == obra/superpowers ]]; then key=superpowers-dev; fi
            mp_dir="$CLAUDE_CONFIG_DIR/plugins/marketplaces/$key"
            mkdir -p "$mp_dir"
            jq --arg k "$key" --arg p "$repo_part" --arg r "$ref_part" --arg loc "$mp_dir" \
                '.[$k] = {source: {repo: $p, ref: $r}, installLocation: $loc}' "$market" > "$market.new"
            mv "$market.new" "$market"
        fi ;;
    "plugin marketplace remove")
        # The real CLI rewrites the project's settings when run inside a repository.
        if top=$(git rev-parse --show-toplevel 2>/dev/null) && [[ -f $top/.claude/settings.json ]]; then
            echo '{"enabledPlugins": {}}' > "$top/.claude/settings.json"
        fi
        jq --arg k "$4" 'del(.[$k])' "$market" > "$market.new"
        mv "$market.new" "$market"
        rm -rf "$CLAUDE_CONFIG_DIR/plugins/marketplaces/$4"
        grep -v "@$4\$" "$STUB_DIR/installed" > "$STUB_DIR/installed.new" || true
        mv "$STUB_DIR/installed.new" "$STUB_DIR/installed" ;;
    "plugin install "*) echo "$3" >> "$STUB_DIR/installed" ;;
    *) echo "stub claude: unexpected: $*" >&2; exit 1 ;;
esac
STUB
    # Default base config: the checkout's own plugin (so the configured pin is allowed). A case replaces
    # $pl_dir/stub/base_config (or removes it: unreadable), writes $pl_dir/stub/tags (ls-remote tag lines)
    # and sets STUB_NO_ORIGIN_HEAD=1 to make symbolic-ref fail so the ls-remote --symref answer is used.
    cp "$pl_dir/repo/.codeo/config.json" "$pl_dir/stub/base_config"
    printf '%s\trefs/tags/v1.0.3\n' "$pl_sha_a" > "$pl_dir/stub/tags"
    cat > "$pl_dir/bin/git" <<STUB
#!/usr/bin/env bash
orig=("\$@"); dir=""; [[ \${1:-} != -C ]] || { dir=\$2; shift 2; }
case "\${1:-}" in fetch|ls-remote|clone) echo "git \$*" >> "\$STUB_DIR/order" ;; esac
case "\${1:-}" in
    clone)
        # A clone is a folder holding a plugin.json at the --branch version; its HEAD is STUB_HEAD (or STUB_SP_HEAD for superpowers).
        [[ \${STUB_CLONE_RC:-0} == 0 ]] || exit "\$STUB_CLONE_RC"
        ref= prev= url=
        for a in "\$@"; do
            [[ \$prev != --branch ]] || ref=\$a
            [[ \$a != https://* ]] || url=\$a
            prev=\$a
        done
        mkdir -p "\${!#}"
        if [[ \$url == *"/obra/superpowers" ]]; then
            printf '{"name":"superpowers","version":"%s"}\n' "\${ref#v}" > "\${!#}/plugin.json"
        else
            printf '{"name":"codeo","version":"%s"}\n' "\${ref#v}" > "\${!#}/plugin.json"
        fi
        exit 0 ;;
    rev-parse)
        if [[ \$* == 'rev-parse HEAD' ]]; then
            if [[ \$dir == */marketplaces/superpowers-dev || \$dir == */superpowers ]]; then
                echo "\${STUB_SP_HEAD:-$pl_sp_sha}"; exit 0
            fi
            if [[ \$dir == */marketplaces/codeo ]]; then
                echo "\${STUB_MP_HEAD:-\${STUB_HEAD:-$pl_sha_a}}"; exit 0
            fi
            echo "\${STUB_HEAD:-$pl_sha_a}"; exit 0
        fi
        # The clone's tag: at HEAD unless STUB_TAG_HEAD says otherwise; "none" means the clone has no such tag.
        if [[ \$* == 'rev-parse --verify -q refs/tags/'*'^{commit}' ]]; then
            if [[ \$dir == */superpowers ]]; then
                echo "\${STUB_SP_TAG_HEAD:-\${STUB_SP_HEAD:-$pl_sp_sha}}"; exit 0
            fi
            [[ \${STUB_TAG_HEAD:-} != none ]] || exit 1
            echo "\${STUB_TAG_HEAD:-\${STUB_HEAD:-$pl_sha_a}}"; exit 0
        fi ;;
    symbolic-ref)
        [[ -z \${STUB_NO_ORIGIN_HEAD:-} ]] || exit 1
        echo "refs/remotes/origin/\${STUB_BASE:-main}"; exit 0 ;;
    fetch) echo "\$*" >> "\$STUB_DIR/fetches"; exit "\${STUB_FETCH_RC:-0}" ;;
    show)
        [[ \$2 == "origin/\${STUB_BASE:-main}:.codeo/config.json" && -f \$STUB_DIR/base_config ]] || exit 128
        cat "\$STUB_DIR/base_config"; exit 0 ;;
    ls-remote)
        if [[ \${2:-} == --symref ]]; then
            printf 'ref: refs/heads/%s\tHEAD\n0000000000000000000000000000000000000001\tHEAD\n' "\${STUB_BASE:-main}"; exit 0
        fi
        if [[ \${2:-} == "https://github.com/obra/superpowers" ]]; then
            [[ \${STUB_SP_LS_REMOTE_RC:-0} == 0 ]] || exit "\$STUB_SP_LS_REMOTE_RC"
            printf '%s\trefs/tags/%s^{}\n' "\${STUB_SP_LS_SHA:-$pl_sp_sha}" "$pl_sp_tag"
            exit 0
        fi
        [[ \${STUB_LS_REMOTE_RC:-0} == 0 ]] || exit "\$STUB_LS_REMOTE_RC"
        # Like real git: only the refs whose name is one of the patterns given (the peeled ^{} line only when asked for).
        [[ -f \$STUB_DIR/tags ]] || exit 0
        while IFS=$'\\t' read -r tsha tref; do
            for pat in "\${@:3}"; do [[ \$tref == "\$pat" ]] && printf '%s\\t%s\\n' "\$tsha" "\$tref"; done
        done < "\$STUB_DIR/tags"
        exit 0 ;;
esac
exec "$real_git" "\${orig[@]}"
STUB
    # gh: `auth status` answers per STUB_GH_LOGGED_IN (default: not logged in); `auth setup-git` exits with
    # STUB_GH_SETUP_RC. Every call goes to gh-calls and, with the claude and git calls, to order (one shared sequence).
    cat > "$pl_dir/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$STUB_DIR/gh-calls"
echo "gh $*" >> "$STUB_DIR/order"
case "$1 ${2:-}" in
    "auth status") [[ -n ${STUB_GH_LOGGED_IN:-} ]] || exit 1 ;;
    "auth setup-git") exit "${STUB_GH_SETUP_RC:-0}" ;;
esac
exit 0
STUB
    : > "$pl_dir/stub/order"
    : > "$pl_dir/stub/gh-calls"
    chmod +x "$pl_dir/bin/claude" "$pl_dir/bin/git" "$pl_dir/bin/gh"
}

# pl_run: run the scratch plugins.sh; sets pl_err and pl_rc. STUB_* variables pass through.
pl_run() {
    pl_rc=0
    env PATH="$pl_dir/bin:$PATH" HOME="$pl_dir/home" CLAUDE_CONFIG_DIR="$pl_dir/claude" STUB_DIR="$pl_dir/stub" \
        bash "$pl_dir/repo/.devcontainer/scripts/plugins.sh" > "$pl_dir/out" 2> "$pl_dir/err" || pl_rc=$?
    pl_err=$(cat "$pl_dir/err")
}

# pl_calls_have <line>: a claude call equal to the whole line was made.
pl_calls_have() { grep -qxF -- "$1" "$pl_dir/stub/calls"; }

# pl_installed_codeo_at <ref> [repo]: codeo is installed with its marketplace pinned to the ref, from the repo.
pl_installed_codeo_at() {
    echo 'codeo@codeo' >> "$pl_dir/stub/installed"
    mkdir -p "$pl_dir/claude/plugins/marketplaces/codeo"
    jq -n --arg r "$1" --arg p "${2:-kbajpai/codeo}" --arg loc "$pl_dir/claude/plugins/marketplaces/codeo" \
        '{codeo: {source: {repo: $p, ref: $r}, installLocation: $loc}}' > "$pl_dir/claude/plugins/known_marketplaces.json"
}

pl_pin='{"repo":"kbajpai/codeo","ref":"v1.0.3","sha":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}'

plugins_fresh_machine_installs_both() {
    pl_setup fresh "$pl_pin" || return 0
    pl_run
    ((pl_rc == 0)) || fail "exit $pl_rc, stderr: $pl_err"
    pl_calls_have "plugin marketplace add obra/superpowers@$pl_sp_tag" || fail 'no pinned marketplace add for superpowers'
    pl_calls_have 'plugin install superpowers@superpowers-dev --scope user' || fail 'no install of superpowers'
    pl_calls_have 'plugin marketplace add kbajpai/codeo@v1.0.3' || fail 'no marketplace add for codeo at the pin'
    pl_calls_have 'plugin install codeo@codeo --scope user' || fail 'no install of codeo'
}

plugins_rerun_changes_nothing() {
    local extra
    pl_setup rerun "$pl_pin" || return 0
    pl_run
    ((pl_rc == 0)) || fail "first run exit $pl_rc, stderr: $pl_err"
    : > "$pl_dir/stub/calls"
    pl_run
    ((pl_rc == 0)) || fail "second run exit $pl_rc, stderr: $pl_err"
    extra=$(grep -vxF 'plugin list' "$pl_dir/stub/calls" || true)
    [[ -z $extra ]] || fail "second run made calls other than plugin list: $extra"
    grep -q 'plugin list' "$pl_dir/stub/calls" || fail 'second run never asked what is installed'
}

plugins_ref_change_reinstalls_codeo() {
    local removed added
    pl_setup refchange "$pl_pin" || return 0
    echo 'superpowers@superpowers-marketplace' >> "$pl_dir/stub/installed"
    pl_installed_codeo_at v1.0.2
    pl_run
    ((pl_rc == 0)) || fail "exit $pl_rc, stderr: $pl_err"
    removed=$(grep -nxF 'plugin marketplace remove codeo' "$pl_dir/stub/calls" | head -n1 | cut -d: -f1 || true)
    added=$(grep -nxF 'plugin marketplace add kbajpai/codeo@v1.0.3' "$pl_dir/stub/calls" | head -n1 | cut -d: -f1 || true)
    [[ -n $removed ]] || fail 'no marketplace remove codeo'
    [[ -n $added ]] || fail 'no marketplace add at the new ref'
    if [[ -n $removed && -n $added ]] && ((removed >= added)); then
        fail 'marketplace remove did not come before the add'
    fi
    pl_calls_have 'plugin install codeo@codeo --scope user' || fail 'codeo was not reinstalled'
    ! pl_calls_have 'plugin install superpowers@superpowers-marketplace --scope user' || fail 'superpowers was reinstalled'
}

plugins_repo_change_reinstalls_codeo() {
    local removed added
    pl_setup repochange "$pl_pin" || return 0
    echo 'superpowers@superpowers-marketplace' >> "$pl_dir/stub/installed"
    pl_installed_codeo_at v1.0.3 someone/codeo-fork
    pl_run
    ((pl_rc == 0)) || fail "exit $pl_rc, stderr: $pl_err"
    removed=$(grep -nxF 'plugin marketplace remove codeo' "$pl_dir/stub/calls" | head -n1 | cut -d: -f1 || true)
    added=$(grep -nxF 'plugin marketplace add kbajpai/codeo@v1.0.3' "$pl_dir/stub/calls" | head -n1 | cut -d: -f1 || true)
    [[ -n $removed ]] || fail 'no marketplace remove codeo'
    [[ -n $added ]] || fail 'no marketplace add from the pinned repo'
    if [[ -n $removed && -n $added ]] && ((removed >= added)); then
        fail 'marketplace remove did not come before the add'
    fi
    pl_calls_have 'plugin install codeo@codeo --scope user' || fail 'codeo was not reinstalled'
    ! pl_calls_have 'plugin install superpowers@superpowers-marketplace --scope user' || fail 'superpowers was reinstalled'
}

plugins_record_without_a_repo_is_not_reinstalled() {
    local extra
    pl_setup norepo "$pl_pin" || return 0
    printf '%s\n' 'superpowers@superpowers-dev' 'codeo@codeo' > "$pl_dir/stub/installed"
    mkdir -p "$pl_dir/claude/plugins/marketplaces/codeo"
    jq -n --arg loc "$pl_dir/claude/plugins/marketplaces/codeo" '{codeo: {source: {ref: "v1.0.3"}, installLocation: $loc}}' > "$pl_dir/claude/plugins/known_marketplaces.json"
    pl_run
    ((pl_rc == 0)) || fail "exit $pl_rc, stderr: $pl_err"
    extra=$(grep -vxF 'plugin list' "$pl_dir/stub/calls" || true)
    [[ -z $extra ]] || fail "a record without a repo caused calls other than plugin list: $extra"
}

plugins_pin_change_leaves_tracked_files_alone() {
    local dirty inside
    pl_setup tracked "$pl_pin" || return 0
    echo 'superpowers@superpowers-marketplace' >> "$pl_dir/stub/installed"
    pl_installed_codeo_at v1.0.2
    pl_run
    ((pl_rc == 0)) || fail "exit $pl_rc, stderr: $pl_err"
    pl_calls_have 'plugin marketplace remove codeo' || fail 'no marketplace remove codeo'
    dirty=$(git -C "$pl_dir/repo" status --porcelain)
    [[ -z $dirty ]] || fail "a tracked file changed: $dirty"
    inside=$(grep -E "^$pl_dir/repo(/|\$)" "$pl_dir/stub/pwds" || true)
    [[ -z $inside ]] || fail "claude ran inside the repository: $inside"
}

plugins_matches_whole_plugin_names() {
    pl_setup wholenames "$pl_pin" || return 0
    printf '%s\n' 'xcodeo@codeo-fork' 'superpowers-extra@superpowers-marketplace-x' > "$pl_dir/stub/installed"
    # The marketplace is already at the pin, so only the installed-plugin check decides.
    mkdir -p "$pl_dir/claude/plugins/marketplaces/codeo"
    jq -n --arg loc "$pl_dir/claude/plugins/marketplaces/codeo" '{codeo: {source: {ref: "v1.0.3"}, installLocation: $loc}}' > "$pl_dir/claude/plugins/known_marketplaces.json"
    pl_run
    pl_calls_have 'plugin install codeo@codeo --scope user' || fail 'codeo@codeo-fork counted as codeo@codeo'
    pl_calls_have 'plugin install superpowers@superpowers-dev --scope user' \
        || fail 'a longer plugin name counted as superpowers'
}

plugins_offline_keeps_codeo() {
    pl_setup offline "$pl_pin" || return 0
    echo 'superpowers@superpowers-marketplace' >> "$pl_dir/stub/installed"
    pl_installed_codeo_at v1.0.2
    STUB_LS_REMOTE_RC=2 pl_run
    ((pl_rc == 1)) || fail "exit $pl_rc, wanted 1"
    grep -q 'v1.0.2' <<<"$pl_err" || fail "stderr does not name v1.0.2: $pl_err"
    grep -q 'stays' <<<"$pl_err" || fail "stderr does not say codeo stays: $pl_err"
    if grep -q 'marketplace remove' "$pl_dir/stub/calls"; then
        fail 'marketplace remove ran while offline'
    fi
    grep -qxF 'codeo@codeo' "$pl_dir/stub/installed" || fail 'codeo is no longer installed'
}

plugins_no_pin_fails() {
    pl_setup nopin none || return 0
    pl_run
    ((pl_rc == 1)) || fail "exit $pl_rc, wanted 1"
    grep -qF '.codeo/config.json has no plugin.repo and plugin.ref' <<<"$pl_err" \
        || fail "stderr does not explain the missing pin: $pl_err"
}

plugins_large_plugin_list_does_not_break_the_pipe() {
    pl_setup big "$pl_pin" || return 0
    printf '%s\n' 'superpowers@superpowers-dev' 'codeo@codeo' > "$pl_dir/stub/installed"
    mkdir -p "$pl_dir/claude/plugins/marketplaces/codeo"
    jq -n --arg loc "$pl_dir/claude/plugins/marketplaces/codeo" '{codeo: {source: {ref: "v1.0.3"}, installLocation: $loc}}' > "$pl_dir/claude/plugins/known_marketplaces.json"
    STUB_BIG_LIST=1 pl_run
    ((pl_rc == 0)) || fail "exit $pl_rc, stderr: $pl_err"
    if grep -q 'marketplace add' "$pl_dir/stub/calls"; then
        fail 'a plugin that was in the list was installed again'
    fi
}

# pl_refused <repo@ref> <reason-fragment>: the run exited 1 with the refusal line, codeo was not touched and
# superpowers was installed.
pl_refused() {
    ((pl_rc == 1)) || fail "exit $pl_rc, wanted 1, stderr: $pl_err"
    if [[ -n $1 ]]; then
        grep -qF "plugins: refusing $1: " <<<"$pl_err" || fail "no refusal line for $1: $pl_err"
    else
        grep -qF "plugins: refusing: " <<<"$pl_err" || fail "no refusal line: $pl_err"
    fi
    grep -qF -- "$2" <<<"$pl_err" || fail "refusal does not say '$2': $pl_err"
    ! pl_calls_have 'plugin install codeo@codeo --scope user' || fail 'codeo was installed'
    ! grep -q 'marketplace remove' "$pl_dir/stub/calls" || fail 'codeo was removed'
}

plugins_refuses_a_repo_the_base_does_not_allow() {
    pl_setup notallowed "{\"repo\":\"evil/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
    echo "{\"plugin\":{\"repo\":\"evil/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\",\"allow\":[\"kbajpai/codeo\"]}}" > "$pl_dir/stub/base_config"
    pl_run
    pl_refused 'evil/codeo@v1.0.3' 'plugin.allow'
}

plugins_refuses_a_repo_the_branch_added_to_its_own_allow_list() {
    # Working-tree .codeo/config.json is ignored completely: origin/<base>:.codeo/config.json governs the pin.
    pl_setup selfallow "{\"repo\":\"evil/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_b\",\"allow\":[\"evil/codeo\"]}" || return 0
    echo "{\"plugin\":{\"repo\":\"kbajpai/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\",\"allow\":[\"kbajpai/codeo\"]}}" > "$pl_dir/stub/base_config"
    pl_run
    ((pl_rc == 0)) || fail "expected base-branch pin to install: exit $pl_rc, stderr: $pl_err"
    pl_calls_have 'plugin marketplace add kbajpai/codeo@v1.0.3' || fail "did not install base pin: $(cat "$pl_dir/stub/calls")"
    ! grep -q 'evil/codeo' "$pl_dir/stub/calls" || fail "working-tree evil/codeo leaked into claude calls"
}

plugins_refuses_a_ref_that_is_not_a_tag() {
    local r
    for r in main v1.0 v1.0.3-rc1 abc123 "${pl_sha_a:0:39}" "${pl_sha_a}a"; do
        pl_setup badref "{\"repo\":\"kbajpai/codeo\",\"ref\":\"$r\",\"sha\":\"$pl_sha_a\"}" || return 0
        pl_run
        pl_refused "kbajpai/codeo@$r" 'plugin.ref must be a vN.N.N tag'
    done
}

plugins_refuses_when_the_base_config_is_unreadable() {
    pl_setup unreadable "$pl_pin" || return 0
    rm "$pl_dir/stub/base_config"
    pl_run
    pl_refused '' 'could not be read'
    pl_setup badjson "$pl_pin" || return 0
    echo 'not json' > "$pl_dir/stub/base_config"
    pl_run
    pl_refused '' 'could not be read'
}

plugins_refuses_a_tag_that_moved_off_plugin_sha() {
    pl_setup moved "{\"repo\":\"kbajpai/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
    printf '%s\trefs/tags/v1.0.3\n' "$pl_sha_b" > "$pl_dir/stub/tags"
    pl_run
    pl_refused 'kbajpai/codeo@v1.0.3' 'plugin.sha'
    pl_setup untagged "{\"repo\":\"kbajpai/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
    : > "$pl_dir/stub/tags"
    pl_run
    pl_refused 'kbajpai/codeo@v1.0.3' 'plugin.sha'
}

plugins_pins_an_annotated_tag_by_its_commit() {
    # Annotated tag: refs/tags/v1.0.3 is the tag object (sha_b), the peeled line is the commit (sha_a).
    pl_setup annotated "{\"repo\":\"kbajpai/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
    printf '%s\trefs/tags/v1.0.3\n%s\trefs/tags/v1.0.3^{}\n' "$pl_sha_b" "$pl_sha_a" > "$pl_dir/stub/tags"
    pl_run
    ((pl_rc == 0)) || fail "annotated tag, commit sha: exit $pl_rc, stderr: $pl_err"
    pl_calls_have 'plugin install codeo@codeo --scope user' || fail 'codeo was not installed'
    pl_setup tagobject "{\"repo\":\"kbajpai/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_b\"}" || return 0
    printf '%s\trefs/tags/v1.0.3\n%s\trefs/tags/v1.0.3^{}\n' "$pl_sha_b" "$pl_sha_a" > "$pl_dir/stub/tags"
    pl_run
    pl_refused 'kbajpai/codeo@v1.0.3' 'does not resolve to plugin.sha'
}

plugins_says_so_when_the_tag_cannot_be_looked_up() {
    pl_setup offline_lookup "{\"repo\":\"kbajpai/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
    STUB_LS_REMOTE_RC=2 pl_run
    pl_refused 'kbajpai/codeo@v1.0.3' 'could not be looked up'
}

plugins_refuses_a_commit_ref() {
    pl_setup hexref "{\"repo\":\"kbajpai/codeo\",\"ref\":\"$pl_sha_a\",\"sha\":\"$pl_sha_a\"}" || return 0
    echo "{\"plugin\":{\"repo\":\"kbajpai/codeo\",\"ref\":\"$pl_sha_a\",\"sha\":\"$pl_sha_a\",\"allow\":[\"kbajpai/codeo\"]}}" > "$pl_dir/stub/base_config"
    echo 'superpowers@superpowers-dev' >> "$pl_dir/stub/installed"
    pl_installed_codeo_at v1.0.2
    STUB_LS_REMOTE_RC=2 pl_run
    pl_refused "kbajpai/codeo@$pl_sha_a" 'plugin.ref must be a vN.N.N tag'
    ! grep -q marketplace "$pl_dir/stub/calls" || fail "a commit pin reached marketplace: $(cat "$pl_dir/stub/calls")"
}

# pl_order_line <regex>: the 1-based position in the shared call log of the first matching line; 0 when none.
pl_order_line() { grep -nE -m1 -- "$1" "$pl_dir/stub/order" | cut -d: -f1 | grep . || echo 0; }

plugins_sets_up_git_auth_before_the_first_fetch() {
    local setup ls_remote add
    pl_setup gitauth "{\"repo\":\"kbajpai/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
    printf '%s\trefs/tags/v1.0.3\n' "$pl_sha_a" > "$pl_dir/stub/tags"
    STUB_GH_LOGGED_IN=1 pl_run
    ((pl_rc == 0)) || fail "exit $pl_rc, stderr: $pl_err"
    grep -qxF 'auth setup-git --hostname github.com' "$pl_dir/stub/gh-calls" || fail "gh auth setup-git was not run: $(cat "$pl_dir/stub/gh-calls")"
    setup=$(pl_order_line '^gh auth setup-git --hostname github.com$')
    ls_remote=$(pl_order_line '^git .*ls-remote')
    add=$(pl_order_line '^claude plugin marketplace add')
    ((setup > 0 && ls_remote > 0 && add > 0)) || fail "missing calls: $(cat "$pl_dir/stub/order")"
    ((setup < ls_remote && setup < add)) || fail "setup-git did not come first: $(cat "$pl_dir/stub/order")"
    [[ $(sed -n 1,2p "$pl_dir/stub/order") == $'gh auth status --hostname github.com\ngh auth setup-git --hostname github.com' ]] \
        || fail "a call preceded the git auth setup: $(cat "$pl_dir/stub/order")"
}

plugins_skips_setup_when_gh_is_not_logged_in() {
    pl_setup gh_out "$pl_pin" || return 0
    pl_run
    ((pl_rc == 0)) || fail "exit $pl_rc, stderr: $pl_err"
    ! grep -q 'setup-git' "$pl_dir/stub/gh-calls" || fail 'setup-git ran without a login'
    pl_calls_have 'plugin install codeo@codeo --scope user' || fail 'the run did not continue to install codeo'
}

plugins_opt_out_never_calls_gh() {
    local v
    for v in 1 yes; do
        pl_setup "gh_optout_$v" "$pl_pin" || return 0
        CODEO_NO_GH_AUTH=$v STUB_GH_LOGGED_IN=1 pl_run
        ((pl_rc == 0)) || fail "$v: exit $pl_rc, stderr: $pl_err"
        [[ ! -s $pl_dir/stub/gh-calls ]] || fail "$v: gh was called: $(cat "$pl_dir/stub/gh-calls")"
        pl_calls_have 'plugin install codeo@codeo --scope user' || fail "$v: the run did not continue to install codeo"
    done
    # 0 is not an opt-out, and neither is the variable unset.
    pl_setup gh_optout_zero "$pl_pin" || return 0
    CODEO_NO_GH_AUTH=0 STUB_GH_LOGGED_IN=1 pl_run
    grep -qxF 'auth setup-git --hostname github.com' "$pl_dir/stub/gh-calls" || fail "0: setup-git was not run: $(cat "$pl_dir/stub/gh-calls")"
    pl_setup gh_optout_unset "$pl_pin" || return 0
    STUB_GH_LOGGED_IN=1 pl_run
    grep -qxF 'auth setup-git --hostname github.com' "$pl_dir/stub/gh-calls" || fail "unset: setup-git was not run: $(cat "$pl_dir/stub/gh-calls")"
}

plugins_survives_a_failing_setup_git() {
    pl_setup gh_fails "$pl_pin" || return 0
    STUB_GH_LOGGED_IN=1 STUB_GH_SETUP_RC=1 pl_run
    ((pl_rc == 0)) || fail "exit $pl_rc, stderr: $pl_err"
    grep -qxF 'auth setup-git --hostname github.com' "$pl_dir/stub/gh-calls" || fail 'setup-git was not attempted'
    pl_calls_have 'plugin install codeo@codeo --scope user' || fail 'the run did not continue to install codeo'
}

plugins_accepts_the_allowed_pin_and_a_matching_sha() {
    pl_setup matching "{\"repo\":\"kbajpai/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
    printf '%s\trefs/tags/v1.0.3\n' "$pl_sha_a" > "$pl_dir/stub/tags"
    STUB_NO_ORIGIN_HEAD=1 STUB_BASE=trunk pl_run
    ((pl_rc == 0)) || fail "exit $pl_rc, stderr: $pl_err"
    pl_calls_have 'plugin install codeo@codeo --scope user' || fail 'codeo was not installed'
    grep -qxF 'fetch -q origin trunk' "$pl_dir/stub/fetches" || fail "base branch not fetched: $(cat "$pl_dir/stub/fetches")"
    # An annotated tag lists the tag object, then the commit as ^{}.
    pl_setup peeled "{\"repo\":\"kbajpai/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
    printf '%s\trefs/tags/v1.0.3\n%s\trefs/tags/v1.0.3^{}\n' "$pl_sha_b" "$pl_sha_a" > "$pl_dir/stub/tags"
    pl_run
    ((pl_rc == 0)) || fail "peeled: exit $pl_rc, stderr: $pl_err"
}

# The rule plugins.sh applies is written a second time in scripts/doctor.sh (plugin-allow); tests/doctor-3.test.sh runs
# every row of this same table against doctor, so the two cannot drift.
plugins_gives_the_verdicts_in_the_shared_table() {
    local prepo ref base verdict rsha base_built n=0
    while IFS=$'\t' read -r prepo ref base verdict rsha; do
        [[ -n $prepo && $prepo != '#'* ]] || continue
        n=$((n + 1))
        pl_setup "row$n" "$pl_pin" || return 0
        if jq -e 'type == "object" and (.plugin | type == "object")' <<<"$base" >/dev/null 2>&1; then
            base_built=$(jq -c --arg r "$prepo" --arg f "$ref" --arg s "${rsha:-}" '
                .plugin |= (
                    (if (has("allow") | not) and has("repo") and .repo != $r then .allow = [.repo] else . end)
                    | .repo = $r | .ref = $f
                    | (if $s == "" then del(.sha) elif $s == "\"\"" then .sha = "" else .sha = $s end)
                )' <<<"$base")
        else
            base_built=$base
        fi
        printf '%s\n' "$base_built" > "$pl_dir/stub/base_config"
        if [[ -n ${rsha:-} && $rsha != '""' ]]; then
            printf '%s\trefs/tags/%s\n' "$rsha" "$ref" > "$pl_dir/stub/tags"
        else
            : > "$pl_dir/stub/tags"
        fi
        STUB_HEAD="${rsha:-$pl_sha_a}" pl_run
        if [[ $verdict == ok ]]; then
            ((pl_rc == 0)) || fail "row '$prepo $ref $base' should install: exit $pl_rc, $pl_err"
        else
            ((pl_rc == 1)) || fail "row '$prepo $ref $base' should be refused: exit $pl_rc"
            ! pl_calls_have 'plugin install codeo@codeo --scope user' || fail "row '$prepo $ref $base' installed codeo"
        fi
    done < "$repo/tests/plugin-allow.tsv"
    ((n >= 20)) || fail "the table has only $n rows"
}

plugins_refuses_a_repo_with_an_embedded_newline() {
    pl_setup newline "{\"repo\":\"a/b\nc/d\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
    echo "{\"plugin\":{\"repo\":\"a/b\nc/d\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\",\"allow\":[\"a/b\",\"c/d\"]}}" > "$pl_dir/stub/base_config"
    pl_run
    pl_refused 'a/b?c/d@v1.0.3' 'plugin.repo must be owner/name'
}

plugins_refuses_a_repo_that_is_not_owner_slash_name() {
    local r
    for r in 'kbajpai' 'a/b/c' 'a b/c' '../x' 'a/b;x'; do
        pl_setup badrepo "{\"repo\":\"$r\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
        echo "{\"plugin\":{\"repo\":\"$r\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}}" > "$pl_dir/stub/base_config"
        pl_run
        pl_refused "$r@v1.0.3" 'plugin.repo must be owner/name'
    done
}

plugins_refuses_when_the_fetch_fails() {
    pl_setup fetchfails "$pl_pin" || return 0
    STUB_FETCH_RC=1 pl_run
    pl_refused '' 'the default branch could not be fetched'
}

plugins_still_installs_superpowers_when_codeo_is_refused() {
    pl_setup superrefused "{\"repo\":\"evil/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
    echo "{\"plugin\":{\"repo\":\"evil/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\",\"allow\":[\"kbajpai/codeo\"]}}" > "$pl_dir/stub/base_config"
    pl_run
    pl_refused 'evil/codeo@v1.0.3' 'plugin.allow'
    grep -qxF 'superpowers@superpowers-dev' "$pl_dir/stub/installed" || fail 'superpowers was not installed'
}

plugins_refuses_when_plugin_sha_is_missing() {
    pl_setup nosha '{"repo":"kbajpai/codeo","ref":"v1.0.3"}' || return 0
    pl_run
    pl_refused 'kbajpai/codeo@v1.0.3' 'plugin.sha is required'
}

plugins_verifies_claude_marketplace_commit_after_add() {
    # Remote ls-remote matches plugin.sha, but the cloned marketplace HEAD does not (TOCTOU tag swap): must refuse & remove marketplace.
    pl_setup toctou "$pl_pin" || return 0
    STUB_MP_HEAD=$pl_sha_b pl_run
    ((pl_rc == 1)) || fail "exit $pl_rc, wanted 1, stderr: $pl_err"
    grep -qF "installed marketplace commit '$pl_sha_b' does not match plugin.sha" <<<"$pl_err" || fail "stderr: $pl_err"
    ! pl_calls_have 'plugin install codeo@codeo --scope user' || fail 'codeo was installed despite marketplace HEAD mismatch'
    [[ $(grep -cxF 'plugin marketplace remove codeo' "$pl_dir/stub/calls") -ge 2 ]] || fail "did not clean up mismatched marketplace: $(cat "$pl_dir/stub/calls")"
}

plugins_refuses_superpowers_sha_mismatch() {
    pl_setup spsha "$pl_pin" || return 0
    STUB_SP_LS_SHA=$pl_sha_b pl_run
    ((pl_rc == 1)) || fail "ls-remote mismatch: exit $pl_rc, wanted 1"
    grep -qF 'superpowers is not installed' <<<"$pl_err" || fail "stderr: $pl_err"
    ! pl_calls_have 'plugin install superpowers@superpowers-dev --scope user' || fail 'superpowers installed on ls-remote mismatch'
    pl_setup sphead "$pl_pin" || return 0
    STUB_SP_HEAD=$pl_sha_b pl_run
    ((pl_rc == 1)) || fail "marketplace HEAD mismatch: exit $pl_rc, wanted 1"
    ! pl_calls_have 'plugin install superpowers@superpowers-dev --scope user' || fail 'superpowers installed on marketplace HEAD mismatch'
}

# pl_agy_setup <name> <config-plugin-json>: pl_setup, plus a stub agy and a tools folder that is, with the
# stubs, the whole PATH of pl_agy_run, so no claude can be found. Sets pl_plugins, agy's plugin folder.
# `agy plugin install <url>` (superpowers) is played here; everything else goes to the fixture stub.
pl_agy_setup() {
    local t
    pl_setup "$1" "$2" || return 1
    rm "$pl_dir/bin/claude"
    mkdir -p "$pl_dir/tools" "$pl_dir/tmp"
    for t in bash env jq timeout mktemp rm cat cp mkdir dirname; do ln -s "$(command -v "$t")" "$pl_dir/tools/$t"; done
    cp "$repo/tests/fixtures/agy/stub-agy-plugin.sh" "$pl_dir/stub/agy-plugin.sh"
    cat > "$pl_dir/bin/agy" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-} ${2:-}" == "plugin install" && ${3:-} == https://* ]]; then
    printf '%s\n' "$*" >> "$STUB_AGY_LOG"
    mkdir -p "$CODEO_AGY_PLUGINS_DIR/${3##*/}"
    printf '{"name":"%s","version":"1.0.0"}\n' "${3##*/}" > "$CODEO_AGY_PLUGINS_DIR/${3##*/}/plugin.json"
    exit 0
fi
exec bash "$STUB_DIR/agy-plugin.sh" "$@"
STUB
    chmod +x "$pl_dir/bin/agy"
    : > "$pl_dir/stub/agy-calls"
    pl_plugins="$pl_dir/home/.gemini/config/plugins"
}

# pl_agy_run: pl_run under CODEO_HOST_MODE=agy with no claude on PATH.
pl_agy_run() {
    pl_rc=0
    env PATH="$pl_dir/bin:$pl_dir/tools" HOME="$pl_dir/home" TMPDIR="$pl_dir/tmp" STUB_DIR="$pl_dir/stub" \
        CODEO_HOST_MODE=agy CODEO_AGY_PLUGINS_DIR="$pl_dir/home/.gemini/config/plugins" STUB_AGY_LOG="$pl_dir/stub/agy-calls" \
        bash "$pl_dir/repo/.devcontainer/scripts/plugins.sh" > "$pl_dir/out" 2> "$pl_dir/err" || pl_rc=$?
    pl_err=$(cat "$pl_dir/err")
}

# pl_agy_has_codeo <version> <marker>: the installed codeo is at the version and records the pin.
pl_agy_has_codeo() {
    local v m
    v=$(jq -r .version "$pl_plugins/codeo/plugin.json" 2>/dev/null || true)
    m=$(cat "$pl_plugins/codeo/.codeo-pin" 2>/dev/null || true)
    [[ $v == "$1" ]] || fail "installed codeo is '$v', wanted $1"
    [[ $m == "$2" ]] || fail "marker is '$m', wanted '$2'"
}

# pl_agy_preinstall <version> <marker>: a codeo already installed in agy.
pl_agy_preinstall() {
    mkdir -p "$pl_plugins/codeo" "$pl_plugins/superpowers"
    printf '{"name":"codeo","version":"%s"}\n' "$1" > "$pl_plugins/codeo/plugin.json"
    printf '%s\n' "$2" > "$pl_plugins/codeo/.codeo-pin"
}

plugins_agy_installs_without_claude() {
    pl_agy_setup agyfresh "$pl_pin" || return 0
    pl_agy_run
    ((pl_rc == 0)) || fail "exit $pl_rc, stderr: $pl_err"
    grep -qxF 'plugins: superpowers, codeo v1.0.3' "$pl_dir/out" || fail "no summary line: $(cat "$pl_dir/out")"
    grep -qE '^git clone .*--depth 1 --branch '"$pl_sp_tag"' https://github\.com/obra/superpowers ' "$pl_dir/stub/order" \
        || fail "no pinned clone of superpowers: $(cat "$pl_dir/stub/order")"
    [[ -d $pl_plugins/superpowers ]] || fail 'superpowers was not installed in agy'
    pl_agy_has_codeo 1.0.3 "kbajpai/codeo v1.0.3 $pl_sha_a"
    grep -qE '^git clone .*--depth 1 --branch v1\.0\.3 https://github\.com/kbajpai/codeo ' "$pl_dir/stub/order" \
        || fail "no shallow clone of the tag: $(cat "$pl_dir/stub/order")"
    [[ -z $(ls -A "$pl_dir/tmp") ]] || fail "the clone was left behind: $(ls -A "$pl_dir/tmp")"
}

plugins_agy_rerun_changes_nothing() {
    pl_agy_setup agyrerun "$pl_pin" || return 0
    pl_agy_run
    ((pl_rc == 0)) || fail "first run exit $pl_rc, stderr: $pl_err"
    : > "$pl_dir/stub/agy-calls"
    : > "$pl_dir/stub/order"
    pl_agy_run
    ((pl_rc == 0)) || fail "second run exit $pl_rc, stderr: $pl_err"
    [[ ! -s $pl_dir/stub/agy-calls ]] || fail "second run called agy: $(cat "$pl_dir/stub/agy-calls")"
    ! grep -q '^git clone' "$pl_dir/stub/order" || fail 'second run cloned'
}

plugins_agy_pin_change_replaces_codeo() {
    local ref
    pl_agy_setup agypin "$pl_pin" || return 0
    pl_agy_preinstall 1.0.2 "kbajpai/codeo v1.0.2 $pl_sha_a"
    # An upgrade, then a downgrade: the last run's pin is what is installed.
    for ref in v1.0.3 v1.0.1; do
        printf '{"codename":"x","plugin":{"repo":"kbajpai/codeo","ref":"%s","sha":"%s"}}\n' "$ref" "$pl_sha_a" > "$pl_dir/stub/base_config"
        printf '%s\trefs/tags/%s\n' "$pl_sha_a" "$ref" > "$pl_dir/stub/tags"
        : > "$pl_dir/stub/agy-calls"
        pl_agy_run
        ((pl_rc == 0)) || fail "$ref: exit $pl_rc, stderr: $pl_err"
        pl_agy_has_codeo "${ref#v}" "kbajpai/codeo $ref $pl_sha_a"
        ! grep -q '^plugin uninstall' "$pl_dir/stub/agy-calls" || fail "$ref: uninstalled before installing"
        ! grep -q superpowers "$pl_dir/stub/agy-calls" || fail "$ref: superpowers was reinstalled"
    done
}

plugins_agy_repo_change_reinstalls() {
    pl_agy_setup agyrepo "$pl_pin" || return 0
    pl_agy_preinstall 1.0.3 "someone/codeo-fork v1.0.3 $pl_sha_a"
    pl_agy_run
    ((pl_rc == 0)) || fail "exit $pl_rc, stderr: $pl_err"
    grep -qE '^git clone .* https://github\.com/kbajpai/codeo ' "$pl_dir/stub/order" || fail 'the pinned repo was not cloned'
    pl_agy_has_codeo 1.0.3 "kbajpai/codeo v1.0.3 $pl_sha_a"
}

plugins_agy_failed_install_keeps_codeo() {
    pl_agy_setup agyfail "$pl_pin" || return 0
    pl_agy_preinstall 1.0.2 "kbajpai/codeo v1.0.2 $pl_sha_a"
    STUB_AGY_FAIL=install pl_agy_run
    ((pl_rc == 1)) || fail "exit $pl_rc, wanted 1; stderr: $pl_err"
    pl_agy_has_codeo 1.0.2 "kbajpai/codeo v1.0.2 $pl_sha_a"
    grep -qF 'codeo is not installed at v1.0.3' <<<"$pl_err" || fail "stderr does not report the failure: $pl_err"
}

# pl_agy_untouched: exit 1, the v1.0.2 codeo is still installed and agy was asked to change nothing.
pl_agy_untouched() {
    ((pl_rc == 1)) || fail "exit $pl_rc, wanted 1; stderr: $pl_err"
    pl_agy_has_codeo 1.0.2 "kbajpai/codeo v1.0.2 $pl_sha_a"
    [[ ! -s $pl_dir/stub/agy-calls ]] || fail "agy was called: $(cat "$pl_dir/stub/agy-calls")"
}

plugins_agy_offline_keeps_codeo() {
    pl_agy_setup agyoffline "$pl_pin" || return 0
    pl_agy_preinstall 1.0.2 "kbajpai/codeo v1.0.2 $pl_sha_a"
    STUB_CLONE_RC=128 pl_agy_run
    pl_agy_untouched
    grep -qF 'codeo stays at v1.0.2' <<<"$pl_err" || fail "stderr does not say codeo stays: $pl_err"
    [[ -z $(ls -A "$pl_dir/tmp") ]] || fail "the clone folder was left behind: $(ls -A "$pl_dir/tmp")"
    grep -qF 'then re-run CODEO_HOST_MODE=agy bash .devcontainer/scripts/plugins.sh' <<<"$pl_err" || fail "retry command: $pl_err"
}

plugins_agy_refuses_a_repo_the_base_does_not_allow() {
    pl_agy_setup agyrefused "{\"repo\":\"evil/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
    echo "{\"plugin\":{\"repo\":\"evil/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\",\"allow\":[\"kbajpai/codeo\"]}}" > "$pl_dir/stub/base_config"
    pl_agy_preinstall 1.0.2 "kbajpai/codeo v1.0.2 $pl_sha_a"
    pl_agy_run
    pl_agy_untouched
    grep -qF 'plugins: refusing evil/codeo@v1.0.3: evil/codeo is not in plugin.allow' <<<"$pl_err" || fail "no refusal: $pl_err"
    ! grep -q '^git clone' "$pl_dir/stub/order" || fail 'a refused repo was cloned'
}

# The tag resolves to plugin.sha when looked up, but the clone's HEAD is another commit.
plugins_agy_sha_mismatch_installs_nothing() {
    pl_agy_setup agysha "{\"repo\":\"kbajpai/codeo\",\"ref\":\"v1.0.3\",\"sha\":\"$pl_sha_a\"}" || return 0
    printf '%s\trefs/tags/v1.0.3\n' "$pl_sha_a" > "$pl_dir/stub/tags"
    pl_agy_preinstall 1.0.2 "kbajpai/codeo v1.0.2 $pl_sha_a"
    STUB_HEAD=$pl_sha_b pl_agy_run
    pl_agy_untouched
    grep -qF 'plugin.sha' <<<"$pl_err" || fail "stderr does not name plugin.sha: $pl_err"
    STUB_HEAD=$pl_sha_a pl_agy_run
    ((pl_rc == 0)) || fail "matching HEAD: exit $pl_rc, stderr: $pl_err"
    pl_agy_has_codeo 1.0.3 "kbajpai/codeo v1.0.3 $pl_sha_a"
}

# A branch named like the tag wins `git clone --branch`: the clone's HEAD is then not the tag's commit.
plugins_agy_branch_named_like_the_tag_installs_nothing() {
    local tag
    pl_agy_setup agybranch "$pl_pin" || return 0
    pl_agy_preinstall 1.0.2 "kbajpai/codeo v1.0.2 $pl_sha_a"
    for tag in "$pl_sha_b" none; do
        STUB_HEAD=$pl_sha_a STUB_TAG_HEAD=$tag pl_agy_run
        pl_agy_untouched
        grep -qF 'plugins: refusing kbajpai/codeo@v1.0.3: the clone of v1.0.3 is not at the tag v1.0.3' <<<"$pl_err" \
            || fail "tag $tag: no refusal: $pl_err"
    done
}

# An installed codeo with no .codeo-pin has no known version: Claude's marketplace record is not agy's.
plugins_agy_unmarked_codeo_does_not_report_claudes_version() {
    pl_agy_setup agyunmarked "$pl_pin" || return 0
    pl_agy_preinstall 1.0.2 "kbajpai/codeo v1.0.2 $pl_sha_a"
    rm "$pl_plugins/codeo/.codeo-pin"
    jq -n '{codeo: {source: {repo: "kbajpai/codeo", ref: "v9.9.9"}}}' > "$pl_dir/claude/plugins/known_marketplaces.json"
    CLAUDE_CONFIG_DIR="$pl_dir/claude" STUB_CLONE_RC=128 pl_agy_run
    ((pl_rc == 1)) || fail "exit $pl_rc, wanted 1; stderr: $pl_err"
    grep -qF 'codeo stays at its current version' <<<"$pl_err" || fail "stderr names another version: $pl_err"
}

# ds_setup <name>: a scratch git repo holding devcontainer-start.sh and a stub plugins.sh, with stub gh,
# claude, sudo and stat first on PATH and an empty global git config. Sets ds_dir. `calls` logs every
# stubbed gh setup-git and sudo call. A case sets STUB_* variables before ds_run: STUB_GH_RC, STUB_GH_OUT,
# STUB_CLAUDE_RC, STUB_CLAUDE_OUT, STUB_PLUGINS_RC, STUB_PLUGINS_OUT and STUB_PLUGINS_ERR (printed by the stub plugins.sh), STUB_SETUP_GIT_RC, STUB_STAT_UID (default: the real uid), CODEO_MOUNTINFO,
# DS_AUTHOR_NAME and DS_AUTHOR_EMAIL (passed to the script as GIT_AUTHOR_NAME and GIT_AUTHOR_EMAIL; both are unset otherwise) and DS_GITCONFIG_WAIT
# (seconds the script may wait for the host ~/.gitconfig, as CODEO_GITCONFIG_WAIT; default 0). The host file of a case is $ds_dir/home/.gitconfig, the volume file $ds_dir/gitconfig.
ds_setup() {
    local name=$1
    [[ -n $pl_root ]] || pl_root=$(mktemp -d)
    ds_dir="$pl_root/ds-$name"
    mkdir -p "$ds_dir/codeo-home/.devcontainer/scripts" "$ds_dir/bin" "$ds_dir/home"
    DS_CODEO_ROOT=
    git -C "$ds_dir/codeo-home" init -q && git -C "$ds_dir/codeo-home" symbolic-ref HEAD refs/heads/main || { fail 'git init failed'; return 1; }
    cp "$repo/.devcontainer/scripts/devcontainer-start.sh" "$ds_dir/codeo-home/.devcontainer/scripts/devcontainer-start.sh" \
        || { fail 'devcontainer-start.sh is missing'; return 1; }
    cp "$repo/.devcontainer/scripts/window-title.sh" "$ds_dir/codeo-home/.devcontainer/scripts/window-title.sh" \
        || { fail 'window-title.sh is missing'; return 1; }
    cp "$repo/.devcontainer/scripts/container-name.sh" "$ds_dir/codeo-home/.devcontainer/scripts/container-name.sh" \
        || { fail 'container-name.sh is missing'; return 1; }
    mkdir -p "$ds_dir/codeo-home/.codeo"
    echo '{"codename":"codeo","baseBranch":"main"}' > "$ds_dir/codeo-home/.codeo/config.json"
    cp "$repo/.devcontainer/scripts/folder-check.sh" "$ds_dir/codeo-home/.devcontainer/scripts/folder-check.sh" \
        || { fail 'folder-check.sh is missing'; return 1; }
    cp "$repo/.devcontainer/scripts/image-check.sh" "$ds_dir/codeo-home/.devcontainer/scripts/image-check.sh" \
        || { fail 'image-check.sh is missing'; return 1; }
    cp "$repo/.devcontainer/scripts/codeo-root.sh" "$ds_dir/codeo-home/.devcontainer/scripts/codeo-root.sh" \
        || { fail 'codeo-root.sh is missing'; return 1; }
    cp "$repo/.devcontainer/scripts/host-mode.sh" "$ds_dir/codeo-home/.devcontainer/scripts/host-mode.sh" \
        || { fail 'host-mode.sh is missing'; return 1; }
    cat > "$ds_dir/codeo-home/.devcontainer/scripts/plugins.sh" <<'STUB'
#!/usr/bin/env bash
[[ -z ${STUB_PLUGINS_OUT:-} ]] || printf '%s\n' "$STUB_PLUGINS_OUT"
[[ -z ${STUB_PLUGINS_ERR:-} ]] || printf '%s\n' "$STUB_PLUGINS_ERR" >&2
exit "${STUB_PLUGINS_RC:-0}"
STUB
    : > "$ds_dir/calls"
    : > "$ds_dir/gitconfig"
    cat > "$ds_dir/bin/gh" <<'STUB'
#!/usr/bin/env bash
case "$1 $2" in
    "auth status") printf '%s\n' "${STUB_GH_OUT:-}"; exit "${STUB_GH_RC:-1}" ;;
    "auth setup-git") echo "gh auth setup-git" >> "$STUB_DIR/calls"; exit "${STUB_SETUP_GIT_RC:-0}" ;;
    *) echo "stub gh: unexpected: $*" >&2; exit 1 ;;
esac
STUB
    cat > "$ds_dir/bin/claude" <<'STUB'
#!/usr/bin/env bash
echo "$PWD" >> "$STUB_DIR/claude-pwds"
[[ -z ${STUB_CLAUDE_MARK:-} ]] || : > "$PWD/claude-was-here"
if [[ "$1 $2" == "auth status" ]]; then
    printf '%s' "${STUB_CLAUDE_OUT:-}"
    exit "${STUB_CLAUDE_RC:-1}"
fi
echo "stub claude: unexpected: $*" >&2; exit 1
STUB
    cat > "$ds_dir/bin/sudo" <<'STUB'
#!/usr/bin/env bash
echo "sudo $*" >> "$STUB_DIR/calls"
STUB
    cat > "$ds_dir/bin/stat" <<'STUB'
#!/usr/bin/env bash
# The settle-stamp query (%s %y) goes to the real stat; every other call is the ownership query.
case "$*" in
    *'%s %y'*)
        # With STUB_GROW_DIR set, each settle-stamp query first appends the next numbered piece to the host
        # gitconfig, so the file changes between polls with no timing involved.
        if [[ -n ${STUB_GROW_DIR:-} ]]; then
            n=$(cat "$STUB_DIR/grow-n" 2>/dev/null || echo 0)
            if [[ -f $STUB_GROW_DIR/$((n + 1)) ]]; then
                cat "$STUB_GROW_DIR/$((n + 1))" >> "$HOME/.gitconfig"
                echo $((n + 1)) > "$STUB_DIR/grow-n"
            fi
        fi
        exec /usr/bin/stat "$@" ;;
esac
echo "${STUB_STAT_UID:?}"
STUB
    chmod +x "$ds_dir/bin/gh" "$ds_dir/bin/claude" "$ds_dir/bin/sudo" "$ds_dir/bin/stat"
}

# ds_identity: give the scratch global git config a name and email.
ds_identity() { git config --file "$ds_dir/gitconfig" user.name Dev && git config --file "$ds_dir/gitconfig" user.email dev@example.com; }

# ds_run: run the scratch start script (through $DS_REPO when set, else the repo itself); sets ds_rc, ds_out and ds_err.
ds_run() {
    ds_rc=0
    env -u CODEO_HOST_MODE -u ANTIGRAVITY_AGENT -u ANTIGRAVITY_CONVERSATION_ID -u CODEO_AGY_PLUGINS_DIR \
        -u CLAUDE_CODE_OAUTH_TOKEN -u ANTHROPIC_API_KEY -u ANTHROPIC_BASE_URL -u CODEO_ROOT -u CODEO_IMAGE_DOCKERFILE_SHA256 -u CODEO_IMAGE_REF -u CODEO_CMD_MODE -u GIT_AUTHOR_NAME -u GIT_AUTHOR_EMAIL \
        ${DS_CODEO_ROOT:+CODEO_ROOT="$DS_CODEO_ROOT"} \
        CODEO_SANDBOX_MARK="$ds_dir/no-such-mark" ${DS_SET:+"$DS_SET"} ${DS_CMD_MODE:+CODEO_CMD_MODE=1} \
        ${DS_IMAGE_SHA:+CODEO_IMAGE_DOCKERFILE_SHA256="$DS_IMAGE_SHA"} ${DS_IMAGE_SHA:+CODEO_IMAGE_REF=abc1234} \
        ${DS_AUTHOR_NAME:+GIT_AUTHOR_NAME="$DS_AUTHOR_NAME"} ${DS_AUTHOR_EMAIL:+GIT_AUTHOR_EMAIL="$DS_AUTHOR_EMAIL"} \
        CODEO_GITCONFIG_WAIT="${DS_GITCONFIG_WAIT:-0}" \
        PATH="$ds_dir/bin:$PATH" HOME="$ds_dir/home" CLAUDE_CONFIG_DIR="$ds_dir/claude" GIT_CONFIG_GLOBAL="${DS_GITCONFIG:-$ds_dir/gitconfig}" GIT_CONFIG_NOSYSTEM=1 \
        STUB_DIR="$ds_dir" STUB_STAT_UID="${STUB_STAT_UID:-$(id -u)}" \
        ${CODEO_MOUNTINFO:+CODEO_MOUNTINFO="$CODEO_MOUNTINFO"} \
        bash "${DS_REPO:-$ds_dir/codeo-home}/.devcontainer/scripts/devcontainer-start.sh" > "$ds_dir/out" 2> "$ds_dir/err" || ds_rc=$?
    ds_out=$(cat "$ds_dir/out")
    ds_err=$(cat "$ds_dir/err")
}

# ds_todos <pattern>: how many TODO lines on stderr match the pattern.
ds_todos() { local n; n=$(grep -c "devcontainer-start: TODO.*$1" <<<"$ds_err" || true); echo "$n"; }

# ds_lock_stub: a stub plugin root at $ds_dir/plugin (set as DS_CODEO_ROOT) whose scripts/lock.sh logs its
# arguments to $ds_dir/lock-calls and, on a branch other than main, writes .codeo/active for issue 55 and
# prints the lock line; when .codeo/active exists it takes nothing, as the real lock.sh does. STUB_LOCK_OUT replaces that output and STUB_LOCK_RC is its exit status.
ds_lock_stub() {
    mkdir -p "$ds_dir/plugin/scripts"
    cat > "$ds_dir/plugin/scripts/lock.sh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$STUB_DIR/lock-calls"
branch=$(git branch --show-current)
if [[ -e .codeo/active ]]; then
    echo "lock already taken: .codeo/active"
elif [[ -n ${STUB_LOCK_OUT:-} ]]; then
    echo "$STUB_LOCK_OUT"
elif [[ $branch != main ]]; then
    printf 'issue:   55\nbranch:  %s\n' "$branch" > .codeo/active
    echo "lock: took the lock for #55 on $branch"
fi
exit "${STUB_LOCK_RC:-0}"
STUB
    : > "$ds_dir/lock-calls"
    DS_CODEO_ROOT="$ds_dir/plugin"
}
ds_lock_calls() { wc -l < "$ds_dir/lock-calls" | tr -d ' '; }
# ds_branch <name>: put the scratch clone on a new branch.
ds_branch() { git -C "$ds_dir/codeo-home" checkout -q -b "$1"; }
# ds_lock_ready: ds_run with everything else in order, so only lock and folder TODOs can appear.
ds_lock_ready() { ds_identity; STUB_GH_RC=0 STUB_GH_OUT="'project'" STUB_CLAUDE_RC=0 ds_run; }

start_takes_the_lock_on_an_issue_branch() {
    local n
    ds_setup lock || return 0
    ds_lock_stub; ds_branch feat/x
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ $(ds_lock_calls) == 1 ]] || fail "lock.sh was not called once: $(cat "$ds_dir/lock-calls")"
    [[ $(cat "$ds_dir/lock-calls") == 'take container' ]] || fail "wrong arguments: $(cat "$ds_dir/lock-calls")"
    grep -qxF 'lock: took the lock for #55 on feat/x' <<<"$ds_out" || fail "lock line not printed verbatim: $ds_out"
    grep -q '^issue: *55' "$ds_dir/codeo-home/.codeo/active" || fail "no lock written"
}

start_takes_no_lock_on_the_base_branch() {
    ds_setup lockbase || return 0
    ds_lock_stub
    ds_lock_ready
    [[ $(ds_lock_calls) == 0 ]] || fail "lock.sh was called on the base branch"
    [[ ! -e $ds_dir/codeo-home/.codeo/active ]] || fail "a lock was written on the base branch"
}

start_rerun_with_a_lock_does_not_take_another() {
    ds_setup lockrerun || return 0
    ds_lock_stub; ds_branch feat/x
    printf 'issue:   55\nbranch:  feat/x\n' > "$ds_dir/codeo-home/.codeo/active"
    mv "$ds_dir/codeo-home" "$ds_dir/codeo-55"
    DS_REPO="$ds_dir/codeo-55" ds_lock_ready
    [[ $(ds_lock_calls) == 0 ]] || fail "lock.sh was called although a lock is held"
    [[ -z $ds_err ]] || fail "stderr is not empty: $ds_err"
    [[ -s $ds_dir/codeo-55/.codeo/active ]] || fail "the held lock file was not kept"
}

start_empty_lock_file_is_removed_and_the_lock_taken() {
    ds_setup lockempty || return 0
    ds_lock_stub; ds_branch feat/x
    : > "$ds_dir/codeo-home/.codeo/active"
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ $(ds_lock_calls) == 1 && $(cat "$ds_dir/lock-calls") == 'take container' ]] || fail "lock.sh was not called once with take container: $(cat "$ds_dir/lock-calls")"
    grep -qxF 'devcontainer-start: .codeo/active was empty and held no lock: removed it' <<<"$ds_out" || fail "no removal line: $ds_out"
    grep -qxF 'lock: took the lock for #55 on feat/x' <<<"$ds_out" || fail "lock line not printed: $ds_out"
    grep -q '^issue: *55' "$ds_dir/codeo-home/.codeo/active" || fail "no lock written"
}

start_empty_lock_file_on_the_base_branch_is_removed() {
    ds_setup lockemptybase || return 0
    ds_lock_stub
    : > "$ds_dir/codeo-home/.codeo/active"
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    grep -qxF 'devcontainer-start: .codeo/active was empty and held no lock: removed it' <<<"$ds_out" || fail "no removal line: $ds_out"
    [[ ! -e $ds_dir/codeo-home/.codeo/active ]] || fail "the empty lock file is still there"
    [[ $(ds_lock_calls) == 0 ]] || fail "lock.sh was called on the base branch"
}

start_empty_lock_file_on_a_detached_head_is_removed_and_reported() {
    local n
    ds_setup lockemptydetached || return 0
    ds_lock_stub
    git -C "$ds_dir/codeo-home" -c user.name=T -c user.email=t@example.com commit -q --allow-empty -m c || { fail 'commit failed'; return 0; }
    git -C "$ds_dir/codeo-home" checkout -q --detach
    : > "$ds_dir/codeo-home/.codeo/active"
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    grep -qxF 'devcontainer-start: .codeo/active was empty and held no lock: removed it' <<<"$ds_out" || fail "no removal line: $ds_out"
    [[ ! -e $ds_dir/codeo-home/.codeo/active ]] || fail "the empty lock file is still there"
    n=$(ds_todos 'detached'); ((n == 1)) || fail "wanted one detached-HEAD TODO, got $n: $ds_err"
    [[ $(ds_lock_calls) == 0 ]] || fail "lock.sh was called on a detached HEAD"
}

start_empty_lock_file_that_cannot_be_removed_is_one_todo() {
    local n
    ds_setup lockstuck || return 0
    ds_lock_stub; ds_branch feat/x
    : > "$ds_dir/codeo-home/.codeo/active"
    mkdir -p "$ds_dir/bin"
    # Fails for .codeo/active; anything else goes to the real rm by its absolute path, so it cannot call itself.
    cat > "$ds_dir/bin/rm" <<'STUB'
#!/usr/bin/env bash
for arg in "$@"; do
    [[ $arg == .codeo/active ]] && exit 1
done
exec /bin/rm "$@"
STUB
    chmod +x "$ds_dir/bin/rm"
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos 'could not be removed'); ((n == 1)) || fail "wanted one could-not-be-removed TODO, got $n: $ds_err"
    n=$(ds_todos 'lock'); ((n == 0)) || fail "a TODO about a lock was listed: $ds_err"
    [[ $(ds_lock_calls) == 0 ]] || fail "lock.sh was called: $(cat "$ds_dir/lock-calls")"
    [[ -e $ds_dir/codeo-home/.codeo/active ]] || fail "the file is gone although rm failed"
}

start_unreadable_lock_file_is_one_todo() {
    local n f
    ds_setup lockunreadable || return 0
    ds_lock_stub; ds_branch feat/x
    f="$ds_dir/codeo-home/.codeo/active"
    printf 'issue:   55\n' > "$f"
    cp "$f" "$ds_dir/active-before"
    chmod 000 "$f"
    if [[ -r $f ]]; then
        chmod 644 "$f"
        echo "SKIP start_unreadable_lock_file_is_one_todo: the tests run as a user that can read a mode-000 file"
        return 0
    fi
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos '\.codeo/active could not be read'); ((n == 1)) || fail "wanted one could-not-be-read TODO, got $n: $ds_err"
    n=$(ds_todos 'names no issue'); ((n == 0)) || fail "an unreadable file was reported as naming no issue: $ds_err"
    [[ $(ds_lock_calls) == 0 ]] || fail "lock.sh was called: $(cat "$ds_dir/lock-calls")"
    [[ $(stat -c %a "$f") == 0 ]] || fail "the mode was changed"
    chmod 644 "$f"
    cmp -s "$f" "$ds_dir/active-before" || fail "the file was changed"
}

start_nonempty_lock_file_is_left_alone() {
    local n
    ds_setup locknonempty || return 0
    ds_lock_stub; ds_branch feat/x
    printf 'issue:   55\n' > "$ds_dir/codeo-home/.codeo/active"
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ $(ds_lock_calls) == 0 ]] || fail "lock.sh was called although a lock is held"
    [[ $(cat "$ds_dir/codeo-home/.codeo/active") == 'issue:   55' ]] || fail "the lock file was changed"
    ! grep -q 'was empty' <<<"$ds_out" || fail "a removal was reported: $ds_out"
    n=$(ds_todos 'names no issue'); ((n == 0)) || fail "a held lock was reported: $ds_err"
}

# ds_no_issue <content>: write <content> (printf %b) to the scratch .codeo/active, keep a copy, and run.
# The VS Code record: with no record, the start script writes one of codeo-host.sh's format; with one, it never touches it.
dc_reason="unknown: VS Code started this container, and nothing of codeo's ran on the host"

start_writes_a_dev_container_record_when_none_exists() {
    local rec want got out key
    ds_setup vsrec || return 0
    ds_identity
    rec="$ds_dir/home/.codeo-host"
    ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ -f $rec ]] || { fail "no record at $rec"; return 0; }
    [[ $(head -n 1 "$rec") == '# codeo host record:'* ]] || fail "the first line is not the record comment: $(head -n 1 "$rec")"
    grep -Eq '^captured=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$rec" || fail "captured is not a UTC time: $(cat "$rec")"
    grep -qxF 'source=dev-container' "$rec" || fail "source is not dev-container"
    grep -qxF 'container=unknown: not known inside the container (clone folder codeo-home)' "$rec" || fail "container is not unknown with the clone folder: $(grep '^container=' "$rec")"
    grep -qxF 'image=unknown: not known inside the container' "$rec" || fail "image line is wrong"
    ! grep -q '^after_creation' "$rec" || fail "after_creation was written"
    for key in host_name pool_role pool_name host_user host_os host_arch host_cpus host_memory engine lan_ip wifi; do
        grep -qxF "$key=$dc_reason" "$rec" || fail "$key is not unknown with the reason"
    done
    want='captured source container image host_name pool_role pool_name host_user host_os host_arch host_cpus host_memory engine lan_ip wifi'
    got=$(grep -v '^#' "$rec" | cut -d= -f1 | tr '\n' ' ')
    [[ $got == "$want " ]] || fail "key order is wrong: $got"
    [[ $(stat -c %a "$rec") == 600 ]] || fail "the record is not mode 600"
    ds_listing=$(ls -A "$ds_dir/home")
    ! grep -q '^\.codeo-host\.' <<<"$ds_listing" || fail "a temp file was left behind"
    # The two ends agree: meta.sh reads this record.
    out=$(bash "$repo/scripts/meta.sh" "$rec")
    grep -qxF '| Created by | a VS Code dev container |' <<<"$out" || fail "meta.sh does not show the VS Code creator: $out"
    grep -qF "$dc_reason" <<<"$out" || fail "meta.sh does not show the unknown reason: $out"
}

placeholder_container_is_not_presented_as_a_name() {
    local rec out want
    ds_setup vsname || return 0
    ds_identity
    rec="$ds_dir/home/.codeo-host"
    ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ -f $rec ]] || { fail "no record at $rec"; return 0; }
    want='unknown: not known inside the container (clone folder codeo-home)'
    grep -qxF "container=$want" "$rec" || fail "container line is wrong: $(grep '^container=' "$rec")"
    out=$(bash "$repo/scripts/meta.sh" "$rec")
    grep -qxF "| Container | $want |" <<<"$out" || fail "meta.sh does not print the unknown container: $out"
}

sandbox_rerun_without_cmd_mode_writes_no_placeholder() {
    local rec n
    ds_setup sbxrerun || return 0
    ds_identity
    rec="$ds_dir/home/.codeo-host"
    : > "$ds_dir/sandbox-mark"
    DS_SET="CODEO_SANDBOX_MARK=$ds_dir/sandbox-mark" ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ ! -e $rec ]] || fail "a placeholder record was written in a sandbox: $(cat "$rec")"
    n=$(ds_todos 'host record'); ((n == 0)) || fail "wanted no host record TODO, got $n: $ds_err"
}

start_keeps_a_record_a_launcher_wrote() {
    local rec before
    ds_setup vskeep || return 0
    ds_identity
    rec="$ds_dir/home/.codeo-host"
    printf '# codeo host record: x\ncaptured=2026-01-01T00:00:00Z\nsource=host-command\ncontainer=c\n' > "$rec"
    before=$(cat "$rec")
    ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ $(cat "$rec") == "$before" ]] || fail "the record changed: $(cat "$rec")"
    DS_CMD_MODE=1 ds_run
    [[ $(cat "$rec") == "$before" ]] || fail "the record changed in cmd mode: $(cat "$rec")"
}

unwritable_record_path_is_one_todo_and_exit_0() {
    local n
    ds_setup vsbad || return 0
    ds_identity
    DS_SET="CODEO_HOST_RECORD=$ds_dir/no-such-dir/.codeo-host" ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos 'host record'); ((n == 1)) || fail "wanted one host record TODO, got $n: $ds_err"
    [[ ! -e $ds_dir/no-such-dir ]] || fail "the directory was created"
}

cmd_mode_without_a_record_writes_none() {
    local rec n
    ds_setup cmdnorec || return 0
    ds_identity
    rec="$ds_dir/home/.codeo-host"
    DS_CMD_MODE=1 ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ ! -e $rec ]] || fail "a record was written in cmd mode: $(cat "$rec")"
    n=$(ds_todos 'host record'); ((n == 0)) || fail "wanted no host record TODO, got $n: $ds_err"
}

cmd_mode_keeps_a_launcher_record() {
    local rec
    ds_setup cmdkeep || return 0
    ds_identity
    rec="$ds_dir/home/.codeo-host"
    printf '# codeo host record: x\ncaptured=2026-01-01T00:00:00Z\nsource=host-command\ncontainer=c\n' > "$rec"
    cp "$rec" "$ds_dir/rec-before"
    DS_CMD_MODE=1 ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    cmp -s "$rec" "$ds_dir/rec-before" || fail "the record changed in cmd mode: $(cat "$rec")"
}

ds_no_issue() {
    printf '%b' "$1" > "$ds_dir/codeo-home/.codeo/active"
    cp "$ds_dir/codeo-home/.codeo/active" "$ds_dir/active-before"
    ds_lock_ready
}
# ds_no_issue_reported: exit 0, exactly one TODO and it is the one for the file, no lock call, the file byte-identical.
ds_no_issue_reported() {
    local n
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos '\.codeo/active names no issue, so it holds no usable lock: look at it, remove it if it is not yours, then re-run this script$')
    ((n == 1)) || fail "wanted one names-no-issue TODO, got $n: $ds_err"
    n=$(ds_todos ''); ((n == 1)) || fail "wanted that TODO alone, got $n: $ds_err"
    [[ $(ds_lock_calls) == 0 ]] || fail "lock.sh was called: $(cat "$ds_dir/lock-calls")"
    cmp -s "$ds_dir/codeo-home/.codeo/active" "$ds_dir/active-before" || fail "the file was changed"
}

start_newline_only_lock_file_is_a_todo() {
    ds_setup noissuenl || return 0
    ds_lock_stub; ds_branch feat/x
    ds_no_issue '\n'
    ds_no_issue_reported
}

start_lock_file_without_an_issue_line_is_a_todo() {
    ds_setup noissuegarbage || return 0
    ds_lock_stub; ds_branch feat/x
    ds_no_issue 'garbage\n'
    ds_no_issue_reported
}

start_no_issue_lock_file_on_the_base_branch_is_a_todo() {
    local content
    for content in '\n' 'garbage\n'; do
        ds_setup "noissuebase${#content}" || return 0
        ds_lock_stub
        ds_no_issue "$content"
        ds_no_issue_reported
    done
}

start_issue_line_without_a_number_is_a_todo() {
    ds_setup noissuenone || return 0
    ds_lock_stub; ds_branch feat/x
    ds_no_issue 'issue: none\nbranch:  feat/x\n'
    ds_no_issue_reported
}

start_no_issue_lock_file_on_a_detached_head_is_one_todo() {
    ds_setup noissuedetached || return 0
    ds_lock_stub
    git -C "$ds_dir/codeo-home" -c user.name=T -c user.email=t@example.com commit -q --allow-empty -m c || { fail 'commit failed'; return 0; }
    git -C "$ds_dir/codeo-home" checkout -q --detach
    ds_no_issue 'garbage\n'
    ds_no_issue_reported
}

start_hash_issue_line_is_a_held_lock() {
    ds_setup hashissue || return 0
    ds_lock_stub; ds_branch feat/x
    printf 'issue: #55\nbranch:  feat/x\n' > "$ds_dir/codeo-home/.codeo/active"
    cp "$ds_dir/codeo-home/.codeo/active" "$ds_dir/active-before"
    mv "$ds_dir/codeo-home" "$ds_dir/codeo-55"
    # DS_REPO points the run at the renamed clone: the folder check wants codeo-<issue number>.
    DS_REPO="$ds_dir/codeo-55" ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ -z $ds_err ]] || fail "stderr is not empty: $ds_err"
    [[ $(ds_lock_calls) == 0 ]] || fail "lock.sh was called although a lock is held"
    cmp -s "$ds_dir/codeo-55/.codeo/active" "$ds_dir/active-before" || fail "the file was changed"
}

start_lock_directory_is_not_reported() {
    local n
    ds_setup lockdir || return 0
    ds_lock_stub; ds_branch feat/x
    mkdir "$ds_dir/codeo-home/.codeo/active"
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos 'names no issue'); ((n == 0)) || fail "a directory was reported: $ds_err"
    n=$(ds_todos 'could not be read'); ((n == 0)) || fail "a directory was reported as unreadable: $ds_err"
    [[ $(ds_lock_calls) == 0 ]] || fail "lock.sh was called"
}

start_detached_head_is_a_todo() {
    local n
    ds_setup lockdetached || return 0
    ds_lock_stub
    git -C "$ds_dir/codeo-home" -c user.name=T -c user.email=t@example.com commit -q --allow-empty -m c || { fail 'commit failed'; return 0; }
    git -C "$ds_dir/codeo-home" checkout -q --detach
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc"
    n=$(ds_todos 'detached'); ((n == 1)) || fail "wanted one detached-HEAD TODO, got $n: $ds_err"
    [[ $(ds_lock_calls) == 0 ]] || fail "lock.sh was called on a detached HEAD"
}

start_lock_todo_lines_become_todos() {
    local n
    ds_setup locktodo || return 0
    ds_lock_stub; ds_branch feat/x
    STUB_LOCK_OUT='lock: TODO — no single init.md names branch feat/x (found 0)' ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos 'no single init.md names branch feat/x (found 0)'); ((n == 1)) || fail "wanted one lock TODO, got $n: $ds_err"
    ! grep -q 'lock: TODO' <<<"$ds_out" || fail "the TODO line was also printed: $ds_out"
}

start_lock_crash_is_a_todo() {
    local n
    ds_setup lockcrash || return 0
    ds_lock_stub; ds_branch feat/x
    STUB_LOCK_RC=3 STUB_LOCK_OUT='boom' ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos 'lock.sh failed (exit 3)'); ((n == 1)) || fail "wanted one crash TODO, got $n: $ds_err"
    ! grep -q boom <<<"$ds_out" || fail "the crash output was printed on stdout: $ds_out"
    [[ $(grep -o boom <<<"$ds_err" | wc -l | tr -d ' ') == 1 ]] || fail "boom does not appear exactly once on stderr: $ds_err"
}

start_without_codeo_installed_is_a_todo() {
    local n
    ds_setup locknone || return 0
    ds_branch feat/x
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos 'codeo is not installed'); ((n == 1)) || fail "wanted one not-installed TODO, got $n: $ds_err"
}

# ds_registry_stub <yes|no>: plugin roots "other" and "mine" whose lock.sh logs to lock-calls-<name>, and a
# registry listing other (projectPath /somewhere/else) and, on yes, mine (projectPath this clone's physical path).
ds_registry_stub() {
    local name clone
    clone=$(cd "$ds_dir/codeo-home" && pwd -P)
    for name in other mine; do
        mkdir -p "$ds_dir/plug-$name/scripts"
        printf '#!/usr/bin/env bash\necho "$*" >> "$STUB_DIR/lock-calls-%s"\n' "$name" > "$ds_dir/plug-$name/scripts/lock.sh"
        : > "$ds_dir/lock-calls-$name"
    done
    mkdir -p "$ds_dir/claude/plugins"
    jq -n --arg o "$ds_dir/plug-other" --arg m "$ds_dir/plug-mine" --arg c "$clone" --arg with "$1" \
        '{plugins: {"codeo@codeo": ([{installPath: $o, projectPath: "/somewhere/else"}]
            + (if $with == "yes" then [{installPath: $m, projectPath: $c}] else [] end))}}' \
        > "$ds_dir/claude/plugins/installed_plugins.json"
}

start_uses_this_projects_lock_sh() {
    ds_setup mine || return 0
    ds_branch feat/x
    ds_registry_stub yes
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ -s $ds_dir/lock-calls-mine ]] || fail "this project's lock.sh was not called: $ds_err"
    [[ ! -s $ds_dir/lock-calls-other ]] || fail "another project's lock.sh was called: $(cat "$ds_dir/lock-calls-other")"
}

start_ignores_another_projects_codeo() {
    local n
    ds_setup notmine || return 0
    ds_branch feat/x
    ds_registry_stub no
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ ! -s $ds_dir/lock-calls-other ]] || fail "another project's lock.sh was called: $(cat "$ds_dir/lock-calls-other")"
    n=$(ds_todos 'codeo is not installed'); ((n == 1)) || fail "wanted one not-installed TODO, got $n: $ds_err"
}

start_reports_a_wrong_folder() {
    local n
    ds_setup folder || return 0
    mv "$ds_dir/codeo-home" "$ds_dir/scratch"
    DS_REPO="$ds_dir/scratch" ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos "'codeo-home'"); ((n == 1)) || fail "wanted one wrong-folder TODO, got $n: $ds_err"
    printf '#!/usr/bin/env bash\necho "folder-check: nope" >&2\nexit 1\n' > "$ds_dir/scratch/.devcontainer/scripts/folder-check.sh"
    DS_REPO="$ds_dir/scratch" ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos 'the folder check failed'); ((n == 1)) || fail "wanted one failed-check TODO, got $n: $ds_err"
}

# ds_image_case <name> [sha]: a ready scratch clone with a Dockerfile, run in cmd mode with the given recorded hash (none when omitted).
ds_image_case() {
    ds_setup "$1" || return 1
    printf 'FROM scratch\n' > "$ds_dir/codeo-home/.devcontainer/Dockerfile"
    DS_CMD_MODE=1 DS_IMAGE_SHA="${2:-}" ds_lock_ready
}
start_reports_a_dockerfile_mismatch_as_a_todo_with_the_fix() {
    local n
    ds_image_case imgmis "$(printf x | sha256sum | cut -d" " -f1)" || return 0
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos "different Dockerfile.*codeo home --rebuild"); ((n == 1)) || fail "wanted one mismatch TODO with the fix, got $n: $ds_err"
}
start_reports_an_unrecorded_image_in_cmd_mode() {
    local n
    ds_image_case imgunrec || return 0
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos "records no Dockerfile hash"); ((n == 1)) || fail "wanted one unrecorded TODO, got $n: $ds_err"
    n=$(ds_todos "the image cannot be checked against this clone's Dockerfile: the image records no Dockerfile hash"); ((n == 1)) || fail "wanted the lead-in on the unrecorded TODO, got $n: $ds_err"
}
start_says_nothing_when_the_hashes_match() {
    local sha
    ds_setup imgmatch || return 0
    printf 'FROM scratch\n' > "$ds_dir/codeo-home/.devcontainer/Dockerfile"
    sha=$(sha256sum < "$ds_dir/codeo-home/.devcontainer/Dockerfile" | cut -d" " -f1)
    DS_CMD_MODE=1 DS_IMAGE_SHA=$sha ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ -z $ds_err ]] || fail "stderr is not empty: $ds_err"
    [[ $ds_out == *'devcontainer-start: ready' ]] || fail "output does not end ready: $ds_out"
}
start_says_nothing_outside_cmd_mode() {
    local n
    ds_setup imgvsc || return 0
    printf 'FROM scratch\n' > "$ds_dir/codeo-home/.devcontainer/Dockerfile"
    DS_IMAGE_SHA=deadbeef ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ -z $ds_err ]] || fail "stderr is not empty: $ds_err"
    n=$(ds_todos "Dockerfile"); ((n == 0)) || fail "an image TODO was listed outside cmd mode: $ds_err"
}
start_says_nothing_in_a_sandbox() {
    local n
    ds_setup imgsbx || return 0
    printf 'FROM scratch\n' > "$ds_dir/codeo-home/.devcontainer/Dockerfile"
    : > "$ds_dir/sandbox-mark"
    DS_SET="CODEO_SANDBOX_MARK=$ds_dir/sandbox-mark" DS_CMD_MODE=1 DS_IMAGE_SHA=deadbeef ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos "Dockerfile"); ((n == 0)) || fail "an image TODO was listed in a sandbox: $ds_err"
}
start_reports_a_failing_image_check_as_one_todo() {
    local n
    ds_setup imgfail || return 0
    printf '#!/usr/bin/env bash\necho "image-check: nope"\nexit 1\n' > "$ds_dir/codeo-home/.devcontainer/scripts/image-check.sh"
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos "the image check failed: image-check: nope"); ((n == 1)) || fail "wanted one failed-check TODO, got $n: $ds_err"
    rm "$ds_dir/codeo-home/.devcontainer/scripts/image-check.sh"
    ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    n=$(ds_todos "the image check could not run"); ((n == 1)) || fail "wanted one could-not-run TODO, got $n: $ds_err"
}

start_todo_when_nothing_is_set_up() {
    local n list want got
    ds_setup nothing || return 0
    STUB_PLUGINS_RC=1 ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos 'gh auth login'); ((n == 1)) || fail "wanted one TODO for gh auth login, got $n: $ds_err"
    n=$(ds_todos 'git identity'); ((n == 1)) || fail "wanted one TODO for git identity, got $n: $ds_err"
    n=$(ds_todos 'claude auth login'); ((n == 1)) || fail "wanted one TODO for claude auth login, got $n: $ds_err"
    n=$(ds_todos 'plugins.sh'); ((n == 1)) || fail "wanted one TODO for plugins.sh, got $n: $ds_err"
    grep -qF 'devcontainer-start: what is left to do, in this order:' <<<"$ds_err" || fail "no numbered list heading: $ds_err"
    list=$(sed -n '/what is left to do, in this order:/,$p' <<<"$ds_err" | tail -n +2)
    got=$(sed -E 's/^[[:space:]]*[0-9]+\.[[:space:]]*//' <<<"$list" | paste -sd'|')
    want='gh auth login -s project|claude auth login|bash .devcontainer/scripts/devcontainer-start.sh'
    [[ $got == "$want" ]] || fail "numbered list is not in order: $got"
    if grep -qiE 'git (config|identity)|user\.(name|email)' <<<"$list"; then fail "git identity is in the numbered list: $list"; fi
}

start_ready_when_everything_is_set_up() {
    ds_setup ready || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    STUB_GH_RC=0 STUB_GH_OUT="Token scopes: 'repo', 'project'" STUB_CLAUDE_RC=0 ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc, stderr: $ds_err"
    [[ $(tail -n1 <<<"$ds_out") == 'devcontainer-start: ready' ]] || fail "stdout does not end with ready: $ds_out"
    [[ -z $ds_err ]] || fail "stderr is not empty: $ds_err"
    grep -qxF 'gh auth setup-git' "$ds_dir/calls" || fail 'gh auth setup-git was not run'
    if grep -q '^sudo' "$ds_dir/calls"; then fail 'sudo ran for a clone we own'; fi
}

start_project_scope_missing_is_a_todo() {
    local n
    ds_setup scope || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    STUB_GH_RC=0 STUB_GH_OUT="Token scopes: 'repo'" STUB_CLAUDE_RC=0 ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc, stderr: $ds_err"
    n=$(ds_todos 'gh auth refresh -s project'); ((n == 1)) || fail "wanted one TODO for the project scope, got $n: $ds_err"
    n=$(ds_todos 'gh auth login'); ((n == 0)) || fail "asked to log in again although logged in: $ds_err"
    grep -qxF 'gh auth setup-git' "$ds_dir/calls" || fail 'gh auth setup-git was not run'
    if grep -qF 'devcontainer-start: ready' <<<"$ds_out"; then fail 'said ready with the project scope missing'; fi
}

start_plugins_failure_is_a_todo_not_a_failure() {
    local n
    ds_setup plugins || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    STUB_PLUGINS_RC=1 STUB_GH_RC=0 STUB_GH_OUT="'project'" STUB_CLAUDE_RC=0 ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos 'plugins.sh'); ((n == 1)) || fail "wanted one TODO naming plugins.sh, got $n: $ds_err"
    grep -qxF 'gh auth setup-git' "$ds_dir/calls" || fail 'later steps did not run after plugins.sh failed'
    if grep -qF 'devcontainer-start: ready' <<<"$ds_out"; then fail 'said ready with plugins.sh failed'; fi
}

start_plugins_todo_carries_the_last_stderr_line() {
    local want
    ds_setup pluginsreason || return 0
    STUB_PLUGINS_RC=1 STUB_PLUGINS_ERR=$'first\njq: error: bad https://u:s3cret@example.test/x\n\n' ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    want='devcontainer-start: TODO — plugins.sh did not finish: jq: error: bad https://example.test/x — run bash .devcontainer/scripts/plugins.sh to see its full output'
    grep -qxF "$want" <<<"$ds_err" || fail "no TODO carrying the reason: $ds_err"
    grep -qxF first <<<"$ds_err" || fail "plugins.sh's stderr was not passed through: $ds_err"
}

start_plugins_todo_without_stderr_has_no_blank_reason() {
    local want
    ds_setup pluginsnoreason || return 0
    STUB_PLUGINS_RC=1 STUB_PLUGINS_OUT=boom ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    want='devcontainer-start: TODO — plugins.sh did not finish: run bash .devcontainer/scripts/plugins.sh to see its full output'
    grep -qxF "$want" <<<"$ds_err" || fail "wrong TODO: $ds_err"
    grep -qxF boom <<<"$ds_out" || fail "plugins.sh's stdout was not passed through: $ds_out"
}

start_lock_todo_points_at_the_plugins_todo() {
    local n
    ds_setup lockabove || return 0
    ds_branch feat/x
    STUB_PLUGINS_RC=1 ds_lock_ready
    n=$(ds_todos 'codeo is not installed, so no lock was taken: see the plugins.sh TODO above, then re-run this script')
    ((n == 1)) || fail "wanted one TODO pointing at the plugins.sh TODO, got $n: $ds_err"
    if grep -qF 'printed above' <<<"$ds_err"; then fail "still points at printed output: $ds_err"; fi
}

start_lock_todo_without_a_plugins_failure() {
    local n
    ds_setup lockalone || return 0
    ds_branch feat/x
    STUB_PLUGINS_RC=0 ds_lock_ready
    n=$(ds_todos 'codeo is not installed, so no lock was taken: run bash .devcontainer/scripts/plugins.sh, then re-run this script')
    ((n == 1)) || fail "wanted one TODO naming plugins.sh to run, got $n: $ds_err"
}

start_cmd_mode_never_lists_the_window_title_todo() {
    local n
    ds_setup cmdtitle || return 0
    printf '#!/usr/bin/env bash\nexit 1\n' > "$ds_dir/codeo-home/.devcontainer/scripts/window-title.sh"
    DS_CMD_MODE=1 ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos 'window-title.sh'); ((n == 0)) || fail "cmd mode listed a window-title.sh TODO: $ds_err"
}

# ds_mountinfo <root> <mountpoint>...: write a stub mountinfo file with one line per (root, mountpoint) pair
# and set CODEO_MOUNTINFO to it.
ds_mountinfo() {
    local f="$ds_dir/mountinfo" id=100
    : > "$f"
    while (($# >= 2)); do
        echo "$id 90 0:50 $1 $2 rw,relatime - ext4 /dev/sda1 rw" >> "$f"
        id=$((id + 1))
        shift 2
    done
    CODEO_MOUNTINFO=$f
}

ds_on_volume() { ds_mountinfo /var/lib/docker/volumes/v1/_data "$ds_dir/codeo-home"; }

ds_sudo_calls() { grep -c '^sudo' "$ds_dir/calls" || true; }
ds_safe_dir_set() { grep -qxF -- "$1" <(git config --file "$ds_dir/gitconfig" --get-all safe.directory); }

start_chowns_the_clone_on_a_named_volume() {
    local mine other clone n
    ds_setup volume || return 0
    mine=$(id -u); other=$((mine + 1)); clone="$ds_dir/codeo-home"
    ds_mountinfo /var/lib/docker/volumes/v1/_data "$clone"
    STUB_STAT_UID=$other ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    grep -qxF "sudo -n chown -R $mine:$(id -g) $clone" "$ds_dir/calls" || fail "no chown of the clone: $(cat "$ds_dir/calls")"
    if grep -qxF "sudo -n chown -R $mine:$(id -g) $ds_dir" "$ds_dir/calls"; then fail "sudo named the clone's parent: $(cat "$ds_dir/calls")"; fi
    ds_safe_dir_set "$clone" || fail 'safe.directory was not set'
    # Without passwordless sudo (as in the hardened Dockerfile), emits a non-fatal host docker exec -u root TODO.
    ds_setup volume_nosudo || return 0
    clone="$ds_dir/codeo-home"
    ds_mountinfo /var/lib/docker/volumes/v1/_data "$clone"
    printf '#!/usr/bin/env bash\nexit 1\n' >"$ds_dir/bin/sudo"
    chmod +x "$ds_dir/bin/sudo"
    STUB_STAT_UID=$other ds_run
    ((ds_rc == 0)) || fail "nosudo exit $ds_rc, wanted 0"
    n=$(ds_todos 'docker exec -u root'); ((n == 1)) || fail "nosudo wanted docker exec -u root TODO, got $n: $ds_err"
}

start_never_chowns_a_bind_mount() {
    local mine other n
    ds_setup bind || return 0
    mine=$(id -u); other=$((mine + 1))
    ds_mountinfo /home/u/src/codeo "$ds_dir/codeo-home"
    STUB_STAT_UID=$other ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_sudo_calls); ((n == 0)) || fail "sudo ran for a bind mount: $(cat "$ds_dir/calls")"
    n=$(ds_todos 'not on a Docker volume'); ((n == 1)) || fail "wanted one bind-mount TODO, got $n: $ds_err"
    if grep -q 'sudo chown -R' <(grep 'not on a Docker volume' <<<"$ds_err"); then fail "the bind-mount TODO still advises sudo chown -R: $ds_err"; fi
    n=$(ds_todos 'user namespace'); ((n == 1)) || fail "the bind-mount TODO does not explain the user namespace: $ds_err"
    ds_safe_dir_set "$ds_dir/codeo-home" || fail 'safe.directory was not set'
}

start_bind_mount_todo_does_not_claim_trust_when_the_add_failed() {
    local n real_git
    ds_setup trustfail || return 0
    ds_mountinfo /home/u/src/codeo "$ds_dir/codeo-home"
    real_git=$(command -v git)
    cat > "$ds_dir/bin/git" <<STUB
#!/usr/bin/env bash
case "\$*" in
    *"config --global --add safe.directory"*) exit 1 ;;
esac
exec $real_git "\$@"
STUB
    chmod +x "$ds_dir/bin/git"
    STUB_STAT_UID=$(( $(id -u) + 1 )) ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos 'not on a Docker volume'); ((n == 1)) || fail "wanted one bind-mount TODO, got $n: $ds_err"
    if grep -q 'already told to trust' <(grep 'not on a Docker volume' <<<"$ds_err"); then fail "the bind-mount TODO claims git trusts the clone although the add failed: $ds_err"; fi
    n=$(ds_todos 'was not told to trust the clone'); ((n == 1)) || fail "wanted one TODO saying git was not told to trust the clone, got $n: $ds_err"
}

start_mode_listing_todo_carries_the_reason_when_mktemp_fails() {
    local r n real_mktemp
    ds_setup mktempfail || return 0
    ds_on_volume
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_modes_repo || { fail 'could not build the scratch repo'; return 0; }
    r="$ds_dir/codeo-home"
    real_mktemp=$(command -v mktemp)
    cat > "$ds_dir/bin/mktemp" <<STUB
#!/usr/bin/env bash
case "\$*" in
    *modes.*) echo 'mktemp: boom' >&2; exit 1 ;;
esac
exec $real_mktemp "\$@"
STUB
    chmod +x "$ds_dir/bin/mktemp"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(git -C "$r" config --type=bool core.fileMode) == false ]] || fail 'core.fileMode was turned on although the modes could not be listed'
    n=$(ds_todos 'could not be listed'); ((n == 1)) || fail "wanted one TODO saying the modes could not be listed, got $n: $ds_err"
    grep -q 'update-index --chmod' <(grep 'could not be listed' <<<"$ds_err") || fail "the TODO does not name update-index --chmod: $ds_err"
    grep -q 'mktemp: boom' <(grep 'could not be listed' <<<"$ds_err") || fail "the TODO does not carry mktemp's error: $ds_err"
}

start_trap_never_runs_rm_with_an_empty_operand() {
    local real_rm
    ds_setup emptyrm || return 0
    real_rm=$(command -v rm)
    cat > "$ds_dir/bin/rm" <<STUB
#!/usr/bin/env bash
{ printf '[%s]' "\$@"; echo; } >> "\$STUB_DIR/rm-calls"
exec $real_rm "\$@"
STUB
    chmod +x "$ds_dir/bin/rm"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    if [[ -s "$ds_dir/rm-calls" ]] && grep -q '\[\]' "$ds_dir/rm-calls"; then fail "rm ran with an empty operand: $(cat "$ds_dir/rm-calls")"; fi
}

start_runs_claude_outside_the_clone() {
    local line
    ds_setup claudecwd || return 0
    : > "$ds_dir/claude-pwds"
    STUB_CLAUDE_MARK=1 ds_ready_run
    [[ -s "$ds_dir/claude-pwds" ]] || { fail 'claude was never run'; return 0; }
    while IFS= read -r line; do
        [[ $line == "$ds_dir/home" ]] || fail "claude ran in $line, wanted $ds_dir/home"
    done < "$ds_dir/claude-pwds"
    [[ ! -e "$ds_dir/codeo-home/claude-was-here" ]] || fail 'claude left a file in the clone'
    [[ -e "$ds_dir/home/claude-was-here" ]] || fail 'claude did not run from the home directory'
}

start_without_a_git_top_level_runs_from_the_clone_not_the_caller() {
    local n el
    ds_setup notoplevel || return 0
    el="$ds_dir/elsewhere"
    # A decoy working directory: if any later step ran from here, its scripts would leave a marker.
    mkdir -p "$el/.devcontainer/scripts" "$el/.codeo"
    printf '#!/usr/bin/env bash\ntouch "%s/decoy-ran-plugins"\n' "$ds_dir" > "$el/.devcontainer/scripts/plugins.sh"
    printf '#!/usr/bin/env bash\ntouch "%s/decoy-ran-window-title"\n' "$ds_dir" > "$el/.devcontainer/scripts/window-title.sh"
    : > "$el/.codeo/active"
    rm -rf "$ds_dir/codeo-home/.git"
    pushd "$el" > /dev/null || { fail 'could not enter the decoy directory'; return 0; }
    ds_ready_run
    popd > /dev/null || return 0
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos 'top level'); ((n == 1)) || fail "wanted one top-level TODO, got $n: $ds_err"
    [[ ! -e "$ds_dir/decoy-ran-plugins" ]] || fail "plugins.sh ran from the caller's directory"
    [[ ! -e "$ds_dir/decoy-ran-window-title" ]] || fail "window-title.sh ran from the caller's directory"
    [[ -f "$el/.codeo/active" && ! -s "$el/.codeo/active" ]] || fail "the caller's .codeo/active was changed or removed"
    n=$(find "$el" -mindepth 1 | wc -l); ((n == 6)) || fail "the caller's directory changed ($n entries, wanted 6): $(find "$el" -mindepth 1 | paste -sd' ')"
}

start_longest_mount_wins() {
    local mine other n
    ds_setup longest || return 0
    mine=$(id -u); other=$((mine + 1))
    ds_mountinfo /home/u/src "$(dirname "$ds_dir")" /var/lib/docker/volumes/v1/_data "$ds_dir/codeo-home"
    STUB_STAT_UID=$other ds_run
    n=$(ds_sudo_calls); ((n == 1)) || fail "volume under a bind mount: wanted one chown, got $n: $(cat "$ds_dir/calls")"
    ds_mountinfo /var/lib/docker/volumes/v1/_data "$(dirname "$ds_dir")" /home/u/src/codeo "$ds_dir/codeo-home"
    : > "$ds_dir/calls"
    STUB_STAT_UID=$other ds_run
    n=$(ds_sudo_calls); ((n == 0)) || fail "bind mount under a volume: wanted no chown, got $n: $(cat "$ds_dir/calls")"
}

start_own_clone_runs_nothing_privileged() {
    local n
    ds_setup own || return 0
    ds_mountinfo /var/lib/docker/volumes/v1/_data "$ds_dir/codeo-home"
    STUB_STAT_UID=$(id -u) ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_sudo_calls); ((n == 0)) || fail "sudo ran for a clone we own: $(cat "$ds_dir/calls")"
    ds_safe_dir_set "$ds_dir/codeo-home" || fail 'safe.directory was not set'
}

start_last_mount_at_the_same_point_wins() {
    local mine other n
    ds_setup lastwins || return 0
    mine=$(id -u); other=$((mine + 1))
    ds_mountinfo /var/lib/docker/volumes/v1/_data "$ds_dir/codeo-home" /home/u/src/codeo "$ds_dir/codeo-home"
    STUB_STAT_UID=$other ds_run
    n=$(ds_sudo_calls); ((n == 0)) || fail "bind mount last: wanted no chown, got $n: $(cat "$ds_dir/calls")"
    n=$(ds_todos 'not on a Docker volume'); ((n == 1)) || fail "bind mount last: wanted one bind-mount TODO, got $n: $ds_err"
    ds_mountinfo /home/u/src/codeo "$ds_dir/codeo-home" /var/lib/docker/volumes/v1/_data "$ds_dir/codeo-home"
    : > "$ds_dir/calls"
    STUB_STAT_UID=$other ds_run
    n=$(ds_sudo_calls); ((n == 1)) || fail "volume last: wanted one chown, got $n: $(cat "$ds_dir/calls")"
}

start_mount_prefix_needs_a_path_boundary() {
    local mine other n
    ds_setup boundary || return 0
    mine=$(id -u); other=$((mine + 1))
    ds_mountinfo /var/lib/docker/volumes/v1/_data "$ds_dir/codeo-home2"
    STUB_STAT_UID=$other ds_run
    n=$(ds_sudo_calls); ((n == 0)) || fail "a volume at <clone>2 counted: $(cat "$ds_dir/calls")"
    ds_mountinfo /var/lib/docker/volumes/v1/_data "$ds_dir/codeo-hom"
    : > "$ds_dir/calls"
    STUB_STAT_UID=$other ds_run
    n=$(ds_sudo_calls); ((n == 0)) || fail "a volume at a string prefix of the clone counted: $(cat "$ds_dir/calls")"
}

start_resolves_symlinks_before_matching() {
    local mine other n
    ds_setup symlink || return 0
    mine=$(id -u); other=$((mine + 1))
    ln -s "$ds_dir/codeo-home" "$ds_dir/link" || { fail 'could not make the symlink'; return 0; }
    # The logical path $ds_dir/link sits under the volume; the physical path $ds_dir/codeo-home is a bind mount.
    ds_mountinfo /var/lib/docker/volumes/v1/_data "$ds_dir" /home/u/src/codeo "$ds_dir/codeo-home"
    DS_REPO="$ds_dir/link" STUB_STAT_UID=$other ds_run
    n=$(ds_sudo_calls); ((n == 0)) || fail "matched the logical path: $(cat "$ds_dir/calls")"
}

start_identity_todo_when_only_one_is_set() {
    local n
    ds_setup ident || return 0
    git config --file "$ds_dir/gitconfig" user.name Dev
    ds_run
    n=$(ds_todos 'git identity'); ((n == 1)) || fail "only user.name set: wanted a TODO, got $n: $ds_err"
    : > "$ds_dir/gitconfig"
    git config --file "$ds_dir/gitconfig" user.email dev@example.com
    ds_run
    n=$(ds_todos 'git identity'); ((n == 1)) || fail "only user.email set: wanted a TODO, got $n: $ds_err"
}

# ds_host_identity: give the scratch host ~/.gitconfig (what VS Code copies in) a name and email.
ds_host_identity() {
    git config --file "$ds_dir/home/.gitconfig" user.name "Ada O'Neil" && git config --file "$ds_dir/home/.gitconfig" user.email ada@example.com
}

# ds_global <key>: the value in the scratch volume config (GIT_CONFIG_GLOBAL), empty when unset.
ds_global() { git config --file "$ds_dir/gitconfig" --get "$1" 2>/dev/null || true; }

start_seeds_the_identity_from_the_host_gitconfig() {
    ds_setup seedhost || return 0
    ds_host_identity || { fail 'could not write the scratch host config'; return 0; }
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(ds_global user.name) == "Ada O'Neil" ]] || fail "user.name is not the host's: $(ds_global user.name)"
    [[ $(ds_global user.email) == 'ada@example.com' ]] || fail "user.email is not the host's: $(ds_global user.email)"
    grep -qF 'user.name set from ~/.gitconfig' <<<"$ds_out" || fail "no report of user.name: $ds_out"
    if grep -qE 'ada@example.com|Neil' <<<"$ds_out$ds_err"; then fail "a seeded value was printed: $ds_out$ds_err"; fi
    [[ $(tail -n1 <<<"$ds_out") == 'devcontainer-start: ready' ]] || fail "stdout does not end with ready: $ds_out"
}

start_seeds_the_identity_from_the_environment() {
    ds_setup seedenv || return 0
    DS_AUTHOR_NAME='Grace Hopper' DS_AUTHOR_EMAIL=grace@example.com ds_ready_run
    [[ $(ds_global user.name) == 'Grace Hopper' ]] || fail "user.name is not the environment's: $(ds_global user.name)"
    [[ $(ds_global user.email) == 'grace@example.com' ]] || fail "user.email is not the environment's: $(ds_global user.email)"
    grep -qF 'user.name set from GIT_AUTHOR_NAME' <<<"$ds_out" || fail "no report of user.name: $ds_out"
    grep -qF 'user.email set from GIT_AUTHOR_EMAIL' <<<"$ds_out" || fail "no report of user.email: $ds_out"
}

start_host_gitconfig_wins_over_the_environment() {
    ds_setup hostwins || return 0
    ds_host_identity || { fail 'could not write the scratch host config'; return 0; }
    DS_AUTHOR_NAME='Grace Hopper' DS_AUTHOR_EMAIL=grace@example.com ds_ready_run
    [[ $(ds_global user.name) == "Ada O'Neil" ]] || fail "user.name is not the host's: $(ds_global user.name)"
    [[ $(ds_global user.email) == 'ada@example.com' ]] || fail "user.email is not the host's: $(ds_global user.email)"
}

start_keeps_an_identity_already_in_the_volume() {
    ds_setup keep || return 0
    ds_host_identity || { fail 'could not write the scratch host config'; return 0; }
    git config --file "$ds_dir/gitconfig" user.name 'Keep Me'
    ds_ready_run
    [[ $(ds_global user.name) == 'Keep Me' ]] || fail "user.name was changed: $(ds_global user.name)"
    [[ $(ds_global user.email) == 'ada@example.com' ]] || fail "the missing user.email was not filled: $(ds_global user.email)"
    ds_ready_run
    [[ $(ds_global user.name) == 'Keep Me' && $(ds_global user.email) == 'ada@example.com' ]] || fail 'a second run changed the identity'
    if grep -qF 'user.name set from' <<<"$ds_out"; then fail "a second run reported seeding user.name: $ds_out"; fi
}

start_todo_names_the_sources_tried() {
    local n todo
    ds_setup sources || return 0
    ds_run
    n=$(ds_todos 'git identity'); ((n == 1)) || fail "no source: wanted one TODO, got $n: $ds_err"
    todo=$(grep 'devcontainer-start: TODO.*git identity' <<<"$ds_err" || true)
    for want in '~/.gitconfig' GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL user.name user.email; do
        grep -qF -- "$want" <<<"$todo" || fail "the TODO does not name $want: $todo"
    done
    : > "$ds_dir/gitconfig"
    DS_AUTHOR_NAME='Grace Hopper' ds_run
    todo=$(grep 'devcontainer-start: TODO.*git identity' <<<"$ds_err" || true)
    [[ -n $todo ]] || fail "only the name was found: wanted a TODO: $ds_err"
    grep -qF 'missing: user.email;' <<<"$todo" || fail "the TODO does not name user.email as the missing key: $todo"
    [[ $(ds_global user.name) == 'Grace Hopper' && -z $(ds_global user.email) ]] || fail 'the volume config is not name only'
}

start_copies_nothing_but_the_identity() {
    local keys
    ds_setup onlyident || return 0
    ds_host_identity || { fail 'could not write the scratch host config'; return 0; }
    git config --file "$ds_dir/home/.gitconfig" init.defaultBranch trunk
    git config --file "$ds_dir/home/.gitconfig" pull.rebase true
    git config --file "$ds_dir/home/.gitconfig" credential.helper osxkeychain
    ds_ready_run
    keys=$(git config --file "$ds_dir/gitconfig" --name-only --list | sort -u | paste -sd' ')
    [[ $keys == 'safe.directory user.email user.name' ]] || fail "the volume config holds more than the identity: $keys"
}

start_empty_host_value_falls_through_to_the_environment() {
    ds_setup emptyhost || return 0
    printf '[user]\n\tname =\n' > "$ds_dir/home/.gitconfig"
    DS_AUTHOR_NAME='Grace Hopper' DS_AUTHOR_EMAIL=grace@example.com ds_ready_run
    [[ $(ds_global user.name) == 'Grace Hopper' ]] || fail "an empty host name did not fall through: $(ds_global user.name)"
}

start_malformed_host_gitconfig_falls_through() {
    ds_setup badhost || return 0
    printf '[user\n' > "$ds_dir/home/.gitconfig"
    DS_AUTHOR_NAME='Grace Hopper' DS_AUTHOR_EMAIL=grace@example.com ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(ds_global user.name) == 'Grace Hopper' ]] || fail "a malformed host file did not fall through: $(ds_global user.name)"
    [[ $(ds_global user.email) == 'grace@example.com' ]] || fail "user.email: $(ds_global user.email)"
}

start_waits_for_the_host_gitconfig_to_arrive() {
    ds_setup waithost || return 0
    # The file appears whole, as a one-step copy would: both keys go to a temporary file that is then moved into place.
    ( sleep 1; git config --file "$ds_dir/home/.gitconfig.new" user.name "Ada O'Neil"; git config --file "$ds_dir/home/.gitconfig.new" user.email ada@example.com; mv "$ds_dir/home/.gitconfig.new" "$ds_dir/home/.gitconfig" ) &
    DS_GITCONFIG_WAIT=5 ds_ready_run
    wait
    [[ $(ds_global user.name) == "Ada O'Neil" ]] || fail "user.name is not the host's: $(ds_global user.name)"
    [[ $(ds_global user.email) == 'ada@example.com' ]] || fail "user.email is not the host's: $(ds_global user.email)"
    grep -qF 'user.name set from ~/.gitconfig' <<<"$ds_out" || fail "no report of user.name: $ds_out"
}

start_waits_for_a_host_gitconfig_that_is_written_after_it_is_created() {
    ds_setup writehost || return 0
    # The file exists empty first and is then written in place, as VS Code does.
    ( : > "$ds_dir/home/.gitconfig"; sleep 1; git config --file "$ds_dir/home/.gitconfig" user.name "Ada O'Neil"; git config --file "$ds_dir/home/.gitconfig" user.email ada@example.com ) &
    DS_GITCONFIG_WAIT=5 DS_AUTHOR_NAME=Env DS_AUTHOR_EMAIL=env@example.com ds_ready_run
    wait
    [[ $(ds_global user.name) == "Ada O'Neil" ]] || fail "user.name is not the host's: $(ds_global user.name)"
    [[ $(ds_global user.email) == 'ada@example.com' ]] || fail "user.email is not the host's: $(ds_global user.email)"
    grep -qF 'user.name set from ~/.gitconfig' <<<"$ds_out" || fail "no report of user.name: $ds_out"
}

start_waits_for_a_host_gitconfig_that_is_still_growing() {
    ds_setup growhost || return 0
    # The file starts empty and the stat stub appends one numbered piece per settle-stamp query, the email last,
    # so the file is non-empty and changing across eight polls.
    mkdir "$ds_dir/grow"
    printf '[user]\n' > "$ds_dir/grow/1"
    printf '\tname = Ada O'"'"'Neil\n' > "$ds_dir/grow/2"
    printf '\t# one\n' > "$ds_dir/grow/3"
    printf '\t# two\n' > "$ds_dir/grow/4"
    printf '\t# three\n' > "$ds_dir/grow/5"
    printf '\t# four\n' > "$ds_dir/grow/6"
    printf '\t# five\n' > "$ds_dir/grow/7"
    printf '\temail = ada@example.com\n' > "$ds_dir/grow/8"
    : > "$ds_dir/home/.gitconfig"
    STUB_GROW_DIR="$ds_dir/grow" DS_GITCONFIG_WAIT=5 DS_AUTHOR_NAME=Env DS_AUTHOR_EMAIL=env@example.com ds_ready_run
    [[ $(cat "$ds_dir/grow-n") == 8 ]] || fail 'the stub did not append all eight pieces'
    [[ $(ds_global user.name) == "Ada O'Neil" ]] || fail "user.name is not the host's: $(ds_global user.name)"
    [[ $(ds_global user.email) == 'ada@example.com' ]] || fail "user.email is not the host's: $(ds_global user.email)"
    grep -qF 'user.name set from ~/.gitconfig' <<<"$ds_out" || fail "no report of user.name: $ds_out"
    grep -qF 'user.email set from ~/.gitconfig' <<<"$ds_out" || fail "no report of user.email: $ds_out"
}

start_does_not_stall_on_a_host_gitconfig_that_stays_empty() {
    local start=$SECONDS
    ds_setup emptyhost || return 0
    : > "$ds_dir/home/.gitconfig"
    DS_GITCONFIG_WAIT=2 DS_AUTHOR_NAME='Grace Hopper' DS_AUTHOR_EMAIL=grace@example.com ds_ready_run
    ((SECONDS - start < 9)) || fail "the run took $((SECONDS - start))s"
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0: $ds_err"
    [[ $(ds_global user.name) == 'Grace Hopper' ]] || fail "user.name is not the environment's: $(ds_global user.name)"
    grep -qF 'user.name set from GIT_AUTHOR_NAME' <<<"$ds_out" || fail "no report of user.name: $ds_out"
}

readme_says_included_identities_do_not_count() {
    local readme="$repo/.devcontainer/README.md"
    if grep -qF '[include]' "$readme" && grep -qF 'directly in' "$readme"; then return 0; fi
    fail 'the README does not say an included identity does not count'
}

start_does_not_wait_when_the_volume_has_the_identity() {
    local start=$SECONDS
    ds_setup nowait || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    DS_GITCONFIG_WAIT=30 ds_ready_run
    ((SECONDS - start < 15)) || fail "the run took $((SECONDS - start))s: it waited with the identity in place"
    [[ $(tail -n1 <<<"$ds_out") == 'devcontainer-start: ready' ]] || fail "stdout does not end with ready: $ds_out"
}

start_cmd_mode_writes_no_vscode_settings() {
    ds_setup cmdvscode || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    DS_CMD_MODE=1 ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0: $ds_err"
    [[ ! -e $ds_dir/codeo-home/.vscode ]] || fail 'cmd mode wrote .vscode'
    if grep -q '^window-title:' <<<"$ds_out"; then fail "cmd mode ran window-title.sh: $ds_out"; fi
}

start_cmd_mode_does_not_wait_for_a_host_gitconfig() {
    local start=$SECONDS n
    ds_setup cmdwait || return 0
    : > "$ds_dir/gitconfig"
    DS_CMD_MODE=1 DS_GITCONFIG_WAIT=30 ds_ready_run
    ((SECONDS - start < 15)) || fail "the run took $((SECONDS - start))s: it waited in cmd mode"
    n=$(ds_todos 'git identity is not set'); ((n == 1)) || fail "wanted one identity TODO, got $n: $ds_err"
}

start_cmd_mode_seeds_the_identity_from_the_environment_once() {
    ds_setup cmdseed || return 0
    DS_CMD_MODE=1 DS_AUTHOR_NAME="Ada O'Neil" DS_AUTHOR_EMAIL=ada@example.com ds_ready_run
    [[ $(ds_global user.name) == "Ada O'Neil" ]] || fail "user.name is not the environment's: $(ds_global user.name)"
    grep -qF 'git identity: user.name set from GIT_AUTHOR_NAME' <<<"$ds_out" || fail "no report of user.name: $ds_out"
    DS_CMD_MODE=1 DS_AUTHOR_NAME=Other DS_AUTHOR_EMAIL=other@example.com ds_ready_run
    [[ $(ds_global user.name) == "Ada O'Neil" ]] || fail "user.name changed on the second run: $(ds_global user.name)"
    if grep -qF 'git identity:' <<<"$ds_out"; then fail "the second run reported a seed: $ds_out"; fi
}

start_a_non_numeric_wait_limit_falls_back_and_still_exits_zero() {
    local limit
    ds_setup badwait || return 0
    for limit in abc 5s 1.5 08; do
        : > "$ds_dir/gitconfig"
        DS_GITCONFIG_WAIT=$limit DS_AUTHOR_NAME='Grace Hopper' DS_AUTHOR_EMAIL=grace@example.com ds_ready_run
        ((ds_rc == 0)) || fail "CODEO_GITCONFIG_WAIT=$limit: exit $ds_rc, wanted 0: $ds_err"
        [[ $(ds_global user.name) == 'Grace Hopper' ]] || fail "CODEO_GITCONFIG_WAIT=$limit: the identity was not seeded: $(ds_global user.name)"
        if grep -qE 'unbound variable|syntax error|too great' <<<"$ds_err"; then fail "CODEO_GITCONFIG_WAIT=$limit: the limit was evaluated as arithmetic: $ds_err"; fi
    done
}

start_setup_git_failure_is_a_todo() {
    local n
    ds_setup setupgit || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    STUB_SETUP_GIT_RC=1 STUB_GH_RC=0 STUB_GH_OUT="'project'" STUB_CLAUDE_RC=0 ds_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos 'gh auth setup-git'); ((n == 1)) || fail "wanted one TODO naming gh auth setup-git, got $n: $ds_err"
}

# ds_ready_run: a run with every login configured (the "ready" baseline); extra STUB_* come from the caller.
ds_ready_run() { STUB_GH_RC=0 STUB_GH_OUT="'project'" STUB_CLAUDE_RC=0 ds_run; }

start_trusts_the_clone_once() {
    local got want
    ds_setup trustonce || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    git config --file "$ds_dir/gitconfig" --add safe.directory /elsewhere
    ds_ready_run
    ds_ready_run
    got=$(git config --file "$ds_dir/gitconfig" --get-all safe.directory)
    want=$'/elsewhere\n'$(cd "$ds_dir/codeo-home" && pwd -P)
    [[ "$got" == "$want" ]] || fail "safe.directory is not /elsewhere then the clone, once: $got"
}

# Pins that the start script reads whatever GIT_CONFIG_GLOBAL names; the wiring itself is pinned by
# git_config_global_points_into_the_git_volume and volumes_hold_the_gh_login_and_the_git_config.
start_reads_the_identity_from_the_global_config_file() {
    local n last
    ds_setup volfile || return 0
    mkdir -p "$ds_dir/home/.config/git"
    git config --file "$ds_dir/home/.config/git/config" user.name Dev
    git config --file "$ds_dir/home/.config/git/config" user.email dev@example.com
    DS_GITCONFIG="$ds_dir/home/.config/git/config" ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos 'git identity'); ((n == 0)) || fail "wanted no git identity TODO, got $n: $ds_err"
    last=$(tail -n1 <<<"$ds_out")
    [[ "$last" == 'devcontainer-start: ready' ]] || fail "last stdout line is not ready: $last"
}

start_enables_remote_control() {
    ds_setup rc || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    jq -e '.remoteControlAtStartup == true' "$ds_dir/claude/settings.json" >/dev/null \
        || fail "remoteControlAtStartup is not true: $(cat "$ds_dir/claude/settings.json" 2>&1)"
}

start_keeps_other_settings() {
    ds_setup keep || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    mkdir -p "$ds_dir/claude"
    echo '{"enabledPlugins":{"a@b":true},"autoUpdatesChannel":"stable"}' > "$ds_dir/claude/settings.json"
    ds_ready_run
    ds_ready_run
    jq -e '.remoteControlAtStartup == true and .enabledPlugins["a@b"] == true and .autoUpdatesChannel == "stable"' \
        "$ds_dir/claude/settings.json" >/dev/null || fail "keys lost: $(cat "$ds_dir/claude/settings.json")"
}

start_malformed_settings_is_a_todo() {
    local n
    ds_setup badjson || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    mkdir -p "$ds_dir/claude"
    printf '{not json' > "$ds_dir/claude/settings.json"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(cat "$ds_dir/claude/settings.json") == '{not json' ]] || fail 'malformed settings.json was changed'
    n=$(ds_todos 'settings.json'); ((n == 1)) || fail "wanted one TODO naming settings.json, got $n: $ds_err"
}

start_fills_an_empty_settings_file() {
    ds_setup emptyjson || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    mkdir -p "$ds_dir/claude"
    : > "$ds_dir/claude/settings.json"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    jq -e '.remoteControlAtStartup == true' "$ds_dir/claude/settings.json" >/dev/null \
        || fail "an empty settings.json was not filled: '$(cat "$ds_dir/claude/settings.json" 2>&1)'"
    [[ $(ds_todos 'settings.json') == 0 ]] || fail "unexpected TODO naming settings.json: $ds_err"
}

start_settings_that_are_not_an_object_are_a_todo() {
    local n leg body want
    for leg in array false null multi; do
        case $leg in
            array) body='[]';          want='settings.json.*not a JSON object' ;;
            false) body='false';       want='settings.json.*not a JSON object' ;;
            null)  body='null';        want='settings.json.*not a JSON object' ;;
            multi) body='{"a":1} [2]'; want='settings.json.*not valid JSON' ;;
        esac
        ds_setup "notobj-$leg" || return 0
        ds_identity || { fail 'could not set the scratch git identity'; return 0; }
        mkdir -p "$ds_dir/claude"
        printf '%s' "$body" > "$ds_dir/claude/settings.json"
        ds_ready_run
        ((ds_rc == 0)) || fail "$leg: exit $ds_rc, wanted 0"
        [[ $(cat "$ds_dir/claude/settings.json") == "$body" ]] || fail "$leg: settings.json was changed"
        n=$(ds_todos "$want"); ((n == 1)) || fail "$leg: wanted one '$want' TODO, got $n: $ds_err"
    done
}

start_settings_that_are_not_a_regular_file_are_a_todo() {
    local n leg
    for leg in dir link; do
        ds_setup "notreg-$leg" || return 0
        ds_identity || { fail 'could not set the scratch git identity'; return 0; }
        mkdir -p "$ds_dir/claude"
        case $leg in
            dir)  mkdir "$ds_dir/claude/settings.json" ;;
            link) mkdir "$ds_dir/claude/d"; ln -s "$ds_dir/claude/d" "$ds_dir/claude/settings.json" ;;
        esac
        ds_ready_run
        ((ds_rc == 0)) || fail "$leg: exit $ds_rc, wanted 0"
        n=$(ds_todos 'settings.json.*not a regular file'); ((n == 1)) || fail "$leg: wanted one 'not a regular file' TODO, got $n: $ds_err"
        [[ -d $ds_dir/claude/settings.json ]] || fail "$leg: settings.json is no longer a directory"
        [[ $leg != link || -L $ds_dir/claude/settings.json ]] || fail "link: settings.json is no longer a symlink"
    done
}

start_settings_that_cannot_be_resolved_are_a_todo() {
    local n
    ds_setup noresolve || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    mkdir -p "$ds_dir/claude"
    printf '{"a":1}' > "$ds_dir/claude/settings.json"
    printf '#!/usr/bin/env bash\nexit 1\n' > "$ds_dir/bin/readlink"
    chmod +x "$ds_dir/bin/readlink"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(cat "$ds_dir/claude/settings.json") == '{"a":1}' ]] || fail 'settings.json was changed'
    n=$(ds_todos 'could not resolve.*Remote Control'); ((n == 1)) || fail "wanted one 'could not resolve' TODO, got $n: $ds_err"
    n=$(ds_todos 'not valid JSON'); ((n == 0)) || fail "unexpected 'not valid JSON' TODO: $ds_err"
}

start_settings_symlink_is_kept() {
    ds_setup symlink || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    mkdir -p "$ds_dir/claude"
    echo '{"autoUpdatesChannel":"stable"}' > "$ds_dir/real-claude-settings.json"
    ln -sf "$ds_dir/real-claude-settings.json" "$ds_dir/claude/settings.json"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ -L $ds_dir/claude/settings.json ]] || fail 'settings.json is no longer a symlink'
    jq -e '.remoteControlAtStartup == true and .autoUpdatesChannel == "stable"' "$ds_dir/real-claude-settings.json" >/dev/null \
        || fail "the link target was not merged: $(cat "$ds_dir/real-claude-settings.json")"
}

start_settings_keep_their_mode() {
    local mode
    ds_setup mode || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    for mode in 644 600; do
        mkdir -p "$ds_dir/claude"
        echo '{"autoUpdatesChannel":"stable"}' > "$ds_dir/claude/settings.json"
        chmod "$mode" "$ds_dir/claude/settings.json"
        ds_ready_run
        ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
        [[ $(stat -c %a "$ds_dir/claude/settings.json") == "$mode" ]] \
            || fail "$mode became $(stat -c %a "$ds_dir/claude/settings.json")"
    done
}

start_leaves_no_temp_file_when_mv_fails() {
    local n
    ds_setup mvfail || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    mkdir -p "$ds_dir/claude"
    echo '{"autoUpdatesChannel":"stable"}' > "$ds_dir/claude/settings.json"
    printf '#!/bin/sh\nexit 1\n' > "$ds_dir/bin/mv"
    chmod +x "$ds_dir/bin/mv"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos 'could not write.*Remote Control'); ((n == 1)) || fail "wanted one 'could not write' TODO, got $n: $ds_err"
    [[ -z $(find "$ds_dir/claude" -name '.settings.*' -o -name '.claude.json.*') ]] || fail "leftover files: $(ls -A "$ds_dir/claude")"
}

# ds_trust_key: the path step 3d records, the physical path of the scratch clone.
ds_trust_key() { (cd "$ds_dir/codeo-home" && pwd -P); }

start_trusts_the_clone_in_claude() {
    local key
    ds_setup trustclaude || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    key=$(ds_trust_key)
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    jq -e --arg p "$key" '.projects[$p].hasTrustDialogAccepted == true' "$ds_dir/claude/.claude.json" >/dev/null \
        || fail "the clone is not trusted: $(cat "$ds_dir/claude/.claude.json" 2>&1)"
    jq -e --arg p "$key" '(.projects | keys) == [$p]' "$ds_dir/claude/.claude.json" >/dev/null \
        || fail "projects holds more than the clone: $(cat "$ds_dir/claude/.claude.json" 2>&1)"
    [[ $(stat -c %a "$ds_dir/claude/.claude.json" 2>/dev/null) == 600 ]] || fail "mode is not 600: $(stat -c %a "$ds_dir/claude/.claude.json" 2>&1)"
}

start_in_a_sandbox_skips_the_folder_check() {
    local n
    ds_setup sbxfolder || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    mv "$ds_dir/codeo-home" "$ds_dir/codeo-122"
    DS_SET="CODEO_SANDBOX_MARK=$ds_dir/no-such-mark" DS_REPO="$ds_dir/codeo-122" ds_ready_run
    n=$(ds_todos "docker ps"); ((n == 1)) || fail "without the marker, wanted the folder TODO once, got $n: $ds_err"
    : > "$ds_dir/sandbox-mark"
    DS_SET="CODEO_SANDBOX_MARK=$ds_dir/sandbox-mark" DS_REPO="$ds_dir/codeo-122" ds_ready_run
    n=$(ds_todos "docker ps"); ((n == 0)) || fail "inside a sandbox, the folder TODO was listed: $ds_err"
}

# ds_tools_run <config json>: a ready run whose scratch clone holds this config.
ds_tools_run() { printf '%s\n' "$1" > "$ds_dir/codeo-home/.codeo/config.json"; ds_ready_run; }

start_lists_a_todo_for_each_missing_tool_naming_it() {
    local n t
    ds_setup toolsmiss || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_tools_run '{"codename":"codeo","tools":["no-such-tool-a","no-such-tool-b"]}'
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    for t in no-such-tool-a no-such-tool-b; do
        n=$(ds_todos "$t is listed in .codeo/config.json's tools but is not installed in this container: add it to the Project toolchain section of .devcontainer/Dockerfile and rebuild the container, or remove it from tools")
        ((n == 1)) || fail "wanted one TODO for $t, got $n: $ds_err"
    done
    n=$(ds_todos "is listed in .codeo/config.json's tools"); ((n == 2)) || fail "wanted two tool TODOs, got $n: $ds_err"
}

# ds_agy_run <usage exit code | none | no-review>: a ready run against the repo's real review.sh (the plugin root is the repo), with
# review.agy.command set by absolute path to a stub whose `usage` exits with the code (so the machine's own agy never counts),
# to a path that holds no command (none), or with a plugin root that has no review.sh (no-review).
ds_agy_run() {
    local cmd="test-agy"
    printf '#!/usr/bin/env bash\n[[ ${1:-} == usage ]] && exit %s\nexit 1\n' "${1//[!0-9]/0}" > "$ds_dir/bin/test-agy"
    chmod +x "$ds_dir/bin/test-agy"
    [[ $1 != none ]] || cmd="no-such-agy"
    jq -n --arg c "$cmd" '{schema:1,repo:{owner:"o",name:"n"},baseBranch:"main",codename:"codeo",review:{agy:{command:$c}}}' > "$ds_dir/codeo-home/.codeo/config.json"
    DS_CODEO_ROOT=$repo
    if [[ $1 == no-review ]]; then
        mkdir -p "$ds_dir/plugin/scripts"
        : > "$ds_dir/plugin/scripts/lock.sh"
        DS_CODEO_ROOT="$ds_dir/plugin"
    fi
    ds_ready_run
}

start_lists_the_agy_todo_when_installed_and_not_signed_in() {
    local n
    ds_setup agytodo || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_agy_run 1
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos 'agy (optional second reviewer) is installed but not signed in: run `agy` and sign in, or ignore this to review with Claude only$')
    ((n == 1)) || fail "wanted one agy TODO, got $n: $ds_err"
    ds_agy_run 0
    n=$(ds_todos "agy"); ((n == 0)) || fail "an agy TODO although agy is signed in: $ds_err"
    # A probe that could not tell (exit 127: sign-in=unknown) is not "not signed in".
    ds_agy_run 127
    n=$(ds_todos 'agy (optional second reviewer) is installed but not verified as signed in: run `agy` and sign in, or ignore this to review with Claude only$')
    ((n == 1)) || fail "wanted one not-verified agy TODO for sign-in=unknown, got $n: $ds_err"
    n=$(ds_todos 'is installed but not signed in'); ((n == 0)) || fail "an unknown sign-in said not signed in: $ds_err"
}

start_lists_no_agy_todo_without_agy() {
    local n
    ds_setup agynone || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_agy_run none
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos "agy"); ((n == 0)) || fail "an agy TODO although agy is not installed: $ds_err"
    [[ $ds_err != *review.sh* ]] || fail "a stray review.sh message: $ds_err"
}

start_lists_no_agy_todo_and_no_error_when_review_sh_is_missing() {
    local n
    ds_setup agynoreview || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_agy_run no-review
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos "agy"); ((n == 0)) || fail "an agy TODO without review.sh: $ds_err"
    [[ $ds_err != *review* && $ds_err != *'No such file'* ]] || fail "a stray error without review.sh: $ds_err"
}

start_agy_never_calls_claude() {
    ds_setup agynoclaude || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    DS_SET=CODEO_HOST_MODE=agy ds_agy_run 0
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0: $ds_err"
    [[ ! -e $ds_dir/claude-pwds ]] || fail 'claude was run'
    [[ $ds_err != *Claude* && $ds_err != *'claude auth'* ]] || fail "stderr speaks of Claude: $ds_err"
    [[ ! -e $ds_dir/claude && ! -e $ds_dir/home/.claude.json ]] || fail 'a Claude settings or state file was written'
    # A variable that only blocks Remote Control is no TODO here.
    DS_SET=CODEO_HOST_MODE=agy DS_AUTHOR_NAME=x ANTHROPIC_API_KEY=k ds_agy_run 0
    [[ $ds_err != *ANTHROPIC* ]] || fail "a Remote Control TODO under agy: $ds_err"
}

start_agy_signed_out_lists_agy_login() {
    local n rc
    ds_setup agysignedout || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    DS_SET=CODEO_HOST_MODE=agy ds_agy_run 1
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos 'agy is not signed in: run `agy` and sign in$'); ((n == 1)) || fail "wanted one sign-in TODO, got $n: $ds_err"
    n=$(ds_todos 'optional second reviewer'); ((n == 0)) || fail "agy called optional under agy: $ds_err"
    grep -qxE '  [0-9]+\. agy' <<<"$ds_err" || fail "agy is not in the login list: $ds_err"
    # After GitHub, before the re-run line.
    DS_SET=CODEO_HOST_MODE=agy STUB_GH_RC=1 ds_run
    [[ $ds_err == *$'  1. gh auth login -s project\n  2. agy\n  3. CODEO_HOST_MODE=agy bash .devcontainer/scripts/devcontainer-start.sh'* ]] \
        || fail "wrong login order: $ds_err"
    for rc in 0 127; do
        DS_SET=CODEO_HOST_MODE=agy ds_agy_run "$rc"
        n=$(ds_todos 'agy is not signed in'); ((n == 0)) || fail "usage exit $rc: said not signed in: $ds_err"
    done
    n=$(ds_todos 'agy is not verified as signed in: run `agy` and sign in$'); ((n == 1)) || fail "wanted one not-verified TODO: $ds_err"
}

# A codeo shell carries no CODEO_HOST_MODE, so a command printed under agy names the engine itself.
start_agy_recovery_commands_name_the_engine() {
    ds_setup agyrecovery || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    DS_SET=CODEO_HOST_MODE=agy STUB_PLUGINS_RC=1 STUB_GH_RC=0 STUB_GH_OUT="'project'" ds_agy_run 0
    [[ $ds_err == *'run CODEO_HOST_MODE=agy bash .devcontainer/scripts/plugins.sh to see its full output'* ]] || fail "plugins TODO: $ds_err"
    [[ $ds_err == *'devcontainer-start: to re-run this script: CODEO_HOST_MODE=agy bash .devcontainer/scripts/devcontainer-start.sh'* ]] \
        || fail "no re-run command: $ds_err"
    STUB_PLUGINS_RC=1 ds_ready_run
    [[ $ds_err != *CODEO_HOST_MODE* && $ds_err == *'run bash .devcontainer/scripts/plugins.sh to see its full output'* ]] || fail "claude wording changed: $ds_err"
    ds_setup agylock || return 0
    ds_branch feat/x
    DS_SET=CODEO_HOST_MODE=agy STUB_PLUGINS_RC=0 ds_lock_ready
    [[ $ds_err == *'no lock was taken: run CODEO_HOST_MODE=agy bash .devcontainer/scripts/plugins.sh, then re-run this script'* ]] \
        || fail "lock TODO: $ds_err"
}

start_claude_todos_unchanged() {
    local n
    ds_setup claudetodos || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    STUB_GH_RC=0 STUB_GH_OUT="'project'" STUB_CLAUDE_RC=1 ds_run
    n=$(ds_todos 'Claude Code is not logged in: run claude auth login$'); ((n == 1)) || fail "wanted the Claude login TODO: $ds_err"
    grep -qxF '  1. claude auth login' <<<"$ds_err" || fail "claude is not in the login list: $ds_err"
    n=$(ds_todos 'agy is not'); ((n == 0)) || fail "an agy-mode TODO in claude mode: $ds_err"
    jq -e '.remoteControlAtStartup == true' "$ds_dir/claude/settings.json" >/dev/null || fail 'Remote Control was not enabled'
    [[ -s $ds_dir/claude/.claude.json ]] || fail 'the clone was not recorded as trusted'
}

# A bad CODEO_HOST_MODE is its own TODO, not "codeo is not installed".
start_reports_a_bad_host_mode() {
    local n
    ds_setup badmode || return 0
    ds_branch feat/x
    DS_SET=CODEO_HOST_MODE=gemini ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0: $ds_err"
    n=$(ds_todos "CODEO_HOST_MODE must be claude or agy (got 'gemini')"); ((n == 1)) || fail "wanted one bad-mode TODO, got $n: $ds_err"
    n=$(ds_todos 'codeo is not installed'); ((n == 0)) || fail "reported as not installed: $ds_err"
    n=$(ds_todos 'plugins.sh'); ((n == 0)) || fail "a plugins TODO as well: $ds_err"
    [[ ! -e $ds_dir/claude-pwds && ! -e $ds_dir/claude ]] || fail 'the Claude steps ran'
}

start_says_nothing_when_every_tool_resolves() {
    local n
    ds_setup toolsok || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_tools_run '{"codename":"codeo","tools":["bash","jq"]}'
    n=$(ds_todos "tools but is not installed"); ((n == 0)) || fail "a tool TODO for tools that resolve: $ds_err"
    [[ $(tail -n1 <<<"$ds_out") == 'devcontainer-start: ready' ]] || fail "stdout does not end with ready: $ds_out"
}

start_says_nothing_without_a_tools_list() {
    local n
    ds_setup toolsnone || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_tools_run '{"codename":"codeo"}'
    n=$(ds_todos "tools but is not installed"); ((n == 0)) || fail "a tool TODO with no tools key: $ds_err"
    ds_tools_run '{"codename":"codeo","tools":[]}'
    n=$(ds_todos "tools but is not installed"); ((n == 0)) || fail "a tool TODO with an empty tools list: $ds_err"
}

start_skips_the_tools_check_in_a_sandbox() {
    local n
    ds_setup toolssbx || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    : > "$ds_dir/sandbox-mark"
    DS_SET="CODEO_SANDBOX_MARK=$ds_dir/sandbox-mark" ds_tools_run '{"codename":"codeo","tools":["no-such-tool-a"]}'
    n=$(ds_todos "tools but is not installed"); ((n == 0)) || fail "inside a sandbox, a tool TODO was listed: $ds_err"
}

start_skips_an_entry_that_is_not_a_command_name() {
    local n
    ds_setup toolsbad || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_tools_run '{"codename":"codeo","tools":["","a b",5,"x/y","no-such-tool-a"]}'
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos "tools but is not installed"); ((n == 1)) || fail "wanted exactly one tool TODO, got $n: $ds_err"
    n=$(ds_todos "no-such-tool-a is listed"); ((n == 1)) || fail "the one TODO does not name no-such-tool-a: $ds_err"
}

start_reads_a_tool_with_a_newline_as_one_entry() {
    local n
    ds_setup toolsnl || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_tools_run '{"codename":"codeo","tools":["sh\nnosuchtool"]}'
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos "nosuchtool"); ((n == 0)) || fail "a TODO names a half of an entry with a newline: $ds_err"
    n=$(ds_todos "tools but is not installed"); ((n == 0)) || fail "a tool TODO for an entry that is not a command name: $ds_err"
}

start_ignores_a_tools_value_that_is_not_a_list() {
    local n
    ds_setup toolsstr || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_tools_run '{"codename":"codeo","tools":"shellcheck"}'
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos "tools but is not installed"); ((n == 0)) || fail "a tool TODO for a non-list tools: $ds_err"
}
# ds_run sets HOME to a scratch folder; a marker in the caller's HOME must not count.
start_without_the_marker_ignores_the_callers_home_marker() {
    local n
    ds_setup sbxhome || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    mv "$ds_dir/codeo-home" "$ds_dir/codeo-122"
    mkdir -p "$ds_dir/outer"; : > "$ds_dir/outer/.codeo-sandbox"
    HOME="$ds_dir/outer" DS_REPO="$ds_dir/codeo-122" ds_ready_run
    n=$(ds_todos "docker ps"); ((n == 1)) || fail "a marker in the caller's HOME hid the folder TODO, got $n: $ds_err"
}

start_in_a_sandbox_passes_the_sandbox_to_the_lock() {
    ds_setup sbxlock || return 0
    ds_lock_stub; ds_branch feat/x
    printf 'codeo-122\n' > "$ds_dir/sandbox-mark"
    DS_SET="CODEO_SANDBOX_MARK=$ds_dir/sandbox-mark" ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ $(cat "$ds_dir/lock-calls") == 'take container --sandbox codeo-122' ]] || fail "wrong arguments: $(cat "$ds_dir/lock-calls")"
}

# An empty marker names no sandbox, so the name is the clone folder's.
start_with_an_empty_marker_names_the_sandbox_from_the_folder() {
    ds_setup sbxempty || return 0
    ds_lock_stub; ds_branch feat/x
    mv "$ds_dir/codeo-home" "$ds_dir/codeo-122"
    : > "$ds_dir/sandbox-mark"
    DS_SET="CODEO_SANDBOX_MARK=$ds_dir/sandbox-mark" DS_REPO="$ds_dir/codeo-122" ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ $(cat "$ds_dir/lock-calls") == 'take container --sandbox codeo-122' ]] || fail "wrong arguments: $(cat "$ds_dir/lock-calls")"
}

start_without_a_marker_takes_the_lock_as_before() {
    ds_setup sbxnomark || return 0
    ds_lock_stub; ds_branch feat/x
    DS_SET="CODEO_SANDBOX_MARK=$ds_dir/no-such-mark" ds_lock_ready
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    [[ $(cat "$ds_dir/lock-calls") == 'take container' ]] || fail "wrong arguments: $(cat "$ds_dir/lock-calls")"
}

start_trust_keeps_other_keys() {
    local key
    ds_setup trustkeep || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    key=$(ds_trust_key)
    mkdir -p "$ds_dir/claude"
    printf '{"numStartups":3,"projects":{"/x":{"a":1},"%s":{"allowedTools":["Bash"]}}}\n' "$key" > "$ds_dir/claude/.claude.json"
    ds_ready_run
    ds_ready_run
    jq -e --arg p "$key" '.numStartups == 3 and .projects["/x"].a == 1 and .projects[$p].allowedTools == ["Bash"] and .projects[$p].hasTrustDialogAccepted == true' \
        "$ds_dir/claude/.claude.json" >/dev/null || fail "keys lost: $(cat "$ds_dir/claude/.claude.json")"
}

start_malformed_claude_state_is_a_todo() {
    local n
    ds_setup trustbad || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    mkdir -p "$ds_dir/claude"
    printf '{not json' > "$ds_dir/claude/.claude.json"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(cat "$ds_dir/claude/.claude.json") == '{not json' ]] || fail 'malformed .claude.json was changed'
    n=$(ds_todos '.claude.json'); ((n == 1)) || fail "wanted one TODO naming .claude.json, got $n: $ds_err"
}

start_claude_state_not_an_object_is_a_todo() {
    local n
    ds_setup trustarr || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    mkdir -p "$ds_dir/claude"
    printf '[1]' > "$ds_dir/claude/.claude.json"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(cat "$ds_dir/claude/.claude.json") == '[1]' ]] || fail 'a non-object .claude.json was changed'
    n=$(ds_todos '.claude.json'); ((n == 1)) || fail "wanted one TODO naming .claude.json, got $n: $ds_err"
}

start_trust_with_projects_not_an_object_is_a_todo() {
    local n
    ds_setup trustproj || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    mkdir -p "$ds_dir/claude"
    printf '{"projects":[]}' > "$ds_dir/claude/.claude.json"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(cat "$ds_dir/claude/.claude.json") == '{"projects":[]}' ]] || fail 'a .claude.json with array projects was changed'
    n=$(ds_todos '.claude.json'); ((n == 1)) || fail "wanted one TODO naming .claude.json, got $n: $ds_err"
}

start_trust_fills_an_empty_state_file() {
    local key n
    ds_setup trustempty || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    key=$(ds_trust_key)
    mkdir -p "$ds_dir/claude"
    : > "$ds_dir/claude/.claude.json"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0: $ds_err"
    jq -e --arg p "$key" '. == {projects: {($p): {hasTrustDialogAccepted: true}}}' "$ds_dir/claude/.claude.json" >/dev/null \
        || fail "an empty .claude.json was not filled: $(cat "$ds_dir/claude/.claude.json" 2>&1)"
    n=$(ds_todos 'could not write'); ((n == 0)) || fail "wanted no could-not-write TODO, got $n: $ds_err"
}

start_trust_uses_the_resolved_top_level() {
    local key
    ds_setup trustlink || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    key=$(ds_trust_key)
    ln -s "$ds_dir/codeo-home" "$ds_dir/link" || { fail 'could not make the symlink'; return 0; }
    DS_REPO="$ds_dir/link" ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc: $ds_err"
    jq -e --arg p "$key" '(.projects | keys) == [$p]' "$ds_dir/claude/.claude.json" >/dev/null \
        || fail "the key is not the resolved path $key: $(cat "$ds_dir/claude/.claude.json" 2>&1)"
}

start_trust_leaves_no_temp_file() {
    ds_setup trusttmp || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_ready_run
    [[ -z $(find "$ds_dir/claude" -name '.claude.json.*') ]] || fail "leftover files: $(ls -A "$ds_dir/claude")"
}

start_writes_the_title() {
    local n
    ds_setup title || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_ready_run
    [[ $(jq -r '.["window.title"]' "$ds_dir/codeo-home/.vscode/settings.json" 2>&1) == 'codeo [home]' ]] \
        || fail "no home title: $(cat "$ds_dir/codeo-home/.vscode/settings.json" 2>&1)"
    printf '#!/usr/bin/env bash\nexit 1\n' > "$ds_dir/codeo-home/.devcontainer/scripts/window-title.sh"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos 'window-title.sh'); ((n == 1)) || fail "wanted one TODO naming window-title.sh, got $n: $ds_err"
}

start_env_vars_are_todos() {
    local n v
    ds_setup envvars || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_ready_run
    [[ $(tail -n1 <<<"$ds_out") == 'devcontainer-start: ready' && -z $ds_err ]] || fail "baseline not ready: $ds_out / $ds_err"
    for v in CLAUDE_CODE_OAUTH_TOKEN ANTHROPIC_API_KEY ANTHROPIC_BASE_URL; do
        ds_setup "env-$v" || return 0
        ds_identity || { fail 'could not set the scratch git identity'; return 0; }
        DS_SET="$v=x" STUB_GH_RC=0 STUB_GH_OUT="'project'" STUB_CLAUDE_RC=0 ds_run
        ((ds_rc == 0)) || fail "$v: exit $ds_rc"
        n=$(ds_todos "$v.*Remote Control"); ((n == 1)) || fail "$v: wanted one TODO, got $n: $ds_err"
    done
}

start_credential_variables_hide_the_login_advice() {
    local v n method
    for v in ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN; do
        ds_setup "cred-$v" || return 0
        ds_identity || { fail 'could not set the scratch git identity'; return 0; }
        DS_SET="$v=x" STUB_GH_RC=0 STUB_GH_OUT="'project'" STUB_CLAUDE_RC=1 ds_run
        ((ds_rc == 0)) || fail "$v: exit $ds_rc"
        n=$(grep -c 'claude auth login' <<<"$ds_err" || true)
        ((n == 0)) || fail "$v: claude auth login is advised: $ds_err"
        n=$(ds_todos "$v.*unset"); ((n == 1)) || fail "$v: wanted one unset TODO, got $n: $ds_err"
        if grep -q 'what is left to do' <<<"$ds_out$ds_err"; then fail "$v: a what-is-left list is printed: $ds_err"; fi
        ds_setup "cred-ok-$v" || return 0
        ds_identity || { fail 'could not set the scratch git identity'; return 0; }
        method=oauth_token
        [[ $v == ANTHROPIC_API_KEY ]] && method=api_key
        DS_SET="$v=x" STUB_GH_RC=0 STUB_GH_OUT="'project'" STUB_CLAUDE_RC=0 \
            STUB_CLAUDE_OUT="{\"loggedIn\":true,\"authMethod\":\"$method\"}" ds_run
        ((ds_rc == 0)) || fail "$v (logged in): exit $ds_rc"
        n=$(grep -c 'claude auth login' <<<"$ds_err" || true)
        ((n == 0)) || fail "$v (logged in): claude auth login is advised: $ds_err"
        n=$(ds_todos "$v.*unset"); ((n == 1)) || fail "$v (logged in): wanted one unset TODO, got $n: $ds_err"
        if grep -q 'what is left to do' <<<"$ds_out$ds_err"; then fail "$v (logged in): a what-is-left list is printed: $ds_err"; fi
    done
}

start_non_claude_ai_login_is_a_todo() {
    local n
    ds_setup authmethod || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    STUB_CLAUDE_OUT='{"loggedIn":true,"authMethod":"api_key"}' ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    n=$(ds_todos 'claude auth login'); ((n == 1)) || fail "api_key: wanted one TODO, got $n: $ds_err"
    STUB_CLAUDE_OUT='{"loggedIn":true,"authMethod":"claude.ai"}' ds_ready_run
    n=$(ds_todos 'claude auth login'); ((n == 0)) || fail "claude.ai: wanted none, got $n: $ds_err"
}

start_sets_file_mode_so_new_scripts_are_executable() {
    ds_setup filemode || return 0
    ds_on_volume
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    git -C "$ds_dir/codeo-home" config core.fileMode false
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(git -C "$ds_dir/codeo-home" config --type=bool core.fileMode) == true ]] || fail 'core.fileMode is not true after the start script'
    grep -q 'core.fileMode' <<<"$ds_out" || fail "stdout does not mention core.fileMode: $ds_out"
    ! compgen -G "$ds_dir/codeo-home/.git/filemode.*" >/dev/null || fail 'a filemode probe file was left in the git dir'
    printf '#!/bin/sh\n' > "$ds_dir/codeo-home/new.sh" && chmod +x "$ds_dir/codeo-home/new.sh" && git -C "$ds_dir/codeo-home" add new.sh
    [[ $(git -C "$ds_dir/codeo-home" ls-files -s new.sh) == 100755* ]] || fail "new.sh was not staged as 100755: $(git -C "$ds_dir/codeo-home" ls-files -s new.sh)"
}

start_leaves_file_mode_alone_when_it_is_fine() {
    local before
    ds_setup filemode-fine || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    before=$(git -C "$ds_dir/codeo-home" config --list --local)
    ds_ready_run
    [[ $(git -C "$ds_dir/codeo-home" config --list --local) == "$before" ]] || fail 'the local git config changed although core.fileMode was fine'
    ! grep -q 'core.fileMode' <<<"$ds_out$ds_err" || fail "output mentions core.fileMode: $ds_out $ds_err"
    git -C "$ds_dir/codeo-home" config --unset core.filemode
    before=$(git -C "$ds_dir/codeo-home" config --list --local)
    ds_ready_run
    [[ $(git -C "$ds_dir/codeo-home" config --list --local) == "$before" ]] || fail 'the local git config changed with core.fileMode unset'
    ! grep -q 'core.fileMode' <<<"$ds_out$ds_err" || fail "unset: output mentions core.fileMode: $ds_out $ds_err"
}

start_file_mode_that_cannot_stick_is_a_todo() {
    local n
    ds_setup filemode-stuck || return 0
    ds_on_volume
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    git -C "$ds_dir/codeo-home" config core.fileMode false
    printf '#!/usr/bin/env bash\nexit 0\n' > "$ds_dir/bin/chmod"
    chmod +x "$ds_dir/bin/chmod"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(git -C "$ds_dir/codeo-home" config --type=bool core.fileMode) == false ]] || fail 'core.fileMode was changed although the executable bit cannot stick'
    n=$(ds_todos 'update-index --chmod'); ((n == 1)) || fail "wanted one TODO naming update-index --chmod, got $n: $ds_err"
    ! compgen -G "$ds_dir/codeo-home/.git/filemode.*" >/dev/null || fail 'a filemode probe file was left in the git dir'
}

start_file_mode_that_cannot_clear_is_a_todo() {
    local n
    ds_setup filemode-sticky || return 0
    ds_on_volume
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    git -C "$ds_dir/codeo-home" config core.fileMode false
    cat > "$ds_dir/bin/chmod" <<'STUB'
#!/usr/bin/env bash
exec /usr/bin/chmod u+x -- "${@: -1}"
STUB
    chmod +x "$ds_dir/bin/chmod"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(git -C "$ds_dir/codeo-home" config --type=bool core.fileMode) == false ]] || fail 'core.fileMode was changed although the executable bit cannot be cleared'
    n=$(ds_todos 'update-index --chmod'); ((n == 1)) || fail "wanted one TODO naming update-index --chmod, got $n: $ds_err"
    ! compgen -G "$ds_dir/codeo-home/.git/filemode.*" >/dev/null || fail 'a filemode probe file was left in the git dir'
}

# ds_modes_repo: commit everything in the scratch repo (bin/run.sh at 100755, data.txt at 100644), turn core.fileMode
# off, then flip both modes on disk.
ds_modes_repo() {
    local r="$ds_dir/codeo-home"
    mkdir -p "$r/bin" || return 1
    printf '#!/bin/sh\n' > "$r/bin/run.sh" && chmod 755 "$r/bin/run.sh" || return 1
    printf 'data\n' > "$r/data.txt" && chmod 644 "$r/data.txt" || return 1
    git -C "$r" add -A && git -C "$r" -c user.name=Dev -c user.email=dev@example.com commit -q -m base || return 1
    git -C "$r" config core.fileMode false
    chmod 644 "$r/bin/run.sh" && chmod 755 "$r/data.txt"
}

start_restores_tracked_modes_before_turning_file_mode_on() {
    local r
    ds_setup restore-modes || return 0
    ds_on_volume
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_modes_repo || { fail 'could not build the scratch repo'; return 0; }
    r="$ds_dir/codeo-home"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(git -C "$r" config --type=bool core.fileMode) == true ]] || fail 'core.fileMode is not true'
    [[ -x $r/bin/run.sh ]] || fail 'bin/run.sh is not executable'
    [[ -x $r/data.txt ]] || fail 'data.txt lost its executable bit'
    [[ $(git -C "$r" status --porcelain) == ' M data.txt' ]] || fail "git status is not exactly ' M data.txt': $(git -C "$r" status --porcelain)"
    grep -q 'restored the modes of 1 tracked file (bin/run.sh)' <<<"$ds_out" || fail "stdout does not say it restored the modes of 1 tracked file (bin/run.sh): $ds_out"
}

start_keeps_an_executable_bit_the_index_does_not_record() {
    local r
    ds_setup keeps-exec || return 0
    ds_on_volume
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    r="$ds_dir/codeo-home"
    { printf "#!/bin/sh\n" > "$r/tool.sh"; chmod 644 "$r/tool.sh"; } || { fail "could not build the scratch repo"; return 0; }
    { git -C "$r" add -A; git -C "$r" -c user.name=Dev -c user.email=dev@example.com commit -q -m base; } || { fail "could not commit"; return 0; }
    chmod +x "$r/tool.sh"
    git -C "$r" config core.fileMode false
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(git -C "$r" config --type=bool core.fileMode) == true ]] || fail 'core.fileMode is not true'
    [[ -x $r/tool.sh ]] || fail 'tool.sh lost its executable bit'
    grep -q 'mode change 100644 => 100755 tool.sh' <(git -C "$r" diff --summary) || fail "git diff --summary does not show the mode change: $(git -C "$r" diff --summary)"
    ! grep -q 'restored' <<<"$ds_out" || fail "stdout mentions a restore: $ds_out"
    grep -q '100644' <(grep 'tool.sh' <<<"$ds_out") || fail "stdout does not name tool.sh and 100644: $ds_out"
}

start_names_a_file_mode_overridden_from_a_wider_scope() {
    local r
    ds_setup override-scope || return 0
    ds_on_volume
    r="$ds_dir/codeo-home"
    git -C "$r" config --unset core.filemode
    git config --file "$ds_dir/gitconfig" core.fileMode false
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(git -C "$r" config --local --type=bool core.fileMode) == true ]] || fail 'core.fileMode is not true locally'
    grep -q 'global' <(grep 'overrid' <<<"$ds_out") || fail "stdout does not say it overrode the global setting: $ds_out"
}

start_does_not_claim_an_override_the_scope_outranks() {
    local r name scope
    for name in param count worktree; do
        ds_setup "override-$name" || return 0
        ds_on_volume
        ds_identity || { fail "could not set the scratch git identity"; return 0; }
        r="$ds_dir/codeo-home"
        git -C "$r" config --unset core.filemode
        case $name in
            param) scope=command; GIT_CONFIG_PARAMETERS="'core.fileMode=false'" ds_ready_run ;;
            count) scope=command; GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.fileMode GIT_CONFIG_VALUE_0=false ds_ready_run ;;
            worktree)
                scope=worktree
                git -C "$r" config extensions.worktreeConfig true && git -C "$r" config --worktree core.fileMode false \
                    || { fail 'could not set the worktree config'; return 0; }
                ds_ready_run ;;
        esac
        ((ds_rc == 0)) || fail "$name: exit $ds_rc, wanted 0"
        [[ $(git -C "$r" config --local --type=bool core.fileMode) == true ]] || fail "$name: core.fileMode is not true locally"
        ! grep -q 'overrid' <<<"$ds_out" || fail "$name: stdout claims an override: $ds_out"
        ! grep -q 'set it to true for this clone' <<<"$ds_out" || fail "$name: stdout claims it set it to true for this clone: $ds_out"
        [[ $(ds_todos 'still false from the') == 1 ]] || fail "$name: not exactly one 'still false from the' TODO: $ds_err"
        grep -q 'update-index --chmod' <(grep 'TODO.*still false from the' <<<"$ds_err" | grep "from the $scope config") || fail "$name: the TODO does not name $scope and update-index --chmod: $ds_err"
        [[ $(tail -n1 <<<"$ds_out") != 'devcontainer-start: ready' ]] || fail "$name: stdout ends with ready: $ds_out"
    done
}

# Pins existing behaviour: a file whose mode was lost and whose content was edited is still restored and counted.
start_files_restore_and_content_edit_both_count() {
    local r
    ds_setup restore-and-edit || return 0
    ds_on_volume
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_modes_repo || { fail 'could not build the scratch repo'; return 0; }
    r="$ds_dir/codeo-home"
    printf '#!/bin/sh\necho edited\n' > "$r/bin/run.sh" || { fail 'could not edit bin/run.sh'; return 0; }
    chmod 644 "$r/bin/run.sh"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ -x $r/bin/run.sh ]] || fail 'bin/run.sh is not executable'
    grep -q 'echo edited' "$r/bin/run.sh" || fail 'bin/run.sh lost its edited content'
    grep -q 'restored the modes of 1 tracked file (bin/run.sh)' <<<"$ds_out" || fail "stdout does not say it restored the modes of 1 tracked file (bin/run.sh): $ds_out"
}

start_leaves_no_modes_file_when_interrupted() {
    local r real_git
    ds_setup interrupted || return 0
    ds_on_volume
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_modes_repo || { fail 'could not build the scratch repo'; return 0; }
    r="$ds_dir/codeo-home"
    real_git=$(command -v git)
    cat > "$ds_dir/bin/git" <<STUB
#!/usr/bin/env bash
case "\$*" in
    *"diff --raw"*)
        # \$(...) forks a subshell with the script's own cmdline: climb to the topmost ancestor that matches.
        p=\$PPID
        while pp=\$(awk '{print \$4}' "/proc/\$p/stat") && grep -q devcontainer-start.sh <(tr '\\0' ' ' < "/proc/\$pp/cmdline"); do
            p=\$pp
        done
        kill -TERM "\$p"; sleep 5; exit 1 ;;
esac
exec $real_git "\$@"
STUB
    chmod +x "$ds_dir/bin/git"
    # The "Terminated" line is the test shell's own job report; the redirect swallows it (ds_run already files the script's stderr).
    { ds_ready_run; } 2>/dev/null
    ((ds_rc != 0)) || fail 'the script exited 0 although it was sent TERM'
    ! grep -qxF 'gh auth setup-git' "$ds_dir/calls" 2>/dev/null || fail 'step 4 ran, so the script did not stop on TERM'
    ! grep -q 'devcontainer-start: ready$' <<<"$ds_out" || fail "the script ran to the end: $ds_out"
    ! compgen -G "$r/.git/modes.*" >/dev/null || fail 'a modes temp file was left in the git dir after an interrupt'
}

start_keeps_file_mode_off_when_the_mode_listing_fails() {
    local r n real_git
    ds_setup listing-fails || return 0
    ds_on_volume
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_modes_repo || { fail 'could not build the scratch repo'; return 0; }
    r="$ds_dir/codeo-home"
    real_git=$(command -v git)
    cat > "$ds_dir/bin/git" <<STUB
#!/usr/bin/env bash
case "\$*" in
    *"diff --raw"*) echo 'fatal: boom' >&2; exit 1 ;;
esac
exec $real_git "\$@"
STUB
    chmod +x "$ds_dir/bin/git"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(git -C "$r" config --type=bool core.fileMode) == false ]] || fail 'core.fileMode was turned on although the modes could not be listed'
    n=$(ds_todos 'could not be listed'); ((n == 1)) || fail "wanted one TODO saying the modes could not be listed, got $n: $ds_err"
    grep -q 'update-index --chmod' <(grep 'could not be listed' <<<"$ds_err") || fail "the TODO does not name update-index --chmod: $ds_err"
    grep -q 'fatal: boom' <(grep 'could not be listed' <<<"$ds_err") || fail "the TODO does not carry the listing's stderr: $ds_err"
    ! compgen -G "$r/.git/modes.*" >/dev/null || fail 'a modes temp file was left in the git dir'
}

start_keeps_file_mode_off_when_a_mode_cannot_be_restored() {
    local r n
    ds_setup restore-fails || return 0
    ds_on_volume
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_modes_repo || { fail 'could not build the scratch repo'; return 0; }
    r="$ds_dir/codeo-home"
    cat > "$ds_dir/bin/chmod" <<'STUB'
#!/usr/bin/env bash
case "$*" in
    *filemode.* | *--reference*) exec /usr/bin/chmod "$@" ;;
esac
exit 1
STUB
    chmod +x "$ds_dir/bin/chmod"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(git -C "$r" config --type=bool core.fileMode) == false ]] || fail 'core.fileMode was turned on although a mode could not be restored'
    [[ $(stat -c %a "$r/bin/run.sh") == 644 ]] || fail 'bin/run.sh mode changed'
    n=$(ds_todos 'update-index --chmod'); ((n == 1)) || fail "wanted one TODO naming update-index --chmod, got $n: $ds_err"
    grep -q 'bin/run.sh' <(grep 'update-index --chmod' <<<"$ds_err") || fail "the TODO does not name bin/run.sh: $ds_err"
}

start_ignores_content_edits_when_restoring_modes() {
    local r n
    ds_setup content-edit || return 0
    ds_on_volume
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_modes_repo || { fail 'could not build the scratch repo'; return 0; }
    r="$ds_dir/codeo-home"
    if ! { printf 'edited\n' > "$r/data.txt" && chmod 644 "$r/data.txt"; }; then fail 'could not edit data.txt'; return 0; fi
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(git -C "$r" config --type=bool core.fileMode) == true ]] || fail 'core.fileMode is not true'
    n=$(ds_todos 'update-index --chmod'); ((n == 0)) || fail "wanted no update-index --chmod TODO, got $n: $ds_err"
    [[ $(<"$r/data.txt") == edited ]] || fail 'data.txt content changed'
}

start_leaves_a_bind_mounted_clone_alone() {
    local r n
    ds_setup bind-modes || return 0
    ds_identity || { fail 'could not set the scratch git identity'; return 0; }
    ds_modes_repo || { fail 'could not build the scratch repo'; return 0; }
    r="$ds_dir/codeo-home"
    ds_mountinfo /home/u/src/codeo "$ds_dir/codeo-home"
    ds_ready_run
    ((ds_rc == 0)) || fail "exit $ds_rc, wanted 0"
    [[ $(git -C "$r" config --type=bool core.fileMode) == false ]] || fail 'core.fileMode was changed on a clone that is not on a volume'
    [[ $(stat -c %a "$r/bin/run.sh") == 644 ]] || fail 'bin/run.sh mode changed'
    [[ $(stat -c %a "$r/data.txt") == 755 ]] || fail 'data.txt mode changed'
    ! compgen -G "$r/.git/filemode.*" >/dev/null || fail 'a filemode probe file was left in the git dir'
    n=$(ds_todos 'not on a Docker volume'); ((n == 1)) || fail "wanted one 'not on a Docker volume' TODO, got $n: $ds_err"
    grep -q 'update-index --chmod' <(grep 'not on a Docker volume' <<<"$ds_err") || fail "the TODO does not name update-index --chmod: $ds_err"
    ! grep -q 'core.fileMode' <<<"$ds_out" || fail "stdout mentions core.fileMode: $ds_out"
}

# wt_setup <name>: a scratch git repo (committed) holding the real window-title.sh and a config naming the
# codename "codeo". Sets wt_dir, the clone's root.
wt_setup() {
    local name=$1
    [[ -n $pl_root ]] || pl_root=$(mktemp -d)
    wt_dir="$pl_root/wt-$name"
    mkdir -p "$wt_dir/.devcontainer/scripts" "$wt_dir/.codeo"
    git -C "$wt_dir" init -q || { fail 'git init failed'; return 1; }
    cp "$repo/.devcontainer/scripts/window-title.sh" "$wt_dir/.devcontainer/scripts/window-title.sh" \
        || { fail 'window-title.sh is missing'; return 1; }
    cp "$repo/.devcontainer/scripts/container-name.sh" "$wt_dir/.devcontainer/scripts/container-name.sh" \
        || { fail 'container-name.sh is missing'; return 1; }
    echo '{"codename":"codeo"}' > "$wt_dir/.codeo/config.json"
    git -C "$wt_dir" add -A
    git -C "$wt_dir" -c user.name=Dev -c user.email=dev@example.com commit -q -m fixture \
        || { fail 'git commit failed'; return 1; }
}

# wt_run [args]: runs window-title.sh from $wt_dir (or $wt_clone when set). Sets wt_rc, wt_out, wt_err.
wt_run() {
    local root=${wt_clone:-$wt_dir} errf
    errf=$(mktemp -p "$pl_root")
    wt_rc=0
    wt_out=$(PATH="${wt_path:+$wt_path:}$PATH" bash "$root/.devcontainer/scripts/window-title.sh" "$@" 2>"$errf") || wt_rc=$?
    wt_err=$(<"$errf")
}

wt_title() { jq -r '.["window.title"]' "$1/.vscode/settings.json"; }

title_is_home_without_a_lock() {
    wt_setup home || return 0
    wt_run --print
    [[ $wt_out == 'codeo [home]' ]] || fail "--print gave '$wt_out'"
    wt_run
    ((wt_rc == 0)) || fail "exit $wt_rc: $wt_err"
    [[ $wt_out == 'window-title: codeo [home]' ]] || fail "a plain run printed '$wt_out'"
    [[ $(wt_title "$wt_dir") == 'codeo [home]' ]] || fail 'settings.json lacks window.title "codeo [home]"'
}

title_ignores_a_warning_on_stderr() {
    wt_setup warn || return 0
    printf '#!/usr/bin/env bash\necho "a warning" >&2\necho "codeo [home]"\n' > "$wt_dir/.devcontainer/scripts/container-name.sh"
    wt_run --print
    ((wt_rc == 0)) || fail "exit $wt_rc: $wt_err"
    [[ $wt_out == 'codeo [home]' ]] || fail "--print gave '$wt_out'"
}

title_names_the_issue_with_a_lock() {
    wt_setup lock || return 0
    printf 'issue:   44\nbranch: feat/x\nstarted: now\n' > "$wt_dir/.codeo/active"
    wt_run --print
    [[ $wt_out == 'codeo [#44]' ]] || fail "--print gave '$wt_out'"
}

title_falls_back_to_the_clone_name() {
    wt_setup fallback || return 0
    echo '{}' > "$wt_dir/.codeo/config.json"
    wt_run --print
    [[ $wt_out == 'wt-fallback [home]' ]] || fail "--print gave '$wt_out'"
}

title_keeps_other_keys() {
    wt_setup keys || return 0
    mkdir -p "$wt_dir/.vscode"
    echo '{"editor.tabSize": 2}' > "$wt_dir/.vscode/settings.json"
    wt_run
    ((wt_rc == 0)) || fail "exit $wt_rc: $wt_err"
    jq -e '.["editor.tabSize"] == 2 and .["window.title"] == "codeo [home]"' "$wt_dir/.vscode/settings.json" >/dev/null \
        || fail 'the seeded key was lost or the title is missing'
}

title_rerun_and_worktree() {
    local n wtree
    wt_setup rerun || return 0
    wt_run; wt_run
    ((wt_rc == 0)) || fail "exit $wt_rc: $wt_err"
    n=$(grep -cxF '.vscode/settings.json' "$(git -C "$wt_dir" rev-parse --path-format=absolute --git-path info/exclude)" || true)
    ((n == 1)) || fail "exclude has the entry $n times"
    [[ -z $(git -C "$wt_dir" status --porcelain) ]] || fail 'git status is not clean'
    wtree="$pl_root/wt-rerun-tree"
    git -C "$wt_dir" worktree add -q "$wtree" -b other || { fail 'git worktree add failed'; return 0; }
    wt_clone=$wtree wt_run
    ((wt_rc == 0)) || fail "worktree: exit $wt_rc: $wt_err"
    [[ -f $wtree/.vscode/settings.json ]] || fail 'worktree: settings.json was not written'
    [[ -z $(git -C "$wtree" status --porcelain) ]] || fail 'worktree: git status is not clean'
    n=$(grep -cxF '.vscode/settings.json' "$(git -C "$wtree" rev-parse --path-format=absolute --git-path info/exclude)" || true)
    ((n == 1)) || fail "worktree: exclude has the entry $n times"
}

title_follows_the_lock_on_a_rerun() {
    wt_setup follow || return 0
    wt_run
    printf 'issue:   44\n' > "$wt_dir/.codeo/active"
    wt_run
    [[ $(wt_title "$wt_dir") == 'codeo [#44]' ]] || fail "title is '$(wt_title "$wt_dir")'"
}

title_rejects_settings_that_are_not_an_object() {
    local leg body want
    for leg in array false null multi broken jsonc; do
        case $leg in
            array)  body='[]';                want='not a JSON object' ;;
            false)  body='false';             want='not a JSON object' ;;
            null)   body='null';              want='not a JSON object' ;;
            multi)  body='{"a":1} [2]';       want='not valid JSON' ;;
            broken) body='{not json';         want='not valid JSON' ;;
            jsonc)  body=$'{ // c\n"a": 1 }'; want='not valid JSON' ;;
        esac
        wt_setup "bad-$leg" || return 0
        mkdir -p "$wt_dir/.vscode"
        printf '%s' "$body" > "$wt_dir/.vscode/settings.json"
        wt_run
        ((wt_rc == 1)) || fail "$leg: exit $wt_rc, wanted 1"
        [[ $(<"$wt_dir/.vscode/settings.json") == "$body" ]] || fail "$leg: the file was changed"
        [[ $wt_err == window-title:* && $wt_err != *$'\n'* ]] || fail "$leg: stderr was: $wt_err"
        [[ $wt_err == *"$want"* ]] || fail "$leg: stderr lacks '$want': $wt_err"
    done
}

title_writes_through_a_symlink() {
    wt_setup link || return 0
    mkdir -p "$wt_dir/.vscode"
    echo '{"a":1}' > "$pl_root/real-settings.json"
    ln -s "$pl_root/real-settings.json" "$wt_dir/.vscode/settings.json"
    wt_run
    ((wt_rc == 0)) || fail "exit $wt_rc: $wt_err"
    [[ -L $wt_dir/.vscode/settings.json ]] || fail 'the symlink was replaced'
    jq -e '.a == 1 and .["window.title"] == "codeo [home]"' "$pl_root/real-settings.json" >/dev/null \
        || fail 'the target lacks a or the title'
    wt_setup dangling || return 0
    mkdir -p "$wt_dir/.vscode"
    ln -s "$pl_root/dangling-target.json" "$wt_dir/.vscode/settings.json"
    wt_run
    ((wt_rc == 0)) || fail "dangling: exit $wt_rc: $wt_err"
    [[ -L $wt_dir/.vscode/settings.json ]] || fail 'dangling: the symlink was replaced'
    [[ $(jq -r '.["window.title"]' "$pl_root/dangling-target.json") == 'codeo [home]' ]] \
        || fail 'dangling: the target was not created with the title'
}

title_keeps_the_settings_mode() {
    local mode
    for mode in 644 600; do
        wt_setup "mode$mode" || return 0
        mkdir -p "$wt_dir/.vscode"
        echo '{"a":1}' > "$wt_dir/.vscode/settings.json"
        chmod "$mode" "$wt_dir/.vscode/settings.json"
        wt_run
        ((wt_rc == 0)) || fail "$mode: exit $wt_rc: $wt_err"
        [[ $(stat -c %a "$wt_dir/.vscode/settings.json") == "$mode" ]] \
            || fail "$mode became $(stat -c %a "$wt_dir/.vscode/settings.json")"
    done
}

title_leaves_no_temp_file_when_mv_fails() {
    local stubs
    wt_setup mvfail || return 0
    mkdir -p "$wt_dir/.vscode"
    echo '{"a":1}' > "$wt_dir/.vscode/settings.json"
    stubs="$pl_root/mv-stub"
    mkdir -p "$stubs"
    printf '#!/bin/sh\necho "mv: boom" >&2\nexit 1\n' > "$stubs/mv"
    chmod +x "$stubs/mv"
    wt_path=$stubs wt_run
    ((wt_rc == 1)) || fail "exit $wt_rc, wanted 1"
    [[ $wt_err == window-title:* && $wt_err != *$'\n'* ]] || fail "stderr was: $wt_err"
    [[ $(ls -A "$wt_dir/.vscode") == settings.json ]] || fail ".vscode holds: $(ls -A "$wt_dir/.vscode")"
}

title_does_not_rewrite_a_current_title() {
    local before after
    wt_setup current || return 0
    wt_run
    before=$(stat -c %i "$wt_dir/.vscode/settings.json")
    wt_run
    after=$(stat -c %i "$wt_dir/.vscode/settings.json")
    [[ $before == "$after" ]] || fail "inode changed $before -> $after"
    [[ $wt_out == 'window-title: codeo [home]' ]] || fail "second run printed '$wt_out'"
}

title_follows_a_released_lock() {
    wt_setup release || return 0
    wt_run
    [[ $(wt_title "$wt_dir") == 'codeo [home]' ]] || fail "first title is '$(wt_title "$wt_dir")'"
    printf 'issue:   47\n' > "$wt_dir/.codeo/active"
    wt_run
    [[ $(wt_title "$wt_dir") == 'codeo [#47]' ]] || fail "locked title is '$(wt_title "$wt_dir")'"
    rm -f "$wt_dir/.codeo/active"
    wt_run
    [[ $(wt_title "$wt_dir") == 'codeo [home]' ]] || fail "released title is '$(wt_title "$wt_dir")'"
}

title_fills_an_empty_settings_file() {
    wt_setup empty || return 0
    mkdir -p "$wt_dir/.vscode"
    : > "$wt_dir/.vscode/settings.json"
    wt_run
    ((wt_rc == 0)) || fail "exit $wt_rc: $wt_err"
    jq -e '.["window.title"] == "codeo [home]"' "$wt_dir/.vscode/settings.json" >/dev/null \
        || fail "an empty settings.json was not filled: '$(cat "$wt_dir/.vscode/settings.json")'"
}

title_strips_a_hash_from_the_lock_line() {
    wt_setup hash || return 0
    printf 'issue: #44\nbranch: feat/x\n' > "$wt_dir/.codeo/active"
    wt_run --print
    [[ $wt_out == 'codeo [#44]' ]] || fail "--print gave '$wt_out'"
    wt_run
    ((wt_rc == 0)) || fail "exit $wt_rc: $wt_err"
    [[ $(wt_title "$wt_dir") == 'codeo [#44]' ]] || fail "title is '$(wt_title "$wt_dir")'"
    printf 'issue:\t44\n' > "$wt_dir/.codeo/active"
    wt_run --print
    [[ $wt_out == 'codeo [#44]' ]] || fail "issue:<TAB>44 gave '$wt_out'"
    printf 'issue:#44\n' > "$wt_dir/.codeo/active"
    wt_run --print
    [[ $wt_out == 'codeo [#44]' ]] || fail "issue:#44 gave '$wt_out'"
    printf 'issue: ##44\n' > "$wt_dir/.codeo/active"
    wt_run --print
    [[ $wt_out == 'codeo [#44]' ]] || fail "issue: ##44 gave '$wt_out'"
    printf 'issue: x\n' > "$wt_dir/.codeo/active"
    wt_run --print
    ((wt_rc == 0)) || fail "issue: x exited $wt_rc: $wt_err"
    [[ $wt_out == 'codeo [home]' ]] || fail "issue: x gave '$wt_out'"
}

title_reports_an_unwritable_exclude() {
    local exclude
    wt_setup noexcl || return 0
    exclude=$(git -C "$wt_dir" rev-parse --path-format=absolute --git-path info/exclude)
    rm -f "$exclude"
    mkdir "$exclude"
    wt_run
    ((wt_rc == 1)) || fail "exit $wt_rc, wanted 1"
    [[ $wt_err == window-title:* && $wt_err != *$'\n'* ]] || fail "stderr was: $wt_err"
    [[ ! -e $wt_dir/.vscode/settings.json ]] || fail 'settings.json was written before the exclude entry'
    if (( $(id -u) != 0 )); then   # root ignores mode bits
        wt_setup noexcl-ro || return 0
        exclude=$(git -C "$wt_dir" rev-parse --path-format=absolute --git-path info/exclude)
        mkdir -p "$(dirname "$exclude")"
        : > "$exclude"
        chmod 444 "$exclude"
        wt_run
        chmod 644 "$exclude"
        ((wt_rc == 1)) || fail "read-only exclude: exit $wt_rc, wanted 1"
        [[ $wt_err == window-title:* && $wt_err != *$'\n'* ]] || fail "read-only exclude: stderr was: $wt_err"
        [[ ! -e $wt_dir/.vscode/settings.json ]] || fail 'read-only exclude: settings.json was written'
    fi
}

title_reports_an_unwritable_vscode_dir() {
    wt_setup novscode || return 0
    touch "$wt_dir/.vscode"
    wt_run
    ((wt_rc == 1)) || fail "exit $wt_rc, wanted 1"
    [[ $wt_err == window-title:* && $wt_err != *$'\n'* ]] || fail "stderr was: $wt_err"
}

title_leaves_the_exclude_file_alone_when_it_has_the_entry() {
    local exclude before
    wt_setup exclkeep || return 0
    wt_run
    ((wt_rc == 0)) || fail "first run: exit $wt_rc: $wt_err"
    exclude=$(git -C "$wt_dir" rev-parse --path-format=absolute --git-path info/exclude)
    touch -d '2001-01-01 00:00:00' "$exclude"
    before=$(stat -c %y "$exclude")
    wt_run
    ((wt_rc == 0)) || fail "second run: exit $wt_rc: $wt_err"
    [[ $(stat -c %y "$exclude") == "$before" ]] || fail "info/exclude was touched: $before -> $(stat -c %y "$exclude")"
}

title_reports_a_settings_path_that_is_not_a_regular_file() {
    wt_setup notregular || return 0
    mkdir -p "$wt_dir/.vscode/settings.json"
    wt_run
    ((wt_rc == 1)) || fail "directory: exit $wt_rc, wanted 1"
    [[ $wt_err == window-title:* && $wt_err != *$'\n'* ]] || fail "directory: stderr was: $wt_err"
    [[ $wt_err == *'not a regular file'* ]] || fail "directory: stderr lacks 'not a regular file': $wt_err"
    [[ $wt_err != *'not valid JSON'* ]] || fail "directory: stderr says not valid JSON: $wt_err"
    wt_setup unreadable || return 0
    mkdir -p "$wt_dir/.vscode"
    echo '{"a":1}' > "$wt_dir/.vscode/settings.json"
    chmod 000 "$wt_dir/.vscode/settings.json"
    if [[ -r $wt_dir/.vscode/settings.json ]]; then
        chmod 644 "$wt_dir/.vscode/settings.json"
        echo 'SKIP title_reports_a_settings_path_that_is_not_a_regular_file: the tests run as a user that can read a mode-000 file'
        return 0
    fi
    wt_run
    chmod 644 "$wt_dir/.vscode/settings.json"
    ((wt_rc == 1)) || fail "unreadable: exit $wt_rc, wanted 1"
    [[ $wt_err == window-title:* && $wt_err != *$'\n'* ]] || fail "unreadable: stderr was: $wt_err"
    [[ $wt_err == *'not readable'* ]] || fail "unreadable: stderr lacks 'not readable': $wt_err"
}

# The stderr equality guards the one-line message; the two .vscode checks only catch a reordering of the temp file, since window-title.sh dies before creating it.
title_reports_a_failing_container_name_as_one_line() {
    wt_setup cnfail || return 0
    printf '#!/bin/sh\necho "container-name: first" >&2\necho "container-name: second" >&2\nexit 1\n' \
        > "$wt_dir/.devcontainer/scripts/container-name.sh"
    mkdir -p "$wt_dir/.vscode" && printf '{"editor.tabSize":2}\n' > "$wt_dir/.vscode/settings.json"
    wt_run
    ((wt_rc == 1)) || fail "exit $wt_rc, wanted 1"
    [[ $wt_err == 'window-title: could not name the container: first / second' ]] || fail "stderr was: $wt_err"
    [[ $(ls -A "$wt_dir/.vscode") == settings.json ]] || fail "the failure left something in .vscode: $(ls -A "$wt_dir/.vscode")"
    [[ $(<"$wt_dir/.vscode/settings.json") == '{"editor.tabSize":2}' ]] || fail 'the failing run changed settings.json'
}

title_outside_a_repository_says_so() {
    local d
    wt_setup norepo || return 0
    d="$pl_root/not-a-repo"
    mkdir -p "$d/.devcontainer/scripts"
    cp "$wt_dir/.devcontainer/scripts/window-title.sh" "$d/.devcontainer/scripts/"
    wt_clone=$d wt_run
    ((wt_rc == 1)) || fail "exit $wt_rc, wanted 1"
    [[ $wt_err == window-title:* && $wt_err != *$'\n'* ]] || fail "stderr was: $wt_err"
}

# st_setup <name>: like wt_setup, plus the real session-title.sh. Sets st_dir, the clone's root.
st_setup() {
    local name=$1
    wt_setup "st-$name" || return 1
    st_dir=$wt_dir
    cp "$repo/.devcontainer/scripts/session-title.sh" "$st_dir/.devcontainer/scripts/session-title.sh" \
        || { fail 'session-title.sh is missing'; return 1; }
    git -C "$st_dir" add -A
    git -C "$st_dir" -c user.name=Dev -c user.email=dev@example.com commit -q -m fixture-st \
        || { fail 'git commit failed'; return 1; }
}

# st_json <event> <session_id> [session_title [source]]: the hook's stdin fixture.
st_json() {
    local event=$1 sid=$2
    jq -cn --arg e "$event" --arg s "$sid" --arg d "$st_dir" --arg t "${3:-}" --arg src "${4:-startup}" --argjson has "$(($# >= 3 ? 1 : 0))" \
        '{hook_event_name: $e, session_id: $s, transcript_path: "/x.jsonl", cwd: $d}
         + (if $e == "SessionStart" then {source: $src} else {} end)
         + (if $has == 1 then {session_title: $t} else {} end)'
}

# st_exec [remote]: runs session-title.sh with the caller's stdin, REMOTE_CONTAINERS=<remote> (default true;
# "unset" leaves it out) from /, CODEO_CMD_MODE unset unless ST_CMD_MODE is non-empty (then set to its value),
# and PATH=$ST_PATH when that is set.
st_exec() {
    local remote=${1:-true} envs=()
    [[ $remote == unset ]] || envs=("REMOTE_CONTAINERS=$remote")
    [[ -z ${ST_CMD_MODE:-} ]] || envs+=("CODEO_CMD_MODE=$ST_CMD_MODE")
    [[ -z ${ST_PATH:-} ]] || envs+=("PATH=$ST_PATH")
    cd / && env -u REMOTE_CONTAINERS -u CODEO_CMD_MODE "CODEO_SANDBOX_MARK=${ST_MARK:-$pl_root/no-such-sandbox-mark}" "${envs[@]}" bash "$st_dir/.devcontainer/scripts/session-title.sh"
}

# st_run <stdin> [remote]: runs st_exec on <stdin>. Sets st_rc, st_out, st_err.
st_run() {
    local input=$1 errf
    errf=$(mktemp -p "$pl_root")
    st_rc=0
    st_out=$(st_exec "${2:-true}" <<<"$input" 2>"$errf") || st_rc=$?
    st_err=$(<"$errf")
}

st_title() { jq -r '.hookSpecificOutput.sessionTitle' <<<"$st_out"; }
st_event() { jq -r '.hookSpecificOutput.hookEventName' <<<"$st_out"; }

# st_silent <label>: the last st_run printed nothing and exited 0.
st_silent() {
    ((st_rc == 0)) || fail "$1: exit $st_rc"
    [[ -z $st_out ]] || fail "$1: stdout '$st_out'"
    [[ -z $st_err ]] || fail "$1: stderr '$st_err'"
}

st_sid=a21b9973-0000-4000-8000-000000000000
st_sid_b=b3c4d5e6-0000-4000-8000-000000000000
st_sid_c=c4d5e6f7-0000-4000-8000-000000000000
st_sid_d=d5e6f708-0000-4000-8000-000000000000

st_seq_file() { printf '%s' "$st_dir/.git/codeo/session-seq"; }

session_title_names_home_and_the_id() {
    st_setup home || return 0
    st_run "$(st_json SessionStart $st_sid)"
    ((st_rc == 0)) || fail "exit $st_rc"
    [[ -z $st_err ]] || fail "stderr '$st_err'"
    [[ -n $st_out && $st_out != *$'\n'* ]] || fail "not one line: '$st_out'"
    [[ $(st_event) == SessionStart ]] || fail "event '$(st_event)'"
    [[ $(st_title) == 'codeo [home] · 00-a21b9973' ]] || fail "title '$(st_title)'"
}

session_title_names_the_issue_with_a_lock() {
    st_setup lock || return 0
    printf 'issue:   45\nbranch: feat/x\nstarted: now\n' > "$st_dir/.codeo/active"
    st_run "$(st_json SessionStart $st_sid)"
    [[ $(st_title) == 'codeo [#45] · 00-a21b9973' ]] || fail "title '$(st_title)'"
}

session_title_cmd_mode_titles_home_and_the_issue() {
    st_setup cmd-mode || return 0
    local ST_CMD_MODE=1
    st_run "$(st_json SessionStart $st_sid)" unset
    [[ $(st_title) == 'codeo [home] · 00-a21b9973' ]] || fail "no lock: title '$(st_title)'"
    printf 'issue:   113\nbranch: feat/x\nstarted: now\n' > "$st_dir/.codeo/active"
    st_run "$(st_json SessionStart $st_sid)" unset
    [[ $(st_title) == 'codeo [#113] · 00-a21b9973' ]] || fail "lock: title '$(st_title)'"
}

session_title_in_cmd_mode_accepts_any_value() {
    st_setup cmd-mode-any || return 0
    local ST_CMD_MODE=true
    st_run "$(st_json SessionStart $st_sid)" unset
    [[ $(st_title) == 'codeo [home] · 00-a21b9973' ]] || fail "title '$(st_title)'"
}

session_title_cmd_mode_writes_no_vscode_settings() {
    st_setup cmd-mode-vscode || return 0
    local ST_CMD_MODE=1 exclude
    st_run "$(st_json SessionStart $st_sid)" unset
    [[ -n $st_out ]] || fail 'no title printed'
    [[ ! -e $st_dir/.vscode ]] || fail '.vscode was created'
    exclude=$(git -C "$st_dir" rev-parse --path-format=absolute --git-path info/exclude)
    ! grep -q '\.vscode' "$exclude" 2>/dev/null || fail 'info/exclude names .vscode'
}

session_title_with_both_variables_still_refreshes_the_window_title() {
    st_setup both || return 0
    local ST_CMD_MODE=1 f=$st_dir/.vscode/settings.json
    st_run "$(st_json SessionStart $st_sid)" true
    [[ $(jq -r '."window.title"' "$f") == 'codeo [home]' ]] || fail "window.title $(jq -r '."window.title"' "$f" 2>&1)"
}

session_title_in_a_sandbox_names_the_issue() {
    st_setup sandbox || return 0
    local ST_MARK=$pl_root/sandbox-mark f=$st_dir/.vscode/settings.json
    : >"$ST_MARK"
    printf 'issue:   99\nbranch: feat/x\nstarted: now\n' >"$st_dir/.codeo/active"
    st_run "$(st_json SessionStart $st_sid)" unset
    ((st_rc == 0)) || fail "exit $st_rc"
    [[ $(st_title) == 'codeo [#99] · 00-a21b9973' ]] || fail "title '$(st_title)'"
    [[ $(jq -r '."window.title"' "$f") == 'codeo [#99]' ]] || fail "window.title $(jq -r '."window.title"' "$f" 2>&1)"
}

session_title_is_silent_with_no_marker() {
    st_setup no-marker || return 0
    st_run "$(st_json SessionStart $st_sid)" unset
    st_silent 'no marker'
    [[ ! -e $st_dir/.vscode ]] || fail '.vscode was created'
}

session_title_on_a_prompt_after_clear() {
    st_setup prompt || return 0
    st_run "$(st_json UserPromptSubmit $st_sid)"
    [[ $(st_event) == UserPromptSubmit ]] || fail "event '$(st_event)'"
    [[ $(st_title) == 'codeo [home] · 00-a21b9973' ]] || fail "title '$(st_title)'"
}

session_title_keeps_an_existing_title() {
    st_setup keep || return 0
    st_run "$(st_json SessionStart $st_sid 'my name')"
    st_silent SessionStart
    st_run "$(st_json UserPromptSubmit $st_sid 'my name')"
    st_silent UserPromptSubmit
}

session_title_is_silent_outside_a_dev_container() {
    st_setup outside || return 0
    local remote
    for remote in unset false 1; do
        st_run "$(st_json SessionStart $st_sid)" "$remote"
        st_silent "REMOTE_CONTAINERS=$remote"
    done
}

session_title_is_silent_on_bad_input() {
    st_setup bad || return 0
    st_run ''; st_silent 'empty stdin'
    st_run '{not json'; st_silent 'invalid json'
    st_run '{"hook_event_name":"SessionStart"}'; st_silent 'no id'
    st_run "$(st_json SessionStart abc)"; st_silent 'short id'
    st_run "$(st_json PreToolUse $st_sid)"; st_silent 'other event'
}

session_title_is_silent_when_the_title_script_fails() {
    st_setup fails || return 0
    local script=$st_dir/.devcontainer/scripts/window-title.sh
    rm -f "$script"
    st_run "$(st_json SessionStart $st_sid)"; st_silent 'missing'
    printf '#!/usr/bin/env bash\necho boom >&2\nexit 1\n' > "$script"
    st_run "$(st_json SessionStart $st_sid)"; st_silent 'failing'
    printf '#!/usr/bin/env bash\nexit 0\n' > "$script"
    st_run "$(st_json SessionStart $st_sid)"; st_silent 'empty'
}

session_title_escapes_the_codename() {
    st_setup escape || return 0
    jq -n '{codename: "co\"de\\o"}' > "$st_dir/.codeo/config.json"
    st_run "$(st_json SessionStart $st_sid)"
    jq -e . <<<"$st_out" >/dev/null || fail "not valid JSON: '$st_out'"
    [[ $(st_title) == 'co"de\o [home]'* ]] || fail "title '$(st_title)'"
}

session_title_treats_a_leading_newline_as_a_title() {
    st_setup newline || return 0
    st_run "$(st_json UserPromptSubmit $st_sid $'\nmy name')"
    st_silent 'leading newline'
    printf 'issue:   47\nbranch: feat/x\nstarted: now\n' > "$st_dir/.codeo/active"
    st_run "$(st_json UserPromptSubmit $st_sid $'\nfoo · a21b9973')"
    st_silent 'newline before the sid suffix'
}

session_title_replaces_its_own_title_when_the_lock_changes() {
    st_setup own || return 0
    printf 'issue:   47\nbranch: feat/x\nstarted: now\n' > "$st_dir/.codeo/active"
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · 00-a21b9973')"
    [[ $(st_title) == 'codeo [#47] · 00-a21b9973' ]] || fail "title '$(st_title)'"
    rm -f "$st_dir/.codeo/active"
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [#47] · 00-a21b9973')"
    [[ $(st_title) == 'codeo [home] · 00-a21b9973' ]] || fail "title '$(st_title)'"
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · 00-a21b9973')"
    st_silent 'current title'
    printf 'issue:   47\nbranch: feat/x\nstarted: now\n' > "$st_dir/.codeo/active"
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · 00-ffffffff')"
    [[ $(st_title) == 'codeo [#47] · 00-a21b9973' ]] || fail "forked title '$(st_title)'"
}

session_title_numbers_sessions_in_order() {
    st_setup order || return 0
    local sid n=0
    for sid in $st_sid $st_sid_b $st_sid_c; do
        st_run "$(st_json SessionStart $sid)"
        [[ $(st_title) == "codeo [home] · 0$n-${sid:0:8}" ]] || fail "title '$(st_title)', wanted number 0$n"
        n=$((n + 1))
    done
}

session_title_keeps_a_sessions_number() {
    st_setup keeps-number || return 0
    st_run "$(st_json SessionStart $st_sid)"
    st_run "$(st_json SessionStart $st_sid_b)"
    st_run "$(st_json UserPromptSubmit $st_sid)"
    [[ $(st_title) == 'codeo [home] · 00-a21b9973' ]] || fail "title '$(st_title)'"
    [[ $(grep -c . "$(st_seq_file)") == 2 ]] || fail "ledger has $(grep -c . "$(st_seq_file)") lines"
}

session_title_clear_and_fork_take_the_next_number() {
    st_setup clear-fork || return 0
    st_run "$(st_json SessionStart $st_sid)"
    st_run "$(st_json UserPromptSubmit $st_sid_b)"
    [[ $(st_title) == 'codeo [home] · 01-b3c4d5e6' ]] || fail "clear: title '$(st_title)'"
    st_run "$(st_json SessionStart $st_sid_c 'codeo [home] · 00-a21b9973' fork)"
    [[ $(st_title) == 'codeo [home] · 02-c4d5e6f7' ]] || fail "fork: title '$(st_title)'"
}

session_title_resume_keeps_its_number() {
    st_setup resume || return 0
    st_run "$(st_json SessionStart $st_sid)"
    st_run "$(st_json SessionStart $st_sid_b)"
    st_run "$(st_json SessionStart $st_sid 'codeo [home] · 00-a21b9973' resume)"
    st_silent 'resume, same id'
    st_run "$(st_json SessionStart $st_sid_d 'codeo [home] · 00-a21b9973' resume)"
    [[ $(st_title) == 'codeo [home] · 00-d5e6f708' ]] || fail "resume, new id: title '$(st_title)'"
    st_run "$(st_json UserPromptSubmit $st_sid_d)"
    [[ $(st_title) == 'codeo [home] · 00-d5e6f708' ]] || fail "later prompt: title '$(st_title)'"
}

session_title_wraps_after_ff() {
    st_setup wrap || return 0
    mkdir -p "$(dirname "$(st_seq_file)")"
    printf 'FE aaaaaaaa-0000\nFF bbbbbbbb-0000\n' >"$(st_seq_file)"
    st_run "$(st_json SessionStart $st_sid)"
    [[ $(st_title) == 'codeo [home] · 00-a21b9973' ]] || fail "title '$(st_title)'"
    st_run "$(st_json SessionStart $st_sid_b)"
    [[ $(st_title) == 'codeo [home] · 01-b3c4d5e6' ]] || fail "after the wrap, the next fresh title follows the last number given out: '$(st_title)'"
}

session_title_ledger_path_needs_no_path_format() {
    st_setup no-path-format || return 0
    local bin=$pl_root/old-git-bin real
    real=$(command -v git)
    mkdir -p "$bin"
    {
        printf '#!/usr/bin/env bash\n'
        printf 'for a in "$@"; do\n'
        printf '    [[ $a == --path-format* ]] && { echo "error: unknown option" >&2; exit 129; }\n'
        printf 'done\n'
        printf 'exec %q "$@"\n' "$real"
    } >"$bin/git"
    chmod +x "$bin/git"
    ST_PATH=$bin:$PATH st_run "$(st_json SessionStart $st_sid)"
    ((st_rc == 0)) || fail "exit $st_rc"
    [[ -z $st_err ]] || fail "stderr '$st_err'"
    [[ $(st_title) == 'codeo [home] · 00-a21b9973' ]] || fail "title '$(st_title)'"
    [[ -f $(st_seq_file) ]] || fail 'no ledger under .git/codeo/session-seq'
}

session_title_clear_with_an_inherited_numbered_title() {
    st_setup clear-inherited || return 0
    st_run "$(st_json SessionStart $st_sid)"
    st_run "$(st_json UserPromptSubmit $st_sid_b 'codeo [home] · 00-a21b9973')"
    [[ $(st_title) == 'codeo [home] · 01-b3c4d5e6' ]] || fail "prompt: title '$(st_title)'"
    st_run "$(st_json SessionStart $st_sid_c 'codeo [home] · 00-a21b9973' clear)"
    [[ $(st_title) == 'codeo [home] · 02-c4d5e6f7' ]] || fail "clear: title '$(st_title)'"
}

session_title_counts_per_clone() {
    local first second
    st_setup clone-a || return 0
    first=$st_dir
    st_run "$(st_json SessionStart $st_sid)"
    [[ $(st_title) == 'codeo [home] · 00-a21b9973' ]] || fail "clone a, first: '$(st_title)'"
    st_setup clone-b || return 0
    st_run "$(st_json SessionStart $st_sid)"
    [[ $(st_title) == 'codeo [home] · 00-a21b9973' ]] || fail "clone b, first: '$(st_title)'"
    second=$st_dir
    st_dir=$first
    st_run "$(st_json SessionStart $st_sid_b)"
    [[ $(st_title) == 'codeo [home] · 01-b3c4d5e6' ]] || fail "clone a, second: '$(st_title)'"
    st_dir=$second
    st_run "$(st_json SessionStart $st_sid_b)"
    [[ $(st_title) == 'codeo [home] · 01-b3c4d5e6' ]] || fail "clone b, second: '$(st_title)'"
}

session_title_lock_change_keeps_the_number() {
    st_setup lock-number || return 0
    printf 'issue:   47\nbranch: feat/x\nstarted: now\n' > "$st_dir/.codeo/active"
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · 1A-a21b9973')"
    [[ $(st_title) == 'codeo [#47] · 1A-a21b9973' ]] || fail "lock: title '$(st_title)'"
    rm -f "$st_dir/.codeo/active"
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [#47] · 1A-a21b9973')"
    [[ $(st_title) == 'codeo [home] · 1A-a21b9973' ]] || fail "unlock: title '$(st_title)'"
}

session_title_moves_an_old_shape_title() {
    st_setup old-shape || return 0
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · a21b9973')"
    [[ $(st_title) == 'codeo [home] · 00-a21b9973' ]] || fail "own: title '$(st_title)'"
    st_run "$(st_json UserPromptSubmit $st_sid_b 'codeo [home] · ffffffff')"
    [[ $(st_title) == 'codeo [home] · 01-b3c4d5e6' ]] || fail "other: title '$(st_title)'"
}

session_title_keeps_a_renamed_title() {
    st_setup renamed || return 0
    printf 'issue:   47\nbranch: feat/x\nstarted: now\n' > "$st_dir/.codeo/active"
    st_run "$(st_json UserPromptSubmit $st_sid 'my name')"
    st_silent 'renamed'
    st_run "$(st_json UserPromptSubmit $st_sid 'my name · a21b9973')"
    st_silent 'sid suffix only'
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [x] · a21b9973')"
    st_silent 'unknown bracket'
    st_run "$(st_json UserPromptSubmit $st_sid $'\ncodeo [home] · a21b9973')"
    st_silent 'multi-line title'
    st_run "$(st_json UserPromptSubmit $st_sid 'x [home] · a21b9973')"
    st_silent 'another codename'
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · a21b997')"
    st_silent 'short suffix'
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · A21B9973')"
    st_silent 'upper-case suffix'
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · a21b997g')"
    st_silent 'non-hex suffix'
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · 1a-a21b9973')"
    st_silent 'lower-case number'
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · 1-a21b9973')"
    st_silent 'one-digit number'
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · 1A-a21b997')"
    st_silent 'numbered, short suffix'
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · 1A-A21B9973')"
    st_silent 'numbered, upper-case suffix'
    st_run "$(st_json UserPromptSubmit $st_sid 'x [home] · 1A-a21b9973')"
    st_silent 'numbered, another codename'
    [[ ! -e $(st_seq_file) ]] || fail 'a renamed session spent a number'
}

session_title_refreshes_the_window_title() {
    st_setup window || return 0
    local f=$st_dir/.vscode/settings.json
    st_run "$(st_json UserPromptSubmit $st_sid)"
    [[ $(jq -r '."window.title"' "$f") == 'codeo [home]' ]] || fail "no lock: $(jq -r '."window.title"' "$f")"
    printf 'issue:   47\nbranch: feat/x\nstarted: now\n' > "$st_dir/.codeo/active"
    st_run "$(st_json UserPromptSubmit $st_sid 'my name')"
    [[ $(jq -r '."window.title"' "$f") == 'codeo [#47]' ]] || fail "lock: $(jq -r '."window.title"' "$f")"
    rm -f "$st_dir/.codeo/active"
    st_run "$(st_json UserPromptSubmit $st_sid 'my name')"
    st_silent 'renamed'
    [[ $(jq -r '."window.title"' "$f") == 'codeo [home]' ]] || fail "released: $(jq -r '."window.title"' "$f")"
}

session_title_hooks_are_registered() {
    local f=$repo/.claude/settings.json
    local cmd='f="${CLAUDE_PROJECT_DIR}/.devcontainer/scripts/session-title.sh"; [ -f "$f" ] && bash "$f" || true' hook
    hook="$(jq -cn --arg c "$cmd" '{type:"command",command:$c,timeout:10}')"
    jq -e '.enabledPlugins["codeo@codeo"] == true' "$f" >/dev/null || fail "codeo plugin not enabled"
    jq -e '.hooks | has("SessionStart") and has("UserPromptSubmit")' "$f" >/dev/null || fail "SessionStart or UserPromptSubmit hook event missing"
    jq -e --argjson hook "$hook" '.hooks.SessionStart[0] == {matcher:"startup|resume|fork", hooks:[$hook]}' "$f" >/dev/null \
        || fail "SessionStart first group is not the session-title hook"
    jq -e --argjson hook "$hook" '.hooks.UserPromptSubmit[0] == {hooks:[$hook]}' "$f" >/dev/null \
        || fail "UserPromptSubmit first group is not the session-title hook"
    jq -e --argjson hook "$hook" '[.hooks[][].hooks[] | select(. != $hook) | .command] | all(contains("CLAUDE_CODE_REMOTE"))' "$f" >/dev/null \
        || fail "a hook other than session-title is not gated on CLAUDE_CODE_REMOTE"
}

# The registered command runs the script when it is there and is silent, exit 0, when it is not.
session_title_hook_command_survives_a_missing_script() {
    local cmd rc out err errf
    st_setup missing-script || return 0
    cmd=$(jq -r '.hooks.UserPromptSubmit[0].hooks[0].command' "$repo/.claude/settings.json")
    errf=$(mktemp -p "$pl_root")
    rc=0
    out=$(cd / && env -u REMOTE_CONTAINERS REMOTE_CONTAINERS=true CLAUDE_PROJECT_DIR="$st_dir" bash -c "$cmd" \
        <<<"$(st_json SessionStart $st_sid)" 2>"$errf") || rc=$?
    err=$(<"$errf")
    ((rc == 0)) || fail "with the script present: exit $rc"
    [[ -z $err ]] || fail "with the script present: stderr '$err'"
    [[ $(jq -r '.hookSpecificOutput.sessionTitle' <<<"$out") == 'codeo [home] · 00-a21b9973' ]] \
        || fail "with the script present: stdout '$out'"
    rm "$st_dir/.devcontainer/scripts/session-title.sh"
    rc=0
    out=$(cd / && env -u REMOTE_CONTAINERS REMOTE_CONTAINERS=true CLAUDE_PROJECT_DIR="$st_dir" bash -c "$cmd" \
        </dev/null 2>"$errf") || rc=$?
    err=$(<"$errf")
    ((rc == 0)) || fail "with the script removed: exit $rc"
    [[ -z $out ]] || fail "with the script removed: stdout '$out'"
    [[ -z $err ]] || fail "with the script removed: stderr '$err'"
}

session_title_concurrent_starts_get_different_numbers() {
    st_setup concurrent || return 0
    local i nums=() sorted
    for i in 0 1 2 3 4 5 6 7; do
        st_json SessionStart "e${i}000000-0000-4000-8000-000000000000" >"$pl_root/conc-in-$i"
    done
    for i in 0 1 2 3 4 5 6 7; do
        st_exec <"$pl_root/conc-in-$i" >"$pl_root/conc-out-$i" 2>"$pl_root/conc-err-$i" &
    done
    wait
    for i in 0 1 2 3 4 5 6 7; do
        [[ ! -s $pl_root/conc-err-$i ]] || fail "run $i: stderr '$(<"$pl_root/conc-err-$i")'"
        nums+=("$(jq -r '.hookSpecificOutput.sessionTitle' "$pl_root/conc-out-$i" | sed -E 's/^.* · ([0-9A-F]{2})-.*$/\1/')")
    done
    sorted=$(printf '%s\n' "${nums[@]}" | sort | tr '\n' ' ')
    [[ ${sorted% } == '00 01 02 03 04 05 06 07' ]] || fail "numbers were: ${nums[*]}"
}

session_title_falls_back_to_the_old_shape() {
    st_setup fallback || return 0
    mkdir -p "$(st_seq_file)"
    st_run "$(st_json SessionStart $st_sid)"
    ((st_rc == 0)) || fail "exit $st_rc"
    [[ -z $st_err ]] || fail "stderr '$st_err'"
    [[ $(st_title) == 'codeo [home] · a21b9973' ]] || fail "title '$(st_title)'"
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · a21b9973')"
    st_silent 'old shape already set'
    st_run "$(st_json UserPromptSubmit $st_sid 'codeo [home] · 00-a21b9973')"
    st_silent 'own number kept'
}

session_title_fallback_survives_a_missing_flock() {
    st_setup no-flock || return 0
    local bin=$pl_root/no-flock-bin t
    mkdir -p "$bin"
    for t in bash jq git dirname basename mktemp mv rm mkdir cat sed awk grep tr cut head tail sort env readlink date hostname uname id; do
        command -v "$t" >/dev/null 2>&1 || continue
        ln -s "$(command -v "$t")" "$bin/$t" || { echo "SKIP session_title_fallback_survives_a_missing_flock: could not link $t"; return 0; }
    done
    ST_PATH=$bin st_run "$(st_json SessionStart $st_sid)"
    ((st_rc == 0)) || fail "exit $st_rc"
    [[ -z $st_err ]] || fail "stderr '$st_err'"
    [[ $(st_title) == 'codeo [home] · a21b9973' ]] || fail "title '$(st_title)'"
}

session_title_ignores_a_garbage_ledger() {
    st_setup garbage || return 0
    mkdir -p "$(dirname "$(st_seq_file)")"
    printf 'hello\n\nZZ x\n' >"$(st_seq_file)"
    st_run "$(st_json SessionStart $st_sid)"
    [[ $(st_title) == 'codeo [home] · 00-a21b9973' ]] || fail "title '$(st_title)'"
}

session_title_trims_the_ledger() {
    st_setup trim || return 0
    local i
    mkdir -p "$(dirname "$(st_seq_file)")"
    for i in $(seq 0 299); do printf '%02X s%07d\n' $((i % 256)) "$i"; done >"$(st_seq_file)"
    st_run "$(st_json SessionStart $st_sid)"
    # The last seeded line is number 299 % 256 = 43 = 2B, so the next is 2C.
    [[ $(st_title) == 'codeo [home] · 2C-a21b9973' ]] || fail "title '$(st_title)'"
    [[ $(grep -c . "$(st_seq_file)") == 256 ]] || fail "ledger has $(grep -c . "$(st_seq_file)") lines"
    [[ $(tail -n 1 "$(st_seq_file)") == '2C a21b9973-0000-4000-8000-000000000000' ]] || fail "last line '$(tail -n 1 "$(st_seq_file)")'"
}

session_title_unreadable_ledger_falls_back_quietly() {
    st_setup unreadable-ledger || return 0
    mkdir -p "$(dirname "$(st_seq_file)")"
    echo '00 aaaaaaaa-0000' >"$(st_seq_file)"
    chmod 000 "$(st_seq_file)"
    if [[ -r $(st_seq_file) ]]; then
        chmod 644 "$(st_seq_file)"
        echo 'SKIP session_title_unreadable_ledger_falls_back_quietly: the tests run as a user that can read a mode-000 file'
        return 0
    fi
    st_run "$(st_json SessionStart $st_sid)"
    chmod 644 "$(st_seq_file)"
    ((st_rc == 0)) || fail "exit $st_rc"
    [[ -z $st_err ]] || fail "stderr '$st_err'"
    [[ $(st_title) == 'codeo [home] · a21b9973' ]] || fail "title '$(st_title)'"
}

session_title_resume_does_not_reuse_a_number() {
    st_setup resume-reuse || return 0
    st_run "$(st_json SessionStart $st_sid)"
    st_run "$(st_json SessionStart $st_sid_b)"
    st_run "$(st_json SessionStart $st_sid_d 'codeo [home] · 00-a21b9973' resume)"
    [[ $(st_title) == 'codeo [home] · 00-d5e6f708' ]] || fail "resume: title '$(st_title)'"
    st_run "$(st_json SessionStart $st_sid_c)"
    [[ $(st_title) == 'codeo [home] · 02-c4d5e6f7' ]] || fail "fresh: title '$(st_title)'"
}

# Every dev container script is committed 100755 (a file git does not track yet needs the bit on disk).
scripts_are_committed_executable() {
    local f rel mode
    for f in "$repo"/.devcontainer/scripts/*.sh; do
        rel=${f#"$repo"/}
        mode=$(git -C "$repo" ls-files -s -- "$rel" | cut -d' ' -f1)
        if [[ -z $mode ]]; then
            [[ -x $f ]] || fail "$rel is untracked and not executable"
        else
            [[ $mode == 100755 ]] || fail "$rel is committed with mode $mode, not 100755"
        fi
    done
}

docs_say_two_same_named_containers_cannot_both_exist() {
    local readme="$repo/.devcontainer/README.md" log="$repo/CHANGELOG.md"
    ! grep -q 'cannot run at once' "$readme" || fail 'the README still says cannot run at once'
    ! grep -q 'cannot run at once' "$log" || fail 'CHANGELOG.md still says cannot run at once'
    grep -q 'cannot both exist' "$readme" || fail 'the README lacks "cannot both exist"'
    grep -q 'name already in use' "$readme" || fail 'the README lacks "name already in use"'
}

docs_readme_describes_folder_trust() {
    local readme="$repo/.devcontainer/README.md"
    grep -q 'hasTrustDialogAccepted' "$readme" || fail 'the README lacks hasTrustDialogAccepted'
    grep -q 'Trust this folder' "$readme" || fail 'the README lacks "Trust this folder"'
}

docs_describe_open_of_a_container() {
    local f
    for f in .devcontainer/README.md docs/container-templates.md docs/setting-up.md docs/quickstart.md docs/troubleshooting.md .sbx/README.md; do
        if grep -q 'open works on sandboxes only' "$repo/$f"; then fail "$f: still says open works on sandboxes only"; fi
        if grep -q 'works on a sandbox only' "$repo/$f"; then fail "$f: still says open works on a sandbox only"; fi
        if grep -q 'the sandbox forms of `open`' "$repo/$f"; then fail "$f: still lists only the sandbox forms of open"; fi
        if grep -q '`open` asks only when neither' "$repo/$f"; then fail "$f: still says open asks only without a kind flag"; fi
    done
    grep -q -- '--override "<words>"` on `codeo rm`, `codeo shell`, `codeo open` and `codeo issue`' "$repo/.devcontainer/README.md" || fail 'the README override paragraph does not name codeo open'
    if grep -q 'where it is required' "$repo/.devcontainer/codeo"; then fail 'the codeo help still calls CODEO_SSH_HOST required'; fi
}

docs_changelog_names_folder_trust() {
    grep -q 'Trust this folder' "$repo/CHANGELOG.md" || fail 'CHANGELOG.md lacks "Trust this folder"'
}

docs_changelog_names_the_replay_sed_and_the_folder_limit() {
    local log="$repo/CHANGELOG.md"
    grep -q 'tests/replay.test.sh' <(grep '(#52)' "$log") || fail 'the #52 bullet does not name tests/replay.test.sh'
    grep -q 'my project' "$log" || fail 'CHANGELOG.md does not state the folder-name limit (my project)'
}

every_plugins_test_is_listed() {
    local src name listed
    src=$(<"$repo/tests/devcontainer.test.sh")
    listed=" ${cases[*]} "
    while IFS= read -r name; do
        [[ "$listed" == *" $name "* ]] || fail "$name is defined but not listed in cases=( ... )"
    done < <(grep -oE '^plugins_[A-Za-z0-9_]+\(\)' <<<"$src" | tr -d '()')
}

# hm_run [VAR=value...]: runs host-mode.sh with only the given mode variables. Sets hm_rc, hm_out, hm_err.
hm_run() {
    local errf
    errf=$(mktemp -p "$iso_dir")
    hm_rc=0
    hm_out=$(env -u CODEO_HOST_MODE -u ANTIGRAVITY_AGENT -u ANTIGRAVITY_CONVERSATION_ID "$@" \
        bash "$repo/.devcontainer/scripts/host-mode.sh" 2>"$errf") || hm_rc=$?
    hm_err=$(cat "$errf")
}

# hm_prints <mode> [VAR=value...]: host-mode.sh exits 0 printing <mode> and nothing on stderr.
hm_prints() {
    local want=$1
    shift
    hm_run "$@"
    [[ $hm_rc == 0 && $hm_out == "$want" && -z $hm_err ]] \
        || fail "with '$*': wanted '$want', got exit $hm_rc out '$hm_out' err '$hm_err'"
}

host_mode_defaults_to_claude() {
    hm_prints claude
    # Only the two variables the launcher's auto-detect reads select agy.
    hm_prints claude ANTIGRAVITY_PROJECT_ID=p
    hm_prints claude CODEO_HOST_MODE=claude ANTIGRAVITY_AGENT=1
}

host_mode_empty_override_is_unset() {
    hm_prints claude CODEO_HOST_MODE=
    hm_prints agy CODEO_HOST_MODE= ANTIGRAVITY_AGENT=1
}

host_mode_reads_antigravity_env() {
    hm_prints agy ANTIGRAVITY_AGENT=1
    hm_prints agy ANTIGRAVITY_CONVERSATION_ID=c
    hm_prints agy CODEO_HOST_MODE=agy
}

host_mode_rejects_other_values() {
    hm_run CODEO_HOST_MODE=gemini
    [[ $hm_rc == 2 && -z $hm_out && $hm_err == "host-mode: CODEO_HOST_MODE must be claude or agy (got 'gemini')" ]] \
        || fail "exit $hm_rc out '$hm_out' err '$hm_err'"
}

# ar_run [VAR=value...]: runs codeo-root.sh under agy against the scratch plugins dir $ar_dir. Sets ar_rc, ar_out, ar_err.
ar_run() {
    ar_rc=0
    ar_out=$(env -u CODEO_ROOT -u ANTIGRAVITY_AGENT -u ANTIGRAVITY_CONVERSATION_ID HOME="$ar_dir/home" \
        CLAUDE_CONFIG_DIR="$ar_dir/cfg" CODEO_HOST_MODE=agy "$@" \
        bash "$repo/.devcontainer/scripts/codeo-root.sh" 2>"$ar_dir/err") || ar_rc=$?
    ar_err=$(cat "$ar_dir/err")
}

codeo_root_finds_the_agy_plugin() {
    local d
    ar_dir=$(mktemp -d -p "$iso_dir")
    for d in agy/codeo home/.gemini/config/plugins/codeo claude override; do
        mkdir -p "$ar_dir/$d/scripts"
        : >"$ar_dir/$d/scripts/lock.sh"
    done
    mkdir -p "$ar_dir/cfg/plugins"
    printf '{"plugins":{"codeo@codeo":[{"installPath":"%s"}]}}\n' "$ar_dir/claude" \
        >"$ar_dir/cfg/plugins/installed_plugins.json"
    ar_run CODEO_AGY_PLUGINS_DIR="$ar_dir/agy"
    [[ $ar_rc == 0 && $ar_out == "$ar_dir/agy/codeo" ]] || fail "plugins dir: exit $ar_rc '$ar_out' $ar_err"
    ar_run CODEO_AGY_PLUGINS_DIR=
    [[ $ar_rc == 0 && $ar_out == "$ar_dir/home/.gemini/config/plugins/codeo" ]] || fail "default dir: exit $ar_rc '$ar_out' $ar_err"
    ar_run CODEO_AGY_PLUGINS_DIR="$ar_dir/agy" CODEO_ROOT="$ar_dir/override"
    [[ $ar_rc == 0 && $ar_out == "$ar_dir/override" ]] || fail "CODEO_ROOT: exit $ar_rc '$ar_out' $ar_err"
    # No agy install: the claude registry's codeo is another engine's, never taken.
    ar_run CODEO_AGY_PLUGINS_DIR="$ar_dir/none"
    [[ $ar_rc == 1 && -z $ar_out && $ar_err == codeo-root:* && $ar_err != *$'\n'* ]] || fail "no install: exit $ar_rc '$ar_out' '$ar_err'"
    ar_run CODEO_HOST_MODE=gemini
    [[ $ar_rc == 2 && -z $ar_out && $ar_err == host-mode:* ]] || fail "bad mode: exit $ar_rc '$ar_out' '$ar_err'"
}

cases=(
    config_has_codename_pin_and_suite_path
    devcontainer_json_is_valid_and_runs_as_dev
    run_args_cap_memory_only
    run_args_name_the_container_after_its_clone
    run_args_reject_an_extra_or_duplicate_entry
    post_start_command_reruns_the_title
    volumes_hold_the_gh_login_and_the_git_config
    git_config_global_points_into_the_git_volume
    no_bind_mounts_or_secrets
    devcontainer_json_lists_claude_and_antigravity
    devcontainer_metadata_filter_builds_the_label
    no_workspace_trust_setting_in_devcontainer_json
    dockerfile_is_ubuntu_2604_with_the_tools
    dockerfile_trusts_the_gh_key_only_after_comparing_fingerprints
    dockerfile_creates_dev_uid_1000_and_the_gh_dir
    dockerfile_creates_the_git_config_dir
    git_global_writes_land_in_the_volume_file
    dockerfile_has_none_of_the_excluded_tools
    dockerfile_env_uses_the_username_arg
    dockerfile_does_not_create_workspaces
    plugins_fresh_machine_installs_both
    plugins_rerun_changes_nothing
    plugins_ref_change_reinstalls_codeo
    plugins_repo_change_reinstalls_codeo
    plugins_record_without_a_repo_is_not_reinstalled
    plugins_pin_change_leaves_tracked_files_alone
    plugins_matches_whole_plugin_names
    plugins_offline_keeps_codeo
    plugins_no_pin_fails
    plugins_large_plugin_list_does_not_break_the_pipe
    plugins_refuses_a_repo_the_base_does_not_allow
    plugins_refuses_a_repo_the_branch_added_to_its_own_allow_list
    plugins_refuses_a_ref_that_is_not_a_tag
    plugins_refuses_when_the_base_config_is_unreadable
    plugins_refuses_a_tag_that_moved_off_plugin_sha
    plugins_pins_an_annotated_tag_by_its_commit
    plugins_says_so_when_the_tag_cannot_be_looked_up
    plugins_refuses_a_commit_ref
    plugins_sets_up_git_auth_before_the_first_fetch
    plugins_skips_setup_when_gh_is_not_logged_in
    plugins_opt_out_never_calls_gh
    plugins_survives_a_failing_setup_git
    plugins_accepts_the_allowed_pin_and_a_matching_sha
    plugins_gives_the_verdicts_in_the_shared_table
    plugins_refuses_a_repo_with_an_embedded_newline
    plugins_refuses_a_repo_that_is_not_owner_slash_name
    plugins_refuses_when_the_fetch_fails
    plugins_still_installs_superpowers_when_codeo_is_refused
    start_takes_the_lock_on_an_issue_branch
    start_takes_no_lock_on_the_base_branch
    start_rerun_with_a_lock_does_not_take_another
    start_empty_lock_file_is_removed_and_the_lock_taken
    start_empty_lock_file_on_the_base_branch_is_removed
    start_empty_lock_file_on_a_detached_head_is_removed_and_reported
    start_empty_lock_file_that_cannot_be_removed_is_one_todo
    start_unreadable_lock_file_is_one_todo
    start_nonempty_lock_file_is_left_alone
    start_writes_a_dev_container_record_when_none_exists
    placeholder_container_is_not_presented_as_a_name
    sandbox_rerun_without_cmd_mode_writes_no_placeholder
    start_keeps_a_record_a_launcher_wrote
    cmd_mode_without_a_record_writes_none
    cmd_mode_keeps_a_launcher_record
    unwritable_record_path_is_one_todo_and_exit_0
    start_newline_only_lock_file_is_a_todo
    start_lock_file_without_an_issue_line_is_a_todo
    start_no_issue_lock_file_on_the_base_branch_is_a_todo
    start_issue_line_without_a_number_is_a_todo
    start_no_issue_lock_file_on_a_detached_head_is_one_todo
    start_hash_issue_line_is_a_held_lock
    start_lock_directory_is_not_reported
    start_detached_head_is_a_todo
    start_lock_todo_lines_become_todos
    start_lock_crash_is_a_todo
    start_without_codeo_installed_is_a_todo
    start_uses_this_projects_lock_sh
    start_ignores_another_projects_codeo
    start_reports_a_wrong_folder
    start_reports_a_dockerfile_mismatch_as_a_todo_with_the_fix
    start_reports_an_unrecorded_image_in_cmd_mode
    start_says_nothing_when_the_hashes_match
    start_says_nothing_outside_cmd_mode
    start_says_nothing_in_a_sandbox
    start_reports_a_failing_image_check_as_one_todo
    start_todo_when_nothing_is_set_up
    start_ready_when_everything_is_set_up
    start_project_scope_missing_is_a_todo
    start_plugins_failure_is_a_todo_not_a_failure
    start_plugins_todo_carries_the_last_stderr_line
    start_plugins_todo_without_stderr_has_no_blank_reason
    start_lock_todo_points_at_the_plugins_todo
    start_lock_todo_without_a_plugins_failure
    start_cmd_mode_never_lists_the_window_title_todo
    start_chowns_the_clone_on_a_named_volume
    start_never_chowns_a_bind_mount
    start_bind_mount_todo_does_not_claim_trust_when_the_add_failed
    start_runs_claude_outside_the_clone
    start_without_a_git_top_level_runs_from_the_clone_not_the_caller
    start_longest_mount_wins
    start_own_clone_runs_nothing_privileged
    start_last_mount_at_the_same_point_wins
    start_mount_prefix_needs_a_path_boundary
    start_resolves_symlinks_before_matching
    start_identity_todo_when_only_one_is_set
    start_seeds_the_identity_from_the_host_gitconfig
    start_seeds_the_identity_from_the_environment
    start_host_gitconfig_wins_over_the_environment
    start_keeps_an_identity_already_in_the_volume
    start_todo_names_the_sources_tried
    start_copies_nothing_but_the_identity
    start_empty_host_value_falls_through_to_the_environment
    start_malformed_host_gitconfig_falls_through
    start_waits_for_the_host_gitconfig_to_arrive
    start_waits_for_a_host_gitconfig_that_is_written_after_it_is_created
    start_waits_for_a_host_gitconfig_that_is_still_growing
    start_does_not_stall_on_a_host_gitconfig_that_stays_empty
    readme_says_included_identities_do_not_count
    start_does_not_wait_when_the_volume_has_the_identity
    start_cmd_mode_writes_no_vscode_settings
    start_cmd_mode_does_not_wait_for_a_host_gitconfig
    start_cmd_mode_seeds_the_identity_from_the_environment_once
    start_a_non_numeric_wait_limit_falls_back_and_still_exits_zero
    start_setup_git_failure_is_a_todo
    start_trusts_the_clone_once
    start_reads_the_identity_from_the_global_config_file
    start_enables_remote_control
    start_keeps_other_settings
    start_malformed_settings_is_a_todo
    start_fills_an_empty_settings_file
    start_settings_that_are_not_an_object_are_a_todo
    start_settings_that_are_not_a_regular_file_are_a_todo
    start_settings_that_cannot_be_resolved_are_a_todo
    start_settings_symlink_is_kept
    start_settings_keep_their_mode
    start_leaves_no_temp_file_when_mv_fails
    start_trusts_the_clone_in_claude
    start_in_a_sandbox_skips_the_folder_check
    start_lists_a_todo_for_each_missing_tool_naming_it
    start_lists_the_agy_todo_when_installed_and_not_signed_in
    start_lists_no_agy_todo_without_agy
    start_lists_no_agy_todo_and_no_error_when_review_sh_is_missing
    start_says_nothing_when_every_tool_resolves
    start_says_nothing_without_a_tools_list
    start_skips_the_tools_check_in_a_sandbox
    start_reads_a_tool_with_a_newline_as_one_entry
    start_skips_an_entry_that_is_not_a_command_name
    start_ignores_a_tools_value_that_is_not_a_list
    start_without_the_marker_ignores_the_callers_home_marker
    start_in_a_sandbox_passes_the_sandbox_to_the_lock
    start_with_an_empty_marker_names_the_sandbox_from_the_folder
    start_without_a_marker_takes_the_lock_as_before
    start_trust_keeps_other_keys
    start_malformed_claude_state_is_a_todo
    start_claude_state_not_an_object_is_a_todo
    start_trust_with_projects_not_an_object_is_a_todo
    start_trust_fills_an_empty_state_file
    start_trust_uses_the_resolved_top_level
    start_trust_leaves_no_temp_file
    start_writes_the_title
    start_env_vars_are_todos
    start_credential_variables_hide_the_login_advice
    start_non_claude_ai_login_is_a_todo
    start_sets_file_mode_so_new_scripts_are_executable
    start_leaves_file_mode_alone_when_it_is_fine
    start_file_mode_that_cannot_stick_is_a_todo
    start_file_mode_that_cannot_clear_is_a_todo
    start_restores_tracked_modes_before_turning_file_mode_on
    start_keeps_an_executable_bit_the_index_does_not_record
    start_names_a_file_mode_overridden_from_a_wider_scope
    start_does_not_claim_an_override_the_scope_outranks
    start_files_restore_and_content_edit_both_count
    start_leaves_no_modes_file_when_interrupted
    start_keeps_file_mode_off_when_a_mode_cannot_be_restored
    start_keeps_file_mode_off_when_the_mode_listing_fails
    start_mode_listing_todo_carries_the_reason_when_mktemp_fails
    start_trap_never_runs_rm_with_an_empty_operand
    start_ignores_content_edits_when_restoring_modes
    start_leaves_a_bind_mounted_clone_alone
    title_is_home_without_a_lock
    title_ignores_a_warning_on_stderr
    title_names_the_issue_with_a_lock
    title_falls_back_to_the_clone_name
    title_keeps_other_keys
    title_rerun_and_worktree
    title_follows_the_lock_on_a_rerun
    title_rejects_settings_that_are_not_an_object
    title_writes_through_a_symlink
    title_keeps_the_settings_mode
    title_leaves_no_temp_file_when_mv_fails
    title_does_not_rewrite_a_current_title
    title_follows_a_released_lock
    title_fills_an_empty_settings_file
    title_strips_a_hash_from_the_lock_line
    title_reports_an_unwritable_exclude
    title_reports_an_unwritable_vscode_dir
    title_leaves_the_exclude_file_alone_when_it_has_the_entry
    title_reports_a_settings_path_that_is_not_a_regular_file
    title_reports_a_failing_container_name_as_one_line
    title_outside_a_repository_says_so
    session_title_names_home_and_the_id
    session_title_names_the_issue_with_a_lock
    session_title_cmd_mode_titles_home_and_the_issue
    session_title_in_cmd_mode_accepts_any_value
    session_title_cmd_mode_writes_no_vscode_settings
    session_title_with_both_variables_still_refreshes_the_window_title
    session_title_in_a_sandbox_names_the_issue
    session_title_is_silent_with_no_marker
    session_title_on_a_prompt_after_clear
    session_title_keeps_an_existing_title
    session_title_is_silent_outside_a_dev_container
    session_title_is_silent_on_bad_input
    session_title_is_silent_when_the_title_script_fails
    session_title_escapes_the_codename
    session_title_treats_a_leading_newline_as_a_title
    session_title_numbers_sessions_in_order
    session_title_keeps_a_sessions_number
    session_title_clear_and_fork_take_the_next_number
    session_title_resume_keeps_its_number
    session_title_wraps_after_ff
    session_title_ledger_path_needs_no_path_format
    session_title_clear_with_an_inherited_numbered_title
    session_title_counts_per_clone
    session_title_lock_change_keeps_the_number
    session_title_moves_an_old_shape_title
    session_title_replaces_its_own_title_when_the_lock_changes
    session_title_keeps_a_renamed_title
    session_title_refreshes_the_window_title
    session_title_hooks_are_registered
    session_title_hook_command_survives_a_missing_script
    session_title_concurrent_starts_get_different_numbers
    session_title_falls_back_to_the_old_shape
    session_title_fallback_survives_a_missing_flock
    session_title_ignores_a_garbage_ledger
    session_title_trims_the_ledger
    session_title_unreadable_ledger_falls_back_quietly
    session_title_resume_does_not_reuse_a_number
    scripts_are_committed_executable
    docs_say_two_same_named_containers_cannot_both_exist
    docs_changelog_names_the_replay_sed_and_the_folder_limit
    docs_readme_describes_folder_trust
    docs_describe_open_of_a_container
    docs_changelog_names_folder_trust
    every_plugins_test_is_listed
    plugins_refuses_when_plugin_sha_is_missing
    plugins_verifies_claude_marketplace_commit_after_add
    plugins_refuses_superpowers_sha_mismatch
    dockerfile_creates_and_cleans_gemini_dir
    start_seeds_agy_settings_idempotently_and_never_clobbers_user_rules
    host_mode_defaults_to_claude
    host_mode_empty_override_is_unset
    host_mode_reads_antigravity_env
    host_mode_rejects_other_values
    codeo_root_finds_the_agy_plugin
    plugins_agy_installs_without_claude
    plugins_agy_rerun_changes_nothing
    plugins_agy_pin_change_replaces_codeo
    plugins_agy_repo_change_reinstalls
    plugins_agy_offline_keeps_codeo
    plugins_agy_failed_install_keeps_codeo
    plugins_agy_refuses_a_repo_the_base_does_not_allow
    plugins_agy_sha_mismatch_installs_nothing
    plugins_agy_branch_named_like_the_tag_installs_nothing
    plugins_agy_unmarked_codeo_does_not_report_claudes_version
    devcontainer_json_passes_the_host_mode
    start_agy_never_calls_claude
    start_agy_signed_out_lists_agy_login
    start_agy_recovery_commands_name_the_engine
    start_claude_todos_unchanged
    start_reports_a_bad_host_mode
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
