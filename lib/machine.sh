#!/usr/bin/env bash
# Which machine is acting. Source it; it sources nothing and prints nothing at source time.
# The lock's fields are read through $CODEO_STATE_DIR/active.
#
# Functions:
#   codeo_machine_label H  prints the machine label for host H (container, web, local): $CODEO_MACHINE,
#                          else the web label saved in <git dir>/codeo-live-machine, else the lock's
#                          volume, sandbox or session, else `hostname`; always one valid ref component
#   codeo_ref_label TEXT   prints TEXT as one valid ref component

# A lock field's value; the lock aligns its values with spaces after the colon.
codeo_lock_field() { sed -n "s/^$1:[[:space:]]*//p" "$CODEO_STATE_DIR/active" | head -n 1; }

# The host this checkout acts as: the lock's host (local when there is no lock or it names none), and
# web whatever the lock says in a hosted web session (init may have written local). The live signal's
# machine label and a lease's checkout label both come from this, so they cannot drift apart.
codeo_effective_host() {
    local host=local lock_host=
    if [[ -f $CODEO_STATE_DIR/active ]]; then lock_host=$(codeo_lock_field host); fi
    [[ -z $lock_host ]] || host=$lock_host
    [[ ${CLAUDE_CODE_REMOTE:-} != true ]] || host=web
    printf '%s' "$host"
}

# A label that is one valid ref component whatever the host calls itself: only [A-Za-z0-9._-],
# at most 64 characters, no "..", no leading or trailing ".", no ".lock" suffix.
codeo_ref_label() {
    local label
    label=$(printf '%s' "$1" | tr -c 'A-Za-z0-9._-' '-' | cut -c 1-64 | sed 's/\.\.*\./-/g; s/^\./-/; s/\.$/-/')
    label=${label/%.lock/-lock}
    [[ -n $label ]] || label=unknown
    printf '%s' "$label"
}

# Where a web checkout keeps its first machine label, so a session id that changes later does not
# publish under a second one.
codeo_label_file() { git rev-parse --git-path codeo-live-machine; }

# The saved web label, or nothing when there is none or it is not already a clean ref label.
codeo_saved_label() {
    local saved
    saved=$(head -n 1 "$(codeo_label_file)" 2> /dev/null) || saved=
    if [[ -n $saved && $(codeo_ref_label "$saved") == "$saved" ]]; then printf '%s' "$saved"; fi
}

# Portable 8-hex-character hash of a string (prefers shasum for macOS/BSD and gnu-free tests).
codeo_short_path_hash() {
    local p=$1 h=
    if command -v shasum > /dev/null 2>&1; then
        h=$(printf '%s' "$p" | shasum -a 256 | awk '{print $1}')
    elif command -v sha256sum > /dev/null 2>&1; then # gnu-free: ok
        h=$(printf '%s' "$p" | sha256sum | awk '{print $1}') # gnu-free: ok
    elif command -v openssl > /dev/null 2>&1; then
        h=$(printf '%s' "$p" | openssl dgst -sha256 | awk '{print $NF}')
    else
        h=$(printf '%s' "$p" | cksum | awk '{printf "%08x", $1}')
    fi
    printf '%s' "${h:0:8}"
}

# Short physical-path hash of the current checkout so two local checkouts/worktrees on the same host
# get distinct machine labels while symlinked paths to the same checkout get the same label.
codeo_local_path_hash() {
    local top phys
    top=$(git rev-parse --show-toplevel 2> /dev/null || pwd)
    phys=$(cd "$top" 2> /dev/null && pwd -P) || phys=$(pwd -P)
    codeo_short_path_hash "$phys"
}

codeo_machine_label() {
    local host=$1 name= saved base_part path_hash
    if [[ -n ${CODEO_MACHINE:-} ]]; then
        name=$CODEO_MACHINE
    elif [[ $host == web ]] && saved=$(codeo_saved_label) && [[ -n $saved ]]; then
        name=$saved
    else
        case $host in
            container) name=$(codeo_lock_field volume); [[ -n $name ]] || name=$(codeo_lock_field sandbox) ;;
            web)
                name=$(codeo_lock_field session)
                [[ -n $name && $name != unknown ]] || name=${CLAUDE_CODE_REMOTE_SESSION_ID:-}
                name=${name#cse_}
                name=${name#session_}
                [[ -z $name || $name == unknown ]] || name=web-${name:0:8}
                ;;
        esac
        [[ -n $name && $name != unknown ]] || name=$({ hostname || uname -n; } 2> /dev/null || true)
        [[ -n $name ]] || name=unknown
        if [[ $host == local ]]; then
            path_hash=$(codeo_local_path_hash)
            base_part=$(codeo_ref_label "$name" | cut -c 1-55)
            name="${base_part}-${path_hash}"
        fi
    fi
    codeo_ref_label "$name"
}
