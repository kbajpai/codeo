#!/usr/bin/env bash
# install.sh: installs the codeo host command (with its man page, completions and helper scripts) and the
# codeo and superpowers Claude Code plugins in one command; --cli-only and --plugin-only narrow it to one half.
# The plugin half: codeo counts as installed when the marketplace is pinned at the release and codeo has an
# entry at the asked scope; a pin at another ref or repo is replaced, writing only the asked scope (a user-scope run
# never touches a project's .claude/settings.json; a project-scope run also moves a user-scope copy).
# A replace drops every codeo install the machine holds, so it names each project or local install it
# dropped and does not reinstall, with the command that restores it.
#
#   install.sh [--version vX.Y.Z] [--scope user|project] [--cli-only | --plugin-only]
#   install.sh -h | --help
#
# Exit codes: 0 done; 1 a prerequisite is missing or another failure; 2 a usage error, before any
# command runs. Every message line starts with "install: ". It never installs a system package. The
# prerequisites depend on the mode: --plugin-only needs bash 4.3, jq, git, gh and claude; --cli-only needs
# bash 4.3, git, curl, cmp and a hash tool; the default mode needs the CLI's tools, and the plugin tools too
# when claude is on PATH.

# The arguments are parsed before the prerequisite check, so a usage error exits 2 and --help exits 0
# whatever else is missing. set -u is not on yet, so every variable is set; no [[ =~ ]] (the head test bans it).
usage_text='install: usage: install.sh [--version vX.Y.Z] [--scope user|project] [--cli-only | --plugin-only]'
want_version=""
scope="user"
scope_given=0
mode="all"
want_cli=1
want_plugins=1

# help_text: the help of the script on stdout.
help_text() {
    cat <<'HELP'
NAME
  install.sh - install the codeo host command and the codeo and superpowers Claude Code plugins in one command

SYNOPSIS
  install.sh [--version vX.Y.Z] [--scope user|project] [--cli-only | --plugin-only]
  install.sh -h | --help

DESCRIPTION
  Install the codeo host command and the codeo and superpowers plugins into Claude Code.
  The plugin half counts codeo as installed when its
  marketplace is pinned at the release and codeo has an entry at the asked scope; a pin at another
  ref or repo is replaced, and a replace drops every codeo install the machine holds, naming each
  one and the command that restores it. It never installs a system package, and a user-scope run
  never touches a project's .claude/settings.json. What it needs depends on the half it runs: see
  the modes below. Every message line starts with "install: ".

  Two independent halves. The CLI half installs the codeo host command: ~/.local/bin/codeo, its man
  page ~/.local/share/man/man1/codeo.1, its bash and zsh completions and its six helper scripts in
  ${CODEO_HOME:-$HOME/codeo}. Every file is checked against the release's SHA256SUMS before the first
  one is written. The plugin half is the Claude Code plugins above. With neither --cli-only nor
  --plugin-only it installs the CLI, and the plugins too when claude is on PATH. --cli-only needs
  bash 4.3, git, curl, cmp and sha256sum or shasum, never jq, gh or claude. The plugin half needs
  bash 4.3, jq, git, gh and claude: with claude on PATH the default mode needs jq and gh too and
  names every missing tool before installing anything; without claude it skips the plugins with one
  note. --plugin-only is what this script did before the CLI half existed and writes nothing under
  ~/.local.

  Run it as: curl -fsSL <url>/install.sh | bash -s -- [options]

  -h or --help among the arguments, before any --, prints this help and exits 0 before anything else
  is checked. A bad option or value prints the usage on stderr, exits 2 and changes nothing.

OPTIONS
  --version vX.Y.Z    install this release (default: the highest vX.Y.Z tag)
  --scope user|project
                      where codeo is installed (default: user)
  --cli-only          install the codeo host command only; cannot be used with --plugin-only or --scope
  --plugin-only       install the Claude Code plugins only; cannot be used with --cli-only
  --                  end of options; an argument after it is a usage error
  -h, --help          print this help and exit

EXIT STATUS
  0  done
  1  a prerequisite is missing, or another failure
  2  usage error, before any command runs

ENVIRONMENT
  CLAUDE_CONFIG_DIR  Claude Code's configuration directory (default: $HOME/.claude)
  CODEO_HOME         the directory the six helper scripts are installed in (default: $HOME/codeo)

EXAMPLES
  install.sh
  install.sh --version v1.0.14 --scope project
  curl -fsSL <url>/install.sh | bash -s -- --scope user
HELP
}

# usage [reason]: the reason (when given), the usage line and the Try line on stderr, exit 2.
usage() {
    [ -z "${1:-}" ] || printf 'install: %s\n' "$1" >&2
    printf '%s\n' "$usage_text" >&2
    printf "install: Try 'install.sh --help' for more information.\n" >&2
    exit 2
}

parse_args() {
    version_re='^v?[0-9]+\.[0-9]+\.[0-9]+$'
    # -h/--help anywhere before a -- wins over everything else.
    for help_arg in "$@"; do
        case $help_arg in
            --) break ;;
            -h | --help)
                help_text
                exit 0 ;;
        esac
    done
    unset help_arg
    while [ $# -gt 0 ]; do
        case $1 in
            --)
                shift
                [ $# -eq 0 ] || usage "unexpected argument after --: $1"
                ;;
            --version)
                [ $# -ge 2 ] || usage "missing value for --version"
                printf '%s\n' "$2" | grep -Eq "$version_re" || usage "malformed version: $2"
                want_version=$2
                shift 2 ;;
            --scope)
                [ $# -ge 2 ] || usage "missing value for --scope"
                case $2 in
                    user | project) scope=$2 ;;
                    *) usage "malformed scope: $2 (want user or project)" ;;
                esac
                scope_given=1
                shift 2 ;;
            --cli-only | --plugin-only)
                new_mode=${1#--}
                new_mode=${new_mode%-only}
                [ "$mode" = all ] || [ "$mode" = "$new_mode" ] || usage "--cli-only and --plugin-only cannot be used together"
                mode=$new_mode
                shift ;;
            *) usage "unknown option: $1" ;;
        esac
    done
    [ "$mode" != cli ] || [ "$scope_given" != 1 ] || usage "--cli-only takes no --scope"
    [ "$mode" != plugin ] || want_cli=0
    [ "$mode" != cli ] || want_plugins=0
}
parse_args "$@"
unset version_re new_mode

# The prerequisite check comes next and uses only syntax bash 3.2 can parse (no [[ -v, associative
# arrays, ${var,,}, mapfile, &>>), so an old bash reaches the message below instead of a syntax error.
# CODEO_TEST_BASH_VERSION (<digits>.<digits>) replaces BASH_VERSINFO, for the tests only; any other value is ignored.
test_bash=
case "${CODEO_TEST_BASH_VERSION:-}" in
    "" | *[!0-9.]* | .* | *. | *.*.*) ;;
    *.*) test_bash=1 ;;
esac
if [ -n "$test_bash" ]; then
    bash_major=${CODEO_TEST_BASH_VERSION%%.*}
    bash_minor=${CODEO_TEST_BASH_VERSION#*.}
else
    bash_major=${BASH_VERSINFO[0]}
    bash_minor=${BASH_VERSINFO[1]}
fi
missing=""
if [ "$bash_major" -lt 4 ] || { [ "$bash_major" -eq 4 ] && [ "$bash_minor" -lt 3 ]; }; then
    missing="${missing}install: bash 4.3 or later is required (found ${bash_major}.${bash_minor})
"
fi
# The default mode installs the plugins only when claude is on PATH; then it needs jq, git and gh as well.
skip_note=0
if [ "$mode" = all ] && ! command -v claude >/dev/null 2>&1; then
    want_plugins=0
    skip_note=1
fi
if [ "$want_plugins" = 1 ]; then
    command -v jq >/dev/null 2>&1 || missing="${missing}install: jq is not installed
"
fi
command -v git >/dev/null 2>&1 || missing="${missing}install: git is not installed
"
if [ "$want_cli" = 1 ]; then
    # The CLI half needs git, curl and cmp (a hash tool is checked once the sums are known); never jq, gh or claude.
    command -v curl >/dev/null 2>&1 || missing="${missing}install: curl is not installed
"
    command -v cmp >/dev/null 2>&1 || missing="${missing}install: cmp is not installed
"
fi
if [ "$want_plugins" = 1 ]; then
    command -v gh >/dev/null 2>&1 || missing="${missing}install: gh is not installed
"
    [ "$mode" = all ] || command -v claude >/dev/null 2>&1 || missing="${missing}install: claude (Claude Code) is not installed
"
fi
if [ -n "$missing" ]; then
    printf '%s' "$missing" >&2
    if [ "$mode" = all ]; then
        echo "install: nothing was installed. Install the tools above with your system's package manager, or run install.sh --cli-only to install the codeo command alone." >&2
    else
        echo "install: nothing was installed. Install the tools above with your system's package manager, then run this again." >&2
    fi
    exit 1
fi
unset bash_major bash_minor missing
set -euo pipefail

# say <text>: one line on stdout.
say() { printf 'install: %s\n' "$*"; }

# die <text> [code]: one line on stderr, then exit (default 1).
die() {
    local code=${2:-1}
    printf 'install: %s\n' "$1" >&2
    exit "$code"
}

repo_url="https://github.com/kbajpai/codeo"
tag=""

# remote_git <args...>: git against the network, never prompting, never reading the script from stdin,
# giving up after 20 s under timeout, or gtimeout when timeout is absent (no limit with neither).
remote_git() {
    local t=""
    if command -v timeout >/dev/null 2>&1; then t=timeout; elif command -v gtimeout >/dev/null 2>&1; then t=gtimeout; fi
    if [[ -n $t ]]; then
        GIT_TERMINAL_PROMPT=0 "$t" 20 git "$@" </dev/null
    else
        GIT_TERMINAL_PROMPT=0 git "$@" </dev/null
    fi
}

# resolve_release: sets tag to the release to install: the given version, checked on the remote, or
# the highest vX.Y.Z tag. Tags that are not exactly vX.Y.Z are ignored. Changes nothing on failure.
resolve_release() {
    local rc=0 out
    if [[ -n $want_version ]]; then
        tag="v${want_version#v}"
        remote_git ls-remote --exit-code --tags "$repo_url" "refs/tags/$tag" >/dev/null 2>&1 || rc=$?
        case $rc in
            0) ;;
            2) die "release $tag not found in kbajpai/codeo" ;;
            *) die "cannot read the releases: check the network and try again" ;;
        esac
    else
        out=$(remote_git ls-remote --tags --refs "$repo_url" 'v*' 2>/dev/null) \
            || die "cannot read the latest release: check the network and try again"
        tag=$(printf '%s\n' "$out" \
            | sed -n 's|^[0-9a-f]*[[:space:]]refs/tags/\(v[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)$|\1|p' \
            | sort -t. -k1.2,1n -k2,2n -k3,3n | tail -n 1)
        [[ -n $tag ]] || die "cannot read the latest release: check the network and try again"
    fi
    say "release $tag"
}

# ---- the CLI half: the codeo command, its man page and its helpers ----

raw_url="https://raw.githubusercontent.com/kbajpai/codeo"
cli_stage_dir=""
cli_tmps=()
cli_changed=0
cli_newdoc=0
cli_version=""
cli_have_sums=0
declare -A cli_sums=()
declare -A cli_skip=()
cli_code=""
cli_rc=0

# cli_cleanup: remove the stage directory and any temporary file not yet renamed into place.
cli_cleanup() {
    local f
    [[ -z $cli_stage_dir ]] || rm -rf "$cli_stage_dir"
    for f in "${cli_tmps[@]+"${cli_tmps[@]}"}"; do rm -f "$f"; done
}

# cli_home: print the directory the helper scripts go in: CODEO_HOME (absolute against $PWD), else ~/codeo,
# which must not be a git checkout when CODEO_HOME is unset.
cli_home() {
    local h
    if [[ -n ${CODEO_HOME:-} ]]; then
        h=$CODEO_HOME
        while [[ $h == ./* ]]; do h=${h#./}; done
        while [[ $h == */ && $h != / ]]; do h=${h%/}; done
        case $h in
            /*) ;;
            "" | .) h=$PWD ;;
            *) h=$PWD/$h ;;
        esac
        printf '%s\n' "$h"
        return 0
    fi
    # shellcheck disable=SC2088
    [[ ! -e $HOME/codeo/.git ]] \
        || die "~/codeo is a git checkout; set CODEO_HOME to the directory codeo should keep its files in"
    printf '%s\n' "$HOME/codeo"
}

# cli_curl <args...>: curl with the timeouts, quiet, following redirects, failing on HTTP errors, stdin from /dev/null.
cli_curl() {
    curl --connect-timeout 10 --max-time 60 -fsSL "$@" </dev/null
}

# cli_get <repo-path> <dest>: fetch the file. Returns 0 on success; 2 on HTTP 404; 1 otherwise. Sets cli_code
# (the HTTP status) and cli_rc (curl's exit status) for the caller's message.
cli_get() {
    cli_rc=0
    cli_code=$(cli_curl -o "$2" -w '%{http_code}' "$raw_url/$tag/$1" 2>/dev/null) || cli_rc=$?
    if [[ $cli_rc -eq 0 ]]; then
        [[ $cli_code == 200 ]] && return 0
        rm -f "$2"
        return 1
    fi
    rm -f "$2"
    [[ $cli_rc -eq 22 && $cli_code == 404 ]] && return 2
    return 1
}

# cli_why: why the last cli_get failed, for a message.
cli_why() {
    if [[ $cli_rc -eq 28 ]]; then
        echo "timed out"
    elif [[ $cli_rc -eq 22 && -n $cli_code ]]; then
        echo "HTTP $cli_code"
    elif [[ $cli_rc -ne 0 ]]; then
        echo "curl exit $cli_rc"
    else
        echo "HTTP $cli_code"
    fi
}

# cli_hash <file>: print the sha256 of the file, by sha256sum or else shasum -a 256.
cli_hash() {
    local out
    if command -v sha256sum >/dev/null 2>&1; then
        out=$(sha256sum "$1" 2>/dev/null) || return 1
    elif command -v shasum >/dev/null 2>&1; then
        out=$(shasum -a 256 "$1" 2>/dev/null) || return 1
    else
        return 1
    fi
    printf '%s\n' "${out%% *}"
}

# cli_fetch_sums <stage>: load the release's SHA256SUMS. Returns 0 when loaded, 1 when the release has none
# (HTTP 404); any other failure dies. A release's sums that cannot be told from a missing file must not turn
# verification off.
cli_fetch_sums() {
    local rc=0 line re='^([0-9A-Fa-f]{64})[[:space:]]+\*?(.+)$'
    cli_get SHA256SUMS "$1/SHA256SUMS" || rc=$?
    case $rc in
        0) ;;
        2) return 1 ;;
        *) die "could not fetch SHA256SUMS: $(cli_why); nothing changed" ;;
    esac
    command -v sha256sum >/dev/null 2>&1 || command -v shasum >/dev/null 2>&1 \
        || die "neither sha256sum nor shasum is installed; nothing changed"
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        [[ $line =~ $re ]] || continue
        cli_sums[${BASH_REMATCH[2]}]=${BASH_REMATCH[1],,}
    done <"$1/SHA256SUMS"
    cli_have_sums=1
}

# cli_verify <repo-path> <file>: with sums loaded, die unless they list <repo-path> with <file>'s hash.
cli_verify() {
    local want got
    [[ $cli_have_sums -eq 1 ]] || return 0
    want=${cli_sums[$1]-}
    [[ -n $want ]] || die "$1 is not listed in SHA256SUMS; nothing changed"
    got=$(cli_hash "$2") || die "could not hash $1; nothing changed"
    [[ $got == "$want" ]] || die "$1 does not match SHA256SUMS; nothing changed"
}

# cli_paths: the repo paths the CLI half fetches, in install order.
cli_paths=(.devcontainer/codeo .devcontainer/codeo-container.sh .sbx/codeo-sandbox.sh .devcontainer/codeo-host.sh
    .devcontainer/codeo-track.sh .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo.1)

# cli_stage <stage>: download every file into <stage>/<name>, check each against the sums and its content, and
# die on the first refusal. Nothing outside <stage> is touched.
cli_stage() {
    local stage=$1 f name rc
    cli_fetch_sums "$stage" || say "this release publishes no SHA256SUMS; the downloads were not verified" >&2
    for f in "${cli_paths[@]}"; do
        name=${f##*/}
        rc=0
        cli_get "$f" "$stage/$name" || rc=$?
        if [[ $rc -eq 2 ]]; then
            case $name in
                codeo-serve.sh | codeo-pool.sh | codeo.1)
                    say "$name is not in $tag; skipped" >&2
                    cli_skip[$name]=1
                    continue ;;
            esac
        fi
        [[ $rc -eq 0 ]] || die "could not fetch $f: $(cli_why); nothing changed"
        cli_verify "$f" "$stage/$name"
        if [[ $name == codeo.1 ]]; then
            [[ -s $stage/$name && $(head -c1 "$stage/$name") == . ]] || die "$f is not a man page; nothing changed"
        else
            [[ -s $stage/$name ]] || die "$f is empty; nothing changed"
            [[ $(head -c2 "$stage/$name") == '#!' ]] || die "$f is not a script; nothing changed"
        fi
    done
    cli_version=$(sed -n 's/^CODEO_VERSION=//p' "$stage/codeo" | head -n 1)
    cli_version=${cli_version//[\"\']/}
    [[ -n $cli_version ]] || cli_version=unknown
    cli_completions "$stage"
}

# cli_completions <stage>: run the staged codeo for each shell's completion into <stage>/completion.<shell>.
# A result that is empty or does not start with # is a note, and the file is skipped.
cli_completions() {
    local sh out rc why
    for sh in bash zsh; do
        rc=0
        out=$(CODEO_NO_MAN_PAGE=1 bash "$1/codeo" completion "$sh" </dev/null 2>/dev/null) || rc=$?
        why=""
        if [[ $rc -ne 0 ]]; then
            why="codeo completion $sh exited $rc"
        elif [[ ${out:0:1} != '#' ]]; then
            why="codeo completion $sh printed no script"
        fi
        if [[ -n $why ]]; then
            say "the $sh completion was not written: $why" >&2
            cli_skip[completion.$sh]=1
        else
            printf '%s\n' "$out" >"$1/completion.$sh"
        fi
    done
}

# cli_hints: how to put ~/.local/bin on PATH and set the shell up; never edits a profile.
cli_hints() {
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) ;;
        *)
            # shellcheck disable=SC2088
            say '~/.local/bin is not on your PATH; add this line to your shell profile:'
            # shellcheck disable=SC2016
            say 'export PATH="$HOME/.local/bin:$PATH"' ;;
    esac
    if [[ $cli_newdoc -eq 1 ]]; then
        say "for man codeo and tab completion, set your shell up once: see docs/quickstart.md#3-install-the-codeo-command"
    fi
}

# cli_dest <name>: the installed path of a staged file, under home <home>.
cli_dest() {
    case $2 in
        codeo) echo "$HOME/.local/bin/codeo" ;;
        codeo.1) echo "$HOME/.local/share/man/man1/codeo.1" ;;
        completion.bash) echo "$HOME/.local/share/bash-completion/completions/codeo" ;;
        completion.zsh) echo "$HOME/.local/share/zsh/site-functions/_codeo" ;;
        *) echo "$1/$2" ;;
    esac
}

# install_cli: stage and verify everything, then put the changed files in place (a temporary file in each
# destination's directory, then one rename loop), so a refusal changes nothing. A destination that is a regular
# file with the same bytes (and, for scripts, the executable bit) is left alone; a symbolic link is always
# replaced by a regular file. Sets cli_version and cli_changed.
install_cli() {
    local home stage f name dest bits i
    local -a names=() dests=() tmps=() links=()
    home=$(cli_home)
    stage=$(mktemp -d "${TMPDIR:-/tmp}/codeo-install.XXXXXX") || die "could not create a temporary directory"
    cli_stage_dir=$stage
    trap cli_cleanup EXIT
    cli_stage "$stage"
    for f in "${cli_paths[@]}" completion.bash completion.zsh; do
        name=${f##*/}
        [[ -z ${cli_skip[$name]-} ]] || continue
        names+=("$name")
        dests+=("$(cli_dest "$home" "$name")")
    done
    for i in "${!names[@]}"; do
        name=${names[i]} dest=${dests[i]}
        tmps[i]="" links[i]=""
        bits=755
        case $name in codeo.1 | completion.*) bits=644 ;; esac
        if [[ -L $dest ]]; then
            links[i]=$(readlink "$dest") || links[i]="?"
        elif [[ -d $dest ]]; then
            die "could not write $dest: it is a directory"
        elif [[ -f $dest ]] && cmp -s "$stage/$name" "$dest" && { [[ $bits -ne 755 ]] || [[ -x $dest ]]; }; then
            continue
        fi
        mkdir -p "${dest%/*}" || die "could not write $dest"
        tmps[i]=$(mktemp "${dest%/*}/.${name}.XXXXXX") || die "could not write $dest"
        cli_tmps+=("${tmps[i]}")
        cat "$stage/$name" >"${tmps[i]}" || die "could not write $dest"
        chmod "$bits" "${tmps[i]}" || die "could not write $dest"
    done
    for i in "${!names[@]}"; do
        [[ -n ${tmps[i]} ]] || continue
        dest=${dests[i]}
        if [[ -n ${links[i]} ]]; then
            say "$dest was a symbolic link to ${links[i]}; replaced by a regular file"
            rm -f "$dest" || die "could not write $dest"
        fi
        mv -f "${tmps[i]}" "$dest" || die "could not write $dest"
        say "wrote $dest"
        cli_changed=1
        case ${names[i]} in codeo.1 | completion.*) cli_newdoc=1 ;; esac
    done
    cli_tmps=()
    cli_hints
}

# project_root: the project's git top level; fails outside a git repository.
project_root() { git rev-parse --show-toplevel </dev/null 2>/dev/null; }

# enter_project: project scope needs the project's git repository.
enter_project() {
    [[ $scope == project ]] || return 0
    project_root >/dev/null || die "project scope must run inside the project's git repository"
}

plugins_changed=0

# claude_at <scope> <args...>: claude, never reading the script from stdin. User scope runs from $HOME,
# so no project's settings are involved; project scope always runs from the project's top level,
# wherever the installer was started.
claude_at() {
    local s=$1 top
    shift
    if [[ $s == user ]]; then
        (cd "$HOME" && claude "$@" </dev/null)
    else
        top=$(project_root) || die "project scope must run inside the project's git repository"
        (cd "$top" && claude "$@" </dev/null)
    fi
}

# last_line <text>: the last non-blank line, "claude failed" when there is none.
last_line() {
    local l
    l=$(printf '%s\n' "$1" | sed '/^[[:space:]]*$/d' | tail -n 1)
    printf '%s' "${l:-claude failed}"
}

# claude_step <what> <scope> <args...>: claude_at, its own output passed through when it succeeds; a
# failure dies with "<what>: <claude's last line>" (stderr's when it printed any, else stdout's).
claude_step() {
    local what=$1 so se rc=0 line
    shift
    so=$(mktemp) se=$(mktemp)
    claude_at "$@" >"$so" 2>"$se" || rc=$?
    if [[ $rc -eq 0 ]]; then
        cat "$so"
        cat "$se" >&2
        rm -f "$so" "$se"
        return 0
    fi
    line=$(last_line "$(cat "$se")")
    [[ -s $se ]] || line=$(last_line "$(cat "$so")")
    rm -f "$so" "$se"
    die "$what: $line"
}

# plugin_list_json <scope>: prints the JSON array from `claude plugin list --json` at the scope. Notice
# lines on stdout around the array are skipped: the text starts at the first line beginning with "[", and
# the first array jq reads from it is printed (compact), so a trailing notice is never parsed. Dies when
# the call fails or no array is found, with no jq message. Callers add || exit 1.
plugin_list_json() {
    local raw arr
    raw=$(claude_at "$1" plugin list --json) \
        || die "cannot read the installed plugins (claude plugin list failed)"
    arr=$(printf '%s\n' "$raw" | sed -n '/^\[/,$p' | jq -c 'select(type == "array")' 2>/dev/null | head -n 1 || true)
    [[ -n $arr ]] || die "cannot read the installed plugins (claude plugin list failed)"
    printf '%s\n' "$arr"
}

# installed_entry <id> <scope>: prints "<version> <enabled> <id>" of the entry installed at the scope,
# nothing when absent. An id ending in @* matches any marketplace. A failing plugin list dies inside the
# subshell, so callers add || exit 1. A project-scope entry counts only for this project's top level.
installed_entry() {
    local list top=""
    list=$(plugin_list_json "$2") || exit 1
    if [[ $2 == project ]]; then
        top=$(project_root || true)
    fi
    printf '%s\n' "$list" | jq -r --arg id "$1" --arg s "$2" --arg top "$top" '
        [.[] | select(
            (if ($id | endswith("@*")) then (.id | startswith($id[:-1])) else .id == $id end)
            and .scope == $s
            and ($s != "project" or .projectPath == $top))]
        | (.[0] | if . == null then empty else "\(.version) \(.enabled) \(.id)" end)'
}

# installed_version <id> <scope>: prints the version installed at the scope, nothing when absent.
installed_version() {
    local entry
    entry=$(installed_entry "$@") || exit 1
    printf '%s\n' "${entry%% *}"
}

# marketplace_pin: prints "<repo> <ref>" of the codeo marketplace, nothing when it is not added. A
# missing known_marketplaces.json is a fresh machine.
marketplace_pin() {
    local file="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/known_marketplaces.json"
    [[ -f $file ]] || return 0
    jq -r 'select(.codeo) | "\(.codeo.source.repo // "") \(.codeo.source.ref // "")"' "$file" 2>/dev/null \
        || die "cannot read the marketplaces ($file is not valid JSON)"
}

# pin_label <"repo ref">: how a marketplace pin reads in the output; a pin with no repo (a git or url
# source) is "unknown source".
pin_label() {
    local r=${1%% *} f=${1#* }
    if [[ -z $r ]]; then
        printf 'unknown source'
    elif [[ -n $f ]]; then
        printf '%s@%s' "$r" "$f"
    else
        printf '%s' "$r"
    fi
}

ensure_superpowers() {
    local entry have on id
    entry=$(installed_entry 'superpowers@*' "$scope") || exit 1
    read -r have on id <<<"$entry"
    if [[ -n $have ]]; then
        if [[ $on == false ]]; then
            claude_step "cannot enable superpowers" "$scope" plugin enable "$id" --scope "$scope"
            plugins_changed=1
            say "superpowers enabled ($scope scope)"
            return 0
        fi
        say "superpowers already installed ($scope scope), left alone"
        return 0
    fi
    if [[ $scope == project ]]; then
        claude_step "superpowers is not installed" "$scope" plugin marketplace add obra/superpowers-marketplace --scope project
    else
        claude_step "superpowers is not installed" "$scope" plugin marketplace add obra/superpowers-marketplace
    fi
    claude_step "superpowers is not installed" "$scope" plugin install superpowers@superpowers-marketplace --scope "$scope"
    plugins_changed=1
    say "superpowers installed ($scope scope)"
}

# dropped_installs: prints one line per codeo@codeo entry installed at project or local scope, read from
# the installed list (so call it before the remove, which empties the list), minus this project's own
# entry when a project-scope run, which reinstalls it, unless skip_own is 0 (the failure path, where the
# project was not reinstalled yet). A failing plugin list dies inside the subshell, so
# callers add || exit 1. An entry whose projectPath no longer exists on disk is named like any other.
dropped_installs() {
    local skip_own=${1:-1}
    local list top=""
    list=$(plugin_list_json user) || exit 1
    if [[ $scope == project && $skip_own == 1 ]]; then
        top=$(project_root || true)
    fi
    # kept: codeo entries at project or local scope, except (on a project-scope run) the current project, which
    # the run reinstalls; user-scope entries are not dropped installs.
    printf '%s\n' "$list" | jq -r --arg top "$top" '
        .[] | select(.id == "codeo@codeo" and (.scope == "project" or .scope == "local")
            and (.scope != "project" or $top == "" or .projectPath != $top))
        | "codeo is no longer installed for \(.projectPath) (\(.scope) scope, v\(.version)); its .claude/settings\(if .scope == "local" then ".local" else "" end).json was not changed; "
          + (if .scope == "local" then "run claude plugin install codeo@codeo --scope local there to restore it"
             else "run claude plugin install codeo@codeo --scope project there to restore it" end)'
}

# replace_codeo <old-label> <user-entry>: removes the codeo marketplace (which uninstalls codeo at every
# scope on the machine) and adds it again at $tag, writing only the scope that was asked for. A user-scope
# run adds and installs at user scope; it never runs a project-scope call, so no project's
# .claude/settings.json changes. A project-scope run adds and installs at project scope, and moves a
# user-scope copy to $tag too, because one machine holds one codeo version. The list of installs is read
# before the remove (it empties the list), and every project or local install the remove dropped and this
# run did not reinstall is named afterwards, with the command that restores it. The user entry is a
# "<version> <enabled> <id>" line, empty when user scope had no codeo. The remove and user-scope calls run
# from $HOME, project-scope calls from the project's top level. A failure after the remove leaves codeo
# uninstalled, and says so.
replace_codeo() {
    local old=$1 user_e=$2 out restored= dropped lost line user_on=
    # The list is read first: the remove empties it.
    dropped=$(dropped_installs 1) || exit 1
    lost=$(dropped_installs 0) || exit 1
    # Always from $HOME: inside a git repository, remove rewrites its tracked .claude/settings.json.
    claude_step "cannot remove the codeo marketplace" user plugin marketplace remove codeo
    if [[ $scope == project ]]; then
        if [[ -n $user_e ]]; then
            out=$(claude_at user plugin marketplace add "kbajpai/codeo@$tag" 2>&1) || replace_failed "$out" "$user_e" "$restored" user "$lost"
        fi
        out=$(claude_at project plugin marketplace add "kbajpai/codeo@$tag" --scope project 2>&1) || replace_failed "$out" "$user_e" "$restored" project "$lost"
        out=$(claude_at project plugin install codeo@codeo --scope project 2>&1) || replace_failed "$out" "$user_e" "$restored" project "$lost"
        restored=project
        lost=$dropped # the project is back; only the others are still gone
        if [[ -n $user_e ]]; then
            out=$(claude_at user plugin install codeo@codeo --scope user 2>&1) || replace_failed "$out" "$user_e" "$restored" user "$lost"
        fi
    else
        out=$(claude_at user plugin marketplace add "kbajpai/codeo@$tag" 2>&1) || replace_failed "$out" "$user_e" "$restored" user "$lost"
        out=$(claude_at user plugin install codeo@codeo --scope user 2>&1) || replace_failed "$out" "$user_e" "$restored" user "$lost"
    fi
    plugins_changed=1
    [[ -z $user_e ]] || read -r _ user_on _ <<<"$user_e"
    if [[ $scope == user && $user_on == false ]]; then
        say "codeo $old -> $tag (user scope) (it was disabled; it is enabled now)"
    else
        say "codeo $old -> $tag ($scope scope)"
    fi
    if [[ $scope == project ]]; then
        if [[ -n $user_e ]]; then
            if [[ $user_on == false ]]; then
                say "your user-scope codeo moved to $tag too: one machine holds one codeo version (it was disabled; it is enabled now)"
            else
                say "your user-scope codeo moved to $tag too: one machine holds one codeo version"
            fi
        fi
    fi
    while IFS= read -r line; do
        [[ -z $line ]] || say "$line"
    done <<<"$dropped"
}

# replace_failed <claude output> <user entry> <restored scopes> <failing scope> <dropped lines>: a reinstall failed after
# the remove. With nothing reinstalled yet codeo is gone everywhere, and a project-scope run that wiped a
# user-scope copy says how to bring it back; with a scope already reinstalled, says which has it and which
# does not. The installs still gone are named first (stdout), so the error stays the last line.
replace_failed() {
    local line dropped_line
    line=$(last_line "$1")
    while IFS= read -r dropped_line; do
        [[ -z $dropped_line ]] || say "$dropped_line"
    done <<<"$5"
    if [[ -n $3 ]]; then
        die "codeo $tag is installed at $3 scope but not at $4 scope: $line; run this again with --scope $4"
    elif [[ $scope == project && -n $2 ]]; then
        die "codeo is no longer installed: $line; run this again with --scope project, then once without --scope to restore your user-scope copy"
    fi
    die "codeo is no longer installed: $line; run this again"
}

ensure_codeo() {
    local pin entry have_on user_e old
    pin=$(marketplace_pin) || exit 1
    entry=$(installed_entry codeo@codeo "$scope") || exit 1
    read -r _ have_on _ <<<"$entry"
    # Installed means: the marketplace is pinned at $tag and codeo has an entry at the asked scope.
    # The entry's version string is not compared; a tag whose plugin.json was not bumped is still $tag.
    if [[ $pin == "kbajpai/codeo $tag" && -n $entry ]]; then
        if [[ $have_on == false ]]; then
            claude_step "cannot enable codeo" "$scope" plugin enable codeo@codeo --scope "$scope"
            plugins_changed=1
            say "codeo $tag enabled ($scope scope)"
            return 0
        fi
        say "codeo $tag already installed ($scope scope)"
        return 0
    fi
    # A pin at another ref or another repo is the only reason to replace.
    if [[ -n $pin && $pin != "kbajpai/codeo $tag" ]]; then
        user_e=$(installed_entry codeo@codeo user) || exit 1
        if [[ ${pin%% *} == kbajpai/codeo && -n ${pin#* } ]]; then
            old=${pin#* }
        else
            old=$(pin_label "$pin")
        fi
        replace_codeo "$old" "$user_e"
        return 0
    fi
    # Declares the marketplace at the asked scope, even when it is already known (a no-op then).
    if [[ $scope == project ]]; then
        claude_step "codeo is not installed" "$scope" plugin marketplace add "kbajpai/codeo@$tag" --scope project
    else
        claude_step "codeo is not installed" "$scope" plugin marketplace add "kbajpai/codeo@$tag"
    fi
    claude_step "codeo is not installed" "$scope" plugin install codeo@codeo --scope "$scope"
    plugins_changed=1
    say "codeo $tag installed ($scope scope)"
}

# install_plugins: the plugin half: superpowers, then codeo.
install_plugins() {
    ensure_superpowers
    ensure_codeo
}

# summary: the one closing line, and the restart hint after a plugin change. The CLI part leads when the
# CLI half ran; a --plugin-only run prints exactly what it always did.
summary() {
    local parts="" codeo_v sp_v verb
    if [[ $want_plugins -eq 1 ]]; then
        codeo_v=$(installed_version codeo@codeo "$scope") || exit 1
        sp_v=$(installed_version 'superpowers@*' "$scope") || exit 1
        parts="codeo v$codeo_v, $scope scope, superpowers $sp_v"
    fi
    if [[ $want_cli -eq 1 ]]; then
        parts="codeo command v$cli_version${parts:+, $parts}"
    fi
    if [[ $cli_changed -eq 1 || $plugins_changed -eq 1 ]]; then verb="done"; else verb="nothing changed"; fi
    say "$verb - $parts"
    if [[ $plugins_changed -eq 1 ]]; then
        say "restart any Claude Code sessions already open to load the plugins"
    fi
}

main() {
    [[ $want_plugins -eq 0 ]] || enter_project
    resolve_release
    [[ $skip_note -eq 0 ]] || say "host Claude plugins skipped: claude is not installed (the containers install their own)"
    [[ $want_cli -eq 0 ]] || install_cli
    [[ $want_plugins -eq 0 ]] || install_plugins
    summary
}

main "$@"
