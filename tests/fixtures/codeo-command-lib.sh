# shellcheck shell=bash
# Shared helpers for tests/codeo-command.test.sh: the scratch directory and its cleanup, the shared tool mirror, the
# stubbed host (cm_setup) and the runner (cm_run). Sourced; defines functions and variables, runs no case.
# Sets repo, script, bash_abs, failures, current, scratch, mirror and cm_sys_shared, and installs the EXIT trap that
# removes the scratch directory.

# shellcheck source=system-mirror.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/fixtures/system-mirror.sh"

repo_root() { cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd; }
repo=$(repo_root)
script="$repo/.devcontainer/codeo"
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
mirror="$scratch/system"
system_mirror "$mirror"

# cm_sys_shared: the tool links every case needs, built once here from the mirror. It holds links to the plain system
# tools codeo and the stubs use, and never docker, sbx, git or curl, so a program a case removes from bin/ is missing
# whatever the host has installed. A case never touches it: cm_sys copies it.
cm_sys_shared="$scratch/sys-shared"
mkdir -p "$cm_sys_shared"
for cm_t in bash env cat grep sed sort cut head tail tr wc mkdir mv cp rm chmod mktemp readlink \
    dirname basename ls sleep date find id flock cmp jq sha256sum awk; do
    # A fixed list of plain tools, never a host-only sbx, docker or code, so the mirror's copy is the same one.
    cm_p=$(PATH="$mirror" command -v "$cm_t" 2>/dev/null) || continue
    ln -sf "$cm_p" "$cm_sys_shared/$cm_t"
done
unset cm_t cm_p

# cm_sys: $cm_dir/sys is a private copy of cm_sys_shared (a real directory of links), so a case that removes a tool
# from it deletes from its own copy only.
cm_sys() { cp -a "$cm_sys_shared" "$cm_dir/sys"; }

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
for a in "$@"; do
    case "$a" in
        clone) [[ ! -e "$d/clone_fail" ]] || { echo "fatal: unable to access '${CODEO_REPO_URL-}'" >&2; exit 1; }; [[ ! -e "$d/slow" ]] || sleep 0.3; mkdir -p "${@: -1}"; exit 0 ;;
        --show-toplevel) cat "$d/toplevel" 2>/dev/null || exit 1; exit 0 ;;
        set-url) [[ ! -e "$d/seturl_fail" ]] || { echo "fatal: unable to access '${CODEO_REPO_URL-}'" >&2; exit 1; }; exit 0 ;;
        fetch) [[ ! -e "$d/fetch_fail" ]] || { echo "fatal: unable to access '${CODEO_REPO_URL-}'" >&2; exit 1; }; exit 0 ;;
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
for a in "$@"; do
    if grep -qxF -- "${a##*/}" "$d/missing" 2>/dev/null; then exit 22; fi
done
while [[ $# -gt 0 ]]; do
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
    printf '#!/bin/bash\n[[ -n "${STUB_LOGIN:-}" ]] || exit 1\necho "$STUB_LOGIN"\n' >"$cm_dir/bin/gh"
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
        ${CODEO_ROOT:+CODEO_ROOT="$CODEO_ROOT"} ${cm_tmp:+TMPDIR="$cm_tmp"} ${CM_CDPATH:+CDPATH="$CM_CDPATH"} \
        "$bash_abs" "${cm_script:-$script}" "$@") >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    cm_out=$(cat "$cm_dir/out")
    cm_err=$(cat "$cm_dir/err")
}
