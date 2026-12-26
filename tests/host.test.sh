#!/usr/bin/env bash
# Guards .devcontainer/codeo-host.sh, the host script that prints a record of the host's facts.
# Each case is a function named in the final cases=( ... ) array; add a case by writing a function
# and listing it. The script runs under env -i with PATH holding stub commands plus sys/ links to
# plain system tools, against a scratch directory; the stubs read their output from files, and a
# logging curl, wget, dig and nslookup prove no network lookup is made.
#
#   bash tests/host.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# shellcheck source=fixtures/system-mirror.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tests/fixtures/system-mirror.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$repo/.devcontainer/codeo-host.sh"
bash_abs=$(command -v bash)

failures=0
current=""
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mirror="$scratch/system"
system_mirror "$mirror"

# hs_setup <name> <os>: scratch dir hs_dir with bin/ stubs (each prints $d/<name>_out, or nothing when
# that file is absent; a stub prints nothing for an arg-specific file <name>_out_<lastarg> when present
# instead) and sys/ links. <os> is macos or linux; it only picks the default outputs.
hs_setup() {
    hs_dir="$scratch/$1"
    mkdir -p "$hs_dir/bin" "$hs_dir/sys"
    : >"$hs_dir/calls"
    local t p n
    for t in bash env cat grep sed tr head cut date sort mkdir rm; do
        # A fixed list of plain tools, never a host-only sbx, docker or code, so the mirror's copy is the same one.
        p=$(PATH="$mirror" command -v "$t" 2>/dev/null) || continue
        ln -sf "$p" "$hs_dir/sys/$t"
    done
    for n in uname sw_vers scutil sysctl ipconfig networksetup id hostname nproc docker; do
        hs_stub "$n"
    done
    for n in curl wget dig nslookup; do
        cat >"$hs_dir/bin/$n" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "${0##*/} $*" >>"$d/calls"
echo 203.0.113.9
STUB
        chmod +x "$hs_dir/bin/$n"
    done
    if [[ $2 == macos ]]; then
        hs_out uname_s Darwin; hs_out uname_r 24.1.0; hs_out uname_m arm64
        hs_out sw_vers_productName macOS; hs_out sw_vers_productVersion 15.1
        hs_out scutil "Kunal's Mac"; hs_out hostname mac.local; hs_out id dev
        hs_out sysctl_hw.ncpu 10; hs_out sysctl_hw.memsize 17179869184
        hs_out ipconfig_en0 192.168.1.20
        hs_out networksetup_ports $'Hardware Port: Ethernet\nDevice: en5\nEthernet Address: aa\n\nHardware Port: Wi-Fi\nDevice: en0\nEthernet Address: bb'
        hs_out networksetup_get_en0 "Current Wi-Fi Network: HomeNet"
        hs_out docker "Docker Desktop 4.5.0"
    else
        hs_out uname_s Linux; hs_out uname_r 6.1.0; hs_out uname_m x86_64
        hs_out hostname box; hs_out id dev; hs_out nproc 8
        hs_out hostname_I "10.0.0.5 172.17.0.1"
        hs_out docker "Docker Engine - Community 27.0.1"
        printf 'NAME="Ubuntu"\nPRETTY_NAME="Ubuntu 24.04 LTS"\n' >"$hs_dir/os-release"
        printf 'MemTotal:       16384000 kB\nMemFree: 1 kB\n' >"$hs_dir/meminfo"
    fi
}

# hs_out <key> <text>: set what a stub prints. Keys: <cmd> or <cmd>_<selector> (uname -s/-r/-m, sw_vers
# name, sysctl name, ipconfig interface, hostname -I).
hs_out() { printf '%s\n' "$2" >"$hs_dir/out_$1"; }
# hs_rc <cmd> <code>: make the stub exit with that status (default 0).
hs_rc() { printf '%s\n' "$2" >"$hs_dir/rc_$1"; }
hs_none() { rm -f "$hs_dir/bin/$1" "$hs_dir"/out_"$1"*; }

hs_stub() {
    cat >"$hs_dir/bin/$1" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
n=${0##*/}
f() { [[ -e "$d/out_$1" ]] && cat "$d/out_$1"; return 0; }
case $n in
    uname) case "$1" in -s) f uname_s ;; -r) f uname_r ;; -m) f uname_m ;; -sr) echo "$(f uname_s) $(f uname_r)" ;; esac ;;
    sw_vers) case "$1" in -productName) f sw_vers_productName ;; -productVersion) f sw_vers_productVersion ;; esac ;;
    sysctl) f "sysctl_$2" ;;
    ipconfig) f "ipconfig_$2" ;;
    hostname) case "$1" in -I) f hostname_I ;; *) f hostname ;; esac ;;
    ip) case "$1" in route) f ip_route ;; *) f ip_addr ;; esac ;;
    route) f route ;;
    scutil) f scutil ;;
    networksetup) case "$1" in -listallhardwareports) f networksetup_ports ;; -getairportnetwork) echo "$2" >>"$d/asked"; f "networksetup_get_$2" ;; esac ;;
    *) f "$n" ;;
esac
exit "$(cat "$d/rc_$n" 2>/dev/null || echo 0)"
STUB
    chmod +x "$hs_dir/bin/$1"
}

# hs_run <args…>: run the script with the private PATH; stdout in hs_out_text, status in hs_status.
hs_run() {
    hs_status=0
    hs_err="$hs_dir/err"
    hs_out_text=$(cd "$hs_dir" && env -i PATH="${HS_PATH-$hs_dir/bin:$hs_dir/sys}" HOME="$hs_dir/home" \
        CODEO_OS_RELEASE="$hs_dir/os-release" CODEO_MEMINFO="$hs_dir/meminfo" CODEO_SERVE_HOME="$hs_dir/no-serve" CODEO_SYS_NET="$hs_dir/no-net" ${HS_ENV:-} \
        "$bash_abs" "$script" "$@" 2>"$hs_err") || hs_status=$?
}
hs_capture() { hs_run capture --name c1 --image img:1 --source host-command "$@"; }

want() { # want <line>: the record holds exactly this line
    grep -qxF -- "$1" <<<"$hs_out_text" || fail "missing line: $1 (got: $(printf '%s' "$hs_out_text" | tr '\n' '|'))"
}

t_macos_record_has_every_key_in_order() {
    current=macos_record_has_every_key_in_order
    hs_setup macos macos
    hs_capture
    [[ $hs_status -eq 0 ]] || fail "exit $hs_status"
    local keys
    keys=$(printf '%s\n' "$hs_out_text" | sed -n 's/^\([a-z_]*\)=.*/\1/p' | tr '\n' ' ')
    [[ $keys == "captured source container image host_name pool_role pool_name host_user host_os host_arch host_cpus host_memory engine lan_ip wifi " ]] || fail "keys: $keys"
    [[ $(printf '%s\n' "$hs_out_text" | head -n 1) == '#'* ]] || fail "first line is not a comment"
    grep -Eq '^captured=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' <<<"$hs_out_text" || fail "captured format"
    want 'source=host-command'; want 'container=c1'; want 'image=img:1'
    want "host_name=Kunal's Mac"; want 'host_user=dev'; want 'host_os=macOS 15.1'
    want 'host_arch=arm64'; want 'host_cpus=10'; want 'host_memory=16 GiB'
    want 'engine=Docker Desktop 4.5.0'; want 'lan_ip=192.168.1.20 (on en0, the default route was not read)'; want 'wifi=HomeNet'
    ! grep -q '^after_creation=' <<<"$hs_out_text" || fail "after_creation present"
}

# pool_conf <name> <content>: a serve home hs_dir/<name> holding serve.conf with the printf-style content; sets HS_ENV to it.
pool_conf() {
    mkdir -p "$hs_dir/$1"
    printf "$2" >"$hs_dir/$1/serve.conf"
    HS_ENV="CODEO_SERVE_HOME=$hs_dir/$1"
}

t_pool_none_without_serve_conf() {
    current=pool_none_without_serve_conf
    hs_setup pn linux
    hs_capture
    want 'pool_role=none'; want 'pool_name=none'
}

t_pool_controller_from_name_local() {
    current=pool_controller_from_name_local
    hs_setup pc linux
    pool_conf sv 'name=local\n'
    hs_capture
    want 'pool_role=controller'; want 'pool_name=local'
}

t_pool_controller_from_the_default_home() {
    current=pool_controller_from_the_default_home
    hs_setup poolhome linux
    mkdir -p "$hs_dir/home/codeo"
    printf 'name=local\n' >"$hs_dir/home/codeo/serve.conf"
    HS_ENV="CODEO_SERVE_HOME=" hs_capture
    want "pool_role=controller"
    want "pool_name=local"
}

t_pool_controller_from_xdg_default_home() {
    current=pool_controller_from_xdg_default_home
    hs_setup poolxdg linux
    mkdir -p "$hs_dir/home/codeo/.git" "$hs_dir/home/.local/share/codeo"
    printf 'name=local\n' >"$hs_dir/home/.local/share/codeo/serve.conf"
    HS_ENV="CODEO_SERVE_HOME=" hs_capture
    want "pool_role=controller"
    want "pool_name=local"
    mkdir -p "$hs_dir/xdg/codeo"
    printf 'role=worker\nname=w9\n' >"$hs_dir/xdg/codeo/serve.conf"
    HS_ENV="CODEO_SERVE_HOME= XDG_DATA_HOME=$hs_dir/xdg" hs_capture
    want "pool_role=worker"
    want "pool_name=w9"
}

t_pool_worker_from_a_name() {
    current=pool_worker_from_a_name
    hs_setup pw linux
    pool_conf sv 'name=w1\n'
    hs_capture
    want 'pool_role=worker'; want 'pool_name=w1'
}

t_pool_role_key_wins_over_name() {
    current=pool_role_key_wins_over_name
    hs_setup pr linux
    pool_conf sv 'role=worker\nname=local\n'
    hs_capture
    want 'pool_role=worker'; want 'pool_name=local'
}

t_pool_unknown_role_value_is_ignored() {
    current=pool_unknown_role_value_is_ignored
    hs_setup pu linux
    pool_conf sv 'role=boss\nname=b1\n'
    hs_capture
    want 'pool_role=worker'; want 'pool_name=b1'
}

t_pool_installed_kind_is_controller() {
    current=pool_installed_kind_is_controller
    hs_setup pi linux
    pool_conf sv 'kind=installed\nname=box\n'
    hs_capture
    want 'pool_role=controller'; want 'pool_name=box'
}

t_pool_known_hosts_file_is_controller() {
    current=pool_known_hosts_file_is_controller
    hs_setup pk linux
    # Pre-name controller with serve.known_hosts and no name= reads as controller.
    pool_conf sv 'owner=dev\n'
    : >"$hs_dir/sv/serve.known_hosts"
    hs_capture
    want 'pool_role=controller'; want 'pool_name=unnamed'
    # Legacy worker (name=box, no role=/kind=) with lingering serve.known_hosts reads as worker (#413 F27).
    pool_conf sv 'name=box\n'
    hs_capture
    want 'pool_role=worker'; want 'pool_name=box'
}

t_pool_worker_without_a_name_is_unnamed() {
    current=pool_worker_without_a_name_is_unnamed
    hs_setup pa linux
    pool_conf sv 'role=worker\n'
    hs_capture
    want 'pool_role=worker'; want 'pool_name=unnamed'
}

t_pool_conf_with_crlf() {
    current=pool_conf_with_crlf
    hs_setup px linux
    pool_conf sv 'role=worker\r\nname=w2\r\n'
    hs_capture
    want 'pool_role=worker'; want 'pool_name=w2'
    ! grep -q $'\r' <<<"$hs_out_text" || fail "a CR reached the record"
}

t_linux_record_reads_os_release_and_meminfo() {
    current=linux_record_reads_os_release_and_meminfo
    hs_setup linux linux
    hs_capture
    want 'host_os=Ubuntu 24.04 LTS'; want 'host_memory=16 GiB'; want 'host_cpus=8'
    want 'host_name=box'; want 'lan_ip=10.0.0.5'; want 'host_arch=x86_64'
    hs_setup wsl linux
    hs_out uname_r 5.15.90.1-microsoft-standard-WSL2
    HS_ENV="WSL_DISTRO_NAME=Ubuntu" hs_capture
    want 'host_os=Ubuntu 24.04 LTS (WSL2, Ubuntu)'
}

t_wsl2_address_and_memory_carry_the_vm_caveat() {
    current=wsl2_address_and_memory_carry_the_vm_caveat
    hs_setup w2 linux
    hs_stub ip
    hs_out uname_r 5.15.90.1-microsoft-standard-WSL2
    hs_out ip_route "1.1.1.1 via 172.20.0.1 dev eth0 src 172.20.0.5 uid 0"
    HS_ENV="WSL_DISTRO_NAME=Ubuntu" hs_capture
    want 'lan_ip=172.20.0.5 (WSL2 VM, Ubuntu)'; want 'host_memory=16 GiB (WSL2 VM, Ubuntu)'
    hs_setup w2t linux
    hs_stub ip
    hs_out uname_r 5.15.90.1-microsoft-standard-WSL2
    hs_out ip_route "1.1.1.1 dev tun0 src 10.8.0.2 uid 0"
    HS_ENV="WSL_DISTRO_NAME=Ubuntu" hs_capture
    want 'lan_ip=10.8.0.2 (on tun0, a tunnel interface) (WSL2 VM, Ubuntu)'
}

t_wsl2_mirrored_networking_drops_the_vm_note_from_the_address() {
    current=wsl2_mirrored_networking_drops_the_vm_note_from_the_address
    hs_setup wm linux
    hs_stub ip
    hs_stub wslinfo
    hs_out uname_r 5.15.90.1-microsoft-standard-WSL2
    hs_out ip_route "1.1.1.1 via 172.20.0.1 dev eth0 src 172.20.0.5 uid 0"
    hs_out wslinfo mirrored
    HS_ENV="WSL_DISTRO_NAME=Ubuntu" hs_capture
    want 'lan_ip=172.20.0.5'; want 'host_memory=16 GiB (WSL2 VM, Ubuntu)'
    hs_out wslinfo nat
    HS_ENV="WSL_DISTRO_NAME=Ubuntu" hs_capture
    want 'lan_ip=172.20.0.5 (WSL2 VM, Ubuntu)'
    hs_out wslinfo mirrored
    hs_rc wslinfo 1
    HS_ENV="WSL_DISTRO_NAME=Ubuntu" hs_capture
    want 'lan_ip=172.20.0.5 (WSL2 VM, Ubuntu)'
    hs_none wslinfo
    HS_ENV="WSL_DISTRO_NAME=Ubuntu" hs_capture
    want 'lan_ip=172.20.0.5 (WSL2 VM, Ubuntu)'
}

t_wsl1_is_not_called_wsl2() {
    current=wsl1_is_not_called_wsl2
    hs_setup w1 linux
    hs_stub ip
    hs_out uname_r 4.4.0-19041-Microsoft
    hs_out ip_route "1.1.1.1 via 192.168.1.1 dev eth0 src 192.168.1.20 uid 0"
    HS_ENV="WSL_DISTRO_NAME=Ubuntu" hs_capture
    want 'host_os=Ubuntu 24.04 LTS (WSL1, Ubuntu)'; want 'lan_ip=192.168.1.20'; want 'host_memory=16 GiB'
}

t_microsoft_kernel_without_a_distro_name_is_not_wsl() {
    current=microsoft_kernel_without_a_distro_name_is_not_wsl
    hs_setup w0 linux
    hs_out uname_r 5.15.90.1-microsoft-standard-WSL2
    hs_capture
    want 'host_os=Ubuntu 24.04 LTS'
    ! grep -q '^host_os=.*(' <<<"$hs_out_text" || fail "host_os has a parenthesis without WSL_DISTRO_NAME"
}

t_late_capture_adds_after_creation_yes() {
    current=late_capture_adds_after_creation_yes
    hs_setup late linux
    hs_capture --late
    want 'after_creation=yes'
    local second
    second=$(printf '%s\n' "$hs_out_text" | sed -n 3,4p | tr '\n' ' ')
    [[ $second == source=*' after_creation=yes ' ]] || fail "order: $second"
}

t_engine_flag_replaces_docker() {
    current=engine_flag_replaces_docker
    hs_setup engine linux
    hs_capture --engine "sbx 0.9"
    want 'engine=sbx 0.9'
}

t_a_fact_the_host_cannot_supply_is_unknown_with_a_reason() {
    current=a_fact_the_host_cannot_supply_is_unknown_with_a_reason
    hs_setup unk macos
    hs_none networksetup
    rm -f "$hs_dir/out_ipconfig_en0"
    hs_capture
    want 'wifi=unknown: networksetup not available'
    want 'lan_ip=unknown: ipconfig printed nothing'
    hs_setup hid macos
    hs_out networksetup_get_en0 "Current Wi-Fi Network: <redacted>"
    hs_capture
    want "wifi=$withheld"
}

t_wifi_not_associated_reads_not_connected() {
    current=wifi_not_associated_reads_not_connected
    hs_setup assoc macos
    hs_out networksetup_get_en0 "You are not associated with an AirPort network."
    hs_capture
    want "wifi=$withheld"
}

withheld='unknown: macOS did not report a Wi-Fi network name (not connected, or the name is withheld without Location Services permission)'

t_wifi_device_is_found_not_assumed() {
    current=wifi_device_is_found_not_assumed
    hs_setup dev1 macos
    hs_out networksetup_ports $'Hardware Port: Ethernet\nDevice: en0\nEthernet Address: aa\n\nHardware Port: Wi-Fi\nDevice: en1\nEthernet Address: bb\n\nHardware Port: Thunderbolt Bridge\nDevice: bridge0'
    hs_out networksetup_get_en1 "Current Wi-Fi Network: HomeNet"
    hs_capture
    want 'wifi=HomeNet'
    [[ -e $hs_dir/asked ]] || fail "networksetup -getairportnetwork never asked"
    ! grep -qx en0 "$hs_dir/asked" || fail "en0 was asked"
    grep -qx en1 "$hs_dir/asked" || fail "en1 was not asked"
}

t_mac_without_wifi_port() {
    current=mac_without_wifi_port
    hs_setup noport macos
    hs_out networksetup_ports $'Hardware Port: Ethernet\nDevice: en0\nEthernet Address: aa'
    hs_capture
    want 'wifi=unknown: this Mac has no Wi-Fi interface'
    [[ ! -e $hs_dir/asked ]] || fail "asked for a name without a Wi-Fi device"
}

t_not_a_wifi_interface_is_never_a_name() {
    current=not_a_wifi_interface_is_never_a_name
    hs_setup notwifi macos
    hs_out networksetup_get_en0 "en0 is not a Wi-Fi interface."
    hs_capture
    want "wifi=$withheld"
}

t_not_associated_asserts_nothing() {
    current=not_associated_asserts_nothing
    hs_setup notassoc macos
    hs_out networksetup_get_en0 "You are not associated with an AirPort network."
    hs_capture
    want "wifi=$withheld"
}

t_redacted_name_is_unknown() {
    current=redacted_name_is_unknown
    hs_setup redact macos
    hs_out networksetup_get_en0 "Current Wi-Fi Network: <redacted>"
    hs_capture
    want "wifi=$withheld"
    hs_out networksetup_get_en0 "Current Wi-Fi Network: "
    hs_capture
    want "wifi=$withheld"
}

t_nmcli_colon_is_unescaped() {
    current=nmcli_colon_is_unescaped
    hs_setup nmcolon linux
    hs_stub nmcli
    hs_out nmcli $'no:Other\nyes:Cafe\\:5G'
    hs_capture
    want 'wifi=Cafe:5G'
}

t_both_tools_silent_names_both() {
    current=both_tools_silent_names_both
    hs_setup silent linux
    hs_stub nmcli
    hs_stub iwgetid
    hs_capture
    want 'wifi=unknown: neither iwgetid nor nmcli reported a network'
}

t_nmcli_lists_networks_but_none_active() {
    current=nmcli_lists_networks_but_none_active
    hs_setup nmnone linux
    hs_stub nmcli
    hs_out nmcli $'no:Neighbour\nno:Cafe'
    hs_capture
    want 'wifi=unknown: nmcli reported no active Wi-Fi network'
}

t_nmcli_with_iwgetid_silent_names_both() {
    current=nmcli_with_iwgetid_silent_names_both
    hs_setup nmiw linux
    hs_stub nmcli
    hs_out nmcli $'no:Neighbour\nno:Cafe'
    hs_stub iwgetid
    hs_capture
    want 'wifi=unknown: neither iwgetid nor nmcli reported a network'
}

t_wired_linux_host_records_wifi_none() {
    current=wired_linux_host_records_wifi_none
    hs_setup wired linux
    hs_stub nmcli; hs_stub iwgetid
    mkdir -p "$hs_dir/net/lo" "$hs_dir/net/eth0"
    HS_ENV="CODEO_SYS_NET=$hs_dir/net"
    hs_capture
    want 'wifi=none'
    [[ ! -s $hs_dir/calls ]] || fail "a probe ran: $(cat "$hs_dir/calls")"
    HS_ENV=
}

t_wired_wsl_host_does_not_record_wifi_none() {
    current=wired_wsl_host_does_not_record_wifi_none
    hs_setup wiredwsl linux
    hs_stub nmcli; hs_stub iwgetid
    mkdir -p "$hs_dir/net/lo" "$hs_dir/net/eth0"
    HS_ENV="WSL_DISTRO_NAME=Ubuntu CODEO_SYS_NET=$hs_dir/net"
    hs_capture
    ! grep -qxF 'wifi=none' <<<"$hs_out_text" || fail "a WSL host recorded wifi=none from its virtual eth0"
    grep -q '^wifi=unknown:' <<<"$hs_out_text" || fail "wifi line is not unknown: (got: $(grep '^wifi=' <<<"$hs_out_text"))"
    HS_ENV=
}

t_wireless_interface_keeps_the_probes() {
    current=wireless_interface_keeps_the_probes
    hs_setup wless linux
    hs_stub nmcli; hs_stub iwgetid
    mkdir -p "$hs_dir/net/eth0" "$hs_dir/net/wlan0/wireless"
    HS_ENV="CODEO_SYS_NET=$hs_dir/net"
    hs_capture
    want 'wifi=unknown: neither iwgetid nor nmcli reported a network'
    mkdir -p "$hs_dir/net2/eth0" "$hs_dir/net2/wlp2/phy80211"
    HS_ENV="CODEO_SYS_NET=$hs_dir/net2"
    hs_capture
    want 'wifi=unknown: neither iwgetid nor nmcli reported a network'
    HS_ENV=
}

t_loopback_only_is_no_evidence() {
    current=loopback_only_is_no_evidence
    hs_setup lo linux
    hs_stub nmcli; hs_stub iwgetid
    mkdir -p "$hs_dir/net/lo"
    HS_ENV="CODEO_SYS_NET=$hs_dir/net"
    hs_capture
    want 'wifi=unknown: neither iwgetid nor nmcli reported a network'
    HS_ENV=
}

t_missing_sys_net_is_no_evidence() {
    current=missing_sys_net_is_no_evidence
    hs_setup nonet linux
    hs_stub nmcli; hs_stub iwgetid
    hs_capture
    want 'wifi=unknown: neither iwgetid nor nmcli reported a network'
}

t_engine_without_platform_name() {
    current=engine_without_platform_name
    hs_setup engnone linux
    hs_out docker " 27.0.1"
    hs_capture
    want 'engine=Docker Engine 27.0.1'
}

t_engine_with_platform_name_is_kept() {
    current=engine_with_platform_name_is_kept
    hs_setup engkept macos
    hs_capture
    want 'engine=Docker Desktop 4.5.0'
    hs_setup engkept2 linux
    hs_capture
    want 'engine=Docker Engine - Community 27.0.1'
}

t_wifi_names_both_missing_tools() {
    current=wifi_names_both_missing_tools
    hs_setup nowifi linux
    hs_capture
    want 'wifi=unknown: neither iwgetid nor nmcli is available'
}

t_wifi_one_tool_missing_names_the_other() {
    current=wifi_one_tool_missing_names_the_other
    hs_setup onlynm linux
    hs_stub nmcli
    hs_capture
    want 'wifi=unknown: nmcli printed nothing'
    hs_setup onlyiw linux
    hs_stub iwgetid
    hs_capture
    want 'wifi=unknown: iwgetid printed nothing'
}

t_empty_path_gives_unknown_everywhere_and_exits_0() {
    current=empty_path_gives_unknown_everywhere_and_exits_0
    hs_setup empty linux
    rm -f "$hs_dir/os-release" "$hs_dir/meminfo"
    HS_PATH= hs_capture
    [[ $hs_status -eq 0 ]] || fail "exit $hs_status"
    [[ ! -s $hs_err ]] || fail "stderr not empty: $(cat "$hs_err")"
    local keys line
    keys=$(printf '%s\n' "$hs_out_text" | sed -n 's/^\([a-z_]*\)=.*/\1/p' | tr '\n' ' ')
    [[ $keys == "captured source container image host_name pool_role pool_name host_user host_os host_arch host_cpus host_memory engine lan_ip wifi " ]] || fail "keys: $keys"
    while IFS= read -r line; do
        case $line in '#'*) continue ;; *=) fail "empty value: $line" ;; esac
    done <<<"$hs_out_text"
    want 'container=c1'; want 'image=img:1'
    want 'wifi=unknown: neither iwgetid nor nmcli is available'
    want 'host_name=unknown: hostname not available'
    want 'host_arch=unknown: uname not available'
    HS_PATH= hs_run capture --name '' --image '' --source sandbox
    want 'container=unknown: not given'; want 'image=unknown: not given'
}

t_macos_os_falls_back_to_uname_sr() {
    current=macos_os_falls_back_to_uname_sr
    hs_setup osfb macos
    hs_none sw_vers
    hs_capture
    want 'host_os=Darwin 24.1.0'
}

t_non_numeric_memory_has_a_reason() {
    current=non_numeric_memory_has_a_reason
    hs_setup memx macos
    hs_out sysctl_hw.memsize lots
    hs_capture
    want 'host_memory=unknown: memory size was not a number'
}

t_values_with_spaces_equals_and_substitutions_are_kept_verbatim() {
    current=values_with_spaces_equals_and_substitutions_are_kept_verbatim
    hs_setup verb linux
    hs_out hostname 'Kunal'\''s Mac = $(touch pwned)'
    hs_capture
    want 'host_name=Kunal'\''s Mac = $(touch pwned)'
    [[ ! -e "$hs_dir/pwned" ]] || fail "substitution ran"
    hs_run capture --name 'a b=c' --image 'i$(touch pwned)' --source sandbox
    want 'container=a b=c'; want 'image=i$(touch pwned)'; want 'source=sandbox'
    [[ ! -e "$hs_dir/pwned" ]] || fail "substitution ran on argument"
    hs_out hostname $'two\nlines'
    hs_capture
    want 'host_name=two lines'
}

t_no_network_lookup_is_ever_run() {
    current=no_network_lookup_is_ever_run
    local os
    for os in macos linux; do
        hs_setup "net_$os" "$os"
        hs_capture
        [[ ! -s "$hs_dir/calls" ]] || fail "$os: network stub called: $(cat "$hs_dir/calls")"
        ! grep -q '203.0.113.9' <<<"$hs_out_text" || fail "$os: stub public address in record"
    done
    ! grep -Eq '(^|[^a-z])(curl|wget|dig|nslookup)([^a-z]|$)' <(grep -v '^#' "$script") || fail "script names a network command"
}

t_bad_arguments_exit_2() {
    current=bad_arguments_exit_2
    hs_setup bad linux
    local a
    for a in "" "bogus" "capture" "capture --name c" "capture --name c --image i" \
        "capture --name c --image i --source other" "capture --name c --image i --source sandbox --nope" \
        "capture --name"; do
        # shellcheck disable=SC2086
        hs_run $a
        [[ $hs_status -eq 2 ]] || fail "'$a': exit $hs_status"
        [[ -z $hs_out_text ]] || fail "'$a': stdout not empty"
        grep -q '^usage:' "$hs_err" || fail "'$a': no usage line"
    done
}

t_file_is_executable_and_matches_template() {
    current=file_is_executable_and_matches_template
    [[ -x $script ]] || fail "not executable"
    [[ $(head -n 1 "$script") == '#!/usr/bin/env bash' ]] || fail "shebang"
    sed 's|@CODENAME@|codeo|g' "$repo/templates/containers/.devcontainer/codeo-host.sh" >"$scratch/rendered-host.sh"
    cmp -s "$script" "$scratch/rendered-host.sh" || fail "template differs"
}

t_private_address_is_recorded() {
    current=private_address_is_recorded
    local a
    for a in 10.1.2.3 192.168.1.20 100.64.0.1 100.127.255.255 169.254.1.1 fd12:3456::1 fe80::1; do
        hs_setup priv linux
        hs_out hostname_I "$a"
        hs_capture
        want "lan_ip=$a"
    done
    for a in 172.16.0.1 172.31.255.254; do
        hs_setup priv172 linux
        hs_out hostname_I "$a"
        hs_capture
        want "lan_ip=$a (from hostname -I, interface not known)"
    done
}

t_public_address_is_not_recorded() {
    current=public_address_is_not_recorded
    local a
    for a in 203.0.113.9 8.8.8.8 172.15.0.1 172.32.0.1 100.63.255.255 100.128.0.1 2001:db8::1; do
        hs_setup pub linux
        hs_out hostname_I "$a"
        hs_capture
        want "lan_ip=unknown: the host's address is public, so it is not recorded"
        ! grep -qF -- "$a" <<<"$hs_out_text" || fail "$a appears in the record"
    done
    hs_setup pubip linux
    hs_none hostname
    hs_stub ip
    hs_out ip_route "1.1.1.1 via 10.0.0.1 dev eth0 src 8.8.4.4 uid 0"
    hs_capture
    want "lan_ip=unknown: the host's address is public, so it is not recorded"
    ! grep -qF 8.8.4.4 <<<"$hs_out_text" || fail "route src appears in the record"
}

t_private_wins_over_a_public_first_address() {
    current=private_wins_over_a_public_first_address
    hs_setup pwin linux
    hs_out hostname_I "203.0.113.9 192.168.1.20"
    hs_capture
    want 'lan_ip=192.168.1.20'
    ! grep -qF 203.0.113.9 <<<"$hs_out_text" || fail "public address in record"
}

t_macos_private_en1_wins_over_public_en0() {
    current=macos_private_en1_wins_over_public_en0
    hs_setup mpub macos
    hs_out ipconfig_en0 203.0.113.9
    hs_out ipconfig_en1 10.2.3.4
    hs_capture
    want 'lan_ip=10.2.3.4 (on en1, the default route was not read)'
    hs_setup mpub2 macos
    hs_out ipconfig_en0 203.0.113.9
    hs_capture
    want "lan_ip=unknown: the host's address is public, so it is not recorded"
}

t_route_source_is_decisive_when_public() {
    current=route_source_is_decisive_when_public
    hs_setup rsp linux
    hs_stub ip
    hs_out hostname_I "203.0.113.5 172.17.0.1"
    hs_out ip_route "1.1.1.1 via 203.0.113.1 dev eth0 src 203.0.113.5 uid 0"
    hs_capture
    want "lan_ip=unknown: the host's address is public, so it is not recorded"
    ! grep -qF 172.17.0.1 <<<"$hs_out_text" || fail "bridge address in the record"
    ! grep -qF 203.0.113.5 <<<"$hs_out_text" || fail "public address in the record"
}

t_route_source_private_is_recorded() {
    current=route_source_private_is_recorded
    hs_setup rspr linux
    hs_stub ip
    hs_out hostname_I "172.17.0.1 192.168.1.20"
    hs_out ip_route "1.1.1.1 via 192.168.1.1 dev eth0 src 192.168.1.20 uid 0"
    hs_capture
    want 'lan_ip=192.168.1.20'
}

t_no_route_skips_bridge_interfaces() {
    current=no_route_skips_bridge_interfaces
    hs_setup nrb linux
    hs_stub ip
    hs_out hostname_I "172.17.0.1"
    hs_out ip_addr $'2: docker0    inet 172.17.0.1/16 brd 172.17.255.255 scope global docker0\n3: br-ab12    inet 172.18.0.1/16 brd 172.18.255.255 scope global br-ab12\n4: eth0    inet 10.0.0.5/24 brd 10.0.0.255 scope global eth0'
    hs_capture
    want 'lan_ip=10.0.0.5'
}

t_only_a_bridge_gives_unknown() {
    current=only_a_bridge_gives_unknown
    hs_setup oab linux
    hs_stub ip
    hs_out ip_addr '2: docker0    inet 172.17.0.1/16 brd 172.17.255.255 scope global docker0'
    hs_capture
    want "lan_ip=unknown: ip printed nothing usable"
    ! grep -qF 172.17.0.1 <<<"$hs_out_text" || fail "bridge address in the record"
}

t_no_ip_tool_skips_172_17() {
    current=no_ip_tool_skips_172_17
    hs_setup nip linux
    hs_out hostname_I "172.17.0.1 192.168.1.20"
    hs_capture
    want 'lan_ip=192.168.1.20'
    hs_setup nip2 linux
    hs_out hostname_I "172.17.0.1"
    hs_capture
    want "lan_ip=unknown: hostname printed nothing usable"
    ! grep -qF 172.17.0.1 <<<"$hs_out_text" || fail "bridge address in the record"
}

t_macos_default_route_interface_is_used() {
    current=macos_default_route_interface_is_used
    hs_setup mdr macos
    hs_stub route
    hs_out route $'   route to: default\ndestination: default\n    gateway: 10.0.0.1\n  interface: en7\n      flags: <UP,GATEWAY,DONE>'
    hs_out ipconfig_en7 10.0.0.9
    hs_out ipconfig_en0 192.168.1.20
    hs_capture
    want 'lan_ip=10.0.0.9'
}

t_macos_without_default_route_tries_en0_en1() {
    current=macos_without_default_route_tries_en0_en1
    hs_setup mnr macos
    hs_stub route
    hs_out route 'route: writing to routing socket: not in table'
    hs_out ipconfig_en0 203.0.113.9
    hs_out ipconfig_en1 10.2.3.4
    hs_out ipconfig_en7 10.9.9.9
    hs_capture
    want 'lan_ip=10.2.3.4 (on en1, the default route was not read)'
    hs_setup mnr2 macos
    hs_stub route
    hs_capture
    want 'lan_ip=192.168.1.20 (on en0, the default route was not read)'
}

t_hostname_i_bridge_range_pick_has_a_caveat() {
    current=hostname_i_bridge_range_pick_has_a_caveat
    hs_setup hib linux
    hs_out hostname_I "172.18.0.1"
    hs_capture
    want 'lan_ip=172.18.0.1 (from hostname -I, interface not known)'
    hs_setup hib2 linux
    hs_out hostname_I "192.168.1.20"
    hs_capture
    want 'lan_ip=192.168.1.20'
}

t_tunnel_interfaces_are_skipped_in_the_address_list() {
    current=tunnel_interfaces_are_skipped_in_the_address_list
    hs_setup tis linux
    hs_stub ip
    hs_out ip_addr $'2: tailscale0    inet 100.101.102.103/32 scope global tailscale0\n3: eth0    inet 10.0.0.5/24 brd 10.0.0.255 scope global eth0'
    hs_capture
    want 'lan_ip=10.0.0.5'
    hs_setup tis2 linux
    hs_stub ip
    hs_out ip_addr '2: wg0    inet 10.8.0.2/24 scope global wg0'
    hs_capture
    want 'lan_ip=unknown: ip printed nothing usable'
}

t_tunnel_default_route_has_a_caveat() {
    current=tunnel_default_route_has_a_caveat
    hs_setup tdr linux
    hs_stub ip
    hs_out ip_route "1.1.1.1 dev tun0 src 10.8.0.2 uid 0"
    hs_capture
    want 'lan_ip=10.8.0.2 (on tun0, a tunnel interface)'
    hs_setup tdr2 linux
    hs_stub ip
    hs_out ip_route "1.1.1.1 via 192.168.1.1 dev eth0 src 192.168.1.20 uid 0"
    hs_capture
    want 'lan_ip=192.168.1.20'
}

t_leading_zero_octet_is_not_private() {
    current=leading_zero_octet_is_not_private
    local a
    for a in 010.1.1.1 172.016.0.1 192.168.01.1 10.1.1.256; do
        hs_setup lz linux
        hs_out hostname_I "$a"
        hs_capture
        want "lan_ip=unknown: hostname printed nothing usable"
        ! grep -qF -- "$a" <<<"$hs_out_text" || fail "$a appears in the record"
    done
}

t_malformed_route_src_is_not_called_public() {
    current=malformed_route_src_is_not_called_public
    hs_setup mrs linux
    hs_stub ip
    hs_out ip_route "1.1.1.1 via 10.0.0.1 dev eth0 src garbage uid 0"
    hs_out ip_addr '2: eth0    inet 10.0.0.5/24 brd 10.0.0.255 scope global eth0'
    hs_capture
    want 'lan_ip=10.0.0.5'
}

t_malformed_candidates_only_give_an_honest_unknown() {
    current=malformed_candidates_only_give_an_honest_unknown
    hs_setup mco linux
    hs_stub ip
    hs_out ip_route "1.1.1.1 via 10.0.0.1 dev eth0 src garbage uid 0"
    hs_capture
    want "lan_ip=unknown: ip printed nothing usable"
    ! grep -q '^lan_ip=.*public' <<<"$hs_out_text" || fail "malformed value called public"
    hs_setup mco2 linux
    hs_stub ip
    hs_out ip_addr '2: eth0    inet garbage/24 scope global eth0'
    hs_capture
    want "lan_ip=unknown: ip printed nothing usable"
}

t_leading_zero_octet_is_not_called_public() {
    current=leading_zero_octet_is_not_called_public
    hs_setup lzp linux
    hs_out hostname_I "010.1.1.1"
    hs_capture
    want "lan_ip=unknown: hostname printed nothing usable"
    hs_setup lzp2 linux
    hs_stub ip
    hs_out ip_route "1.1.1.1 dev eth0 src 010.1.1.1"
    hs_capture
    want "lan_ip=unknown: ip printed nothing usable"
}

t_ip_addr_handles_interface_suffix_and_secondary_address() {
    current=ip_addr_handles_interface_suffix_and_secondary_address
    hs_setup ias linux
    hs_stub ip
    hs_out ip_addr $'2: eth0@if5    inet 203.0.113.7/24 brd 203.0.113.255 scope global eth0\n2: eth0@if5    inet 192.168.1.20/24 brd 192.168.1.255 scope global secondary eth0\n3: veth12@if4    inet 10.9.9.9/24 scope global veth12'
    hs_capture
    want 'lan_ip=192.168.1.20'
}

t_ipv6_route_src_ula_is_private() {
    current=ipv6_route_src_ula_is_private
    hs_setup ula linux
    hs_stub ip
    hs_out ip_route "1.1.1.1 via fe80::1 dev eth0 src fd00::1 uid 0"
    hs_capture
    want 'lan_ip=fd00::1'
}

t_ip_present_no_route_no_addresses() {
    current=ip_present_no_route_no_addresses
    hs_setup ipn linux
    hs_stub ip
    hs_capture
    want "lan_ip=unknown: ip printed nothing usable"
}

t_wifi_port_without_device_line() {
    current=wifi_port_without_device_line
    hs_setup nodev macos
    hs_out networksetup_ports $'Hardware Port: Ethernet\nDevice: en5\nEthernet Address: aa\n\nHardware Port: Wi-Fi\nEthernet Address: bb'
    hs_capture
    want 'wifi=unknown: networksetup gave no usable Wi-Fi device name'
    [[ ! -e $hs_dir/asked ]] || fail "asked for a name without a Wi-Fi device"
}

t_wifi_malformed_device_name_is_not_called_absent() {
    current=wifi_malformed_device_name_is_not_called_absent
    hs_setup baddev macos
    hs_out networksetup_ports $'Hardware Port: Wi-Fi\nDevice: en 1;x\nEthernet Address: bb'
    hs_capture
    want 'wifi=unknown: networksetup gave no usable Wi-Fi device name'
    [[ ! -e $hs_dir/asked ]] || fail "asked for a name with a malformed device"
}

t_loopback_is_not_called_public() {
    current=loopback_is_not_called_public
    local a
    for a in 127.0.0.1 127.9.9.9; do
        hs_setup lo linux
        hs_stub ip
        hs_out ip_route "1.1.1.1 dev lo src $a"
        hs_capture
        want "lan_ip=unknown: ip printed nothing usable"
    done
}

t_unspecified_and_multicast_are_not_called_public() {
    current=unspecified_and_multicast_are_not_called_public
    local a
    for a in 0.0.0.0 255.255.255.255 224.0.0.1 239.255.255.250 ff02::1; do
        hs_setup um linux
        hs_out hostname_I "$a"
        hs_capture
        want "lan_ip=unknown: hostname printed nothing usable"
    done
}

t_ipv6_loopback_and_garbage_are_not_called_public() {
    current=ipv6_loopback_and_garbage_are_not_called_public
    local a
    for a in ::1 : :: ::: 1:2:3:4:5:6:7:8:9 1::2::3 fd00; do
        hs_setup v6 linux
        hs_out hostname_I "$a"
        hs_capture
        want "lan_ip=unknown: hostname printed nothing usable"
    done
}

t_global_ipv6_is_still_public() {
    current=global_ipv6_is_still_public
    local a
    for a in 2606:4700::1 2001:db8::1 8.8.8.8; do
        hs_setup g6 linux
        hs_out hostname_I "$a"
        hs_capture
        want "lan_ip=unknown: the host's address is public, so it is not recorded"
    done
}

t_failing_command_with_output_is_not_a_fact() {
    current=failing_command_with_output_is_not_a_fact
    hs_setup failout macos
    hs_out scutil "ComputerName: not set"
    hs_rc scutil 1
    hs_capture
    want 'host_name=mac.local'
    hs_setup failout2 macos
    hs_out docker "Error response from daemon"
    hs_rc docker 1
    hs_capture
    want 'engine=unknown: docker failed'
}

t_failing_command_with_no_output_keeps_printed_nothing() {
    current=failing_command_with_no_output_keeps_printed_nothing
    hs_setup failnone macos
    hs_none nproc
    rm -f "$hs_dir/out_sysctl_hw.ncpu"
    hs_rc sysctl 1
    hs_capture
    want 'host_cpus=unknown: sysctl printed nothing'
}

t_macos_memory_rounds_like_linux() {
    current=macos_memory_rounds_like_linux
    hs_setup memround macos
    hs_out sysctl_hw.memsize 4026531840
    hs_capture
    want 'host_memory=4 GiB'
}

t_host_source_needs_no_name_or_image() {
    current=host_source_needs_no_name_or_image
    hs_setup hostsrc linux
    hs_run capture --source host
    [[ $hs_status -eq 0 ]] || fail "exit $hs_status"
    want 'source=host'
    grep -q '^host_name=' <<<"$hs_out_text" || fail "no host_name line"
    ! grep -q '^container=' <<<"$hs_out_text" || fail "container= line present"
    ! grep -q '^image=' <<<"$hs_out_text" || fail "image= line present"
}

t_host_source_keeps_a_given_name() {
    current=host_source_keeps_a_given_name
    hs_setup hostname linux
    hs_run capture --name n --image i --source host
    [[ $hs_status -eq 0 ]] || fail "exit $hs_status"
    want 'source=host'
    want 'container=n'
    want 'image=i'
}

t_host_source_refuses_late() {
    current=host_source_refuses_late
    hs_setup hostlate linux
    hs_run capture --source host --late
    [[ $hs_status -eq 2 ]] || fail "exit $hs_status"
    [[ -z $hs_out_text ]] || fail "record printed: $hs_out_text"
}

t_other_sources_still_need_name_and_image() {
    current=other_sources_still_need_name_and_image
    hs_setup needni linux
    hs_run capture --source sandbox
    [[ $hs_status -eq 2 ]] || fail "sandbox alone: exit $hs_status"
    hs_run capture --source host-command --name n
    [[ $hs_status -eq 2 ]] || fail "host-command without image: exit $hs_status"
}

cases=(
    t_wired_linux_host_records_wifi_none
    t_wired_wsl_host_does_not_record_wifi_none
    t_wireless_interface_keeps_the_probes
    t_loopback_only_is_no_evidence
    t_missing_sys_net_is_no_evidence
    t_private_address_is_recorded
    t_public_address_is_not_recorded
    t_private_wins_over_a_public_first_address
    t_macos_private_en1_wins_over_public_en0
    t_route_source_is_decisive_when_public
    t_route_source_private_is_recorded
    t_no_route_skips_bridge_interfaces
    t_only_a_bridge_gives_unknown
    t_no_ip_tool_skips_172_17
    t_macos_default_route_interface_is_used
    t_macos_without_default_route_tries_en0_en1
    t_hostname_i_bridge_range_pick_has_a_caveat
    t_tunnel_interfaces_are_skipped_in_the_address_list
    t_tunnel_default_route_has_a_caveat
    t_leading_zero_octet_is_not_private
    t_malformed_route_src_is_not_called_public
    t_malformed_candidates_only_give_an_honest_unknown
    t_leading_zero_octet_is_not_called_public
    t_ip_addr_handles_interface_suffix_and_secondary_address
    t_ipv6_route_src_ula_is_private
    t_ip_present_no_route_no_addresses
    t_wifi_port_without_device_line
    t_wifi_malformed_device_name_is_not_called_absent
    t_loopback_is_not_called_public
    t_unspecified_and_multicast_are_not_called_public
    t_ipv6_loopback_and_garbage_are_not_called_public
    t_global_ipv6_is_still_public
    t_macos_record_has_every_key_in_order
    t_linux_record_reads_os_release_and_meminfo
    t_pool_none_without_serve_conf
    t_pool_controller_from_name_local
    t_pool_controller_from_the_default_home
    t_pool_controller_from_xdg_default_home
    t_pool_worker_from_a_name
    t_pool_role_key_wins_over_name
    t_pool_unknown_role_value_is_ignored
    t_pool_installed_kind_is_controller
    t_pool_known_hosts_file_is_controller
    t_pool_worker_without_a_name_is_unnamed
    t_pool_conf_with_crlf
    t_wsl2_address_and_memory_carry_the_vm_caveat
    t_wsl2_mirrored_networking_drops_the_vm_note_from_the_address
    t_wsl1_is_not_called_wsl2
    t_microsoft_kernel_without_a_distro_name_is_not_wsl
    t_late_capture_adds_after_creation_yes
    t_engine_flag_replaces_docker
    t_a_fact_the_host_cannot_supply_is_unknown_with_a_reason
    t_wifi_not_associated_reads_not_connected
    t_wifi_device_is_found_not_assumed
    t_mac_without_wifi_port
    t_not_a_wifi_interface_is_never_a_name
    t_not_associated_asserts_nothing
    t_redacted_name_is_unknown
    t_nmcli_colon_is_unescaped
    t_nmcli_lists_networks_but_none_active
    t_nmcli_with_iwgetid_silent_names_both
    t_both_tools_silent_names_both
    t_engine_without_platform_name
    t_engine_with_platform_name_is_kept
    t_wifi_names_both_missing_tools
    t_wifi_one_tool_missing_names_the_other
    t_macos_os_falls_back_to_uname_sr
    t_non_numeric_memory_has_a_reason
    t_empty_path_gives_unknown_everywhere_and_exits_0
    t_values_with_spaces_equals_and_substitutions_are_kept_verbatim
    t_no_network_lookup_is_ever_run
    t_bad_arguments_exit_2
    t_failing_command_with_output_is_not_a_fact
    t_failing_command_with_no_output_keeps_printed_nothing
    t_macos_memory_rounds_like_linux
    t_host_source_needs_no_name_or_image
    t_host_source_keeps_a_given_name
    t_host_source_refuses_late
    t_other_sources_still_need_name_and_image
    t_file_is_executable_and_matches_template
)

for c in "${cases[@]}"; do
    "$c"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
