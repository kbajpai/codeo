#!/usr/bin/env bash
# Prints a record of the host machine's facts (name, user, OS, CPUs, memory, LAN address, Wi-Fi)
# for the launchers to store in the host's home directory. Bash 3.2 and macOS portable; reads
# local commands and files only, never a network service, and never evals or sources anything.
#
#   codeo-host.sh capture --name <container> --image <image> --source host-command|sandbox
#                         [--late] [--engine <text>]
#
# Prints the record on stdout and exits 0 whatever the host can or cannot tell. A fact it cannot
# supply reads `unknown: <reason>`. Exit 2 on bad arguments (one usage line on stderr).
# --late marks a record written after the container already existed (after_creation=yes).
# --engine replaces the Docker lookup (the sandbox launcher passes `sbx <version>`).
# Seams: CODEO_OS_RELEASE (default /etc/os-release), CODEO_MEMINFO (default /proc/meminfo).
set -uo pipefail

usage() {
    echo 'usage: codeo-host.sh capture --name <container> --image <image> --source host-command|sandbox [--late] [--engine <text>]' >&2
    exit 2
}

# val is the value a probe found; miss the reason of the first probe of a fact that found nothing.
val=
miss=

# Only bash builtins sit on the capture path besides the probed commands themselves, so a host with
# an empty PATH still gets a full record.

# clean <text>: one line (newlines become spaces), trimmed.
clean() {
    local v=${1//$'\n'/ }
    v=${v//$'\r'/ }
    v=${v#"${v%%[![:space:]]*}"}
    v=${v%"${v##*[![:space:]]}"}
    printf '%s' "$v"
}

last_miss=
note_miss() { last_miss=$1; [[ -n $miss ]] || miss=$1; }

# probe <cmd…>: run it; sets val to its cleaned output, or leaves val empty and records why.
probe() {
    local out
    val=
    if ! command -v "$1" >/dev/null 2>&1; then note_miss "unknown: $1 not available"; return 1; fi
    out=$("$@" 2>/dev/null) || true
    out=$(clean "$out")
    if [[ -z $out ]]; then note_miss "unknown: $1 printed nothing"; return 1; fi
    val=$out
}

# emit <key>: print key=value, or key=<reason> when no value was found.
emit() {
    if [[ -n $val ]]; then printf '%s=%s\n' "$1" "$val"; else printf '%s=%s\n' "$1" "${miss:-unknown: no source}"; fi
    val=
    miss=
    last_miss=
}

uname_out() {
    command -v uname >/dev/null 2>&1 || return 0
    clean "$(uname "$@" 2>/dev/null)"
}
is_macos() { [[ $(uname_out -s) == Darwin ]]; }
is_wsl() {
    case $(uname_out -r) in *[Mm][Ii][Cc][Rr][Oo][Ss][Oo][Ff][Tt]*) [[ -n ${WSL_DISTRO_NAME:-} ]] ;; *) return 1 ;; esac
}

# file_key <file> <prefix>: sets val to the rest of the first line of the file that starts with prefix.
file_key() {
    local line
    val=
    if [[ ! -r $1 ]]; then note_miss "unknown: $1 not available"; return 1; fi
    while IFS= read -r line || [[ -n $line ]]; do
        case $line in "$2"*) val=$(clean "${line#"$2"}"); break ;; esac
    done <"$1"
    if [[ -z $val ]]; then note_miss "unknown: $1 printed nothing"; return 1; fi
}

fact_name() {
    if is_macos; then probe scutil --get ComputerName; fi
    [[ -n $val ]] || probe hostname
    emit host_name
}

fact_user() { probe id -un; emit host_user; }

fact_os() {
    local p v rel=${CODEO_OS_RELEASE:-/etc/os-release}
    if is_macos; then
        if probe sw_vers -productName; then
            p=$val
            if probe sw_vers -productVersion; then val="$p $val"; else val=$p; fi
        fi
    else
        if file_key "$rel" PRETTY_NAME=; then
            v=$val
            v=${v#\"}; v=${v%\"}; v=${v#\'}; v=${v%\'}
            val=$v
        fi
    fi
    [[ -n $val ]] || probe uname -sr
    if [[ -n $val ]]; then
        if is_wsl; then val="$val (WSL2, $WSL_DISTRO_NAME)"; fi
    else
        miss=$last_miss
    fi
    emit host_os
}

fact_arch() { probe uname -m; emit host_arch; }

fact_cpus() {
    if is_macos; then probe sysctl -n hw.ncpu; fi
    [[ -n $val ]] || probe nproc
    emit host_cpus
}

fact_memory() {
    local n
    if is_macos; then
        if probe sysctl -n hw.memsize; then
            case $val in *[!0-9]*) val=; miss='unknown: memory size was not a number' ;; *) val="$((val / 1073741824)) GiB" ;; esac
        fi
    else
        if file_key "${CODEO_MEMINFO:-/proc/meminfo}" MemTotal:; then
            n=${val%%[!0-9]*}
            if [[ -n $n ]]; then val="$(((n + 524288) / 1048576)) GiB"; else val=; miss='unknown: memory size was not a number'; fi
        fi
    fi
    emit host_memory
}

fact_engine() {
    if [[ -n $1 ]]; then val=$1; else probe docker version --format '{{.Server.Platform.Name}} {{.Server.Version}}'; fi
    emit engine
}

# is_private <addr>: succeeds for a private address (IPv4 10/8, 172.16/12, 192.168/16, 100.64/10,
# 169.254/16; IPv6 fc00::/7, fe80::/10), fails for a public, loopback or non-address value.
# A zone (%eth0) or prefix length (/64) suffix is ignored.
is_private() {
    local a=${1%%%*} o1 o2 o3 o4
    a=${a%%/*}
    if [[ $a =~ ^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$ ]]; then
        o1=$((10#${BASH_REMATCH[1]})); o2=$((10#${BASH_REMATCH[2]}))
        o3=$((10#${BASH_REMATCH[3]})); o4=$((10#${BASH_REMATCH[4]}))
        ((o1 <= 255 && o2 <= 255 && o3 <= 255 && o4 <= 255)) || return 1
        ((o1 == 10)) && return 0
        ((o1 == 172 && o2 >= 16 && o2 <= 31)) && return 0
        ((o1 == 192 && o2 == 168)) && return 0
        ((o1 == 100 && o2 >= 64 && o2 <= 127)) && return 0
        ((o1 == 169 && o2 == 254)) && return 0
        return 1
    fi
    [[ $a == *:* && $a != *[!0-9a-fA-F:]* ]] || return 1
    case $a in
        [fF][cCdD][0-9a-fA-F][0-9a-fA-F]:*) return 0 ;;
        [fF][eE][89abAB][0-9a-fA-F]:*) return 0 ;;
    esac
    return 1
}

fact_lan() {
    local out w prev c cands=
    if is_macos; then
        if probe ipconfig getifaddr en0; then cands=$val; fi
        if probe ipconfig getifaddr en1; then cands="$cands $val"; fi
    else
        if probe hostname -I; then cands=$val; fi
        if command -v ip >/dev/null 2>&1; then
            out=$(ip route get 1.1.1.1 2>/dev/null) || out=
            prev=
            for w in $out; do
                if [[ $prev == src ]]; then cands="$cands $w"; break; fi
                prev=$w
            done
        fi
    fi
    val=
    for c in $cands; do
        if is_private "$c"; then val=$c; break; fi
    done
    if [[ -z $val && -n $cands ]]; then miss="unknown: the host's address is public, so it is not recorded"; fi
    emit lan_ip
}

fact_wifi() {
    local line
    if is_macos; then
        if probe networksetup -getairportnetwork en0; then
            case $val in
                "You are not associated"*) val=; miss='unknown: not connected to Wi-Fi' ;;
                *redacted*) val=; miss='unknown: macOS hides the Wi-Fi name from command-line tools without Location Services permission' ;;
                *) val=${val#Current Wi-Fi Network: } ;;
            esac
        fi
    else
        local have_iw= have_nm=
        command -v iwgetid >/dev/null 2>&1 && have_iw=1
        command -v nmcli >/dev/null 2>&1 && have_nm=1
        if [[ -z $have_iw && -z $have_nm ]]; then
            miss='unknown: neither iwgetid nor nmcli is available'
        else
            if [[ -n $have_iw ]]; then probe iwgetid -r || true; fi
            if [[ -z $val && -n $have_nm ]]; then
                while IFS= read -r line; do
                    case $line in yes:*) val=$(clean "${line#yes:}"); break ;; esac
                done < <(nmcli -t -f active,ssid dev wifi 2>/dev/null)
                [[ -n $val ]] || { [[ -n $miss ]] || miss='unknown: nmcli printed nothing'; }
            fi
        fi
    fi
    emit wifi
}

capture() {
    local name= image= source= late= engine= have_engine= got_name= got_image=
    while [[ $# -gt 0 ]]; do
        case $1 in
            --name) [[ $# -ge 2 ]] || usage; name=$2; got_name=1; shift 2 ;;
            --image) [[ $# -ge 2 ]] || usage; image=$2; got_image=1; shift 2 ;;
            --source) [[ $# -ge 2 ]] || usage; source=$2; shift 2 ;;
            --engine) [[ $# -ge 2 ]] || usage; engine=$2; have_engine=1; shift 2 ;;
            --late) late=1; shift ;;
            *) usage ;;
        esac
    done
    [[ -n $got_name && -n $got_image ]] || usage
    case $source in host-command|sandbox) ;; *) usage ;; esac
    [[ -n $have_engine ]] || engine=

    local now
    now=$(date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null) || now=
    [[ -n $now ]] || now='unknown: date not available'
    echo '# codeo host record: facts about the machine that runs the containers. Never committed.'
    printf 'captured=%s\n' "$now"
    printf 'source=%s\n' "$source"
    [[ -z $late ]] || echo 'after_creation=yes'
    name=$(clean "$name"); image=$(clean "$image")
    printf 'container=%s\n' "${name:-unknown: not given}"
    printf 'image=%s\n' "${image:-unknown: not given}"
    fact_name
    fact_user
    fact_os
    fact_arch
    fact_cpus
    fact_memory
    fact_engine "$(clean "$engine")"
    fact_lan
    fact_wifi
}

main() {
    [[ $# -ge 1 ]] || usage
    case $1 in
        capture) shift; capture "$@" ;;
        *) usage ;;
    esac
}

main "$@"
