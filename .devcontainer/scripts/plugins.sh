#!/usr/bin/env bash
# codeo-template: 14
# Installs the two plugins the project's issue containers need, into claude or agy as host-mode.sh says:
# superpowers, and codeo at the
# version pinned in .codeo/config.json (plugin.repo and plugin.ref). Safe to re-run: what is already
# installed at the pin is left alone, and a changed pin (repo or ref) replaces the installed codeo. Claude loads
# plugins when a session starts, so a session already open will not see a change until it restarts.
# codeo is installed only from a repo the project's default branch allows (plugin.allow in the default
# branch's copy of .codeo/config.json, else that copy's own plugin.repo; never the checkout's copy, which a
# branch controls), at a vN.N.N tag, and, when plugin.sha is set, only when the tag resolves to that commit
# (an annotated tag by the commit it peels to).
# A refusal installs and removes nothing: an installed codeo stays as it is, and superpowers is still installed.
# Under agy, which cannot install by tag, the pinned tag is cloned into a temporary folder and, when the clone's
# HEAD is that tag's commit (not a branch of the same name), that folder is
# installed (agy copies it, into $CODEO_AGY_PLUGINS_DIR, default ~/.gemini/config/plugins). The installed
# codeo/.codeo-pin records "<repo> <ref> <sha>", and codeo is replaced when it differs from the pin, so the
# project whose pin ran last wins. The refusals above apply, and plugin.sha is checked against the clone too.
# Prints "plugins: ..." lines on stdout; exits 1 with the reason on stderr when either plugin is
# not installed at the end.
#
#   bash .devcontainer/scripts/plugins.sh
set -euo pipefail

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

install_superpowers() {
    if [[ $mode == agy ]]; then
        [[ ! -d $agy_plugins/superpowers ]] || return 0
        agy_out plugin install https://github.com/obra/superpowers >/dev/null 2>&1 || return 1
    else
        ! has_plugin 'superpowers@superpowers-marketplace' || return 0
        claude_out plugin marketplace add obra/superpowers-marketplace >/dev/null 2>&1 &&
            claude_out plugin install superpowers@superpowers-marketplace --scope user >/dev/null 2>&1 || return 1
    fi
    say "installed superpowers"
}
install_superpowers || { ok=; echo "plugins: superpowers is not installed: check the network, then re-run $again" >&2; }

repo=$(jq -r '.plugin.repo // empty' "$root/.codeo/config.json" 2>/dev/null || true)
sha=$(jq -r '.plugin.sha // empty' "$root/.codeo/config.json" 2>/dev/null || true)
ref=$(jq -r '.plugin.ref // empty' "$root/.codeo/config.json" 2>/dev/null || true)
have_ref=$(jq -r '.codeo.source.ref // empty' "$config_dir/plugins/known_marketplaces.json" 2>/dev/null || true)
have_repo=$(jq -r '.codeo.source.repo // empty' "$config_dir/plugins/known_marketplaces.json" 2>/dev/null || true)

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

# refusal <repo> <ref>: prints the reason codeo may not be installed from the pin; nothing when it may.
refusal() {
    local base out line peeled="" plain="" unreadable="the default branch's .codeo/config.json could not be read"
    [[ $1 =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._-]+$ && $1 != ./* && $1 != ../* && $1 != */. && $1 != */.. ]] || { echo "plugin.repo must be owner/name"; return 0; }
    base=$(base_config) || { [[ $? -eq 2 ]] && echo "the default branch could not be fetched" || echo "$unreadable"; return 0; }
    jq -e 'type == "object"' <<<"$base" >/dev/null 2>&1 || { echo "$unreadable"; return 0; }
    jq -e --arg r "$1" '(.plugin.allow // [.plugin.repo]) | arrays | index($r)' <<<"$base" >/dev/null 2>&1 \
        || { echo "$1 is not in plugin.allow on the default branch"; return 0; }
    [[ $2 =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "plugin.ref must be a vN.N.N tag"; return 0; }
    if [[ -n $sha ]]; then
        # An annotated tag lists its own object for refs/tags/<tag> and the commit as refs/tags/<tag>^{}, which is
        # listed only when asked for; the peeled line wins, as in lib/codename.sh codeo_pin_sha.
        out=$(GIT_TERMINAL_PROMPT=0 timeout 20 git ls-remote "https://github.com/$1" "refs/tags/$2" "refs/tags/$2^{}" 2>/dev/null) \
            || { echo "the tag $2 could not be looked up"; return 0; }
        while IFS= read -r line; do
            case ${line#*[[:space:]]} in
                "refs/tags/$2^{}") peeled=${line%%[[:space:]]*} ;;
                "refs/tags/$2") plain=${line%%[[:space:]]*} ;;
            esac
        done <<<"$out"
        [[ ${peeled:-$plain} == "$sha" ]] || echo "the tag $2 does not resolve to plugin.sha"
    fi
    return 0
}

# install_codeo_agy: clones the pinned tag and installs that folder, then records the pin in it. Nothing
# installed is touched until the clone is there and, when plugin.sha is set, its HEAD is that commit.
install_codeo_agy() {
    local head tag
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    if ! GIT_TERMINAL_PROMPT=0 timeout 60 git clone -q --depth 1 --branch "$ref" "https://github.com/$repo" "$tmp/codeo" >/dev/null 2>&1; then
        ok=
        if [[ -d $agy_plugins/codeo ]]; then
            read -r have_repo have_ref _ 2>/dev/null <"$agy_plugins/codeo/.codeo-pin" || true
            echo "plugins: codeo stays at ${have_ref:-its current version}: the pin $ref could not be fetched: check the network and the pin, then re-run $again" >&2
        else echo "plugins: codeo is not installed at $ref: check the network, then re-run $again" >&2; fi
        return 0
    fi
    # clone --branch takes a branch over a tag of the same name, so HEAD must be the tag's own commit.
    head=$(git -C "$tmp/codeo" rev-parse HEAD 2>/dev/null || true)
    tag=$(git -C "$tmp/codeo" rev-parse --verify -q "refs/tags/$ref^{commit}" 2>/dev/null || true)
    if [[ -z $tag || $head != "$tag" ]]; then
        ok=; echo "plugins: refusing $repo@$ref: the clone of $ref is not at the tag $ref" >&2
        return 0
    fi
    if [[ -n $sha ]]; then
        if [[ $head != "$sha" ]]; then
            ok=; echo "plugins: refusing $repo@$ref: the clone of $ref is not at plugin.sha" >&2
            return 0
        fi
    fi
    # No uninstall first: install replaces the installed codeo, and a failed install leaves it as it is.
    if agy_out plugin install "$tmp/codeo" >/dev/null 2>&1 && printf '%s\n' "$pin" >"$agy_plugins/codeo/.codeo-pin"; then
        say "installed codeo $ref"
    else ok=; echo "plugins: codeo is not installed at $ref: check agy, then re-run $again" >&2; fi
}

pin="$repo $ref $sha"
if [[ -z $repo || -z $ref ]]; then
    ok=; echo "plugins: .codeo/config.json has no plugin.repo and plugin.ref, so codeo is not installed" >&2
elif [[ $mode == agy ]]; then
    # What claude's marketplace records says nothing about agy's codeo: only its own .codeo-pin does.
    have_repo='' have_ref=''
    if [[ $(cat "$agy_plugins/codeo/.codeo-pin" 2>/dev/null || true) != "$pin" ]]; then
        reason=$(refusal "$repo" "$ref")
        if [[ -n $reason ]]; then
            ok=; echo "plugins: refusing ${repo//[[:cntrl:]]/?}@${ref//[[:cntrl:]]/?}: $reason" >&2
        else install_codeo_agy; fi
    fi
elif [[ $have_ref != "$ref" || (-n $have_repo && $have_repo != "$repo") ]] || ! has_plugin 'codeo@codeo'; then
    reason=$(refusal "$repo" "$ref")
    if [[ -n $reason ]]; then
        ok=; echo "plugins: refusing ${repo//[[:cntrl:]]/?}@${ref//[[:cntrl:]]/?}: $reason" >&2
    # An installed codeo is only replaced once the pin is known to exist: `marketplace remove`
    # also uninstalls it, so an add that then fails offline would leave no codeo at all.
    elif has_plugin 'codeo@codeo' &&
        ! GIT_TERMINAL_PROMPT=0 timeout 20 git ls-remote --exit-code -q "https://github.com/$repo" "$ref" >/dev/null 2>&1; then
        stays=${have_ref:-its current version}
        [[ -z $have_repo || $have_repo == "$repo" ]] || stays="$have_repo $stays"
        ok=; echo "plugins: codeo stays at $stays: the pin $ref could not be fetched: check the network and the pin, then re-run $again" >&2
    else
        claude_out plugin marketplace remove codeo >/dev/null 2>&1 || true
        if claude_out plugin marketplace add "$repo@$ref" >/dev/null 2>&1 &&
            claude_out plugin install codeo@codeo --scope user >/dev/null 2>&1; then
            say "installed codeo $ref"
        else ok=; echo "plugins: codeo is not installed at $ref: check the network, then re-run $again" >&2; fi
    fi
fi
[[ -n $ok ]] || exit 1
say "superpowers, codeo ${ref}"
