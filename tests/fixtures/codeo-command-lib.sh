# shellcheck shell=bash
# Shared helpers for the tests/codeo-command*.test.sh files: the scratch directory and its cleanup, the shared tool mirror,
# the stubbed host (cm_setup), the runner (cm_run) and every helper used by cases of more than one of those files. Sourced; defines functions and variables, runs no case.
# Sets repo, script, bash_abs, failures, current, scratch, mirror and cm_sys_shared, and installs the EXIT trap that
# removes the scratch directory.

# shellcheck source=system-mirror.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/fixtures/system-mirror.sh"

repo_root() { cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd; }
repo=$(repo_root)
# shellcheck source=../portable-helpers.sh
source "$repo/tests/portable-helpers.sh"
script="$repo/.devcontainer/codeo"
bash_abs=$(command -v bash)

# cm_run forwards these from the caller (a per-call prefix such as CODEO_SBX=true cm_run ...); drop what the host has set.
unset CODEO_REPO_URL CODEO_RAW_URL CODEO_SBX CODEO_SBX_IMAGE CODEO_CHECKOUT CODEO_CONTEXT CODEO_HOME_CLONE CODEO_HOME_SYNC CODEO_SERVE_HOME CODEO_ROOT CODEO_NO_GH_AUTH
# The developer's own engine selection must not reach a case either; a case that wants one sets it itself.
unset CODEO_HOST_MODE CODEO_AGY_PLUGINS_DIR ANTIGRAVITY_AGENT ANTIGRAVITY_CONVERSATION_ID

failures=0
current=""

# No token from the contributor's own environment may reach a case; a case that wants one sets it itself.
unset GH_TOKEN GITHUB_TOKEN STUB_GH_TOKEN

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d) && scratch=$(cd "$scratch" && pwd -P) || exit 1
trap 'rm -rf "$scratch"' EXIT
mirror="$scratch/system"
system_mirror "$mirror"

# cm_sys_shared: the tool links every case needs, built once here from the mirror. It holds links to the plain system
# tools codeo and the stubs use, and never docker, sbx, git or curl, so a program a case removes from bin/ is missing
# whatever the host has installed. A case never touches it: cm_sys copies it.
cm_sys_shared="$scratch/sys-shared"
mkdir -p "$cm_sys_shared"
for cm_t in env cat grep sed sort cut head tail tr wc mkdir mv cp rm chmod mktemp readlink \
    dirname basename ls sleep date find id cmp awk tee; do
    # A fixed list of plain tools, never a host-only sbx, docker or code, so the mirror's copy is the same one.
    cm_p=$(PATH="$mirror" command -v "$cm_t" 2>/dev/null) || continue
    ln -sf "$cm_p" "$cm_sys_shared/$cm_t"
done
# These come from the host's own PATH: a Mac's /usr/bin and /bin hold bash 3.2, no flock, and maybe no jq or sha256sum.
ln -sf "$bash_abs" "$cm_sys_shared/bash"
for cm_t in flock jq sha256sum; do
    cm_p=$(command -v "$cm_t" 2>/dev/null) || continue
    ln -sf "$cm_p" "$cm_sys_shared/$cm_t"
done
# shasum is a script that looks beside itself, so it gets a wrapper, not a link.
if cm_p=$(command -v shasum 2>/dev/null); then
    printf '#!/bin/sh\nexec "%s" "$@"\n' "$cm_p" >"$cm_sys_shared/shasum"
    chmod +x "$cm_sys_shared/shasum"
fi
unset cm_t cm_p

# cm_sys: $cm_dir/sys is a private copy of cm_sys_shared (a real directory of links), so a case that removes a tool
# from it deletes from its own copy only. A second setup under the same name starts from a whole copy again: the old
# sys/ goes first, because cp -a into a directory that exists would nest sys-shared inside it and keep the removed tool missing.
cm_sys() { rm -rf "$cm_dir/sys"; cp -a "$cm_sys_shared" "$cm_dir/sys"; }

# cm_setup <name>: a scratch directory cm_dir with stubs in bin/ that log "<stub> <args>" to calls,
# and a $CODEO_HOME (cm_home) holding stub codeo-container.sh and codeo-sandbox.sh that log
# "<script> <args> pwd=<cwd>" to calls.
cm_setup() {
    cm_dir="$scratch/$1"
    cm_home="$cm_dir/home"
    cm_script=""
    cm_cwd=""
    cm_tmp=""
    cm_repo=""
    unset CODEO_ROOT
    mkdir -p "$cm_dir/bin" "$cm_home" "$cm_dir/h"
    : >"$cm_dir/calls"
    cm_sys
    local n
    for n in docker sbx git curl; do
        cat >"$cm_dir/bin/$n" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
echo "ctx=${CODEO_CONTEXT-} img=${CODEO_SBX_IMAGE-} checkout=${CODEO_CHECKOUT-} sbx=${CODEO_SBX-}" >"$d/env"
cat "$d/${0##*/}_out" 2>/dev/null || true
exit 0
STUB
        chmod +x "$cm_dir/bin/$n"
    done
    # git stub: for-each-ref prints the lines of $d/branches; rev-parse <branch>:... succeeds when
    # <branch> is a line of $d/has.
    cat >"$cm_dir/bin/git" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
echo "ctx=${CODEO_CONTEXT-} img=${CODEO_SBX_IMAGE-} checkout=${CODEO_CHECKOUT-} sbx=${CODEO_SBX-}" >"$d/env"
{ printf '%s | GH_TOKEN=%s |' "$*" "${GH_TOKEN-unset}"; for v in ${!GIT_CONFIG_*}; do printf ' %s=%s' "$v" "${!v}"; done; echo; } >>"$d/git-env"
for a in "$@"; do
    case "$a" in
        clone) [[ ! -e "$d/clone_fail" ]] || { echo "fatal: unable to access '${CODEO_REPO_URL-}'" >&2; exit 1; }; [[ ! -e "$d/slow" ]] || sleep 0.3; mkdir -p "${@: -1}"; exit 0 ;;
        --show-toplevel) cat "$d/toplevel" 2>/dev/null || exit 1; exit 0 ;;
        set-url) [[ ! -e "$d/seturl_fail" ]] || { echo "fatal: unable to access '${CODEO_REPO_URL-}'" >&2; exit 1; }; exit 0 ;;
        fetch) [[ ! -e "$d/fetch_fail" ]] || { echo "fatal: unable to access '${CODEO_REPO_URL-}'" >&2; exit 1; }; exit 0 ;;
        ls-remote) [[ ! -e "$d/ls_remote_fail" ]] || { echo "fatal: unable to access '${CODEO_REPO_URL-}'" >&2; exit 1; }; cat "$d/ls_remote_out" 2>/dev/null || true; exit 0 ;;
        get-url) cat "$d/origin" 2>/dev/null || exit 1; exit 0 ;;
        for-each-ref) [[ ! -e "$d/foreach_fail" ]] || exit 1; cat "$d/branches" 2>/dev/null || true; exit 0 ;;
        *:.codeo/*/init.md) b=${a%%:*}; b=${b#refs/heads/}; grep -qxF "$b" "$d/has" 2>/dev/null && exit 0 || exit 1 ;;
    esac
done
exit 0
STUB
    # curl stub: writes a stub script to the -o target.
    cat >"$cm_dir/bin/curl" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
echo "ctx=${CODEO_CONTEXT-} img=${CODEO_SBX_IMAGE-} checkout=${CODEO_CHECKOUT-} sbx=${CODEO_SBX-}" >"$d/env"
[[ ! -e "$d/curl_fail" ]] || exit 22
# api_status / raw_status: the HTTP status of every Contents API request, or of every raw request; a -f caller
# gets curl's exit 22 with it, and -w prints the status.
case "${*: -1}" in https://api.github.com/*) kind=api ;; *) kind=raw ;; esac
if [[ -e "$d/${kind}_status" ]]; then
    st=$(cat "$d/${kind}_status")
    w=""
    ff=""
    for ((i = 1; i <= $#; i++)); do
        [[ "${!i}" != -w ]] || { j=$((i + 1)); w=${!j}; }
        [[ "${!i}" == --* || "${!i}" != -*f* ]] || ff=1
    done
    [[ -z "$w" ]] || printf %s "$st"
    if [[ "$st" != 200 ]]; then [[ -z "$ff" ]] || exit 22; exit 0; fi
fi
for a in "$@"; do
    if grep -qxF -- "${a##*/}" "$d/missing" 2>/dev/null; then exit 22; fi
done
while [[ $# -gt 0 ]]; do
    [[ "$1" != -K ]] || cat >"$d/curl-stdin"
    if [[ "$1" == -o ]]; then
        if [[ -e "$d/curl_body" ]]; then cp "$d/curl_body" "$2"; else printf '#!/bin/bash\n[[ "${1-}" != holder ]] || echo local\nexit 0\n' >"$2"; fi
        [[ ! -e "$d/slow" ]] || sleep 0.3
    fi
    shift
done
exit 0
STUB
    chmod +x "$cm_dir/bin/git" "$cm_dir/bin/curl"
    # gh answers `api user -q .login` from STUB_LOGIN (the caller's GitHub login); id -un answers STUB_OSUSER.
    # `gh auth token` prints STUB_GH_TOKEN, and nothing with exit 1 when a case holds none.
    cat >"$cm_dir/bin/gh" <<'STUB'
#!/bin/bash
echo "$*" >>"${0%/bin/gh}/gh_calls"
if [[ "${1:-}" == auth && "${2:-}" == token ]]; then
    [[ -n "${STUB_GH_TOKEN:-}" ]] || exit 1
    printf '%s\n' "$STUB_GH_TOKEN"
    exit 0
fi
[[ -n "${STUB_LOGIN:-}" ]] || exit 1
echo "$STUB_LOGIN"
STUB
    printf '#!/bin/bash\necho "${STUB_OSUSER:-alice}"\n' >"$cm_dir/bin/id"
    chmod +x "$cm_dir/bin/gh" "$cm_dir/bin/id"
    # uname prints the contents of $d/uname_out (Linux when absent); security exits $d/security_status;
    # jq and claude only log. uname is not logged.
    cat >"$cm_dir/bin/uname" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
cat "$d/uname_out" 2>/dev/null || echo Linux
STUB
    for n in security jq claude; do
        cat >"$cm_dir/bin/$n" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
[[ "${0##*/}" != security ]] || exit "$(cat "$d/security_status" 2>/dev/null || echo 0)"
exit 0
STUB
    done
    chmod +x "$cm_dir/bin/uname" "$cm_dir/bin/security" "$cm_dir/bin/jq" "$cm_dir/bin/claude"
    for n in codeo-container.sh codeo-sandbox.sh codeo-serve.sh; do
        cat >"$cm_home/$n" <<'STUB'
#!/bin/bash
d=${0%/home/*}
echo "${0##*/} $* pwd=$(pwd)" >>"$d/calls"
echo "${CODEO_VERBOSE-unset}" >"$d/verbose_seen"
echo "${CODEO_HOST_MODE-unset}" >"$d/host_mode"
echo "ctx=${CODEO_CONTEXT-} img=${CODEO_SBX_IMAGE-} checkout=${CODEO_CHECKOUT-} sbx=${CODEO_SBX-}" >"$d/env"
[[ ! -e "$d/stdout_text" ]] || cat "$d/stdout_text"
[[ ! -e "$d/stderr_text" ]] || cat "$d/stderr_text" >&2
[[ ! -e "$d/sigint_parent" ]] || kill -INT "$PPID"
exit "$(cat "$d/status" 2>/dev/null || echo 0)"
STUB
        chmod +x "$cm_home/$n"
    done
    # stub tracker: logs its argv (one line) to $cm_dir/track, never to calls.
    cat >"$cm_home/codeo-track.sh" <<'STUB'
#!/bin/bash
d=${0%/home/*}
echo "$*" >>"$d/track"
exit "$(cat "$d/track_status" 2>/dev/null || echo 0)"
STUB
    chmod +x "$cm_home/codeo-track.sh"
}

# cm_run <args...>: run codeo with a clean environment; set cm_status, cm_out and cm_err.
cm_run() {
    cm_status=0
    local repo_url=${CODEO_REPO_URL:-$cm_repo}
    local -a home_arg=(CODEO_HOME="$cm_home")
    [[ -z "${cm_nohome:-}" ]] || home_arg=()
    (cd "${cm_cwd:-.}" && env -i HOME="$cm_dir/h" STUB_LOGIN="${STUB_LOGIN-alice}" ${STUB_OSUSER:+STUB_OSUSER="$STUB_OSUSER"} "${home_arg[@]}" PATH="$cm_dir/bin:$cm_dir/sys" \
        ${repo_url:+CODEO_REPO_URL="$repo_url"} ${CODEO_RAW_URL:+CODEO_RAW_URL="$CODEO_RAW_URL"} ${CODEO_SBX:+CODEO_SBX="$CODEO_SBX"} \
        ${CODEO_CHECKOUT:+CODEO_CHECKOUT="$CODEO_CHECKOUT"} ${CODEO_CONTEXT:+CODEO_CONTEXT="$CODEO_CONTEXT"} ${CODEO_SBX_IMAGE:+CODEO_SBX_IMAGE="$CODEO_SBX_IMAGE"} \
        ${CODEO_HOME_CLONE:+CODEO_HOME_CLONE="$CODEO_HOME_CLONE"} ${CODEO_SERVE_HOME:+CODEO_SERVE_HOME="$CODEO_SERVE_HOME"} \
        ${XDG_DATA_HOME:+XDG_DATA_HOME="$XDG_DATA_HOME"} ${CM_DOCKER_CONFIG:+DOCKER_CONFIG="$CM_DOCKER_CONFIG"} \
        ${CODEO_ROOT:+CODEO_ROOT="$CODEO_ROOT"} ${CODEO_HOST_MODE:+CODEO_HOST_MODE="$CODEO_HOST_MODE"} ${ANTIGRAVITY_AGENT:+ANTIGRAVITY_AGENT="$ANTIGRAVITY_AGENT"} ${ANTIGRAVITY_CONVERSATION_ID:+ANTIGRAVITY_CONVERSATION_ID="$ANTIGRAVITY_CONVERSATION_ID"} ${CODEO_AGY_PLUGINS_DIR:+CODEO_AGY_PLUGINS_DIR="$CODEO_AGY_PLUGINS_DIR"} ${CODEO_HOME_SYNC:+CODEO_HOME_SYNC="$CODEO_HOME_SYNC"} ${CODEO_PROGRESS:+CODEO_PROGRESS="$CODEO_PROGRESS"} ${CODEO_VERBOSE:+CODEO_VERBOSE="$CODEO_VERBOSE"} ${GH_TOKEN:+GH_TOKEN="$GH_TOKEN"} ${GITHUB_TOKEN:+GITHUB_TOKEN="$GITHUB_TOKEN"} ${STUB_GH_TOKEN:+STUB_GH_TOKEN="$STUB_GH_TOKEN"} ${CODEO_NO_GH_AUTH:+CODEO_NO_GH_AUTH="$CODEO_NO_GH_AUTH"} ${cm_tmp:+TMPDIR="$cm_tmp"} ${LC_ALL:+LC_ALL="$LC_ALL"} ${CM_CDPATH:+CDPATH="$CM_CDPATH"} \
        "$bash_abs" "${cm_script:-$script}" "$@") >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    cm_out=$(cat "$cm_dir/out")
    cm_err=$(cat "$cm_dir/err")
}

# expect_usage <args...>: codeo exits 2 with a usage: line on stderr and makes no call.
expect_usage() {
    cm_setup "$current"
    cm_run "$@"
    [[ "$cm_status" -eq 2 ]] || fail "'$*': exit $cm_status, want 2"
    grep -q '^usage:' "$cm_dir/err" || fail "'$*': no usage: line on stderr"
    [[ ! -s "$cm_dir/calls" ]] || fail "'$*': made calls: $(cat "$cm_dir/calls")"
}

# expect_call <line>: the calls file holds exactly that line (a stub script call, with pwd).
expect_call() {
    grep -qxF "$1" "$cm_dir/calls" || fail "calls lack '$1'; have: $(tr '\n' '|' <"$cm_dir/calls")"
}

# expect_no_script: neither stub script was called.
expect_no_script() {
    ! grep -q '^codeo-.*\.sh ' "$cm_dir/calls" || fail "a script was called: $(cat "$cm_dir/calls")"
}

# list_stubs: replace the docker and git stubs with ones that answer list. docker ps prints $d/docker_out (lines
# name<TAB>state<TAB>status); docker inspect --format ...Mounts... <names> prints, for each trailing name, the line in
# $d/dinfo_<name> (image<TAB>workspace mount), after "/<name><TAB>" like docker's {{.Name}}; dinfo_fail makes it fail, dinfo_noise
# adds a stderr line; git rev-parse fails when gnorepo_<basename dir> exists; docker inspect <name> (the owner label) prints $d/downer_<name>; docker exec
# <name> ... prints $d/dprobe_<name>, or $d/dimg_<name> for image-check.sh and $d/dlock_<name> for .codeo/active; docker stats
# prints $d/dstats_out; docker volume inspect ... <name> prints $d/dvol_<name>; docker volume ls prints $d/dvols_out, or
# fails with $d/dvols_err when dvols_fail exists. A dinfo line may go on with the labels owner,
# repo, kind and the mounts, each after a tab. docker exec <name> ... prints $d/dprobe_<name> (branch, clean or dirty, count of commits on no origin branch, one per line). git -C <dir>
# prints $d/gbranch_<basename dir> for branch, $d/gstatus_<basename dir> for status and $d/grev_<basename dir> for rev-list; a
# docker_fail file makes docker exit 1.
list_stubs() {
    cat >"$cm_dir/bin/docker" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
echo "ctx=${CODEO_CONTEXT-} img=${CODEO_SBX_IMAGE-} checkout=${CODEO_CHECKOUT-} sbx=${CODEO_SBX-}" >"$d/env"
if [[ -e "$d/docker_fail" ]]; then cat "$d/docker_err" >&2 2>/dev/null; exit 1; fi
case "$1" in
    ps) cat "$d/docker_out" 2>/dev/null || true ;;
    exec)
        case "$*" in
            *image-check.sh*) cat "$d/dimg_$2" 2>/dev/null || true ;;
            *.codeo/active*) cat "$d/dlock_$2" 2>/dev/null || true ;;
            *) cat "$d/dprobe_$2" 2>/dev/null || true ;;
        esac ;;
    stats) cat "$d/dstats_out" 2>/dev/null || true ;;
    volume)
        [[ "$2" != inspect ]] || cat "$d/dvol_${!#}" 2>/dev/null || true
        if [[ "$2" == ls ]]; then
            [[ ! -e "$d/dvols_fail" ]] || { cat "$d/dvols_err" >&2 2>/dev/null; exit 1; }
            cat "$d/dvols_out" 2>/dev/null || true
        fi ;;
    inspect)
        if [[ "$*" == *.Mounts* ]]; then
            [[ ! -e "$d/dinfo_noise" ]] || echo "WARNING: noise on stderr" >&2
            [[ ! -e "$d/dinfo_fail" ]] || { echo "Error: No such object" >&2; exit 1; }
            shift 3
            for n in "$@"; do printf '/%s\t' "$n"; cat "$d/dinfo_$n" 2>/dev/null || printf 'img\t\n'; done
        else
            cat "$d/downer_${!#}" 2>/dev/null || true
        fi ;;
esac
exit 0
STUB
    cat >"$cm_dir/bin/git" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
if [[ "$1" == -C ]]; then
    dirarg=$2
    shift 2
    while [[ "$1" == -* ]]; do
        [[ "$1" != -c ]] || shift
        shift
    done
    sub=$1
    set -- -C "$dirarg" "$sub"
    case "$sub" in
        branch) cat "$d/gbranch_${2##*/}" 2>/dev/null ;;
        status) cat "$d/gstatus_${2##*/}" 2>/dev/null ;;
        rev-list) cat "$d/grev_${2##*/}" 2>/dev/null ;;
        rev-parse) [[ ! -e "$d/gnorepo_${2##*/}" ]] || exit 128 ;;
    esac
fi
exit 0
STUB
    chmod +x "$cm_dir/bin/docker" "$cm_dir/bin/git"
}

# sbx_down_stub: an sbx that logs, prints $d/sbx_err on stderr and exits 1.
sbx_down_stub() {
    cat >"$cm_dir/bin/sbx" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
cat "$d/sbx_err" >&2 2>/dev/null || true
exit 1
STUB
    chmod +x "$cm_dir/bin/sbx"
}

# detect_down_setup <name>: docker fails, sbx lists no codeo-5.
detect_down_setup() {
    cm_setup "$1"
    list_stubs
    touch "$cm_dir/docker_fail"
    printf 'NAME AGENT STATUS\ncodeo-55 claude running\n' >"$cm_dir/sbx_out"
}

expect_could_not_ask() {
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qF 'codeo: could not ask docker or sbx whether codeo-alice-2bd806c9-5 exists; fix that, or pick one with --container or --sandbox' <<<"$cm_err" || fail "stderr: $cm_err"
    ! grep -q 'codeo issue 5' <<<"$cm_err" || fail "tells the engineer to start one: $cm_err"
    grep -q 'could not list docker containers' <<<"$cm_err" || fail "no listing warning: $cm_err"
}

# rm_stubs: replace the docker stub with one that answers rm. docker ps with {{.State}} prints
# "codeo-alice-5 $(dstate)" (running when absent), other docker ps prints "codeo-alice-5"; docker exec ... git -C
# <dir> <sub> prints $d/g_<sub> (g_branch defaults to main) and fails for fetch when fetch_fail
# exists, or for the git subcommand named in exec_fail; docker ps lists nothing once docker rm ran when gone_after_rm exists; docker start fails too when gone exists; docker start, rm, volume rm and rmi fail when start_fail, rm_fail, vol_fail, rmi_fail exist;
# docker inspect prints $d/mounts (default "volume codeo-alice-5") and fails when inspect_fail exists (label reads fail when label_fail exists); docker volume inspect
# and rm fail when vol_gone exists (volume inspect prints the codeo.owner and codeo.repo labels from $d/vol_owner and $d/vol_repo, and fails for them when vol_label_fail exists; volume ls lists codeo-alice-5 unless vol_gone exists); docker restart fails when restart_fail exists; docker stop fails when stop_fail exists; once docker restart is in the calls file, $d/g2_<sub> (when it
# exists) replaces $d/g_<sub> as the output of docker exec ... git -C <dir> <sub>.
rm_stubs() {
    cat >"$cm_dir/bin/docker" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
case "$1" in
    ps)
        [[ ! -e "$d/ps_fail" ]] || exit 1
        if [[ -e "$d/gone" ]]; then :
        elif [[ -e "$d/gone_after_rm" ]] && grep -q "^docker rm" "$d/calls"; then :
        elif [[ "$*" == *"label=com.docker.compose.project="* ]]; then :
        elif [[ "$*" == *State* ]]; then while read -r pn; do echo "$pn $(cat "$d/dstate" 2>/dev/null || echo running)"; done < <(cat "$d/psnames" 2>/dev/null || echo codeo-alice-2bd806c9-5); else cat "$d/psnames" 2>/dev/null || echo codeo-alice-2bd806c9-5; fi ;;
    start) [[ ! -e "$d/start_fail" && ! -e "$d/gone" ]] || exit 1
        [[ ! -e "$d/psnames" ]] || grep -qxF "$2" "$d/psnames" || exit 1 ;;
    restart) [[ ! -e "$d/restart_fail" ]] || exit 1 ;;
    stop) [[ ! -e "$d/stop_fail" ]] || exit 1 ;;
    rm) [[ ! -e "$d/rm_fail" ]] || exit 1 ;;
    volume)
        [[ "$2" != inspect && "$2" != rm || ! -e "$d/vol_gone" ]] || exit 1
        [[ "$2" != rm || ! -e "$d/vol_fail" ]] || exit 1
        if [[ "$2" == inspect && "$*" == *Labels* ]]; then
            [[ ! -e "$d/vol_label_fail" ]] || exit 1
            case "$*" in
                *codeo.owner*) cat "$d/vol_owner" 2>/dev/null || true ;;
                *codeo.repo*) cat "$d/vol_repo" 2>/dev/null || true ;;
            esac
        fi
        if [[ "$2" == ls ]]; then [[ -e "$d/vol_gone" ]] || echo codeo-alice-2bd806c9-5; fi ;;
    inspect)
        case "$*" in
            *codeo.owner*) [[ ! -e "$d/label_fail" ]] || exit 1; cat "$d/owner" 2>/dev/null || true ;;
            *codeo.repo*) [[ ! -e "$d/label_fail" ]] || exit 1; cat "$d/repo_label" 2>/dev/null || true ;;
            *) [[ ! -e "$d/inspect_fail" ]] || exit 1; cat "$d/mounts" 2>/dev/null || echo "volume codeo-alice-2bd806c9-5" ;;
        esac ;;
    rmi) [[ ! -e "$d/rmi_fail" ]] || exit 1 ;;
    exec)
        echo "GH_TOKEN=${GH_TOKEN-unset}" >>"$d/docker-env"
        # a token forwarded to the exec comes as -e NAME[=VALUE] pairs before the container name
        has_tok_flag=0
        while [[ "$2" == -e ]]; do
            [[ "$3" != GH_TOKEN ]] || has_tok_flag=1
            shift 2
        done
        # $2 is container name, $3 is git; skip git global options (-c k=v, -C dir) to find the subcommand
        shift 3
        while [[ "${1:-}" == -* ]]; do
            case "$1" in
                -c | -C) shift 2 ;;
                *) shift ;;
            esac
        done
        sub=${1:-}
        if [[ "$sub" == fetch ]]; then
            [[ ! -e "$d/fetch_fail" ]] || exit 1
            if [[ -e "$d/fetch_unauth_fail" && "$has_tok_flag" -eq 0 ]]; then exit 1; fi
            if [[ -e "$d/fetch_auth_fail" && "$has_tok_flag" -eq 1 ]]; then exit 1; fi
        fi
        [[ "$*" != *refs/pull/* || ! -e "$d/prfetch_fail" ]] || exit 1
        if [[ "$sub" == config ]]; then
            cat "$d/g_config" 2>/dev/null || true
            exit 0
        fi
        if [[ "$sub" == for-each-ref ]]; then
            [[ "$sub" != "$(cat "$d/exec_fail" 2>/dev/null)" ]] || exit 1
            cat "$d/g_for-each-ref" 2>/dev/null || printf 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa main\n'
            exit 0
        fi
        if [[ "$sub" == rev-parse ]]; then
            [[ "$sub" != "$(cat "$d/exec_fail" 2>/dev/null)" ]] || exit 1
            cat "$d/g_rev-parse" 2>/dev/null || printf 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\n'
            exit 0
        fi
        if [[ "$sub" == cat-file ]]; then
            cat "$d/g_cat-file" 2>/dev/null || true
            exit 0
        fi
        # once the pull-request head fetch ran: rev-list prints nothing when rev_pr_covered exists, and
        # branch -r --contains prints g_branch_r_pr when that exists
        prf=0
        ! grep -q 'refs/pull/' "$d/calls" || prf=1
        if [[ "$prf" -eq 1 && "$sub" == rev-list && -e "$d/rev_pr_covered" ]]; then exit 0; fi
        if [[ "$prf" -eq 1 && "$sub" == branch && "$*" == *" -r "* && -e "$d/g_branch_r_pr" ]]; then cat "$d/g_branch_r_pr"; exit 0; fi
        [[ "$sub" != "$(cat "$d/exec_fail" 2>/dev/null)" ]] || exit 1
        g=g
        ! grep -q '^docker restart' "$d/calls" || [[ ! -e "$d/g2_$sub" ]] || g=g2
        if [[ "$sub" == branch && "$*" == *" -r "* ]]; then cat "$d/g_branch_r" 2>/dev/null || true
        elif [[ "$sub" == branch && ! -e "$d/g_branch" && "$g" == g ]]; then echo main; else cat "$d/${g}_$sub" 2>/dev/null || true; fi ;;
esac
exit 0
STUB
    chmod +x "$cm_dir/bin/docker"
    # the container is its owner's and this repository's unless a case changes these
    echo alice >"$cm_dir/owner"
    echo alice >"$cm_dir/vol_owner"
    echo kbajpai/codeo >"$cm_dir/repo_label"
}

# expect_nothing_removed: no docker rm, volume rm or rmi call was made.
expect_nothing_removed() {
    ! grep -qE '^docker (rm|volume rm|rmi)' "$cm_dir/calls" || fail "removed something: $(tr '\n' '|' <"$cm_dir/calls")"
}

# expect_refused <text>: exit 1, stderr names <text>, nothing removed.
expect_refused() {
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -qF -- "$1" <<<"$cm_err" || fail "stderr lacks '$1': $cm_err"
    expect_nothing_removed
}

# update_repo: print a bare repository (built once) with the tags v1.0.9 (lowest, though it sorts last as
# text), v1.0.12, v1.0.13, v1.0.14, v1.0.14-rc1 and v2, the releases codeo update chooses from.
update_repo() {
    local r="$scratch/releases.git" w="$scratch/releases.work" t
    if [[ ! -d "$r" ]]; then
        git init -q "$w" && git init -q --bare "$r"
        git -C "$w" -c user.name=t -c user.email=t@example.test commit -q --allow-empty -m release
        for t in v1.0.9 v1.0.12 v1.0.13 v1.0.14 v1.0.14-rc1 v2; do git -C "$w" tag "$t"; done
        git -C "$w" push -q "$r" --tags
    fi
    printf '%s\n' "$r"
}

# update_codeo_body [version]: a served codeo that answers completion bash and completion zsh with a stub.
update_codeo_body() {
    printf '#!/bin/bash\n'
    [[ -z "${1:-}" ]] || printf 'CODEO_VERSION=%s\n' "$1"
    printf '# new codeo\n%s\n' 'case "$1" in completion) printf "%s\n" "${CODEO_NO_MAN_PAGE:-unset}" >>"$HOME/nomanenv" ;; esac'
    printf '%s\n' 'case "$*" in "completion bash") echo "# bash completion stub" ;; "completion zsh") echo "#compdef codeo" ;; esac'
}

# update_setup <name>: cm_setup plus an installed copy of codeo in $cm_dir/inst (cm_script), installed
# scripts with known "old" bodies, a curl stub that serves $cm_dir/body_<file> (a #! script by
# default) and fails for a file named in $cm_dir/fail, and an mv stub that logs to calls.
update_setup() {
    cm_setup "$1"
    mkdir -p "$cm_dir/inst"
    cp "$script" "$cm_dir/inst/codeo"
    cm_script="$cm_dir/inst/codeo"
    cm_cwd="$cm_dir/h"
    cm_repo=$(update_repo)
    # the wrapper also records each call's GH_TOKEN and GIT_CONFIG_* to git-env (the token value only there)
    cat >"$cm_dir/bin/git" <<STUB
#!/bin/bash
d="$cm_dir"
echo "git \$*" >>"\$d/calls"
{ printf '%s | GH_TOKEN=%s |' "\$*" "\${GH_TOKEN-unset}"; for v in \${!GIT_CONFIG_*}; do printf ' %s=%s' "\$v" "\${!v}"; done; echo; } >>"\$d/git-env"
exec $(command -v git) "\$@"
STUB
    chmod +x "$cm_dir/bin/git"
    update_codeo_body >"$cm_dir/default_codeo"
    printf '#!/bin/bash\n# old container\n' >"$cm_home/codeo-container.sh"
    printf '#!/bin/bash\n# old sandbox\n' >"$cm_home/codeo-sandbox.sh"
    cat >"$cm_dir/bin/curl" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "curl $*" >>"$d/calls"
out=""
url=""
mt=300
w=""
ff=""
while [[ $# -gt 0 ]]; do
    [[ "$1" == -o ]] && { out=$2; shift; }
    [[ "$1" == --max-time ]] && { mt=$2; shift; }
    [[ "$1" == -w ]] && { w=$2; shift; }
    [[ "$1" == -K ]] && cat >"$d/curl-stdin"
    [[ "$1" == -*f* && "$1" != --* ]] && ff=1
    url=$1
    shift
done
f=${url##*/}
f=${f%%\?*}
# api_status_<file> / raw_status_<file>: the HTTP status of only the Contents API request, or only the raw one; a
# -f caller gets curl's exit 22 with it, as the real curl does.
case "$url" in https://api.github.com/*) kind=api ;; *) kind=raw ;; esac
if [[ -e "$d/${kind}_status_$f" ]]; then
    st=$(cat "$d/${kind}_status_$f")
    if [[ "$st" != 200 ]]; then [[ -z "$w" ]] || printf %s "$st"; [[ -z "$ff" ]] || exit 22; exit 0; fi
fi
if [[ -e "$d/hang_$f" ]]; then sleep "$mt"; exit 28; fi
if [[ -e "$d/exit_$f" ]]; then exit "$(cat "$d/exit_$f")"; fi
if grep -qxF "$f" "$d/fail" 2>/dev/null; then exit 22; fi
st=200
[[ -e "$d/status_$f" ]] && st=$(cat "$d/status_$f")
if [[ "$st" != 200 ]]; then [[ -z "$w" ]] || printf %s "$st"; exit 0; fi
if [[ "$f" == SHA256SUMS && ! -e "$d/body_SHA256SUMS" ]]; then bash "$d/mksums.sh" >"$out"; [[ -z "$w" ]] || printf 200; exit 0; fi
if [[ -e "$d/body_$f" ]]; then cp "$d/body_$f" "$out"; elif [[ "$f" == codeo.1 ]]; then printf '.TH TEST 1\n' >"$out"; elif [[ "$f" == codeo ]]; then cp "$d/default_codeo" "$out"; else printf '#!/bin/bash\n# new %s\n' "$f" >"$out"; fi
[[ -z "$w" ]] || printf 200
STUB
    cat >"$cm_dir/bin/mv" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "mv $*" >>"$d/calls"
n=$(grep -c "^mv " "$d/calls")
for k in $(cat "$d/mv_fail_at" 2>/dev/null); do [[ "$n" == "$k" ]] && exit 1; done
# mv_int_at "<n> [signal]": on call n, signal the codeo process (this script's parent) and die as a killed mv does, without moving.
if read -r ik ig <"$d/mv_int_at" 2>/dev/null && [[ "$n" == "$ik" ]]; then
    kill -"${ig:-INT}" "$PPID"
    [[ "${ig:-INT}" == TERM ]] && exit 143
    exit 130
fi
/bin/mv "$@" || exit $?
# mv_sig_at "<n> <signal>": after the real move of call n, signal the codeo process (this script's parent).
if read -r sk sg <"$d/mv_sig_at" 2>/dev/null && [[ "$n" == "$sk" ]]; then kill -"$sg" "$PPID"; fi
STUB
    # mksums.sh: print the SHA256SUMS of the eight bodies the curl stub would serve (a body_<file> or the default).
    cat >"$cm_dir/mksums.sh" <<'STUB'
#!/bin/bash
d=${0%/*}
body() {
    if [[ -e "$d/body_$1" ]]; then cat "$d/body_$1"
    elif [[ "$1" == codeo.1 ]]; then printf '.TH TEST 1\n'
    elif [[ "$1" == codeo ]]; then cat "$d/default_codeo"
    else printf '#!/bin/bash\n# new %s\n' "$1"; fi
}
for key in .devcontainer/codeo .devcontainer/codeo-container.sh .devcontainer/codeo-host.sh \
    .devcontainer/codeo-track.sh .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo-worktree.sh .devcontainer/codeo.1 .sbx/codeo-sandbox.sh install.sh; do
    if [[ "$(cat "$d/status_${key##*/}" 2>/dev/null || true)" == 404 || "$(cat "$d/raw_status_${key##*/}" 2>/dev/null || true)" == 404 ]]; then continue; fi
    if command -v sha256sum >/dev/null 2>&1; then h=$(body "${key##*/}" | sha256sum) # gnu-free: ok
    else h=$(body "${key##*/}" | shasum -a 256); fi
    echo "${h%% *}  $key"
done
STUB
    chmod +x "$cm_dir/bin/curl" "$cm_dir/bin/mv"
}

# update_snapshot: print every file under the home directory, the installed codeo and the man directory,
# each with its checksum, so a file added, removed or changed shows.
update_snapshot() {
    find "$cm_home" "$cm_dir/inst" "$cm_dir/h" -type f | sort | while IFS= read -r f; do cksum "$f"; done
}

# expect_update_untouched <before-snapshot> <file-named-in-error>: update failed with one codeo: line
# naming the file, nothing installed changed and no temporary file or directory is left.
expect_update_untouched() {
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "stderr is not one line: $cm_err"
    [[ "$cm_err" == codeo:*"$2"* ]] || fail "stderr does not name $2: $cm_err"
    [[ "$(update_snapshot)" == "$1" ]] || fail "installed files changed"
    local left
    left=$(find "$cm_home" -mindepth 1 \( -name '.update.*' -o -name '*.part' \) | head -n 3)
    [[ -z "$left" ]] || fail "leftovers: $left"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo: $(ls -A "$cm_dir/inst")"
    [[ -z "$(find "$cm_dir/h" -name codeo.1)" ]] || fail "a man page was installed"
}

# update_old_version: the version the installed copy of codeo carries.
update_old_version() {
    sed -n 's/^CODEO_VERSION=//p' "$script" | head -n 1
}

# update_same_everything: the same version, every downloaded script equal to its installed one, a man page installed and served alike.
update_same_everything() {
    local f
    update_setup "$current"
    printf '#!/bin/bash\n# old host\n' >"$cm_home/codeo-host.sh"
    printf '#!/bin/bash\n# old track\n' >"$cm_home/codeo-track.sh"
    printf '#!/bin/bash\n# old serve\n' >"$cm_home/codeo-serve.sh"
    printf '#!/bin/bash\n# old pool\n' >"$cm_home/codeo-pool.sh"
    printf '#!/bin/bash\n# old worktree\n' >"$cm_home/codeo-worktree.sh"
    for f in codeo-container.sh codeo-sandbox.sh codeo-host.sh codeo-track.sh codeo-serve.sh codeo-pool.sh codeo-worktree.sh; do
        cp "$cm_home/$f" "$cm_dir/body_$f"
    done
    chmod +x "$cm_home"/codeo-*.sh
    cp "$cm_dir/inst/codeo" "$cm_dir/body_codeo"
    mkdir -p "$cm_dir/h/.local/share/man/man1"
    printf '.TH CODEO 1\n.SH NAME\ncodeo\n' >"$(update_man)"
    cp "$(update_man)" "$cm_dir/body_codeo.1"
    mkdir -p "$(dirname "$(update_comp_bash)")" "$(dirname "$(update_comp_zsh)")"
    CODEO_NO_MAN_PAGE=1 HOME="$cm_dir/h" "$cm_dir/inst/codeo" completion bash >"$(update_comp_bash)"
    CODEO_NO_MAN_PAGE=1 HOME="$cm_dir/h" "$cm_dir/inst/codeo" completion zsh >"$(update_comp_zsh)"
    chmod 644 "$(update_comp_bash)" "$(update_comp_zsh)"
}

# upd_bytes <text>: the size in bytes of a printf format.
upd_bytes() {
    # shellcheck disable=SC2059
    printf "$1" | wc -c | tr -d ' '
}

# skew_project <plugin-version> <ref>: a scratch project in $cm_dir/proj whose codeo-root.sh (never run: it only
# touches $cm_dir/ran) marks it a codeo project, a plugin root $cm_dir/plug of that version (CODEO_ROOT names it), and
# a config with that plugin.ref; update then runs from it.
skew_project() {
    mkdir -p "$cm_dir/proj/.devcontainer/scripts" "$cm_dir/proj/.codeo" "$cm_dir/plug/.claude-plugin" "$cm_dir/plug/scripts"
    printf '#!/bin/bash\ntouch "%s/ran"\n' "$cm_dir" >"$cm_dir/proj/.devcontainer/scripts/codeo-root.sh"
    echo '#!/bin/bash' >"$cm_dir/plug/scripts/lock.sh"
    printf '{"version":"%s"}\n' "$1" >"$cm_dir/plug/.claude-plugin/plugin.json"
    printf '{"plugin":{"ref":"%s"}}\n' "$2" >"$cm_dir/proj/.codeo/config.json"
    rm -f "$cm_dir/bin/jq"
    cm_cwd="$cm_dir/proj"
    CODEO_ROOT="$cm_dir/plug"
}

# --- codeo update --check / --dry-run ---

# check_setup: update_same_everything plus a TMPDIR of its own (cm_tmp) to hold the staging directory.
check_setup() {
    update_same_everything
    cm_tmp="$cm_dir/tmp"
    mkdir -p "$cm_tmp"
}

# update_man: the installed man page.
update_man() { printf '%s\n' "$cm_dir/h/.local/share/man/man1/codeo.1"; }

# update_comp_bash, update_comp_zsh: where update installs the completions.
update_comp_bash() { printf '%s\n' "$cm_dir/h/.local/share/bash-completion/completions/codeo"; }

update_comp_zsh() { printf '%s\n' "$cm_dir/h/.local/share/zsh/site-functions/_codeo"; }

# adopt_command: turn the installed copy of codeo (cm_dir/inst/codeo) into the command an adopting project
# renders: another codename and repository slug, the base branch unchanged (main).
adopt_command() {
    sed -e 's|kbajpai/codeo|acme/widgets|g' -e 's|^upd_codename=codeo$|upd_codename=acme|' "$cm_dir/inst/codeo" >"$cm_dir/inst/codeo.adopted"
    mv "$cm_dir/inst/codeo.adopted" "$cm_dir/inst/codeo"
    chmod 755 "$cm_dir/inst/codeo"
    grep -q '^upd_codename=acme$' "$cm_dir/inst/codeo" || fail "the adopted command is not rendered for another project"
}

# expect_branch_urls: every curl call names a URL under the adopted project's base branch.
expect_branch_urls() {
    local calls
    calls=$(grep '^curl ' "$cm_dir/calls" || true)
    [[ -n "$calls" ]] || fail "no curl call"
    [[ "$(grep -vc ' https://raw.githubusercontent.com/acme/widgets/main/' <<<"$calls")" -eq 0 ]] ||
        fail "a curl URL is not under acme/widgets/main: $calls"
    ! grep -q '^git ls-remote' "$cm_dir/calls" || fail "git ls-remote ran: $(grep '^git ' "$cm_dir/calls")"
}

# cm_keychain: the login keychain file in the scratch HOME.
cm_keychain() {
    mkdir -p "$cm_dir/h/Library/Keychains"
    : >"$cm_dir/h/Library/Keychains/login.keychain-db"
}

# cm_clone <dir> <role>: a clone whose role.sh prints <role>.
cm_clone() {
    mkdir -p "$1/.devcontainer/scripts"
    printf '#!/bin/bash\necho %s\n' "$2" >"$1/.devcontainer/scripts/role.sh"
}

# expect_no_docker_change: no docker start, restart, stop, exec, rm, volume rm or rmi call was made, and the
# mounts were not read.
expect_no_docker_change() {
    ! grep -qE '^docker (start|restart|stop|exec|rm|rmi|volume rm|inspect -f)' "$cm_dir/calls" ||
        fail "touched the container: $(tr '\n' '|' <"$cm_dir/calls")"
}

# done_setup: a home clone with the real codeo-root.sh and a stub plugin root (CODEO_ROOT) whose
# lock.sh exists, whose cleanup.sh logs "cleanup.sh <args> pwd=<cwd>" and prints "5<TAB>proven" or the
# contents of $d/prove_out, and fails on record when record_fail exists; intake.sh logs the same way. docker answers rm.
done_setup() {
    cm_setup "$1"
    rm_stubs
    cm_clone "$cm_dir/clone" home
    cp "$repo/.devcontainer/scripts/codeo-root.sh" "$repo/.devcontainer/scripts/host-mode.sh" "$cm_dir/clone/.devcontainer/scripts/"
    # A silent home-sync.sh, so go and done in clone mode print no sync notice; the sync cases replace or remove it.
    printf '#!/bin/bash\nexit 0\n' >"$cm_dir/clone/.devcontainer/scripts/home-sync.sh"
    mkdir -p "$cm_dir/plug/scripts"
    echo '#!/bin/bash' >"$cm_dir/plug/scripts/lock.sh"
    cat >"$cm_dir/plug/scripts/cleanup.sh" <<'STUB'
#!/bin/bash
d=${0%/plug/*}
echo "cleanup.sh $* pwd=$(pwd)" >>"$d/calls"
case "$1" in
    prove) if [[ -e "$d/prove_out" ]]; then cat "$d/prove_out"; else printf '%s\tproven\n' "$2"; fi ;;
    record) [[ ! -e "$d/record_fail" ]] || { echo "cleanup: no origin
second line" >&2; exit 1; } ;;
esac
exit 0
STUB
    cat >"$cm_dir/plug/scripts/intake.sh" <<'STUB'
#!/bin/bash
d=${0%/plug/*}
echo "intake.sh $* pwd=$(pwd)" >>"$d/calls"
exit 0
STUB
    CODEO_HOME_CLONE="$cm_dir/clone"
    CODEO_ROOT="$cm_dir/plug"
}

# done_container_setup <name>: done_setup's stubs without CODEO_HOME_CLONE, for a host whose home is the container.
# docker ps -a lists codeo-alice-5 and codeo-alice-home (file psnames; a case rewrites it); the home's
# codeo-container.sh logs "codeo-container.sh <args> pwd=<cwd>" and, for "exec home <cmd...>", runs the command in
# $d/clone, so the plugin-root stubs answer as they do in clone mode.
done_container_setup() {
    done_setup "$1"
    done_container_stubs
}

# done_container_stubs: turn a done_setup host into one whose home is the container (the part done_container_setup adds).
done_container_stubs() {
    unset CODEO_HOME_CLONE
    printf 'codeo-alice-2bd806c9-5\ncodeo-alice-2bd806c9-home\n' >"$cm_dir/psnames"
    cat >"$cm_home/codeo-container.sh" <<'STUB'
#!/bin/bash
d=${PWD%/home} # run as: bash codeo-container.sh, from the home
echo "${0##*/} $* pwd=$(pwd)" >>"$d/calls"
if [[ "${1-}" == exec && "${2-}" == home ]]; then
    shift 2
    cd "$d/clone" && exec "$@"
fi
exit "$(cat "$d/status" 2>/dev/null || echo 0)"
STUB
    chmod +x "$cm_home/codeo-container.sh"
}

# done_run <args...>: cm_run with the clone and plugin root, then forget them.
done_run() {
    cm_run "$@"
    unset CODEO_HOME_CLONE CODEO_ROOT
}

# pool_stub: a stub codeo-pool.sh in the home that logs "codeo-pool.sh <args> pwd=<cwd>" to calls; holder prints
# $d/holder_out (local by default) and exits holder_rc with holder_err on stderr; pick prints $d/pick_out (local by
# default) and exits pick_rc with pick_err on stderr; run exits run_rc; start exits start_rc.
pool_stub() {
    cat >"$cm_home/codeo-pool.sh" <<'STUB'
#!/bin/bash
d=${0%/home/*}
echo "${0##*/} $* pwd=$(pwd)" >>"$d/calls"
case "$1" in
    holder)
        [[ ! -e "$d/holder_err" ]] || cat "$d/holder_err" >&2
        cat "$d/holder_out" 2>/dev/null || echo local
        exit "$(cat "$d/holder_rc" 2>/dev/null || echo 0)" ;;
    pick)
        [[ ! -e "$d/pick_err" ]] || cat "$d/pick_err" >&2
        cat "$d/pick_out" 2>/dev/null || echo local
        exit "$(cat "$d/pick_rc" 2>/dev/null || echo 0)" ;;
    run) exit "$(cat "$d/run_rc" 2>/dev/null || echo 0)" ;;
    start) exit "$(cat "$d/start_rc" 2>/dev/null || echo 0)" ;;
esac
STUB
    chmod +x "$cm_home/codeo-pool.sh"
}

# expect_no_script_but_pool: no container or sandbox script and no docker call was made.
expect_no_script_but_pool() {
    ! grep -qE '^(codeo-container|codeo-sandbox)\.sh |^docker ' "$cm_dir/calls" || fail "ran locally: $(cat "$cm_dir/calls")"
}
