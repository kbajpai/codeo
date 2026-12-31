#!/usr/bin/env bash
# Guards .devcontainer/codeo-container.sh, the host-side script that starts a codeo dev container
# without VS Code. Each case is a function named in the final cases=( ... ) array; add a case by
# writing a function and listing it. The script runs with PATH holding only a stub docker (so it can
# use nothing but shell builtins, docker and, in the git cases, git, uname and xcode-select stubs), against a scratch directory that logs every docker call.
# It checks the usage errors, the Docker-not-available line, the exact docker calls of home, issue and
# shell (fresh, re-run, stopped, --rebuild keeping the volumes, a failed clone as one line, a local
# CODEO_CONTEXT build), the git identity passed to the start script only, the validation of issue
# numbers and branches and of shell targets, that the script is committed executable with a bash
# shebang, and a portability scan that fails on bash 4 and GNU-only constructs (macOS has bash 3.2
# and BSD tools). CM_SCRIPT=<file> points the portability scan at another copy of the script.
#
#   bash tests/cmd-mode.test.sh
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
script="$repo/.devcontainer/codeo-container.sh"
# shellcheck source=portable-helpers.sh
source "$repo/tests/portable-helpers.sh"
bash_abs=$(command -v bash)

failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# cm_setup <name>: a scratch directory cm_dir with a stub docker in bin/ that logs each call to calls.
# The stub answers from STUB_INFO_RC, STUB_IMAGE, STUB_CLONE, STUB_CLONE_RC and the state, image and
# clone files; it uses builtins only, since PATH holds nothing else.
cm_setup() {
    cm_dir="$scratch/$1"
    cm_git_bin=""
    CM_CODE=""
    mkdir -p "$cm_dir/bin"
    : >"$cm_dir/calls"
    : >"$cm_dir/all"
    : >"$cm_dir/track"
    echo missing >"$cm_dir/state"
    cat >"$cm_dir/bin/docker" <<'STUB'
#!/bin/bash
d=${0%/bin/docker}
# The host record check (see host-launch.test.sh) is not part of what these cases count: a record is present.
case "$*" in *"test -s"*) exit 0 ;; esac
echo "$*" >>"$d/calls"
echo "$*" >>"$d/all"
state=$(<"$d/state")
case "$1" in
    info)
        [[ -z "${STUB_INFO_ERR:-}" ]] || { echo "$STUB_INFO_ERR" >&2; exit 1; }
        exit "${STUB_INFO_RC:-0}" ;;
    inspect)
        case "$*" in
            *devcontainer.metadata*) if [[ -n "${STUB_META+x}" ]]; then echo "$STUB_META"; else echo "[]"; fi; exit 0 ;;
            *codeo.owner*) echo "${STUB_OWNER-tester}"; exit 0 ;;
            *codeo.repo*) echo "${STUB_REPO-kbajpai/codeo}"; exit 0 ;;
        esac
        case "$state" in
            missing) exit 1 ;;
            running) echo true ;;
            *) echo false ;;
        esac
        ;;
    image)
        case "$*" in
            *" --format "*)
                case "$*" in
                    *codeo.dockerfile.sha256*) echo "${STUB_LABEL_SHA:-}" ;;
                    *codeo.owner*) echo "${STUB_IMAGE_OWNER-tester}" ;;
                    *codeo.repo*) echo "${STUB_IMAGE_REPO-kbajpai/codeo}" ;;
                    *codeo.ref*) echo "${STUB_LABEL_REF:-}" ;;
                esac
                exit 0 ;;
        esac
        [[ -e "$d/image" || "${STUB_IMAGE:-}" == present ]] || exit 1 ;;
    build)
        case "$*" in
            *" -o type=local,dest="*)
                # The export of a remote context: it reads the Dockerfile on stdin and fills dest from remote-dockerfile.
                IFS= read -r -d "" stdin_text || true
                printf "%s" "$stdin_text" >"$d/export-stdin"
                [[ -z "${STUB_EXPORT_RC:-}" ]] || exit "$STUB_EXPORT_RC"
                all=$*
                dest=${all##*dest=}
                dest=${dest%% *}
                if [[ -e "$d/remote-dockerfile" ]]; then
                    IFS= read -r -d "" body <"$d/remote-dockerfile" || true
                    printf "%s" "$body" >"$dest/Dockerfile"
                elif [[ -z "${STUB_EXPORT_NO_DOCKERFILE:-}" ]]; then
                    printf "FROM scratch\n" >"$dest/Dockerfile"
                fi
                [[ -n "${STUB_EXPORT_NO_DEVCONTAINER:-}" ]] || echo '{}' >"$dest/devcontainer.json"
                exit 0 ;;
            *" -")
                IFS= read -r -d "" _ || true ;;
        esac
        [[ -z "${STUB_BUILD_KILL:-}" ]] || { kill -s "$STUB_BUILD_KILL" "$PPID"; exit 1; }
        [[ -z "${STUB_BUILD_RC:-}" ]] || exit "$STUB_BUILD_RC"
        : >"$d/image" ;;
    volume) case "$2" in inspect) exit 1 ;; esac ;;
    run)
        case "$*" in
            *"--entrypoint jq"*)
                # The label's JSON: jq runs in the image, reading devcontainer.json on stdin.
                [[ -z "${STUB_JQ_RC:-}" ]] || exit "$STUB_JQ_RC"
                all=$*
                wf=${all##*--arg wf }
                wf=${wf%% *}
                echo "[{\"remoteUser\":\"dev\",\"workspaceFolder\":\"$wf\",\"customizations\":{\"vscode\":{\"extensions\":[],\"settings\":{}}}}]"
                exit 0 ;;
        esac
        echo running >"$d/state" ;;
    start) echo running >"$d/state"; [[ -z "${STUB_START_ECHO:-}" ]] || echo "$2" ;;
    rm) echo missing >"$d/state" ;;
    exec)
        case "$*" in
            *" test -d "*) [[ -e "$d/clone" || "${STUB_CLONE:-}" == present ]] || exit 1 ;;
            *" test -f "*) [[ -z "${STUB_NO_SYNC_SCRIPT:-}" ]] || exit 1 ;;
            *home-sync.sh*) echo "home: stub sync"; echo "home: stub sync note" >&2; exit "${STUB_SYNC_RC:-0}" ;;
            *" git clone "*)
                rc=${STUB_CLONE_RC:-0}
                if ((rc == 0)); then : >"$d/clone"; fi
                exit "$rc"
                ;;
            *" branch --show-current"*) echo "${STUB_BRANCH:-}" ;;
            *window-title.sh*) exit "${STUB_TITLE_RC:-0}" ;;
            *" exit-with-7") exit 7 ;;
            *devcontainer-start.sh*)
                echo "devcontainer-start: ready"
                [[ -z "${STUB_START_ERR:-}" ]] || echo "$STUB_START_ERR" >&2
                case "$*" in *codeo-tester-9bba5c53-113*) echo "lock: took the lock for #113 on ${STUB_BRANCH:-}" ;; esac
                ;;
        esac
        ;;
esac
exit 0
STUB
    chmod +x "$cm_dir/bin/docker"
    # The script itself calls these (the record is hashed, the export made in a scratch directory); the stub docker stays builtins only.
    local tool
    for tool in tr sha256sum shasum rm sed od jq; do
        if command -v "$tool" >/dev/null 2>&1; then ln -sf "$(command -v "$tool")" "$cm_dir/bin/$tool"; fi
    done
    # mktemp ignores TMPDIR here, as the stock macOS one does when the stub's environment lacks it.
    # It logs each path it makes to $cm_dir/mktemp-made, so the cleanup checks know where to look.
    printf '#!/bin/bash\nunset TMPDIR\nout=$(%s "$@") || exit $?\necho "$out" >>"%s/mktemp-made"\necho "$out"\n' "$(command -v mktemp)" "$cm_dir" >"$cm_dir/bin/mktemp"
    chmod +x "$cm_dir/bin/mktemp"
    # The directory the stub really makes exports in (TMPDIR is ignored, so not $cm_dir/tmp), probed once.
    local probe
    probe=$("$cm_dir/bin/mktemp" -d)
    cm_mkroot=$(dirname "$probe")
    rm -rf "$probe"
    : >"$cm_dir/mktemp-made"
    # gh answers `api user -q .login` from STUB_LOGIN (the caller's GitHub login); id -un answers STUB_OSUSER.
    printf '#!/bin/bash\n[[ "$1" != auth ]] || exit 1\n[[ -n "${STUB_LOGIN:-}" ]] || exit 1\necho "$STUB_LOGIN"\n' >"$cm_dir/bin/gh"
    printf '#!/bin/bash\necho "${STUB_OSUSER:-tester}"\n' >"$cm_dir/bin/id"
    chmod +x "$cm_dir/bin/gh" "$cm_dir/bin/id"
    mkdir -p "$cm_dir/tmp"
    cat >"$cm_dir/track.sh" <<'TRK'
d=${0%/track.sh}
echo "$*" >>"$d/track"
echo "track $*" >>"$d/all"
[[ "$1" != confirm ]] || exit "${STUB_CONFIRM_RC:-0}"
exit 0
TRK
}

# cm_export_gone <label>: fail unless the stub mktemp made at least one export directory and none of them is left.
cm_export_gone() {
    local made=() path left=''
    if [[ -f "$cm_dir/mktemp-made" ]]; then
        while IFS= read -r path; do made+=("$path"); done <"$cm_dir/mktemp-made"
    fi
    ((${#made[@]} > 0)) || fail "$1: no export directory was made, so nothing was checked"
    for path in "${made[@]}"; do
        if [[ -e "$path" ]]; then left="$left $path"; rm -rf "$path"; fi
    done
    [[ -z "$left" ]] || fail "$1: the export directory was left behind:$left"
}

# cm_run <args...>: run the script with only the stub on PATH; sets cm_rc, cm_out, cm_err.
cm_run() {
    cm_rc=0
    export STUB_LOGIN=tester
    # Per-case settings: cm_git_bin (a directory with git, put on PATH after bin/), CM_GIT_NAME and
    # CM_GIT_EMAIL (the host's GIT_AUTHOR_*), CM_CONTEXT (the host's CODEO_CONTEXT).
    [[ -e "$cm_dir/gitconfig" ]] || : >"$cm_dir/gitconfig"
    # The script runs from a copy in s/, so no Dockerfile sits beside it unless a case creates one there.
    mkdir -p "$cm_dir/s"
    cp "$script" "$cm_dir/s/codeo-container.sh"
    env -u GIT_SSH -u GIT_AUTHOR_NAME -u GIT_AUTHOR_EMAIL -u CODEO_CONTEXT -u CODEO_CHECKOUT -u CODEO_REPO_URL -u GIT_SSH_COMMAND -u GIT_TERMINAL_PROMPT -u SSH_CONNECTION -u CODEO_SSH_HOST -u CODEO_CODE -u CODEO_HOME_SYNC -u CODEO_HOME_SYNC_TIMEOUT -u CODEO_HOST_MODE -u CODEO_SERVE_HOME -u CODEO_HOME -u XDG_DATA_HOME ${CM_HOST_MODE+CODEO_HOST_MODE="$CM_HOST_MODE"} ${CM_SERVE_HOME:+CODEO_SERVE_HOME="$CM_SERVE_HOME"} ${CM_CODEO_HOME:+CODEO_HOME="$CM_CODEO_HOME"} ${CM_HOME_SYNC+CODEO_HOME_SYNC="$CM_HOME_SYNC"} ${CM_HOME_SYNC_TIMEOUT+CODEO_HOME_SYNC_TIMEOUT="$CM_HOME_SYNC_TIMEOUT"} ${CM_CODE:+CODEO_CODE="$CM_CODE"} ${CM_SSH_CONN:+SSH_CONNECTION="$CM_SSH_CONN"} ${CM_SSH_HOST:+CODEO_SSH_HOST="$CM_SSH_HOST"} TMPDIR="$cm_dir/tmp" GIT_ALLOW_PROTOCOL=file GIT_CONFIG_NOSYSTEM=1 ${CM_REPO:+CODEO_REPO_URL="$CM_REPO"} ${CM_SSH:+GIT_SSH_COMMAND="$CM_SSH"} ${CM_GIT_SSH:+GIT_SSH="$CM_GIT_SSH"} \
        CODEO_TRACK="${CM_TRACK-$cm_dir/track.sh}" PATH="$cm_dir/bin${cm_git_bin:+:$cm_git_bin}" HOME="$cm_dir" GIT_CONFIG_GLOBAL="$cm_dir/gitconfig" \
        ${CM_GIT_NAME:+GIT_AUTHOR_NAME="$CM_GIT_NAME"} ${CM_GIT_EMAIL:+GIT_AUTHOR_EMAIL="$CM_GIT_EMAIL"} \
        ${CM_CONTEXT:+CODEO_CONTEXT="$CM_CONTEXT"} ${CM_CHECKOUT:+CODEO_CHECKOUT="$CM_CHECKOUT"} \
        "$bash_abs" "$cm_dir/s/codeo-container.sh" "$@" >"$cm_dir/out" 2>"$cm_dir/err" || cm_rc=$?
    cm_out=$(<"$cm_dir/out")
    cm_err=$(<"$cm_dir/err")
}

# cm_with_git: put a directory holding only a symlink to the real git on PATH for later cm_run calls.
cm_with_git() {
    mkdir -p "$cm_dir/gitbin"
    ln -sf "$(command -v git)" "$cm_dir/gitbin/git"
    cm_git_bin="$cm_dir/gitbin"
}

# cm_calls: the docker calls the stub logged, one per line.
# A directory under cm_mkroot counts only when a space or the line's end follows it, so $scratch (followed by /) stays.
cm_calls() { sed -e "s#$cm_dir/tmp/[A-Za-z0-9._]*#TMPDIR#g" -e "s#$cm_mkroot/tmp\.[A-Za-z0-9._]* #TMPDIR #g" -e "s#$cm_mkroot/tmp\.[A-Za-z0-9._]*\$#TMPDIR#" "$cm_dir/calls"; }

# cm_sha <file>: the SHA-256 of the file with CRs removed, as the record holds it.
cm_sha() { tr -d "\r" <"$1" >"$scratch/sha-in"; sha256_of "$scratch/sha-in"; }

# cm_labels <Dockerfile> <ref>: the --label arguments docker build is expected to get.
cm_labels() { echo "--label codeo.dockerfile.sha256=$(cm_sha "$1") --label codeo.ref=$2 --label codeo.owner=tester --label codeo.repo=kbajpai/codeo"; }

url=https://github.com/kbajpai/codeo.git
l_info='info'
l_inspect='inspect --format {{.State.Running}} codeo-tester-9bba5c53-home'
l_legacy='inspect --format {{.State.Running}} codeo-tester-home
ps -a --format {{.Names}}
inspect --format {{.State.Running}} codeo-home'
l_ps='ps -a --format {{.Names}}'
l_gate='inspect --format {{index .Config.Labels "codeo.owner"}} codeo-tester-9bba5c53-home
inspect --format {{index .Config.Labels "codeo.repo"}} codeo-tester-9bba5c53-home'
l_image="image inspect codeo-dev:codeo-tester-9bba5c53-home"
l_export="build -f- -o type=local,dest=TMPDIR $url#main:.devcontainer"
def_sha=$(sha256_text $'FROM scratch\n')
l_build="build -t codeo-dev:codeo-tester-9bba5c53-home --label codeo.dockerfile.sha256=$def_sha --label codeo.ref=unknown --label codeo.owner=tester --label codeo.repo=kbajpai/codeo TMPDIR"
l_meta='build -t codeo-dev:codeo-tester-9bba5c53-home --label devcontainer.metadata=[{"workspaceFolder":"/workspaces/codeo-home","customizations":{"vscode":{"extensions":[],"settings":{}}},"postAttachCommand":"bash .devcontainer/scripts/window-title.sh || true"}] -'
l_iown='image inspect --format {{index .Config.Labels "codeo.owner"}} codeo-dev:codeo-tester-9bba5c53-home'
l_irepo='image inspect --format {{index .Config.Labels "codeo.repo"}} codeo-dev:codeo-tester-9bba5c53-home'
l_lsha='image inspect --format {{index .Config.Labels "codeo.dockerfile.sha256"}} codeo-dev:codeo-tester-9bba5c53-home'
l_lref='image inspect --format {{index .Config.Labels "codeo.ref"}} codeo-dev:codeo-tester-9bba5c53-home'
l_vol='volume inspect codeo-tester-9bba5c53-home
volume ls --format {{.Name}}
volume create --label codeo.owner=tester --label codeo.repo=kbajpai/codeo --label codeo.branch=main codeo-tester-9bba5c53-home
volume inspect codeo-gh-tester-9bba5c53
volume ls --format {{.Name}}
volume create --label codeo.owner=tester --label codeo.kind=credentials codeo-gh-tester-9bba5c53
volume inspect codeo-home-git-tester-9bba5c53
volume ls --format {{.Name}}
volume create --label codeo.owner=tester --label codeo.kind=credentials codeo-home-git-tester-9bba5c53
volume inspect codeo-home-gemini-tester-9bba5c53
volume ls --format {{.Name}}
volume create --label codeo.owner=tester --label codeo.kind=credentials codeo-home-gemini-tester-9bba5c53'
l_run='run -d --init --name codeo-tester-9bba5c53-home --hostname codeo-tester-9bba5c53-home --memory=4g -v codeo-serve-tester-9bba5c53:/home/dev/.config/codeo-serve:ro --add-host=host.docker.internal:host-gateway --label codeo.owner=tester --label codeo.repo=kbajpai/codeo --label codeo.kind=home -v codeo-tester-9bba5c53-home:/workspaces -v codeo-gh-tester-9bba5c53:/home/dev/.config/gh -v codeo-home-git-tester-9bba5c53:/home/dev/.config/git -v codeo-home-gemini-tester-9bba5c53:/home/dev/.gemini -e GIT_CONFIG_GLOBAL=/home/dev/.config/git/config -e CLAUDE_CONFIG_DIR=/workspaces/.claude -e CODEO_CMD_MODE=1 -e CODEO_IMAGE_DOCKERFILE_SHA256= -e CODEO_IMAGE_REF= codeo-dev:codeo-tester-9bba5c53-home sleep infinity'
l_chown='exec -u root codeo-tester-9bba5c53-home chown dev:dev /workspaces /home/dev/.gemini'
l_test='exec codeo-tester-9bba5c53-home test -d /workspaces/codeo-home/.git'
l_clone="exec codeo-tester-9bba5c53-home git clone --branch main $url /workspaces/codeo-home"
l_start='exec -w /workspaces/codeo-home codeo-tester-9bba5c53-home bash .devcontainer/scripts/devcontainer-start.sh'

# The home sync: the script check and the sync itself, as the script runs them in the home clone.
l_tf='exec codeo-tester-9bba5c53-home test -f /workspaces/codeo-home/.devcontainer/scripts/home-sync.sh'
l_syncnp='exec -w /workspaces/codeo-home codeo-tester-9bba5c53-home bash .devcontainer/scripts/home-sync.sh --no-plugins'
l_sync='exec -w /workspaces/codeo-home codeo-tester-9bba5c53-home bash .devcontainer/scripts/home-sync.sh'

# lines <line...>: the lines joined with newlines, for comparing against cm_calls.
lines() { printf '%s\n' "$@"; }

usage_errors_exit_2_and_run_no_docker() {
    local args
    for args in "" "frobnicate" "home --nope" "issue" "open"; do
        cm_setup usage
        # shellcheck disable=SC2086
        cm_run $args
        ((cm_rc == 2)) || fail "'$args' exited $cm_rc, not 2"
        [[ "$cm_err" == *"usage: codeo-container.sh home"* ]] || fail "'$args' printed no usage: $cm_err"
        [[ -z "$(cm_calls)" ]] || fail "'$args' called docker: $(cm_calls)"
    done
}

docker_that_is_not_there_is_one_line() {
    cm_setup nodocker
    STUB_INFO_RC=1 cm_run home
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ "$cm_err" == "codeo-container: Docker is not available"* && "$cm_err" != *$'\n'* ]] \
        || fail "stderr is not the one line: $cm_err"
    [[ "$(cm_calls)" == "info" ]] || fail "calls were: $(cm_calls)"
}

home_creates_builds_clones_and_starts() {
    cm_setup fresh
    cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" == "$(lines "$l_info" "$l_inspect" "$l_ps" "$l_legacy" "$l_ps" "$l_image" "$l_export" "$l_build" "$l_meta" "$l_lsha" "$l_lref" "$l_vol" "$l_run" "$l_chown" "$l_test" "$l_clone" "$l_start")" ]] \
        || fail "calls were: $(cm_calls)"
    [[ "$cm_out" == *"devcontainer-start: ready"* ]] || fail "start script output missing: $cm_out"
}

home_rerun_on_a_running_container_creates_nothing() {
    cm_setup rerun
    echo running >"$cm_dir/state"
    STUB_CLONE=present cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" == "$(lines "$l_info" "$l_inspect" "$l_gate" "$l_test" "$l_tf" "$l_syncnp" "$l_start")" ]] || fail "calls were: $(cm_calls)"
}

home_starts_a_stopped_container() {
    cm_setup stopped
    echo stopped >"$cm_dir/state"
    STUB_CLONE=present cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" == "$(lines "$l_info" "$l_inspect" "$l_gate" 'start codeo-tester-9bba5c53-home' "$l_test" "$l_tf" "$l_syncnp" "$l_start")" ]] \
        || fail "calls were: $(cm_calls)"
}

rebuild_removes_the_container_and_keeps_the_volumes() {
    cm_setup rebuild
    echo running >"$cm_dir/state"
    STUB_IMAGE=present STUB_CLONE=present cm_run home --rebuild
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    local calls rm_at build_at run_at
    calls=$(cm_calls)
    rm_at=$(printf '%s\n' "$calls" | grep -n '^rm -f codeo-tester-9bba5c53-home$' | head -n 1 | cut -d: -f1) || true
    build_at=$(printf '%s\n' "$calls" | grep -n '^build ' | head -n 1 | cut -d: -f1) || true
    run_at=$(printf '%s\n' "$calls" | grep -n '^run -d ' | head -n 1 | cut -d: -f1) || true
    if [[ -z "$rm_at" || -z "$build_at" || -z "$run_at" ]] || ((build_at > rm_at || rm_at > run_at)); then
        fail "expected build, then rm, then run; calls were: $calls"
    fi
    if grep -q "^volume rm" <<<"$calls"; then fail "a volume was removed: $calls"; fi
}

home_reports_a_failed_clone_as_one_line() {
    cm_setup badclone
    STUB_CLONE_RC=1 cm_run home
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    local tail_err=${cm_err##*$'\n'}
    [[ "$cm_err" == "codeo-container: building "*$'\n'* && "$tail_err" == "codeo-container: could not clone"* ]] || fail "stderr is not the building line then one failure line: $cm_err"
    [[ "$cm_err" == *main* && "$cm_err" == *"$url"* && "$cm_err" == *codeo-tester-9bba5c53-home* ]] \
        || fail "stderr misses the branch, URL or name: $cm_err"
    if grep -q 'devcontainer-start.sh' <(cm_calls); then fail "the start script ran after a failed clone"; fi
}

the_script_is_committed_executable_with_a_bash_shebang() {
    local mode
    mode=$(git -C "$repo" ls-files -s -- .devcontainer/codeo-container.sh | cut -d' ' -f1)
    if [[ -n "$mode" ]]; then
        [[ "$mode" == 100755 ]] || fail "index mode is $mode, not 100755"
    else
        [[ -x "$script" ]] || fail "the script is missing or not executable"
    fi
    [[ -r "$script" && "$(head -n 1 "$script")" == '#!/usr/bin/env bash' ]] || fail "first line is not #!/usr/bin/env bash"
}

home_builds_from_a_local_context_when_codeo_context_is_set() {
    cm_setup context
    CM_CONTEXT=/x cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" == "$(lines "$l_info" "$l_inspect" "$l_ps" "$l_legacy" "$l_ps" "$l_image" "build -t codeo-dev:codeo-tester-9bba5c53-home --label codeo.ref=unknown --label codeo.owner=tester --label codeo.repo=kbajpai/codeo /x" "$l_lsha" "$l_lref" "$l_vol" "$l_run" "$l_chown" "$l_test" "$l_clone" "$l_start")" ]] \
        || fail "calls were: $(cm_calls)"
}

l_start_id="-w /workspaces/codeo-home codeo-tester-9bba5c53-home bash .devcontainer/scripts/devcontainer-start.sh"

identity_is_passed_to_the_start_script_only() {
    cm_setup identity
    cm_with_git
    git config --file "$cm_dir/gitconfig" user.name "Ada O'Neil"
    git config --file "$cm_dir/gitconfig" user.email ada@example.com
    cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    local want="exec -e GIT_AUTHOR_NAME=Ada O'Neil -e GIT_AUTHOR_EMAIL=ada@example.com $l_start_id"
    [[ "$(cm_calls)" == "$(lines "$l_info" "$l_inspect" "$l_ps" "$l_legacy" "$l_ps" "$l_image" "$l_export" "$l_build" "$l_meta" "$l_lsha" "$l_lref" "$l_vol" "$l_run" "$l_chown" "$l_test" "$l_clone" "$want")" ]] \
        || fail "calls were: $(cm_calls)"
    if grep -q GIT_AUTHOR <(cm_calls | grep '^run '); then fail "run carries the identity"; fi
}

identity_falls_back_to_the_host_environment_then_to_nothing() {
    cm_setup fallback
    cm_with_git
    CM_GIT_NAME=Grace CM_GIT_EMAIL=g@example.com cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | tail -n 1)" == "exec -e GIT_AUTHOR_NAME=Grace -e GIT_AUTHOR_EMAIL=g@example.com $l_start_id" ]] \
        || fail "with git: $(cm_calls | tail -n 1)"
    cm_setup nothing
    cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | tail -n 1)" == "$l_start" ]] || fail "without git: $(cm_calls | tail -n 1)"
}

a_host_with_only_a_name_passes_only_the_name() {
    cm_setup nameonly
    cm_with_git
    git config --file "$cm_dir/gitconfig" user.name "Ada O'Neil"
    cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | tail -n 1)" == "exec -e GIT_AUTHOR_NAME=Ada O'Neil $l_start_id" ]] \
        || fail "line was: $(cm_calls | tail -n 1)"
}

issue_without_docker_is_one_line() {
    cm_setup nodockerissue
    STUB_INFO_RC=1 cm_run issue 113 b
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ "$cm_err" == "codeo-container: Docker is not available"* && "$cm_err" != *$'\n'* ]] \
        || fail "stderr is not the one line: $cm_err"
    [[ "$(cm_calls)" == "info" ]] || fail "calls were: $(cm_calls)"
}

issue_uses_the_numbered_name_and_the_branch() {
    cm_setup issue
    local b=feat/cmd-mode-start-use-home want stage_line
    # shellcheck disable=SC2016
    stage_line='exec -u root codeo-tester-9bba5c53-113 bash -euo pipefail -c rm -rf /run/codeo-base-scripts && mkdir -p /run/codeo-base-scripts && git -C "$1" archive --format=tar "refs/remotes/origin/$2" .devcontainer/scripts | tar -xf - -C /run/codeo-base-scripts && test -f /run/codeo-base-scripts/.devcontainer/scripts/devcontainer-start.sh && chmod -R a+rX,go-w /run/codeo-base-scripts _ /workspaces/codeo-113 main'
    STUB_BRANCH=$b cm_run issue 113 "$b"
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    want=$(lines "$l_info" 'inspect --format {{.State.Running}} codeo-tester-9bba5c53-113' "$l_ps" 'inspect --format {{.State.Running}} codeo-tester-113' "$l_ps" 'inspect --format {{.State.Running}} codeo-113' "$l_ps" 'image inspect codeo-dev:codeo-tester-9bba5c53-113' \
        "build -f- -o type=local,dest=TMPDIR $url#main:.devcontainer" "build -t codeo-dev:codeo-tester-9bba5c53-113 --label codeo.dockerfile.sha256=$def_sha --label codeo.ref=unknown --label codeo.owner=tester --label codeo.repo=kbajpai/codeo TMPDIR" \
        'build -t codeo-dev:codeo-tester-9bba5c53-113 --label devcontainer.metadata=[{"workspaceFolder":"/workspaces/codeo-113","customizations":{"vscode":{"extensions":[],"settings":{}}},"postAttachCommand":"bash .devcontainer/scripts/window-title.sh || true"}] -' \
        "image inspect --format {{index .Config.Labels \"codeo.dockerfile.sha256\"}} codeo-dev:codeo-tester-9bba5c53-113" "image inspect --format {{index .Config.Labels \"codeo.ref\"}} codeo-dev:codeo-tester-9bba5c53-113" \
        'volume inspect codeo-tester-9bba5c53-113' 'volume ls --format {{.Name}}' "volume create --label codeo.owner=tester --label codeo.repo=kbajpai/codeo --label codeo.branch=$b codeo-tester-9bba5c53-113" \
        'volume inspect codeo-gh-tester-9bba5c53' 'volume ls --format {{.Name}}' 'volume create --label codeo.owner=tester --label codeo.kind=credentials codeo-gh-tester-9bba5c53' \
        'volume inspect codeo-git-tester-9bba5c53' 'volume ls --format {{.Name}}' 'volume create --label codeo.owner=tester --label codeo.kind=credentials codeo-git-tester-9bba5c53' \
        'volume inspect codeo-gemini-tester-9bba5c53' 'volume ls --format {{.Name}}' 'volume create --label codeo.owner=tester --label codeo.kind=credentials codeo-gemini-tester-9bba5c53' \
        'run -d --init --name codeo-tester-9bba5c53-113 --hostname codeo-tester-9bba5c53-113 --memory=4g --label codeo.owner=tester --label codeo.repo=kbajpai/codeo --label codeo.kind=issue -v codeo-tester-9bba5c53-113:/workspaces -v codeo-gh-tester-9bba5c53:/home/dev/.config/gh -v codeo-git-tester-9bba5c53:/home/dev/.config/git -v codeo-gemini-tester-9bba5c53:/home/dev/.gemini -e GIT_CONFIG_GLOBAL=/home/dev/.config/git/config -e CLAUDE_CONFIG_DIR=/workspaces/.claude -e CODEO_CMD_MODE=1 -e CODEO_IMAGE_DOCKERFILE_SHA256= -e CODEO_IMAGE_REF= codeo-dev:codeo-tester-9bba5c53-113 sleep infinity' \
        'exec -u root codeo-tester-9bba5c53-113 chown dev:dev /workspaces /home/dev/.gemini' 'exec codeo-tester-9bba5c53-113 test -d /workspaces/codeo-113/.git' \
        "exec codeo-tester-9bba5c53-113 git clone --branch $b $url /workspaces/codeo-113" \
        "$stage_line" \
        'exec -e CODEO_CLONE_DIR=/workspaces/codeo-113 -w /workspaces/codeo-113 codeo-tester-9bba5c53-113 bash /run/codeo-base-scripts/.devcontainer/scripts/devcontainer-start.sh')
    [[ "$(cm_calls)" == "$want" ]] || fail "calls were: $(cm_calls)"
    [[ "$cm_out" == *"lock: took the lock for #113 on $b" ]] || fail "stdout was: $cm_out"
}

issue_rejects_unsafe_numbers_and_branches() {
    local n b
    for n in abc 0 1a -1 01 ''; do
        cm_setup badnum
        cm_run issue "$n" b
        ((cm_rc == 2)) || fail "number '$n' exited $cm_rc, not 2"
        [[ "$cm_err" == *"usage: codeo-container.sh home"* ]] || fail "number '$n' printed no usage"
        [[ -z "$(cm_calls)" ]] || fail "number '$n' called docker: $(cm_calls)"
    done
    # shellcheck disable=SC2016
    for b in -x 'a b' 'a;b' '$(id)' 'a/../b' '`id`' ''; do
        cm_setup badbranch
        cm_run issue 113 "$b"
        ((cm_rc == 2)) || fail "branch '$b' exited $cm_rc, not 2"
        [[ "$cm_err" == *"usage: codeo-container.sh home"* ]] || fail "branch '$b' printed no usage"
        [[ -z "$(cm_calls)" ]] || fail "branch '$b' called docker: $(cm_calls)"
    done
}

issue_rebuild_and_rerun_follow_home() {
    cm_setup issuerebuild
    echo running >"$cm_dir/state"
    STUB_IMAGE=present STUB_CLONE=present STUB_BRANCH=b cm_run issue 113 b --rebuild
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    local calls
    calls=$(cm_calls)
    [[ "$calls" == *$'\nrm -f codeo-tester-9bba5c53-113\n'* && "$calls" == *"build -t codeo-dev:codeo-tester-9bba5c53-113 --label codeo.dockerfile.sha256=$def_sha --label codeo.ref=unknown --label codeo.owner=tester --label codeo.repo=kbajpai/codeo TMPDIR"* ]] \
        || fail "no rm and build: $calls"
    cm_setup issuererun
    echo running >"$cm_dir/state"
    STUB_CLONE=present cm_run issue 113 b
    ((cm_rc == 1)) || fail "rerun exited $cm_rc, not 1"
    [[ "$cm_err" == "$(issue_existing_line 113 b running)" ]] || fail "rerun stderr: $cm_err"
}

# issue_existing_line <N> <branch> <state>: the stderr lines for an issue on an existing container.
issue_existing_line() {
    echo "codeo-container: warning: codeo-tester-9bba5c53-$1 already exists on this host ($3)"
    echo "codeo-container: codeo-tester-9bba5c53-$1 already exists: enter it with 'bash codeo-container.sh shell $1', rebuild it with 'bash codeo-container.sh issue $1 $2 --rebuild', or remove it (docker rm -f codeo-tester-9bba5c53-$1; docker volume rm codeo-tester-9bba5c53-$1, once git status in it shows nothing unpushed) to start from a fresh clone"
}

# issue_mismatch_line <N> <current> <branch>: the stderr line for a clone on another branch.
issue_mismatch_line() {
    local on="'$2'"
    [[ -n "$2" ]] || on='(no branch)'
    echo "codeo-container: the clone in codeo-tester-9bba5c53-$1 is on $on, not '$3': remove it (docker rm -f codeo-tester-9bba5c53-$1; docker volume rm codeo-tester-9bba5c53-$1, once git status in it shows nothing unpushed) or give the branch it is on"
}

issue_on_a_running_container_is_refused() {
    cm_setup issuerunning
    echo running >"$cm_dir/state"
    STUB_CLONE=present cm_run issue 5 feat/x
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ "$cm_err" == "$(issue_existing_line 5 feat/x running)" ]] || fail "stderr: $cm_err"
    if grep -qE '^(start|run|rm|build|exec)' <(cm_calls); then fail "calls were: $(cm_calls)"; fi
}

issue_on_a_stopped_container_is_refused_and_not_started() {
    cm_setup issuestopped
    echo stopped >"$cm_dir/state"
    STUB_CLONE=present cm_run issue 5 feat/x
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ "$cm_err" == "$(issue_existing_line 5 feat/x stopped)" ]] || fail "stderr: $cm_err"
    if grep -q '^start' <(cm_calls); then fail "the container was started: $(cm_calls)"; fi
}

issue_rebuild_on_a_matching_clone_goes_ahead() {
    cm_setup issuematch
    echo running >"$cm_dir/state"
    STUB_IMAGE=present STUB_CLONE=present STUB_BRANCH=feat/x cm_run issue 5 feat/x --rebuild
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | tail -n 1)" == 'exec -e CODEO_CLONE_DIR=/workspaces/codeo-5 -w /workspaces/codeo-5 codeo-tester-9bba5c53-5 bash /run/codeo-base-scripts/.devcontainer/scripts/devcontainer-start.sh' ]] \
        || fail "calls were: $(cm_calls)"
}

issue_rebuild_on_another_branch_is_refused() {
    cm_setup issuemismatch
    echo running >"$cm_dir/state"
    STUB_IMAGE=present STUB_CLONE=present STUB_BRANCH=feat/old cm_run issue 5 feat/x --rebuild
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ "$cm_err" == *"(the base branch main: issue containers build from main by default (pass --allow-branch-container to build from feat/x))"$'\n'"codeo-container: built from unknown, Dockerfile ${def_sha:0:12}"$'\n'"$(issue_mismatch_line 5 feat/old feat/x)" ]] || fail "stderr: $cm_err"
    if grep -q 'devcontainer-start.sh' <(cm_calls); then fail "the start script ran: $(cm_calls)"; fi
}

issue_on_a_volume_left_without_its_container_checks_the_branch() {
    cm_setup issuevolume
    STUB_IMAGE=present STUB_CLONE=present STUB_BRANCH='' cm_run issue 5 feat/x
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ "$cm_err" == "$(issue_mismatch_line 5 '' feat/x)" ]] || fail "stderr: $cm_err"
    [[ "$cm_err" == *"is on (no branch), not 'feat/x'"* ]] || fail "no-branch wording: $cm_err"
    if grep -q 'devcontainer-start.sh' <(cm_calls); then fail "the start script ran: $(cm_calls)"; fi
}

home_rerun_still_runs_the_start_script_on_an_existing_container() {
    cm_setup homererun
    echo running >"$cm_dir/state"
    STUB_CLONE=present cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | tail -n 1)" == "$l_start" ]] || fail "calls were: $(cm_calls)"
}

shell_opens_bash_in_the_clone() {
    local n
    for n in 113 home; do
        cm_setup shellrun
        echo running >"$cm_dir/state"
        cm_run shell "$n"
        ((cm_rc == 0)) || fail "shell $n exited $cm_rc: $cm_err"
        local sync_calls=()
        if [[ "$n" == home ]]; then sync_calls=("$l_tf" "$l_sync"); fi
        [[ "$(cm_calls)" == "$(lines info "inspect --format {{.State.Running}} codeo-tester-9bba5c53-$n" \
            "inspect --format {{index .Config.Labels \"codeo.owner\"}} codeo-tester-9bba5c53-$n" "inspect --format {{index .Config.Labels \"codeo.repo\"}} codeo-tester-9bba5c53-$n" \
            ${sync_calls[@]+"${sync_calls[@]}"} "exec -i -w /workspaces/codeo-$n codeo-tester-9bba5c53-$n bash -l")" ]] || fail "shell $n calls were: $(cm_calls)"
    done
}

# cm_code: a stub VS Code CLI at $cm_dir/code (CM_CODE): it logs "code <args>" in all and each argument on its own line in code.args.
cm_code() {
    CM_CODE="$cm_dir/code"
    cat >"$CM_CODE" <<'CODE'
#!/bin/bash
d=${0%/code}
echo "code $*" >>"$d/all"
printf '%s\n' "$@" >>"$d/code.args"
CODE
    chmod +x "$CM_CODE"
}

# cm_hex <string>: the lowercase hex of the string.
cm_hex() { printf %s "$1" | od -An -v -tx1 | tr -d ' \n'; }

open_attaches_at_the_clone_folder() {
    cm_setup openrun
    echo running >"$cm_dir/state"
    cm_code
    cm_run open 5
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(grep -c '^code ' "$cm_dir/all")" == 1 ]] || fail "launches: $(<"$cm_dir/all")"
    [[ "$(sed -n 1p "$cm_dir/code.args")" == --folder-uri ]] || fail "argument 1 was: $(<"$cm_dir/code.args")"
    [[ "$(sed -n 2p "$cm_dir/code.args")" == "vscode-remote://attached-container+$(cm_hex '{"containerName":"/codeo-tester-9bba5c53-5"}')/workspaces/codeo-5" ]] \
        || fail "uri was: $(<"$cm_dir/code.args")"
    [[ "$(wc -l <"$cm_dir/code.args" | tr -d ' ')" == 2 ]] || fail "extra arguments: $(<"$cm_dir/code.args")"
}

open_starts_a_stopped_container_first() {
    cm_setup openstopped
    echo stopped >"$cm_dir/state"
    cm_code
    cm_run open 5
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    local s c
    s=$(grep -n '^start codeo-tester-9bba5c53-5$' "$cm_dir/all" | cut -d: -f1)
    c=$(grep -n '^code ' "$cm_dir/all" | cut -d: -f1)
    [[ -n "$s" && -n "$c" ]] && ((s < c)) || fail "start did not precede the launch: $(<"$cm_dir/all")"
}

open_writes_the_window_title_in_the_container() {
    cm_setup opentitle
    echo running >"$cm_dir/state"
    cm_code
    cm_run open 5
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    grep -qx 'exec -w /workspaces/codeo-5 codeo-tester-9bba5c53-5 bash .devcontainer/scripts/window-title.sh' <(cm_calls) || fail "calls were: $(cm_calls)"
    # a title that cannot be written (no clone) warns and still launches
    cm_setup opentitlefail
    echo running >"$cm_dir/state"
    cm_code
    STUB_TITLE_RC=1 cm_run open 5
    ((cm_rc == 0)) || fail "failed title: exited $cm_rc: $cm_err"
    [[ "$cm_err" == *"window title"* ]] || fail "no warning: $cm_err"
    grep -q '^code ' "$cm_dir/all" || fail "failed title: no launch"
}

open_of_a_container_without_metadata_prints_one_rebuild_note() {
    cm_setup opennometa
    echo running >"$cm_dir/state"
    cm_code
    STUB_META='' cm_run open 5
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$cm_err" == *"codeo issue 5 --rebuild"* && "$cm_err" != *$'\n'*$'\n'* ]] || fail "stderr was: $cm_err"
    [[ "$(printf '%s\n' "$cm_err" | grep -c 'rebuild')" == 1 ]] || fail "not one note: $cm_err"
    cm_setup openmeta
    echo running >"$cm_dir/state"
    cm_code
    cm_run open 5
    [[ "$cm_err" != *rebuild* ]] || fail "a note for a labelled container: $cm_err"
    cm_setup opennometahome
    echo running >"$cm_dir/state"
    cm_code
    STUB_META='' cm_run open home
    [[ "$cm_err" == *"codeo home --rebuild"* ]] || fail "home note: $cm_err"
}

open_over_ssh_without_codeo_ssh_host_stops_in_one_line() {
    cm_setup opensshnohost
    echo running >"$cm_dir/state"
    cm_code
    CM_SSH_CONN='1.2.3.4 5 6.7.8.9 22' cm_run open 5
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ -n "$cm_err" && "$cm_err" != *$'\n'* && "$cm_err" == *CODEO_SSH_HOST* ]] || fail "stderr was: $cm_err"
    if grep -q '^code ' "$cm_dir/all"; then fail "launched: $(<"$cm_dir/all")"; fi
}

open_over_ssh_names_the_host_in_the_uri() {
    cm_setup opensshhost
    echo running >"$cm_dir/state"
    cm_code
    CM_SSH_CONN='1.2.3.4 5 6.7.8.9 22' CM_SSH_HOST=devbox cm_run open 5
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(sed -n 2p "$cm_dir/code.args")" == "vscode-remote://attached-container+$(cm_hex '{"containerName":"/codeo-tester-9bba5c53-5"}')@ssh-remote+devbox/workspaces/codeo-5" ]] \
        || fail "uri was: $(<"$cm_dir/code.args")"
}

open_rejects_a_bad_codeo_ssh_host() {
    local bad n=0
    for bad in 'a b' 'a/b' 'a@b' 'a+b'; do
        n=$((n + 1))
        cm_setup "openbadhost$n"
        echo running >"$cm_dir/state"
        cm_code
        CM_SSH_CONN='1.2.3.4 5 6.7.8.9 22' CM_SSH_HOST=$bad cm_run open 5
        ((cm_rc == 1)) || fail "'$bad': exited $cm_rc, not 1"
        [[ -n "$cm_err" && "$cm_err" != *$'\n'* ]] || fail "'$bad': stderr was: $cm_err"
        if grep -q '^code ' "$cm_dir/all"; then fail "'$bad': launched"; fi
    done
}

open_without_a_vscode_cli_prints_the_fallback_and_exits_1() {
    cm_setup opennocode
    echo running >"$cm_dir/state"
    cm_run open 5
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ "$cm_err" == *"attach VS Code to codeo-tester-9bba5c53-5 and open /workspaces/codeo-5"* ]] || fail "stderr was: $cm_err"
}

open_of_a_container_whose_label_docker_reports_as_no_value_prints_the_rebuild_note() {
    cm_setup opennovalue
    echo running >"$cm_dir/state"
    cm_code
    STUB_META='<no value>' cm_run open 5
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$cm_err" == *"codeo issue 5 --rebuild"* ]] || fail "no note for the <no value> label: $cm_err"
}

open_with_a_bad_codeo_ssh_host_starts_nothing_and_records_nothing() {
    cm_setup openbadhoststopped
    echo stopped >"$cm_dir/state"
    cm_code
    CM_SSH_CONN='1.2.3.4 5 6.7.8.9 22' CM_SSH_HOST='a b' cm_run open 5
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    if grep -q '^start ' "$cm_dir/all"; then fail "started the container: $(<"$cm_dir/all")"; fi
    [[ -z "$(cm_calls)" ]] || fail "called docker: $(cm_calls)"
}

open_over_ssh_with_no_vscode_cli_prints_the_fallback_not_the_host_demand() {
    cm_setup opensshnocode
    echo running >"$cm_dir/state"
    CM_SSH_CONN='1.2.3.4 5 6.7.8.9 22' cm_run open 5
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ "$cm_err" == *"attach VS Code to codeo-tester-9bba5c53-5 and open /workspaces/codeo-5"* && "$cm_err" != *CODEO_SSH_HOST* ]] || fail "stderr was: $cm_err"
}

open_with_a_codeo_code_that_is_not_a_program_prints_the_fallback() {
    cm_setup opennotprogram
    echo running >"$cm_dir/state"
    CM_CODE="$cm_dir/no-such-code" cm_run open 5
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ "$cm_err" == *"attach VS Code to codeo-tester-9bba5c53-5 and open /workspaces/codeo-5"* ]] || fail "stderr was: $cm_err"
}

open_runs_a_codeo_code_path_with_spaces_quoted() {
    cm_setup openspaces
    echo running >"$cm_dir/state"
    mkdir -p "$cm_dir/with space"
    cm_code
    mv "$cm_dir/code" "$cm_dir/with space/code"
    edit_in_place "s#^d=.*#d=$cm_dir#" "$cm_dir/with space/code"
    CM_CODE="$cm_dir/with space/code"
    cm_run open 5
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(sed -n 1p "$cm_dir/code.args")" == --folder-uri ]] || fail "not launched: $(<"$cm_dir/all")"
}

open_of_a_missing_container_names_the_create_command() {
    cm_setup openmissing
    cm_code
    cm_run open 5
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ -n "$cm_err" && "$cm_err" != *$'\n'* && "$cm_err" == *"no container codeo-tester-9bba5c53-5: create it with 'bash codeo-container.sh issue 5 <branch>'"* ]] || fail "stderr was: $cm_err"
    if grep -q '^code ' "$cm_dir/all"; then fail "launched"; fi
    cm_setup openmissinghome
    cm_code
    cm_run open home
    ((cm_rc == 1)) || fail "home exited $cm_rc, not 1"
    [[ "$cm_err" == *"create it with 'bash codeo-container.sh home'"* ]] || fail "home stderr was: $cm_err"
}

shell_starts_a_stopped_container_first() {
    cm_setup shellstopped
    echo stopped >"$cm_dir/state"
    cm_run shell 113
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" == "$(lines info 'inspect --format {{.State.Running}} codeo-tester-9bba5c53-113' 'inspect --format {{index .Config.Labels "codeo.owner"}} codeo-tester-9bba5c53-113' 'inspect --format {{index .Config.Labels "codeo.repo"}} codeo-tester-9bba5c53-113' 'start codeo-tester-9bba5c53-113' \
        'exec -i -w /workspaces/codeo-113 codeo-tester-9bba5c53-113 bash -l')" ]] || fail "calls were: $(cm_calls)"
}

shell_on_a_missing_container_names_the_command_that_creates_it() {
    cm_setup shellmissing
    cm_run shell 113
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ -n "$cm_err" && "$cm_err" != *$'\n'* && "$cm_err" == *"codeo-container.sh issue 113 <branch>"* ]] \
        || fail "stderr was: $cm_err"
    if grep -q '^exec' <(cm_calls); then fail "exec ran on a missing container: $(cm_calls)"; fi
    cm_setup shellmissinghome
    cm_run shell home
    ((cm_rc == 1)) || fail "home exited $cm_rc, not 1"
    [[ -n "$cm_err" && "$cm_err" != *$'\n'* && "$cm_err" == *"no container codeo-tester-9bba5c53-home: create it with 'bash codeo-container.sh home'"* ]] \
        || fail "home stderr was: $cm_err"
    if grep -q '^exec' <(cm_calls); then fail "exec ran on a missing home: $(cm_calls)"; fi
}

shell_rejects_anything_but_home_or_a_number() {
    local args
    for args in "" codeo-tester-9bba5c53-113 x 0 01 -1 "113 extra" "home extra"; do
        cm_setup shellbad
        # shellcheck disable=SC2086
        cm_run shell $args
        ((cm_rc == 2)) || fail "'$args' exited $cm_rc, not 2"
        [[ "$cm_err" == *"usage: codeo-container.sh home"* ]] || fail "'$args' printed no usage"
        [[ -z "$(cm_calls)" ]] || fail "'$args' called docker: $(cm_calls)"
    done
}

# cm_stub_mac <uname-output> <xcode-select-rc>: stubs for uname and xcode-select on the stub PATH, and a
# git that records each call in gitcalls and answers user.name and user.email.
cm_stub_mac() {
    mkdir -p "$cm_dir/gitbin"
    printf '#!/bin/bash\necho %s\n' "$1" >"$cm_dir/bin/uname"
    printf '#!/bin/bash\nexit %s\n' "$2" >"$cm_dir/bin/xcode-select"
    cat >"$cm_dir/gitbin/git" <<'STUB'
#!/bin/bash
d=${0%/gitbin/git}
echo "$*" >>"$d/gitcalls"
case "$*" in *user.name) echo Stub Name ;; *user.email) echo stub@example.com ;; esac
STUB
    chmod +x "$cm_dir/bin/uname" "$cm_dir/bin/xcode-select" "$cm_dir/gitbin/git"
    : >"$cm_dir/gitcalls"
    cm_git_bin="$cm_dir/gitbin"
}

a_mac_without_the_command_line_tools_never_calls_git() {
    cm_setup macnotools
    cm_stub_mac Darwin 1
    CM_GIT_NAME=Grace CM_GIT_EMAIL=g@example.com cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ ! -s "$cm_dir/gitcalls" ]] || fail "git was called: $(<"$cm_dir/gitcalls")"
    [[ "$(cm_calls | tail -n 1)" == "exec -e GIT_AUTHOR_NAME=Grace -e GIT_AUTHOR_EMAIL=g@example.com $l_start_id" ]] \
        || fail "line was: $(cm_calls | tail -n 1)"
}

a_mac_with_the_command_line_tools_reads_git() {
    cm_setup macwithtools
    cm_stub_mac Darwin 0
    cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ -s "$cm_dir/gitcalls" ]] || fail "git was not called"
    [[ "$(cm_calls | tail -n 1)" == "exec -e GIT_AUTHOR_NAME=Stub Name -e GIT_AUTHOR_EMAIL=stub@example.com $l_start_id" ]] \
        || fail "line was: $(cm_calls | tail -n 1)"
}

a_non_mac_host_reads_git_whatever_xcode_select_says() {
    cm_setup linuxhost
    cm_stub_mac Linux 1
    cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ -s "$cm_dir/gitcalls" ]] || fail "git was not called"
}

identity_comes_from_the_global_config_not_the_current_directory() {
    cm_setup localonly
    cm_with_git
    mkdir "$cm_dir/repo"
    git init -q "$cm_dir/repo"
    git -C "$cm_dir/repo" config user.name Local
    git -C "$cm_dir/repo" config user.email local@example.com
    local old=$PWD
    cd "$cm_dir/repo"
    cm_run home
    cd "$old"
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | tail -n 1)" == "$l_start" ]] || fail "a local identity leaked: $(cm_calls | tail -n 1)"
}

shell_without_a_terminal_passes_i_only() {
    cm_setup shellnotty
    echo running >"$cm_dir/state"
    cm_run shell 113 </dev/null
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | tail -n 1)" == 'exec -i -w /workspaces/codeo-113 codeo-tester-9bba5c53-113 bash -l' ]] \
        || fail "line was: $(cm_calls | tail -n 1)"
}

# cm_all: the docker calls and tracker calls (prefixed "track ") in the order they happened.
cm_all() { cat "$cm_dir/all"; }

issue_records_the_rows_after_the_container_is_made() {
    cm_setup track_fresh
    cm_run issue 152 feat/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    local all
    all=$(cm_all)
    [[ "$(printf '%s\n' "$all" | grep '^track ')" == "$(lines 'track confirm 152' 'track add 152 image codeo-dev:codeo-tester-9bba5c53-152' \
        'track add 152 container codeo-tester-9bba5c53-152' 'track add 152 volume codeo-tester-9bba5c53-152')" ]] || fail "tracker calls: $all"
    local c_at b_at r_at x_at a_at
    c_at=$(printf '%s\n' "$all" | grep -n '^track confirm' | cut -d: -f1)
    b_at=$(printf '%s\n' "$all" | grep -n '^build -t ' | head -n1 | cut -d: -f1)
    r_at=$(printf '%s\n' "$all" | grep -n '^run -d ' | cut -d: -f1)
    x_at=$(printf '%s\n' "$all" | grep -n '^exec -u root' | head -n1 | cut -d: -f1)
    a_at=$(printf '%s\n' "$all" | grep -n '^track add 152 image' | cut -d: -f1)
    ((c_at < b_at && b_at < r_at && r_at < x_at && x_at < a_at)) || fail "order was: $all"
}

issue_without_a_build_records_no_image_row() {
    cm_setup track_noimage
    STUB_IMAGE=present cm_run issue 152 feat/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(<"$cm_dir/track")" == "$(lines 'confirm 152' 'add 152 container codeo-tester-9bba5c53-152' 'add 152 volume codeo-tester-9bba5c53-152')" ]] \
        || fail "tracker calls: $(<"$cm_dir/track")"
}

a_refused_confirm_stops_before_build_and_run() {
    cm_setup track_refuse
    STUB_CONFIRM_RC=1 cm_run issue 152 feat/x
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    if grep -qE '^(build|run|rm|start)' <(cm_all); then fail "docker went on: $(cm_all)"; fi
    [[ "$(<"$cm_dir/track")" == 'confirm 152' ]] || fail "tracker calls: $(<"$cm_dir/track")"
}

yes_goes_to_confirm() {
    cm_setup track_yes
    cm_run issue 152 feat/x --yes
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(head -n 1 "$cm_dir/track")" == 'confirm 152 --yes' ]] || fail "tracker calls: $(<"$cm_dir/track")"
    cm_setup track_yes2
    STUB_IMAGE=present STUB_CLONE=present STUB_BRANCH=feat/x cm_run issue 152 feat/x --yes --rebuild
    ((cm_rc == 0)) || fail "flags in the other order exited $cm_rc: $cm_err"
    [[ "$(head -n 1 "$cm_dir/track")" == 'confirm 152 --yes' ]] || fail "tracker calls: $(<"$cm_dir/track")"
}

rebuild_marks_the_old_rows_removed_before_the_new_ones() {
    cm_setup track_rebuild
    echo running >"$cm_dir/state"
    STUB_IMAGE=present STUB_CLONE=present STUB_BRANCH=feat/x cm_run issue 152 feat/x --rebuild
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(<"$cm_dir/track")" == "$(lines 'mark 152 container codeo-tester-9bba5c53-152 removed' 'add 152 image codeo-dev:codeo-tester-9bba5c53-152' \
        'add 152 container codeo-tester-9bba5c53-152' 'add 152 volume codeo-tester-9bba5c53-152')" ]] || fail "tracker calls: $(<"$cm_dir/track")"
}

rebuild_own_container_does_not_prompt() {
    cm_setup rebuild_own
    echo running >"$cm_dir/state"
    STUB_CONFIRM_RC=1 STUB_IMAGE=present STUB_CLONE=present STUB_BRANCH=feat/x cm_run issue 152 feat/x --rebuild </dev/null
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    if grep -q '^confirm' "$cm_dir/track"; then fail "confirmed: $(<"$cm_dir/track")"; fi
    local all rm_at b_at
    all=$(cm_all)
    rm_at=$(printf '%s\n' "$all" | grep -n '^rm -f codeo-tester-9bba5c53-152' | cut -d: -f1)
    b_at=$(printf '%s\n' "$all" | grep -n '^build -t ' | head -n1 | cut -d: -f1)
    if [[ -z "$rm_at" || -z "$b_at" ]] || ((b_at > rm_at)); then fail "no build then rm -f: $all"; fi
}

rebuild_leaves_the_image_row() {
    cm_setup rebuild_image
    echo running >"$cm_dir/state"
    STUB_IMAGE=present STUB_CLONE=present STUB_BRANCH=feat/x cm_run issue 152 feat/x --rebuild
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    if grep -q '^mark 152 image' "$cm_dir/track"; then fail "image marked: $(<"$cm_dir/track")"; fi
    grep -qx 'mark 152 container codeo-tester-9bba5c53-152 removed' "$cm_dir/track" || fail "container not marked: $(<"$cm_dir/track")"
    grep -qx 'add 152 container codeo-tester-9bba5c53-152' "$cm_dir/track" || fail "no new container row: $(<"$cm_dir/track")"
}

rebuild_without_a_container_still_confirms() {
    cm_setup rebuild_missing
    STUB_IMAGE=present STUB_CLONE=present STUB_BRANCH=feat/x cm_run issue 152 feat/x --rebuild
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(head -n 1 "$cm_dir/track")" == 'confirm 152' ]] || fail "tracker calls: $(<"$cm_dir/track")"
    cm_setup rebuild_missing_no
    STUB_CONFIRM_RC=1 STUB_IMAGE=present STUB_CLONE=present STUB_BRANCH=feat/x cm_run issue 152 feat/x --rebuild
    ((cm_rc == 1)) || fail "refused confirm exited $cm_rc, not 1"
}

an_existing_container_is_warned_about_and_refused_without_the_tracker() {
    local state
    for state in running stopped; do
        cm_setup "track_exists_$state"
        echo "$state" >"$cm_dir/state"
        cm_run issue 152 feat/x
        ((cm_rc == 1)) || fail "$state exited $cm_rc, not 1"
        [[ "$cm_err" == "codeo-container: warning: codeo-tester-9bba5c53-152 already exists on this host ($state)"$'\n'* ]] \
            || fail "$state stderr: $cm_err"
        [[ ! -s "$cm_dir/track" ]] || fail "$state called the tracker: $(<"$cm_dir/track")"
        if grep -q '^run ' <(cm_calls); then fail "$state ran a container"; fi
    done
}

home_and_shell_never_call_the_tracker() {
    cm_setup track_home
    cm_run home
    ((cm_rc == 0)) || fail "home exited $cm_rc: $cm_err"
    echo running >"$cm_dir/state"
    cm_run shell home
    cm_setup track_shell
    echo running >"$cm_dir/state"
    cm_run shell 152
    [[ ! -s "$cm_dir/track" ]] || fail "tracker was called: $(<"$cm_dir/track")"
    [[ ! -s "$scratch/track_home/track" ]] || fail "home called the tracker: $(<"$scratch/track_home/track")"
}

a_missing_tracker_is_noted_and_creation_goes_on() {
    cm_setup track_missing
    CM_TRACK="$cm_dir/nope.sh" cm_run issue 152 feat/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$cm_err" == *"codeo-container: note: codeo-track.sh is not beside this script, so nothing was recorded on the issue (codeo update fetches it)"* ]] \
        || fail "no note: $cm_err"
    grep -q '^run ' <(cm_calls) || fail "no docker run: $(cm_calls)"
}

the_tracker_beside_a_bare_script_name_is_found() {
    cm_setup track_bare
    mkdir -p "$cm_dir/here"
    cp "$script" "$cm_dir/here/codeo-container.sh"
    printf '%s\n' 'echo "$*" >>"'"$cm_dir"'/track"' > "$cm_dir/here/codeo-track.sh"
    cm_rc=0
    (cd "$cm_dir/here" && env -u CODEO_TRACK -u CODEO_CONTEXT -u CODEO_REPO_URL PATH="$cm_dir/bin" HOME="$cm_dir" \
        "$bash_abs" codeo-container.sh issue 152 feat/x >"$cm_dir/out" 2>"$cm_dir/err") || cm_rc=$?
    ((cm_rc == 0)) || fail "exited $cm_rc: $(<"$cm_dir/err")"
    [[ "$(<"$cm_dir/err")" != *"not beside this script"* ]] || fail "tracker not found: $(<"$cm_dir/err")"
    [[ "$(head -n 1 "$cm_dir/track")" == 'confirm 152' ]] || fail "tracker calls: $(<"$cm_dir/track")"
}

a_tracker_that_fails_does_not_fail_the_creation() {
    cm_setup track_exit3
    printf '%s\n' 'echo "$*" >>"${0%/track.sh}/track"' '[[ "$1" == confirm ]] || exit 3' 'exit 0' >"$cm_dir/track.sh"
    cm_run issue 152 feat/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(grep -c '^add' "$cm_dir/track")" == 3 ]] || fail "tracker calls: $(<"$cm_dir/track")"
    [[ "$(grep -c '^note: the tracking comment was not updated (track add exited 3); see the track: line above$' "$cm_dir/err")" == 3 ]] || fail "stderr: $cm_err"
}

# cm_repo_tracker: a tracker that logs the CODEO_REPO_URL it runs with, one line per call, to $cm_dir/repo.
cm_repo_tracker() {
    printf '%s\n' 'echo "${CODEO_REPO_URL-unset}" >>"${0%/track.sh}/repo"' 'exit 0' >"$cm_dir/track.sh"
}

the_tracker_runs_with_the_default_repository_when_none_is_set() {
    cm_setup track_repo_default
    cm_repo_tracker
    cm_run issue 152 feat/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ -s "$cm_dir/repo" ]] || fail "tracker not called"
    [[ "$(sort -u "$cm_dir/repo")" == 'https://github.com/kbajpai/codeo.git' ]] || fail "repo: $(tr '\n' '|' <"$cm_dir/repo")"
}

the_tracker_runs_with_a_set_repository_unchanged() {
    cm_setup track_repo_set
    cm_repo_tracker
    CM_REPO=https://example.com/fork.git cm_run issue 152 feat/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ -s "$cm_dir/repo" ]] || fail "tracker not called"
    [[ "$(sort -u "$cm_dir/repo")" == 'https://example.com/fork.git' ]] || fail "repo: $(tr '\n' '|' <"$cm_dir/repo")"
}

the_missing_tracker_note_prints_once() {
    cm_setup track_once
    CM_TRACK="$cm_dir/nope.sh" cm_run issue 152 feat/x
    [[ "$(grep -c 'not beside this script' "$cm_dir/err")" == 1 ]] || fail "note count: $cm_err"
}

script_uses_only_bash_3_2_and_bsd_constructs() {
    local target=${CM_SCRIPT:-$repo/.devcontainer/codeo-container.sh} code pat hit
    # Whole-line comments and blank lines are dropped; a trailing comment is still scanned.
    code=$(grep -vE '^[[:space:]]*(#|$)' "$target") || code=''
    # shellcheck disable=SC2016  # the patterns are literal text, not expansions
    local fixed=('declare -A' 'declare -n' 'local -n' 'mapfile' 'readarray' 'coproc' '&>' '|&' ';&' ';;&'
        '[[ -v' 'readlink -f' 'sed -i' 'stat -c' 'date -d' 'xargs -r' '=(' '$EPOCHSECONDS' '$BASHPID') # gnu-free: ok
    for pat in "${fixed[@]}"; do
        hit=$(printf '%s\n' "$code" | grep -nF -- "$pat") || hit=''
        [[ -z "$hit" ]] || fail "uses '$pat' (bash 4+ or GNU-only): $hit"
    done
    hit=$(printf '%s\n' "$code" | grep -nE '(^|[^[:alnum:]_-])grep -P') || hit='' # gnu-free: ok
    [[ -z "$hit" ]] || fail "uses 'grep -P' (bash 4+ or GNU-only): $hit"
    hit=$(printf '%s\n' "$code" | grep -nE '\$\{[^}]*(,,|\^\^)') || hit=''
    [[ -z "$hit" ]] || fail "uses a case-conversion expansion (bash 4+): $hit"
    hit=$(printf '%s\n' "$code" | grep -nE '\[\[.*=~[[:space:]]*["'"'"']') || hit=''
    [[ -z "$hit" ]] || fail "quotes a [[ =~ ]] pattern (bash 3.2 matches it literally): $hit"
    grep -qxF 'set -euo pipefail' <<<"$code" || fail "no 'set -euo pipefail' line"
}

docs_readme_documents_the_command_line_route() {
    local readme=$repo/.devcontainer/README.md needle
    local needles=('Opening a container from the command line' 'codeo-container.sh home'
        'codeo-container.sh issue <N> <branch>' 'codeo-container.sh shell' '--rebuild' 'CODEO_CMD_MODE'
        '/workspaces/.claude' 'raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-container.sh'
        '```mermaid' 'sequenceDiagram')
    for needle in "${needles[@]}"; do
        grep -qF -- "$needle" "$readme" || { fail "the README lacks '$needle'"; return; }
    done
}

docs_readme_states_the_hostname_difference() {
    local readme=$repo/.devcontainer/README.md
    if grep -qF 'same name, hostname' "$readme"; then fail "the README says the hostname is the same as the VS Code route's"; fi
    grep -qF -- "- The hostname is the container's name" "$readme" || fail "no bullet under 'These differ' names the hostname"
}

docs_readme_says_removal_leaves_the_image() {
    grep -qF 'docker image rm codeo-dev:codeo-<owner>-<N>' "$repo/.devcontainer/README.md" \
        || fail "the README does not say how to remove the image"
}

docs_readme_describes_the_logins_as_todo_lines() {
    local readme=$repo/.devcontainer/README.md
    if grep -qF 'The usual first TODO is' "$readme"; then fail "the README still names one usual first TODO"; fi
    grep -qF 'lists the logins (GitHub, then Claude Code) as TODO lines' "$readme" || fail "the README does not say the logins are TODO lines"
}

docs_readme_says_issue_refuses_an_existing_container() {
    local readme=$repo/.devcontainer/README.md needle
    for needle in 'already exists' '--rebuild' 'shell <N>' 'docker volume rm codeo-<owner>-<N>'; do
        grep -qF -- "$needle" "$readme" || { fail "the README lacks '$needle'"; return; }
    done
}

docs_readme_describes_codeo_context_as_the_devcontainer_directory() {
    grep -qF '`.devcontainer` directory to build the image from. It overrides the local checkout and the remote' \
        "$repo/.devcontainer/README.md" || fail "the CODEO_CONTEXT row does not say it is the .devcontainer directory that overrides the other sources"
    grep -qF 'the repository is still cloned from `CODEO_REPO_URL`' "$repo/.devcontainer/README.md" \
        || fail "the CODEO_CONTEXT row does not say the repository is still cloned from CODEO_REPO_URL"
}

docs_readme_states_the_order_of_the_three_sources() {
    grep -qF 'reads its context from the first of these that applies' "$repo/.devcontainer/README.md" \
        || fail "the README does not state the order of the three sources"
    grep -qF '| `CODEO_CHECKOUT` |' "$repo/.devcontainer/README.md" \
        || fail "the README has no CODEO_CHECKOUT row"
}

docs_readme_lists_init_among_the_differences() {
    grep -qF 'runs with `--init`, which the VS Code route does not set' "$repo/.devcontainer/README.md" \
        || fail "the README does not list --init among the differences"
}

docs_changelog_names_cmd_mode() {
    local line
    line=$(grep -F '(#113)' "$repo/CHANGELOG.md" | head -n 1) || line=''
    [[ -n "$line" ]] || { fail "no CHANGELOG line names (#113)"; return; }
    [[ "$line" == *codeo-container.sh* ]] || fail "the (#113) line does not name codeo-container.sh"
    [[ "$line" == *CODEO_CMD_MODE* ]] || fail "the (#113) line does not name CODEO_CMD_MODE"
    [[ "$line" == *"no rebuild"* ]] || fail "the (#113) line does not say no rebuild is needed"
}

docker_failure_shows_dockers_own_reason() {
    cm_setup dockerreason
    STUB_INFO_ERR='permission denied while trying to connect to the Docker daemon socket' cm_run home
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ "$cm_err" == 'codeo-container: Docker is not available: permission denied while trying to connect to the Docker daemon socket' ]] \
        || fail "stderr is not the one line with Docker's reason: $cm_err"
}

# cm_local_clone <branch> [dir]: a git repo in <dir> (default $cm_dir/checkout) on <branch> with a Dockerfile in its .devcontainer.
cm_local_clone() {
    local d=${2:-$cm_dir/checkout}
    mkdir -p "$d/.devcontainer"
    echo 'FROM scratch' >"$d/.devcontainer/Dockerfile"
    GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME=/dev/null git -C "$d" init -q -b "$1"
}

home_says_the_remote_when_there_is_no_local_checkout() {
    cm_setup noloc
    cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$cm_err" == *"codeo-container: building codeo-dev:codeo-tester-9bba5c53-home from $url#main:.devcontainer (the remote: no local checkout)"* ]] \
        || fail "stderr was: $cm_err"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == "$l_build" ]] || fail "calls were: $(cm_calls)"
}

home_builds_from_the_dockerfile_beside_the_script() {
    cm_setup beside
    cm_with_git
    mkdir -p "$cm_dir/s"
    echo 'FROM scratch' >"$cm_dir/s/Dockerfile"
    GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME=/dev/null git -C "$cm_dir" init -q -b main
    cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == "build -t codeo-dev:codeo-tester-9bba5c53-home $(cm_labels "$cm_dir/s/Dockerfile" unknown) $cm_dir/s" ]] || fail "calls were: $(cm_calls)"
    [[ "$cm_err" == *"codeo-container: building codeo-dev:codeo-tester-9bba5c53-home from $cm_dir/s (the local checkout)"* ]] || fail "stderr was: $cm_err"
    printf 'FROM scratch\nRUN true\n' >"$cm_dir/s/Dockerfile"
    : >"$cm_dir/calls"
    cm_run home --rebuild
    ((cm_rc == 0)) || fail "rebuild exited $cm_rc: $cm_err"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == "build -t codeo-dev:codeo-tester-9bba5c53-home $(cm_labels "$cm_dir/s/Dockerfile" unknown) $cm_dir/s" ]] || fail "rebuild calls were: $(cm_calls)"
}

codeo_checkout_names_the_clone() {
    cm_setup clonedir
    cm_with_git
    cm_local_clone main
    CM_CHECKOUT="$cm_dir/checkout" cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == "build -t codeo-dev:codeo-tester-9bba5c53-home $(cm_labels "$cm_dir/checkout/.devcontainer/Dockerfile" unknown) $cm_dir/checkout/.devcontainer" ]] || fail "calls were: $(cm_calls)"
    [[ "$cm_err" == *"(the local checkout)"* ]] || fail "stderr was: $cm_err"
}

codeo_context_wins_over_a_local_checkout() {
    cm_setup ctxwins
    mkdir -p "$cm_dir/checkout/.devcontainer" "$cm_dir/s"
    echo 'FROM scratch' >"$cm_dir/checkout/.devcontainer/Dockerfile"
    echo 'FROM scratch' >"$cm_dir/s/Dockerfile"
    CM_CONTEXT=/x CM_CHECKOUT="$cm_dir/checkout" cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == "build -t codeo-dev:codeo-tester-9bba5c53-home --label codeo.ref=unknown --label codeo.owner=tester --label codeo.repo=kbajpai/codeo /x" ]] || fail "calls were: $(cm_calls)"
    [[ "$cm_err" == *"building codeo-dev:codeo-tester-9bba5c53-home from /x (CODEO_CONTEXT)"* ]] || fail "stderr was: $cm_err"
}

an_explicit_repo_url_skips_the_local_checkout() {
    cm_setup reposet
    mkdir -p "$cm_dir/s"
    echo 'FROM scratch' >"$cm_dir/s/Dockerfile"
    CM_REPO=https://example.com/r.git cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == "build -t codeo-dev:codeo-tester-9bba5c53-home --label codeo.dockerfile.sha256=$def_sha --label codeo.ref=unknown --label codeo.owner=tester --label codeo.repo=example.com/r TMPDIR" ]] || fail "calls were: $(cm_calls)"
    [[ "$cm_err" == *"(the remote: CODEO_REPO_URL is set)"* ]] || fail "stderr was: $cm_err"
}

issue_builds_locally_only_on_the_checkouts_branch() {
    # By default (without --allow-branch-container), issue builds from committed base branch main even when checkout is on feat/1.
    cm_setup issuebranch_default
    cm_with_git
    cm_local_clone feat/1
    CM_CHECKOUT="$cm_dir/checkout" cm_run issue 1 feat/1
    ((cm_rc == 0)) || fail "default exited $cm_rc: $cm_err"
    [[ "$cm_err" == *"from $url#main:.devcontainer (the base branch main:"* ]] || fail "default stderr was: $cm_err"
    # With --allow-branch-container, issue builds from local checkout when on the same branch, else remote branch.
    cm_setup issuebranch
    cm_with_git
    cm_local_clone feat/1
    CM_CHECKOUT="$cm_dir/checkout" cm_run issue 1 feat/1 --allow-branch-container
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == "build -t codeo-dev:codeo-tester-9bba5c53-1 $(cm_labels "$cm_dir/checkout/.devcontainer/Dockerfile" unknown) $cm_dir/checkout/.devcontainer" ]] || fail "same branch calls were: $(cm_calls)"
    [[ "$cm_err" == *"(the local checkout)"* ]] || fail "same branch stderr was: $cm_err"
    cm_setup issuebranch2
    cm_with_git
    cm_local_clone feat/1
    CM_CHECKOUT="$cm_dir/checkout" cm_run issue 1 feat/2 --allow-branch-container
    ((cm_rc == 0)) || fail "other exited $cm_rc: $cm_err"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == "build -t codeo-dev:codeo-tester-9bba5c53-1 --label codeo.dockerfile.sha256=$def_sha --label codeo.ref=unknown --label codeo.owner=tester --label codeo.repo=kbajpai/codeo TMPDIR" ]] || fail "other branch calls were: $(cm_calls)"
    [[ "$cm_err" == *"from $url#feat/2:.devcontainer (the remote branch feat/2: the local checkout is on feat/1)"* ]] || fail "stderr was: $cm_err"
}

home_off_the_base_branch_builds_from_the_remote() {
    cm_setup homeoff
    cm_with_git
    cm_local_clone pr-branch
    CM_CHECKOUT="$cm_dir/checkout" cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$cm_err" == *"from $url#main:.devcontainer (the remote branch main: the local checkout is on pr-branch)"* ]] || fail "stderr was: $cm_err"
    [[ "$(cm_calls | grep '^build -t ')" != *"$cm_dir/checkout"* ]] || fail "calls were: $(cm_calls)"
    cm_setup homeoff2
    cm_with_git
    cm_local_clone pr-branch
    CM_CONTEXT="$cm_dir/checkout/.devcontainer" CM_CHECKOUT="$cm_dir/checkout" cm_run home
    ((cm_rc == 0)) || fail "context exited $cm_rc: $cm_err"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == *" $cm_dir/checkout/.devcontainer" ]] || fail "context calls were: $(cm_calls)"
    [[ "$cm_err" == *"(CODEO_CONTEXT)"* ]] || fail "context stderr was: $cm_err"
}

a_detached_head_reads_no_branch() {
    cm_setup detached
    cm_with_git
    cm_git_repo "$cm_dir/checkout" 'FROM scratch\n'
    GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME=/dev/null git -C "$cm_dir/checkout" checkout -q --detach
    CM_CHECKOUT="$cm_dir/checkout" cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$cm_err" == *"(the remote branch main: the local checkout is on (no branch))"* ]] || fail "stderr was: $cm_err"
}

a_dockerfile_outside_any_work_tree_reads_no_branch() {
    cm_setup nowt
    cm_with_git
    mkdir -p "$cm_dir/checkout/.devcontainer"
    echo 'FROM scratch' >"$cm_dir/checkout/.devcontainer/Dockerfile"
    CM_CHECKOUT="$cm_dir/checkout" cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$cm_err" == *"(the remote branch main: the local checkout is on (no branch))"* ]] || fail "stderr was: $cm_err"
    [[ "$(cm_calls | grep '^build -t ')" != *"$cm_dir/checkout"* ]] || fail "calls were: $(cm_calls)"
}

unusable_git_gives_a_readable_reason() {
    cm_setup nogit
    cm_local_clone main
    CM_CHECKOUT="$cm_dir/checkout" cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$cm_err" == *"(the remote branch main: git is not usable, so the local checkout's branch is unknown)"* ]] || fail "stderr was: $cm_err"
    [[ "$cm_err" != *"is on git is not usable"* ]] || fail "stderr was: $cm_err"
    cm_setup nogit2
    cm_local_clone main
    CM_CHECKOUT="$cm_dir/checkout" cm_run issue 1 feat/1 --allow-branch-container
    ((cm_rc == 0)) || fail "issue exited $cm_rc: $cm_err"
    [[ "$cm_err" == *"the remote branch feat/1: git is not usable, so the local checkout's branch is unknown"* ]] || fail "issue stderr was: $cm_err"
}

a_checkout_path_with_a_space_builds_locally() {
    cm_setup spacedir
    cm_with_git
    cm_local_clone main "$cm_dir/my clone"
    CM_CHECKOUT="$cm_dir/my clone" cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == *" $cm_dir/my clone/.devcontainer" ]] || fail "calls were: $(cm_calls)"
    [[ "$cm_err" == *"(the local checkout)"* ]] || fail "stderr was: $cm_err"
}

an_exported_cdpath_does_not_hide_a_relative_checkout() {
    cm_setup cdpath
    cm_with_git
    cm_local_clone main
    (
        cd "$cm_dir"
        export CDPATH="$cm_dir"
        CM_CHECKOUT=checkout cm_run home
    )
    cm_err=$(<"$cm_dir/err")
    [[ "$cm_err" == *"(the local checkout)"* ]] || fail "stderr was: $cm_err"
    [[ "$cm_err" != *"no local checkout"* ]] || fail "stderr was: $cm_err"
}

no_build_line_when_the_image_exists() {
    cm_setup noline
    STUB_IMAGE=present cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$cm_err" != *building* ]] || fail "stderr was: $cm_err"
}

# cm_git_repo <dir> <dockerfile text>: a git repository in <dir> on main with .devcontainer/Dockerfile committed. The host's
# git configuration is not used: the identity is given on the command line.
cm_git_repo() {
    mkdir -p "$1/.devcontainer"
    printf '%b' "$2" >"$1/.devcontainer/Dockerfile"
    GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -C "$1" init -q -b main
    GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -C "$1" add .devcontainer/Dockerfile
    GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 git -C "$1" -c user.name=t -c user.email=t@example.com commit -q -m init
}

# cm_head <dir>: the commit <dir> is on.
cm_head() { GIT_CONFIG_GLOBAL=/dev/null git -C "$1" rev-parse HEAD; }

build_labels_the_image_with_the_dockerfile_hash_and_ref() {
    cm_setup labels
    cm_with_git
    cm_git_repo "$cm_dir/checkout" 'FROM scratch\nRUN true\n'
    CM_CHECKOUT="$cm_dir/checkout" cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    local sha head
    sha=$(cm_sha "$cm_dir/checkout/.devcontainer/Dockerfile")
    head=$(cm_head "$cm_dir/checkout")
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == "build -t codeo-dev:codeo-tester-9bba5c53-home --label codeo.dockerfile.sha256=$sha --label codeo.ref=$head --label codeo.owner=tester --label codeo.repo=kbajpai/codeo $cm_dir/checkout/.devcontainer" ]] \
        || fail "calls were: $(cm_calls)"
    [[ "$sha" =~ ^[0-9a-f]{64}$ ]] || fail "the hash is not 64 hex: $sha"
}

build_prints_built_from_commit_and_hash() {
    cm_setup builtfrom
    cm_with_git
    cm_git_repo "$cm_dir/checkout" 'FROM scratch\nRUN true\n'
    CM_CHECKOUT="$cm_dir/checkout" cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    local sha head
    sha=$(cm_sha "$cm_dir/checkout/.devcontainer/Dockerfile")
    head=$(cm_head "$cm_dir/checkout")
    [[ "$cm_err" == *"codeo-container: built from ${head:0:12}, Dockerfile ${sha:0:12}"$'\n'* || "$cm_err" == *"codeo-container: built from ${head:0:12}, Dockerfile ${sha:0:12}" ]] \
        || fail "stderr was: $cm_err"
    [[ "$cm_err" == *"codeo-container: building codeo-dev:codeo-tester-9bba5c53-home from "*"(the local checkout)"* ]] || fail "the building line is gone: $cm_err"
}

dirty_checkout_appends_dirty() {
    cm_setup dirty
    cm_with_git
    cm_git_repo "$cm_dir/checkout" 'FROM scratch\n'
    printf 'RUN true\n' >>"$cm_dir/checkout/.devcontainer/Dockerfile"
    CM_CHECKOUT="$cm_dir/checkout" cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    local head sha
    head=$(cm_head "$cm_dir/checkout")
    sha=$(cm_sha "$cm_dir/checkout/.devcontainer/Dockerfile")
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == *"--label codeo.ref=$head-dirty "* ]] || fail "calls were: $(cm_calls)"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == *"--label codeo.dockerfile.sha256=$sha "* ]] || fail "the hash is not of the edited file: $(cm_calls)"
    [[ "$cm_err" == *"built from ${head:0:12}-dirty, Dockerfile ${sha:0:12}"* ]] || fail "stderr was: $cm_err"
}

crlf_dockerfile_hashes_like_lf() {
    local lf crlf
    cm_setup crlf_lf
    cm_with_git
    cm_git_repo "$cm_dir/checkout" 'FROM scratch\nRUN true\n'
    CM_CHECKOUT="$cm_dir/checkout" cm_run home
    lf=$(cm_calls | grep '^build -t ' | sed 's/.*codeo.dockerfile.sha256=\([0-9a-f]*\) .*/\1/')
    cm_setup crlf_crlf
    cm_with_git
    cm_git_repo "$cm_dir/checkout" 'FROM scratch\r\nRUN true\r\n'
    CM_CHECKOUT="$cm_dir/checkout" cm_run home
    crlf=$(cm_calls | grep '^build -t ' | sed 's/.*codeo.dockerfile.sha256=\([0-9a-f]*\) .*/\1/')
    [[ "$lf" =~ ^[0-9a-f]{64}$ ]] || fail "no hash for the LF file: $lf"
    [[ "$lf" == "$crlf" ]] || fail "LF hashes to $lf, CRLF to $crlf"
}

# cm_remote_repo: a repository in $cm_dir/remote on main (the remote), its URL in cm_remote_url, and a Dockerfile for
# the stub's export in $cm_dir/remote-dockerfile.
cm_remote_repo() {
    cm_git_repo "$cm_dir/remote" 'FROM scratch\n'
    cm_remote_url="file://$cm_dir/remote"
    cm_remote_id=$(printf "%s" "$cm_dir/remote" | tr "A-Z" "a-z")
    printf 'FROM scratch\nRUN echo remote\n' >"$cm_dir/remote-dockerfile"
}

remote_build_exports_then_builds_from_the_export() {
    cm_setup remoteexport
    cm_with_git
    cm_remote_repo
    CM_REPO=$cm_remote_url cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    local sha head
    sha=$(cm_sha "$cm_dir/remote-dockerfile")
    head=$(cm_head "$cm_dir/remote")
    [[ "$(cm_calls | grep '^build ' | grep -v devcontainer.metadata)" == "$(lines "build -f- -o type=local,dest=TMPDIR $cm_remote_url#main:.devcontainer" \
        "build -t codeo-dev:codeo-tester-9bba5c53-home --label codeo.dockerfile.sha256=$sha --label codeo.ref=$head --label codeo.owner=tester --label codeo.repo=$cm_remote_id TMPDIR")" ]] \
        || fail "calls were: $(cm_calls)"
    [[ "$(<"$cm_dir/export-stdin")" == $'FROM scratch\nCOPY . /' ]] || fail "the export Dockerfile was: $(<"$cm_dir/export-stdin")"
    cm_export_gone "export"
    [[ "$cm_err" == *"built from ${head:0:12}, Dockerfile ${sha:0:12}"* ]] || fail "stderr was: $cm_err"
}

failed_export_builds_from_the_remote_with_the_ref_label_only() {
    cm_setup remotefail
    cm_with_git
    cm_remote_repo
    STUB_EXPORT_RC=1 CM_REPO=$cm_remote_url cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    local head
    head=$(cm_head "$cm_dir/remote")
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == "build -t codeo-dev:codeo-tester-9bba5c53-home --label codeo.ref=$head --label codeo.owner=tester --label codeo.repo=$cm_remote_id $cm_remote_url#main:.devcontainer" ]] \
        || fail "calls were: $(cm_calls)"
    [[ "$cm_err" == *"codeo-container: note: could not fetch $cm_remote_url#main:.devcontainer"*"building from the remote, the image will carry no Dockerfile hash"* ]] \
        || fail "no note: $cm_err"
    [[ "$cm_err" == *"built from ${head:0:12}, Dockerfile unknown"* ]] || fail "stderr was: $cm_err"
    cm_export_gone "export"
}

codeo_context_directory_outside_git_records_ref_unknown() {
    cm_setup ctxoutside
    cm_with_git
    mkdir -p "$cm_dir/ctx"
    printf 'FROM scratch\n' >"$cm_dir/ctx/Dockerfile"
    CM_CONTEXT="$cm_dir/ctx" cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == "build -t codeo-dev:codeo-tester-9bba5c53-home $(cm_labels "$cm_dir/ctx/Dockerfile" unknown) $cm_dir/ctx" ]] \
        || fail "calls were: $(cm_calls)"
    [[ "$cm_err" == *"built from unknown, Dockerfile $(cm_sha "$cm_dir/ctx/Dockerfile" | cut -c1-12)"* ]] || fail "stderr was: $cm_err"
}

docker_run_passes_the_labels_as_env() {
    cm_setup runenv
    STUB_IMAGE=present STUB_LABEL_SHA=aaa111 STUB_LABEL_REF=bbb222 cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" == "$(lines "$l_info" "$l_inspect" "$l_ps" "$l_legacy" "$l_ps" "$l_image" "$l_iown" "$l_irepo" "$l_lsha" "$l_lref" \
        "$l_vol" "${l_run/-e CODEO_IMAGE_DOCKERFILE_SHA256= -e CODEO_IMAGE_REF=/-e CODEO_IMAGE_DOCKERFILE_SHA256=aaa111 -e CODEO_IMAGE_REF=bbb222}" \
        "$l_chown" "$l_test" "$l_clone" "$l_start")" ]] || fail "calls were: $(cm_calls)"
}

docker_run_passes_empty_env_for_an_unlabelled_image() {
    cm_setup runempty
    STUB_IMAGE=present cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" == "$(lines "$l_info" "$l_inspect" "$l_ps" "$l_legacy" "$l_ps" "$l_image" "$l_iown" "$l_irepo" "$l_lsha" "$l_lref" "$l_vol" "$l_run" "$l_chown" "$l_test" "$l_clone" "$l_start")" ]] \
        || fail "calls were: $(cm_calls)"
    [[ "$(cm_calls)" == *"-e CODEO_IMAGE_DOCKERFILE_SHA256= -e CODEO_IMAGE_REF= codeo-dev:codeo-tester-9bba5c53-home sleep"* ]] || fail "no empty env: $(cm_calls)"
    cm_setup runnovalue
    STUB_IMAGE=present STUB_LABEL_SHA='<no value>' STUB_LABEL_REF='<no value>' cm_run home
    [[ "$(cm_calls)" == *"-e CODEO_IMAGE_DOCKERFILE_SHA256= -e CODEO_IMAGE_REF= codeo-dev:codeo-tester-9bba5c53-home sleep"* ]] || fail "<no value> was passed on: $(cm_calls)"
}


# cm_stub_ls_remote: a git on the stub PATH whose ls-remote records the prompt settings in $cm_dir/git-env and answers a
# fixed commit; every other subcommand exits 0.
cm_stub_ls_remote() {
    mkdir -p "$cm_dir/gitbin"
    cat >"$cm_dir/gitbin/git" <<'STUB'
#!/bin/bash
d=${0%/gitbin/git}
if [[ "$1 $2 $3" == "config --get core.sshCommand" ]]; then
    [[ -n "${STUB_SSH_CONFIG:-}" ]] || exit 1
    echo "$STUB_SSH_CONFIG"
    exit 0
fi
if [[ "$1" == ls-remote ]]; then
    echo "${GIT_TERMINAL_PROMPT-unset}|${GIT_SSH_COMMAND-unset}" >"$d/git-env"
    printf '0123456789abcdef0123456789abcdef01234567\trefs/heads/main\n'
fi
exit 0
STUB
    chmod +x "$cm_dir/gitbin/git"
    cm_git_bin="$cm_dir/gitbin"
}

remote_ref_runs_git_with_prompts_off() {
    cm_setup refprompt
    cm_stub_ls_remote
    CM_REPO=https://example.com/r.git cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(<"$cm_dir/git-env")" == "0|ssh -oBatchMode=yes" ]] || fail "git-env was: $(<"$cm_dir/git-env")"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == *"--label codeo.ref=0123456789abcdef0123456789abcdef01234567"* ]] || fail "calls were: $(cm_calls)"
}

remote_ref_keeps_the_engineers_ssh_command() {
    cm_setup refssh
    cm_stub_ls_remote
    CM_SSH='ssh -i /k' CM_REPO=https://example.com/r.git cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(<"$cm_dir/git-env")" == "0|ssh -i /k -oBatchMode=yes" ]] || fail "git-env was: $(<"$cm_dir/git-env")"
}

an_interrupted_build_leaves_no_export_directory() {
    local sig rc sigs="TERM:143" probe=0
    # A background bash inherits SIGINT as ignored, and a signal ignored at entry cannot be trapped.
    bash -c 'trap "exit 42" INT; kill -INT $$; exit 0' || probe=$?
    if ((probe == 42)); then
        sigs="TERM:143 INT:130"
    else
        echo "skip: SIGINT is ignored here, the INT half cannot run"
    fi
    for sig in $sigs; do
        cm_setup "interrupt${sig%%:*}"
        STUB_BUILD_KILL=${sig%%:*} cm_run home
        rc=${sig##*:}
        ((cm_rc == rc)) || fail "${sig%%:*}: exited $cm_rc, want $rc: $cm_err"
        cm_export_gone "${sig%%:*}"
        [[ "$(cm_calls)" != *$'\nrun '* ]] || fail "${sig%%:*}: a container was run: $(cm_calls)"
    done
}

a_failed_final_build_keeps_its_status_and_cleans_up() {
    cm_setup buildrc
    STUB_BUILD_RC=7 cm_run home
    ((cm_rc == 7)) || fail "exited $cm_rc, want 7: $cm_err"
    cm_export_gone "export"
    [[ "$(cm_calls)" != *$'\nrun '* ]] || fail "a container was run: $(cm_calls)"
}

an_export_without_a_dockerfile_builds_from_the_remote() {
    cm_setup nodockerfile
    STUB_EXPORT_NO_DOCKERFILE=1 cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == "build -t codeo-dev:codeo-tester-9bba5c53-home --label codeo.ref=unknown --label codeo.owner=tester --label codeo.repo=kbajpai/codeo $url#main:.devcontainer" ]] \
        || fail "calls were: $(cm_calls)"
    [[ "$cm_err" == *"codeo-container: note: the fetched $url#main:.devcontainer holds no Dockerfile (a .dockerignore may exclude it); building from the remote, the image will carry no Dockerfile hash"* ]] \
        || fail "no note: $cm_err"
    cm_export_gone "export"
}

remote_ref_uses_core_sshcommand() {
    cm_setup refcore
    cm_stub_ls_remote
    STUB_SSH_CONFIG='ssh -i /c' CM_REPO=https://example.com/r.git cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(<"$cm_dir/git-env")" == "0|ssh -i /c -oBatchMode=yes" ]] || fail "git-env was: $(<"$cm_dir/git-env")"
    cm_setup refcore2
    cm_stub_ls_remote
    STUB_SSH_CONFIG='ssh -i /c' CM_SSH='ssh -i /k' CM_REPO=https://example.com/r.git cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(<"$cm_dir/git-env")" == "0|ssh -i /k -oBatchMode=yes" ]] || fail "git-env was: $(<"$cm_dir/git-env")"
}

remote_ref_leaves_git_ssh_alone() {
    cm_setup refgitssh
    cm_stub_ls_remote
    CM_GIT_SSH=/opt/myssh CM_REPO=https://example.com/r.git cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(<"$cm_dir/git-env")" == "0|unset" ]] || fail "git-env was: $(<"$cm_dir/git-env")"
    [[ "$(cm_calls | grep '^build -t .*--label codeo\.')" == *"--label codeo.ref=0123456789abcdef0123456789abcdef01234567"* ]] || fail "calls were: $(cm_calls)"
}

build_adds_the_devcontainer_metadata_label() {
    cm_setup meta
    cm_run issue 5 feat/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    local calls label_at build_at run_at
    calls=$(cm_calls)
    build_at=$(printf '%s\n' "$calls" | grep -n '^build -t .*--label codeo\.' | head -n1 | cut -d: -f1 || true)
    label_at=$(printf '%s\n' "$calls" | grep -n '^build -t .*--label devcontainer.metadata=' | head -n1 | cut -d: -f1 || true)
    run_at=$(printf '%s\n' "$calls" | grep -n '^run -d ' | head -n1 | cut -d: -f1 || true)
    if [[ -z "$label_at" || -z "$build_at" || -z "$run_at" ]] || ((label_at <= build_at || label_at >= run_at)); then fail "no label build between build and run: $calls"; fi
    [[ "$calls" == *'--label devcontainer.metadata=[{"workspaceFolder":"/workspaces/codeo-5"'* ]] || fail "label was wrong: $calls"
    [[ "$calls" != *'--entrypoint jq'* ]] || fail "ran jq inside untrusted image instead of host jq: $calls"
    [[ "$cm_err" != *"note: no devcontainer.metadata"* ]] || fail "unexpected note: $cm_err"
}

metadata_is_skipped_with_one_note_when_jq_fails() {
    cm_setup metafail
    rm -f "$cm_dir/bin/jq"
    printf '#!/bin/bash\nexit 5\n' >"$cm_dir/bin/jq"
    chmod +x "$cm_dir/bin/jq"
    cm_run issue 5 feat/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" != *"--label devcontainer.metadata="* ]] || fail "a label was built: $(cm_calls)"
    [[ "$(printf '%s\n' "$cm_err" | grep -c 'note: no devcontainer.metadata')" == 1 ]] || fail "not one note: $cm_err"
    [[ "$cm_err" == *"plain JSON"* ]] || fail "note text: $cm_err"
    [[ "$cm_err" != *"arrive only after a rebuild"* ]] || fail "note still advises a rebuild alone: $cm_err"
    cm_setup metafail_nojq
    rm -f "$cm_dir/bin/jq"
    cm_run issue 5 feat/x
    ((cm_rc == 0)) || fail "missing jq exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" != *"--label devcontainer.metadata="* && "$(cm_calls)" != *"--entrypoint jq"* ]] || fail "missing jq built label or ran image jq: $(cm_calls)"
    [[ "$cm_err" == *"jq is not installed on the host"* ]] || fail "missing jq note text: $cm_err"
    cm_setup metamissing
    STUB_EXPORT_NO_DEVCONTAINER=1 cm_run issue 5 feat/x
    ((cm_rc == 0)) || fail "missing file exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" != *"--entrypoint jq"* ]] || fail "jq ran without a file: $(cm_calls)"
    [[ "$(printf '%s\n' "$cm_err" | grep -c 'note: no devcontainer.metadata')" == 1 ]] || fail "not one note (missing file): $cm_err"
}

a_reused_image_is_not_rebuilt_for_metadata() {
    cm_setup metareuse
    STUB_IMAGE=present cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" != *"devcontainer.metadata"* && "$(cm_calls)" != *"--entrypoint jq"* ]] || fail "calls were: $(cm_calls)"
}

exec_runs_the_command_in_the_home_clone() {
    cm_setup execrun
    echo running >"$cm_dir/state"
    cm_run exec home bash -c 'echo hi'
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" == "$(lines info "inspect --format {{.State.Running}} codeo-tester-9bba5c53-home" \
        "inspect --format {{index .Config.Labels \"codeo.owner\"}} codeo-tester-9bba5c53-home" "inspect --format {{index .Config.Labels \"codeo.repo\"}} codeo-tester-9bba5c53-home" \
        "exec -i -w /workspaces/codeo-home codeo-tester-9bba5c53-home bash -c echo hi")" ]] || fail "calls were: $(cm_calls)"
}

exec_passes_dash_arguments_verbatim() {
    cm_setup execdash
    echo running >"$cm_dir/state"
    cm_run exec home claude -p /codeo:init
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | tail -n 1)" == "exec -i -w /workspaces/codeo-home codeo-tester-9bba5c53-home claude -p /codeo:init" ]] || fail "calls were: $(cm_calls)"
}

exec_starts_a_stopped_home() {
    cm_setup execstopped
    echo stopped >"$cm_dir/state"
    cm_run exec home true
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | grep -n '^start codeo-tester-9bba5c53-home$' | cut -d: -f1)" == "$(($(cm_calls | grep -c '^inspect') + 2))" ]] || fail "start is not before the exec: $(cm_calls)"
    [[ "$(cm_calls | tail -n 1)" == "exec -i -w /workspaces/codeo-home codeo-tester-9bba5c53-home true" ]] || fail "calls were: $(cm_calls)"
}

exec_on_a_missing_home_names_the_command() {
    cm_setup execmissing
    cm_run exec home true
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ -n "$cm_err" && "$cm_err" != *$'\n'* && "$cm_err" == *"no container codeo-tester-9bba5c53-home: create it with 'bash codeo-container.sh home'"* ]] \
        || fail "stderr was: $cm_err"
    if grep -q '^exec' <(cm_calls); then fail "exec ran on a missing home: $(cm_calls)"; fi
}

exec_refuses_another_owners_home() {
    cm_setup execowner
    echo running >"$cm_dir/state"
    STUB_OWNER=someone-else cm_run exec home true
    ((cm_rc == 1)) || fail "exited $cm_rc, not 1"
    [[ "$cm_err" == *"codeo-tester-9bba5c53-home belongs to someone-else; nothing was touched"* ]] || fail "stderr was: $cm_err"
    if grep -q '^exec' <(cm_calls); then fail "exec ran in another owner's home: $(cm_calls)"; fi
}

exec_takes_only_home_and_a_command() {
    local args
    for args in "" "home" "5 true" "issue true"; do
        cm_setup execbad
        # shellcheck disable=SC2086
        cm_run exec $args
        ((cm_rc == 2)) || fail "'$args' exited $cm_rc, not 2"
        [[ "$cm_err" == *"usage: codeo-container.sh home"* ]] || fail "'$args' printed no usage: $cm_err"
        [[ -z "$(cm_calls)" ]] || fail "'$args' called docker: $(cm_calls)"
    done
}

exec_returns_the_commands_status() {
    cm_setup execstatus
    echo running >"$cm_dir/state"
    cm_run exec home exit-with-7
    ((cm_rc == 7)) || fail "exited $cm_rc, not 7"
}

exec_keeps_stdout_clean_when_it_starts_a_stopped_home() {
    local calls start_at exec_at
    cm_setup execstdout
    echo stopped >"$cm_dir/state"
    STUB_START_ECHO=1 cm_run exec home true
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ -z "$cm_out" ]] || fail "stdout was: $cm_out"
    [[ "$cm_err" == *codeo-tester-9bba5c53-home* ]] || fail "docker start's output was lost: $cm_err"
    calls=$(cm_calls)
    [[ "$calls" == *$'\nstart codeo-tester-9bba5c53-home\n'* ]] || fail "no start call: $calls"
    [[ "${calls%%$'\nstart codeo-tester-9bba5c53-home\n'*}" != *$'\nexec '* ]] || fail "an exec precedes the start: $calls"
    [[ "${calls##*$'\n'}" == "exec -i -w /workspaces/codeo-home codeo-tester-9bba5c53-home true" ]] || fail "the exec is not last: $calls"
}

# cm_nth <pattern>: the line number in the calls of the first call that matches the grep pattern.
cm_nth() { cm_calls | grep -n -- "$1" | head -n 1 | cut -d: -f1; }

home_syncs_before_start_script() {
    cm_setup homesync
    echo running >"$cm_dir/state"
    STUB_CLONE=present cm_run home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | tail -n 3)" == "$(lines "$l_tf" "$l_syncnp" "$l_start")" ]] || fail "calls were: $(cm_calls)"
    [[ "$cm_err" == *"home: stub sync"* && "$cm_out" != *"home: stub sync"* ]] || fail "the sync's lines are not on stderr only: out=$cm_out err=$cm_err"
}

shell_home_syncs_then_opens() {
    cm_setup shellhomesync
    echo running >"$cm_dir/state"
    cm_run shell home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls | tail -n 3)" == "$(lines "$l_tf" "$l_sync" "exec -i -w /workspaces/codeo-home codeo-tester-9bba5c53-home bash -l")" ]] || fail "calls were: $(cm_calls)"
    [[ "$cm_err" == *"home: stub sync"* ]] || fail "the sync's lines did not reach stderr: $cm_err"
}

open_home_syncs() {
    cm_setup openhomesync
    echo running >"$cm_dir/state"
    cm_code
    cm_run open home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    grep -qx "$l_sync" <(cm_calls) || fail "no sync exec: $(cm_calls)"
    if grep -qx "$l_syncnp" <(cm_calls); then fail "open passed --no-plugins: $(cm_calls)"; fi
    local s c
    s=$(grep -n '^code ' "$cm_dir/all" | cut -d: -f1)
    c=$(grep -n -x -- "$l_sync" "$cm_dir/all" | cut -d: -f1)
    [[ -n "$s" && -n "$c" ]] && ((c < s)) || fail "the sync did not precede the launch: $(<"$cm_dir/all")"
}

sync_home_verb() {
    cm_setup synchome
    echo stopped >"$cm_dir/state"
    cm_run sync home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$(cm_calls)" == "$(lines info "$l_inspect" "$l_gate" 'start codeo-tester-9bba5c53-home' "$l_tf" "$l_sync")" ]] || fail "calls were: $(cm_calls)"
    [[ "$(cm_calls | grep -c 'bash .devcontainer/scripts/home-sync.sh')" == 1 ]] || fail "not one sync exec: $(cm_calls)"
    [[ -z "$cm_out" ]] || fail "sync wrote to stdout: $cm_out"
    cm_run sync
    ((cm_rc == 2)) || fail "sync without home exited $cm_rc, not 2"
    cm_run sync 5
    ((cm_rc == 2)) || fail "sync 5 exited $cm_rc, not 2"
}

issue_does_not_sync() {
    cm_setup issuenosync
    cm_run issue 113 feat/113-x
    ((cm_rc == 0)) || fail "issue exited $cm_rc: $cm_err"
    if grep -q 'home-sync.sh' <(cm_calls); then fail "issue synced: $(cm_calls)"; fi
    echo running >"$cm_dir/state"
    : >"$cm_dir/calls"
    cm_run shell 113
    ((cm_rc == 0)) || fail "shell 113 exited $cm_rc: $cm_err"
    if grep -q 'home-sync.sh' <(cm_calls); then fail "shell 113 synced: $(cm_calls)"; fi
}

# start_line <name> [<-e flags>]: the start script's exec of issue container codeo-tester-<name> (staged from base branch by default).
start_line() { printf 'exec -e CODEO_CLONE_DIR=/workspaces/codeo-%s %s-w /workspaces/codeo-%s codeo-tester-9bba5c53-%s bash /run/codeo-base-scripts/.devcontainer/scripts/devcontainer-start.sh' "$1" "${2:-}" "$1" "$1"; }

t_issue_agy_passes_host_mode_to_start() {
    cm_setup hostmodeagy
    CM_HOST_MODE=agy cm_run issue 5 fix/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    grep -qx "$(start_line 5 '-e CODEO_HOST_MODE=agy ')" <(cm_calls) || fail "start exec: $(cm_calls)"
    # CODEO_HOST_MODE unset or empty: the engine file beside the script says
    local v
    for v in unset empty; do
        cm_setup "hostmodefile$v"
        mkdir -p "$cm_dir/s"
        echo agy >"$cm_dir/s/engine"
        if [[ $v == empty ]]; then CM_HOST_MODE='' cm_run issue 5 fix/x; else cm_run issue 5 fix/x; fi
        ((cm_rc == 0)) || fail "$v: exited $cm_rc: $cm_err"
        grep -qx "$(start_line 5 '-e CODEO_HOST_MODE=agy ')" <(cm_calls) || fail "$v: start exec: $(cm_calls)"
    done
}

t_issue_claude_passes_no_host_mode() {
    cm_setup hostmodeclaude
    cm_run issue 5 fix/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    grep -qx "$(start_line 5)" <(cm_calls) || fail "start exec: $(cm_calls)"
    if grep -q 'CODEO_HOST_MODE' <(cm_calls); then fail "passed: $(cm_calls)"; fi
    # CODEO_HOST_MODE=claude beats an agy engine file
    cm_setup hostmodeclaudefile
    mkdir -p "$cm_dir/s"
    echo agy >"$cm_dir/s/engine"
    CM_HOST_MODE=claude cm_run issue 5 fix/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    if grep -q 'CODEO_HOST_MODE' <(cm_calls); then fail "passed over CODEO_HOST_MODE=claude: $(cm_calls)"; fi
}

t_shell_never_passes_host_mode() {
    cm_setup hostmodeshell
    echo running >"$cm_dir/state"
    CM_HOST_MODE=agy cm_run shell home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    grep -qx 'exec -i -w /workspaces/codeo-home codeo-tester-9bba5c53-home bash -l' <(cm_calls) || fail "shell exec: $(cm_calls)"
    grep -qx 'exec -e CODEO_HOST_MODE=agy -w /workspaces/codeo-home codeo-tester-9bba5c53-home bash .devcontainer/scripts/home-sync.sh' <(cm_calls) || fail "sync exec: $(cm_calls)"
    : >"$cm_dir/calls"
    mkdir -p "$cm_dir/s"
    echo agy >"$cm_dir/s/engine"
    cm_run shell home
    if grep -q CODEO_HOST_MODE <(grep 'bash -l' <(cm_calls)); then fail "shell exec from the engine file: $(cm_calls)"; fi
    : >"$cm_dir/calls"
    cm_run exec home true
    grep -qx 'exec -i -e CODEO_HOST_MODE=agy -w /workspaces/codeo-home codeo-tester-9bba5c53-home true' <(cm_calls) || fail "exec verb: $(cm_calls)"
}

# A pool or service host: its narrowed PATH says nothing about the engine, only the saved engine file does.
t_service_host_ignores_path() {
    cm_setup hostmodepath
    printf '#!/bin/bash\nexit 0\n' >"$cm_dir/bin/agy"
    chmod +x "$cm_dir/bin/agy"
    cm_run issue 5 fix/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    if grep -q 'CODEO_HOST_MODE' <(cm_calls); then fail "detected from PATH: $(cm_calls)"; fi
    cm_setup hostmodepathfile
    printf '#!/bin/bash\nexit 0\n' >"$cm_dir/bin/agy"
    chmod +x "$cm_dir/bin/agy"
    mkdir -p "$cm_dir/s"
    echo agy >"$cm_dir/s/engine"
    cm_run issue 5 fix/x
    ((cm_rc == 0)) || fail "file: exited $cm_rc: $cm_err"
    grep -qx "$(start_line 5 '-e CODEO_HOST_MODE=agy ')" <(cm_calls) || fail "file: start exec: $(cm_calls)"
}

# A service installed from another codeo home (or checkout) still sees the machine's saved engine file:
# CODEO_SERVE_HOME, beside the script, CODEO_HOME, then the default home; CODEO_HOST_MODE still beats all of them.
t_service_host_reads_saved_engine_across_homes() {
    # 1. CODEO_SERVE_HOME holds engine=agy while $script_dir has none
    cm_setup hostmodeservehome
    mkdir -p "$cm_dir/serve"
    echo agy >"$cm_dir/serve/engine"
    CM_SERVE_HOME="$cm_dir/serve" cm_run issue 5 fix/x
    ((cm_rc == 0)) || fail "serve_home: exited $cm_rc: $cm_err"
    grep -qx "$(start_line 5 '-e CODEO_HOST_MODE=agy ')" <(cm_calls) || fail "serve_home: start exec: $(cm_calls)"
    # 2. CODEO_SERVE_HOME holds engine=claude, beating default_home's engine=agy
    cm_setup hostmodeservebeatsdef
    mkdir -p "$cm_dir/serve" "$cm_dir/.local/share/codeo"
    echo claude >"$cm_dir/serve/engine"
    echo agy >"$cm_dir/.local/share/codeo/engine"
    CM_SERVE_HOME="$cm_dir/serve" cm_run issue 5 fix/x
    ((cm_rc == 0)) || fail "serve_beats_def: exited $cm_rc: $cm_err"
    if grep -q 'CODEO_HOST_MODE' <(cm_calls); then fail "serve_beats_def: default_home beat serve_home: $(cm_calls)"; fi
    # 3. Service installed in another codeo home with no engine there falls back to default_home (~/.local/share/codeo/engine)
    cm_setup hostmodeotherhome
    mkdir -p "$cm_dir/other-serve" "$cm_dir/.local/share/codeo"
    echo agy >"$cm_dir/.local/share/codeo/engine"
    CM_SERVE_HOME="$cm_dir/other-serve" cm_run issue 5 fix/x
    ((cm_rc == 0)) || fail "other_home: exited $cm_rc: $cm_err"
    grep -qx "$(start_line 5 '-e CODEO_HOST_MODE=agy ')" <(cm_calls) || fail "other_home: start exec: $(cm_calls)"
    # 4. Legacy ~/codeo/engine is also found when CODEO_SERVE_HOME and $script_dir have no engine
    cm_setup hostmodelegacyhome
    mkdir -p "$cm_dir/other-serve" "$cm_dir/codeo"
    echo agy >"$cm_dir/codeo/engine"
    CM_SERVE_HOME="$cm_dir/other-serve" cm_run issue 5 fix/x
    ((cm_rc == 0)) || fail "legacy_home: exited $cm_rc: $cm_err"
    grep -qx "$(start_line 5 '-e CODEO_HOST_MODE=agy ')" <(cm_calls) || fail "legacy_home: start exec: $(cm_calls)"
    # 5. Explicit CODEO_HOST_MODE=claude still overrides CODEO_SERVE_HOME and default_home engine=agy
    cm_setup hostmodeexplicit
    mkdir -p "$cm_dir/serve" "$cm_dir/.local/share/codeo"
    echo agy >"$cm_dir/serve/engine"
    echo agy >"$cm_dir/.local/share/codeo/engine"
    CM_HOST_MODE=claude CM_SERVE_HOME="$cm_dir/serve" cm_run issue 5 fix/x
    ((cm_rc == 0)) || fail "explicit: exited $cm_rc: $cm_err"
    if grep -q 'CODEO_HOST_MODE' <(cm_calls); then fail "explicit: passed over CODEO_HOST_MODE=claude: $(cm_calls)"; fi
}

t_quiet_shows_rerun_line() {
    cm_setup rerunline
    # cap_notices filters the captured log with awk.
    ln -sf "$(command -v awk)" "$cm_dir/bin/awk"
    local line='devcontainer-start: to re-run this script: CODEO_HOST_MODE=agy bash .devcontainer/scripts/devcontainer-start.sh'
    STUB_START_ERR=$'start noise\n'"$line" CM_HOST_MODE=agy cm_run issue 5 fix/x
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ $cm_err == *"$line"* ]] || fail "no re-run line: $cm_err"
    [[ $cm_err != *'start noise'* ]] || fail "the output was not quiet: $cm_err"
}

env_forwarded_when_set() {
    local e='-e CODEO_HOME_SYNC=off -e CODEO_HOME_SYNC_TIMEOUT=3'
    cm_setup envfwd
    echo running >"$cm_dir/state"
    CM_HOME_SYNC=off CM_HOME_SYNC_TIMEOUT=3 STUB_CLONE=present cm_run home
    ((cm_rc == 0)) || fail "home exited $cm_rc: $cm_err"
    grep -qx "exec $e -w /workspaces/codeo-home codeo-tester-9bba5c53-home bash .devcontainer/scripts/devcontainer-start.sh" <(cm_calls) || fail "start exec: $(cm_calls)"
    # CODEO_HOME_SYNC=off: the script is present, so the sync exec still runs (the script itself honours off) and carries the variables
    grep -qx "exec $e -w /workspaces/codeo-home codeo-tester-9bba5c53-home bash .devcontainer/scripts/home-sync.sh --no-plugins" <(cm_calls) || fail "sync exec: $(cm_calls)"
    : >"$cm_dir/calls"
    CM_HOME_SYNC=off CM_HOME_SYNC_TIMEOUT=3 cm_run shell home
    grep -qx "exec -i $e -w /workspaces/codeo-home codeo-tester-9bba5c53-home bash -l" <(cm_calls) || fail "shell exec: $(cm_calls)"
    : >"$cm_dir/calls"
    CM_HOME_SYNC=off CM_HOME_SYNC_TIMEOUT=3 cm_run exec home true
    grep -qx "exec -i $e -w /workspaces/codeo-home codeo-tester-9bba5c53-home true" <(cm_calls) || fail "exec home exec: $(cm_calls)"
    : >"$cm_dir/calls"
    CM_HOME_SYNC_TIMEOUT=3 cm_run shell home
    grep -qx "exec -i -e CODEO_HOME_SYNC_TIMEOUT=3 -w /workspaces/codeo-home codeo-tester-9bba5c53-home bash -l" <(cm_calls) || fail "only the timeout: $(cm_calls)"
    : >"$cm_dir/calls"
    cm_run home
    if grep -q 'CODEO_HOME_SYNC' <(cm_calls); then fail "variables forwarded though unset: $(cm_calls)"; fi
    : >"$cm_dir/calls"
    cm_run exec home true
    if grep -q 'CODEO_HOME_SYNC' <(cm_calls); then fail "exec forwarded unset variables: $(cm_calls)"; fi
}

env_forwarded_to_the_sync_of_sync_and_open() {
    local e='-e CODEO_HOME_SYNC=off -e CODEO_HOME_SYNC_TIMEOUT=3'
    local want="exec $e -w /workspaces/codeo-home codeo-tester-9bba5c53-home bash .devcontainer/scripts/home-sync.sh"
    cm_setup envfwdsync
    echo running >"$cm_dir/state"
    CM_HOME_SYNC=off CM_HOME_SYNC_TIMEOUT=3 cm_run sync home
    ((cm_rc == 0)) || fail "sync home exited $cm_rc: $cm_err"
    grep -qx "$want" <(cm_calls) || fail "sync home exec: $(cm_calls)"
    : >"$cm_dir/calls"
    cm_code
    CM_HOME_SYNC=off CM_HOME_SYNC_TIMEOUT=3 cm_run open home
    ((cm_rc == 0)) || fail "open home exited $cm_rc: $cm_err"
    grep -qx "$want" <(cm_calls) || fail "open home sync exec: $(cm_calls)"
}

clone_without_script_notice() {
    local notice='home: not synced: this clone has no .devcontainer/scripts/home-sync.sh; run git pull in it once'
    cm_setup noscript
    echo running >"$cm_dir/state"
    STUB_NO_SYNC_SCRIPT=1 cm_run shell home
    ((cm_rc == 0)) || fail "exited $cm_rc: $cm_err"
    [[ "$cm_err" == "$notice" ]] || fail "stderr was: $cm_err"
    if grep -q 'home-sync.sh$' <(cm_calls | grep -v ' test -f '); then fail "the missing script was run: $(cm_calls)"; fi
    STUB_NO_SYNC_SCRIPT=1 CM_HOME_SYNC=off cm_run shell home
    ((cm_rc == 0)) || fail "off exited $cm_rc: $cm_err"
    [[ -z "$cm_err" ]] || fail "off was not silent: $cm_err"
}

sync_failure_is_not_fatal() {
    cm_setup syncfail
    echo running >"$cm_dir/state"
    STUB_SYNC_RC=9 cm_run sync home
    ((cm_rc == 0)) || fail "sync home exited $cm_rc: $cm_err"
    STUB_SYNC_RC=9 STUB_CLONE=present cm_run home
    ((cm_rc == 0)) || fail "home exited $cm_rc: $cm_err"
    [[ "$(cm_calls | tail -n 1)" == "$l_start" ]] || fail "the start script did not run: $(cm_calls)"
    STUB_SYNC_RC=9 cm_run shell home
    ((cm_rc == 0)) || fail "shell home exited $cm_rc: $cm_err"
}

home_from_feature_branch_or_crlf_git_builds_from_remote() {
    cm_setup "$current"
    mkdir -p "$cm_dir/checkout/.devcontainer" "$cm_dir/gbin"
    printf 'FROM ubuntu:26.04\n' > "$cm_dir/checkout/.devcontainer/Dockerfile"
    # Feature branch with CRLF (as a Windows-mounted WSL2 clone can emit) must build from the remote.
    printf '#!/bin/bash\nif [[ "$*" == *"branch --show-current"* ]]; then printf "feat/294-x\\r\\n"; exit 0; fi\nexit 0\n' > "$cm_dir/gbin/git"
    chmod +x "$cm_dir/gbin/git"
    cm_git_bin="$cm_dir/gbin" CM_CHECKOUT="$cm_dir/checkout" cm_run home
    [[ "$cm_rc" == 0 ]] || fail "feature branch exit $cm_rc: $cm_err"
    [[ "$cm_err" == *"building codeo-dev:codeo-tester-9bba5c53-home from $url#main:.devcontainer (the remote branch main: the local checkout is on feat/294-x)"* ]] \
        || fail "did not build from remote on feature branch: $cm_err"
    # Base branch with CRLF matches main and builds from the local checkout.
    cm_setup "$current-main"
    mkdir -p "$cm_dir/checkout/.devcontainer" "$cm_dir/gbin"
    printf 'FROM ubuntu:26.04\n' > "$cm_dir/checkout/.devcontainer/Dockerfile"
    printf '#!/bin/bash\nif [[ "$*" == *"branch --show-current"* ]]; then printf "main\\r\\n"; exit 0; fi\nexit 0\n' > "$cm_dir/gbin/git"
    chmod +x "$cm_dir/gbin/git"
    cm_git_bin="$cm_dir/gbin" CM_CHECKOUT="$cm_dir/checkout" cm_run home
    [[ "$cm_rc" == 0 ]] || fail "main crlf exit $cm_rc: $cm_err"
    [[ "$cm_err" == *"building codeo-dev:codeo-tester-9bba5c53-home from $cm_dir/checkout/.devcontainer (the local checkout)"* ]] \
        || fail "main crlf did not use local checkout: $cm_err"
}

open_runtime_notes_cover_override_inspect_fail_and_bad_code() {
    # 1. Invalid CODEO_CODE names CODEO_CODE instead of saying "no VS Code CLI (code) found".
    cm_setup openbadcode
    echo running >"$cm_dir/state"
    CM_CODE=/no/such/code-cli cm_run open home
    ((cm_rc == 1)) || fail "bad CODEO_CODE exited $cm_rc, want 1: $cm_err"
    [[ "$cm_err" == *"CODEO_CODE (/no/such/code-cli) is not an executable program"* ]] || fail "bad CODEO_CODE stderr: $cm_err"
    [[ "$cm_err" != *"no VS Code CLI (code) found"* ]] || fail "misleading code CLI note: $cm_err"

    # 2. Missing metadata with --override includes --override in the rebuild hint.
    cm_setup openoverride
    echo running >"$cm_dir/state"
    echo bob >"$cm_dir/owner"
    cm_code
    # Create a no-op tracker stub so --override records cleanly.
    printf '#!/usr/bin/env bash\nexit 0\n' >"$cm_dir/track.sh"
    chmod +x "$cm_dir/track.sh"
    STUB_META='' CM_TRACK="$cm_dir/track.sh" cm_run open 12 --override pairing
    ((cm_rc == 0)) || fail "open override exited $cm_rc: $cm_err"
    [[ "$cm_err" == *"codeo issue 12 --rebuild --override \"pairing\""* ]] || fail "rebuild hint missing --override: $cm_err"

    # 3. Real jq filter omits remoteUser when null.
    local rendered
    rendered=$(jq -c --arg wf /workspaces/codeo-5 '[((if .remoteUser != null then {remoteUser: .remoteUser} else {} end) + {workspaceFolder: $wf, customizations: {vscode: {extensions: (.customizations.vscode.extensions // []), settings: (.customizations.vscode.settings // {})}}, postAttachCommand: "bash .devcontainer/scripts/window-title.sh || true"})]' <<<'{}')
    [[ "$rendered" != *remoteUser* ]] || fail "null remoteUser was not omitted: $rendered"
}

cases=(
    t_issue_agy_passes_host_mode_to_start
    t_issue_claude_passes_no_host_mode
    t_shell_never_passes_host_mode
    t_service_host_ignores_path
    t_service_host_reads_saved_engine_across_homes
    t_quiet_shows_rerun_line
    build_adds_the_devcontainer_metadata_label
    metadata_is_skipped_with_one_note_when_jq_fails
    a_reused_image_is_not_rebuilt_for_metadata
    an_interrupted_build_leaves_no_export_directory
    a_failed_final_build_keeps_its_status_and_cleans_up
    an_export_without_a_dockerfile_builds_from_the_remote
    remote_ref_uses_core_sshcommand
    remote_ref_leaves_git_ssh_alone
    shell_opens_bash_in_the_clone
    shell_starts_a_stopped_container_first
    open_attaches_at_the_clone_folder
    open_starts_a_stopped_container_first
    open_writes_the_window_title_in_the_container
    open_of_a_container_without_metadata_prints_one_rebuild_note
    open_over_ssh_without_codeo_ssh_host_stops_in_one_line
    open_over_ssh_names_the_host_in_the_uri
    open_rejects_a_bad_codeo_ssh_host
    open_without_a_vscode_cli_prints_the_fallback_and_exits_1
    open_of_a_container_whose_label_docker_reports_as_no_value_prints_the_rebuild_note
    open_with_a_bad_codeo_ssh_host_starts_nothing_and_records_nothing
    open_over_ssh_with_no_vscode_cli_prints_the_fallback_not_the_host_demand
    open_with_a_codeo_code_that_is_not_a_program_prints_the_fallback
    open_runs_a_codeo_code_path_with_spaces_quoted
    open_of_a_missing_container_names_the_create_command
    shell_on_a_missing_container_names_the_command_that_creates_it
    shell_rejects_anything_but_home_or_a_number
    usage_errors_exit_2_and_run_no_docker
    docker_that_is_not_there_is_one_line
    docker_failure_shows_dockers_own_reason
    home_creates_builds_clones_and_starts
    home_rerun_on_a_running_container_creates_nothing
    home_starts_a_stopped_container
    rebuild_removes_the_container_and_keeps_the_volumes
    home_reports_a_failed_clone_as_one_line
    the_script_is_committed_executable_with_a_bash_shebang
    home_builds_from_a_local_context_when_codeo_context_is_set
    home_says_the_remote_when_there_is_no_local_checkout
    home_builds_from_the_dockerfile_beside_the_script
    codeo_checkout_names_the_clone
    codeo_context_wins_over_a_local_checkout
    an_explicit_repo_url_skips_the_local_checkout
    issue_builds_locally_only_on_the_checkouts_branch
    home_off_the_base_branch_builds_from_the_remote
    a_detached_head_reads_no_branch
    a_dockerfile_outside_any_work_tree_reads_no_branch
    unusable_git_gives_a_readable_reason
    a_checkout_path_with_a_space_builds_locally
    an_exported_cdpath_does_not_hide_a_relative_checkout
    no_build_line_when_the_image_exists
    build_labels_the_image_with_the_dockerfile_hash_and_ref
    build_prints_built_from_commit_and_hash
    dirty_checkout_appends_dirty
    crlf_dockerfile_hashes_like_lf
    remote_build_exports_then_builds_from_the_export
    failed_export_builds_from_the_remote_with_the_ref_label_only
    remote_ref_runs_git_with_prompts_off
    remote_ref_keeps_the_engineers_ssh_command
    codeo_context_directory_outside_git_records_ref_unknown
    docker_run_passes_the_labels_as_env
    docker_run_passes_empty_env_for_an_unlabelled_image
    identity_is_passed_to_the_start_script_only
    identity_falls_back_to_the_host_environment_then_to_nothing
    a_host_with_only_a_name_passes_only_the_name
    issue_without_docker_is_one_line
    issue_uses_the_numbered_name_and_the_branch
    issue_rejects_unsafe_numbers_and_branches
    issue_rebuild_and_rerun_follow_home
    issue_records_the_rows_after_the_container_is_made
    issue_without_a_build_records_no_image_row
    a_refused_confirm_stops_before_build_and_run
    yes_goes_to_confirm
    rebuild_marks_the_old_rows_removed_before_the_new_ones
    rebuild_own_container_does_not_prompt
    rebuild_leaves_the_image_row
    rebuild_without_a_container_still_confirms
    an_existing_container_is_warned_about_and_refused_without_the_tracker
    home_and_shell_never_call_the_tracker
    a_missing_tracker_is_noted_and_creation_goes_on
    the_tracker_beside_a_bare_script_name_is_found
    a_tracker_that_fails_does_not_fail_the_creation
    the_missing_tracker_note_prints_once
    the_tracker_runs_with_the_default_repository_when_none_is_set
    the_tracker_runs_with_a_set_repository_unchanged
    issue_on_a_running_container_is_refused
    issue_on_a_stopped_container_is_refused_and_not_started
    issue_rebuild_on_a_matching_clone_goes_ahead
    issue_rebuild_on_another_branch_is_refused
    issue_on_a_volume_left_without_its_container_checks_the_branch
    home_rerun_still_runs_the_start_script_on_an_existing_container
    a_mac_without_the_command_line_tools_never_calls_git
    a_mac_with_the_command_line_tools_reads_git
    a_non_mac_host_reads_git_whatever_xcode_select_says
    identity_comes_from_the_global_config_not_the_current_directory
    shell_without_a_terminal_passes_i_only
    script_uses_only_bash_3_2_and_bsd_constructs
    docs_readme_documents_the_command_line_route
    docs_readme_states_the_hostname_difference
    docs_readme_says_removal_leaves_the_image
    docs_readme_describes_the_logins_as_todo_lines
    docs_readme_says_issue_refuses_an_existing_container
    docs_readme_describes_codeo_context_as_the_devcontainer_directory
    docs_readme_states_the_order_of_the_three_sources
    docs_readme_lists_init_among_the_differences
    docs_changelog_names_cmd_mode
    exec_runs_the_command_in_the_home_clone
    exec_passes_dash_arguments_verbatim
    exec_starts_a_stopped_home
    exec_on_a_missing_home_names_the_command
    exec_refuses_another_owners_home
    exec_takes_only_home_and_a_command
    exec_returns_the_commands_status
    exec_keeps_stdout_clean_when_it_starts_a_stopped_home
    home_syncs_before_start_script
    shell_home_syncs_then_opens
    open_home_syncs
    sync_home_verb
    issue_does_not_sync
    env_forwarded_when_set
    env_forwarded_to_the_sync_of_sync_and_open
    clone_without_script_notice
    sync_failure_is_not_fatal
    home_from_feature_branch_or_crlf_git_builds_from_remote
    open_runtime_notes_cover_override_inspect_fail_and_bad_code
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
