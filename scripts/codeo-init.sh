#!/usr/bin/env bash
# One command to adopt codeo in a project: checks the prerequisites, asks a few questions, installs the
# plugins, writes .codeo/config.json and (optionally) the dev container and sbx sandbox files, then runs
# /codeo:doctor's checks. Run from inside the project's clone.
#
#   codeo-init.sh [--yes] [--codename <name>] [--scope user|project] [--engine claude|agy|both]
#                 [--version vX.Y.Z] [--env none|containers] [--github]
#                 [--suite <name>:<paths,comma-separated>:<build>:<test>]… [--skip-install]
#   A suite is name:paths:build:test: name, paths and the build command are one colon-separated field each, so the
#   build command cannot contain a colon; only the test command (the remainder) may hold colons.
#
# Prerequisite, never created here: the GitHub repository must already exist, the clone must have an `origin`
# remote pointing at it, and gh must be logged in with access to it. codeo-init creates no repository.
# Run alone (curl | bash), it clones its own release (--version, else the newest vX.Y.Z tag of CODEO_PLUGIN_URL,
# default https://github.com/kbajpai/codeo.git) and runs again from the clone; a failed fetch is one
# "init: fail fetch: <reason>" line, exit 1, nothing written. Questions are asked only at a terminal (when piped,
# read from /dev/tty) and only for what a flag did not answer; without a terminal (or with
# --yes) every question takes its default, so CI and scripts run it unattended. Defaults: codename = the
# repository name lower-cased with . _ and spaces as hyphens (pass --codename when nothing valid is left),
# scope = user, version = newest release, env = none, no suites (add them to .codeo/config.json later).
# --skip-install leaves the plugin install to you (it is the one step that touches Claude's own settings).
# Output: one "init: ok|skip|fail <step>" line per step, "init: note: <text>" lines (a private repository, a kept
# seed file, the home checkout's folder name; notes are not steps and do not change the exit status), doctor's lines after them. Exit 0 when every step and
# doctor passed, 1 otherwise, 2 on a usage error. Rerunning is safe: an existing config is kept, apart from
# the --suite entries and the plugin pin the flags add to it (a codename that differs from the config's is ignored
# and said so; a kept config with no codename gets the answer written into it); the container files are written only where absent.
set -uo pipefail
plugin_url=${CODEO_PLUGIN_URL:-https://github.com/${CODEO_PLUGIN_REPO:-kbajpai/codeo}.git}

# Run alone (curl | bash, or the file copied out of the plugin), the script has none of the files it calls: fetch
# the release, then run the same command again from the clone. CODEO_INIT_FETCHED stops a second fetch.
src=${BASH_SOURCE[0]:-}
here=""
[[ -f $src && -r $src ]] && here=$(cd "$(dirname "$src")/.." 2>/dev/null && pwd)
if [[ -z $here || ! -f $here/lib/prompt.sh ]]; then
    fetch_fail() { printf 'init: fail fetch: %s\n' "$1"; exit 1; }
    [[ ${CODEO_INIT_FETCHED:-0} != 1 ]] || fetch_fail "the fetched release has no lib/prompt.sh"
    command -v git >/dev/null || fetch_fail "git is required"
    tag=""
    args=("$@")
    for ((i = 0; i < ${#args[@]}; i++)); do
        case ${args[i]} in
            --codename | --scope | --engine | --version | --env | --suite)
                [[ -n ${args[i + 1]:-} ]] || { echo "usage: codeo-init.sh [--yes] [--codename <name>] [--scope user|project] [--engine claude|agy|both] [--version vX.Y.Z] [--env none|containers] [--github] [--suite name:paths:build:test]... [--skip-install]" >&2; exit 2; }
                [[ ${args[i]} != --version ]] || { tag=${args[i + 1]}; [[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "init: --version must look like v1.2.3" >&2; exit 2; }; }
                i=$((i + 1))
                ;;
        esac
    done
    init_tok=""
    case ${CODEO_NO_GH_AUTH:-0} in
        0)
            for _n in GH_TOKEN GITHUB_TOKEN; do
                _v=${!_n:-}
                _v=${_v#"${_v%%[![:space:]]*}"}
                _v=${_v%"${_v##*[![:space:]]}"}
                [[ -n $_v ]] || continue
                case $_v in *[!A-Za-z0-9_.~+/=-]*) printf 'init: %s is not a valid token and is ignored\n' "$_n" >&2; continue ;; esac
                init_tok=$_v
                break
            done
            if [[ -z $init_tok ]] && command -v gh >/dev/null 2>&1; then
                _t=""
                if command -v timeout >/dev/null 2>&1; then _t=timeout; elif command -v gtimeout >/dev/null 2>&1; then _t=gtimeout; fi
                if [[ -n $_t ]]; then
                    _v=$("$_t" 10 gh auth token --hostname github.com 2>/dev/null </dev/null) || _v=""
                else
                    _v=$(gh auth token --hostname github.com 2>/dev/null </dev/null) || _v=""
                fi
                _v=${_v#"${_v%%[![:space:]]*}"}
                _v=${_v%"${_v##*[![:space:]]}"}
                if [[ -n $_v ]]; then
                    case $_v in
                        *[!A-Za-z0-9_.~+/=-]*) printf 'init: gh auth token --hostname github.com gave an invalid token and it is ignored\n' >&2 ;;
                        *) init_tok=$_v ;;
                    esac
                fi
            fi
            ;;
    esac
    init_git() {
        if [[ -z $init_tok ]]; then
            git "$@"
            return
        fi
        (
            local _i=${GIT_CONFIG_COUNT:-0} _h='!f() { echo username=x-access-token; echo "password=$GH_TOKEN"; }; f'
            case $_i in "" | *[!0-9]*) _i=0 ;; esac
            if command -v gh >/dev/null 2>&1; then _h='!gh auth git-credential'; fi
            export GIT_TERMINAL_PROMPT=0 GH_TOKEN="$init_tok"
            export "GIT_CONFIG_KEY_$_i=credential.https://github.com.helper"
            export "GIT_CONFIG_VALUE_$_i="
            export "GIT_CONFIG_KEY_$((_i + 1))=credential.https://github.com.helper"
            export "GIT_CONFIG_VALUE_$((_i + 1))=$_h"
            export "GIT_CONFIG_COUNT=$((_i + 2))"
            git "$@"
        )
    }
    if [[ -z $tag ]]; then
        tag=$(init_git ls-remote --tags --refs "$plugin_url" 'v*' 2>/dev/null | sed 's|.*refs/tags/||' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1)
        [[ -n $tag ]] || fetch_fail "no release (vX.Y.Z tag) found at $plugin_url"
    fi
    tmp=$(mktemp -d 2>/dev/null) || fetch_fail "cannot create a temporary directory"
    init_git clone -q --depth 1 --branch "$tag" "$plugin_url" "$tmp" >/dev/null 2>&1 || { rm -rf "$tmp"; fetch_fail "cannot clone $tag from $plugin_url"; }
    [[ -f $tmp/scripts/codeo-init.sh ]] || { rm -rf "$tmp"; fetch_fail "$tag has no scripts/codeo-init.sh"; }
    # The clone in $tmp is left in place on purpose: the script runs from it, and the OS cleans the temp directory.
    export CODEO_INIT_FETCHED=1
    exec bash "$tmp/scripts/codeo-init.sh" "$@"
fi
source "$here/lib/prompt.sh"
source "$here/lib/codename.sh"
# shellcheck source=../lib/ui.sh
source "$here/lib/ui.sh"

trap 'ui_cleanup' EXIT
trap 'ui_cleanup; exit 130' INT
trap 'ui_cleanup; exit 143' TERM
init_t0=$SECONDS

usage() {
    echo "usage: codeo-init.sh [--yes] [--codename <name>] [--scope user|project] [--engine claude|agy|both] [--version vX.Y.Z] [--env none|containers] [--github] [--suite name:paths:build:test]... [--skip-install]" >&2
    echo "a suite is name:paths:build:test; the build command cannot contain a colon (only the test command may)" >&2
    exit 2
}

codename="" scope="" engine="" version="" env="" skip_install=0 github=0
suites=()
while [[ $# -gt 0 ]]; do
    case $1 in
        --yes) export CODEO_ASSUME_YES=1 ;;
        --skip-install) skip_install=1 ;;
        --github) github=1 ;;
        --codename | --scope | --engine | --version | --env | --suite)
            [[ -n ${2:-} ]] || usage
            case $1 in
                --codename) codename=$2 ;;
                --scope) scope=$2 ;;
                --engine) engine=$2 ;;
                --version) [[ $2 =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "init: --version must look like v1.2.3" >&2; exit 2; }; version=$2 ;;
                --env) env=$2 ;;
                --suite) suites+=("$2") ;;
            esac
            shift
            ;;
        *) usage ;;
    esac
    shift
done
[[ -z $scope || $scope == user || $scope == project ]] || usage
[[ -z $engine || $engine == claude || $engine == agy || $engine == both ]] || usage
[[ -z $env || $env == none || $env == containers ]] || usage
if [[ $engine == agy && $scope == project ]]; then
    echo "init: --scope project is for claude, not --engine agy" >&2
    exit 2
fi

failed=0
base_unset=0
say() { ui_spin_stop; printf 'init: %s %s\n' "$1" "$2"; [[ $1 != fail ]] || failed=1; }
stop() {
    if [[ -n "${_ui_step_tag:-}" ]]; then ui_step_fail "$_ui_step_tag" "$1"; else ui_spin_stop; fi
    say fail "$1"
    exit 1
}

# 1. The prerequisites: a clone of an existing GitHub repository.
ui_step_start "[1/6] preflight" "checking git, gh, and repository access..."
root=$(git rev-parse --show-toplevel 2>/dev/null) || stop "preflight: not inside a git clone; clone your GitHub repository first (codeo does not create it)"
cd "$root" || exit 1
url=$(git remote get-url origin 2>/dev/null) || stop "preflight: this clone has no origin remote; the repository must exist on GitHub first (codeo does not create it)"
path=${url%.git}; path=${path%/}
repo=${path##*[/:]}; rest=${path%[/:]*}; owner=${rest##*[/:]}
[[ -n $owner && -n $repo && $rest != "$path" ]] || stop "preflight: cannot read owner/name from origin '$url'"
command -v jq >/dev/null || stop "preflight: jq is required"
command -v gh >/dev/null || stop "preflight: gh is required (https://cli.github.com)"
gh auth status >/dev/null 2>&1 || stop "preflight: gh is not logged in; run gh auth login"
repo_info=$(gh api "repos/$owner/$repo" --jq '"\(.private) \(.visibility // "")"' 2>/dev/null) || stop "preflight: gh cannot see $owner/$repo; it must already exist and you need access (codeo does not create it)"
ui_step_done "[1/6] preflight" "$owner/$repo accessible"
say ok "preflight: $owner/$repo exists and gh can see it"
if [[ $repo_info == true* || $repo_info == *" private" ]]; then
    echo "init: note: $owner/$repo is private; sign in with gh auth login (or set GH_TOKEN) so codeo and containers can fetch it"
fi
if [[ -e .codeo/config.json ]]; then
    cfg_err=$(codeo_config_shape_error .codeo/config.json) || stop "config: .codeo/config.json $cfg_err"
    cfg_err=$(codeo_pin_repo_error .codeo/config.json) || stop "config: $cfg_err"
fi

# 2. Questions.
# The default codename is the repository name made to fit the codename rule (lower case, . _ and spaces as
# hyphens, no repeated or edge hyphens, a letter first, at most 30 characters); empty when nothing valid is left.
# A kept config decides it first: its codename, else the name its repo.name derives, else the origin's repository name.
kept_codename=
default_codename=
if [[ -e .codeo/config.json ]]; then
    kept_codename=$(jq -r '.codename // empty | tostring' .codeo/config.json 2>/dev/null || true)
    default_codename=$kept_codename
    [[ -n $default_codename ]] || default_codename=$(codeo_derive_codename "$(jq -r '(.repo | objects | .name) // empty | tostring' .codeo/config.json 2>/dev/null || true)" || true)
fi
[[ -n $default_codename ]] || default_codename=$(codeo_derive_codename "$repo" || true)
codename_word=answer
[[ -n $codename ]] || codeo_interactive || codename_word=derived
codeo_ask codename "Codename (names containers, images and volumes)" "$default_codename"
agy_only_install=0
if [[ $engine == agy ]]; then
    agy_only_install=1
elif [[ -z $engine && -z $scope ]]; then
    if [[ ${CODEO_HOST_MODE:-} == agy ]] || { command -v agy >/dev/null 2>&1 && ! command -v claude >/dev/null 2>&1; }; then
        agy_only_install=1
    fi
fi
if ((agy_only_install)); then
    scope=user
else
    codeo_ask scope "Install the plugins for the user or just this project (user|project)" user
fi
codeo_ask env "Dev container and sbx sandbox files (none|containers)" none
[[ $scope == user || $scope == project ]] || stop "answer: scope must be user or project"
[[ $env == none || $env == containers ]] || stop "answer: env must be none or containers"
if [[ ( $env == containers || $github == 1 ) && -e .codeo/config.json ]]; then
    cfg_err=$(codeo_base_error .codeo/config.json) || stop "config: $cfg_err"
    [[ $env != containers ]] || { cfg_err=$(codeo_containers_error .codeo/config.json) || stop "config: $cfg_err"; }
fi
[[ -n $codename ]] || stop "answer: cannot derive a codename from '$repo'; pass --codename <name>"
# A kept codename is the one in force (step 4 says so when the answer differs), so only a codename about to be written is checked.
if [[ -z $kept_codename ]]; then
    cfg_err=$(codeo_codename_error "$codename") || stop "answer: $cfg_err"
fi
if [[ ${#suites[@]} == 0 ]] && codeo_interactive; then
    while codeo_confirm "Add a test suite" n; do
        s_name="" s_paths="" s_build="" s_test=""
        codeo_ask s_name "  name" ""; codeo_ask s_paths "  paths that trigger it (comma-separated globs)" "**"
        codeo_ask s_build "  build command" "true"; codeo_ask s_test "  test command" ""
        [[ -n $s_name && -n $s_test ]] && suites+=("$s_name:$s_paths:$s_build:$s_test") || echo "init: a suite needs a name and a test command; skipped" >&2
    done
fi

# 3. Install the plugins.
ui_step_start "[2/6] install" "installing plugins..."
if ((skip_install)); then
    ui_step_done "[2/6] install" "skipped (--skip-install)"
    say skip "install: --skip-install"
else
    args=(--plugin-only)
    ((agy_only_install)) || args+=(--scope "$scope")
    [[ -z $engine ]] || args+=(--engine "$engine")
    [[ -z $version ]] || args+=(--version "$version")
    install_err=$(mktemp "${TMPDIR:-/tmp}/codeo-init.err.XXXXXX") || stop "install: cannot create a temporary file"
    if CODEO_PROGRESS=0 bash "$here/install.sh" "${args[@]}" >/dev/null 2>"$install_err"; then
        if ((agy_only_install)); then
            ui_step_done "[2/6] install" "plugins installed (agy)"
            say ok "install: plugins (agy)"
        elif [[ -n $engine ]]; then
            ui_step_done "[2/6] install" "plugins installed ($scope, engine $engine)"
            say ok "install: plugins ($scope, engine $engine)"
        else
            ui_step_done "[2/6] install" "plugins installed ($scope)"
            say ok "install: plugins ($scope)"
        fi
    else
        inst_tail=$(tail -n 1 "$install_err")
        ui_step_fail "[2/6] install" "$inst_tail"
        say fail "install: $inst_tail"
    fi
    rm -f "$install_err"
fi

# 4. The config.
ui_step_start "[3/6] config" "configuring .codeo/config.json..."
if [[ -e .codeo/config.json ]]; then
    kept_codename=$(jq -r '.codename // empty' .codeo/config.json 2>/dev/null || true)
    codename_write_fail=0
    if [[ -z $kept_codename ]]; then
        if jq --arg c "$codename" '.codename = $c' .codeo/config.json >.codeo/config.json.new && mv .codeo/config.json.new .codeo/config.json; then
            ui_step_done "[3/6] config" "wrote codename '$codename' into kept config"
        else
            rm -f .codeo/config.json.new
            codename_write_fail=1
            ui_step_fail "[3/6] config" "cannot write codename '$codename'"
        fi
    else
        ui_step_done "[3/6] config" "existing config kept"
    fi
    say skip "config: .codeo/config.json exists and is kept"
    if [[ -n $kept_codename && $kept_codename != "$codename" ]]; then
        say skip "codename: .codeo/config.json already names '$kept_codename'; $([[ $codename_word == derived ]] && echo "the derived codename" || echo "the answer") '$codename' is ignored"
    fi
    if [[ -z $kept_codename ]]; then
        if ((codename_write_fail == 0)); then
            say ok "config: wrote codename '$codename' into the kept .codeo/config.json"
        else
            say fail "config: cannot write codename '$codename' into the kept .codeo/config.json"
        fi
    fi
elif setup_err=$(bash "$here/scripts/setup.sh" --codename "$codename" 2>&1 >/dev/null); then
    if [[ $(jq -r .baseBranch .codeo/config.json 2>/dev/null) == TODO-set-me ]]; then
        ui_step_fail "[3/6] config" "baseBranch is TODO-set-me"
        say fail "config: baseBranch is TODO-set-me (the clone has no origin/HEAD: set baseBranch in .codeo/config.json)"
        base_unset=1
    else
        ui_step_done "[3/6] config" ".codeo/config.json written"
        say ok "config: .codeo/config.json written"
    fi
else
    setup_tail=$(printf '%s' "$setup_err" | tail -n 1)
    ui_step_fail "[3/6] config" "setup.sh failed"
    say fail "config: scripts/setup.sh failed: $setup_tail; run it directly to see more"
fi

# 5. Suites and the plugin pin, into the config. A suite is name:paths:build:test (the build command
#    cannot hold a colon, the test command may: name, paths and build are one colon-separated field each and the
#    test command is the remainder).
ui_step_start "[4/6] suites" "configuring suites and plugin pin..."
step4_fail=0
if [[ -f .codeo/config.json ]]; then
    for s in ${suites[@]+"${suites[@]}"}; do
        IFS=: read -r n p b t <<<"$s"
        if [[ -z $n || -z $t ]]; then step4_fail=1; say fail "suite: '$s' is not name:paths:build:test"; continue; fi
        if jq -e --arg n "$n" '.suites | any(.name == $n)' .codeo/config.json >/dev/null; then say skip "suite: $n exists"; continue; fi
        if jq --arg n "$n" --arg p "$p" --arg b "${b:-true}" --arg t "$t" \
            '.suites += [{name:$n, paths:($p | split(",")), build:$b, test:$t, parallel:false}]' .codeo/config.json >.codeo/config.json.new \
            && mv .codeo/config.json.new .codeo/config.json; then
            say ok "suite: $n"
        else
            rm -f .codeo/config.json.new
            step4_fail=1
            say fail "suite: $n: could not write .codeo/config.json"
        fi
    done
    pin_missing=$(codeo_pin_missing .codeo/config.json)
    if [[ -n $pin_missing ]]; then
        ui_spin_start "[4/6] suites  resolving plugin pin..."
        pin=
        if [[ $pin_missing == *ref* ]]; then
            pin=$version
            [[ -n $pin ]] || pin=$(codeo_latest_release "$(codeo_pin_url .codeo/config.json)" || true)
        fi
        if [[ $pin_missing == *ref* && -z $pin ]]; then
            step4_fail=1
            say fail "config: no codeo release found to pin; set plugin.repo and plugin.ref in .codeo/config.json"
        else
            pin_repo=
            [[ $pin_missing != *repo* ]] || pin_repo=${CODEO_PLUGIN_REPO:-kbajpai/codeo}
            # plugin.sha is recorded beside the plugin.ref written here (and only then), from the repo the pin names.
            pin_sha=
            if [[ -n $pin ]]; then
                pin_sha=$(codeo_pin_sha "${pin_repo:-$(jq -r '(.plugin | objects | .repo) // ""' .codeo/config.json 2>/dev/null || true)}" "$pin" 2>/dev/null) || {
                    ui_spin_stop
                    echo "init: note: could not resolve plugin.sha for $pin, so plugin.ref is written alone; add plugin.sha to .codeo/config.json to pin the commit"
                }
            fi
            if codeo_pin_fill .codeo/config.json "$pin_repo" "$pin" "$pin_sha"; then
                if [[ -n $pin ]]; then
                    if [[ $env == containers ]]; then
                        say ok "config: plugin pin $pin (the container installs it)"
                    else
                        say ok "config: plugin pin $pin"
                    fi
                else
                    if [[ $env == containers ]]; then
                        say ok "config: plugin.repo $pin_repo (the container installs it)"
                    else
                        say ok "config: plugin.repo $pin_repo"
                    fi
                fi
            else
                step4_fail=1
                say fail "config: cannot write the plugin pin into .codeo/config.json"
            fi
        fi
    fi
fi
if ((step4_fail)); then
    ui_step_fail "[4/6] suites" "failed"
else
    ui_step_done "[4/6] suites" "configured"
fi

# 6. Containers.
ui_step_start "[5/6] containers" "rendering container files..."
if [[ $env == containers && -f .codeo/config.json && $base_unset == 0 ]]; then
    cont_err=$(mktemp "${TMPDIR:-/tmp}/codeo-init-cont.err.XXXXXX") || cont_err=""
    cont_rc=0
    if [[ -n $cont_err ]]; then
        cont_out=$(bash "$here/scripts/containers.sh" 2>"$cont_err") || cont_rc=$?
    else
        cont_out=$(bash "$here/scripts/containers.sh") || cont_rc=$?
    fi
    if ((cont_rc == 0)); then
        n_wrote=$(printf '%s\n' "$cont_out" | grep -c '^containers: wrote ' || true)
        n_kept=$(printf '%s\n' "$cont_out" | grep -c '^containers: skip ' || true)
        if ((n_wrote == 0)); then
            ui_step_done "[5/6] containers" "$n_kept kept, none written"
            [[ -z $cont_err || ! -s $cont_err ]] || cat "$cont_err" >&2
            say skip "containers: $n_kept kept, none written"
        else
            ui_step_done "[5/6] containers" "$n_wrote written, $n_kept kept"
            [[ -z $cont_err || ! -s $cont_err ]] || cat "$cont_err" >&2
            say ok "containers: $n_wrote written, $n_kept kept"
        fi
        (( $(codeo_kept_seeds "$cont_out") == 0 )) || echo "init: note: $(codeo_kept_seeds_note)"
        home_cn=$(jq -r '.codename // empty' .codeo/config.json 2>/dev/null || true)
        [[ -z $home_cn ]] || codeo_home_lines "$home_cn" "$root" | sed 's/^/init: note: /'
    else
        ui_step_fail "[5/6] containers" "scripts/containers.sh failed"
        [[ -z $cont_err || ! -s $cont_err ]] || cat "$cont_err" >&2
        say fail "containers: scripts/containers.sh failed"
    fi
    [[ -z $cont_err ]] || rm -f "$cont_err"
elif [[ $base_unset == 1 ]]; then
    ui_step_done "[5/6] containers" "skipped (baseBranch unset)"
    say skip "containers: baseBranch is not set"
else
    ui_step_done "[5/6] containers" "skipped (env is none)"
    say skip "containers: env is none"
fi

# 6b. GitHub templates (only when --github is requested).
if ((github)); then
    if [[ -f .codeo/config.json && $base_unset == 0 ]]; then
        gh_err=$(mktemp "${TMPDIR:-/tmp}/codeo-init-gh.err.XXXXXX") || gh_err=""
        gh_rc=0
        if [[ -n $gh_err ]]; then
            gh_out=$(bash "$here/scripts/setup.sh" --github 2>"$gh_err") || gh_rc=$?
        else
            gh_out=$(bash "$here/scripts/setup.sh" --github) || gh_rc=$?
        fi
        if ((gh_rc == 0)); then
            n_gh_wrote=$(printf '%s\n' "$gh_out" | grep -c '^codeo: github: wrote ' || true)
            n_gh_kept=$(printf '%s\n' "$gh_out" | grep -c '^codeo: github: skip ' || true)
            [[ -z $gh_err || ! -s $gh_err ]] || cat "$gh_err" >&2
            if ((n_gh_wrote == 0)); then
                say skip "github: $n_gh_kept kept, none written"
            else
                say ok "github: $n_gh_wrote written, $n_gh_kept kept"
            fi
        else
            [[ -z $gh_err || ! -s $gh_err ]] || cat "$gh_err" >&2
            say fail "github: scripts/setup.sh --github failed"
        fi
        [[ -z $gh_err ]] || rm -f "$gh_err"
    elif [[ $base_unset == 1 ]]; then
        say skip "github: baseBranch is not set"
    else
        say skip "github: config.json missing"
    fi
fi

# 7. Doctor.
if [[ -f .codeo/config.json ]]; then
    _ui_step_t=$SECONDS
    _ui_step_tag="[6/6] doctor"
    _ui_step_msg="running doctor checks..."
    if [[ "${CODEO_PROGRESS:-}" == 1 ]] && ! ui_is_tty; then
        printf '  %s  %s\n' "$_ui_step_tag" "$_ui_step_msg" >&2 2>/dev/null || true
    fi
    doc_rc=0
    CODEO_PROGRESS=0 bash "$here/scripts/doctor.sh" || doc_rc=$?
    if ((doc_rc == 0)); then
        ui_step_done "[6/6] doctor" "passed"
    else
        failed=1
        ui_step_fail "[6/6] doctor" "checks failed (fix above and re-run /codeo:doctor)"
    fi
else
    _ui_step_t=$SECONDS
    ui_step_done "[6/6] doctor" "skipped"
fi
if ((failed)); then
    ui_done_summary "$((SECONDS - init_t0))" "fix the failures above and re-run codeo-init.sh"
elif [[ $env == containers ]]; then
    ui_done_summary "$((SECONDS - init_t0))" "commit .codeo/ and .devcontainer/, then run codeo home"
else
    ui_done_summary "$((SECONDS - init_t0))" "commit .codeo/config.json and run /codeo:doctor"
fi
exit "$failed"
