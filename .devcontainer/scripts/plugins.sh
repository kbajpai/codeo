#!/usr/bin/env bash
# codeo-template: 16
# Installs the two plugins the project's issue containers need, into claude or agy as host-mode.sh says:
# superpowers (pinned to an explicit release tag and verified commit SHA), and codeo at the version pinned
# in origin/<base>:.codeo/config.json (plugin.repo, plugin.ref, and required plugin.sha; never read from the
# untrusted working tree). Safe to re-run: what is already installed at the pin (including its commit SHA)
# is left alone, and a changed pin (repo, ref, or sha) replaces the installed codeo. Claude loads plugins
# when a session starts, so a session already open will not see a change until it restarts.
# codeo is installed only from a repo the project's default branch allows (plugin.allow in the default
# branch's copy of .codeo/config.json, else that copy's own plugin.repo), at a vN.N.N tag, and only when
# plugin.sha is set (40 lowercase hex chars) and matches both the remote tag's peeled commit and the
# installed marketplace / clone HEAD commit.
# A refusal installs and removes nothing: an installed codeo stays as it is, and superpowers is still installed.
# Under agy, which cannot install by tag, the pinned tag is cloned into a temporary folder and, when the clone's
# HEAD is that tag's commit (not a branch of the same name) and matches plugin.sha, that folder is
# installed (agy copies it, into $CODEO_AGY_PLUGINS_DIR, default ~/.gemini/config/plugins). The installed
# codeo/.codeo-pin records "<repo> <ref> <sha>", and codeo is replaced when it differs from the pin, so the
# project whose pin ran last wins. The refusals above apply, and plugin.sha is checked against the clone too.
# Prints "plugins: ..." lines on stdout; exits 1 with the reason on stderr when either plugin is
# not installed at the end.
#
#   bash .devcontainer/scripts/plugins.sh
set -euo pipefail

SUPERPOWERS_TAG=v7.1.0
SUPERPOWERS_SHA=522986dabe61efd8bee711a6ffe30df679cf6195

root=${CODEO_CLONE_DIR:-$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)}
mode=$(bash "$(dirname "${BASH_SOURCE[0]}")/host-mode.sh")
agy_plugins=${CODEO_AGY_PLUGINS_DIR:-$HOME/.gemini/config/plugins}
config_dir=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
say() { echo "plugins: $*"; }
# What the failure messages say to re-run. Under agy it is the whole command: a codeo shell carries no CODEO_HOST_MODE.
again="this script"
[[ $mode != agy ]] || again="CODEO_HOST_MODE=agy bash .devcontainer/scripts/plugins.sh"
ok=1
# claude never runs inside a git repository: `plugin marketplace remove` rewrites the repository's
# tracked .claude/settings.json when it does.
claude_out() { (cd "$HOME" && claude "$@"); }
agy_out() { (cd "$HOME" && agy "$@"); }
# The list is captured, then compared word by word: a plugin counts only when its whole name is a word
# of the list (grep would match codeo@codeo inside codeo@codeo-fork, and grep -w treats - as a boundary).
has_plugin() {
    local list word
    list=$(claude_out plugin list 2>/dev/null || true)
    for word in $list; do [[ $word == "$1" ]] && return 0; done
    return 1
}
has_superpowers() {
    local list word
    list=$(claude_out plugin list 2>/dev/null || true)
    for word in $list; do [[ $word == superpowers@* ]] && return 0; done
    return 1
}

# ls_remote_tag_sha <url> <tag>: prints the commit SHA <tag> resolves to (peeled ^{} winning for annotated tags).
ls_remote_tag_sha() {
    local out line peeled="" plain=""
    out=$(GIT_TERMINAL_PROMPT=0 timeout 20 git ls-remote "$1" "refs/tags/$2" "refs/tags/$2^{}" 2>/dev/null) || return 1
    while IFS= read -r line; do
        case ${line#*[[:space:]]} in
            "refs/tags/$2^{}") peeled=${line%%[[:space:]]*} ;;
            "refs/tags/$2") plain=${line%%[[:space:]]*} ;;
        esac
    done <<<"$out"
    printf '%s\n' "${peeled:-$plain}"
}

# marketplace_head <marketplace-key>: prints HEAD commit SHA of the installed Claude marketplace clone.
marketplace_head() {
    local key=$1 mp_dir
    mp_dir=$(jq -r --arg k "$key" '.[$k].installLocation // empty' "$config_dir/plugins/known_marketplaces.json" 2>/dev/null || true)
    [[ -n $mp_dir ]] || mp_dir="$config_dir/plugins/marketplaces/$key"
    [[ -d $mp_dir ]] || return 1
    git -C "$mp_dir" rev-parse HEAD 2>/dev/null || return 1
}

# git_auth: lets git, and the git claude runs for a marketplace, read a private repository: when gh is signed in,
# `gh auth setup-git` makes it git's credential helper for github.com. Nothing here is fatal (the public path
# needs no credential), and it runs before the first network call below. CODEO_NO_GH_AUTH (set and not 0)
# makes it do nothing: gh is not consulted and git's credential helper is left as it is.
git_auth() {
    case ${CODEO_NO_GH_AUTH:-0} in 0) ;; *) return 0 ;; esac
    command -v gh >/dev/null 2>&1 || return 0
    gh auth status --hostname github.com >/dev/null 2>&1 || return 0
    gh auth setup-git --hostname github.com >/dev/null 2>&1 || true
}
git_auth

install_superpowers_agy() (
    local sp_tmp head tag
    sp_tmp=$(mktemp -d)
    trap 'rm -rf "$sp_tmp"' EXIT
    GIT_TERMINAL_PROMPT=0 timeout 60 git clone -q --depth 1 --branch "$SUPERPOWERS_TAG" "https://github.com/obra/superpowers" "$sp_tmp/superpowers" >/dev/null 2>&1 || return 1
    head=$(git -C "$sp_tmp/superpowers" rev-parse HEAD 2>/dev/null || true)
    tag=$(git -C "$sp_tmp/superpowers" rev-parse --verify -q "refs/tags/$SUPERPOWERS_TAG^{commit}" 2>/dev/null || true)
    [[ -n $tag && $head == "$tag" && $head == "$SUPERPOWERS_SHA" ]] || return 1
    agy_out plugin install "$sp_tmp/superpowers" >/dev/null 2>&1 || return 1
)

install_superpowers() {
    local sp_sha mp_head
    if [[ $mode == agy ]]; then
        [[ ! -d $agy_plugins/superpowers ]] || return 0
        install_superpowers_agy || return 1
    else
        ! has_superpowers || return 0
        sp_sha=$(ls_remote_tag_sha "https://github.com/obra/superpowers" "$SUPERPOWERS_TAG") || return 1
        [[ $sp_sha == "$SUPERPOWERS_SHA" ]] || return 1
        claude_out plugin marketplace add "obra/superpowers@$SUPERPOWERS_TAG" >/dev/null 2>&1 || return 1
        mp_head=$(marketplace_head superpowers-dev 2>/dev/null || true)
        if [[ -z $mp_head || $mp_head != "$SUPERPOWERS_SHA" ]]; then
            claude_out plugin marketplace remove superpowers-dev >/dev/null 2>&1 || true
            return 1
        fi
        claude_out plugin install superpowers@superpowers-dev --scope user >/dev/null 2>&1 || return 1
    fi
    say "installed superpowers"
}
install_superpowers || { ok=; echo "plugins: superpowers is not installed: check the network, then re-run $again" >&2; }

have_ref=$(jq -r '.codeo.source.ref // empty' "$config_dir/plugins/known_marketplaces.json" 2>/dev/null || true)
have_repo=$(jq -r '.codeo.source.repo // empty' "$config_dir/plugins/known_marketplaces.json" 2>/dev/null || true)
have_sha=$(marketplace_head codeo 2>/dev/null || true)

# base_config: origin's default-branch copy of .codeo/config.json on stdout; fails when it cannot be read.
# The default branch comes from origin/HEAD, else from asking origin; never from the checkout's config.
base_config() {
    local base out line
    base=$(git -C "$root" symbolic-ref -q refs/remotes/origin/HEAD 2>/dev/null || true)
    base=${base#refs/remotes/origin/}
    if [[ -z $base ]]; then
        out=$(GIT_TERMINAL_PROMPT=0 timeout 20 git -C "$root" ls-remote --symref origin HEAD 2>/dev/null || true)
        while IFS= read -r line; do
            if [[ $line == 'ref: refs/heads/'*$'\t'HEAD ]]; then line=${line#ref: refs/heads/}; base=${line%$'\t'HEAD}; break; fi
        done <<<"$out"
    fi
    [[ -n $base && $base != -* ]] || return 1
    GIT_TERMINAL_PROMPT=0 timeout 20 git -C "$root" fetch -q origin "$base" >/dev/null 2>&1 || return 2
    git -C "$root" show "origin/$base:.codeo/config.json" 2>/dev/null
}

# Read plugin.repo, plugin.ref, and plugin.sha strictly from origin/<base>:.codeo/config.json (never working tree).
base_cfg=""
base_rc=0
base_cfg=$(base_config) || base_rc=$?
repo=""
ref=""
sha=""
if [[ $base_rc -eq 0 ]] && jq -e 'type == "object"' <<<"$base_cfg" >/dev/null 2>&1; then
    repo=$(jq -r '.plugin.repo // empty' <<<"$base_cfg" 2>/dev/null || true)
    ref=$(jq -r '.plugin.ref // empty' <<<"$base_cfg" 2>/dev/null || true)
    sha=$(jq -r '.plugin.sha // empty' <<<"$base_cfg" 2>/dev/null || true)
fi

# refusal <repo> <ref> <sha>: prints the reason codeo may not be installed from the pin; nothing when it may.
refusal() {
    local r=$1 f=$2 s=$3 got
    [[ $r =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ && $r != ./* && $r != ../* && $r != */. && $r != */.. ]] || { echo "plugin.repo must be owner/name"; return 0; }
    jq -e --arg r "$r" '(.plugin.allow // [.plugin.repo]) | arrays | index($r)' <<<"$base_cfg" >/dev/null 2>&1 \
        || { echo "$r is not in plugin.allow on the default branch"; return 0; }
    [[ $f =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "plugin.ref must be a vN.N.N tag"; return 0; }
    [[ -n $s ]] || { echo "plugin.sha is required when plugin.ref is set"; return 0; }
    [[ $s =~ ^[0-9a-f]{40}$ ]] || { echo "plugin.sha must be 40 hex characters"; return 0; }
    if ! got=$(ls_remote_tag_sha "https://github.com/$r" "$f"); then
        echo "the tag $f could not be looked up"
        return 0
    fi
    [[ $got == "$s" ]] || echo "the tag $f does not resolve to plugin.sha"
    return 0
}

# install_codeo_agy: clones the pinned tag and installs that folder, then records the pin in it. Nothing
# installed is touched until the clone is there and its HEAD matches both the tag commit and plugin.sha.
agy_clone_tmp=""
install_codeo_agy() {
    local head tag
    agy_clone_tmp=$(mktemp -d)
    trap '[[ -z ${agy_clone_tmp:-} ]] || rm -rf "$agy_clone_tmp"' EXIT
    if ! GIT_TERMINAL_PROMPT=0 timeout 60 git clone -q --depth 1 --branch "$ref" "https://github.com/$repo" "$agy_clone_tmp/codeo" >/dev/null 2>&1; then
        ok=
        if [[ -d $agy_plugins/codeo ]]; then
            read -r have_repo have_ref _ 2>/dev/null <"$agy_plugins/codeo/.codeo-pin" || true
            echo "plugins: codeo stays at ${have_ref:-its current version}: the pin $ref could not be fetched: check the network and the pin, then re-run $again" >&2
        else echo "plugins: codeo is not installed at $ref: check the network, then re-run $again" >&2; fi
        rm -rf "$agy_clone_tmp"; agy_clone_tmp=""
        return 0
    fi
    # clone --branch takes a branch over a tag of the same name, so HEAD must be the tag's own commit.
    head=$(git -C "$agy_clone_tmp/codeo" rev-parse HEAD 2>/dev/null || true)
    tag=$(git -C "$agy_clone_tmp/codeo" rev-parse --verify -q "refs/tags/$ref^{commit}" 2>/dev/null || true)
    if [[ -z $tag || $head != "$tag" ]]; then
        ok=; echo "plugins: refusing $repo@$ref: the clone of $ref is not at the tag $ref" >&2
        rm -rf "$agy_clone_tmp"; agy_clone_tmp=""
        return 0
    fi
    if [[ $head != "$sha" ]]; then
        ok=; echo "plugins: refusing $repo@$ref: the clone of $ref is not at plugin.sha" >&2
        rm -rf "$agy_clone_tmp"; agy_clone_tmp=""
        return 0
    fi
    # No uninstall first: install replaces the installed codeo, and a failed install leaves it as it is.
    if agy_out plugin install "$agy_clone_tmp/codeo" >/dev/null 2>&1 && printf '%s\n' "$pin" >"$agy_plugins/codeo/.codeo-pin"; then
        say "installed codeo $ref"
    else ok=; echo "plugins: codeo is not installed at $ref: check agy, then re-run $again" >&2; fi
    rm -rf "$agy_clone_tmp"; agy_clone_tmp=""
}

pin="$repo $ref $sha"
if [[ $base_rc -eq 2 ]]; then
    ok=; echo "plugins: refusing: the default branch could not be fetched" >&2
elif [[ $base_rc -ne 0 ]] || ! jq -e 'type == "object"' <<<"$base_cfg" >/dev/null 2>&1; then
    ok=; echo "plugins: refusing: the default branch's .codeo/config.json could not be read" >&2
elif [[ -z $repo || -z $ref ]]; then
    ok=; echo "plugins: .codeo/config.json has no plugin.repo and plugin.ref, so codeo is not installed" >&2
elif [[ $mode == agy ]]; then
    # What claude's marketplace records says nothing about agy's codeo: only its own .codeo-pin does.
    have_repo='' have_ref=''
    if [[ $(cat "$agy_plugins/codeo/.codeo-pin" 2>/dev/null || true) != "$pin" ]]; then
        reason=$(refusal "$repo" "$ref" "$sha")
        if [[ -n $reason ]]; then
            if [[ $reason == "the tag $ref could not be looked up" && -d $agy_plugins/codeo ]]; then
                read -r have_repo have_ref _ 2>/dev/null <"$agy_plugins/codeo/.codeo-pin" || true
                ok=; echo "plugins: codeo stays at ${have_ref:-its current version}: the pin $ref could not be fetched: check the network and the pin, then re-run $again" >&2
            else
                ok=; echo "plugins: refusing ${repo//[[:cntrl:]]/?}@${ref//[[:cntrl:]]/?}: $reason" >&2
            fi
        else install_codeo_agy; fi
    fi
elif [[ $have_ref != "$ref" || (-n $have_repo && $have_repo != "$repo") || $have_sha != "$sha" ]] || ! has_plugin 'codeo@codeo'; then
    reason=$(refusal "$repo" "$ref" "$sha")
    if [[ -n $reason ]]; then
        # When codeo is already installed and we are offline (tag lookup failed), keep the existing install.
        if [[ $reason == "the tag $ref could not be looked up" ]] && has_plugin 'codeo@codeo'; then
            stays=${have_ref:-its current version}
            [[ -z $have_repo || $have_repo == "$repo" ]] || stays="$have_repo $stays"
            ok=; echo "plugins: codeo stays at $stays: the pin $ref could not be fetched: check the network and the pin, then re-run $again" >&2
        else
            ok=; echo "plugins: refusing ${repo//[[:cntrl:]]/?}@${ref//[[:cntrl:]]/?}: $reason" >&2
        fi
    else
        claude_out plugin marketplace remove codeo >/dev/null 2>&1 || true
        if claude_out plugin marketplace add "$repo@$ref" >/dev/null 2>&1; then
            mp_head=$(marketplace_head codeo 2>/dev/null || true)
            if [[ -z $mp_head || $mp_head != "$sha" ]]; then
                claude_out plugin marketplace remove codeo >/dev/null 2>&1 || true
                ok=; echo "plugins: refusing ${repo//[[:cntrl:]]/?}@${ref//[[:cntrl:]]/?}: installed marketplace commit '${mp_head:-unknown}' does not match plugin.sha" >&2
            elif claude_out plugin install codeo@codeo --scope user >/dev/null 2>&1; then
                say "installed codeo $ref"
            else
                ok=; echo "plugins: codeo is not installed at $ref: check the network, then re-run $again" >&2
            fi
        else
            ok=; echo "plugins: codeo is not installed at $ref: check the network, then re-run $again" >&2
        fi
    fi
fi
[[ -n $ok ]] || exit 1
say "superpowers, codeo ${ref}"
