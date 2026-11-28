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

# clean <text>: one line, trimmed.
clean() {
    local v
    v=$(printf '%s' "$1" | tr '\n\r' '  ')
    v=${v#"${v%%[![:space:]]*}"}
    v=${v%"${v##*[![:space:]]}"}
    printf '%s' "$v"
}

note_miss() { [[ -n $miss ]] || miss=$1; }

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
}

uname_out() { clean "$(uname "$@" 2>/dev/null)"; }
is_macos() { [[ $(uname_out -s) == Darwin ]]; }
is_wsl() {
    local r
    r=$(uname_out -r)
    r=$(printf '%s' "$r" | tr '[:upper:]' '[:lower:]')
    [[ $r == *microsoft* && -n ${WSL_DISTRO_NAME:-} ]]
}

# file_line <file> <sed-expr>: the sed -n output of a readable file, else a miss.
file_line() {
    val=
    if [[ ! -r $1 ]]; then note_miss "unknown: $1 not available"; return 1; fi
    val=$(clean "$(sed -n "$2" "$1" 2>/dev/null | head -n 1)")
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
        if file_line "$rel" 's/^PRETTY_NAME=//p'; then
            v=$val
            v=${v#\"}; v=${v%\"}; v=${v#\'}; v=${v%\'}
            val=$v
        fi
        [[ -n $val ]] || probe uname -sr
    fi
    if [[ -n $val ]] && is_wsl; then val="$val (WSL2, $WSL_DISTRO_NAME)"; fi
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
            case $val in *[!0-9]*) val= ;; *) val="$((val / 1073741824)) GiB" ;; esac
        fi
    else
        if file_line "${CODEO_MEMINFO:-/proc/meminfo}" 's/^MemTotal:[[:space:]]*\([0-9]*\).*/\1/p'; then
            n=$val
            case $n in *[!0-9]*) val= ;; *) val="$(((n + 524288) / 1048576)) GiB" ;; esac
        fi
    fi
    emit host_memory
}

fact_engine() {
    if [[ -n $1 ]]; then val=$1; else probe docker version --format '{{.Server.Platform.Name}} {{.Server.Version}}'; fi
    emit engine
}

fact_lan() {
    local out
    if is_macos; then
        probe ipconfig getifaddr en0 || probe ipconfig getifaddr en1
    else
        if probe hostname -I; then val=${val%% *}; fi
        if [[ -z $val ]] && command -v ip >/dev/null 2>&1; then
            out=$(ip route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([^ ]*\).*/\1/p' | head -n 1)
            val=$(clean "$out")
        fi
    fi
    emit lan_ip
}

fact_wifi() {
    if is_macos; then
        if probe networksetup -getairportnetwork en0; then
            case $val in
                "You are not associated"*) val=; note_miss 'unknown: networksetup printed nothing' ;;
                *redacted*) val=; miss='unknown: macOS hides the Wi-Fi name from command-line tools without Location Services permission' ;;
                *) val=${val#Current Wi-Fi Network: } ;;
            esac
        fi
    else
        probe iwgetid -r
        if [[ -z $val ]] && command -v nmcli >/dev/null 2>&1; then
            val=$(clean "$(nmcli -t -f active,ssid dev wifi 2>/dev/null | sed -n 's/^yes://p' | head -n 1)")
        fi
    fi
    emit wifi
}

capture() {
    local name= image= source= late= engine= have_engine=
    while [[ $# -gt 0 ]]; do
        case $1 in
            --name) [[ $# -ge 2 ]] || usage; name=$2; shift 2 ;;
            --image) [[ $# -ge 2 ]] || usage; image=$2; shift 2 ;;
            --source) [[ $# -ge 2 ]] || usage; source=$2; shift 2 ;;
            --engine) [[ $# -ge 2 ]] || usage; engine=$2; have_engine=1; shift 2 ;;
            --late) late=1; shift ;;
            *) usage ;;
        esac
    done
    [[ -n $name && -n $image ]] || usage
    case $source in host-command|sandbox) ;; *) usage ;; esac
    [[ -n $have_engine ]] || engine=

    local now
    now=$(date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null) || now=
    [[ -n $now ]] || now='unknown: date not available'
    echo '# codeo host record: facts about the machine that runs the containers. Never committed.'
    printf 'captured=%s\n' "$now"
    printf 'source=%s\n' "$source"
    [[ -z $late ]] || echo 'after_creation=yes'
    printf 'container=%s\n' "$(clean "$name")"
    printf 'image=%s\n' "$(clean "$image")"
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
