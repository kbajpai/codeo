#!/usr/bin/env bash
# Names the machine a codeo run happened on, from the host record (${CODEO_HOST_RECORD:-$HOME/.codeo-host}, the
# key=value file scripts/meta.sh shows). Source it; it is safe under `set -euo pipefail` and does nothing at
# source time. The record is read line by line and never sourced or evaluated; CRLF line endings are tolerated.
#
#   codeo_host_tag     prints a short machine tag, `<os>-<arch>` lowercased, <os> being the
#                      OS family: `wsl1`/`wsl2` when host_os carries a `(WSL2, <distro>)` marker, `macos` for macOS/Darwin,
#                      else `linux` (Ubuntu, DGX OS ... the distro is in codeo_host_label only), then host_arch. E.g. `linux-x86_64`, `macos-arm64`, `wsl2-x86_64`. Prints `unrecorded` when
#                      there is no readable record or host_os or host_arch is missing.
#   codeo_host_label   prints the full label `<host_name> · <host_os> <host_arch> · <N> CPUs · <memory> · <engine>`,
#                      leaving out a fact the record lacks; `unrecorded` when there is no readable record or no fact.
#
# A fact that reads `unknown: <reason>` counts as missing. Both always return 0.

# _codeo_host_read   sets _codeo_h_name/_os/_arch/_cpus/_mem/_engine from the record; returns 1 without a readable one.
_codeo_host_read() {
    local record=${CODEO_HOST_RECORD:-${HOME:-}/.codeo-host} line key value
    _codeo_h_name='' _codeo_h_os='' _codeo_h_arch='' _codeo_h_cpus='' _codeo_h_mem='' _codeo_h_engine=''
    [[ -f $record && -r $record ]] || return 1
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        [[ $line == '#'* || $line != *=* ]] && continue
        key=${line%%=*}
        value=${line#*=}
        [[ $value == 'unknown:'* ]] && value=
        case $key in
            host_name) _codeo_h_name=$value ;;
            host_os) _codeo_h_os=$value ;;
            host_arch) _codeo_h_arch=$value ;;
            host_cpus) _codeo_h_cpus=$value ;;
            host_memory) _codeo_h_mem=$value ;;
            engine) _codeo_h_engine=$value ;;
        esac
    done < "$record"
    return 0
}

codeo_host_tag() {
    local os word
    if ! _codeo_host_read || [[ -z $_codeo_h_os || -z $_codeo_h_arch ]]; then
        echo unrecorded
        return 0
    fi
    if [[ $_codeo_h_os =~ \(WSL([0-9]*) ]]; then
        os=wsl${BASH_REMATCH[1]}
    else
        word=$(printf '%s' "${_codeo_h_os%%[[:space:]]*}" | tr '[:upper:]' '[:lower:]')
        case $word in
            macos | darwin | mac*) os=macos ;;
            *) os=linux ;;
        esac
    fi
    printf '%s-%s\n' "$os" "$(printf '%s' "$_codeo_h_arch" | tr '[:upper:]' '[:lower:]' | tr -s '[:space:]' '-')"
}

codeo_host_label() {
    local parts=() sys=
    if ! _codeo_host_read; then
        echo unrecorded
        return 0
    fi
    [[ -n $_codeo_h_name ]] && parts+=("$_codeo_h_name")
    sys=${_codeo_h_os:+$_codeo_h_os}
    [[ -n $_codeo_h_arch ]] && sys=${sys:+$sys }$_codeo_h_arch
    [[ -n $sys ]] && parts+=("$sys")
    [[ -n $_codeo_h_cpus ]] && parts+=("$_codeo_h_cpus CPUs")
    [[ -n $_codeo_h_mem ]] && parts+=("$_codeo_h_mem")
    [[ -n $_codeo_h_engine ]] && parts+=("$_codeo_h_engine")
    if ((${#parts[@]} == 0)); then
        echo unrecorded
        return 0
    fi
    local out=${parts[0]} p
    for p in "${parts[@]:1}"; do out+=" · $p"; done
    printf '%s\n' "$out"
}
