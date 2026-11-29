#!/usr/bin/env bash
# Exercises scripts/meta.sh: the host record shown line by line, unknown facts, a late capture, a missing key,
# the two no-record messages, an empty HOME with no repository, verbatim values and no public IP.
# Touches no real HOME, network or container engine.
#
#   meta.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script=$repo/scripts/meta.sh

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch/home" "$scratch/work"
export HOME="$scratch/home"
unset CODEO_HOST_RECORD

failures=0
current=
fail() { echo "FAIL $current: $*"; failures=$((failures + 1)); }

record="$scratch/record"
write_record() {
    cat > "$record" <<'REC'
# codeo host record: the host that created this container
captured=2026-11-28T10:15:30Z
source=host-command
container=codeo-223
image=codeo-img:1
host_name=Kunal's Mac
host_user=dev
host_os=macOS 15.1
host_arch=arm64
host_cpus=10
host_memory=16 GiB
engine=Docker Desktop 4.5.0
lan_ip=192.168.1.20
wifi=HomeNet
REC
}

run() { out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/no-dockerenv" CODEO_CONTAINERENV="$scratch/no-containerenv" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$@"); }
has() { grep -qxF -- "$1" <<<"$out" || fail "missing line: $1"; }
not_has() { ! grep -qF -- "$1" <<<"$out" || fail "unexpected text: $1"; }

prints_every_fact_and_the_capture_time() {
    write_record; run "$record"
    has 'Captured: 2026-11-28T10:15:30Z'
    has 'Created by: the codeo host command'
    has 'Container: codeo-223'
    has 'Image: codeo-img:1'
    has "Host name: Kunal's Mac"
    has 'Host user: dev'
    has 'Host OS: macOS 15.1'
    has 'Architecture: arm64'
    has 'CPUs: 10'
    has 'Memory: 16 GiB'
    has 'Engine: Docker Desktop 4.5.0'
    has 'LAN IP: 192.168.1.20'
    has 'Wi-Fi: HomeNet'
    if grep -q 'after creation' <<<"$out"; then fail "late line on a timely record"; fi
}

source_labels() {
    write_record
    sed -i 's/^source=.*/source=sandbox/' "$record"; run "$record"; has 'Created by: an sbx sandbox'
    sed -i 's/^source=.*/source=dev-container/' "$record"; run "$record"; has 'Created by: a VS Code dev container'
}

unknown_fact_prints_its_reason() {
    write_record
    sed -i 's/^wifi=.*/wifi=unknown: no Wi-Fi tool on this host/' "$record"; run "$record"
    has 'Wi-Fi: unknown: no Wi-Fi tool on this host'
}

snapshot_note_names_lan_ip_and_wifi_as_stale() {
    write_record; run "$record"
    has 'This is a snapshot taken when the container was created, not a live reading. Most likely stale: LAN IP, Wi-Fi, and the host OS version and engine after an update; the machine name and user rarely change.'
}

late_record_says_captured_after_creation() {
    write_record
    sed -i 's/^source=.*/&\nafter_creation=yes/' "$record"; run "$record"
    grep -q '^Captured after creation: yes — ' <<<"$out" || fail "no late line: $out"
}

late_record_says_recorded_by() {
    write_record
    sed -i 's/^source=.*/&\nafter_creation=yes/' "$record"; run "$record"
    has 'Recorded by: the codeo host command'
    if grep -q '^Created by:' <<<"$out"; then fail "Created by on a late record: $out"; fi
    grep -q '^Captured after creation: yes — ' <<<"$out" || fail "late line gone: $out"
}

timely_record_still_says_created_by() {
    write_record; run "$record"
    has 'Created by: the codeo host command'
    if grep -q '^Recorded by:' <<<"$out"; then fail "Recorded by on a timely record: $out"; fi
    has 'Host that created this container'
    not_has 'Host record, written after'
    grep -q '^This is a snapshot taken when the container was created, not a live reading\.' <<<"$out" || fail "old footer gone: $out"
}

late_record_heading_and_footer_say_after_creation() {
    write_record
    sed -i 's/^source=.*/&\nafter_creation=yes/' "$record"; run "$record"
    has 'Host record, written after this container was created'
    not_has 'Host that created this container'
    local last; last=$(tail -n 1 <<<"$out")
    [[ $last == 'This is a snapshot taken when the record was written, after the container was created, not a live reading.'* ]] || fail "late footer wrong: $last"
    [[ $last == *'Most likely stale: LAN IP, Wi-Fi'* ]] || fail "late footer lost stale list: $last"
}

crlf_record_prints_clean_values() {
    write_record
    sed -i 's/$/\r/' "$record"; run "$record"
    has 'Memory: 16 GiB'
    [[ $(grep -c $'\r' <<<"$out" || true) == 0 ]] || fail "carriage return in output"
}

unreadable_record_says_so() {
    if [[ $(id -u) == 0 ]]; then echo "note: running as root, skipping unreadable_record_says_so"; return 0; fi
    write_record; chmod 000 "$record"; run "$record"; chmod 600 "$record"
    has "No host record: $record exists but cannot be read."
}

no_record_text_never_claims_a_sandbox_is_not_a_container() {
    run "$scratch/absent"
    local l; l=$(grep '^No host record:' <<<"$out")
    [[ $l == *sandbox* ]] || fail "no sandbox in: $l"
    [[ $l == *'codeo issue <N> --sandbox'* ]] || fail "no --sandbox hint in: $l"
}

missing_key_prints_not_recorded() {
    write_record
    sed -i '/^lan_ip=/d' "$record"; run "$record"
    has 'LAN IP: unknown: not recorded'
    has 'Wi-Fi: HomeNet'
}

no_record_in_a_container_says_created_before() {
    : > "$scratch/dockerenv"
    out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/dockerenv" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$scratch/absent")
    has 'No host record: this container has none. If a codeo command started it, run codeo shell <N> (an issue container) or codeo home (the home container) on the host to write one (run codeo update first if the host scripts are older than this feature); if VS Code started it, run bash .devcontainer/scripts/devcontainer-start.sh from the clone'\''s root in it.'
    not_has 'codeo issue'
    not_has 'created before'
    out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/dockerenv" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$scratch/absent")
    has 'No host record: this container has none. If a codeo command started it, run codeo shell <N> (an issue container) or codeo home (the home container) on the host to write one (run codeo update first if the host scripts are older than this feature); if VS Code started it, run bash .devcontainer/scripts/devcontainer-start.sh from the clone'\''s root in it.'
    not_has 'codeo issue'
    not_has 'created before'
}

no_record_advice_says_where_devcontainer_start_runs() {
    : > "$scratch/dockerenv"
    out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/dockerenv" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$scratch/absent")
    [[ $out == *"from the clone's root"* ]] || fail "advice does not say where devcontainer-start.sh runs: $out"
}

no_record_in_a_sandbox_names_issue_sandbox() {
    : > "$scratch/sandbox-mark"
    out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/sandbox-mark" bash "$script" "$scratch/absent")
    has 'No host record: this sandbox was created without a record. Run codeo issue <N> --sandbox on the host to write one.'
    not_has 'not a container'
}

no_record_in_a_container_still_names_shell_home_rebuild() {
    : > "$scratch/dockerenv"
    out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/dockerenv" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$scratch/absent")
    has 'No host record: this container has none. If a codeo command started it, run codeo shell <N> (an issue container) or codeo home (the home container) on the host to write one (run codeo update first if the host scripts are older than this feature); if VS Code started it, run bash .devcontainer/scripts/devcontainer-start.sh from the clone'\''s root in it.'
    not_has 'sandbox'
    not_has 'created before'
}

no_record_on_the_host_says_not_a_container() {
    run "$scratch/absent"
    has 'No host record: no record, sandbox marker, /.dockerenv or /run/.containerenv was found here, so this does not look like a codeo container or sandbox. /codeo:meta reports the host of a codeo container or sandbox; a sandbox whose start script has not run looks the same, and codeo issue <N> --sandbox on the host writes its record.'
}

works_in_an_empty_directory_with_no_repo() {
    write_record; cp "$record" "$HOME/.codeo-host"
    local d; d=$(mktemp -d)
    out=$(cd "$d" && env -i HOME="$HOME" PATH="$PATH" bash "$script") || fail "nonzero exit"
    rm -rf "$d"
    has 'Host name: Kunal'"'"'s Mac'
    rm -f "$HOME/.codeo-host"
}

value_is_printed_verbatim_not_evaluated() {
    write_record
    grep -v '^host_name=' "$record" > "$record.new"
    printf '%s\n' 'host_name=$(touch '"$scratch"'/pwned) `id` a=b=c \n *' >> "$record.new"
    mv "$record.new" "$record"; run "$record"
    has 'Host name: $(touch '"$scratch"'/pwned) `id` a=b=c \n *'
    [[ ! -e $scratch/pwned ]] || fail "value was evaluated"
}

public_ip_never_appears() {
    write_record; run "$record"
    if grep -qi 'public' <<<"$out"; then fail "public appears"; fi
}

real_capture_round_trips_through_the_display() {
    local stubs=$scratch/rt/bin sys=$scratch/rt/sys t p n
    mkdir -p "$stubs" "$sys"
    for t in bash env cat grep sed tr head cut date sort mkdir rm; do
        p=$(PATH=/usr/bin:/bin command -v "$t" 2>/dev/null) || continue
        ln -sf "$p" "$sys/$t"
    done
    # One stub, linked under every command codeo-host.sh probes, answering a macOS 15.1 host.
    cat > "$stubs/stub" <<'STUB'
#!/bin/bash
case "${0##*/} $*" in
    'uname -s') echo Darwin ;;
    'uname -r') echo 24.1.0 ;;
    'uname -m') echo arm64 ;;
    'uname -sr') echo 'Darwin 24.1.0' ;;
    'sw_vers -productName') echo macOS ;;
    'sw_vers -productVersion') echo 15.1 ;;
    'scutil --get ComputerName') echo "Kunal's Mac" ;;
    'hostname') echo mac.local ;;
    'id -un') echo dev ;;
    'sysctl -n hw.ncpu') echo 10 ;;
    'sysctl -n hw.memsize') echo 17179869184 ;;
    'ipconfig getifaddr en0') echo 192.168.1.20 ;;
    'networksetup -listallhardwareports') printf 'Hardware Port: Wi-Fi\nDevice: en0\nEthernet Address: bb\n' ;;
    'networksetup -getairportnetwork en0') echo 'Current Wi-Fi Network: HomeNet' ;;
    docker*) echo 'Docker Desktop 4.5.0' ;;
esac
exit 0
STUB
    chmod +x "$stubs/stub"
    for n in uname sw_vers scutil hostname id sysctl ipconfig networksetup docker; do ln -sf stub "$stubs/$n"; done
    env -i PATH="$stubs:$sys" HOME="$scratch/rt/home" "$(command -v bash)" "$repo/.devcontainer/codeo-host.sh" \
        capture --name c --image i:1 --source host-command > "$scratch/rt/record"
    run "$scratch/rt/record"
    has 'Created by: the codeo host command'
    has 'Container: c'
    has 'Image: i:1'
    has "Host name: Kunal's Mac"
    has 'Host user: dev'
    has 'Host OS: macOS 15.1'
    has 'Architecture: arm64'
    has 'CPUs: 10'
    has 'Memory: 16 GiB'
    has 'Engine: Docker Desktop 4.5.0'
    has 'LAN IP: 192.168.1.20 (on en0, the default route was not read)'
    has 'Wi-Fi: HomeNet'
    grep -q '^Captured: 20' <<<"$out" || fail "no Captured time: $out"
    not_has 'unknown: not recorded'
    # The guard can fail: a key meta.sh does not read shows up as not recorded.
    sed 's/^lan_ip=/lan_addr=/' "$scratch/rt/record" > "$scratch/rt/renamed"
    run "$scratch/rt/renamed"
    has 'LAN IP: unknown: not recorded'
}

cases=(prints_every_fact_and_the_capture_time source_labels unknown_fact_prints_its_reason
    snapshot_note_names_lan_ip_and_wifi_as_stale late_record_says_captured_after_creation
    late_record_says_recorded_by timely_record_still_says_created_by
    missing_key_prints_not_recorded no_record_in_a_container_says_created_before
    no_record_in_a_sandbox_names_issue_sandbox no_record_advice_says_where_devcontainer_start_runs no_record_in_a_container_still_names_shell_home_rebuild
    no_record_on_the_host_says_not_a_container works_in_an_empty_directory_with_no_repo
    value_is_printed_verbatim_not_evaluated public_ip_never_appears
    real_capture_round_trips_through_the_display late_record_heading_and_footer_say_after_creation
    crlf_record_prints_clean_values unreadable_record_says_so
    no_record_text_never_claims_a_sandbox_is_not_a_container)
for current in "${cases[@]}"; do "$current"; done

if ((failures)); then echo "$failures failure(s)"; exit 1; fi
echo "all cases passed"
