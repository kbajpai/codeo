#!/usr/bin/env bash
# codeo-template: 7
# Prints a record of the host machine's facts (name, user, OS, CPUs, memory, LAN address, Wi-Fi)
# for the launchers to store in the host's home directory. Bash 3.2 and macOS portable; reads
# local commands and files only, never a network service, and never evals or sources anything.
#
#   codeo-host.sh capture --name <container> --image <image> --source host-command|sandbox|host
#                         [--late] [--engine <text>]
#
# Prints the record on stdout and exits 0 whatever the host can or cannot tell. A fact it cannot
# supply reads `unknown: <reason>`. Exit 2 on bad arguments (one usage line on stderr).
# -h or --help prints the help on stdout (exit 0).
# --late marks a record written after the container already existed (after_creation=yes).
# --engine replaces the Docker lookup (the sandbox launcher passes `sbx <version>`).
# Seams: CODEO_OS_RELEASE (default /etc/os-release), CODEO_MEMINFO (default /proc/meminfo), CODEO_SERVE_HOME / CODEO_HOME
# (where serve.conf lives, default the codeo home directory), CODEO_SYS_NET (default /sys/class/net).
set -uo pipefail

usage() {
    {
        echo 'usage: codeo-host.sh capture --name <container> --image <image> --source host-command|sandbox|host [--late] [--engine <text>]'
        echo "Try 'codeo-host.sh --help' for more information."
    } >&2
    exit 2
}

# help_text: print the help of the script on stdout.
help_text() {
    cat <<'HELP'
NAME
  codeo-host.sh - print a record of the machine that runs the containers

SYNOPSIS
  codeo-host.sh capture --name <container> --image <image> --source host-command|sandbox|host
                [--late] [--engine <text>]

DESCRIPTION
  Print the facts of the host (its name, user, OS, architecture, CPUs, memory, container engine, LAN
  address and Wi-Fi network) as key=value lines on stdout, for the launchers to store in the host's
  home directory. It runs local commands and reads local files only, and never contacts a network
  service. A fact the host cannot tell reads "unknown: <reason>".

  Command:
    capture   print the record

  -h or --help among the arguments of capture, before any --, prints this help; after a --, an
  argument that begins with - is a usage error. A bad or missing argument, or an unknown command,
  prints the usage on stderr, exits 2 and prints no record.
  An option value that is -h or --help is not taken as a value: it prints this help.

OPTIONS
  --name <container>   the name of the container or sandbox the record belongs to (required, unless --source host)
  --image <image>      the image it runs (required, unless --source host)
  --source <source>    who asks: host-command, sandbox or host (required); host prints a live record
                       with no container or image, so --name and --image are optional and --late is refused
  --late               mark a record written after the container already existed (after_creation=yes)
  --engine <text>      the container engine to record, instead of asking Docker (the sandbox launcher
                       passes sbx and its version)
  --                   end of options; an argument after it that begins with - is a usage error
  -h, --help           print this help and exit

EXIT STATUS
  0  the record was printed, whatever the host can or cannot tell
  2  usage error

ENVIRONMENT
  CODEO_OS_RELEASE  the file read for the OS name (default /etc/os-release)
  CODEO_MEMINFO     the file read for the memory size (default /proc/meminfo)
  CODEO_SERVE_HOME  the directory holding serve.conf, read for pool_role and pool_name (default CODEO_HOME, else the codeo home directory)
  CODEO_HOME        the same directory when CODEO_SERVE_HOME is not set
  CODEO_SYS_NET     the directory listing the network interfaces (default /sys/class/net); a Linux host with an
                    interface other than lo and none wireless records wifi=none

EXAMPLES
  codeo-host.sh capture --name issue-42 --image app-image --source host-command
  codeo-host.sh capture --name issue-42 --image app-image --source sandbox --late --engine 'sbx 0.1'
HELP
}

# wants_help <args...>: succeed when -h or --help appears before any --.
wants_help() {
    local a
    for a in "$@"; do
        case $a in
            --) return 1 ;;
            -h | --help) return 0 ;;
        esac
    done
    return 1
}

# val is the value a probe found; miss the reason of the first probe of a fact that found nothing.
val=
miss=

# Only bash builtins sit on the capture path besides the probed commands themselves, so a host with
# an empty PATH still gets every key; each fact then reads unknown with its reason, the capture time
# included.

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
    local out rc=0
    val=
    if ! command -v "$1" >/dev/null 2>&1; then note_miss "unknown: $1 not available"; return 1; fi
    out=$("$@" 2>/dev/null) || rc=$?
    out=$(clean "$out")
    if [[ -z $out ]]; then note_miss "unknown: $1 printed nothing"; return 1; fi
    if ((rc != 0)); then note_miss "unknown: $1 failed"; return 1; fi
    val=$out
}

# emit <key>: print key=value, or key=<reason> when no value was found.
emit() {
    if [[ -n $val ]]; then printf '%s=%s\n' "$1" "$val"; else printf '%s=%s\n' "$1" "${miss:-unknown: no source}"; fi
    val=
    miss=
    last_miss=
}

# lan_note <text>: appends " (<text>)" to a value that was found, where the value may mislead. A
# missing value stays missing: a reason is never given a caveat.
lan_note() { [[ -z $val ]] || val="$val ($1)"; }

uname_out() {
    command -v uname >/dev/null 2>&1 || return 0
    clean "$(uname "$@" 2>/dev/null)"
}
is_macos() { [[ $(uname_out -s) == Darwin ]]; }
# wsl_version: prints 1 or 2 on a WSL host (WSL_DISTRO_NAME set), nothing elsewhere. The kernel release
# tells them apart: WSL2 names itself WSL2 or microsoft-standard, WSL1 only says Microsoft.
wsl_version() {
    [[ -n ${WSL_DISTRO_NAME:-} ]] || return 0
    case $(uname_out -r) in
        *[Ww][Ss][Ll]2*|*[Mm][Ii][Cc][Rr][Oo][Ss][Oo][Ff][Tt]-[Ss][Tt][Aa][Nn][Dd][Aa][Rr][Dd]*) echo 2 ;;
        *[Mm][Ii][Cc][Rr][Oo][Ss][Oo][Ff][Tt]*) echo 1 ;;
    esac
}

# wsl_mirrored: succeeds when WSL reports mirrored networking, where the address is the Windows
# machine's. Only an exact "mirrored" from a wslinfo that exits 0 counts; a missing wslinfo (an older
# WSL cannot be mirrored), a failing one or any other mode leaves the VM note on.
wsl_mirrored() {
    local out
    command -v wslinfo >/dev/null 2>&1 || return 1
    out=$(wslinfo --networking-mode 2>/dev/null) || return 1
    [[ $(clean "$out") == mirrored ]]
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

# fact_pool: pool_role (controller, worker or none) and pool_name (the serve name, unnamed when a role has none, none exactly
# when pool_role is none). A copy of machine_role in codeo-pool.sh, written for bash 3.2 and standing alone: keep it in step
# with codeo-pool.sh. serve.conf is read with a line loop (never sourced), a trailing CR dropped, under CODEO_SERVE_HOME,
# else CODEO_HOME, else legacy $HOME/@CODENAME@ when it exists as a directory and is not a git checkout, else
# ${XDG_DATA_HOME:-$HOME/.local/share}/@CODENAME@. First match wins: role= controller or worker (any other value ignored);
# kind=installed or a serve.known_hosts file is a controller; name=local is a controller; any other name= is a worker; else none.
default_home() {
    local xdg
    if [[ -n "${HOME:-}" && -d "$HOME/@CODENAME@" && ! -e "$HOME/@CODENAME@/.git" ]]; then
        printf '%s\n' "$HOME/@CODENAME@"
        return 0
    fi
    if [[ "${XDG_DATA_HOME:-}" == /* ]]; then
        xdg=$XDG_DATA_HOME
        while [[ "$xdg" == */ && "$xdg" != / ]]; do xdg=${xdg%/}; done
        printf '%s\n' "${xdg%/}/@CODENAME@"
        return 0
    fi
    printf '%s\n' "${HOME:-}/.local/share/@CODENAME@"
}
fact_pool() {
    local home conf key value role= kind= name= prole=none pname=none
    if [[ -n "${CODEO_SERVE_HOME:-}" ]]; then home=$CODEO_SERVE_HOME
    elif [[ -n "${CODEO_HOME:-}" ]]; then home=$CODEO_HOME
    else home=$(default_home)
    fi
    conf=$home/serve.conf
    if [[ -r $conf && -f $conf ]]; then
        while IFS='=' read -r key value || [[ -n $key ]]; do
            key=${key//$'\r'/}
            value=$(clean "$value")
            case $key in
                role) if [[ -z $role && ( $value == controller || $value == worker ) ]]; then role=$value; fi ;;
                kind) [[ -n $kind ]] || kind=$value ;;
                name) [[ -n $name ]] || name=$value ;;
            esac
        done <"$conf"
        if [[ -n $role ]]; then prole=$role
        elif [[ $kind == installed ]]; then prole=controller
        elif [[ $name == local ]]; then prole=controller
        elif [[ -n $name ]]; then prole=worker
        elif [[ -e $home/serve.known_hosts ]]; then prole=controller
        fi
        if [[ $prole != none ]]; then pname=${name:-unnamed}; fi
    fi
    printf 'pool_role=%s\npool_name=%s\n' "$prole" "$pname"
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
        local wv; wv=$(wsl_version)
        if [[ -n $wv ]]; then val="$val (WSL$wv, $WSL_DISTRO_NAME)"; fi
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
            case $val in *[!0-9]*) val=; miss='unknown: memory size was not a number' ;; *) val="$(((val + 536870912) / 1073741824)) GiB" ;; esac
        fi
    else
        if file_key "${CODEO_MEMINFO:-/proc/meminfo}" MemTotal:; then
            n=${val%%[!0-9]*}
            if [[ -n $n ]]; then val="$(((n + 524288) / 1048576)) GiB"; else val=; miss='unknown: memory size was not a number'; fi
        fi
    fi
    [[ $(wsl_version) != 2 ]] || lan_note "WSL2 VM, $WSL_DISTRO_NAME"
    emit host_memory
}

fact_engine() {
    if [[ -n $1 ]]; then
        val=$1
    elif probe docker version --format '{{.Server.Platform.Name}} {{.Server.Version}}'; then
        # An empty platform name leaves only the version once trimmed: that is a plain engine.
        case $val in *[[:space:]]*) ;; *) val="Docker Engine $val" ;; esac
    fi
    emit engine
}

# is_private <addr>: succeeds for a private address (IPv4 10/8, 172.16/12, 192.168/16, 100.64/10,
# 169.254/16; IPv6 fc00::/7, fe80::/10), fails for a public, loopback or non-address value (an IPv4
# octet with a leading zero or above 255 is not an address).
# A zone (%eth0) or prefix length (/64) suffix is ignored.
is_private() {
    local a=${1%%%*} o1 o2 o3 o4
    a=${a%%/*}
    if [[ $a =~ ^(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})$ ]]; then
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

# is_address <addr>: succeeds for a usable, well-formed address: an IPv4 dotted quad (octets 0-255,
# no leading zero) or a plausible IPv6 literal, but never a loopback, unspecified, broadcast or
# multicast one (those are not LAN addresses and not public ones either). A zone or prefix length
# suffix is ignored.
is_address() {
    local a=${1%%%*} head tail g n oldifs=$IFS
    a=${a%%/*}
    if [[ $a =~ ^(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})$ ]]; then
        ((BASH_REMATCH[1] <= 255 && BASH_REMATCH[2] <= 255 && BASH_REMATCH[3] <= 255 && BASH_REMATCH[4] <= 255)) || return 1
        ((BASH_REMATCH[1] != 0 && BASH_REMATCH[1] != 127 && BASH_REMATCH[1] < 224)) || return 1
        return 0
    fi
    [[ $a == *:*:* && $a != *[!0-9a-fA-F:]* && $a != *:::* ]] || return 1
    case $a in ::|::1|[fF][fF]*) return 1 ;; esac
    head=$a; tail=
    if [[ $a == *::* ]]; then
        head=${a%%::*}; tail=${a#*::}
        [[ $tail != *::* ]] || return 1
    fi
    n=0
    IFS=:
    # shellcheck disable=SC2086
    set -- $head $tail
    IFS=$oldifs
    for g in "$@"; do
        [[ $g =~ ^[0-9a-fA-F]{1,4}$ ]] || return 1
        n=$((n + 1))
    done
    if [[ $a == *::* ]]; then ((n <= 7)); else ((n == 8)); fi
}

lan_public="unknown: the host's address is public, so it is not recorded"

# is_tunnel_iface <name>: succeeds for a VPN or tunnel interface name.
is_tunnel_iface() {
    case $1 in tailscale*|wg*|tun*|tap*|utun*|zt*) return 0 ;; esac
    return 1
}

# lan_pick <addr…>: sets val to the first private address. With none private, miss says the address
# is public only when a candidate is a well-formed address; a malformed value is not public, so it
# leaves miss alone (no address ever appears in a reason).
lan_pick() {
    local c wellformed=
    val=
    for c in "$@"; do
        is_address "$c" || continue
        if is_private "$c"; then val=$c; return 0; fi
        wellformed=1
    done
    if [[ -n $wellformed ]]; then miss=$lan_public; fi
    return 1
}

# The LAN address is the private address of the interface the default route uses. Linux: the source
# of the route to 1.1.1.1 is decisive (`ip route get` only reads the routing table, nothing is sent);
# without a usable one, the global addresses of the interfaces that are not Docker/libvirt bridges;
# without `ip`, `hostname -I` minus 172.17.*. macOS: the default route's interface, else en0 then en1.
fact_lan() {
    local out w prev line iface= src= a dev= e0=
    local -a cands=()
    val=
    if is_macos; then
        if command -v route >/dev/null 2>&1; then
            out=$(route -n get default 2>/dev/null) || out=
            while IFS= read -r line; do
                case $line in *interface:*) iface=$(clean "${line#*interface:}"); break ;; esac
            done <<<"$out"
            case $iface in *[!A-Za-z0-9._-]*) iface= ;; esac
        fi
        if [[ -n $iface ]]; then
            if probe ipconfig getifaddr "$iface"; then cands=("$val"); fi
        else
            if probe ipconfig getifaddr en0; then e0=$val; cands=("$val"); fi
            if probe ipconfig getifaddr en1; then cands=(${cands[@]+"${cands[@]}"} "$val"); fi
        fi
        lan_pick ${cands[@]+"${cands[@]}"} || true
        if [[ -z $iface && -n $val ]]; then
            if [[ $val == "$e0" ]]; then lan_note "on en0, the default route was not read"; else lan_note "on en1, the default route was not read"; fi
        fi
        [[ -n $val || -n $miss ]] || miss='unknown: ipconfig printed nothing usable'
    elif command -v ip >/dev/null 2>&1; then
        out=$(ip route get 1.1.1.1 2>/dev/null) || out=
        prev=
        for w in $out; do
            if [[ $prev == dev ]]; then dev=$w; fi
            if [[ $prev == src ]]; then src=$w; break; fi
            prev=$w
        done
        if [[ -n $src ]] && is_address "$src"; then
            lan_pick "$src" || true
            case $dev in *[!A-Za-z0-9._-]*) dev= ;; esac
            if [[ -n $val && -n $dev ]] && is_tunnel_iface "$dev"; then lan_note "on $dev, a tunnel interface"; fi
        else
            out=$(ip -o -4 addr show scope global 2>/dev/null) || out=
            while IFS= read -r line; do
                # shellcheck disable=SC2086
                set -- $line
                case ${2:-} in docker*|br-*|virbr*|veth*) continue ;; esac
                ! is_tunnel_iface "${2:-}" || continue
                [[ ${3:-} == inet && -n ${4:-} ]] || continue
                cands=(${cands[@]+"${cands[@]}"} "${4%%/*}")
            done <<<"$out"
            lan_pick ${cands[@]+"${cands[@]}"} || true
            [[ -n $val || -n $miss ]] || miss='unknown: ip printed nothing usable'
        fi
    else
        if probe hostname -I; then
            for a in $val; do
                case $a in 172.17.*) ;; *) cands=(${cands[@]+"${cands[@]}"} "$a") ;; esac
            done
            lan_pick ${cands[@]+"${cands[@]}"} || true
            if [[ $val =~ ^172\.(1[6-9]|2[0-9]|3[01])\. ]]; then lan_note "from hostname -I, interface not known"; fi
            [[ -n $val || -n $miss ]] || miss='unknown: hostname printed nothing usable'
        fi
    fi
    [[ $(wsl_version) != 2 ]] || wsl_mirrored || lan_note "WSL2 VM, $WSL_DISTRO_NAME"
    emit lan_ip
}

wifi_withheld='unknown: macOS did not report a Wi-Fi network name (not connected, or the name is withheld without Location Services permission)'

# mac_wifi_device: sets val to the device of the "Wi-Fi" hardware port (blank-line separated blocks of
# Hardware Port / Device / Ethernet Address), or leaves it empty with miss set.
mac_wifi_device() {
    local out line port= dev= seen=
    val=
    if ! command -v networksetup >/dev/null 2>&1; then miss='unknown: networksetup not available'; return 1; fi
    out=$(networksetup -listallhardwareports 2>/dev/null) || true
    if [[ -z $(clean "$out") ]]; then miss='unknown: networksetup printed nothing'; return 1; fi
    while IFS= read -r line || [[ -n $line ]]; do
        line=$(clean "$line")
        case $line in
            '') port= ;;
            'Hardware Port:'*) port=$(clean "${line#Hardware Port:}"); if [[ $port == Wi-Fi ]]; then seen=1; fi ;;
            'Device:'*) if [[ $port == Wi-Fi && -z $dev ]]; then dev=$(clean "${line#Device:}"); fi ;;
        esac
    done <<<"$out"
    if [[ -z $seen ]]; then miss='unknown: this Mac has no Wi-Fi interface'; return 1; fi
    case $dev in
        ''|*[!A-Za-z0-9]*) miss='unknown: networksetup gave no usable Wi-Fi device name'; return 1 ;;
    esac
    val=$dev
}

# wired_only: succeed when CODEO_SYS_NET (default /sys/class/net) lists at least one interface that is not lo
# and none of them is wireless (a wireless or phy80211 subdirectory); a missing directory is no evidence.
# fact_wifi skips it on WSL, where the interfaces are the VM's virtual ones and say nothing about the host's Wi-Fi.
wired_only() {
    local d i seen=
    d=${CODEO_SYS_NET:-/sys/class/net}
    for i in "$d"/*; do
        [[ -e $i ]] || continue
        [[ ${i##*/} == lo ]] && continue
        [[ -d $i/wireless || -d $i/phy80211 ]] && return 1
        seen=1
    done
    [[ -n $seen ]]
}

fact_wifi() {
    local line dev out rest
    if is_macos; then
        if mac_wifi_device; then
            dev=$val
            val=
            out=$(networksetup -getairportnetwork "$dev" 2>/dev/null) || true
            while IFS= read -r line || [[ -n $line ]]; do
                line=${line%$'\r'}
                case $line in
                    'Current Wi-Fi Network: '*)
                        rest=$(clean "${line#Current Wi-Fi Network: }")
                        case $rest in *[Rr][Ee][Dd][Aa][Cc][Tt][Ee][Dd]*) rest= ;; esac
                        val=$rest
                        break ;;
                esac
            done <<<"$out"
            [[ -n $val ]] || miss=$wifi_withheld
        fi
    elif [[ -z ${WSL_DISTRO_NAME:-} ]] && wired_only; then
        val=none
    else
        local have_iw= have_nm=
        command -v iwgetid >/dev/null 2>&1 && have_iw=1
        command -v nmcli >/dev/null 2>&1 && have_nm=1
        if [[ -z $have_iw && -z $have_nm ]]; then
            miss='unknown: neither iwgetid nor nmcli is available'
        else
            if [[ -n $have_iw ]]; then probe iwgetid -r || true; fi
            if [[ -z $val && -n $have_nm ]]; then
                local nm_lines=
                while IFS= read -r line; do
                    nm_lines=1
                    case $line in yes:*) val=$(clean "${line#yes:}"); val=${val//\\:/:}; break ;; esac
                done < <(nmcli -t -f active,ssid dev wifi 2>/dev/null)
                [[ -n $val ]] || { [[ -n $miss ]] || { if [[ -n $nm_lines ]]; then miss='unknown: nmcli reported no active Wi-Fi network'; else miss='unknown: nmcli printed nothing'; fi; }; }
            fi
            if [[ -z $val && -n $have_iw && -n $have_nm ]]; then miss='unknown: neither iwgetid nor nmcli reported a network'; fi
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
    case $source in host-command|sandbox) [[ -n $got_name && -n $got_image ]] || usage ;; host) [[ -z $late ]] || usage ;; *) usage ;; esac
    [[ -n $have_engine ]] || engine=

    local now
    now=$(date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null) || now=
    [[ -n $now ]] || now='unknown: date not available'
    echo '# codeo host record: facts about the machine that runs the containers. Never committed.'
    printf 'captured=%s\n' "$now"
    printf 'source=%s\n' "$source"
    [[ -z $late ]] || echo 'after_creation=yes'
    name=$(clean "$name"); image=$(clean "$image")
    if [[ $source != host || -n $got_name ]]; then printf 'container=%s\n' "${name:-unknown: not given}"; fi
    if [[ $source != host || -n $got_image ]]; then printf 'image=%s\n' "${image:-unknown: not given}"; fi
    fact_name
    fact_pool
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
    local cmd=$1
    shift
    case $cmd in
        -h | --help)
            [[ $# -eq 0 ]] || usage
            help_text
            exit 0
            ;;
        capture) ;;
        *) usage ;;
    esac
    if wants_help "$@"; then
        help_text
        exit 0
    fi
    # Drop the first --; an argument after it that begins with - is a usage error, since no value of
    # this script begins with one. The kept arguments are rotated to the end of "$@".
    local n=$# seen= a
    while ((n > 0)); do
        a=$1
        shift
        n=$((n - 1))
        if [[ -z $seen && $a == -- ]]; then
            seen=1
            continue
        fi
        [[ -z $seen || $a != -* ]] || usage
        set -- "$@" "$a"
    done
    capture "$@"
}

main "$@"
