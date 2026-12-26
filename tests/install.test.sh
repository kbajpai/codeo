#!/usr/bin/env bash
# Guards install.sh, the one-command installer for the codeo and superpowers Claude Code plugins.
# Each case is a function named in the final cases=( ... ) array; add a case by writing a function
# and listing it. install.sh runs with PATH holding only a scratch bin/ (stubs for claude, git, gh
# and the system package managers, plus symlinks to the real basic utilities; in_agy adds the fake agy
# of tests/fixtures/agy), so no real tool is ever called. A stub git clone builds a local repository
# tagged at the asked ref, or fails when $STUB_DIR/clone-fail exists ($STUB_DIR/clone-branch: its HEAD
# is one commit past the tag). A stub git ls-remote exits with the number in $STUB_DIR/ls-fail when that file exists,
# and exits 2 under --exit-code when the tag is not in $STUB_DIR/tags. Every stub claude call is logged, space-joined, to $STUB_DIR/calls; every stub git
# call to $STUB_DIR/git-calls; any package-manager or sudo call to $STUB_DIR/pkg-calls. This file
# covers the usage errors (exit 2 before any claude or git call) and the prerequisite check (exit 1,
# every missing tool named in one run, nothing installed).
#
#   bash tests/install.test.sh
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
script="$repo/install.sh"
bash_abs=$(command -v bash)
real_git=$(command -v git)

failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

# The physical path: install.sh runs under env -i, which drops PWD, so its bash reports the physical directory, and a scratch
# directory under a symbolic link (macOS's /var -> /private/var) would not match the paths the tests build from it.
scratch=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$scratch"' EXIT

usage_line='install: usage: install.sh [--version vX.Y.Z] [--scope user|project] [--engine claude|agy|both] [--cli-only | --plugin-only] [--replace-command]'
closing='install: nothing was installed. Install the tools above with your system'"'"'s package manager, then run this again.'

# in_setup <name>: a scratch directory in_dir whose bin/ is the whole PATH: stubs for claude, git
# (ls-remote answered from $STUB_DIR/tags, lines "<sha><TAB>refs/tags/<tag>"; everything else goes to
# the real git), gh, apt-get, brew, dnf, pacman and sudo, plus symlinks to the real utilities the
# script and the stubs use. Sets STUB_DIR (calls, git-calls, pkg-calls, tags, list.json) and
# CLAUDE_CONFIG_DIR. The stub claude keeps list.json (`plugin list --json`) and
# $CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json as the real CLI would: `plugin marketplace add
# <repo>[@<ref>] [--scope s]` records the marketplace (codeo for kbajpai/codeo, superpowers-marketplace
# for obra/superpowers-marketplace); `plugin install <id> --scope s` appends an entry (version 1.0.14 for
# codeo@codeo or the tag the marketplace was added at without its v, 7.0.2 for superpowers);
# `plugin install` of an installed id prints "already installed" and changes nothing; a file
# $STUB_DIR/list-fail makes `plugin list` exit 1; a file $STUB_DIR/drain makes every call read stdin
# to the end. `plugin marketplace add ... --scope project` of a marketplace already known is a no-op
# ("already on disk"); every call's $PWD is logged to $STUB_DIR/pwds. `plugin marketplace remove codeo` drops the marketplace and every codeo@codeo entry. The stub also models settings files: marketplace add writes extraKnownMarketplaces and install writes enabledPlugins into $PWD/.claude/settings.json (--scope project) or $CLAUDE_CONFIG_DIR/settings.json; remove strips codeo from the user file and from $PWD/.claude/settings.json when present; a path in $STUB_DIR/watch-settings is copied to $STUB_DIR/settings-at-remove after each remove.
# in_sed <sed args> <file>: edit <file> in place with sed. `sed -i` takes a backup suffix on BSD sed and not on GNU, so write to a
# scratch file and copy it back (cat keeps the file's mode).
in_sed() {
    local file=${!#} tmp
    tmp=$(mktemp "${file}.XXXXXX") || return 1
    sed "${@:1:$#-1}" "$file" >"$tmp" && cat "$tmp" >"$file"
    local rc=$?
    rm -f "$tmp"
    return $rc
}

in_setup() {
    # in_run forwards CODEO_HOME, so one exported in the contributor's shell would send a case's writes to their real helper directory.
    unset CODEO_HOST_MODE ANTIGRAVITY_AGENT ANTIGRAVITY_CONVERSATION_ID
    unset CODEO_HOME CODEO_NO_GH_AUTH GH_TOKEN GITHUB_TOKEN GIT_CONFIG_COUNT GIT_CONFIG_KEY_0 GIT_CONFIG_VALUE_0
    in_dir="$scratch/$1"
    in_mode=--plugin-only
    rm -rf "$in_dir"
    STUB_DIR="$in_dir/stub"
    CLAUDE_CONFIG_DIR="$in_dir/claude"
    mkdir -p "$in_dir/bin" "$in_dir/work" "$in_dir/home" "$STUB_DIR" "$CLAUDE_CONFIG_DIR/plugins"
    local n p
    for n in bash env cat grep sed awk sort mkdir rmdir rm cp mv date tr head tail cut dirname basename \
        mktemp jq ls wc printf uname timeout cmp chmod ln readlink touch stat sha256sum shasum; do
        p=$(command -v "$n" 2>/dev/null || true)
        [[ -z $p || $p != /* ]] || ln -s "$p" "$in_dir/bin/$n"
    done
    : >"$STUB_DIR/calls"
    : >"$STUB_DIR/git-calls"
    : >"$STUB_DIR/pkg-calls"
    : >"$STUB_DIR/tags"
    echo '[]' >"$STUB_DIR/list.json"
    echo '{}' >"$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json"
    for n in apt-get brew dnf pacman sudo; do
        cat >"$in_dir/bin/$n" <<'STUB'
#!/usr/bin/env bash
echo "${0##*/} $*" >>"$STUB_DIR/pkg-calls"
STUB
    done
    cat >"$in_dir/bin/curl" <<'STUB'
#!/usr/bin/env bash
# Stub curl: maps https://raw.githubusercontent.com/kbajpai/codeo/<tag>/<path> and
# https://api.github.com/repos/kbajpai/codeo/contents/<path>?ref=<tag> to $STUB_DIR/release/<tag>/<path>.
# With -K - the config on stdin is appended to $STUB_DIR/curl-stdin (never printed).
echo "$*" >>"$STUB_DIR/curl-calls"
out="" fmt="" fail=0 url=""
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
    case ${args[i]} in
        -o) out=${args[i + 1]}; i=$((i + 1)) ;;
        -w) fmt=${args[i + 1]}; i=$((i + 1)) ;;
        --connect-timeout | --max-time) i=$((i + 1)) ;;
        -K) cat >>"$STUB_DIR/curl-stdin"; i=$((i + 1)) ;;
        -*f*) fail=1 ;;
        -*) ;;
        *) url=${args[i]} ;;
    esac
done
path=${url#https://raw.githubusercontent.com/kbajpai/codeo/}
if [[ $url == https://api.github.com/repos/kbajpai/codeo/contents/* ]]; then
    path=${url#https://api.github.com/repos/kbajpai/codeo/contents/}
    path=${path##*\?ref=}/${path%%\?ref=*}
fi
# lookup <file>: the value on the line of $STUB_DIR/<file> whose first word is a suffix of the path.
lookup() {
    [[ -f $STUB_DIR/$1 ]] || return 0
    local k v
    while read -r k v; do
        [[ -z $k || $path != *"$k" ]] || { echo "$v"; return 0; }
    done <"$STUB_DIR/$1"
}
code=$(lookup curl-exit)
[[ -z $code ]] || exit "$code"
code=$(lookup curl-http)
# api-http / raw-http (suffix code lines) and api-http-all / raw-http-all (one code) set the status of only the
# Contents API requests or only the raw requests.
if [[ $url == https://api.github.com/* ]]; then kind=api; else kind=raw; fi
c2=$(lookup "$kind-http")
[[ -z $c2 ]] || code=$c2
[[ ! -f $STUB_DIR/$kind-http-all ]] || code=$(cat "$STUB_DIR/$kind-http-all")
file="$STUB_DIR/release/$path"
if [[ -z $code ]]; then
    if [[ -f $file ]]; then code=200; else code=404; fi
fi
if ((code < 400)); then
    if [[ -n $out ]]; then cat "$file" >"$out"; else cat "$file"; fi
fi
[[ -z $fmt ]] || printf '%s' "${fmt//%\{http_code\}/$code}"
if ((fail && code >= 400)); then exit 22; fi
exit 0
STUB
    cat >"$in_dir/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "gh $*" >>"$STUB_DIR/gh-calls"
# gh auth token prints the contents of $STUB_DIR/gh-token when that file exists, else nothing.
if [[ ${1:-} == auth && ${2:-} == token && -f $STUB_DIR/gh-token ]]; then cat "$STUB_DIR/gh-token"; fi
if [[ ${1:-} == auth && ${2:-} == git-credential && ${3:-} == get ]]; then
    printf 'username=x-access-token\npassword=%s\n' "${GH_TOKEN:-}"
fi
STUB
    cat >"$in_dir/bin/git" <<STUB
#!/usr/bin/env bash
[[ ! -f "\$STUB_DIR/drain" ]] || cat >/dev/null
echo "\$*" >>"\$STUB_DIR/git-calls"
{ echo "--- \$*"; env | grep -E '^(GIT_CONFIG_|GH_TOKEN=)' || true; } >>"\$STUB_DIR/git-env"
sp_tag=v7.1.0
sp_sha=522986dabe61efd8bee711a6ffe30df679cf6195
if [[ \${1:-} == -C && \${3:-} == rev-parse && \${4:-} == HEAD ]]; then
    if [[ \$2 == */marketplaces/superpowers-dev ]]; then
        [[ ! -f "\$STUB_DIR/sp-mp-bad-sha" ]] || { echo "0000000000000000000000000000000000000000"; exit 0; }
        echo "\$sp_sha"; exit 0
    fi
    if [[ \$2 == */superpowers && ! -f "\$STUB_DIR/sp-clone-bad-sha" ]]; then
        echo "\$sp_sha"; exit 0
    fi
fi
if [[ \${1:-} == -C && \${3:-} == rev-parse && \${4:-} == --verify && \${5:-} == -q && \${6:-} == "refs/tags/\$sp_tag^{commit}" ]]; then
    if [[ \$2 == */superpowers ]]; then
        [[ ! -f "\$STUB_DIR/sp-clone-bad-sha" ]] || { echo "0000000000000000000000000000000000000000"; exit 0; }
        echo "\$sp_sha"; exit 0
    fi
fi
if [[ \${1:-} == ls-remote ]]; then
    if [[ " \$* " == *" https://github.com/obra/superpowers "* ]]; then
        [[ ! -f "\$STUB_DIR/sp-ls-fail" ]] || exit 128
        if [[ -f "\$STUB_DIR/sp-ls-bad-sha" ]]; then
            printf '0000000000000000000000000000000000000000\trefs/tags/%s^{}\n' "\$sp_tag"
        else
            printf '%s\trefs/tags/%s^{}\n' "\$sp_sha" "\$sp_tag"
        fi
        exit 0
    fi
    [[ ! -f "\$STUB_DIR/ls-fail" ]] || exit "\$(cat "\$STUB_DIR/ls-fail")"
    if [[ " \$* " == *" --exit-code "* ]]; then
        grep -q "\${*: -1}\$" "\$STUB_DIR/tags" || exit 2
    fi
    cat "\$STUB_DIR/tags"
    exit 0
fi
if [[ \${1:-} == clone ]]; then
    ref="" dest="\${*: -1}" url=""
    while ((\$#)); do
        [[ \$1 != --branch ]] || ref=\$2
        [[ \$1 != https://* ]] || url=\$1
        shift
    done
    if [[ \$url == "https://github.com/obra/superpowers" ]]; then
        [[ ! -f "\$STUB_DIR/sp-clone-fail" ]] || exit 128
        mkdir -p "\$dest"
        printf '{"name":"superpowers","version":"%s"}\n' "\${ref#v}" >"\$dest/plugin.json"
        exit 0
    fi
    [[ ! -f "\$STUB_DIR/clone-fail" ]] || exit 128
    mkdir -p "\$dest"
    printf '{"name":"codeo","version":"%s"}\n' "\${ref#v}" >"\$dest/plugin.json"
    g() { "$real_git" -C "\$dest" -c user.name=t -c user.email=t@example.invalid -c commit.gpgsign=false -c tag.gpgsign=false "\$@"; }
    g init -q && g add plugin.json && g commit -qm release && g tag "\$ref"
    [[ ! -f "\$STUB_DIR/clone-branch" ]] || g commit -q --allow-empty -m branch
    exit 0
fi
exec "$real_git" "\$@"
STUB
    cat >"$in_dir/bin/claude" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
echo "$*" >>"$STUB_DIR/calls"
echo "$PWD" >>"$STUB_DIR/pwds"
{ echo "--- $*"; env | grep -E '^(GIT_CONFIG_|GH_TOKEN=|GITHUB_TOKEN=)' || true; } >>"$STUB_DIR/claude-env"
if [[ -f $STUB_DIR/probe-helper && -n ${GIT_CONFIG_VALUE_1:-} && ! -f $STUB_DIR/probe-helper.out ]]; then
    /bin/sh -c "${GIT_CONFIG_VALUE_1#!} get" >"$STUB_DIR/probe-helper.out" 2>&1 || true
fi
[[ ! -f $STUB_DIR/drain ]] || cat >/dev/null
list="$STUB_DIR/list.json"
market="$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json"
[[ -f $market ]] || echo '{}' >"$market"
scope=user
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
    [[ ${args[i]} != --scope ]] || scope=${args[i + 1]:-user}
done
# settings_file: the settings file the asked scope writes (project: $PWD/.claude, user: the config dir).
settings_file() {
    if [[ $scope == project ]]; then echo "$PWD/.claude/settings.json"; else echo "$CLAUDE_CONFIG_DIR/settings.json"; fi
}
# edit_settings <file> <jq args...>: apply a jq filter to a settings file, creating it when missing.
edit_settings() {
    local file=$1
    shift
    mkdir -p "$(dirname "$file")"
    [[ -f $file ]] || echo '{}' >"$file"
    jq "$@" "$file" >"$file.new"
    mv "$file.new" "$file"
}
# declare_marketplace <name> <repo> <ref>: extraKnownMarketplaces.<name>, replacing any entry (no ref key without a ref).
declare_marketplace() {
    edit_settings "$(settings_file)" --arg n "$1" --arg r "$2" --arg f "$3" \
        '.extraKnownMarketplaces[$n] = {source: ({source: "github", repo: $r} + (if $f == "" then {} else {ref: $f} end))}'
}
case "${1:-} ${2:-} ${3:-}" in
    "plugin list "*)
        if [[ -f $STUB_DIR/list-fail ]]; then echo "stub claude: plugin list failed" >&2; exit 1; fi
        [[ ! -f $STUB_DIR/list-pre ]] || cat "$STUB_DIR/list-pre"
        if [[ -f $STUB_DIR/list-nojson ]]; then exit 0; fi
        if [[ -f $STUB_DIR/list-compact ]]; then jq -c . "$list"; else cat "$list"; fi
        [[ ! -f $STUB_DIR/list-post ]] || cat "$STUB_DIR/list-post" ;;
    "plugin marketplace add")
        spec=$4 repo=${4%@*} ref=""
        [[ $spec != *@* ]] || ref=${spec#*@}
        if [[ $repo == kbajpai/codeo && -f $STUB_DIR/add-fail ]]; then echo "stub claude: add failed" >&2; exit 1; fi
        if [[ $repo == obra/superpowers && -f $STUB_DIR/add-fail-superpowers ]]; then echo "stub claude: superpowers add failed" >&2; exit 1; fi
        case $repo in
            kbajpai/codeo) name=codeo ;;
            obra/superpowers) name=superpowers-dev ;;
            *) echo "stub claude: unknown marketplace $repo" >&2; exit 1 ;;
        esac
        old=$(jq -r --arg n "$name" '.[$n].source.ref // ""' "$market")
        mp_dir="$CLAUDE_CONFIG_DIR/plugins/marketplaces/$name"
        mkdir -p "$mp_dir"
        if [[ $scope == project && $(jq --arg n "$name" 'has($n)' "$market") == true ]]; then
            declare_marketplace "$name" "$repo" "$ref"
            echo "$name already on disk - declared in project settings"
            exit 0
        fi
        if [[ -n $old && $old != "$ref" ]]; then
            echo "its source doesn't match its extraKnownMarketplaces entry" >&2
            exit 1
        fi
        jq --arg n "$name" --arg r "$repo" --arg f "$ref" --arg loc "$mp_dir" \
            '.[$n] = {source: ({source: "github", repo: $r} + (if $f == "" then {} else {ref: $f} end)), installLocation: $loc}' \
            "$market" >"$market.new"
        mv "$market.new" "$market"
        declare_marketplace "$name" "$repo" "$ref" ;;
    "plugin marketplace remove")
        if [[ -f $STUB_DIR/remove-fail ]]; then echo "stub claude: remove failed" >&2; exit 1; fi
        for file in "$CLAUDE_CONFIG_DIR/settings.json" "$PWD/.claude/settings.json"; do
            [[ ! -f $file ]] || edit_settings "$file" --arg n "$4" 'del(.extraKnownMarketplaces[$n]) | (if $n == "codeo" then del(.enabledPlugins["codeo@codeo"]) else . end)'
        done
        # the real CLI also strips a project file in the directory it runs in. A test names the project file
        # it watches in $STUB_DIR/watch-settings; the stub keeps what that file holds once the remove is done.
        [[ ! -f $STUB_DIR/watch-settings || ! -f $(cat "$STUB_DIR/watch-settings") ]] \
            || cp "$(cat "$STUB_DIR/watch-settings")" "$STUB_DIR/settings-at-remove"
        jq --arg n "$4" 'del(.[$n])' "$market" >"$market.new"
        mv "$market.new" "$market"
        if [[ $4 == codeo ]]; then
            jq 'map(select(.id != "codeo@codeo"))' "$list" >"$list.new"
            mv "$list.new" "$list"
        fi ;;
    "plugin install "*)
        id=$3
        if [[ -f $STUB_DIR/install-fail-${id%@*} ]]; then echo "stub claude: install failed" >&2; exit 1; fi
        if [[ -f $STUB_DIR/install-fail-${id%@*}-$scope ]]; then echo "stub claude: install failed" >&2; exit 1; fi
        if [[ $(jq --arg id "$id" --arg s "$scope" '[.[] | select(.id == $id and .scope == $s and ($s != "project" or .projectPath == $p))] | length' "$list" --arg p "$PWD") -gt 0 ]]; then
            echo "$id is already installed"
            exit 0
        fi
        case $id in
            codeo@codeo)
                ref=$(jq -r '.codeo.source.ref // ""' "$market")
                version=${ref#v}
                [[ -n $version ]] || version=1.0.14 ;;
            *) version=7.0.2 ;;
        esac
        jq --arg id "$id" --arg v "$version" --arg s "$scope" --arg p "$PWD" \
            '. + [{id: $id, version: $v, scope: $s, enabled: true, projectPath: $p}]' \
            "$list" >"$list.new"
        mv "$list.new" "$list"
        edit_settings "$(settings_file)" --arg id "$id" '.enabledPlugins[$id] = true' ;;
    "plugin enable "*)
        jq --arg id "$3" --arg s "$scope" 'map(if .id == $id and .scope == $s then .enabled = true else . end)' "$list" >"$list.new"
        mv "$list.new" "$list" ;;
    *) echo "stub claude: unexpected: $*" >&2; exit 1 ;;
esac
STUB
    chmod +x "$in_dir/bin/"{apt-get,brew,dnf,pacman,sudo,gh,git,claude,curl}
}

# in_release <tag> [--no-sums] [--omit <repo-path>] [--bad-hash <repo-path>]: after in_setup, a scratch
# release $STUB_DIR/release/<tag>/ holding the nine repo paths and a SHA256SUMS over them, and <tag> added
# to the stub git's tag list. --omit leaves a file absent but still listed in the sums.
in_release() {
    local tag=$1 ver=${1#v} no_sums=0 omit="" bad="" f dir sums hash
    shift
    while (($#)); do
        case $1 in
            --no-sums) no_sums=1 ;;
            --omit) omit=$2; shift ;;
            --bad-hash) bad=$2; shift ;;
        esac
        shift
    done
    dir="$STUB_DIR/release/$tag"
    mkdir -p "$dir/.devcontainer" "$dir/.sbx"
    cat >"$dir/.devcontainer/codeo" <<FAKE
#!/usr/bin/env bash
CODEO_VERSION=$ver
upd_codename=codeo
raw=https://raw.githubusercontent.com/kbajpai/codeo/main
case "\${1:-} \${2:-}" in
    "completion bash") echo "# bash completion for codeo $ver" ;;
    "completion zsh") echo "#compdef codeo" ;;
esac
FAKE
    for f in .devcontainer/codeo-container.sh .devcontainer/codeo-host.sh .devcontainer/codeo-track.sh \
        .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo-worktree.sh .sbx/codeo-sandbox.sh; do
        printf '#!/usr/bin/env bash\n# %s at %s\n' "${f##*/}" "$tag" >"$dir/$f"
    done
    printf '.TH CODEO 1 %s\n.SH NAME\ncodeo \\- test\n' "$tag" >"$dir/.devcontainer/codeo.1"
    cp "$script" "$dir/install.sh"
    sums=""
    for f in .devcontainer/codeo .devcontainer/codeo-container.sh .devcontainer/codeo-host.sh \
        .devcontainer/codeo-track.sh .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh \
        .devcontainer/codeo-worktree.sh .sbx/codeo-sandbox.sh .devcontainer/codeo.1 install.sh; do
        if command -v sha256sum >/dev/null 2>&1; then
            hash=$(sha256sum "$dir/$f" | cut -d' ' -f1) # gnu-free: ok
        else
            hash=$(shasum -a 256 "$dir/$f" | cut -d' ' -f1)
        fi
        [[ $f != "$bad" ]] || hash=$(printf '%064d' 0)
        sums+="$hash  $f"$'\n'
    done
    [[ $no_sums == 1 ]] || printf '%s' "$sums" >"$dir/SHA256SUMS"
    [[ -z $omit ]] || rm -f "$dir/$omit"
    printf 'a\trefs/tags/%s\n' "$tag" >>"$STUB_DIR/tags"
}

# in_hide <name>...: remove those tools from the scratch PATH, so `command -v` fails for them.
in_hide() {
    local n
    for n in "$@"; do rm -f "$in_dir/bin/$n"; done
}

# in_run [args...]: run install.sh with in_mode (default --plugin-only, empty for the default mode) before the arguments, with only the scratch bin/ on PATH, from the scratch work directory.
# Sets in_rc, in_out and in_err. CODEO_TEST_BASH_VERSION passes through when set by the caller.
in_run() {
    in_rc=0
    (cd "${in_cwd:-$in_dir/work}" && env -i PATH="$in_dir/bin${IN_PATH_EXTRA:+:$IN_PATH_EXTRA}" HOME="$in_dir/home" STUB_DIR="$STUB_DIR" \
        CODEO_AGY_PLUGINS_DIR="$in_dir/agy-plugins" ${CODEO_HOST_MODE:+CODEO_HOST_MODE="$CODEO_HOST_MODE"} \
        CLAUDE_CONFIG_DIR="$CLAUDE_CONFIG_DIR" ${CODEO_TEST_BASH_VERSION:+CODEO_TEST_BASH_VERSION="$CODEO_TEST_BASH_VERSION"} \
        ${CODEO_HOME:+CODEO_HOME="$CODEO_HOME"} ${CODEO_NO_GH_AUTH:+CODEO_NO_GH_AUTH="$CODEO_NO_GH_AUTH"} ${GH_TOKEN:+GH_TOKEN="$GH_TOKEN"} ${GITHUB_TOKEN:+GITHUB_TOKEN="$GITHUB_TOKEN"} ${GIT_CONFIG_COUNT:+GIT_CONFIG_COUNT="$GIT_CONFIG_COUNT" GIT_CONFIG_KEY_0="$GIT_CONFIG_KEY_0" GIT_CONFIG_VALUE_0="$GIT_CONFIG_VALUE_0"} "$bash_abs" "$script" ${in_mode:+"$in_mode"} "$@") >"$in_dir/out" 2>"$in_dir/err" || in_rc=$?
    in_out=$(cat "$in_dir/out")
    in_err=$(cat "$in_dir/err")
}

# expect_usage_error: the last run exited 2, printed the usage line on stderr and made no claude or git call.
expect_usage_error() {
    [[ $in_rc -eq 2 ]] || fail "exit $in_rc, want 2 (stderr: $in_err)"
    [[ $in_err == *"$usage_line"* ]] || fail "stderr lacks the usage line: $in_err"
    [[ $in_err == install:*$'\n'* ]] || fail "stderr should start with a one-line reason: $in_err"
    [[ -z $in_out ]] || fail "stdout should be empty: $in_out"
    [[ ! -s $STUB_DIR/calls ]] || fail "claude was called: $(cat "$STUB_DIR/calls")"
    [[ ! -s $STUB_DIR/git-calls ]] || fail "git was called: $(cat "$STUB_DIR/git-calls")"
}

# expect_no_pkg_calls: no package manager and no sudo was called.
expect_no_pkg_calls() {
    [[ ! -s $STUB_DIR/pkg-calls ]] || fail "a package manager was called: $(cat "$STUB_DIR/pkg-calls")"
}

t_latest_is_highest_release() {
    in_setup latest
    printf 'a\trefs/tags/v1.0.9\nb\trefs/tags/v99.0.0\nc\trefs/tags/v1.0.8\nd\trefs/tags/v2.0.0-rc1\ne\trefs/tags/nightly\n' >"$STUB_DIR/tags"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == 'install: release v99.0.0'* ]] || fail "stdout: $in_out"
    grep -q 'ls-remote --tags --refs https://github.com/kbajpai/codeo v\*' "$STUB_DIR/git-calls" \
        || fail "ls-remote call: $(cat "$STUB_DIR/git-calls")"
}

t_given_tag_checked() {
    in_setup given
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    in_run --version v1.0.14
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    grep -q 'ls-remote --exit-code --tags https://github.com/kbajpai/codeo refs/tags/v1.0.14$' "$STUB_DIR/git-calls" \
        || fail "ls-remote call: $(cat "$STUB_DIR/git-calls")"
}

t_plugin_only_old_release_not_refused_up_front() {
    in_setup plugin_only_old
    printf 'a\trefs/tags/v1.0.11\n' >"$STUB_DIR/tags"
    in_run --version v1.0.11
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_err != *predates* && $in_out != *predates* ]] || fail "--plugin-only was refused as predating the host command: $in_err"
}

t_bare_version_gets_v() {
    in_setup bare
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    in_run --version 1.0.14
    [[ $in_out == 'install: release v1.0.14'* ]] || fail "stdout: $in_out"
    grep -q 'refs/tags/v1.0.14$' "$STUB_DIR/git-calls" || fail "call: $(cat "$STUB_DIR/git-calls")"
}

t_missing_tag_stops() {
    in_setup missing_tag
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    in_run --version v9.9.9
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == 'install: release v9.9.9 not found in kbajpai/codeo' ]] || fail "stderr: $in_err"
    [[ ! -s $STUB_DIR/calls ]] || fail "claude was called"
}

t_offline_stops() {
    in_setup offline
    echo 128 >"$STUB_DIR/ls-fail"
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == 'install: cannot read the latest release: check the network and try again' ]] || fail "stderr: $in_err"
    [[ ! -s $STUB_DIR/calls ]] || fail "claude was called"
    in_run --version v1.0.14
    [[ $in_rc -eq 1 ]] || fail "given tag offline: exit $in_rc, want 1"
    [[ $in_err == 'install: cannot read the releases: check the network and try again' ]] || fail "stderr: $in_err"
}

t_no_tags_stops() {
    in_setup no_tags
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == 'install: cannot read the latest release: check the network and try again' ]] || fail "stderr: $in_err"
    [[ ! -s $STUB_DIR/calls ]] || fail "claude was called"
}

t_no_args_ok_up_to_prereqs() {
    in_setup no_args
    printf 'a1\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc, want 0 (stderr: $in_err)"
    [[ $in_out == 'install: release v1.0.14'* && -z $in_err ]] || fail "out=$in_out err=$in_err"
    "$real_git" -C "$in_dir/work" init -q
    in_run --version v1.0.14 --scope project
    [[ $in_rc -eq 0 ]] || fail "valid args: exit $in_rc, want 0 (stderr: $in_err)"
    in_run --version 1.0.14
    [[ $in_rc -eq 0 ]] || fail "bare version: exit $in_rc, want 0 (stderr: $in_err)"
    expect_no_pkg_calls
}

# expect_sectioned_help <label>: stdout is the seven-section help, with the usage line as its SYNOPSIS content.
expect_sectioned_help() {
    local want='NAME
SYNOPSIS
DESCRIPTION
OPTIONS
EXIT STATUS
ENVIRONMENT
EXAMPLES'
    [[ $in_out == *"  ${usage_line#install: usage: }"* ]] || fail "$1: SYNOPSIS lacks the usage line: $in_out"
    [[ $(grep -E '^[A-Z][A-Z ]*$' <<<"$in_out") == "$want" ]] || fail "$1: headings are not the seven sections: $in_out"
}

t_help_prints_usage() {
    local flag
    for flag in -h --help; do
        in_setup help
        in_run "$flag"
        [[ $in_rc -eq 0 ]] || fail "$flag: exit $in_rc, want 0"
        expect_sectioned_help "$flag"
        [[ -z $in_err ]] || fail "$flag: stderr is: $in_err"
    done
}

t_cli_only_conflicts() {
    in_setup cli_only_conflicts; in_mode=''
    in_run --cli-only --plugin-only
    expect_usage_error
    in_run --plugin-only --cli-only
    expect_usage_error
}

t_cli_only_rejects_scope() {
    in_setup cli_only_scope; in_mode=''
    in_run --cli-only --scope user
    expect_usage_error
    in_run --plugin-only --scope project
    [[ $in_rc -ne 2 ]] || fail "--plugin-only --scope project is a usage error: $in_err"
}

t_help_lists_modes_and_codeo_home() {
    local want
    in_setup help_modes; in_mode=''
    in_run --help
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc, want 0"
    for want in --cli-only --plugin-only CODEO_HOME '~/.local/bin/codeo'; do
        [[ $in_out == *"$want"* ]] || fail "help lacks $want: $in_out"
    done
    expect_sectioned_help modes
}

t_unknown_option_usage() {
    in_setup unknown
    in_run --frobnicate
    expect_usage_error
    [[ $in_err == *'install: unknown option: --frobnicate'* ]] || fail "reason missing: $in_err"
    in_run stray
    expect_usage_error
}

t_version_without_value_usage() {
    in_setup version_no_value
    in_run --version
    expect_usage_error
    in_run --scope
    expect_usage_error
}

t_bad_version_usage() {
    local v
    in_setup bad_version
    for v in 'v1.0.9;x' latest 'v1.0' 'v1.0.9.1' ''; do
        in_run --version "$v"
        expect_usage_error
    done
}

t_bad_scope_usage() {
    in_setup bad_scope
    in_run --scope team
    expect_usage_error
}

t_old_bash() {
    in_setup old_bash
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    CODEO_TEST_BASH_VERSION=3.2 in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: bash 4.3 or later is required (found 3.2)'* ]] || fail "stderr: $in_err"
    [[ $in_err == *"$closing"* ]] || fail "closing line missing: $in_err"
    [[ ! -s $STUB_DIR/calls ]] || fail "claude was called"
    CODEO_TEST_BASH_VERSION=4.2 in_run
    [[ $in_rc -eq 1 ]] || fail "4.2: exit $in_rc, want 1"
    CODEO_TEST_BASH_VERSION=4.3 in_run
    [[ $in_rc -eq 0 ]] || fail "4.3: exit $in_rc, want 0 (stderr: $in_err)"
    expect_no_pkg_calls
}

t_missing_each() {
    local tool want others o
    for tool in jq git gh claude; do
        in_setup "missing_$tool"
        in_hide "$tool"
        in_run
        [[ $in_rc -eq 1 ]] || fail "$tool: exit $in_rc, want 1"
        case $tool in
            claude) want='install: claude (Claude Code) is not installed' ;;
            *) want="install: $tool is not installed" ;;
        esac
        [[ $in_err == *"$want"* ]] || fail "$tool: stderr lacks '$want': $in_err"
        [[ $in_err == *"$closing"* ]] || fail "$tool: closing line missing: $in_err"
        for o in jq git gh claude; do
            [[ $o == "$tool" ]] && continue
            [[ $in_err != *"install: $o is not installed"* && $in_err != *"install: $o (Claude"* ]] \
                || fail "$tool: also reported $o: $in_err"
        done
        [[ $(grep -c '^install: ' <<<"$in_err") -eq 2 ]] || fail "$tool: want 2 lines: $in_err"
        expect_no_pkg_calls
    done
}

t_all_missing_named_together() {
    local expected
    in_setup all_missing
    in_hide jq git gh claude
    CODEO_TEST_BASH_VERSION=3.2 in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    expected="install: bash 4.3 or later is required (found 3.2)
install: jq is not installed
install: git is not installed
install: gh is not installed
install: claude (Claude Code) is not installed
$closing"
    [[ $in_err == "$expected" ]] || fail "stderr was: $in_err"
    [[ -z $in_out ]] || fail "stdout should be empty: $in_out"
}

t_usage_error_wins_over_a_missing_prerequisite() {
    in_setup usage_first
    in_hide jq gh
    in_run --bogus
    [[ $in_rc -eq 2 ]] || fail "exit $in_rc, want 2 (stderr: $in_err)"
    [[ $in_err == *'install: unknown option: --bogus'* ]] || fail "reason missing: $in_err"
    [[ $in_err == *"$usage_line"* ]] || fail "usage line missing: $in_err"
    [[ $in_err != *'is not installed'* ]] || fail "named a prerequisite: $in_err"
}

t_help_works_without_the_prerequisites() {
    in_setup help_bare
    in_hide jq gh
    in_run --help
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc, want 0 (stderr: $in_err)"
    expect_sectioned_help help
}

t_prerequisites_still_checked_after_good_arguments() {
    in_setup good_args_missing
    in_hide jq gh
    in_run --scope user
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1 (stderr: $in_err)"
    [[ $in_err == *'install: jq is not installed'* ]] || fail "jq not named: $in_err"
    [[ $in_err == *'install: gh is not installed'* ]] || fail "gh not named: $in_err"
}

t_no_system_package_installed() {
    in_setup no_pkg
    in_hide jq git gh claude
    CODEO_TEST_BASH_VERSION=3.2 in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    expect_no_pkg_calls
    in_run --scope project
    expect_no_pkg_calls
}

t_script_is_executable_with_bash_shebang() {
    [[ -x $script ]] || fail "install.sh is not executable"
    [[ $(head -1 "$script") == '#!/usr/bin/env bash' ]] || fail "shebang is: $(head -1 "$script")"
}

# seed_codeo <version> [<scope>]: codeo@codeo installed at the scope (user) and the marketplace pinned
# at v<version>; seed_superpowers [<id>]: superpowers installed at user scope.
seed_codeo() {
    local v=$1 s=${2:-user}
    jq --arg v "$v" --arg s "$s" '. + [{id: "codeo@codeo", version: $v, scope: $s, enabled: true, projectPath: "/x"}]' \
        "$STUB_DIR/list.json" >"$STUB_DIR/list.new" && mv "$STUB_DIR/list.new" "$STUB_DIR/list.json"
    jq --arg r "v$v" '.codeo = {source: {source: "github", repo: "kbajpai/codeo", ref: $r}}' \
        "$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json" >"$STUB_DIR/m.new" \
        && mv "$STUB_DIR/m.new" "$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json"
}
seed_superpowers() {
    local id=${1:-superpowers@superpowers-marketplace} on=${2:-true}
    jq --arg id "$id" --argjson on "$on" '. + [{id: $id, version: "7.0.2", scope: "user", enabled: $on, projectPath: "/x"}]' \
        "$STUB_DIR/list.json" >"$STUB_DIR/list.new" && mv "$STUB_DIR/list.new" "$STUB_DIR/list.json"
}

# expect_calls <line>...: the claude calls that are not `plugin list` are exactly these lines, in order.
expect_calls() {
    local got want
    got=$(grep -v '^plugin list' "$STUB_DIR/calls" || true)
    want=$(printf '%s\n' "$@")
    [[ $got == "$want" ]] || fail "claude calls were: $got"
}

# call_pwds <call>: the directory of every logged claude call that is exactly <call>, one per line.
call_pwds() {
    paste -d '\t' "$STUB_DIR/calls" "$STUB_DIR/pwds" | awk -F '\t' -v c="$1" '$1 == c { print $2 }'
}

t_fresh_user_install() {
    in_setup fresh
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $(sort -u "$STUB_DIR/pwds") == "$in_dir/home" ]] || fail "user scope ran in: $(sort -u "$STUB_DIR/pwds")"
    expect_calls 'plugin marketplace add obra/superpowers@v7.1.0' \
        'plugin install superpowers@superpowers-dev --scope user' \
        'plugin marketplace add kbajpai/codeo@v1.0.14' \
        'plugin install codeo@codeo --scope user'
    [[ $in_out == *'install: superpowers installed (user scope)'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: codeo v1.0.14 installed (user scope)'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: done - codeo v1.0.14, user scope, superpowers 7.0.2'* ]] || fail "stdout: $in_out"
}

t_rerun_changes_nothing() {
    in_setup rerun
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.14
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -s $STUB_DIR/calls ]] || fail "claude was never asked"
    [[ -z $(grep -v '^plugin list' "$STUB_DIR/calls") ]] || fail "calls: $(cat "$STUB_DIR/calls")"
    [[ $in_out == *'install: superpowers already installed (user scope), left alone'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: codeo v1.0.14 already installed (user scope)'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: nothing changed - codeo v1.0.14, user scope, superpowers 7.0.2' ]] || fail "stdout: $in_out"
}

t_default_scope_is_user() {
    in_setup default_scope
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    in_run
    [[ $in_out == *'user scope'* ]] || fail "stdout: $in_out"
    [[ $(jq -r '.[].scope' "$STUB_DIR/list.json" | sort -u) == user ]] || fail "list: $(cat "$STUB_DIR/list.json")"
}

t_given_tag_installed() {
    in_setup given_installed
    printf 'a\trefs/tags/v1.0.14\nb\trefs/tags/v1.0.13\n' >"$STUB_DIR/tags"
    in_run --version v1.0.13
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    grep -qx 'plugin marketplace add kbajpai/codeo@v1.0.13' "$STUB_DIR/calls" || fail "calls: $(cat "$STUB_DIR/calls")"
    [[ $in_out == *'install: done - codeo v1.0.13, user scope, superpowers 7.0.2'* ]] || fail "stdout: $in_out"
}

t_latest_installed_without_version() {
    in_setup latest_installed
    printf 'a\trefs/tags/v1.0.13\nb\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    in_run
    grep -qx 'plugin marketplace add kbajpai/codeo@v1.0.14' "$STUB_DIR/calls" || fail "calls: $(cat "$STUB_DIR/calls")"
    [[ $in_out == *'install: done - codeo v1.0.14, user scope, superpowers 7.0.2'* ]] || fail "stdout: $in_out"
}

t_superpowers_from_other_marketplace_left_alone() {
    in_setup sp_other
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers superpowers@elsewhere
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin marketplace add kbajpai/codeo@v1.0.14' 'plugin install codeo@codeo --scope user'
    [[ $in_out == *'install: superpowers already installed (user scope), left alone'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: done - codeo v1.0.14, user scope, superpowers 7.0.2'* ]] || fail "stdout: $in_out"
}

t_two_superpowers_entries_first_disabled_enables_the_first() {
    in_setup sp_two
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers superpowers@a false
    seed_superpowers superpowers@b true
    seed_codeo 1.0.14
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin enable superpowers@a --scope user'
}

t_missing_known_marketplaces_file_is_fresh() {
    in_setup no_market_file
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    rm -f "$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    grep -qx 'plugin marketplace add kbajpai/codeo@v1.0.14' "$STUB_DIR/calls" || fail "calls: $(cat "$STUB_DIR/calls")"
}

t_plugin_list_failure_stops() {
    in_setup list_fail
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    : >"$STUB_DIR/list-fail"
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: cannot read the installed plugins (claude plugin list failed)'* ]] || fail "stderr: $in_err"
    [[ -z $(grep -v '^plugin list' "$STUB_DIR/calls") ]] || fail "calls: $(cat "$STUB_DIR/calls")"
}

# The stub prints $STUB_DIR/list-pre and list-post (notice lines) around the list; list-compact prints the
# array on one line; list-nojson prints no JSON at all.
t_list_with_a_notice_before_the_json() {
    in_setup list_notice_before
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.14
    echo 'Notice: a new claude version is available' >"$STUB_DIR/list-pre"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *'install: nothing changed - codeo v1.0.14, user scope, superpowers 7.0.2' ]] || fail "stdout: $in_out"
}

t_list_with_a_notice_after_the_json() {
    in_setup list_notice_after
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.14
    echo 'Notice: update available [x]' >"$STUB_DIR/list-post"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *'install: nothing changed - codeo v1.0.14, user scope, superpowers 7.0.2' ]] || fail "stdout: $in_out"
}

t_list_compact_json_with_a_notice() {
    in_setup list_notice_compact
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.14
    echo 'Notice: before' >"$STUB_DIR/list-pre"
    echo 'Notice: after' >"$STUB_DIR/list-post"
    : >"$STUB_DIR/list-compact"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *'install: nothing changed - codeo v1.0.14, user scope, superpowers 7.0.2' ]] || fail "stdout: $in_out"
}

t_list_notice_does_not_hide_dropped_installs() {
    in_setup list_notice_dropped
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.13
    seed_local 1.0.13 /some/local
    echo 'Notice: before' >"$STUB_DIR/list-pre"
    echo 'Notice: after' >"$STUB_DIR/list-post"
    : >"$STUB_DIR/list-compact"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *"$(dropped_line /some/local local 1.0.13)"* ]] || fail "stdout: $in_out"
}

t_list_with_no_json_dies_cleanly() {
    in_setup list_no_json
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    echo 'Notice: nothing to see' >"$STUB_DIR/list-pre"
    : >"$STUB_DIR/list-nojson"
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: cannot read the installed plugins (claude plugin list failed)'* ]] || fail "stderr: $in_err"
    [[ $in_err != *jq* && $in_err != *parse* ]] || fail "jq text leaked: $in_err"
}

t_runs_from_a_pipe() {
    in_setup pipe
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    : >"$STUB_DIR/drain"
    in_rc=0
    # A line after the script: bash would run it once the script is done, unless a call ate the pipe.
    (cd "$in_dir/work" && { cat "$script"; echo 'echo pipe-intact'; } | env -i PATH="$in_dir/bin" HOME="$in_dir/home" STUB_DIR="$STUB_DIR" \
        CLAUDE_CONFIG_DIR="$CLAUDE_CONFIG_DIR" "$bash_abs" -s -- --plugin-only) >"$in_dir/out" 2>"$in_dir/err" || in_rc=$?
    in_out=$(cat "$in_dir/out")
    in_err=$(cat "$in_dir/err")
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin marketplace add obra/superpowers@v7.1.0' \
        'plugin install superpowers@superpowers-dev --scope user' \
        'plugin marketplace add kbajpai/codeo@v1.0.14' \
        'plugin install codeo@codeo --scope user'
    [[ $in_out == *'install: done - codeo v1.0.14, user scope, superpowers 7.0.2'* ]] || fail "stdout: $in_out"
    [[ $in_out == *pipe-intact ]] || fail "a call read the script from the pipe: $in_out"
}

t_restart_hint_only_when_changed() {
    in_setup restart
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    in_run
    [[ $in_out == *'install: done'*$'\n'*'restart'* ]] || fail "no restart line after a change: $in_out"
    in_run
    [[ $in_out == *'install: nothing changed'* ]] || fail "second run: $in_out"
    [[ $in_out != *restart* ]] || fail "restart line on a no-op: $in_out"
}

# seed_pin <repo> <ref>: the codeo marketplace declared at that repo and ref.
seed_pin() {
    jq --arg p "$1" --arg r "$2" '.codeo = {source: {source: "github", repo: $p, ref: $r}}' \
        "$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json" >"$STUB_DIR/m.new" \
        && mv "$STUB_DIR/m.new" "$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json"
}

t_replace_older() {
    in_setup replace_older
    printf 'a\trefs/tags/v1.0.14\nb\trefs/tags/v1.0.13\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.13
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin marketplace remove codeo' \
        'plugin marketplace add kbajpai/codeo@v1.0.14' \
        'plugin install codeo@codeo --scope user'
    [[ $in_out == *'install: codeo v1.0.13 -> v1.0.14 (user scope)'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: done - codeo v1.0.14, user scope, superpowers 7.0.2'* ]] || fail "stdout: $in_out"
    [[ $in_out == *restart* ]] || fail "no restart line: $in_out"
    [[ $(call_pwds 'plugin marketplace remove codeo') == "$in_dir/home" ]] || fail "remove ran in: $(call_pwds 'plugin marketplace remove codeo')"
}

t_replace_checks_tag_first() {
    in_setup replace_tag_first
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_codeo 1.0.13
    in_run --version v9.9.9
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    ! grep -q 'marketplace remove' "$STUB_DIR/calls" || fail "removed before the tag check: $(cat "$STUB_DIR/calls")"
    [[ -z $(grep -v '^plugin list' "$STUB_DIR/calls") ]] || fail "calls: $(cat "$STUB_DIR/calls")"
}

# project_json <ref>: a project's committed .claude/settings.json pinning codeo at that ref.
project_json() {
    printf '{"enabledPlugins":{"codeo@codeo":true},"extraKnownMarketplaces":{"codeo":{"source":{"source":"github","repo":"kbajpai/codeo","ref":"%s"}}}}\n' "$1"
}

t_user_replace_leaves_the_project_file() {
    local top
    in_setup user_replace_project
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    mkdir -p "$in_dir/work/a/b" "$top/.claude"
    seed_superpowers
    seed_codeo 1.0.13
    seed_project codeo@codeo 1.0.13 "$top"
    project_json v1.0.13 >"$top/.claude/settings.json"
    cp "$top/.claude/settings.json" "$in_dir/before"
    in_cwd="$in_dir/work/a/b" in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin marketplace remove codeo' \
        'plugin marketplace add kbajpai/codeo@v1.0.14' \
        'plugin install codeo@codeo --scope user'
    ! grep -q -- '--scope project' "$STUB_DIR/calls" || fail "a project-scope call ran: $(cat "$STUB_DIR/calls")"
    cmp -s "$in_dir/before" "$top/.claude/settings.json" || fail "the project file changed: $(cat "$top/.claude/settings.json")"
    [[ $in_out == *"$(dropped_line "$top" project 1.0.13)"* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: codeo v1.0.13 -> v1.0.14 (user scope)'* ]] || fail "stdout: $in_out"
    [[ $(jq -r '[.[] | select(.id == "codeo@codeo" and .scope == "user")] | .[0].version' "$STUB_DIR/list.json") == 1.0.14 ]] \
        || fail "list: $(cat "$STUB_DIR/list.json")"
}

t_user_replace_names_another_project_only() {
    local top
    in_setup user_replace_alone
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    seed_superpowers
    seed_codeo 1.0.13
    seed_project codeo@codeo 1.0.13 /somewhere/else
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *'install: codeo v1.0.13 -> v1.0.14 (user scope)'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: codeo is no longer installed for /somewhere/else (project scope, v1.0.13)'* ]] || fail "stdout: $in_out"
    [[ $in_out != *"for $top "* ]] || fail "stdout: $in_out"
    [[ $in_out != *"moved to"* ]] || fail "stdout: $in_out"
}

# dropped_line <path> <scope> <version>: the line a replace prints for a project or local install it dropped.
dropped_line() {
    local sfx="" tail="run claude plugin install codeo@codeo --scope project there to restore it"
    [[ $2 != local ]] || { sfx=.local; tail="run claude plugin install codeo@codeo --scope local there to restore it"; }
    printf 'install: codeo is no longer installed for %s (%s scope, v%s); its .claude/settings%s.json was not changed; %s' "$1" "$2" "$3" "$sfx" "$tail"
}

# seed_local <version> <projectPath>: a local-scope codeo entry.
seed_local() {
    jq --arg v "$1" --arg p "$2" '. + [{id: "codeo@codeo", version: $v, scope: "local", enabled: true, projectPath: $p}]' \
        "$STUB_DIR/list.json" >"$STUB_DIR/list.new" && mv "$STUB_DIR/list.new" "$STUB_DIR/list.json"
}

# two_projects: a user copy plus project installs A and B at v1.0.13, each with a committed settings file.
# Sets the caller's locals pa and pb (pa is kept when the caller preset it).
two_projects() {
    pa=${pa:-$in_dir/pa}
    pb="$in_dir/pb"
    mkdir -p "$pa/.claude" "$pb/.claude"
    seed_superpowers
    seed_codeo 1.0.13
    seed_project codeo@codeo 1.0.13 "$pa"
    seed_project codeo@codeo 1.0.13 "$pb"
    project_json v1.0.13 >"$pa/.claude/settings.json"
    project_json v1.0.13 >"$pb/.claude/settings.json"
    cp "$pa/.claude/settings.json" "$in_dir/before-a"
    cp "$pb/.claude/settings.json" "$in_dir/before-b"
}

t_restore_line_is_not_a_replace() {
    local pa="" pb line
    in_setup restore_not_replace
    printf 'a\trefs/tags/v1.0.5\nb\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    two_projects
    in_cwd="$in_dir/home" in_run --version v1.0.5
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    line=$(grep -F "no longer installed for $pa " <<<"$in_out") || fail "no line for A: $in_out"
    [[ $line == *'claude plugin install codeo@codeo --scope project'* ]] || fail "line: $line"
    [[ $line != *install.sh* ]] || fail "the restore command is a replace: $line"
}

t_user_replace_names_every_dropped_project() {
    local pa="" pb want
    in_setup dropped_every
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    two_projects
    in_cwd="$in_dir/home" in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    want=$(printf '%s\n%s' "$(dropped_line "$pa" project 1.0.13)" "$(dropped_line "$pb" project 1.0.13)")
    [[ $in_out == *'install: codeo v1.0.13 -> v1.0.14 (user scope)'$'\n'"$want"* ]] || fail "stdout: $in_out"
    [[ $(grep -c 'no longer installed for' <<<"$in_out") -eq 2 ]] || fail "want exactly 2 dropped lines, the two projects (the user entry is not named): $in_out"
    ! grep -q -- '--scope project' "$STUB_DIR/calls" || fail "a project-scope call ran: $(cat "$STUB_DIR/calls")"
    cmp -s "$in_dir/before-a" "$pa/.claude/settings.json" || fail "A's file changed"
    cmp -s "$in_dir/before-b" "$pb/.claude/settings.json" || fail "B's file changed"
}

t_user_replace_names_the_current_project_too() {
    local pa="" pb
    in_setup dropped_current
    pa="$in_dir/pa"
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    mkdir -p "$pa"
    "$real_git" -C "$pa" init -q
    pa=$("$real_git" -C "$pa" rev-parse --show-toplevel)
    two_projects
    in_cwd="$pa" in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *"$(dropped_line "$pa" project 1.0.13)"* ]] || fail "A not named: $in_out"
    [[ $in_out == *"$(dropped_line "$pb" project 1.0.13)"* ]] || fail "B not named: $in_out"
}

t_project_replace_names_the_other_projects() {
    local pa pb top
    in_setup dropped_project_run
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    pa=$top
    two_projects
    seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *'your user-scope codeo moved to v1.0.14 too: one machine holds one codeo version'$'\n'"$(dropped_line "$pb" project 1.0.13)"* ]] \
        || fail "stdout: $in_out"
    [[ $in_out != *"for $pa "* ]] || fail "own project named: $in_out"
}

t_dropped_local_entry_is_named_with_its_command() {
    in_setup dropped_local
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.13
    seed_local 1.0.13 /some/local
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *"$(dropped_line /some/local local 1.0.13)"* ]] || fail "stdout: $in_out"
}

t_dropped_project_that_no_longer_exists_is_named() {
    in_setup dropped_gone
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.13
    seed_project codeo@codeo 1.0.13 /no/such/dir
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *"$(dropped_line /no/such/dir project 1.0.13)"* ]] || fail "stdout: $in_out"
}

t_no_replace_no_dropped_lines() {
    in_setup dropped_none
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    in_run
    [[ $in_out != *"no longer installed for"* ]] || fail "fresh install: $in_out"
    in_run
    [[ $in_out != *"no longer installed for"* ]] || fail "re-run: $in_out"
}

t_project_replace_says_the_disabled_user_copy_is_enabled() {
    local top
    in_setup project_replace_user_on
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    seed_superpowers
    seed_codeo 1.0.13
    seed_project codeo@codeo 1.0.13 "$top"
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *'one machine holds one codeo version'* ]] || fail "stdout: $in_out"
    [[ $in_out != *'it was disabled'* ]] || fail "enabled copy called disabled: $in_out"
    in_setup project_replace_user_off
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    seed_superpowers
    seed_codeo 1.0.13
    jq 'map(if .id == "codeo@codeo" then .enabled = false else . end)' "$STUB_DIR/list.json" >"$STUB_DIR/list.new" \
        && mv "$STUB_DIR/list.new" "$STUB_DIR/list.json"
    seed_project codeo@codeo 1.0.13 "$top"
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *"install: your user-scope codeo moved to v1.0.14 too: one machine holds one codeo version (it was disabled; it is enabled now)"* ]] \
        || fail "stdout: $in_out"
}

t_user_replace_says_the_disabled_copy_is_enabled() {
    in_setup user_replace_off
    printf 'a\trefs/tags/v1.0.14\nb\trefs/tags/v1.0.13\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.13
    jq 'map(if .id == "codeo@codeo" then .enabled = false else . end)' "$STUB_DIR/list.json" >"$STUB_DIR/list.new" \
        && mv "$STUB_DIR/list.new" "$STUB_DIR/list.json"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *'install: codeo v1.0.13 -> v1.0.14 (user scope) (it was disabled; it is enabled now)'* ]] || fail "stdout: $in_out"
}

t_user_replace_of_an_enabled_copy_says_nothing_more() {
    in_setup user_replace_on
    printf 'a\trefs/tags/v1.0.14\nb\trefs/tags/v1.0.13\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.13
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *'install: codeo v1.0.13 -> v1.0.14 (user scope)'$'\n'* ]] || fail "stdout: $in_out"
    [[ $in_out != *'it was disabled'* ]] || fail "enabled copy called disabled: $in_out"
}

t_nonnumeric_test_bash_version_is_ignored() {
    local v
    for v in abc 4.x x.3 4.3.1 .3 4. " 4.3" " 4.2" ""; do
        in_setup nonnumeric_bash
        printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
        CODEO_TEST_BASH_VERSION=$v in_run
        [[ $in_rc -eq 0 ]] || fail "'$v': exit $in_rc (stderr: $in_err)"
        [[ -z $in_err ]] || fail "'$v': stderr: $in_err"
    done
}

# The head of install.sh (code before `set -euo pipefail`, comments dropped) must parse in bash 3.2.
t_head_uses_no_bash4_syntax() {
    local head p
    head=$(sed '/^set -euo pipefail$/,$d' "$script" | grep -v '^[[:space:]]*#')
    [[ -n $head ]] || fail "no head found"
    for p in '\[\[ -v' 'declare -A' 'local -A' ',,}' '\^\^}' 'mapfile' 'readarray' '&>>' '|&' 'coproc' '\[\[.*=~'; do
        ! grep -q -e "$p" <<<"$head" || fail "head of install.sh uses bash-4 syntax: $p"
    done
}

t_project_replace_moves_the_user_copy() {
    local top
    in_setup project_replace_user
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
    seed_codeo 1.0.13
    seed_project codeo@codeo 1.0.13 "$top"
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin marketplace remove codeo' \
        'plugin marketplace add kbajpai/codeo@v1.0.14' \
        'plugin marketplace add kbajpai/codeo@v1.0.14 --scope project' \
        'plugin install codeo@codeo --scope project' \
        'plugin install codeo@codeo --scope user'
    [[ $(call_pwds 'plugin marketplace remove codeo') == "$in_dir/home" ]] || fail "remove ran in: $(call_pwds 'plugin marketplace remove codeo')"
    [[ $(call_pwds 'plugin marketplace add kbajpai/codeo@v1.0.14') == "$in_dir/home" ]] || fail "user add ran in: $(call_pwds 'plugin marketplace add kbajpai/codeo@v1.0.14')"
    [[ $(call_pwds 'plugin marketplace add kbajpai/codeo@v1.0.14 --scope project') == "$top" ]] || fail "project add ran in: $(call_pwds 'plugin marketplace add kbajpai/codeo@v1.0.14 --scope project')"
    [[ $(call_pwds 'plugin install codeo@codeo --scope project') == "$top" ]] || fail "project install ran in: $(call_pwds 'plugin install codeo@codeo --scope project')"
    [[ $(call_pwds 'plugin install codeo@codeo --scope user') == "$in_dir/home" ]] || fail "user install ran in: $(call_pwds 'plugin install codeo@codeo --scope user')"
    [[ $in_out == *'install: codeo v1.0.13 -> v1.0.14 (project scope)'$'\n'*'install: your user-scope codeo moved to v1.0.14 too: one machine holds one codeo version'* ]] \
        || fail "stdout: $in_out"
    [[ $(jq -r '.extraKnownMarketplaces.codeo.source.ref' "$CLAUDE_CONFIG_DIR/settings.json") == v1.0.14 ]] \
        || fail "user settings: $(cat "$CLAUDE_CONFIG_DIR/settings.json" 2>&1)"
}

t_project_replace_without_user_copy() {
    local top
    in_setup project_replace_alone
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
    seed_pin kbajpai/codeo v1.0.13
    seed_project codeo@codeo 1.0.13 "$top"
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin marketplace remove codeo' \
        'plugin marketplace add kbajpai/codeo@v1.0.14 --scope project' \
        'plugin install codeo@codeo --scope project'
    [[ $in_out != *"moved to"* ]] || fail "stdout: $in_out"
    [[ ! -f $CLAUDE_CONFIG_DIR/settings.json ]] || fail "user settings were written: $(cat "$CLAUDE_CONFIG_DIR/settings.json")"
}

t_project_replace_from_subdirectory() {
    local top p
    in_setup project_replace_subdir
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    mkdir -p "$in_dir/work/a/b"
    seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
    seed_pin kbajpai/codeo v1.0.13
    seed_project codeo@codeo 1.0.13 "$top"
    in_cwd="$in_dir/work/a/b" in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin marketplace remove codeo' \
        'plugin marketplace add kbajpai/codeo@v1.0.14 --scope project' \
        'plugin install codeo@codeo --scope project'
    for p in 'plugin marketplace add kbajpai/codeo@v1.0.14 --scope project' 'plugin install codeo@codeo --scope project'; do
        [[ $(call_pwds "$p") == "$top" ]] || fail "'$p' ran in: $(call_pwds "$p"), want $top"
    done
    [[ $(call_pwds 'plugin marketplace remove codeo') == "$in_dir/home" ]] || fail "remove ran in: $(call_pwds 'plugin marketplace remove codeo')"
}

t_installed_check_goes_by_the_pin() {
    in_setup pin_check
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.0
    seed_pin kbajpai/codeo v1.0.14
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -s $STUB_DIR/calls ]] || fail "claude was never asked"
    [[ -z $(grep -v '^plugin list' "$STUB_DIR/calls") ]] || fail "calls: $(cat "$STUB_DIR/calls")"
    [[ $in_out == *'install: codeo v1.0.14 already installed (user scope)'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: nothing changed'* ]] || fail "stdout: $in_out"
}

t_user_install_declares_the_marketplace_when_only_a_project_declared_it() {
    local top
    in_setup user_declares
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    seed_superpowers
    seed_pin kbajpai/codeo v1.0.14
    seed_project codeo@codeo 1.0.14 "$top"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin marketplace add kbajpai/codeo@v1.0.14' 'plugin install codeo@codeo --scope user'
    [[ $(jq -r '.extraKnownMarketplaces.codeo.source.ref' "$CLAUDE_CONFIG_DIR/settings.json") == v1.0.14 ]] \
        || fail "user settings: $(cat "$CLAUDE_CONFIG_DIR/settings.json" 2>&1)"
}

t_replace_project_scope() {
    local top
    in_setup replace_project
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
    seed_pin kbajpai/codeo v1.0.13
    seed_project codeo@codeo 1.0.13 "$top"
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin marketplace remove codeo' \
        'plugin marketplace add kbajpai/codeo@v1.0.14 --scope project' \
        'plugin install codeo@codeo --scope project'
    [[ $in_out == *'install: codeo v1.0.13 -> v1.0.14 (project scope)'* ]] || fail "stdout: $in_out"
    [[ $(call_pwds 'plugin marketplace remove codeo') == "$in_dir/home" ]] || fail "remove ran in: $(call_pwds 'plugin marketplace remove codeo')"
    [[ $(call_pwds 'plugin install codeo@codeo --scope project') == "$top" ]] || fail "install ran in: $(call_pwds 'plugin install codeo@codeo --scope project')"
}

t_replace_fork_marketplace() {
    in_setup replace_fork
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.14
    seed_pin someone/codeo v1.0.14
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin marketplace remove codeo' \
        'plugin marketplace add kbajpai/codeo@v1.0.14' \
        'plugin install codeo@codeo --scope user'
    [[ $(jq -r '.codeo.source.repo' "$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json") == kbajpai/codeo ]] \
        || fail "marketplace: $(cat "$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json")"
    [[ $in_out == *'install: codeo someone/codeo@v1.0.14 -> v1.0.14 (user scope)'* ]] || fail "stdout: $in_out"
}

t_replace_source_without_repo() {
    in_setup replace_norepo
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    jq '.codeo = {source: {source: "url", url: "https://example.com/codeo.git"}}' \
        "$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json" >"$STUB_DIR/m.new" \
        && mv "$STUB_DIR/m.new" "$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *'install: codeo unknown source -> v1.0.14 (user scope)'* ]] || fail "stdout: $in_out"
    [[ $in_out != *'@ '* ]] || fail "stdout: $in_out"
}

t_replace_failure_reported() {
    in_setup replace_failure
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.13
    : >"$STUB_DIR/add-fail"
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == 'install: codeo is no longer installed: stub claude: add failed; run this again' ]] || fail "stderr: $in_err"
    grep -qx 'plugin marketplace remove codeo' "$STUB_DIR/calls" || fail "calls: $(cat "$STUB_DIR/calls")"
}

t_replace_install_failure_after_add() {
    in_setup replace_install_failure
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.13
    : >"$STUB_DIR/install-fail-codeo"
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == 'install: codeo is no longer installed: stub claude: install failed; run this again' ]] || fail "stderr: $in_err"
    grep -qx 'plugin marketplace add kbajpai/codeo@v1.0.14' "$STUB_DIR/calls" || fail "calls: $(cat "$STUB_DIR/calls")"
}

t_replace_second_scope_failure_names_both() {
    local top
    in_setup replace_second_scope
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    seed_superpowers
    seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
    seed_codeo 1.0.13
    seed_project codeo@codeo 1.0.13 "$top"
    : >"$STUB_DIR/install-fail-codeo-user"
    in_run --scope project
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == 'install: codeo v1.0.14 is installed at project scope but not at user scope: stub claude: install failed; run this again with --scope user' ]] || fail "stderr: $in_err"
    [[ $in_err != *'no longer installed'* ]] || fail "stderr: $in_err"
}

t_replace_first_failure_keeps_no_longer_installed() {
    in_setup replace_first_failure
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.13
    : >"$STUB_DIR/install-fail-codeo"
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == 'install: codeo is no longer installed: stub claude: install failed; run this again' ]] || fail "stderr: $in_err"
    grep -qx 'plugin marketplace add kbajpai/codeo@v1.0.14' "$STUB_DIR/calls" || fail "calls: $(cat "$STUB_DIR/calls")"
}

t_replace_project_failure_names_the_wiped_user_copy() {
    local top sw
    for sw in add-fail install-fail-codeo-project; do
        in_setup "replace_project_failure_$sw"
        printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
        project_repo
        seed_superpowers
        seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
        seed_codeo 1.0.13
        seed_project codeo@codeo 1.0.13 "$top"
        : >"$STUB_DIR/$sw"
        in_run --scope project
        [[ $in_rc -eq 1 ]] || fail "$sw: exit $in_rc, want 1"
        [[ $in_err == 'install: codeo is no longer installed: stub claude: '*'; run this again with --scope project, then once without --scope to restore your user-scope copy' ]] || fail "$sw: stderr: $in_err"
    done
}

t_replace_failure_names_the_dropped_installs() {
    local pa="" pb
    in_setup failure_dropped
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    two_projects
    : >"$STUB_DIR/add-fail"
    in_cwd="$in_dir/home" in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_out == *"$(dropped_line "$pa" project 1.0.13)"* ]] || fail "A not named: $in_out"
    [[ $in_out == *"$(dropped_line "$pb" project 1.0.13)"* ]] || fail "B not named: $in_out"
    [[ $in_err == 'install: codeo is no longer installed: stub claude: add failed; run this again' ]] || fail "stderr: $in_err"
}

t_project_replace_failure_names_the_current_project_too() {
    local pa pb top
    in_setup failure_project_current
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    pa=$top
    two_projects
    seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
    : >"$STUB_DIR/add-fail"
    in_run --scope project
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_out == *"$(dropped_line "$pa" project 1.0.13)"* ]] || fail "A not named: $in_out"
    [[ $in_out == *"$(dropped_line "$pb" project 1.0.13)"* ]] || fail "B not named: $in_out"
}

t_project_replace_failure_after_the_project_names_only_the_others() {
    local pa pb top
    in_setup failure_after_project
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    pa=$top
    two_projects
    seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
    : >"$STUB_DIR/install-fail-codeo-user"
    in_run --scope project
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_out == *"$(dropped_line "$pb" project 1.0.13)"* ]] || fail "B not named: $in_out"
    [[ $in_out != *"for $pa "* ]] || fail "own project named: $in_out"
    [[ $in_err == *'installed at project scope but not at user scope'* ]] || fail "stderr: $in_err"
}

t_failure_before_the_remove_names_nothing() {
    local pa="" pb
    in_setup failure_before_remove
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    two_projects
    : >"$STUB_DIR/list-fail"
    in_cwd="$in_dir/home" in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_out != *"no longer installed for"* ]] || fail "stdout: $in_out"
}

t_given_tag_other_git_failure_is_cannot_read() {
    in_setup given_tag_git_failure
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    echo 1 >"$STUB_DIR/ls-fail"
    in_run --version v1.0.14
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == 'install: cannot read the releases: check the network and try again' ]] || fail "stderr: $in_err"
    echo 2 >"$STUB_DIR/ls-fail"
    in_run --version v1.0.14
    [[ $in_rc -eq 1 ]] || fail "exit 2: exit $in_rc, want 1"
    [[ $in_err == 'install: release v1.0.14 not found in kbajpai/codeo' ]] || fail "exit 2: stderr: $in_err"
}

t_remove_failure_reported() {
    in_setup remove_failure
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.13
    : >"$STUB_DIR/remove-fail"
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == 'install: cannot remove the codeo marketplace: stub claude: remove failed' ]] || fail "stderr: $in_err"
    expect_calls 'plugin marketplace remove codeo'
}

t_corrupt_marketplaces_file() {
    in_setup corrupt_market
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    echo 'not json {' >"$CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json"
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == "install: cannot read the marketplaces ($CLAUDE_CONFIG_DIR/plugins/known_marketplaces.json is not valid JSON)" ]] || fail "stderr: $in_err"
}

t_superpowers_sha_mismatch_fails_closed() {
    # Claude: remote tag SHA mismatch refuses before marketplace add.
    in_setup sp_ls_mismatch
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    : >"$STUB_DIR/sp-ls-bad-sha"
    in_run
    [[ $in_rc -eq 1 ]] || fail "ls-remote mismatch: exit $in_rc, want 1"
    [[ $in_err == *'obra/superpowers@v7.1.0 resolved to'* ]] || fail "ls-remote mismatch err: $in_err"
    ! grep -q 'plugin install superpowers@' "$STUB_DIR/calls" || fail "superpowers installed despite ls-remote mismatch"

    # Claude: marketplace HEAD mismatch after add removes marketplace and refuses before install.
    in_setup sp_mp_mismatch
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    : >"$STUB_DIR/sp-mp-bad-sha"
    in_run
    [[ $in_rc -eq 1 ]] || fail "marketplace mismatch: exit $in_rc, want 1"
    [[ $in_err == *'installed marketplace commit'*'does not match'* ]] || fail "marketplace mismatch err: $in_err"
    grep -q 'plugin marketplace remove superpowers-dev' "$STUB_DIR/calls" || fail "mismatched marketplace not removed"
    ! grep -q 'plugin install superpowers@' "$STUB_DIR/calls" || fail "superpowers installed despite marketplace mismatch"

    # agy: clone HEAD mismatch refuses before agy plugin install.
    in_setup sp_agy_mismatch
    in_agy
    : >"$STUB_DIR/sp-clone-bad-sha"
    in_run --engine agy
    [[ $in_rc -eq 1 ]] || fail "agy mismatch: exit $in_rc, want 1"
    [[ $in_err == *'obra/superpowers@v7.1.0 clone HEAD'*'does not match'* ]] || fail "agy mismatch err: $in_err"
    [[ ! -d $in_dir/agy-plugins/superpowers ]] || fail "superpowers installed in agy despite SHA mismatch"
}

t_superpowers_failures_reported() {
    local sw
    for sw in add-fail-superpowers install-fail-superpowers; do
        in_setup "sp_fail_$sw"
        printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
        : >"$STUB_DIR/$sw"
        in_run
        [[ $in_rc -eq 1 ]] || fail "$sw: exit $in_rc, want 1"
        [[ $in_err == 'install: superpowers is not installed: stub claude: '* ]] || fail "$sw: stderr: $in_err"
        [[ $in_err != *'no longer'* ]] || fail "$sw: stderr: $in_err"
    done
}

t_codeo_failures_reported() {
    local sw
    for sw in add-fail install-fail-codeo; do
        in_setup "codeo_fail_$sw"
        printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
        seed_superpowers
        : >"$STUB_DIR/$sw"
        in_run
        [[ $in_rc -eq 1 ]] || fail "$sw: exit $in_rc, want 1"
        [[ $in_err == 'install: codeo is not installed: stub claude: '* ]] || fail "$sw: stderr: $in_err"
    done
}

t_disabled_superpowers_is_enabled() {
    in_setup disabled_sp
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.14
    jq 'map(if .id | startswith("superpowers@") then .enabled = false else . end)' "$STUB_DIR/list.json" >"$STUB_DIR/list.new" \
        && mv "$STUB_DIR/list.new" "$STUB_DIR/list.json"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin enable superpowers@superpowers-marketplace --scope user'
    [[ $in_out == *'install: superpowers enabled (user scope)'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: done - codeo v1.0.14, user scope, superpowers 7.0.2'* ]] || fail "stdout: $in_out"
    [[ $(jq '[.[] | select(.enabled == false)] | length' "$STUB_DIR/list.json") -eq 0 ]] || fail "list: $(cat "$STUB_DIR/list.json")"
}

t_disabled_codeo_is_enabled() {
    in_setup disabled_codeo
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.14
    jq 'map(if .id == "codeo@codeo" then .enabled = false else . end)' "$STUB_DIR/list.json" >"$STUB_DIR/list.new" \
        && mv "$STUB_DIR/list.new" "$STUB_DIR/list.json"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin enable codeo@codeo --scope user'
    [[ $in_out == *'install: codeo v1.0.14 enabled (user scope)'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: done - codeo v1.0.14, user scope, superpowers 7.0.2'* ]] || fail "stdout: $in_out"
    [[ $in_out == *restart* ]] || fail "no restart line: $in_out"
    [[ $(jq '[.[] | select(.enabled == false)] | length' "$STUB_DIR/list.json") -eq 0 ]] || fail "list: $(cat "$STUB_DIR/list.json")"
}

t_downgrade_with_given_tag() {
    in_setup downgrade
    printf 'a\trefs/tags/v1.0.14\nb\trefs/tags/v1.0.13\n' >"$STUB_DIR/tags"
    seed_superpowers
    seed_codeo 1.0.14
    in_run --version v1.0.13
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls 'plugin marketplace remove codeo' \
        'plugin marketplace add kbajpai/codeo@v1.0.13' \
        'plugin install codeo@codeo --scope user'
    [[ $in_out == *'install: codeo v1.0.14 -> v1.0.13 (user scope)'* ]] || fail "stdout: $in_out"
}

# project_repo: the work directory becomes a git repository; sets top (the caller's local) to its top level.
project_repo() {
    "$real_git" -C "$in_dir/work" init -q
    top=$("$real_git" -C "$in_dir/work" rev-parse --show-toplevel)
}

# seed_project <id> <version> <projectPath>: a project-scope entry.
seed_project() {
    jq --arg id "$1" --arg v "$2" --arg p "$3" '. + [{id: $id, version: $v, scope: "project", enabled: true, projectPath: $p}]' \
        "$STUB_DIR/list.json" >"$STUB_DIR/list.new" && mv "$STUB_DIR/list.new" "$STUB_DIR/list.json"
}

project_calls=(
    'plugin marketplace add obra/superpowers@v7.1.0 --scope project'
    'plugin install superpowers@superpowers-dev --scope project'
    'plugin marketplace add kbajpai/codeo@v1.0.14 --scope project'
    'plugin install codeo@codeo --scope project'
)

t_project_scope_installs_both() {
    local top
    in_setup project_both
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls "${project_calls[@]}"
    [[ $in_out == *'install: superpowers installed (project scope)'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: codeo v1.0.14 installed (project scope)'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: done - codeo v1.0.14, project scope, superpowers 7.0.2'* ]] || fail "stdout: $in_out"
    [[ $(jq -r '.[].projectPath' "$STUB_DIR/list.json" | sort -u) == "$top" ]] || fail "list: $(cat "$STUB_DIR/list.json")"
}

t_project_scope_outside_repo() {
    in_setup project_outside
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    in_run --scope project
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == "install: project scope must run inside the project's git repository" ]] || fail "stderr: $in_err"
    [[ ! -s $STUB_DIR/calls ]] || fail "claude was called: $(cat "$STUB_DIR/calls")"
}

t_project_scope_from_subdirectory() {
    local top
    in_setup project_subdir
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    mkdir -p "$in_dir/work/a/b"
    in_rc=0
    (cd "$in_dir/work/a/b" && env -i PATH="$in_dir/bin" HOME="$in_dir/home" STUB_DIR="$STUB_DIR" \
        CLAUDE_CONFIG_DIR="$CLAUDE_CONFIG_DIR" "$bash_abs" "$script" --plugin-only --scope project) >"$in_dir/out" 2>"$in_dir/err" || in_rc=$?
    in_out=$(cat "$in_dir/out")
    in_err=$(cat "$in_dir/err")
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == *'install: done - codeo v1.0.14, project scope, superpowers 7.0.2'* ]] || fail "stdout: $in_out"
    [[ $(sort -u "$STUB_DIR/pwds") == "$top" ]] || fail "claude ran in: $(sort -u "$STUB_DIR/pwds")"
    [[ $(jq -r '.[].projectPath' "$STUB_DIR/list.json" | sort -u) == "$top" ]] || fail "list: $(cat "$STUB_DIR/list.json")"
}

t_project_rerun_changes_nothing() {
    local top
    in_setup project_rerun
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "first run: exit $in_rc (stderr: $in_err)"
    : >"$STUB_DIR/calls"
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -s $STUB_DIR/calls ]] || fail "claude was never asked"
    [[ -z $(grep -v '^plugin list' "$STUB_DIR/calls") ]] || fail "calls: $(cat "$STUB_DIR/calls")"
    [[ $in_out == *'install: superpowers already installed (project scope), left alone'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: codeo v1.0.14 already installed (project scope)'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: nothing changed - codeo v1.0.14, project scope, superpowers 7.0.2' ]] || fail "stdout: $in_out"
}

t_project_after_user_install() {
    local top
    in_setup project_after_user
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    seed_superpowers
    seed_codeo 1.0.14
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls "${project_calls[@]}"
    [[ $in_out == *"codeo already on disk"* ]] || fail "claude output was hidden: $in_out"
    [[ $in_out == *'install: done - codeo v1.0.14, project scope, superpowers 7.0.2'* ]] || fail "stdout: $in_out"
    [[ $(jq '[.[] | select(.scope == "user")] | length' "$STUB_DIR/list.json") -eq 2 ]] || fail "user entries changed: $(cat "$STUB_DIR/list.json")"
    [[ $(jq --arg t "$top" '[.[] | select(.scope == "project" and .projectPath == $t)] | length' "$STUB_DIR/list.json") -eq 2 ]] \
        || fail "list: $(cat "$STUB_DIR/list.json")"
}

t_other_projects_install_not_counted() {
    local top
    in_setup project_other
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    seed_project superpowers@superpowers-marketplace 7.0.2 /somewhere/else
    seed_project codeo@codeo 1.0.14 /somewhere/else
    seed_pin kbajpai/codeo v1.0.14
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_calls "${project_calls[@]}"
    [[ $(jq --arg t "$top" '[.[] | select(.projectPath == $t)] | length' "$STUB_DIR/list.json") -eq 2 ]] || fail "list: $(cat "$STUB_DIR/list.json")"
}

# readme_headings <file> <level-prefix>: the headings of that level, outside code fences.
readme_headings() {
    awk -v p="$2 " '/^```/{f=!f} !f && index($0, p) == 1 {print}' "$1"
}

# readme_snippet: the README's project snippet, its first ```json fenced block.
readme_snippet() {
    awk '/^```json$/ { on = 1; next } /^```$/ && on { exit } on' "$repo/docs/installing.md"
}

t_project_scope_writes_the_readme_snippet() {
    local top
    in_setup project_snippet
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -n $(readme_snippet) ]] || fail "the README has no json snippet"
    [[ $(jq -S . "$top/.claude/settings.json") == "$(readme_snippet | jq -S .)" ]] \
        || fail "project settings differ from the README snippet: $(cat "$top/.claude/settings.json" 2>&1)"
}

t_user_scope_declares_in_user_settings() {
    in_setup user_settings
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $(jq -r '.extraKnownMarketplaces.codeo.source.ref' "$CLAUDE_CONFIG_DIR/settings.json") == v1.0.14 ]] \
        || fail "user settings: $(cat "$CLAUDE_CONFIG_DIR/settings.json" 2>&1)"
    [[ $(jq -r '.enabledPlugins["codeo@codeo"]' "$CLAUDE_CONFIG_DIR/settings.json") == true ]] \
        || fail "user settings: $(cat "$CLAUDE_CONFIG_DIR/settings.json")"
    [[ $(jq -r '.enabledPlugins["superpowers@superpowers-dev"]' "$CLAUDE_CONFIG_DIR/settings.json") == true ]] \
        || fail "user settings: $(cat "$CLAUDE_CONFIG_DIR/settings.json")"
}

t_remove_from_home_leaves_project_settings() {
    local top
    in_setup remove_home
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
    project_repo
    seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
    seed_pin kbajpai/codeo v1.0.13
    seed_project codeo@codeo 1.0.13 "$top"
    mkdir -p "$top/.claude"
    printf '%s\n' '{"enabledPlugins":{"codeo@codeo":true},"extraKnownMarketplaces":{"codeo":{"source":{"source":"github","repo":"kbajpai/codeo","ref":"v1.0.13"}}}}' \
        >"$top/.claude/settings.json"
    cp "$top/.claude/settings.json" "$in_dir/before"
    printf '%s' "$top/.claude/settings.json" >"$STUB_DIR/watch-settings"
    in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -f $STUB_DIR/settings-at-remove ]] || fail "the stub saw no remove call with a project file"
    cmp -s "$in_dir/before" "$STUB_DIR/settings-at-remove" || fail "the remove changed the project file: $(cat "$STUB_DIR/settings-at-remove")"
    [[ $(call_pwds 'plugin marketplace remove codeo') == "$in_dir/home" ]] || fail "remove ran in: $(call_pwds 'plugin marketplace remove codeo')"
    [[ $(jq -r '.extraKnownMarketplaces.codeo.source.ref' "$top/.claude/settings.json") == v1.0.14 ]] \
        || fail "project settings: $(cat "$top/.claude/settings.json")"
}

t_readme_sections() {
    local want got h
    want=$'## How it works\n## Quick start\n## Documentation\n## The skills\n## Contributing'
    got=$(readme_headings "$repo/README.md" '##')
    [[ $got == "$want" ]] || fail "README ## headings are not the five in order: $got"
    ! grep -qxF '## Contents' "$repo/README.md" || fail "README still has ## Contents"
    for h in 'Tests' 'Checking a dossier' 'Replaying finished dossiers' 'Dev container'; do
        ! grep -qxF "## $h" "$repo/README.md" || fail "README still has ## $h"
    done
}

t_contributing_sections() {
    local h
    [[ -f $repo/CONTRIBUTING.md ]] || { fail "CONTRIBUTING.md does not exist"; return 0; }
    grep -qxF '# Contributing' "$repo/CONTRIBUTING.md" || fail "no # Contributing heading"
    for h in 'Dev container' 'Tests' 'Checking a dossier' 'Replaying finished dossiers'; do
        grep -qxF "## $h" "$repo/CONTRIBUTING.md" || fail "CONTRIBUTING.md lacks ## $h"
    done
}

t_readme_links_resolve() {
    local f target
    for f in README.md docs/installing.md docs/uninstalling.md docs/updating.md CONTRIBUTING.md; do
        [[ -f $repo/$f ]] || { fail "$f does not exist"; continue; }
        while IFS= read -r target; do
            target=${target%%#*}
            [[ -n $target ]] || continue
            [[ -e $repo/$(dirname "$f")/$target ]] || fail "$f links to $target, which does not exist"
        done < <(grep -o ']([^)]*)' "$repo/$f" | sed 's/^](//; s/)$//' | grep -v -E '^[a-z]+:' || true)
    done
}

# readme_install_lines: every README or installing-page line that runs the installer through curl.
readme_install_lines() {
    grep -hE '^curl -fsSL .*install\.sh' "$repo/README.md" "$repo/docs/installing.md" || true
}

t_pages_say_the_installer_refuses_another_projects_command() {
    local f
    for f in docs/setting-up.md .devcontainer/README.md README.md; do
        grep -q -- '--replace-command' "$repo/$f" || fail "$f does not name --replace-command"
    done
}

t_readme_install_command_runs() {
    local line n=0 plain=0 ver=0 proj=0
    while IFS= read -r line; do
        n=$((n + 1))
        in_setup "readme_$n"; in_mode=''
        in_release v1.0.13
        in_release v1.0.14
        mv "$in_dir/bin/curl" "$in_dir/bin/curl-stub"
        cat >"$in_dir/bin/curl" <<STUB
#!/usr/bin/env bash
for a in "\$@"; do
    if [[ \$a == https://raw.githubusercontent.com/kbajpai/codeo/main/install.sh ]]; then
        cat "$script"
        exit 0
    fi
done
exec "$in_dir/bin/curl-stub" "\$@"
STUB
        chmod +x "$in_dir/bin/curl"
        [[ $line != *'--scope project'* ]] || "$real_git" -C "$in_dir/work" init -q
        in_rc=0
        # the README's command runs as written, in the default mode, against fixture releases
        (cd "$in_dir/work" && env -i PATH="$in_dir/bin" HOME="$in_dir/home" STUB_DIR="$STUB_DIR" \
            CLAUDE_CONFIG_DIR="$CLAUDE_CONFIG_DIR" "$bash_abs" -c "$line") >"$in_dir/out" 2>"$in_dir/err" || in_rc=$?
        in_out=$(cat "$in_dir/out")
        in_err=$(cat "$in_dir/err")
        [[ $in_rc -eq 0 ]] || fail "'$line' exit $in_rc (stderr: $in_err)"
        [[ -z $in_err ]] || fail "'$line' stderr: $in_err"
        [[ $in_out == *'install: done - '* || $in_out == *'install: nothing changed - '* ]] || fail "'$line' stdout: $in_out"
        if [[ $line == *--version* ]]; then ver=1
        elif [[ $line == *'--scope project'* ]]; then proj=1
        else plain=1; fi
    done < <(readme_install_lines)
    ((n >= 3)) || fail "README has $n curl install lines, want at least 3"
    ((plain && ver && proj)) || fail "README lacks a plain, a --version and a --scope project install line"
}

t_quickstart_has_one_install_command() {
    local step
    step=$(awk '/^## 3\. Install the codeo command/ { on = 1; next } on && /^## / { exit } on' "$repo/docs/quickstart.md")
    [[ -n $step ]] || { fail "docs/quickstart.md has no step 3 heading"; return 0; }
    [[ $step == *'install.sh | bash'* ]] || fail "quickstart step 3 has no install.sh | bash command"
    [[ $step != *'-o ~/.local/bin/codeo'* ]] || fail "quickstart step 3 still downloads codeo by hand"
    ! grep -q 'raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo ' "$repo/docs/quickstart.md" \
        || fail "docs/quickstart.md still has the hand-written download"
}

t_updating_describes_the_guard_and_the_version_floor() {
    local f=$repo/docs/updating.md
    grep -qF -- '--replace-command' "$f" || fail "docs/updating.md does not mention --replace-command"
    grep -qF -- 'v1.0.12' "$f" || fail "docs/updating.md does not name v1.0.12, the first release that ships the codeo command"
    grep -qF -- 'A plain run prints `install: release v1.3.0` first' "$f" \
        || fail "docs/updating.md does not name v1.3.0 for the plain-run transcript"
    ! grep -qF 'ships no `codeo` command' "$f" || fail "docs/updating.md still says a release before v1.0.12 ships no codeo command"
    ! grep -qF 'replaces it with codeo' "$f" || fail "docs/updating.md still says a plain run replaces the project's command"
}

t_updating_says_when_the_setup_line_prints() {
    local f=$repo/docs/updating.md
    ! grep -qF 'printed after the man page or a completion is written' "$f" || fail "docs/updating.md still says the set-up line follows every man page or completion write"
    grep -qF 'printed when the man page or a completion is written for the first time' "$f" || fail "docs/updating.md does not say the set-up line is for a first-time man page or completion"
}

t_installing_documents_the_modes() {
    local w f=$repo/docs/installing.md
    for w in '--cli-only' '--plugin-only' 'SHA256SUMS' 'CODEO_HOME'; do
        grep -qF -- "$w" "$f" || fail "docs/installing.md does not mention $w"
    done
    ! grep -qF 'installs the two plugins and not the `codeo` host command' "$f" \
        || fail "docs/installing.md still says install.sh does not install the host command"
}

t_devcontainer_readme_install_uses_installer() {
    local f=$repo/.devcontainer/README.md
    ! grep -q 'raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo ' "$f" \
        || fail ".devcontainer/README.md still has the hand-written download"
    grep -qF 'install.sh | bash -s -- --cli-only' "$f" || fail ".devcontainer/README.md has no install.sh --cli-only line"
}

t_docs_describe_private_repositories() {
    local f page
    for page in docs/setting-up.md docs/installing.md docs/updating.md .devcontainer/README.md; do
        f=$repo/$page
        for want in GH_TOKEN GITHUB_TOKEN 'gh auth token' SHA256SUMS; do
            grep -qF -- "$want" "$f" || fail "$page does not mention $want"
        done
    done
    ! grep -qi 'repository is public' "$repo/docs/setting-up.md" || fail "docs/setting-up.md still says the repository is public"
    ! grep -qi 'use no credentials' "$repo/docs/setting-up.md" || fail "docs/setting-up.md still says the downloads use no credentials"
    for page in docs/container-templates.md .devcontainer/README.md; do
        ! grep -qi 'has no authenticated fetch' "$repo/$page" || fail "$page still says there is no authenticated fetch"
        ! grep -qiE 'use no credentials|fetch without credentials' "$repo/$page" || fail "$page still says the downloads use no credentials"
    done
}

t_help_names_the_token_variables() {
    local out
    out=$(bash "$script" --help)
    [[ $out == *GH_TOKEN* && $out == *GITHUB_TOKEN* ]] || fail "install.sh --help does not name GH_TOKEN and GITHUB_TOKEN"
    out=$(bash "$repo/templates/containers/.devcontainer/codeo" update --help 2>&1)
    [[ $out == *GH_TOKEN* && $out == *GITHUB_TOKEN* ]] || fail "codeo update --help does not name GH_TOKEN and GITHUB_TOKEN"
}

t_readme_names_only_real_options() {
    local help line opt
    help=$(bash "$script" --help)
    while IFS= read -r line; do
        for opt in $(printf '%s\n' "${line#*install.sh}" | grep -oE -- '--[A-Za-z][A-Za-z-]*' || true); do
            case $opt in --help) continue ;; esac
            [[ $help == *"$opt"* ]] || fail "README shows $opt after install.sh; --help does not list it"
        done
    done < <(grep -hF 'install.sh' "$repo/README.md" "$repo/docs/installing.md" || true)
}

# readme_install_blocks: each fenced block of the README that has a line starting "install: release",
# reduced to its "install:" lines; every block is followed by a line holding only "--".
readme_install_blocks() {
    awk '
        /^```/ { if (on) { if (has) { printf "%s--\n", buf } on = 0; has = 0; buf = "" } else { on = 1 } next }
        on && /^install: / { buf = buf $0 "\n"; if ($0 ~ /^install: release/) has = 1 }
    ' "$repo/docs/installing.md" "$repo/docs/updating.md"
}

# readme_install_prose: every README line outside fenced blocks that starts "install: ", and every
# inline code span there that starts "install: " (backticks stripped), one per line.
readme_install_prose() {
    local text
    text=$(awk '/^```/ { f = !f; next } !f' "$repo/docs/installing.md" "$repo/docs/updating.md")
    grep -E '^install: ' <<<"$text" || true
    { grep -oE '`install: [^`]*`' <<<"$text" || true; } | tr -d '`'
}

# scenario_lines <name>: the "install:" lines (stdout, then stderr) of a stubbed run.
scenario_lines() {
    local top n=$1
    in_setup "scenario_$n"
    printf 'a\trefs/tags/v1.0.14\nb\trefs/tags/v1.0.13\n' >"$STUB_DIR/tags"
    case $n in
        fresh-user) in_run ;;
        rerun-user) seed_superpowers; seed_codeo 1.0.14; in_run ;;
        user-replace-down) seed_superpowers; seed_codeo 1.0.14; in_run --version v1.0.13 ;;
        user-replace-up) seed_superpowers; seed_codeo 1.0.13; in_run ;;
        fresh-project) project_repo; in_run --scope project ;;
        rerun-project)
            project_repo
            seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
            seed_pin kbajpai/codeo v1.0.14
            seed_project codeo@codeo 1.0.14 "$top"
            in_run --scope project ;;
        user-replace-in-pinned-project)
            project_repo
            seed_superpowers
            seed_codeo 1.0.13
            seed_project codeo@codeo 1.0.13 "$top"
            in_run ;;
        project-replace-with-user-copy | project-replace-user-install-fails | project-replace-project-install-fails)
            project_repo
            seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
            seed_codeo 1.0.13
            seed_project codeo@codeo 1.0.13 "$top"
            [[ $n != project-replace-user-install-fails ]] || : >"$STUB_DIR/install-fail-codeo-user"
            [[ $n != project-replace-project-install-fails ]] || : >"$STUB_DIR/install-fail-codeo-project"
            in_run --scope project ;;
        user-replace-two-projects | user-replace-local)
            local pa pb
            two_projects
            [[ $n != user-replace-local ]] || seed_local 1.0.13 "$in_dir/pc"
            in_cwd="$in_dir/home" in_run ;;
        restore-project)
            project_repo
            seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
            in_run --scope project ;;
        project-replace-other-project)
            local pa pb
            project_repo
            pa=$top
            two_projects
            seed_project superpowers@superpowers-marketplace 7.0.2 "$top"
            in_run --scope project ;;
        user-replace-disabled)
            seed_superpowers
            seed_codeo 1.0.13
            jq 'map(if .id == "codeo@codeo" then .enabled = false else . end)' "$STUB_DIR/list.json" >"$STUB_DIR/list.new" \
                && mv "$STUB_DIR/list.new" "$STUB_DIR/list.json"
            in_run ;;
        replace-add-fails-with-drops)
            local pa pb
            two_projects
            seed_local 1.0.13 "$in_dir/pc"
            : >"$STUB_DIR/add-fail"
            in_cwd="$in_dir/home" in_run ;;
        replace-add-fails)
            seed_superpowers
            seed_codeo 1.0.13
            : >"$STUB_DIR/add-fail"
            in_run ;;
        # the host command half: the lines the pages quote in prose
        cli-noclaude) in_mode=''; in_release v1.3.0; in_hide claude; in_run ;;
        cli-noclaude-rerun) in_mode=''; in_release v1.3.0; in_hide claude; in_run; in_run ;;
        cli-all-rerun) in_mode=''; in_release v1.3.0; in_run; in_run ;;
        cli-all-fresh) in_mode=''; in_release v1.3.0; in_run ;;
        cli-missing-tools) in_mode=''; in_release v1.3.0; in_hide jq; in_run ;;
        cli-git-home) in_mode=''; in_release v1.3.0; mkdir -p "$in_dir/home/codeo/.git"; in_run --cli-only ;;
        cli-nosums) in_mode=''; in_release v1.3.0 --no-sums; in_run --cli-only ;;
        cli-missing-curl) in_mode=''; in_release v1.3.0; in_hide curl; in_run ;;
        cli-old-release) in_mode=''; in_release v1.3.0 --omit .devcontainer/codeo-serve.sh; in_sed '/codeo-serve.sh/d' "$STUB_DIR/release/v1.3.0/SHA256SUMS"; in_run --cli-only ;;
        cli-foreign-launcher) in_mode=''; in_release v1.3.0; seed_launcher acme acme/widgets; in_run ;;
        cli-scope-project-noclaude) in_mode=''; in_release v1.3.0; in_hide claude; in_run --scope project ;;
        cli-scope-project-agy) in_mode=''; in_release v1.3.0; in_agy; in_run --engine agy --scope project ;;
        cli-old-release-refused) in_mode=''; in_release v1.0.11; in_run --version v1.0.11 ;;
        cli-required-file-missing) in_mode=''; in_release v1.3.0 --omit .devcontainer/codeo-host.sh; in_run --version v1.3.0 ;;
        *) fail "unknown scenario $n" ;;
    esac
    { printf '%s\n' "$in_out"; printf '%s\n' "$in_err"; } | grep -E '^install: ' | sed "s#$in_dir/home#/home/you#g" || true
}

# norm_block: install lines with each project path and the failure message replaced by a placeholder.
norm_block() {
    sed -E 's/ for [^ ]+ \(/ for <path> (/; s/is no longer installed: .*; run this again$/is no longer installed: <msg>; run this again/'
}

# t_readme_install_blocks_match_the_script: every README output block that has an "install: release" line
# equals the install lines of a stubbed run, and every other install line the README quotes in prose is a
# line some stubbed run or stubbed failure prints; a "<...>" in the README stands for any text.
t_readme_install_blocks_match_the_script() {
    local s all="" block="" line nblocks=0 found pat
    local -a ok_names=(fresh-user rerun-user user-replace-down user-replace-up fresh-project rerun-project
        user-replace-in-pinned-project project-replace-with-user-copy user-replace-two-projects
        project-replace-other-project user-replace-local restore-project user-replace-disabled
        # a failed run is compared as a block too: the README shows one, its dropped lines before the error
        replace-add-fails-with-drops
        # the host command transcript of a plain run on a host without claude
        cli-noclaude)
    local -a fail_names=(replace-add-fails replace-add-fails-with-drops project-replace-user-install-fails project-replace-project-install-fails)
    local -a cli_names=(cli-all-fresh cli-noclaude cli-noclaude-rerun cli-all-rerun cli-missing-tools cli-git-home cli-nosums cli-missing-curl cli-old-release cli-foreign-launcher cli-scope-project-noclaude cli-old-release-refused cli-required-file-missing cli-scope-project-agy)
    local -a got_blocks=()
    for s in "${cli_names[@]}"; do
        all+="$(scenario_lines "$s")"$'\n'
    done
    for s in "${ok_names[@]}"; do
        got_blocks+=("$(scenario_lines "$s")")
        all+="${got_blocks[-1]}"$'\n'
    done
    for s in "${fail_names[@]}"; do
        all+="$(scenario_lines "$s")"$'\n'
    done
    while IFS= read -r line; do
        if [[ $line == -- ]]; then
            nblocks=$((nblocks + 1))
            block=${block%$'\n'}
            found=0
            block=$(printf '%s' "$block" | norm_block)
            for s in "${got_blocks[@]}"; do
                [[ $(printf '%s' "$s" | norm_block) != "$block" ]] || found=1
            done
            ((found)) || fail "README block matches no scenario:"$'\n'"$block"
            block=""
        else
            block+="$line"$'\n'
        fi
    done < <(readme_install_blocks)
    ((nblocks >= 8)) || fail "README has $nblocks install output blocks, want at least 8"
    while IFS= read -r line; do
        [[ -n $line ]] || continue
        pat=$(printf '%s' "$line" | sed -E 's/<[^>]*>/\x01/g')
        pat=${pat//$'\x01'/*}
        found=0
        while IFS= read -r s; do
            # shellcheck disable=SC2053
            if [[ $s == $pat ]]; then found=1; break; fi
        done <<<"$all"
        ((found)) || fail "README quotes a line no scenario prints: $line"
    done < <(readme_install_prose)
}

# t_installing_transcript_lists_files_in_install_order: the host command transcript in docs/installing.md (the
# fenced block that holds "install: wrote" lines) has the install lines a fixture run of the default mode on a
# host without claude prints: the release line, the skip note, the same files in the same order, the PATH
# hint, the shell hint and the summary.
t_installing_transcript_lists_files_in_install_order() {
    in_setup doc_order; in_mode=''
    in_release v1.3.0
    in_hide claude
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -z $in_err ]] || fail "stderr is not empty, so the transcript omits lines: $in_err"
    local want got
    want=$(printf '%s\n' "$in_out" | grep -E '^install: ' \
        | sed "s#$in_dir/home#/home/you#")
    got=$(awk '/^```/ { if (on) { if (has) { printf "%s", buf; exit } on = 0; has = 0; buf = "" } else { on = 1 } next }
        on && /^install: / { buf = buf $0 "\n"; if ($0 ~ /^install: wrote /) has = 1 }' "$repo/docs/installing.md")
    got=${got%$'\n'}
    [[ -n $got ]] || fail "docs/installing.md has no transcript block with install: wrote lines"
    [[ $got == "$want" ]] || fail "docs/installing.md transcript differs from a run:"$'\n'"--- doc"$'\n'"$got"$'\n'"--- run"$'\n'"$want"
}

# page_has <text>...: docs/installing.md holds each text (fixed string).
page_has() {
    local w
    for w in "$@"; do
        grep -qF -- "$w" "$repo/docs/installing.md" || fail "docs/installing.md lacks: $w"
    done
}

t_installing_describes_the_launcher_guard() {
    page_has "is not codeo's own command" '--replace-command' '^upd_codename=codeo$' 'raw.githubusercontent.com/kbajpai/codeo/' \
        'cannot be combined with `--plugin-only`' 'exit 1, nothing fetched or written'
    ! grep -qF 'replaces whatever command is at that path' "$repo/docs/installing.md" \
        || fail "docs/installing.md still says a run replaces whatever command is at the path"
    grep -qE '^  install\.sh .*--replace-command|\[--cli-only \| --plugin-only\] \[--replace-command\]' "$repo/docs/installing.md" \
        || fail "docs/installing.md usage line lacks --replace-command"
}

t_installing_describes_the_corrected_messages() {
    page_has 'names every missing tool it can find before the release is resolved' 'is checked once `SHA256SUMS` is fetched' \
        'install: --scope project needs claude (Claude Code), which is not installed' \
        'predates the host command files the installer needs (.devcontainer/codeo-host.sh was first published in v1.0.12); to install that release'"'"'s plugins run install.sh --plugin-only --version <tag>; nothing changed' \
        'install: ~/codeo is a git checkout; set CODEO_HOME to the directory codeo should keep its files in, or run install.sh --plugin-only to install the plugins alone' \
        'written for the first time'
    ! grep -qF 'newly written' "$repo/docs/installing.md" || fail "docs/installing.md still says newly written"
    ! grep -qF 'when it wrote the man page or a completion it prints one line pointing at the shell setup' "$repo/docs/installing.md" || fail "docs/installing.md says the set-up line prints for every man page or completion write"
    grep -qF 'when it writes the man page or a completion for the first time it prints one line pointing at the shell setup' "$repo/docs/installing.md" || fail "docs/installing.md does not say the set-up line prints for first-time writes"
    ! grep -qF 'names every missing tool, installs nothing' "$repo/docs/installing.md" || fail "docs/installing.md still promises every missing tool up front"
}

t_installing_names_the_release_of_the_transcripts() {
    page_has 'The host command transcripts on this page come from `v1.3.0`' 'the `--plugin-only` transcripts from `v1.0.13` and `v1.0.14`' \
        'a release before v1.1.0'
}

t_installing_chart_puts_the_skip_note_before_the_cli_files() {
    local chart skip stage
    chart=$(awk '/^```mermaid/ { on = 1; next } /^```/ { if (on) exit } on' "$repo/docs/installing.md")
    skip=$(grep -n 'skip note' <<<"$chart" | head -n1 | cut -d: -f1)
    stage=$(grep -n 'stage:' <<<"$chart" | head -n1 | cut -d: -f1)
    [[ -n $skip && -n $stage ]] || fail "the first chart lacks a skip note line or a stage: line"
    ((skip < stage)) || fail "the skip note (line $skip) does not come before stage: (line $stage)"
    grep -qF -- '--replace-command' <<<"$chart" || fail "the chart has no guard node"
}

# t_readme_has_no_offered_again_claim: neither the README nor the CHANGELOG says another project's install
# is offered again.
t_readme_has_no_offered_again_claim() {
    local f
    for f in README.md docs/installing.md docs/setting-up.md docs/first-workflow.md docs/configuration.md docs/troubleshooting.md docs/uninstalling.md docs/updating.md CHANGELOG.md; do
        ! grep -qE 'offered again|offered them again|are offered' "$repo/$f" || fail "$f still says an install is offered again"
    done
}

# t_readme_names_the_restore_command: the README quotes the restore line the script prints for a dropped
# project install and for a dropped local one (the path and version in each stand for the project's own).
t_readme_names_the_restore_command() {
    local s line norm
    local docs=("$repo/README.md" "$repo/docs/updating.md")
    grep -qF 'claude plugin install codeo@codeo --scope project' "${docs[@]}" || fail "README lacks the project restore command"
    ! grep -qF 'install.sh --scope project there' "${docs[@]}" || fail "README still restores a project with the installer"
    for s in user-replace-two-projects user-replace-local; do
        line=$(scenario_lines "$s" | grep -F 'restore it' | tail -n 1)
        [[ -n $line ]] || fail "scenario $s prints no restore line"
        norm=$(printf '%s' "$line" | sed -E 's/ for [^ ]+ \(/ for <path> (/; s/, v[0-9.]+\)/, vX)/')
        grep -qxF "$norm" <(grep -hE '^install: codeo is no longer installed for ' "${docs[@]}" | sed -E 's/ for [^ ]+ \(/ for <path> (/; s/, v[0-9.]+\)/, vX)/') || fail "README does not quote: $line"
    done
}

# t_readme_restore_blocks_do_not_replace: no README code block that starts with "$ cd <project>" runs the
# installer (a restore command is not a replace).
t_readme_restore_blocks_do_not_replace() {
    local bad
    bad=$(awk '/^```/ { if (f) { if (cd && inst) print blk; blk = ""; cd = 0; inst = 0 } f = !f; next }
        f { blk = blk $0 "\n"; if ($0 ~ /^\$ cd /) cd = 1; if ($0 ~ /install\.sh/) inst = 1 }' "$repo/README.md" "$repo/docs/installing.md" "$repo/docs/uninstalling.md" "$repo/docs/updating.md")
    [[ -z $bad ]] || fail "a README restore block runs the installer: $bad"
}

# in_timeout_stub <name>...: a stand-in under each name in the scratch bin/ that logs "<name> <args>" to
# $STUB_DIR/timeout-calls, then runs the command.
in_timeout_stub() {
    local n
    for n in "$@"; do
        # shellcheck disable=SC2016
        printf '#!/bin/bash\necho "${0##*/} $*" >>"%s/timeout-calls"\nshift\nexec "$@"\n' "$STUB_DIR" >"$in_dir/bin/$n"
        chmod +x "$in_dir/bin/$n"
    done
}

t_release_lookup_uses_gtimeout_when_timeout_is_absent() {
    in_setup lookup-gtimeout
    printf 'a\trefs/tags/v1.0.9\nb\trefs/tags/v99.0.0\nc\trefs/tags/v1.0.8\nd\trefs/tags/v2.0.0-rc1\ne\trefs/tags/nightly\n' >"$STUB_DIR/tags"
    in_hide timeout
    in_timeout_stub gtimeout
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == 'install: release v99.0.0'* ]] || fail "stdout: $in_out"
    grep -qxF 'gtimeout 20 git ls-remote --tags --refs https://github.com/kbajpai/codeo v*' "$STUB_DIR/timeout-calls" \
        || fail "timeout-calls: $(cat "$STUB_DIR/timeout-calls" 2>&1)"
}

t_release_lookup_runs_without_a_timeout_binary() {
    in_setup lookup-none
    printf 'a\trefs/tags/v1.0.9\nb\trefs/tags/v99.0.0\nc\trefs/tags/v1.0.8\nd\trefs/tags/v2.0.0-rc1\ne\trefs/tags/nightly\n' >"$STUB_DIR/tags"
    in_hide timeout
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out == 'install: release v99.0.0'* ]] || fail "stdout: $in_out"
    grep -q 'ls-remote --tags --refs https://github.com/kbajpai/codeo v\*' "$STUB_DIR/git-calls" \
        || fail "ls-remote call: $(cat "$STUB_DIR/git-calls")"
}

t_release_lookup_prefers_timeout() {
    in_setup lookup-both
    printf 'a\trefs/tags/v1.0.9\nb\trefs/tags/v99.0.0\nc\trefs/tags/v1.0.8\nd\trefs/tags/v2.0.0-rc1\ne\trefs/tags/nightly\n' >"$STUB_DIR/tags"
    in_hide timeout
    in_timeout_stub timeout gtimeout
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    grep -q '^timeout 20 git ls-remote ' "$STUB_DIR/timeout-calls" || fail "timeout-calls: $(cat "$STUB_DIR/timeout-calls" 2>&1)"
    ! grep -q '^gtimeout ' "$STUB_DIR/timeout-calls" || fail "gtimeout was called"
}

t_fixture_serves_a_release() {
    in_setup fixture
    in_release v1.1.1
    local rc=0 base=https://raw.githubusercontent.com/kbajpai/codeo
    STUB_DIR="$STUB_DIR" PATH="$in_dir/bin" curl -fsSL -o "$in_dir/x" "$base/v1.1.1/.devcontainer/codeo" || rc=$?
    [[ $rc == 0 ]] || fail "curl of a present file exited $rc"
    [[ $(head -c2 "$in_dir/x") == '#!' ]] || fail "the fetched codeo does not start with #!"
    rc=0
    STUB_DIR="$STUB_DIR" PATH="$in_dir/bin" curl -fsSL -o "$in_dir/y" "$base/v9.9.9/install.sh" || rc=$?
    [[ $rc == 22 ]] || fail "curl of an absent file exited $rc, not 22"
    echo 'SHA256SUMS 500' >"$STUB_DIR/curl-http"
    local code
    code=$(STUB_DIR="$STUB_DIR" PATH="$in_dir/bin" curl -sSL -o "$in_dir/z" -w '%{http_code}' "$base/v1.1.1/SHA256SUMS")
    [[ $code == 500 ]] || fail "curl-http gave $code, not 500"
    rm -f "$STUB_DIR/curl-http"
    echo 'SHA256SUMS 28' >"$STUB_DIR/curl-exit"
    rc=0
    STUB_DIR="$STUB_DIR" PATH="$in_dir/bin" curl -fsSL -o "$in_dir/z" "$base/v1.1.1/SHA256SUMS" || rc=$?
    [[ $rc == 28 ]] || fail "curl-exit gave $rc, not 28"
    [[ $(wc -l <"$STUB_DIR/curl-calls") -eq 4 ]] || fail "curl-calls does not hold the four calls"
    [[ $(wc -l <"$STUB_DIR/release/v1.1.1/SHA256SUMS") -eq 10 ]] || fail "SHA256SUMS does not list ten files"
    grep -q 'refs/tags/v1.1.1$' "$STUB_DIR/tags" || fail "tag not appended"
    if command -v sha256sum >/dev/null 2>&1; then
        (cd "$STUB_DIR/release/v1.1.1" && sha256sum -c SHA256SUMS >/dev/null) || fail "sha256sum -c failed" # gnu-free: ok
    else
        (cd "$STUB_DIR/release/v1.1.1" && shasum -a 256 -c SHA256SUMS >/dev/null) || fail "shasum -c failed"
    fi
}

# cli_paths: the nine repo paths the CLI half fetches, and cli_dests: where each lands under $in_dir/home.
cli_paths=(.devcontainer/codeo .devcontainer/codeo-container.sh .sbx/codeo-sandbox.sh .devcontainer/codeo-host.sh
    .devcontainer/codeo-track.sh .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo-worktree.sh
    .devcontainer/codeo.1)

# cli_dest <repo-path>: the installed path of a repo path under the scratch home.
cli_dest() {
    case $1 in
        .devcontainer/codeo) echo "$in_dir/home/.local/bin/codeo" ;;
        .devcontainer/codeo.1) echo "$in_dir/home/.local/share/man/man1/codeo.1" ;;
        *) echo "$in_dir/home/codeo/${1##*/}" ;;
    esac
}

# expect_cli_untouched: nothing was written under the scratch home besides what the case pre-created.
expect_cli_untouched() {
    [[ ! -e $in_dir/home/codeo ]] || fail "home/codeo exists"
    [[ ! -e $in_dir/home/.local/share ]] || fail "home/.local/share exists"
}

t_cli_only_installs_without_claude_or_jq() {
    in_setup cli_install; in_mode=''
    in_release v1.1.1
    in_hide claude jq
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    local f d
    for f in "${cli_paths[@]}"; do
        d=$(cli_dest "$f")
        cmp -s "$STUB_DIR/release/v1.1.1/$f" "$d" || fail "$d differs from the release's $f"
        [[ $in_out == *"install: wrote $d"* ]] || fail "no wrote line for $d: $in_out"
        [[ $f == .devcontainer/codeo.1 || -x $d ]] || fail "$d is not executable"
    done
    [[ $in_out == *'install: release v1.1.1'* ]] || fail "stdout: $in_out"
    [[ $in_out == *'install: done - codeo command v1.1.1'* ]] || fail "no summary: $in_out"
    [[ ! -s $STUB_DIR/calls ]] || fail "claude was called"
    [[ -z $in_err ]] || fail "stderr: $in_err"
}

t_cli_sums_mismatch_changes_nothing() {
    local bad old
    for bad in .devcontainer/codeo-pool.sh .devcontainer/codeo-worktree.sh .devcontainer/codeo.1; do
        in_setup cli_mismatch; in_mode=''
        in_release v1.1.1 --bad-hash "$bad"
        seed_launcher codeo kbajpai/codeo
        old=$(cat "$in_dir/home/.local/bin/codeo")
        in_run --cli-only
        [[ $in_rc -eq 1 ]] || fail "$bad: exit $in_rc, want 1"
        [[ $in_err == *"install: $bad does not match SHA256SUMS; nothing changed"* ]] || fail "$bad: stderr: $in_err"
        [[ $(cat "$in_dir/home/.local/bin/codeo") == "$old" ]] || fail "$bad: codeo was changed"
        expect_cli_untouched
    done
}

t_cli_sums_unlisted_file_refused() {
    in_setup cli_unlisted; in_mode=''
    in_release v1.1.1
    in_sed '\|codeo-track.sh|d' "$STUB_DIR/release/v1.1.1/SHA256SUMS"
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: .devcontainer/codeo-track.sh is not listed in SHA256SUMS; nothing changed'* ]] || fail "stderr: $in_err"
    [[ ! -e $in_dir/home/.local ]] || fail "the .local directory was created"
    expect_cli_untouched
}

t_cli_sums_404_notes_and_goes_on() {
    in_setup cli_nosums; in_mode=''
    in_release v1.1.1 --no-sums
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1 (stderr: $in_err)"
    [[ $in_err == *'install: could not fetch SHA256SUMS: HTTP 404 (v1.1.1 requires SHA256SUMS); nothing changed'* ]] || fail "stderr: $in_err"
    [[ ! -e $in_dir/home/.local/bin/codeo ]] || fail "codeo installed without SHA256SUMS"
    expect_cli_untouched
}

t_cli_sums_other_failures_refuse() {
    local mode want
    for mode in "curl-http|SHA256SUMS 500|HTTP 500" "curl-exit|SHA256SUMS 28|timed out" "curl-exit|SHA256SUMS 6|curl exit 6"; do
        in_setup cli_sums_fail; in_mode=''
        in_release v1.1.1
        IFS='|' read -r mode line want <<<"$mode"
        echo "$line" >"$STUB_DIR/$mode"
        in_run --cli-only
        [[ $in_rc -eq 1 ]] || fail "$want: exit $in_rc, want 1"
        [[ $in_err == *"install: could not fetch SHA256SUMS: $want; nothing changed"* ]] || fail "$want: stderr: $in_err"
        [[ ! -e $in_dir/home/.local ]] || fail "$want: ~/.local was created"
        expect_cli_untouched
    done
}

t_cli_no_hash_tool_refused() {
    in_setup cli_nohash; in_mode=''
    in_release v1.1.1
    in_hide sha256sum shasum
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: neither sha256sum nor shasum is installed; nothing changed'* ]] || fail "stderr: $in_err"
    expect_cli_untouched
    in_setup cli_nohash_nosums; in_mode=''
    in_release v1.1.1 --no-sums
    in_hide sha256sum shasum
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "--no-sums without hash tool should fail closed: exit $in_rc (stderr: $in_err)"
    expect_cli_untouched
}

t_cli_missing_required_file_refused() {
    in_setup cli_missing_required; in_mode=''
    in_release v1.1.1 --omit .devcontainer/codeo-host.sh
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: .devcontainer/codeo-host.sh is not in v1.1.1; nothing changed'* ]] || fail "stderr: $in_err"
    [[ $in_err != *'v1.0.12'* && $in_err != *'--plugin-only'* ]] || fail "a release at or above v1.0.12 was told it predates the host command: $in_err"
    [[ ! -e $in_dir/home/.local ]] || fail "the .local directory was created"
    expect_cli_untouched
}

t_cli_old_release_skips_serve_and_pool() {
    in_setup cli_old_release; in_mode=''
    in_release v1.1.1 --omit .devcontainer/codeo-serve.sh
    local f
    for f in .devcontainer/codeo-pool.sh .devcontainer/codeo-worktree.sh .devcontainer/codeo.1; do rm -f "$STUB_DIR/release/v1.1.1/$f"; done
    in_sed '/codeo-serve.sh/d;/codeo-pool.sh/d;/codeo-worktree.sh/d;/codeo.1/d' "$STUB_DIR/release/v1.1.1/SHA256SUMS"
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    for f in codeo-serve.sh codeo-pool.sh codeo-worktree.sh codeo.1; do
        [[ $in_err == *"install: $f is not in v1.1.1; skipped"* ]] || fail "no skip note for $f: $in_err"
    done
    [[ -x $in_dir/home/codeo/codeo-host.sh && -x $in_dir/home/.local/bin/codeo ]] || fail "other files not installed"
    [[ ! -e $in_dir/home/codeo/codeo-pool.sh && ! -e $in_dir/home/codeo/codeo-worktree.sh && ! -e $in_dir/home/.local/share/man ]] || fail "a skipped file was written"
}

t_cli_listed_optional_file_404_refused() {
    # A helper the release's SHA256SUMS lists must be served: skipping it would let `codeo serve` fetch it from main unchecked.
    local f name
    for f in .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo-worktree.sh .devcontainer/codeo.1; do
        name=${f##*/}
        in_setup "cli_listed_404_$name"; in_mode=''
        in_release v1.1.1 --omit "$f"
        in_run --cli-only
        [[ $in_rc -eq 1 ]] || fail "$name: exit $in_rc, want 1 (stderr: $in_err)"
        [[ $in_err == *"install: $f is listed in SHA256SUMS but could not be fetched: HTTP 404; nothing changed"* ]] || fail "$name: stderr: $in_err"
        [[ $in_err != *'; skipped'* ]] || fail "$name: skipped though listed: $in_err"
        [[ ! -e $in_dir/home/.local && ! -e $in_dir/home/codeo ]] || fail "$name: something was written"
    done
    # A release >= v1.0.12 that publishes no SHA256SUMS fails closed.
    in_setup cli_unlisted_404; in_mode=''
    in_release v1.1.1 --no-sums --omit .devcontainer/codeo-serve.sh
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "no sums: exit $in_rc, want 1 (stderr: $in_err)"
    [[ $in_err == *'requires SHA256SUMS); nothing changed'* ]] || fail "no sums: stderr: $in_err"
}

t_cli_version_applies() {
    in_setup cli_version; in_mode=''
    in_release v1.0.13
    in_run --cli-only --version v1.0.13
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    grep -q '/v1.0.13/' "$STUB_DIR/curl-calls" || fail "no fetch from v1.0.13"
    ! grep -q '/main/' "$STUB_DIR/curl-calls" || fail "fetched from main"
    [[ $in_out == *'done - codeo command v1.0.13'* ]] || fail "stdout: $in_out"
}

t_cli_home_is_git_checkout_refused() {
    in_setup cli_git_home; in_mode=''
    in_release v1.1.1
    mkdir -p "$in_dir/home/codeo/.git"
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: ~/codeo is a git checkout; set CODEO_HOME to the directory codeo should keep its files in, or run install.sh --plugin-only to install the plugins alone'* ]] || fail "stderr: $in_err"
    [[ ! -e $in_dir/home/.local ]] || fail "the .local directory was created"
    CODEO_HOME="$in_dir/elsewhere" in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "CODEO_HOME: exit $in_rc (stderr: $in_err)"
    [[ -x $in_dir/elsewhere/codeo-host.sh ]] || fail "helpers not in CODEO_HOME"
}

# cli_all_dests: the ten installed files under the scratch home (nine for a release without codeo.1).
cli_all_dests() {
    local f
    for f in "${cli_paths[@]}"; do cli_dest "$f"; done
    echo "$in_dir/home/.local/share/bash-completion/completions/codeo"
    echo "$in_dir/home/.local/share/zsh/site-functions/_codeo"
}

# mtime <file>: modification time in seconds.
mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1"; }

t_cli_completions_written() {
    in_setup cli_completions; in_mode=''
    in_release v1.1.1
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    local b="$in_dir/home/.local/share/bash-completion/completions/codeo" z="$in_dir/home/.local/share/zsh/site-functions/_codeo"
    [[ $(head -n1 "$b") == '# bash completion for codeo 1.1.1' ]] || fail "bash completion: $(cat "$b")"
    [[ $(head -n1 "$z") == '#compdef codeo' ]] || fail "zsh completion: $(cat "$z")"
    [[ $in_out == *"install: wrote $b"* && $in_out == *"install: wrote $z"* ]] || fail "no wrote lines: $in_out"
}

t_cli_completion_failure_is_a_note() {
    local h
    in_setup cli_completion_fail; in_mode=''
    in_release v1.1.1
    in_sed 's|"completion zsh") echo "#compdef codeo" ;;|"completion zsh") exit 1 ;;|' "$STUB_DIR/release/v1.1.1/.devcontainer/codeo"
    if command -v sha256sum >/dev/null 2>&1; then h=$(sha256sum "$STUB_DIR/release/v1.1.1/.devcontainer/codeo" | cut -d' ' -f1); else h=$(shasum -a 256 "$STUB_DIR/release/v1.1.1/.devcontainer/codeo" | cut -d' ' -f1); fi # gnu-free: ok
    in_sed "s|^[0-9a-f]*  \.devcontainer/codeo\$|$h  .devcontainer/codeo|" "$STUB_DIR/release/v1.1.1/SHA256SUMS"
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_err == *'install: the zsh completion was not written: '* ]] || fail "stderr: $in_err"
    [[ ! -e $in_dir/home/.local/share/zsh ]] || fail "zsh completion written"
    [[ -f $in_dir/home/.local/share/bash-completion/completions/codeo ]] || fail "bash completion missing"
    # a result that does not start with # is a note too
    in_setup cli_completion_junk; in_mode=''
    in_release v1.1.1
    in_sed 's|"completion bash") echo "# bash completion for codeo \(.*\)" ;;|"completion bash") echo "oops" ;;|' "$STUB_DIR/release/v1.1.1/.devcontainer/codeo"
    if command -v sha256sum >/dev/null 2>&1; then h=$(sha256sum "$STUB_DIR/release/v1.1.1/.devcontainer/codeo" | cut -d' ' -f1); else h=$(shasum -a 256 "$STUB_DIR/release/v1.1.1/.devcontainer/codeo" | cut -d' ' -f1); fi # gnu-free: ok
    in_sed "s|^[0-9a-f]*  \.devcontainer/codeo\$|$h  .devcontainer/codeo|" "$STUB_DIR/release/v1.1.1/SHA256SUMS"
    in_run --cli-only
    [[ $in_rc -eq 0 && $in_err == *'install: the bash completion was not written: '* ]] || fail "junk: rc $in_rc stderr: $in_err"
    [[ ! -e $in_dir/home/.local/share/bash-completion ]] || fail "junk bash completion written"
}

t_cli_rerun_is_a_noop() {
    in_setup cli_rerun; in_mode=''
    in_release v1.1.1
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "first run: exit $in_rc (stderr: $in_err)"
    local d before="" after=""
    # age every file so a rewrite shows in the mtime
    while read -r d; do touch -t 202001010000 "$d"; done < <(cli_all_dests)
    while read -r d; do before+="$d $(mtime "$d")"$'\n'; done < <(cli_all_dests)
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "second run: exit $in_rc (stderr: $in_err)"
    [[ $in_out == *'install: nothing changed - codeo command v1.1.1'* ]] || fail "stdout: $in_out"
    [[ $in_out != *'install: wrote'* ]] || fail "a wrote line on a no-op: $in_out"
    while read -r d; do after+="$d $(mtime "$d")"$'\n'; done < <(cli_all_dests)
    [[ $before == "$after" ]] || fail "mtimes moved: $before vs $after"
    [[ $(cli_all_dests | wc -l) -eq 11 ]] || fail "not eleven destinations"
}

t_cli_different_file_is_replaced() {
    in_setup cli_different; in_mode=''
    in_release v1.1.1
    in_run --cli-only
    local d before=""
    while read -r d; do touch -t 202001010000 "$d"; done < <(cli_all_dests)
    seed_launcher codeo kbajpai/codeo
    touch -t 202001010000 "$in_dir/home/.local/bin/codeo"
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    cmp -s "$STUB_DIR/release/v1.1.1/.devcontainer/codeo" "$in_dir/home/.local/bin/codeo" || fail "codeo not replaced"
    [[ $in_out == *"install: wrote $in_dir/home/.local/bin/codeo"* && $in_out == *'install: done - '* ]] || fail "stdout: $in_out"
    while read -r d; do
        [[ $d == "$in_dir/home/.local/bin/codeo" ]] && continue
        [[ $(mtime "$d") == "$(mtime "$in_dir/home/codeo/codeo-host.sh")" ]] || fail "$d was touched"
        [[ $in_out != *"wrote $d"* ]] || fail "wrote line for untouched $d"
    done < <(cli_all_dests)
}

# fail_mv_wrapper <also-restore>: replace the scratch mv with a script that fails when the last argument ends in
# /codeo-pool.sh (and, with 1, when the first argument is a backup under /old/), else runs the real mv.
fail_mv_wrapper() {
    local real
    real=$(command -v mv)
    rm -f "$in_dir/bin/mv"
    cat >"$in_dir/bin/mv" <<WRAP
#!/usr/bin/env bash
last=\${!#}
[[ \$last == */codeo-pool.sh ]] && exit 1
[[ $1 == 1 && \${*:1:\$#-1} == */old/* ]] && exit 1
exec $real "\$@"
WRAP
    chmod 755 "$in_dir/bin/mv"
}

t_cli_failed_move_is_rolled_back() {
    in_setup cli_move_rollback; in_mode=''
    in_release v1.1.1
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "first run: exit $in_rc (stderr: $in_err)"
    in_release v1.1.2
    fail_mv_wrapper 0
    in_run --cli-only --version v1.1.2
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1 (stderr: $in_err)"
    [[ $in_err == *'could not write'* && $in_err == *'nothing changed'* ]] || fail "stderr: $in_err"
    local d name
    while read -r d; do
        name=${d##*/}
        case $d in
            */bin/codeo) name=codeo ;;
            */man1/codeo.1) name=codeo.1 ;;
            */bash-completion/*) name=completion.bash ;;
            */site-functions/*) name=completion.zsh ;;
        esac
        case $name in
            completion.*) continue ;;
            codeo.1) cmp -s "$STUB_DIR/release/v1.1.1/.devcontainer/codeo.1" "$d" || fail "$d changed" ;;
            codeo-sandbox.sh) cmp -s "$STUB_DIR/release/v1.1.1/.sbx/$name" "$d" || fail "$d changed" ;;
            *) cmp -s "$STUB_DIR/release/v1.1.1/.devcontainer/$name" "$d" || fail "$d changed" ;;
        esac
    done < <(cli_all_dests)
    [[ -z $(find "$in_dir/home" -name '.*.??????' -type f) ]] || fail "temp files left: $(find "$in_dir/home" -name '.*.??????' -type f)"
}

t_cli_failed_restore_names_the_files() {
    in_setup cli_restore_fail; in_mode=''
    in_release v1.1.1
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "first run: exit $in_rc (stderr: $in_err)"
    in_release v1.1.2
    fail_mv_wrapper 1
    in_run --cli-only --version v1.1.2
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1 (stderr: $in_err)"
    [[ $in_err == *'install failed part-way'* && $in_err == *codeo-serve.sh* && $in_err == *'run install.sh again'* ]] || fail "stderr: $in_err"
}

# seed_launcher <codename|-> <owner/name|->: an executable $in_dir/home/.local/bin/codeo with a upd_codename line
# unless the codename is -, and a raw.githubusercontent.com line unless the repository is -.
seed_launcher() {
    mkdir -p "$in_dir/home/.local/bin"
    {
        echo '#!/usr/bin/env bash'
        [[ $1 == - ]] || echo "upd_codename=$1"
        [[ $2 == - ]] || echo "raw=https://raw.githubusercontent.com/$2/main"
        echo 'echo launcher'
    } >"$in_dir/home/.local/bin/codeo"
    chmod 755 "$in_dir/home/.local/bin/codeo"
}

# expect_nothing_touched: no network, claude or git call, and no CLI file beside the launcher.
expect_nothing_touched() {
    [[ ! -s $STUB_DIR/curl-calls ]] || fail "curl was called: $(cat "$STUB_DIR/curl-calls")"
    [[ ! -s $STUB_DIR/calls ]] || fail "claude was called: $(cat "$STUB_DIR/calls")"
    [[ ! -s $STUB_DIR/git-calls ]] || fail "git was called: $(cat "$STUB_DIR/git-calls")"
    [[ ! -e $in_dir/home/codeo ]] || fail "helpers written"
    [[ ! -e $in_dir/home/.local/share ]] || fail "share written"
}

t_launcher_foreign_is_refused() {
    in_setup launcher_foreign; in_mode=''
    in_release v1.1.1
    local dest="$in_dir/home/.local/bin/codeo" before arg want
    seed_launcher acme acme/widgets
    before=$(cat "$dest")
    want="install: $dest is not codeo's own command (it carries codename acme and repository acme/widgets); nothing was installed
install: to install the plugins alone run install.sh --plugin-only; to replace that command with codeo's own run install.sh --replace-command"
    for arg in --cli-only '' '--version v1.0.5'; do
        in_run $arg
        [[ $in_rc -eq 1 ]] || fail "[$arg] exit $in_rc, want 1 (stderr: $in_err)"
        [[ $in_err == "$want" ]] || fail "[$arg] stderr: $in_err"
        [[ $(cat "$dest") == "$before" ]] || fail "[$arg] launcher changed"
        expect_nothing_touched
    done
}

t_launcher_fork_with_codeo_codename_is_refused() {
    in_setup launcher_fork; in_mode=''
    in_release v1.1.1
    local dest="$in_dir/home/.local/bin/codeo"
    seed_launcher codeo acme/codeo
    in_run --cli-only
    [[ $in_rc -eq 1 && $in_err == *'codename codeo and repository acme/codeo'* ]] || fail "fork: rc $in_rc stderr: $in_err"
    seed_launcher codeo2 kbajpai/codeo
    in_run --cli-only
    [[ $in_rc -eq 1 && $in_err == *'codename codeo2 and repository kbajpai/codeo'* ]] || fail "codeo2: rc $in_rc stderr: $in_err"
    printf '#!/bin/sh\n# upd_codename=codeo\nraw=https://raw.githubusercontent.com/acme/codeo/main\n' >"$dest"
    in_run --cli-only
    [[ $in_rc -eq 1 && $in_err == *"is not codeo's own command"* ]] || fail "commented: rc $in_rc stderr: $in_err"
    expect_nothing_touched
}

t_launcher_not_a_codeo_command_is_refused() {
    in_setup launcher_plain; in_mode=''
    in_release v1.1.1
    local dest="$in_dir/home/.local/bin/codeo"
    mkdir -p "${dest%/*}"
    printf '#!/bin/sh\necho hi\n' >"$dest"
    chmod 755 "$dest"
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1 (stderr: $in_err)"
    [[ $in_err == "install: $dest is not codeo's own command; nothing was installed"$'\n'* ]] || fail "stderr: $in_err"
    expect_nothing_touched
}

t_launcher_symlink_to_foreign_is_refused() {
    in_setup launcher_symlink; in_mode=''
    in_release v1.1.1
    local dest="$in_dir/home/.local/bin/codeo" target="$in_dir/elsewhere/other" before
    seed_launcher acme acme/widgets
    mkdir -p "$in_dir/elsewhere"
    mv "$dest" "$target"
    ln -s "$target" "$dest"
    before=$(cat "$target")
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1 (stderr: $in_err)"
    [[ -L $dest && $(cat "$target") == "$before" ]] || fail "link or target changed"
    expect_nothing_touched
}

t_launcher_own_is_replaced_without_a_note() {
    in_setup launcher_own; in_mode=''
    in_release v1.1.1
    local dest="$in_dir/home/.local/bin/codeo" seed
    for seed in 'codeo kbajpai/codeo' '- kbajpai/codeo'; do
        # shellcheck disable=SC2086
        seed_launcher $seed
        in_run --cli-only
        [[ $in_rc -eq 0 ]] || fail "[$seed] exit $in_rc (stderr: $in_err)"
        cmp -s "$STUB_DIR/release/v1.1.1/.devcontainer/codeo" "$dest" || fail "[$seed] launcher not replaced"
        [[ $in_out != *"was not codeo's own command"* ]] || fail "[$seed] a note: $in_out"
    done
}

t_replace_command_replaces_a_foreign_launcher() {
    in_setup replace_command; in_mode=''
    in_release v1.1.1
    local dest="$in_dir/home/.local/bin/codeo" arg
    for arg in '--replace-command' '--cli-only --replace-command'; do
        seed_launcher acme acme/widgets
        # shellcheck disable=SC2086
        in_run $arg
        [[ $in_rc -eq 0 ]] || fail "[$arg] exit $in_rc (stderr: $in_err)"
        cmp -s "$STUB_DIR/release/v1.1.1/.devcontainer/codeo" "$dest" || fail "[$arg] launcher not replaced"
        [[ $in_out == *"install: $dest was not codeo's own command; replaced by codeo's own"$'\n'"install: wrote $dest"* ]] \
            || fail "[$arg] note missing or misplaced: $in_out"
    done
}

t_replace_command_is_harmless_without_a_launcher() {
    in_setup replace_no_launcher; in_mode=''
    in_release v1.1.1
    in_run --cli-only --replace-command
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_out != *"was not codeo's own command"* ]] || fail "a note: $in_out"
}

t_replace_command_with_plugin_only_is_a_usage_error() {
    in_setup replace_plugin_only
    in_run --replace-command
    expect_usage_error
    [[ $in_err == *'--replace-command cannot be used with --plugin-only'* ]] || fail "reason: $in_err"
    in_mode=''
    in_run --plugin-only --replace-command
    expect_usage_error
}

t_plugin_only_ignores_a_foreign_launcher() {
    in_setup plugin_only_foreign
    in_release v1.1.1
    local dest="$in_dir/home/.local/bin/codeo" before
    seed_launcher acme acme/widgets
    before=$(cat "$dest")
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_err != *"is not codeo's own command"* ]] || fail "guard fired: $in_err"
    [[ $(cat "$dest") == "$before" ]] || fail "launcher changed"
}

t_help_states_what_sha256sums_covers() {
    in_setup help_sums; in_mode=''
    in_run --help
    local want
    for want in 'the completions are generated by the downloaded codeo' 'missing SHA256SUMS (HTTP 404) is refused' "once the release's SHA256SUMS is fetched"; do
        [[ $in_out == *"$want"* ]] || fail "--help lacks: $want"
    done
}

t_help_documents_replace_command() {
    in_setup help_replace
    in_run --help
    [[ $in_rc -eq 0 && $in_out == *--replace-command* ]] || fail "help lacks --replace-command: $in_out"
}

t_cli_executable_bit_restored() {
    in_setup cli_exec_bit; in_mode=''
    in_release v1.1.1
    in_run --cli-only
    chmod 644 "$in_dir/home/codeo/codeo-host.sh"
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -x $in_dir/home/codeo/codeo-host.sh ]] || fail "exec bit not restored"
    [[ $in_out == *"install: wrote $in_dir/home/codeo/codeo-host.sh"* ]] || fail "no wrote line: $in_out"
}

t_cli_symlink_is_replaced() {
    in_setup cli_symlink; in_mode=''
    in_release v1.1.1
    mkdir -p "$in_dir/home/.local/bin" "$in_dir/elsewhere"
    cp "$STUB_DIR/release/v1.1.1/.devcontainer/codeo" "$in_dir/elsewhere/codeo-real"
    touch -t 202001010000 "$in_dir/elsewhere/codeo-real"
    local want
    want=$(mtime "$in_dir/elsewhere/codeo-real")
    ln -s "$in_dir/elsewhere/codeo-real" "$in_dir/home/.local/bin/codeo"
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ ! -L $in_dir/home/.local/bin/codeo && -f $in_dir/home/.local/bin/codeo ]] || fail "still a symlink"
    cmp -s "$STUB_DIR/release/v1.1.1/.devcontainer/codeo" "$in_dir/elsewhere/codeo-real" || fail "link target changed"
    [[ $(mtime "$in_dir/elsewhere/codeo-real") == "$want" ]] || fail "link target touched"
    [[ $in_out == *"install: $in_dir/home/.local/bin/codeo was a symbolic link to $in_dir/elsewhere/codeo-real; replaced by a regular file"* ]] || fail "stdout: $in_out"
    [[ $(printf '%s\n' "$in_out" | grep -c 'symbolic link') == 1 ]] || fail "more than one link note"
}

# expect_link_to_dir_refused <dest>: --cli-only refuses a destination that is a symbolic link to a directory, like a
# plain directory, and writes nothing: the link stays, its target stays empty, no other destination and no temp file appears.
expect_link_to_dir_refused() {
    local dest=$1
    mkdir -p "$in_dir/elsewhere/dir" "${dest%/*}"
    ln -s "$in_dir/elsewhere/dir" "$dest"
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1 (stdout: $in_out; stderr: $in_err)"
    [[ $in_err == *"install: could not write $dest: it is a directory"* ]] || fail "stderr: $in_err"
    [[ -L $dest && $(readlink "$dest") == "$in_dir/elsewhere/dir" ]] || fail "link changed"
    [[ -z $(ls -A "$in_dir/elsewhere/dir") ]] || fail "target directory not empty: $(ls -A "$in_dir/elsewhere/dir")"
    [[ $in_out != *'replaced by a regular file'* && $in_out != *'install: wrote'* ]] || fail "stdout: $in_out"
    [[ -z $(find "$in_dir/home" -type f) ]] || fail "files written: $(find "$in_dir/home" -type f)"
}

t_cli_helper_link_to_directory_is_refused() {
    in_setup cli_link_dir_helper; in_mode=''
    in_release v1.1.1
    expect_link_to_dir_refused "$in_dir/home/codeo/codeo-host.sh"
}

t_cli_launcher_link_to_directory_is_refused() {
    in_setup cli_link_dir_launcher; in_mode=''
    in_release v1.1.1
    expect_link_to_dir_refused "$in_dir/home/.local/bin/codeo"
}

t_cli_path_hint() {
    in_setup cli_hint; in_mode=''
    in_release v1.1.1
    local lines='install: ~/.local/bin is not on your PATH; add this line to your shell profile:'
    local setup='install: for man codeo and tab completion, set your shell up once: see https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#3-install-the-codeo-command'
    in_run --cli-only
    [[ $in_out == *"$lines"* && $in_out == *'install: export PATH="$HOME/.local/bin:$PATH"'* ]] || fail "no PATH hint: $in_out"
    [[ $in_out == *"$setup"* ]] || fail "no set-up hint: $in_out"
    # a no-op re-run: PATH hint again, no set-up line
    in_run --cli-only
    [[ $in_out == *"$lines"* ]] || fail "no PATH hint on re-run: $in_out"
    [[ $in_out != *"$setup"* ]] || fail "set-up hint on a no-op: $in_out"
    # with ~/.local/bin on PATH
    IN_PATH_EXTRA="$in_dir/home/.local/bin" in_run --cli-only
    [[ $in_out != *'is not on your PATH'* && $in_out != *'export PATH'* ]] || fail "PATH hint with the dir on PATH: $in_out"
    # no profile was written: only the ten files
    local n
    n=$(find "$in_dir/home" -type f | wc -l)
    [[ $n -eq 11 ]] || fail "$n files under home, want 11: $(find "$in_dir/home" -type f)"
}

t_cli_upgrade_prints_no_setup_hint() {
    in_setup cli_upgrade_hint; in_mode=''
    in_release v1.1.1
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "first run: exit $in_rc (stderr: $in_err)"
    in_release v1.1.2
    in_run --cli-only --version v1.1.2
    [[ $in_rc -eq 0 ]] || fail "upgrade: exit $in_rc (stderr: $in_err)"
    [[ $in_out == *"install: wrote $in_dir/home/.local/share/man/man1/codeo.1"* ]] || fail "man page not rewritten: $in_out"
    [[ $in_out == *"install: wrote $in_dir/home/.local/share/bash-completion/completions/codeo"* ]] || fail "completion not rewritten: $in_out"
    [[ $in_out != *'set your shell up once'* ]] || fail "set-up hint on an upgrade: $in_out"
}

t_cli_deleted_man_page_prints_the_hint_again() {
    in_setup cli_deleted_man; in_mode=''
    in_release v1.1.1
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "first run: exit $in_rc (stderr: $in_err)"
    rm -f "$in_dir/home/.local/share/man/man1/codeo.1"
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "second run: exit $in_rc (stderr: $in_err)"
    local rest=${in_out#*'set your shell up once'}
    [[ $rest != "$in_out" && $rest != *'set your shell up once'* ]] || fail "want the hint exactly once: $in_out"
}

t_cli_sums_crlf_and_star_entries() {
    in_setup cli_crlf; in_mode=''
    in_release v1.1.1
    in_sed 's/  / */;s/$/'"$(printf '\r')"'/' "$STUB_DIR/release/v1.1.1/SHA256SUMS"
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -x $in_dir/home/.local/bin/codeo ]] || fail "codeo not installed"
    in_setup cli_crlf_bad; in_mode=''
    in_release v1.1.1 --bad-hash .devcontainer/codeo-pool.sh
    in_sed 's/  / */;s/$/'"$(printf '\r')"'/' "$STUB_DIR/release/v1.1.1/SHA256SUMS"
    in_run --cli-only
    [[ $in_rc -eq 1 && $in_err == *'codeo-pool.sh does not match SHA256SUMS'* ]] || fail "bad hash with CRLF: rc $in_rc, $in_err"
}

t_cli_relative_codeo_home() {
    in_setup cli_rel_home; in_mode=''
    in_release v1.1.1
    in_cwd=$in_dir CODEO_HOME=rel/dir in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -x $in_dir/rel/dir/codeo-host.sh ]] || fail "not installed under \$PWD/rel/dir"
    [[ $in_out == *"install: wrote $in_dir/rel/dir/codeo-host.sh"* ]] || fail "stdout: $in_out"
    in_cwd=$in_dir CODEO_HOME=./rel2/dir/ in_run --cli-only
    [[ $in_out == *"install: wrote $in_dir/rel2/dir/codeo-host.sh"* ]] || fail "unnormalised: $in_out"
    [[ $in_out != *'/./'* ]] || fail "dot segment in: $in_out"
}

t_cli_unwritable_destination_names_the_destination() {
    in_setup cli_unwritable; in_mode=''
    in_release v1.1.1
    mkdir -p "$in_dir/home/.local"
    echo file >"$in_dir/home/.local/share"
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *"install: could not write $in_dir/home/.local/share/man/man1/codeo.1"* ]] || fail "stderr: $in_err"
    [[ -z $(find "$in_dir/home" -name '.*.??????') ]] || fail "temp files left: $(find "$in_dir/home" -name '.*.??????')"
    [[ ! -e $in_dir/home/.local/bin/codeo ]] || fail "a file was installed"
}

# ---- Task 5: the default mode, the prerequisite matrix and --plugin-only ----

closing_all="install: nothing was installed. Install the tools above with your system's package manager, or run install.sh --cli-only to install the codeo command alone."

t_default_installs_cli_and_plugins() {
    in_setup def_all; in_mode=''
    in_release v1.1.1
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    local f d
    for f in "${cli_paths[@]}"; do
        d=$(cli_dest "$f")
        [[ -f $d ]] || fail "$d not installed"
    done
    grep -q 'plugin install superpowers@superpowers-dev' "$STUB_DIR/calls" || fail "no superpowers install: $(cat "$STUB_DIR/calls")"
    grep -q 'plugin marketplace add kbajpai/codeo@v1.1.1' "$STUB_DIR/calls" || fail "no marketplace add: $(cat "$STUB_DIR/calls")"
    grep -q 'plugin install codeo@codeo' "$STUB_DIR/calls" || fail "no codeo install"
    [[ $(grep -c '^install: release ' <<<"$in_out") -eq 1 ]] || fail "release line count: $in_out"
    [[ $(tail -n 2 <<<"$in_out" | head -n 1) == 'install: done - codeo command v1.1.1, codeo v1.1.1, user scope, superpowers 7.0.2' ]] || fail "final line: $in_out"
    [[ ${in_out##*$'\n'} == 'install: restart any Claude Code sessions already open to load the plugins' ]] || fail "no restart line: $in_out"
}

t_default_without_claude_skips_plugins() {
    in_setup def_noclaude; in_mode=''
    in_release v1.1.1
    in_hide claude
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -x $in_dir/home/.local/bin/codeo ]] || fail "codeo not installed"
    local note='install: host Claude plugins skipped: claude is not installed (the containers install their own)'
    [[ $(grep -cxF "$note" <<<"$in_out") -eq 1 ]] || fail "skip note count: $in_out"
    [[ ${in_out##*$'\n'} == 'install: done - codeo command v1.1.1' ]] || fail "final line: $in_out"
    [[ ! -s $STUB_DIR/calls ]] || fail "claude was called"
}

t_default_without_claude_needs_neither_jq_nor_gh() {
    in_setup def_nojq; in_mode=''
    in_release v1.1.1
    in_hide claude jq gh
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -x $in_dir/home/.local/bin/codeo ]] || fail "codeo not installed"
}

t_default_with_claude_missing_a_tool_stops() {
    local hide t want_closing
    for hide in "jq" "gh" "git" "jq gh"; do
        in_setup "def_missing_${hide// /_}"; in_mode=''
        in_release v1.1.1
        # shellcheck disable=SC2086
        in_hide $hide
        in_run
        [[ $in_rc -eq 1 ]] || fail "$hide: exit $in_rc, want 1"
        for t in $hide; do
            [[ $in_err == *"install: $t is not installed"* ]] || fail "$hide: $t not named: $in_err"
        done
        want_closing=$closing_all
        case $hide in *git*) want_closing=$closing ;; esac
        [[ ${in_err##*$'\n'} == "$want_closing" ]] || fail "$hide: closing line: $in_err"
        [[ ! -e $in_dir/home/.local && ! -e $in_dir/home/codeo ]] || fail "$hide: something was installed"
        [[ ! -s $STUB_DIR/calls ]] || fail "$hide: claude was called"
        [[ ! -s $STUB_DIR/curl-calls ]] || fail "$hide: curl was called"
    done
}

t_default_missing_curl_does_not_advise_cli_only() {
    in_setup def_nocurl; in_mode=''
    in_release v1.1.1
    in_hide claude curl
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: curl is not installed'* ]] || fail "curl not named: $in_err"
    [[ ${in_err##*$'\n'} == "$closing" ]] || fail "closing line: $in_err"
    [[ $in_err != *--cli-only* ]] || fail "--cli-only advised: $in_err"
}

t_default_scope_project_without_claude_is_refused() {
    in_setup def_proj_noclaude; in_mode=''
    in_release v1.1.1
    in_hide claude
    in_run --scope project
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: --scope project needs claude (Claude Code), which is not installed'* ]] || fail "message: $in_err"
    [[ ! -e $in_dir/home/.local ]] || fail "~/.local created"
    [[ ! -s $STUB_DIR/curl-calls ]] || fail "curl was called"
}

t_default_scope_user_without_claude_still_installs() {
    in_setup def_user_noclaude; in_mode=''
    in_release v1.1.1
    in_hide claude
    in_run --scope user
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -x $in_dir/home/.local/bin/codeo ]] || fail "codeo not installed"
}

t_git_missing_stops_in_every_mode() {
    local m
    for m in '' --cli-only --plugin-only; do
        in_setup "git_missing_${m#--}"; in_mode=$m
        in_hide git claude
        in_run
        [[ $in_rc -eq 1 && $in_err == *'install: git is not installed'* ]] || fail "mode '$m': rc $in_rc, $in_err"
    done
}

t_cli_only_needs_curl_and_git() {
    local t
    for t in curl git cmp; do
        in_setup "cli_need_$t"; in_mode=''
        in_release v1.1.1
        in_hide "$t"
        in_run --cli-only
        [[ $in_rc -eq 1 ]] || fail "$t: exit $in_rc, want 1"
        [[ $in_err == *"install: $t is not installed"* ]] || fail "$t not named: $in_err"
        [[ ! -e $in_dir/home/.local ]] || fail "$t: ~/.local created"
    done
}

# private_tok: the token the private-repository cases hold.
private_tok=ghp_Private.Tok-1234

# expect_token_absent <what>: the token is in none of the run's streams or call logs.
expect_token_absent() {
    local f
    [[ $in_out != *"$private_tok"* ]] || fail "$1: the token is in stdout"
    [[ $in_err != *"$private_tok"* ]] || fail "$1: the token is in stderr"
    for f in curl-calls git-calls calls gh-calls pkg-calls; do
        [[ ! -f $STUB_DIR/$f ]] || ! grep -qF "$private_tok" "$STUB_DIR/$f" || fail "$1: the token is in $f"
    done
}

# A held token whose git call fails gets the hint at the token on both release lookups; no token, the message is
# the one it always was. The token itself is never printed.
t_private_release_lookup_failure_hints_at_the_token() {
    in_setup private_lookup_fail
    echo 128 >"$STUB_DIR/ls-fail"
    GH_TOKEN=$private_tok
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == "install: cannot read the latest release: check the network and try again (or check GH_TOKEN, GITHUB_TOKEN or gh auth login)" ]] || fail "latest: $in_err"
    in_run --version v1.0.14
    [[ $in_err == "install: cannot read the releases: check the network and try again (or check GH_TOKEN, GITHUB_TOKEN or gh auth login)" ]] || fail "given tag: $in_err"
    [[ $in_err != *"$private_tok"* ]] || fail "the token is in stderr"
}

t_private_cli_install_authenticated() {
    in_setup private_cli; in_mode=''
    in_release v1.1.1
    GH_TOKEN=$private_tok
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -s $STUB_DIR/curl-calls ]] || { fail "curl was not called"; return; }
    ! grep -q 'raw.githubusercontent.com' "$STUB_DIR/curl-calls" || fail "a raw URL was fetched: $(cat "$STUB_DIR/curl-calls")"
    local bad
    bad=$(grep -vc 'https://api.github.com/repos/kbajpai/codeo/contents/.*?ref=v1.1.1' "$STUB_DIR/curl-calls" || true)
    [[ $bad -eq 0 ]] || fail "$bad calls are not API URLs: $(cat "$STUB_DIR/curl-calls")"
    grep -q ' -K - ' "$STUB_DIR/curl-calls" || fail "no -K - in: $(cat "$STUB_DIR/curl-calls")"
    grep -qF "Authorization: Bearer $private_tok" "$STUB_DIR/curl-stdin" || fail "the bearer header did not reach curl's stdin"
    grep -qF 'Accept: application/vnd.github.raw' "$STUB_DIR/curl-stdin" || fail "no raw Accept header"
    local f d
    for f in "${cli_paths[@]}"; do
        d=$(cli_dest "$f")
        cmp -s "$STUB_DIR/release/v1.1.1/$f" "$d" || fail "$d differs from the release's $f"
    done
    [[ $in_out == *'install: done - codeo command v1.1.1'* ]] || fail "no summary: $in_out"
    expect_token_absent "install"
}

t_private_token_never_leaks() {
    in_setup private_leak_500; in_mode=''
    in_release v1.1.1
    echo 'SHA256SUMS 500' >"$STUB_DIR/curl-http"
    GH_TOKEN=$private_tok
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "HTTP 500: exit $in_rc, want 1"
    expect_token_absent "HTTP 500"
    in_setup private_leak_hash; in_mode=''
    in_release v1.1.1 --bad-hash .devcontainer/codeo-pool.sh
    GH_TOKEN=$private_tok
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "tampered hash: exit $in_rc, want 1"
    expect_token_absent "tampered hash"
    in_setup private_leak_gh; in_mode=''
    in_release v1.1.1
    printf '%s\n' "$private_tok" >"$STUB_DIR/gh-token"
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "gh auth token: exit $in_rc (stderr: $in_err)"
    grep -qF "Authorization: Bearer $private_tok" "$STUB_DIR/curl-stdin" || fail "the gh token did not reach curl's stdin"
    expect_token_absent "gh auth token"
}

t_private_sums_404_refuses() {
    in_setup private_sums404; in_mode=''
    in_release v1.1.1 --no-sums
    GH_TOKEN=$private_tok
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'could not fetch SHA256SUMS: HTTP 404'* && $in_err == *'a token without access'* ]] || fail "stderr: $in_err"
    [[ $in_err == *'set CODEO_NO_GH_AUTH=1 to use the public URL'* ]] || fail "the refusal does not name the opt-out: $in_err"
    [[ ! -e $in_dir/home/.local && ! -e $in_dir/home/codeo ]] || fail "something was written"
    expect_cli_untouched
    expect_token_absent "sums 404"
}

t_no_gh_auth_installs_a_release_without_sums() {
    # CODEO_NO_GH_AUTH=1 bypasses all token sources and uses public URLs, and releases >= v1.0.12 still fail closed without SHA256SUMS.
    in_setup optout_nosums; in_mode=''
    in_release v1.1.1 --no-sums
    printf '%s\n' "$private_tok" >"$STUB_DIR/gh-token"
    GH_TOKEN=$private_tok
    GITHUB_TOKEN=$private_tok
    CODEO_NO_GH_AUTH=1
    in_run --cli-only
    unset CODEO_NO_GH_AUTH GITHUB_TOKEN
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1 (stderr: $in_err)"
    [[ $in_err == *'install: could not fetch SHA256SUMS: HTTP 404 (v1.1.1 requires SHA256SUMS); nothing changed'* ]] || fail "stderr: $in_err"
    [[ ! -e $in_dir/home/.local/bin/codeo ]] || fail "codeo installed without SHA256SUMS"
    ! grep -qE ' -K |api.github.com|Authorization' "$STUB_DIR/curl-calls" || fail "an authenticated call: $(cat "$STUB_DIR/curl-calls")"
    [[ ! -e $STUB_DIR/curl-stdin ]] || fail "curl was given a config"
    [[ ! -s $STUB_DIR/gh-calls ]] || fail "gh was called: $(cat "$STUB_DIR/gh-calls")"
    expect_token_absent "opt-out"
}

t_private_401_hints_at_the_token() {
    local code
    for code in 401 403; do
        in_setup private_401; in_mode=''
        in_release v1.1.1
        echo "SHA256SUMS $code" >"$STUB_DIR/curl-http"
        GH_TOKEN=$private_tok
        in_run --cli-only
        [[ $in_rc -eq 1 ]] || fail "$code: exit $in_rc, want 1"
        [[ $in_err == *"HTTP $code"*'GH_TOKEN, GITHUB_TOKEN or gh auth login'* ]] || fail "$code: stderr: $in_err"
    done
    in_setup public_401; in_mode=''
    in_release v1.1.1
    echo 'SHA256SUMS 401' >"$STUB_DIR/curl-http"
    in_run --cli-only
    [[ $in_err == *'install: could not fetch SHA256SUMS: HTTP 401; nothing changed'* ]] || fail "public 401 message changed: $in_err"
}

# raw_calls / api_calls: the curl calls of the run that went to the public raw URL, or to the Contents API.
raw_calls() { grep 'raw.githubusercontent.com' "$STUB_DIR/curl-calls" || true; }

t_private_rejected_token_retries_public() {
    local code f d
    for code in 401 403; do
        in_setup private_reject; in_mode=''
        in_release v1.1.1
        echo "$code" >"$STUB_DIR/api-http-all"
        GH_TOKEN=$private_tok
        in_run --cli-only
        [[ $in_rc -eq 0 ]] || { fail "$code: exit $in_rc (stderr: $in_err)"; continue; }
        [[ -n $(raw_calls) ]] || fail "$code: no raw request"
        [[ $(raw_calls) != *' -K '* ]] || fail "$code: a raw request carried a config: $(raw_calls)"
        [[ $(grep -c 'api.github.com' "$STUB_DIR/curl-calls") -eq $(grep -c 'raw.githubusercontent.com' "$STUB_DIR/curl-calls") ]] \
            || fail "$code: not exactly one retry per file: $(cat "$STUB_DIR/curl-calls")"
        for f in "${cli_paths[@]}"; do
            d=$(cli_dest "$f")
            cmp -s "$STUB_DIR/release/v1.1.1/$f" "$d" || fail "$code: $d differs from the release's $f"
        done
        [[ $(grep -c 'rejected the token' <<<"$in_err") -eq 1 ]] || fail "$code: want one note on stderr: $in_err"
        [[ $in_out != *'not verified'* && $in_err != *'not verified'* ]] || fail "$code: the run says it did not verify"
        expect_token_absent "reject $code"
    done
}

t_private_rejected_token_then_raw_404_fails() {
    local code
    for code in 401 403; do
        in_setup private_reject404; in_mode=''
        in_release v1.1.1
        echo "$code" >"$STUB_DIR/api-http-all"
        echo 404 >"$STUB_DIR/raw-http-all"
        GH_TOKEN=$private_tok
        in_run --cli-only
        [[ $in_rc -eq 1 ]] || fail "$code: exit $in_rc, want 1"
        [[ $in_err == *"HTTP $code"*'GH_TOKEN, GITHUB_TOKEN or gh auth login'* ]] || fail "$code: the token hint was lost: $in_err"
        [[ $in_err != *'HTTP 404'* && $in_err != *'not verified'* ]] || fail "$code: a 404 or an unverified run was reported: $in_err"
        [[ ! -e $in_dir/home/.local && ! -e $in_dir/home/codeo ]] || fail "$code: something was written"
        expect_cli_untouched
        expect_token_absent "reject $code then 404"
    done
}

t_private_rejected_file_then_raw_404_fails() {
    in_setup private_rejectfile; in_mode=''
    in_release v1.1.1
    echo '.devcontainer/codeo-pool.sh 403' >"$STUB_DIR/api-http"
    echo '.devcontainer/codeo-pool.sh 404' >"$STUB_DIR/raw-http"
    GH_TOKEN=$private_tok
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'codeo-pool.sh'*'HTTP 403'*'GH_TOKEN, GITHUB_TOKEN or gh auth login'* ]] || fail "stderr: $in_err"
    [[ $in_err != *'; skipped'* ]] || fail "a listed file was skipped: $in_err"
    expect_cli_untouched
    expect_token_absent "rejected file"
}

# private_old_release <tag>: a release of an older shape: no codeo-serve.sh, codeo-pool.sh or codeo.1, and none listed in its sums.
private_old_release() {
    local f
    in_release "$1"
    for f in .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo-worktree.sh .devcontainer/codeo.1; do rm -f "$STUB_DIR/release/$1/$f"; done
    in_sed '/codeo-serve.sh/d;/codeo-pool.sh/d;/codeo-worktree.sh/d;/codeo.1/d' "$STUB_DIR/release/$1/SHA256SUMS"
}

t_private_stale_token_old_release_skips_optional_files() {
    local f
    in_setup private_stale_old; in_mode=''
    private_old_release v1.1.1
    echo 401 >"$STUB_DIR/api-http-all"
    GH_TOKEN=$private_tok
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    for f in codeo-serve.sh codeo-pool.sh codeo-worktree.sh codeo.1; do
        [[ $in_err == *"install: $f is not in v1.1.1; skipped"* ]] || fail "no skip note for $f: $in_err"
    done
    [[ -x $in_dir/home/codeo/codeo-host.sh && -x $in_dir/home/.local/bin/codeo ]] || fail "other files not installed"
    [[ ! -e $in_dir/home/codeo/codeo-pool.sh ]] || fail "a skipped file was written"
    [[ $in_err != *'not verified'* ]] || fail "the downloads were called unverified: $in_err"
    expect_token_absent "stale token, old release"
}

t_private_stale_token_optional_file_public_5xx_dies() {
    local code
    for code in 500 503; do
        in_setup private_stale_5xx; in_mode=''
        private_old_release v1.1.1
        echo 401 >"$STUB_DIR/api-http-all"
        echo ".devcontainer/codeo-pool.sh $code" >"$STUB_DIR/raw-http"
        GH_TOKEN=$private_tok
        in_run --cli-only
        [[ $in_rc -eq 1 ]] || fail "$code: exit $in_rc, want 1"
        [[ $in_err == *'codeo-pool.sh'*'HTTP 401'*'GH_TOKEN, GITHUB_TOKEN or gh auth login'* ]] || fail "$code: the token hint was lost: $in_err"
        [[ $in_err != *'codeo-pool.sh is not in'* ]] || fail "$code: a 5xx was read as a missing file: $in_err"
        expect_cli_untouched
        expect_token_absent "stale token, public $code"
    done
}

t_private_stale_token_listed_optional_file_404_dies() {
    local f name
    for f in .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo-worktree.sh .devcontainer/codeo.1; do
        name=${f##*/}
        in_setup "private_stale_listed_$name"; in_mode=''
        in_release v1.1.1 --omit "$f"
        echo 401 >"$STUB_DIR/api-http-all"
        GH_TOKEN=$private_tok
        in_run --cli-only
        [[ $in_rc -eq 1 ]] || fail "$name: exit $in_rc, want 1"
        [[ $in_err == *"install: $f is listed in SHA256SUMS but could not be fetched: HTTP 401 (check GH_TOKEN, GITHUB_TOKEN or gh auth login); nothing changed"* ]] || fail "$name: stderr: $in_err"
        [[ $in_err != *'; skipped'* ]] || fail "$name: skipped though listed: $in_err"
        expect_cli_untouched
        expect_token_absent "stale token, listed $name"
    done
}

t_private_stale_token_required_file_404_dies() {
    in_setup private_stale_required; in_mode=''
    in_release v1.1.1 --omit .devcontainer/codeo-host.sh
    echo 401 >"$STUB_DIR/api-http-all"
    GH_TOKEN=$private_tok
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'could not fetch .devcontainer/codeo-host.sh: HTTP 401 (check GH_TOKEN, GITHUB_TOKEN or gh auth login); nothing changed'* ]] || fail "stderr: $in_err"
    expect_cli_untouched
    expect_token_absent "stale token, required file"
}

t_cli_old_release_refused_up_front_with_a_token() {
    local v
    for v in v1.0.11 v1.0.8 v0.9.30; do
        in_setup "old_release_token_$v"; in_mode=''
        in_release "$v" --no-sums
        GH_TOKEN=$private_tok
        in_run --cli-only --version "$v"
        [[ $in_rc -eq 1 ]] || fail "$v: exit $in_rc, want 1"
        [[ $in_err == *"install: $v predates the host command files the installer needs (.devcontainer/codeo-host.sh was first published in v1.0.12); to install that release's plugins run install.sh --plugin-only --version $v; nothing changed"* ]] \
            || fail "$v: stderr: $in_err"
        [[ $in_err != *SHA256SUMS* ]] || fail "$v: the sums 404 was reported instead: $in_err"
        ! grep -qE 'SHA256SUMS|\.devcontainer/' "$STUB_DIR/curl-calls" 2>/dev/null || fail "$v: a file was requested: $(cat "$STUB_DIR/curl-calls")"
        expect_cli_untouched
    done
}

t_private_sums_rejected_then_raw_200_verifies() {
    in_setup private_sums_ok; in_mode=''
    in_release v1.1.1 --bad-hash .devcontainer/codeo-pool.sh
    echo 'SHA256SUMS 401' >"$STUB_DIR/api-http"
    GH_TOKEN=$private_tok
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "a tampered file passed after a public sums fetch: exit $in_rc"
    [[ $in_err == *'codeo-pool.sh does not match SHA256SUMS; nothing changed'* ]] || fail "tampered file: wrong message: $in_err"
    in_setup private_sums_ok2; in_mode=''
    in_release v1.1.1
    echo 'SHA256SUMS 401' >"$STUB_DIR/api-http"
    GH_TOKEN=$private_tok
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $in_err != *'not verified'* ]] || fail "the downloads were called unverified: $in_err"
    expect_token_absent "sums rejected then 200"
}

t_private_sums_rejected_then_raw_404_is_not_unverified() {
    in_setup private_sums_404; in_mode=''
    in_release v1.1.1
    echo 'SHA256SUMS 401' >"$STUB_DIR/api-http"
    echo 'SHA256SUMS 404' >"$STUB_DIR/raw-http"
    GH_TOKEN=$private_tok
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'could not fetch SHA256SUMS: HTTP 401 (check GH_TOKEN, GITHUB_TOKEN or gh auth login); nothing changed'* ]] || fail "stderr: $in_err"
    [[ ! -e $in_dir/home/.local && ! -e $in_dir/home/codeo ]] || fail "something was written"
    expect_cli_untouched
}

t_private_bad_token_falls_back_public() {
    in_setup private_badtok; in_mode=''
    in_release v1.1.1
    GH_TOKEN='bad"tok'
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $(grep -c 'GH_TOKEN' <<<"$in_err") -eq 1 ]] || fail "want one note naming GH_TOKEN: $in_err"
    [[ $in_err != *'bad"tok'* ]] || fail "the note shows the value"
    ! grep -q 'api.github.com' "$STUB_DIR/curl-calls" || fail "an API URL was fetched"
    [[ ! -f $STUB_DIR/curl-stdin ]] || fail "curl got a config on stdin"
}

# env_of <file> <call-pattern>: the environment lines the stub recorded for its last call matching the pattern.
env_of() {
    awk -v pat="$2" '/^--- /{on = ($0 ~ pat); if (on) keep = ""; next} on {keep = keep $0 "\n"} END {printf "%s", keep}' "$STUB_DIR/$1" 2>/dev/null
}

t_private_git_uses_scoped_helper() {
    in_setup private_git; in_mode=''
    in_release v1.1.1
    GH_TOKEN=$private_tok
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    local e
    e=$(env_of git-env 'ls-remote')
    [[ $e == *'GIT_CONFIG_COUNT=2'* ]] || fail "no COUNT 2: $e"
    [[ $e == *$'GIT_CONFIG_VALUE_0=\n'* || $e == *$'GIT_CONFIG_VALUE_0='  ]] || fail "VALUE_0 not empty: $e"
    [[ $e == *'GIT_CONFIG_VALUE_1=!gh auth git-credential'* ]] || fail "no gh helper: $e"
    [[ $e == *"GH_TOKEN=$private_tok"* ]] || fail "GH_TOKEN absent from git's environment"
    expect_token_absent "git helper"
}

t_private_git_without_gh_uses_shell_helper() {
    in_setup private_git_nogh; in_mode=''
    in_release v1.1.1
    in_hide gh
    GITHUB_TOKEN=$private_tok
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    local e
    e=$(env_of git-env 'ls-remote')
    [[ $e == *'GIT_CONFIG_COUNT=2'* ]] || fail "no COUNT 2: $e"
    [[ $e == *'GIT_CONFIG_VALUE_1=!f() { echo username=x-access-token; echo "password=$GH_TOKEN"; }; f'* ]] || fail "no shell helper: $e"
    [[ $e == *"GH_TOKEN=$private_tok"* ]] || fail "GH_TOKEN absent from git's environment"
    expect_token_absent "shell helper"
}

t_private_git_keeps_callers_config() {
    in_setup private_git_caller; in_mode=''
    in_release v1.1.1
    GH_TOKEN=$private_tok GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=user.name GIT_CONFIG_VALUE_0=Someone
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    local e
    e=$(env_of git-env 'ls-remote')
    [[ $e == *'GIT_CONFIG_COUNT=3'* ]] || fail "want COUNT 3: $e"
    [[ $e == *'GIT_CONFIG_KEY_0=user.name'* && $e == *'GIT_CONFIG_VALUE_0=Someone'* ]] || fail "caller's entry lost: $e"
    [[ $e == *'GIT_CONFIG_KEY_1=credential.https://github.com.helper'* && $e == *'GIT_CONFIG_KEY_2=credential.https://github.com.helper'* ]] || fail "ours are not 1 and 2: $e"
    [[ $e == *$'GIT_CONFIG_VALUE_1=\n'* ]] || fail "VALUE_1 not empty: $e"
}

t_private_marketplace_add_sees_the_helper() {
    in_setup private_market; in_mode=''
    in_release v1.1.1
    : >"$STUB_DIR/probe-helper"
    GH_TOKEN=$private_tok GITHUB_TOKEN=$private_tok
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    local e helper_line helper_path
    e=$(env_of claude-env '^--- plugin marketplace add kbajpai/codeo@v1.1.1')
    [[ $e == *'GIT_CONFIG_COUNT=2'* && $e == *'GIT_CONFIG_KEY_0=credential.https://github.com.helper'* && $e == *'GIT_CONFIG_KEY_1=credential.https://github.com.helper'* ]] || fail "claude did not see the helper: $e"
    [[ $e == *"GIT_CONFIG_VALUE_1=!'/"*"/codeo-git-auth."*"/credential-helper'"* ]] || fail "claude did not see the scoped temp helper: $e"
    [[ $e != *'GH_TOKEN='* && $e != *'GITHUB_TOKEN='* ]] || fail "token leaked into claude's process environment: $e"
    grep -qx "password=$private_tok" "$STUB_DIR/probe-helper.out" || fail "helper did not supply the token: $(cat "$STUB_DIR/probe-helper.out" 2>/dev/null || true)"
    rm -f "$STUB_DIR/probe-helper.out"
    helper_line=$(grep '^GIT_CONFIG_VALUE_1=' <<<"$e" | head -n 1)
    helper_path=${helper_line#GIT_CONFIG_VALUE_1=!\'}
    helper_path=${helper_path%\'}
    [[ ! -e "${helper_path%/*}" ]] || fail "temporary helper directory was not removed: ${helper_path%/*}"
    expect_token_absent "marketplace add"
}

t_private_writes_no_gitconfig() {
    in_setup private_nogitconfig; in_mode=''
    in_release v1.1.1
    GH_TOKEN=$private_tok
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -s $STUB_DIR/git-calls && -s $STUB_DIR/claude-env ]] || fail "git and claude were never run, so nothing was checked"
    [[ ! -e $in_dir/home/.gitconfig && ! -e $in_dir/home/.config/git ]] || fail "git config was written"
    # git's non-ls-remote calls reach the real git under the scratch HOME, so a config write would land there; no
    # stub may have been asked to configure anything either (--system would not show in HOME).
    local cfg
    cfg=$(find "$in_dir/home" \( -name '.gitconfig' -o -name 'gitconfig' \) | wc -l)
    [[ $cfg -eq 0 ]] || fail "a git config file exists under the scratch HOME"
    cfg=$(cat "$STUB_DIR/git-calls" "$STUB_DIR/calls" "$STUB_DIR/gh-calls" 2>/dev/null | grep -cE '(^|[[:space:]])config([[:space:]]|$)' || true)
    [[ $cfg -eq 0 ]] || fail "a config call was made: $(cat "$STUB_DIR/git-calls" "$STUB_DIR/calls" 2>/dev/null)"
}

t_public_git_env_untouched() {
    in_setup public_gitenv; in_mode=''
    in_release v1.1.1
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -s $STUB_DIR/git-env && -s $STUB_DIR/claude-env ]] || fail "the stubs recorded nothing"
    ! grep -q 'GIT_CONFIG_\|GH_TOKEN' "$STUB_DIR/git-env" "$STUB_DIR/claude-env" || fail "auth environment leaked into a public run"
    grep -q 'ls-remote --tags --refs https://github.com/kbajpai/codeo v\*' "$STUB_DIR/git-calls" || fail "git argv changed: $(cat "$STUB_DIR/git-calls")"
}

t_public_run_sends_no_auth() {
    in_setup public_noauth; in_mode=''
    in_release v1.1.1
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ ! -f $STUB_DIR/curl-stdin ]] || fail "curl got a config on stdin"
    ! grep -qE 'api.github.com| -K ' "$STUB_DIR/curl-calls" || fail "authenticated argv: $(cat "$STUB_DIR/curl-calls")"
    grep -q '^--connect-timeout 10 --max-time 60 -fsSL -o .* -w %{http_code} https://raw.githubusercontent.com/kbajpai/codeo/v1.1.1/' "$STUB_DIR/curl-calls" || fail "argv changed: $(head -n1 "$STUB_DIR/curl-calls")"
    [[ -z $in_err ]] || fail "stderr: $in_err"
}

t_plugin_only_writes_nothing_else() {
    in_setup plugin_only_quiet
    in_release v1.1.1
    in_hide curl cmp sha256sum shasum
    mkdir -p "$in_dir/home/codeo/.git"
    local before after
    before=$(find "$in_dir/home" | sort)
    in_run --plugin-only
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    after=$(find "$in_dir/home" | sort)
    [[ $before == "$after" ]] || fail "home changed: $after"
    [[ ! -e $in_dir/home/.local ]] || fail "~/.local created"
    [[ ! -s $STUB_DIR/curl-calls ]] || fail "curl was called"
    [[ $in_out == *'install: done - codeo v'*', user scope, superpowers 7.0.2'* && $in_out != *'codeo command'* ]] || fail "stdout: $in_out"
}

t_cli_version_matches_plugin_version() {
    in_setup def_version; in_mode=''
    in_release v1.0.13
    in_run --version v1.0.13
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    grep -q '/v1.0.13/' "$STUB_DIR/curl-calls" || fail "no fetch from v1.0.13"
    ! grep -q '/main/' "$STUB_DIR/curl-calls" || fail "fetched from main"
    grep -q 'plugin marketplace add kbajpai/codeo@v1.0.13' "$STUB_DIR/calls" || fail "marketplace not at v1.0.13"
}

t_plugin_failure_keeps_cli() {
    in_setup def_plugin_fail; in_mode=''
    in_release v1.1.1
    : >"$STUB_DIR/install-fail-codeo"
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1 (stderr: $in_err)"
    [[ -x $in_dir/home/.local/bin/codeo ]] || fail "the CLI was not kept"
    [[ -n $in_err && $in_err == install:* ]] || fail "stderr: $in_err"
    [[ $in_out != *'install: done'* ]] || fail "a done line after a failure: $in_out"
}

t_default_rerun_is_a_noop() {
    in_setup def_rerun; in_mode=''
    in_release v1.1.1
    in_run
    [[ $in_rc -eq 0 ]] || fail "first run: exit $in_rc (stderr: $in_err)"
    in_run
    [[ $in_rc -eq 0 ]] || fail "second run: exit $in_rc (stderr: $in_err)"
    [[ ${in_out##*$'\n'} == 'install: nothing changed - codeo command v1.1.1, codeo v1.1.1, user scope, superpowers 7.0.2' ]] || fail "stdout: $in_out"
    [[ $in_out != *restart* && $in_out != *'install: wrote'* ]] || fail "stdout: $in_out"
}

t_default_with_project_scope() {
    in_setup def_project; in_mode=''
    in_release v1.1.1
    git init -q "$in_dir/work/proj" 2>/dev/null || fail "git init"
    in_cwd="$in_dir/work/proj" in_run --scope project
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ -x $in_dir/home/.local/bin/codeo ]] || fail "codeo not installed"
    grep -q 'plugin install codeo@codeo --scope project' "$STUB_DIR/calls" || fail "not at project scope: $(cat "$STUB_DIR/calls")"
    [[ $in_out == *'codeo command v1.1.1, codeo v1.1.1, project scope, superpowers 7.0.2'* ]] || fail "stdout: $in_out"
}

t_setup_clears_an_exported_codeo_home() {
    # A CODEO_HOME exported in the contributor's shell must not reach a case: it names the real helper directory.
    local saved=${CODEO_HOME-} had=${CODEO_HOME+x}
    export CODEO_HOME="$scratch/real-helper-dir"
    in_setup exported_home; in_mode=--cli-only
    in_release v1.1.1
    local leaked=${CODEO_HOME-}
    in_run
    # Put the contributor's own value back only after the run: restoring it first would send it into the case.
    if [[ -n $had ]]; then export CODEO_HOME=$saved; else unset CODEO_HOME; fi
    [[ -z $leaked ]] || fail "in_setup left CODEO_HOME=$leaked"
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ ! -e $scratch/real-helper-dir ]] || fail "a case wrote to the exported CODEO_HOME"
    [[ -x $in_dir/home/codeo/codeo-host.sh ]] || fail "helpers not under the scratch home: $in_out"
}

t_509_missing_jq_and_hash_tool_does_not_advise_cli_only() {
    in_setup no_jq_no_hash; in_mode=''
    in_hide jq sha256sum shasum
    in_run
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: jq is not installed'* ]] || fail "jq not named: $in_err"
    [[ $in_err != *'--cli-only'* ]] || fail "advised --cli-only without hash tool: $in_err"
    [[ $in_err == *'then run this again'* ]] || fail "missing closing line: $in_err"
}

t_509_dangling_link_and_unreadable_launcher_messages() {
    local dest
    in_setup dangling_launcher; in_mode=''
    dest="$in_dir/home/.local/bin/codeo"
    mkdir -p "${dest%/*}"
    ln -s /nonexistent/target "$dest"
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "dangling exit $in_rc, want 1"
    [[ $in_err == *"is a broken symbolic link"* ]] || fail "dangling message: $in_err"
    [[ $in_err != *"is not codeo's own command"* ]] || fail "dangling called foreign: $in_err"
    [[ ! -s $STUB_DIR/git-calls ]] || fail "release was looked up before dangling refusal"

    in_setup unreadable_own_launcher; in_mode=''
    dest="$in_dir/home/.local/bin/codeo"
    seed_launcher codeo kbajpai/codeo
    chmod 000 "$dest"
    in_run --cli-only
    chmod 644 "$dest"
    [[ $in_rc -eq 1 ]] || fail "unreadable exit $in_rc, want 1"
    [[ $in_err == *"is not readable, so it could not be checked"* ]] || fail "unreadable message: $in_err"
    [[ $in_err != *"--replace-command"* ]] || fail "unreadable suggested --replace-command: $in_err"
    [[ $in_err != *"is not codeo's own command"* ]] || fail "unreadable called foreign: $in_err"
}

t_509_missing_grep_named_and_never_calls_own_launcher_foreign() {
    in_setup missing_grep; in_mode=''
    seed_launcher codeo kbajpai/codeo
    in_hide grep
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: grep is not installed'* ]] || fail "grep not named: $in_err"
    [[ $in_err != *"is not codeo's own command"* ]] || fail "own launcher called foreign without grep: $in_err"
}

t_509_scope_project_without_claude_does_not_say_package_manager() {
    in_setup proj_noclaude_msg; in_mode=''
    in_hide claude
    in_run --scope project
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: --scope project needs claude (Claude Code), which is not installed'* ]] || fail "msg: $in_err"
    [[ $in_err != *'package manager'* ]] || fail "mentioned package manager when only claude missing: $in_err"
    [[ $in_err == *'Install claude (Claude Code)'* ]] || fail "did not advise installing claude: $in_err"
}

t_509_old_version_and_directory_refused_before_release_lookup() {
    in_setup old_ver_before_lookup; in_mode=''
    in_release v1.0.11 --no-sums
    in_run --cli-only --version v1.0.11
    [[ $in_rc -eq 1 ]] || fail "old-ver exit $in_rc, want 1"
    [[ $in_out != *'install: release v1.0.11'* ]] || fail "printed release line before refusal: $in_out"
    [[ ! -s $STUB_DIR/git-calls ]] || fail "git ls-remote ran before old-version refusal"

    in_setup dir_before_lookup; in_mode=''
    in_release v1.1.1
    mkdir -p "$in_dir/home/.local/bin/codeo"
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "dir exit $in_rc, want 1"
    [[ $in_err == *"could not write $in_dir/home/.local/bin/codeo: it is a directory"* ]] || fail "dir msg: $in_err"
    [[ $in_out != *'install: release'* ]] || fail "printed release before dir refusal: $in_out"
    [[ ! -s $STUB_DIR/git-calls ]] || fail "git ls-remote ran before dir refusal"
}

t_509_rollback_removes_created_dirs_and_partway_uses_user_paths_and_singular() {
    in_setup rollback_dirs; in_mode=''
    in_release v1.1.1
    fail_mv_wrapper 0
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "rollback exit $in_rc, want 1"
    [[ $in_err == *'nothing changed'* ]] || fail "rollback err: $in_err"
    [[ ! -e $in_dir/home/.local ]] || fail "rollback left created ~/.local directory behind"

    # Singular grammar & user paths in part-way failure when 1 file fails restore.
    in_setup partway_singular; in_mode=''
    in_release v1.1.1
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "seed exit $in_rc"
    in_release v1.1.2
    fail_mv_wrapper 1
    in_run --cli-only --version v1.1.2
    [[ $in_rc -eq 1 ]] || fail "partway exit $in_rc, want 1"
    [[ $in_err == *"$in_dir/home/codeo/"* ]] || fail "partway did not use user paths: $in_err"
    [[ $in_err == *' is new, '* || $in_err == *' are new, '* ]] || fail "partway grammar: $in_err"

    # Failed readlink stops before any move and never creates a link to '?'.
    local real_readlink
    real_readlink=$(command -v readlink)
    in_setup bad_readlink; in_mode=''
    in_release v1.1.1
    mkdir -p "$in_dir/home/.local/share/man/man1"
    ln -s /tmp/some-man "$in_dir/home/.local/share/man/man1/codeo.1"
    rm -f "$in_dir/bin/readlink"
    cat >"$in_dir/bin/readlink" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
    chmod 755 "$in_dir/bin/readlink"
    in_run --cli-only
    [[ $in_rc -eq 1 ]] || fail "readlink-fail exit $in_rc, want 1"
    [[ $in_err == *'could not read symbolic link'* && $in_err == *'nothing changed'* ]] || fail "readlink-fail err: $in_err"
    [[ $("$real_readlink" "$in_dir/home/.local/share/man/man1/codeo.1") == "/tmp/some-man" ]] || fail "link altered"
}

t_509_dangling_man_page_prints_setup_hint() {
    in_setup dangling_man_hint; in_mode=''
    in_release v1.1.1
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "first exit $in_rc"
    rm -f "$in_dir/home/.local/share/man/man1/codeo.1"
    ln -s /nonexistent/man "$in_dir/home/.local/share/man/man1/codeo.1"
    in_run --cli-only
    [[ $in_rc -eq 0 ]] || fail "second exit $in_rc (stderr: $in_err)"
    [[ $in_out == *'for man codeo and tab completion, set your shell up once'* ]] || fail "missing setup hint for dangling man link: $in_out"
}

# in_agy: after in_setup, puts the fake agy on the scratch PATH. Calls are logged to $STUB_DIR/agy-calls and the
# token variables it sees to $STUB_DIR/agy-env; installing from a URL (superpowers) only makes the folder.
in_agy() {
    cp "$repo/tests/fixtures/agy/stub-agy-plugin.sh" "$STUB_DIR/agy-plugin.sh"
    : >"$STUB_DIR/agy-calls"
    cat >"$in_dir/bin/agy" <<'STUB'
#!/usr/bin/env bash
export STUB_AGY_LOG="$STUB_DIR/agy-calls"
env | grep -E '^(GH_TOKEN=|GITHUB_TOKEN=)' >>"$STUB_DIR/agy-env" || true
if [[ "${1:-} ${2:-}" == "plugin install" && ${3:-} == https://* ]]; then
    echo "$*" >>"$STUB_AGY_LOG"
    mkdir -p "$CODEO_AGY_PLUGINS_DIR/${3##*/}"
    exit 0
fi
exec bash "$STUB_DIR/agy-plugin.sh" "$@"
STUB
    chmod +x "$in_dir/bin/agy"
    printf 'a\trefs/tags/v1.0.14\n' >"$STUB_DIR/tags"
}

# seed_agy_codeo <version>: agy already has codeo at that version.
seed_agy_codeo() {
    mkdir -p "$in_dir/agy-plugins/codeo"
    printf '{"name":"codeo","version":"%s"}\n' "$1" >"$in_dir/agy-plugins/codeo/plugin.json"
}

# seed_claude_codeo_record: Claude Code's record that codeo is installed, which the engine selection reads.
seed_claude_codeo_record() {
    echo '{"version":2,"plugins":{"codeo@codeo":[]}}' >"$CLAUDE_CONFIG_DIR/plugins/installed_plugins.json"
}

agy_version() { jq -r .version "$in_dir/agy-plugins/codeo/plugin.json" 2>/dev/null || echo none; }

expect_no_claude() { [[ ! -s $STUB_DIR/calls ]] || fail "claude was called: $(cat "$STUB_DIR/calls")"; }
expect_no_agy() { [[ ! -s $STUB_DIR/agy-calls ]] || fail "agy was called: $(cat "$STUB_DIR/agy-calls")"; }

t_engine_agy_installs_without_claude() {
    in_setup agy_alone
    in_agy
    in_hide claude
    mkdir -p "$in_dir/tmp"
    in_run --engine agy
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $(agy_version) == 1.0.14 ]] || fail "agy codeo: $(agy_version)"
    grep -q '^clone -q --depth 1 --branch v7\.1\.0 https://github\.com/obra/superpowers ' "$STUB_DIR/git-calls" || fail "no pinned superpowers clone: $(cat "$STUB_DIR/git-calls")"
    [[ -d $in_dir/agy-plugins/superpowers ]] || fail "no superpowers installed in agy: $(cat "$STUB_DIR/agy-calls")"
    ! grep -q 'plugin uninstall' "$STUB_DIR/agy-calls" || fail "uninstalled"
    grep -q '^clone -q --depth 1 --branch v1.0.14 https://github.com/kbajpai/codeo ' "$STUB_DIR/git-calls" || fail "clone: $(cat "$STUB_DIR/git-calls")"
    local dest
    dest=$(sed -n 's|^clone .* https://github.com/kbajpai/codeo ||p' "$STUB_DIR/git-calls")
    [[ -n $dest && ! -e ${dest%/*} ]] || fail "the temporary clone was left: $dest"
    [[ $in_out == *'install: done - codeo v1.0.14 in agy'* ]] || fail "summary: $in_out"
    [[ ${in_out##*$'\n'} == 'install: restart any agy sessions already open to load the plugins' ]] || fail "restart hint: $in_out"
    : >"$STUB_DIR/agy-calls"
    : >"$STUB_DIR/git-calls"
    in_run --engine agy
    [[ $in_rc -eq 0 ]] || fail "rerun: exit $in_rc (stderr: $in_err)"
    expect_no_agy
    ! grep -q '^clone' "$STUB_DIR/git-calls" || fail "rerun cloned"
    [[ $in_out == *'install: nothing changed - codeo v1.0.14 in agy'* && $in_out != *restart* ]] || fail "rerun: $in_out"
}

t_engine_claude_never_calls_agy() {
    in_setup engine_claude
    in_agy
    seed_agy_codeo 1.0.13
    in_run --engine claude
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_no_agy
    [[ $(agy_version) == 1.0.13 ]] || fail "agy codeo changed"
    grep -q 'plugin install codeo@codeo' "$STUB_DIR/calls" || fail "no claude install"
}

t_engine_both_installs_both() {
    in_setup engine_both
    in_agy
    in_run --engine both
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    grep -q 'plugin install codeo@codeo' "$STUB_DIR/calls" || fail "no claude install"
    [[ $(agy_version) == 1.0.14 ]] || fail "agy codeo: $(agy_version)"
    [[ $in_out == *'install: done - codeo v1.0.14, user scope, superpowers 7.0.2, codeo v1.0.14 in agy'* ]] || fail "summary: $in_out"
    [[ ${in_out##*$'\n'} == 'install: restart any Claude Code and agy sessions already open to load the plugins' ]] || fail "restart hint: $in_out"
    in_setup engine_both_project
    in_agy
    project_repo
    in_run --engine both --scope project
    [[ $in_rc -eq 0 ]] || fail "project: exit $in_rc (stderr: $in_err)"
    grep -q 'plugin install codeo@codeo --scope project' "$STUB_DIR/calls" || fail "project: no project install"
    [[ $(agy_version) == 1.0.14 ]] || fail "project: agy codeo: $(agy_version)"
}

t_default_with_both_clis_and_no_codeo_installs_claude_only() {
    in_setup def_both_fresh
    in_agy
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    grep -q 'plugin install codeo@codeo' "$STUB_DIR/calls" || fail "no claude install"
    expect_no_agy
}

t_default_updates_the_agy_install_it_finds() {
    in_setup def_agy_found
    in_agy
    seed_agy_codeo 1.0.13
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $(agy_version) == 1.0.14 ]] || fail "agy codeo: $(agy_version)"
    [[ $in_out == *'install: codeo v1.0.13 -> v1.0.14 (agy)'* ]] || fail "stdout: $in_out"
    expect_no_claude
    in_setup def_both_found
    in_agy
    seed_agy_codeo 1.0.13
    seed_claude_codeo_record
    in_run
    [[ $in_rc -eq 0 ]] || fail "both: exit $in_rc (stderr: $in_err)"
    [[ $(agy_version) == 1.0.14 ]] || fail "both: agy codeo: $(agy_version)"
    grep -q 'plugin install codeo@codeo' "$STUB_DIR/calls" || fail "both: no claude install"
}

t_default_agy_only_machine_installs_agy() {
    in_setup def_agy_only; in_mode=''
    in_agy
    in_release v1.1.1
    in_hide claude
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ $(agy_version) == 1.1.1 ]] || fail "agy codeo: $(agy_version)"
    [[ $in_out != *'skipped'* ]] || fail "skip note: $in_out"
    [[ -x $in_dir/home/.local/bin/codeo ]] || fail "codeo not installed"
}

t_host_mode_selects_the_engine() {
    in_setup env_engine
    in_agy
    CODEO_HOST_MODE=agy
    in_run
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    expect_no_claude
    [[ $(agy_version) == 1.0.14 ]] || fail "agy codeo: $(agy_version)"
    : >"$STUB_DIR/agy-calls"
    in_run --engine claude
    [[ $in_rc -eq 0 ]] || fail "--engine over the variable: exit $in_rc (stderr: $in_err)"
    expect_no_agy
    CODEO_HOST_MODE=both
    : >"$STUB_DIR/calls"
    : >"$STUB_DIR/git-calls"
    in_run
    expect_usage_error
    unset CODEO_HOST_MODE
}

t_engine_named_without_its_cli_is_an_error() {
    local e hide want
    for e in claude agy both; do
        in_setup "named_missing_$e"; in_mode=''
        in_release v1.1.1
        case $e in
            claude) in_agy; in_hide claude; want='claude (Claude Code)' ;;
            *) want='agy (Antigravity CLI)' ;;
        esac
        in_run --engine "$e"
        [[ $in_rc -eq 1 ]] || fail "$e: exit $in_rc, want 1"
        [[ $in_err == *"install: $want is not installed"* ]] || fail "$e: stderr: $in_err"
        [[ ! -e $in_dir/home/.local ]] || fail "$e: something was installed"
    done
}

t_engine_agy_scope_project_is_usage_error() {
    in_setup agy_project
    in_agy
    in_run --engine agy --scope project
    expect_usage_error
    # claude may well be installed (only agy has codeo): the message says how to pick it, not that it is missing.
    [[ $in_err == *'install: --scope project is for claude, and this run installs into agy only (agy has no project scope): pass --engine claude'* ]] \
        || fail "message: $in_err"
    in_hide claude
    in_run --scope project
    expect_usage_error
    expect_no_agy
}

t_engine_bad_value_is_usage_error() {
    in_setup engine_bad
    in_run --engine gemini
    expect_usage_error
    in_run --engine
    expect_usage_error
    in_mode=''
    in_run --cli-only --engine agy
    expect_usage_error
}

t_agy_clone_failure_keeps_the_installed_codeo() {
    in_setup agy_clone_fail
    in_agy
    seed_agy_codeo 1.0.13
    : >"$STUB_DIR/clone-fail"
    in_run --engine agy
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: codeo stays at v1.0.13 in agy: '* ]] || fail "stderr: $in_err"
    [[ $(agy_version) == 1.0.13 ]] || fail "agy codeo: $(agy_version)"
    ! grep -qE 'plugin (un)?install .*/codeo$' "$STUB_DIR/agy-calls" || fail "agy calls: $(cat "$STUB_DIR/agy-calls")"
}

t_agy_branch_named_like_the_tag_is_refused() {
    in_setup agy_branch
    in_agy
    seed_agy_codeo 1.0.13
    : >"$STUB_DIR/clone-branch"
    in_run --engine agy
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'is not at the tag v1.0.14'* ]] || fail "stderr: $in_err"
    [[ $(agy_version) == 1.0.13 ]] || fail "agy codeo: $(agy_version)"
}

t_agy_install_failure_keeps_the_installed_codeo() {
    in_setup agy_install_fail
    in_agy
    seed_agy_codeo 1.0.13
    mkdir -p "$in_dir/agy-plugins/superpowers"
    in_sed 's/^exec bash/STUB_AGY_FAIL=install exec bash/' "$in_dir/bin/agy"
    in_run --engine agy
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ $in_err == *'install: codeo stays at v1.0.13 in agy: stub agy: install failed'* ]] || fail "stderr: $in_err"
    [[ $(agy_version) == 1.0.13 ]] || fail "agy codeo: $(agy_version)"
}

t_agy_private_token_stays_out_of_agy() {
    in_setup agy_token
    in_agy
    GH_TOKEN=tok_secret123 in_run --engine agy
    [[ $in_rc -eq 0 ]] || fail "exit $in_rc (stderr: $in_err)"
    [[ ! -s $STUB_DIR/agy-env ]] || fail "agy saw a token variable"
    grep -q 'credential-helper' <(grep -A6 '^--- clone' "$STUB_DIR/git-env") || fail "clone ran without the credential helper"
    [[ $in_out != *tok_secret123* && $in_err != *tok_secret123* ]] || fail "token printed"
}

t_both_engines_claude_failure_still_installs_agy() {
    # Explicit --engine both: Claude fails on plugin list; agy still installs and exit is 1.
    in_setup both_claude_list_fail
    in_agy
    : >"$STUB_DIR/list-fail"
    in_run --engine both
    [[ $in_rc -eq 1 ]] || fail "list-fail: exit $in_rc, want 1"
    [[ $(agy_version) == 1.0.14 ]] || fail "list-fail: agy codeo not installed: $(agy_version)"
    [[ $in_out == *'install: codeo v1.0.14 installed (agy)'* ]] || fail "list-fail: missing agy line: $in_out"
    [[ $in_out == *'install: partial - agy: codeo v1.0.14; Claude Code failed'* ]] || fail "list-fail: summary: $in_out"
    [[ $in_out == *'install: restart any agy sessions already open to load the plugins'* ]] || fail "list-fail: missing agy restart hint: $in_out"
    [[ $in_out != *'Claude Code sessions'* ]] || fail "list-fail: unexpected Claude restart hint: $in_out"
    [[ $in_err == *'install: cannot read the installed plugins'* ]] || fail "list-fail: missing Claude error: $in_err"

    # Auto-detected both (both already have older codeo): Claude fails on codeo install; agy still updates and exit is 1.
    in_setup both_claude_install_fail
    in_agy
    seed_agy_codeo 1.0.13
    seed_claude_codeo_record
    : >"$STUB_DIR/install-fail-codeo"
    in_run
    [[ $in_rc -eq 1 ]] || fail "install-fail: exit $in_rc, want 1"
    [[ $(agy_version) == 1.0.14 ]] || fail "install-fail: agy codeo not updated: $(agy_version)"
    [[ $in_out == *'install: codeo v1.0.13 -> v1.0.14 (agy)'* ]] || fail "install-fail: missing agy upgrade line: $in_out"
    [[ $in_out == *'install: partial - agy: codeo v1.0.14; Claude Code failed'* ]] || fail "install-fail: summary: $in_out"
    [[ $in_err == *'install: codeo is not installed: stub claude: install failed'* ]] || fail "install-fail: missing Claude error: $in_err"
}

t_both_engines_agy_failure_reports_claude_updated() {
    # Explicit --engine both: Claude succeeds, agy fails on install; output names Claude updated and agy failed, exit is 1.
    in_setup both_agy_install_fail
    in_agy
    seed_agy_codeo 1.0.13
    mkdir -p "$in_dir/agy-plugins/superpowers"
    in_sed 's/^exec bash/STUB_AGY_FAIL=install exec bash/' "$in_dir/bin/agy"
    in_run --engine both
    [[ $in_rc -eq 1 ]] || fail "agy-install-fail: exit $in_rc, want 1"
    grep -q 'plugin install codeo@codeo' "$STUB_DIR/calls" || fail "agy-install-fail: Claude did not install"
    [[ $(agy_version) == 1.0.13 ]] || fail "agy-install-fail: agy version changed: $(agy_version)"
    [[ $in_out == *'install: codeo v1.0.14 installed (user scope)'* ]] || fail "agy-install-fail: missing Claude line: $in_out"
    [[ $in_out == *'install: partial - Claude Code: codeo v1.0.14 (user scope, superpowers 7.0.2); agy failed'* ]] || fail "agy-install-fail: summary: $in_out"
    [[ $in_out == *'install: restart any Claude Code sessions already open to load the plugins'* ]] || fail "agy-install-fail: missing Claude restart hint: $in_out"
    [[ $in_out != *'agy sessions'* ]] || fail "agy-install-fail: unexpected agy restart hint: $in_out"
    [[ $in_err == *'install: codeo stays at v1.0.13 in agy: stub agy: install failed'* ]] || fail "agy-install-fail: missing agy error: $in_err"

    # Auto-detected both: Claude succeeds, agy fails on clone; exit is 1.
    in_setup both_agy_clone_fail
    in_agy
    seed_agy_codeo 1.0.13
    seed_claude_codeo_record
    mkdir -p "$in_dir/agy-plugins/superpowers"
    : >"$STUB_DIR/clone-fail"
    in_run
    [[ $in_rc -eq 1 ]] || fail "agy-clone-fail: exit $in_rc, want 1"
    [[ $(agy_version) == 1.0.13 ]] || fail "agy-clone-fail: agy version changed: $(agy_version)"
    [[ $in_out == *'install: partial - Claude Code: codeo v1.0.14 (user scope, superpowers 7.0.2); agy failed'* ]] || fail "agy-clone-fail: summary: $in_out"
    [[ $in_err == *'install: codeo stays at v1.0.13 in agy:'* ]] || fail "agy-clone-fail: missing agy error: $in_err"
}

t_both_engines_both_fail_attempts_agy_and_exits_nonzero() {
    in_setup both_fail
    in_agy
    seed_agy_codeo 1.0.13
    mkdir -p "$in_dir/agy-plugins/superpowers"
    : >"$STUB_DIR/list-fail"
    : >"$STUB_DIR/clone-fail"
    in_run --engine both
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    grep -q '^clone ' "$STUB_DIR/git-calls" || fail "agy clone was not attempted after Claude failed"
    [[ $in_out == *'install: failed - Claude Code failed; agy failed'* ]] || fail "summary: $in_out"
    [[ $in_err == *'install: cannot read the installed plugins'* ]] || fail "missing Claude error: $in_err"
    [[ $in_err == *'install: codeo stays at v1.0.13 in agy:'* ]] || fail "missing agy error: $in_err"
}

t_both_engines_default_mode_claude_failure_keeps_cli_and_installs_agy() {
    in_setup both_default_cli_and_agy
    in_mode=''
    in_agy
    in_release v1.1.1
    : >"$STUB_DIR/list-fail"
    in_run --engine both
    [[ $in_rc -eq 1 ]] || fail "exit $in_rc, want 1"
    [[ -x $in_dir/home/.local/bin/codeo ]] || fail "codeo CLI not installed"
    [[ $(agy_version) == 1.1.1 ]] || fail "agy codeo not installed: $(agy_version)"
    [[ $in_out == *'install: partial - codeo command v1.1.1, agy: codeo v1.1.1; Claude Code failed'* ]] || fail "summary: $in_out"
}

cases=(
    t_launcher_foreign_is_refused
    t_launcher_fork_with_codeo_codename_is_refused
    t_launcher_not_a_codeo_command_is_refused
    t_launcher_symlink_to_foreign_is_refused
    t_launcher_own_is_replaced_without_a_note
    t_replace_command_replaces_a_foreign_launcher
    t_replace_command_is_harmless_without_a_launcher
    t_replace_command_with_plugin_only_is_a_usage_error
    t_plugin_only_ignores_a_foreign_launcher
    t_509_missing_jq_and_hash_tool_does_not_advise_cli_only
    t_509_dangling_link_and_unreadable_launcher_messages
    t_509_missing_grep_named_and_never_calls_own_launcher_foreign
    t_509_scope_project_without_claude_does_not_say_package_manager
    t_509_old_version_and_directory_refused_before_release_lookup
    t_509_rollback_removes_created_dirs_and_partway_uses_user_paths_and_singular
    t_509_dangling_man_page_prints_setup_hint
    t_help_documents_replace_command
    t_help_states_what_sha256sums_covers
    t_setup_clears_an_exported_codeo_home
    t_fixture_serves_a_release
    t_cli_only_conflicts
    t_cli_only_rejects_scope
    t_cli_only_installs_without_claude_or_jq
    t_cli_sums_mismatch_changes_nothing
    t_cli_sums_unlisted_file_refused
    t_cli_sums_404_notes_and_goes_on
    t_cli_sums_other_failures_refuse
    t_cli_no_hash_tool_refused
    t_cli_missing_required_file_refused
    t_cli_old_release_skips_serve_and_pool
    t_cli_listed_optional_file_404_refused
    t_cli_version_applies
    t_cli_home_is_git_checkout_refused
    t_cli_completions_written
    t_cli_completion_failure_is_a_note
    t_cli_rerun_is_a_noop
    t_cli_different_file_is_replaced
    t_cli_executable_bit_restored
    t_cli_symlink_is_replaced
    t_cli_helper_link_to_directory_is_refused
    t_cli_launcher_link_to_directory_is_refused
    t_cli_failed_move_is_rolled_back
    t_cli_failed_restore_names_the_files
    t_cli_path_hint
    t_cli_upgrade_prints_no_setup_hint
    t_cli_deleted_man_page_prints_the_hint_again
    t_cli_sums_crlf_and_star_entries
    t_cli_relative_codeo_home
    t_cli_unwritable_destination_names_the_destination
    t_default_installs_cli_and_plugins
    t_default_without_claude_skips_plugins
    t_default_without_claude_needs_neither_jq_nor_gh
    t_default_with_claude_missing_a_tool_stops
    t_default_missing_curl_does_not_advise_cli_only
    t_default_scope_project_without_claude_is_refused
    t_default_scope_user_without_claude_still_installs
    t_git_missing_stops_in_every_mode
    t_cli_only_needs_curl_and_git
    t_private_cli_install_authenticated
    t_private_token_never_leaks
    t_private_sums_404_refuses
    t_no_gh_auth_installs_a_release_without_sums
    t_private_401_hints_at_the_token
    t_private_rejected_token_retries_public
    t_private_rejected_token_then_raw_404_fails
    t_private_rejected_file_then_raw_404_fails
    t_private_stale_token_old_release_skips_optional_files
    t_private_stale_token_optional_file_public_5xx_dies
    t_private_stale_token_listed_optional_file_404_dies
    t_private_stale_token_required_file_404_dies
    t_cli_old_release_refused_up_front_with_a_token
    t_private_sums_rejected_then_raw_200_verifies
    t_private_sums_rejected_then_raw_404_is_not_unverified
    t_private_bad_token_falls_back_public
    t_private_git_uses_scoped_helper
    t_private_git_without_gh_uses_shell_helper
    t_private_git_keeps_callers_config
    t_private_marketplace_add_sees_the_helper
    t_private_writes_no_gitconfig
    t_public_git_env_untouched
    t_public_run_sends_no_auth
    t_plugin_only_writes_nothing_else
    t_cli_version_matches_plugin_version
    t_plugin_failure_keeps_cli
    t_default_rerun_is_a_noop
    t_default_with_project_scope
    t_help_lists_modes_and_codeo_home
    t_two_superpowers_entries_first_disabled_enables_the_first
    t_list_with_a_notice_before_the_json
    t_list_with_a_notice_after_the_json
    t_list_compact_json_with_a_notice
    t_list_notice_does_not_hide_dropped_installs
    t_list_with_no_json_dies_cleanly
    t_replace_second_scope_failure_names_both
    t_replace_first_failure_keeps_no_longer_installed
    t_replace_project_failure_names_the_wiped_user_copy
    t_replace_failure_names_the_dropped_installs
    t_project_replace_failure_names_the_current_project_too
    t_project_replace_failure_after_the_project_names_only_the_others
    t_failure_before_the_remove_names_nothing
    t_given_tag_other_git_failure_is_cannot_read
    t_latest_is_highest_release
    t_release_lookup_uses_gtimeout_when_timeout_is_absent
    t_release_lookup_runs_without_a_timeout_binary
    t_release_lookup_prefers_timeout
    t_given_tag_checked
    t_plugin_only_old_release_not_refused_up_front
    t_bare_version_gets_v
    t_missing_tag_stops
    t_offline_stops
    t_private_release_lookup_failure_hints_at_the_token
    t_no_tags_stops
    t_no_args_ok_up_to_prereqs
    t_help_prints_usage
    t_unknown_option_usage
    t_version_without_value_usage
    t_bad_version_usage
    t_bad_scope_usage
    t_old_bash
    t_missing_each
    t_all_missing_named_together
    t_usage_error_wins_over_a_missing_prerequisite
    t_help_works_without_the_prerequisites
    t_prerequisites_still_checked_after_good_arguments
    t_no_system_package_installed
    t_script_is_executable_with_bash_shebang
    t_fresh_user_install
    t_rerun_changes_nothing
    t_default_scope_is_user
    t_given_tag_installed
    t_latest_installed_without_version
    t_superpowers_from_other_marketplace_left_alone
    t_missing_known_marketplaces_file_is_fresh
    t_plugin_list_failure_stops
    t_runs_from_a_pipe
    t_restart_hint_only_when_changed
    t_replace_older
    t_replace_checks_tag_first
    t_replace_fork_marketplace
    t_replace_failure_reported
    t_user_replace_leaves_the_project_file
    t_user_replace_names_another_project_only
    t_user_replace_names_every_dropped_project
    t_user_replace_names_the_current_project_too
    t_project_replace_names_the_other_projects
    t_dropped_local_entry_is_named_with_its_command
    t_restore_line_is_not_a_replace
    t_dropped_project_that_no_longer_exists_is_named
    t_no_replace_no_dropped_lines
    t_project_replace_says_the_disabled_user_copy_is_enabled
    t_user_replace_says_the_disabled_copy_is_enabled
    t_user_replace_of_an_enabled_copy_says_nothing_more
    t_nonnumeric_test_bash_version_is_ignored
    t_head_uses_no_bash4_syntax
    t_project_replace_moves_the_user_copy
    t_project_replace_without_user_copy
    t_project_replace_from_subdirectory
    t_installed_check_goes_by_the_pin
    t_user_install_declares_the_marketplace_when_only_a_project_declared_it
    t_replace_project_scope
    t_replace_source_without_repo
    t_replace_install_failure_after_add
    t_remove_failure_reported
    t_corrupt_marketplaces_file
    t_superpowers_sha_mismatch_fails_closed
    t_superpowers_failures_reported
    t_codeo_failures_reported
    t_disabled_superpowers_is_enabled
    t_disabled_codeo_is_enabled
    t_downgrade_with_given_tag
    t_project_scope_installs_both
    t_project_scope_outside_repo
    t_project_scope_from_subdirectory
    t_project_rerun_changes_nothing
    t_project_after_user_install
    t_other_projects_install_not_counted
    t_project_scope_writes_the_readme_snippet
    t_user_scope_declares_in_user_settings
    t_remove_from_home_leaves_project_settings
    t_readme_sections
    t_contributing_sections
    t_readme_links_resolve
    t_readme_install_command_runs
    t_quickstart_has_one_install_command
    t_installing_documents_the_modes
    t_devcontainer_readme_install_uses_installer
    t_readme_names_only_real_options
    t_readme_install_blocks_match_the_script
    t_installing_transcript_lists_files_in_install_order
    t_installing_describes_the_launcher_guard
    t_installing_describes_the_corrected_messages
    t_updating_describes_the_guard_and_the_version_floor
    t_updating_says_when_the_setup_line_prints
    t_installing_names_the_release_of_the_transcripts
    t_installing_chart_puts_the_skip_note_before_the_cli_files
    t_readme_has_no_offered_again_claim
    t_readme_names_the_restore_command
    t_readme_restore_blocks_do_not_replace
    t_pages_say_the_installer_refuses_another_projects_command
    t_docs_describe_private_repositories
    t_help_names_the_token_variables
    t_engine_agy_installs_without_claude
    t_engine_claude_never_calls_agy
    t_engine_both_installs_both
    t_default_with_both_clis_and_no_codeo_installs_claude_only
    t_default_updates_the_agy_install_it_finds
    t_default_agy_only_machine_installs_agy
    t_host_mode_selects_the_engine
    t_engine_named_without_its_cli_is_an_error
    t_engine_agy_scope_project_is_usage_error
    t_engine_bad_value_is_usage_error
    t_agy_clone_failure_keeps_the_installed_codeo
    t_agy_branch_named_like_the_tag_is_refused
    t_agy_install_failure_keeps_the_installed_codeo
    t_agy_private_token_stays_out_of_agy
    t_both_engines_claude_failure_still_installs_agy
    t_both_engines_agy_failure_reports_claude_updated
    t_both_engines_both_fail_attempts_agy_and_exits_nonzero
    t_both_engines_default_mode_claude_failure_keeps_cli_and_installs_agy
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
