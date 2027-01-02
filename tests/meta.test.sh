#!/usr/bin/env bash
# Exercises scripts/meta.sh: live container/sandbox/checkout context, the host record shown as a two-column
# Markdown table, --verbose/--full developer details, unknown facts, a late capture, a missing key, the
# no-record messages, an empty HOME with no repository, verbatim values and no public IP or secret leak.
# Touches no real HOME, network or container engine.
#
#   meta.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# shellcheck source=fixtures/system-mirror.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/tests/fixtures/system-mirror.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script=$repo/scripts/meta.sh

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
mirror="$scratch/system"
system_mirror "$mirror"
mkdir -p "$scratch/home" "$scratch/work"
export HOME="$scratch/home"
unset CODEO_HOST_RECORD CODEO_SERVE_HOME CODEO_HOME CODEO_OS_RELEASE \
    CODEO_IMAGE_DOCKERFILE_SHA256 CODEO_IMAGE_REF CLAUDE_CONFIG_DIR GH_CONFIG_DIR CODEO_HOST_MODE
for _mt_v in $(compgen -e); do
    case $_mt_v in ANTIGRAVITY_*) unset "$_mt_v" ;; esac
done
unset _mt_v
# No case reads the real cgroup or OS release of the machine running it.
mkdir -p "$scratch/cg-empty"
export CODEO_CGROUP="$scratch/cg-empty"
export CODEO_OS_RELEASE="$scratch/no-os-release"

# CODEO_HOST: every case runs this stub, never the real probe; it logs each call to $scratch/host-calls.
cat > "$scratch/host-stub.sh" <<STUB
#!/usr/bin/env bash
echo "\$*" >> "$scratch/host-calls"
echo "CODEO_SERVE_HOME=\${CODEO_SERVE_HOME-<unset>} CODEO_HOME=\${CODEO_HOME-<unset>}" >> "$scratch/serve-calls"
cat <<'REC'
# codeo host record
captured=2026-12-15T08:00:00Z
source=host
host_name=Dev Box
pool_role=controller
pool_name=main-pool
host_user=dev
host_os=Ubuntu 24.04
host_arch=x86_64
host_cpus=8
host_memory=32 GiB
engine=Docker 27.0
lan_ip=10.0.0.5
wifi=none
REC
STUB
chmod +x "$scratch/host-stub.sh"
export CODEO_HOST="$scratch/host-stub.sh"

failures=0
current=
fail() { echo "FAIL $current: $*"; failures=$((failures + 1)); }

# Portable in-place sed edit (works on both BSD and GNU sed).
sed_edit() {
    local expr=$1 file=$2
    sed "$expr" "$file" > "$file.tmp" && mv "$file.tmp" "$file"
}

record="$scratch/record"
write_record() {
    cat > "$record" <<'REC'
# codeo host record: the host that created this container
captured=2026-11-28T10:15:30Z
source=host-command
container=codeo-223
image=codeo-img:1
host_name=Kunal's Mac
pool_role=worker
pool_name=buildbox-2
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

# The fixture was captured at 2026-11-28T10:15:30Z; every run is three days later unless a case moves now_epoch.
captured_epoch=$(date -u -d 2026-11-28T10:15:30Z +%s 2>/dev/null || date -ju -f %Y-%m-%dT%H:%M:%SZ 2026-11-28T10:15:30Z +%s)
now_epoch=$((captured_epoch + 3 * 86400))

run() {
    out=$(cd "$scratch/work" && CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/no-dockerenv" CODEO_CONTAINERENV="$scratch/no-containerenv" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$@")
    snap=$(sed -n '/^### Host /,$p' <<<"$out")
    live=$(sed '/^### Host /,$d' <<<"$out")
}
has() { grep -qxF -- "$1" <<<"$out" || fail "missing line: $1"; }
not_has() { ! grep -qF -- "$1" <<<"$out" || fail "unexpected text: $1"; }
row() { has "| $1 | $2 |"; }

prints_every_fact_and_the_capture_time() {
    write_record; run "$record"
    has '### This container, now'
    has '### Host that created this container'
    has '| Fact | Value |'
    has '|---|---|'
    not_has 'Likely stale'
    not_has '⚠️'
    [[ $(grep '^|' <<<"$snap" | sed -n 3p) == '| Captured | 2026-11-28T10:15:30Z (3 days ago) |' ]] || fail "Captured is not the first snapshot row: $snap"
    row 'Captured' '2026-11-28T10:15:30Z (3 days ago)'
    row 'Created by' 'the codeo host command'
    row 'Container' 'codeo-223'
    row 'Image' 'codeo-img:1'
    row 'Host name' "Kunal's Mac"
    row 'Pool role' 'worker'
    row 'Pool host' 'buildbox-2'
    row 'Host user' 'dev'
    row 'Host OS' 'macOS 15.1'
    row 'Architecture' 'arm64'
    row 'CPUs' '10'
    row 'Memory' '16 GiB'
    row 'Engine' 'Docker Desktop 4.5.0'
    row 'LAN IP' '192.168.1.20'
    row 'Wi-Fi' 'HomeNet'
    [[ $(grep -c '^| ' <<<"$snap") == 16 ]] || fail "want 15 rows plus the header: $snap"
    [[ $(grep '^|' <<<"$snap" | sed -n 8,9p | cut -d'|' -f2 | tr -d '\n') == ' Pool role  Pool host ' ]] || fail "pool rows not after Host name: $snap"
    if grep -q 'after creation' <<<"$out"; then fail "late line on a timely record"; fi
}

pool_rows_of_an_old_record() {
    local st=0
    write_record
    sed_edit '/^pool_/d' "$record"
    out=$(cd "$scratch/work" && CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/no-dockerenv" CODEO_CONTAINERENV="$scratch/no-containerenv" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$record" 2>&1) || st=$?
    [[ $st -eq 0 ]] || fail "status $st, want 0: $out"
    row 'Pool role' 'unknown: not recorded'
    row 'Pool host' 'unknown: not recorded'
}

snapshot_golden_shape() {
    local want_out
    write_record; run "$record"
    want_out=$(cat <<'GOLD'
### Host that created this container

| Fact | Value |
|---|---|
| Captured | 2026-11-28T10:15:30Z (3 days ago) |
| Created by | the codeo host command |
| Container | codeo-223 |
| Image | codeo-img:1 |
| Host name | Kunal's Mac |
| Pool role | worker |
| Pool host | buildbox-2 |
| Host user | dev |
| Host OS | macOS 15.1 |
| Architecture | arm64 |
| CPUs | 10 |
| Memory | 16 GiB |
| Engine | Docker Desktop 4.5.0 |
| LAN IP | 192.168.1.20 |
| Wi-Fi | HomeNet |

This is a snapshot taken when the container was created, not a live reading.
GOLD
)
    [[ $snap == "$want_out" ]] || fail "normal record differs: $snap"
    printf 'after_creation=yes\n' >> "$record"
    sed_edit 's/^source=.*/source=sandbox/' "$record"
    run "$record"
    want_out=$(cat <<'GOLD'
### Host record, written after this sandbox was created

Captured after creation: yes — this record was written after the sandbox already existed, so it may not describe the host that created it.

| Fact | Value |
|---|---|
| Captured | 2026-11-28T10:15:30Z (3 days ago) |
| Recorded by | an sbx sandbox |
| Container | codeo-223 |
| Image | codeo-img:1 |
| Host name | Kunal's Mac |
| Pool role | worker |
| Pool host | buildbox-2 |
| Host user | dev |
| Host OS | macOS 15.1 |
| Architecture | arm64 |
| CPUs | 10 |
| Memory | 16 GiB |
| Engine | Docker Desktop 4.5.0 |
| LAN IP | 192.168.1.20 |
| Wi-Fi | HomeNet |

This is a snapshot taken when the record was written, after the sandbox was created, not a live reading.
GOLD
)
    [[ $snap == "$want_out" ]] || fail "late sandbox record differs: $snap"
}

pool_none_is_a_clean_value() {
    write_record
    sed_edit 's/^pool_role=.*/pool_role=none/' "$record"
    sed_edit 's/^pool_name=.*/pool_name=none/' "$record"
    run "$record"
    row 'Pool role' 'none'
    row 'Pool host' 'none'
    grep -q 'Pool.*unknown' <<<"$out" && fail "unknown on a none pool: $out"
    return 0
}

pool_name_is_escaped() {
    write_record
    grep -v '^pool_name=' "$record" > "$record.new"
    printf '%s\n' 'pool_name=a|b\c' >> "$record.new"
    mv "$record.new" "$record"; run "$record"
    has '| Pool host | a\|b\\c |'
}

sandbox_source_says_sandbox() {
    write_record
    sed_edit 's/^source=.*/source=sandbox/' "$record"; run "$record"
    has '### This sandbox, now'
    has '### Host that created this sandbox'
    [[ $(tail -n 1 <<<"$snap") == 'This is a snapshot taken when the sandbox was created, not a live reading.' ]] || fail "footer: $snap"
    [[ $snap != *'container was'* && $snap != *'this container'* ]] || fail "container wording: $snap"
    printf 'after_creation=yes\n' >> "$record"; run "$record"
    has '### Host record, written after this sandbox was created'
    grep -q '^Captured after creation: yes — this record was written after the sandbox already existed, so it may not describe the host that created it\.$' <<<"$out" || fail "late note: $out"
    [[ $(tail -n 1 <<<"$snap") == 'This is a snapshot taken when the record was written, after the sandbox was created, not a live reading.' ]] || fail "late footer: $snap"
    [[ $snap != *container* ]] || fail "container in a sandbox snapshot: $snap"
}

captured_shows_its_rounded_age() {
    local save=$now_epoch
    write_record
    now_epoch=$((captured_epoch + 1 * 86400)); run "$record"; row 'Captured' '2026-11-28T10:15:30Z (1 day ago)'
    now_epoch=$((captured_epoch + 2 * 3600)); run "$record"; row 'Captured' '2026-11-28T10:15:30Z (2 hours ago)'
    now_epoch=$((captured_epoch + 9 * 3600 + 58 * 60)); run "$record"; row 'Captured' '2026-11-28T10:15:30Z (10 hours ago)'
    now_epoch=$((captured_epoch + 3600)); run "$record"; row 'Captured' '2026-11-28T10:15:30Z (1 hour ago)'
    now_epoch=$((captured_epoch + 59 * 60 + 40)); run "$record"; row 'Captured' '2026-11-28T10:15:30Z (1 hour ago)'
    now_epoch=$((captured_epoch + 60)); run "$record"; row 'Captured' '2026-11-28T10:15:30Z (1 minute ago)'
    now_epoch=$((captured_epoch + 59)); run "$record"; row 'Captured' '2026-11-28T10:15:30Z (just now)'
    now_epoch=$((captured_epoch + 5 * 60)); run "$record"; row 'Captured' '2026-11-28T10:15:30Z (5 minutes ago)'
    now_epoch=$((captured_epoch - 60)); run "$record"; row 'Captured' '2026-11-28T10:15:30Z'
    now_epoch=$save
    sed_edit 's/^captured=.*/captured=yesterday/' "$record"; run "$record"; row 'Captured' 'yesterday'
    sed_edit 's/^captured=.*/captured=2026-13-45T10:15:30Z/' "$record"; run "$record"; row 'Captured' '2026-13-45T10:15:30Z'
}

source_labels() {
    write_record
    sed_edit 's/^source=.*/source=sandbox/' "$record"; run "$record"; row 'Created by' 'an sbx sandbox'
    sed_edit 's/^source=.*/source=dev-container/' "$record"; run "$record"; row 'Created by' 'a VS Code dev container'
}

unknown_fact_prints_its_reason() {
    write_record
    sed_edit 's/^wifi=.*/wifi=unknown: no Wi-Fi tool on this host/' "$record"; run "$record"
    row 'Wi-Fi' 'unknown: no Wi-Fi tool on this host'
}

late_record_says_captured_after_creation() {
    write_record
    printf 'after_creation=yes\n' >> "$record"; run "$record"
    grep -q '^Captured after creation: yes — ' <<<"$snap" || fail "no late line: $snap"
    local line2 line3 line4 tablelines first
    line2=$(sed -n 2p <<<"$snap"); line3=$(sed -n 3p <<<"$snap"); line4=$(sed -n 4p <<<"$snap"); tablelines=$(grep -c '^| ' <<<"$snap")
    [[ -z $line2 ]] || fail "line 2 of a late record is not empty: '$line2'"
    [[ $line3 == 'Captured after creation: yes — '* ]] || fail "line 3 of a late record is: '$line3'"
    [[ -z $line4 ]] || fail "line 4 of a late record is not empty: '$line4'"
    [[ $tablelines -eq 16 ]] || fail "a late record has $tablelines table lines, not 16: $snap"
    write_record; run "$record"
    line2=$(sed -n 2p <<<"$snap"); first=$(grep -n -m1 '^| ' <<<"$snap"); first=${first%%:*}
    [[ -z $line2 ]] || fail "line 2 of a timely record is not empty: '$line2'"
    [[ $first -eq 3 ]] || fail "a timely record's table starts at line $first, not 3: $snap"
}

late_record_says_recorded_by() {
    write_record
    printf 'after_creation=yes\n' >> "$record"; run "$record"
    row 'Recorded by' 'the codeo host command'
    if grep -q '^| Created by |' <<<"$out"; then fail "Created by row on a late record: $out"; fi
    grep -q '^Captured after creation: yes — ' <<<"$out" || fail "late line gone: $out"
}

timely_record_still_says_created_by() {
    write_record; run "$record"
    row 'Created by' 'the codeo host command'
    if grep -q '^| Recorded by |' <<<"$out"; then fail "Recorded by row on a timely record: $out"; fi
    has '### Host that created this container'
    not_has 'Host record, written after'
    grep -q '^This is a snapshot taken when the container was created, not a live reading\.$' <<<"$out" || fail "timely note gone: $out"
}

late_record_heading_and_footer_say_after_creation() {
    write_record
    printf 'after_creation=yes\n' >> "$record"; run "$record"
    has '### Host record, written after this container was created'
    not_has 'Host that created this container'
    local last; last=$(tail -n 1 <<<"$snap")
    [[ $last == 'This is a snapshot taken when the record was written, after the container was created, not a live reading.' ]] || fail "late note wrong: $last"
}

crlf_record_prints_clean_values() {
    write_record
    awk '{printf "%s\r\n", $0}' "$record" > "$record.crlf" && mv "$record.crlf" "$record"
    run "$record"
    row 'Memory' '16 GiB'
    [[ $(grep -c $'\r' <<<"$out" || true) == 0 ]] || fail "carriage return in output"
}

unreadable_record_says_so() {
    if [[ $(id -u) == 0 ]]; then echo "note: running as root, skipping unreadable_record_says_so"; return 0; fi
    write_record; chmod 000 "$record"; run "$record"; chmod 600 "$record"
    has "No host record: $record exists but cannot be read."
    [[ $(grep -c '^|' <<<"$out" || true) == 0 ]] || fail "table on an unreadable record"
}

no_record_text_never_claims_a_sandbox_is_not_a_container() {
    : > "$scratch/mark3"
    out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/mark3" bash "$script" "$scratch/absent")
    local l; l=$(grep '^No host record:' <<<"$out")
    [[ $l == *sandbox* ]] || fail "no sandbox in: $l"
    [[ $l == *'codeo issue <N> --sandbox'* ]] || fail "no --sandbox hint in: $l"
}

missing_key_prints_not_recorded() {
    write_record
    sed_edit '/^lan_ip=/d' "$record"; run "$record"
    row 'LAN IP' 'unknown: not recorded'
    row 'Wi-Fi' 'HomeNet'
}

no_record_in_a_container_says_created_before() {
    : > "$scratch/dockerenv"
    out=$(cd "$scratch/work" && CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/dockerenv" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$scratch/absent")
    has 'No host record: this container has none. If a codeo command started it, run codeo shell <N> (an issue container) or codeo home (the home container) on the host to write one (run codeo update first if the host scripts are older than this feature); if VS Code started it, run bash .devcontainer/scripts/devcontainer-start.sh from the clone'\''s root in it.'
    not_has 'codeo issue'
    not_has 'created before'
    out=$(cd "$scratch/work" && CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/dockerenv" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$scratch/absent")
    has 'No host record: this container has none. If a codeo command started it, run codeo shell <N> (an issue container) or codeo home (the home container) on the host to write one (run codeo update first if the host scripts are older than this feature); if VS Code started it, run bash .devcontainer/scripts/devcontainer-start.sh from the clone'\''s root in it.'
    not_has 'codeo issue'
    not_has 'created before'
    has '| Fact | Value |'
}

no_record_advice_says_where_devcontainer_start_runs() {
    : > "$scratch/dockerenv"
    out=$(cd "$scratch/work" && CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/dockerenv" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$scratch/absent")
    [[ $out == *"from the clone's root"* ]] || fail "advice does not say where devcontainer-start.sh runs: $out"
}

no_record_in_a_sandbox_names_issue_sandbox() {
    : > "$scratch/sandbox-mark"
    out=$(cd "$scratch/work" && CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/sandbox-mark" bash "$script" "$scratch/absent")
    has 'No host record: this sandbox was created without a record. Run codeo issue <N> --sandbox on the host to write one.'
    not_has 'not a container'
}

no_record_in_a_container_still_names_shell_home_rebuild() {
    : > "$scratch/dockerenv"
    out=$(cd "$scratch/work" && CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/dockerenv" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$scratch/absent")
    has 'No host record: this container has none. If a codeo command started it, run codeo shell <N> (an issue container) or codeo home (the home container) on the host to write one (run codeo update first if the host scripts are older than this feature); if VS Code started it, run bash .devcontainer/scripts/devcontainer-start.sh from the clone'\''s root in it.'
    not_has 'sandbox'
    not_has 'created before'
}

no_record_on_the_host_says_not_a_container() {
    run "$scratch/absent"
    has "$host_note"
    not_has 'No host record:'
    not_has 'does not look like a codeo container'
    has '### This checkout, now'
    has '### This host, now'
    has '| Host name | Dev Box |'
}

works_in_an_empty_directory_with_no_repo() {
    write_record; cp "$record" "$HOME/.codeo-host"
    local d; d=$(mktemp -d)
    out=$(cd "$d" && env -i HOME="$HOME" PATH="$PATH" CODEO_OS_RELEASE="$scratch/no-os-release" bash "$script") || fail "nonzero exit"
    rm -rf "$d"
    row 'Host name' "Kunal's Mac"
    rm -f "$HOME/.codeo-host"
}

value_is_printed_verbatim_not_evaluated() {
    write_record
    grep -v '^host_name=' "$record" > "$record.new"
    printf '%s\n' 'host_name=$(touch '"$scratch"'/pwned) `id` a=b=c \n *' >> "$record.new"
    mv "$record.new" "$record"; run "$record"
    has '| Host name | $(touch '"$scratch"'/pwned) `id` a=b=c \\n * |'
    [[ ! -e $scratch/pwned ]] || fail "value was evaluated"
}

a_pipe_or_backslash_stays_in_one_cell() {
    write_record
    grep -v '^host_name=' "$record" > "$record.new"
    printf '%s\n' 'host_name=a|b\c' >> "$record.new"
    mv "$record.new" "$record"; run "$record"
    has '| Host name | a\|b\\c |'
    local got line
    while IFS= read -r line; do
        got=$(sed 's/\\.//g' <<<"$line" | tr -cd '|' | wc -c | tr -d ' ')
        [[ $got == 3 ]] || fail "table line has $got unescaped pipes, wanted 3: $line"
    done < <(grep '^|' <<<"$snap")
    [[ $(grep -c '^|' <<<"$snap") == 17 ]] || fail "expected 17 table lines: $snap"
}

no_record_cases_print_two_column_tables() {
    : > "$scratch/dockerenv2"; : > "$scratch/mark2"
    run "$scratch/absent"
    [[ $(grep -c '^| Fact | Value |$' <<<"$out" || true) == 2 && $out != *'Likely stale'* ]] || fail "host case: want the checkout and host tables: $out"
    out=$(cd "$scratch/work" && CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/dockerenv2" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$scratch/absent")
    [[ $(grep -c '^| Fact | Value |$' <<<"$out" || true) == 1 && $out != *'Likely stale'* ]] || fail "container case: want the live table alone: $out"
    out=$(cd "$scratch/work" && CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/mark2" bash "$script" "$scratch/absent")
    [[ $(grep -c '^| Fact | Value |$' <<<"$out" || true) == 1 && $out != *'Likely stale'* ]] || fail "sandbox case: want the live table alone: $out"
}

public_ip_never_appears() {
    write_record; run "$record"
    if grep -qi 'public' <<<"$out"; then fail "public appears"; fi
}

real_capture_round_trips_through_the_display() {
    local stubs=$scratch/rt/bin sys=$scratch/rt/sys t p n
    mkdir -p "$stubs" "$sys"
    for t in bash env cat grep sed tr head cut date sort mkdir rm; do
        p=$(PATH="$mirror" command -v "$t" 2>/dev/null) || continue
        ln -sf "$p" "$sys/$t"
    done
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
    row 'Created by' 'the codeo host command'
    row 'Container' 'c'
    row 'Image' 'i:1'
    row 'Host name' "Kunal's Mac"
    row 'Host user' 'dev'
    row 'Host OS' 'macOS 15.1'
    row 'Architecture' 'arm64'
    row 'CPUs' '10'
    row 'Memory' '16 GiB'
    row 'Engine' 'Docker Desktop 4.5.0'
    row 'LAN IP' '192.168.1.20 (on en0, the default route was not read)'
    row 'Wi-Fi' 'HomeNet'
    grep -q '^| Captured | 20' <<<"$out" || fail "no Captured time: $out"
    not_has 'unknown: not recorded'
    sed 's/^lan_ip=/lan_addr=/' "$scratch/rt/record" > "$scratch/rt/renamed"
    run "$scratch/rt/renamed"
    row 'LAN IP' 'unknown: not recorded'
}

help_exits_zero_and_is_not_a_record() {
    local a st
    write_record
    for a in -h --help "$record -h" "$record --help" "--verbose -h" "--full --help"; do
        st=0
        # shellcheck disable=SC2086
        run $a || st=$?
        [[ $st -eq 0 ]] || fail "$a: status $st"
        grep -qx 'NAME' <<<"$out" || fail "$a: no NAME section"
        not_has '| Captured |'
    done
    run -h
    for a in SYNOPSIS DESCRIPTION OPTIONS 'EXIT STATUS' ENVIRONMENT EXAMPLES; do has "$a"; done
    grep -qF -- '--verbose, --full' <<<"$out" || fail "help lacks --verbose, --full"
}

bad_option_is_a_usage_error() {
    local st=0 err
    write_record
    out=$(cd "$scratch/work" && bash "$script" --bogus "$record" 2>"$scratch/err") || st=$?
    err=$(cat "$scratch/err")
    [[ $st -eq 2 ]] || fail "status $st, want 2"
    [[ -z $out ]] || fail "stdout: $out"
    grep -q '^usage: meta.sh' <<<"$err" || fail "no usage line: $err"
    [[ $(tail -n1 <<<"$err") == "Try 'meta.sh --help' for more information." ]] || fail "last line: $err"
}

double_dash_ends_options() {
    write_record; run -- "$record"
    row 'Container' 'codeo-223'
    local st=0
    for opt in -h --verbose --full; do
        st=0
        out=$(cd "$scratch/work" && bash "$script" -- "$opt" 2>/dev/null) || st=$?
        [[ $st -eq 2 ]] || fail "-- $opt: status $st, want 2"
    done
}

two_paths_are_a_usage_error() {
    local st=0
    write_record
    out=$(cd "$scratch/work" && bash "$script" "$record" "$record" 2>"$scratch/err") || st=$?
    [[ $st -eq 2 ]] || fail "status $st, want 2"
    [[ -z $out ]] || fail "stdout: $out"
    grep -q '^usage: meta.sh' "$scratch/err" || fail "no usage line"
}

# live_run <cgroup-dir-or-empty> [extra env...]: a container record run (the dockerenv seam set), the live table in $live.
: > "$scratch/dockerenv-live"
live_run() {
    local cg=$1; shift
    out=$(cd "${live_cwd:-$scratch/work}" && env CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/dockerenv-live" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" CODEO_CGROUP="${cg:-$scratch/cg-empty}" CODEO_OS_RELEASE="${live_os:-$scratch/no-os-release}" "$@" bash "$script" ${live_args[@]+"${live_args[@]}"} "$record")
    live=$(sed '/^### Host /,$d' <<<"$out")
    snap=$(sed -n '/^### Host /,$p' <<<"$out")
}
mkcg() { rm -rf "$scratch/cg"; mkdir -p "$scratch/cg/memory"; printf '%s' "$scratch/cg"; }
live_has() { grep -qxF -- "$1" <<<"$live" || fail "live table lacks: $1 in: $live"; }
live_lacks() { ! grep -qF -- "$1" <<<"$live" || fail "live table has: $1"; }

live_table_precedes_the_snapshot() {
    local cg; cg=$(mkcg); write_record
    printf '4294967296\n' > "$cg/memory.max"
    live_run "$cg"
    [[ $(grep -n '^### This container, now$' <<<"$out" | cut -d: -f1) -lt $(grep -n '^### Host that created this container$' <<<"$out" | cut -d: -f1) ]] || fail "live heading not before snapshot: $out"
    [[ $(head -n 4 <<<"$out") == $'### This container, now\n\n| Fact | Value |\n|---|---|' ]] || fail "live header shape: $live"
    live_has '| Memory | 4 GiB |'
    [[ $(grep -B1 '^### Host that created this container$' <<<"$out" | head -n1) == '' ]] || fail "no blank line before host heading"
}

runtime_row_reads_os_release() {
    local osf="$scratch/os-rel"
    printf 'NAME="Ubuntu"\nPRETTY_NAME="Ubuntu 26.04.1 LTS"\n' > "$osf"
    write_record
    live_os="$osf" live_run ""
    unset live_os
    grep -qE '^\| Runtime \| Ubuntu 26\.04\.1 LTS \([^)]+\) · .+ \(uid [0-9]+\) \|$' <<<"$live" || fail "bad Runtime row: $live"
}

memory_limit_and_usage_from_cgroup_v2() {
    local cg; cg=$(mkcg); write_record
    printf '4294967296\n' > "$cg/memory.max"; live_run "$cg"; live_has '| Memory | 4 GiB |'
    printf '1610612736\n' > "$cg/memory.max"; live_run "$cg"; live_has '| Memory | 1.5 GiB |'
    printf '536870912\n' > "$cg/memory.max"; live_run "$cg"; live_has '| Memory | 0.5 GiB |'
    printf '4294967296\n' > "$cg/memory.max"
    printf '1181116006\n' > "$cg/memory.current"
    live_run "$cg"; live_has '| Memory | 1.1 GiB / 4 GiB |'
    printf 'low 0\noom_kill 2\n' > "$cg/memory.events"
    live_run "$cg"; live_has '| Memory | 1.1 GiB / 4 GiB (⚠️ 2 OOM kills) |'
    printf 'oom_kill 1\n' > "$cg/memory.events"
    live_run "$cg"; live_has '| Memory | 1.1 GiB / 4 GiB (⚠️ 1 OOM kill) |'
}

memory_max_word_handling() {
    local cg; cg=$(mkcg); write_record
    printf 'max\n' > "$cg/memory.max"; live_run "$cg"; live_lacks '| Memory |'
    printf '536870912\n' > "$cg/memory.current"; live_run "$cg"; live_has '| Memory | 0.5 GiB (uncapped) |'
}

memory_limit_from_cgroup_v1() {
    local cg; cg=$(mkcg); write_record
    printf '2147483648\n' > "$cg/memory/memory.limit_in_bytes"; live_run "$cg"; live_has '| Memory | 2 GiB |'
    printf '536870912\n' > "$cg/memory/memory.usage_in_bytes"; live_run "$cg"; live_has '| Memory | 0.5 GiB / 2 GiB |'
}

v1_uncapped_sentinel_shows_no_row() {
    local cg; cg=$(mkcg); write_record
    printf '9223372036854771712\n' > "$cg/memory/memory.limit_in_bytes"; live_run "$cg"; live_lacks '| Memory |'
}

non_numeric_limit_shows_no_row() {
    local cg; cg=$(mkcg); write_record
    printf 'lots\n' > "$cg/memory.max"; live_run "$cg"; live_lacks '| Memory |'
    printf '12abc\n' > "$cg/memory.max"; live_run "$cg"; live_lacks '| Memory |'
    printf '1 GiB\n' > "$cg/memory.max"; live_run "$cg"; live_lacks '| Memory |'
}

cpu_limit_from_cpu_max() {
    local cg; cg=$(mkcg); write_record
    printf '150000 100000\n' > "$cg/cpu.max"; live_run "$cg"; live_has '| CPU limit | 1.5 CPUs |'
    printf '200000 100000\n' > "$cg/cpu.max"; live_run "$cg"; live_has '| CPU limit | 2 CPUs |'
    printf 'max 100000\n' > "$cg/cpu.max"; live_run "$cg"; live_has '| CPU limit | uncapped |'
    printf '100000 0\n' > "$cg/cpu.max"; live_run "$cg"; live_lacks 'CPU limit'
    printf 'x y\n' > "$cg/cpu.max"; live_run "$cg"; live_lacks 'CPU limit'
}

# git_repo <dir> <branch>: a scratch repository on that branch with one commit.
git_repo() {
    mkdir -p "$1"
    git -C "$1" init -q -b "$2" 2>/dev/null || { git -C "$1" init -q; git -C "$1" checkout -q -b "$2"; }
    git -C "$1" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
}

checkout_and_lock_rows_in_a_clone() {
    local d=$scratch/repos/codeo-home cg sha; cg=$(mkcg); write_record
    git_repo "$d" main
    mkdir -p "$d/.codeo"; printf '{"codename":"codeo"}\n' > "$d/.codeo/config.json"
    git -C "$d" add .codeo/config.json && git -C "$d" -c user.email=t@t -c user.name=t commit -q -m cfg
    sha=$(git -C "$d" rev-parse --short HEAD)
    live_cwd=$d live_run "$cg"
    live_has "| Checkout | home on main @ $sha (clean) |"
    live_lacks '| Workflow lock |'

    # Dirty file + untracked file
    printf 'x\n' > "$d/untracked.txt"
    printf '{"codename":"codeo","schema":1}\n' > "$d/.codeo/config.json"
    live_cwd=$d live_run "$cg"
    live_has "| Checkout | home on main @ $sha (1 modified, 1 untracked) |"

    d=$scratch/repos/codeo-416
    git_repo "$d" feat/x
    mkdir -p "$d/.codeo"
    printf '{"codename":"codeo"}\n' > "$d/.codeo/config.json"
    printf 'issue:   416\nbranch:  feat/x\nstarted: 2026-12-18\nhost:    container\nuser:    alice\n' > "$d/.codeo/active"
    printf '.codeo/active\n' > "$d/.gitignore"
    git -C "$d" add .codeo/config.json .gitignore && git -C "$d" -c user.email=t@t -c user.name=t commit -q -m init2
    sha=$(git -C "$d" rev-parse --short HEAD)
    live_cwd=$d live_run "$cg"
    live_has "| Checkout | issue #416 on feat/x @ $sha (clean) |"
    live_has '| Workflow lock | issue #416 · owner alice · since 2026-12-18 (container) |'
    unset live_cwd
}

no_checkout_row_outside_a_repository() {
    local cg; cg=$(mkcg); write_record
    mkdir -p "$scratch/norepo"
    GIT_CEILING_DIRECTORIES=$scratch live_cwd=$scratch/norepo live_run "$cg" GIT_CEILING_DIRECTORIES="$scratch"
    live_lacks 'Checkout'
    unset live_cwd
}

checkout_reads_role_and_branch_outside_home() {
    local cg d=$scratch/repos/odd sha; cg=$(mkcg); write_record
    git_repo "$d" topic
    sha=$(git -C "$d" rev-parse --short HEAD)
    live_cwd=$d live_run "$cg"; live_has "| Checkout | stray on topic @ $sha (clean) |"
    unset live_cwd
}

codeo_version_and_pin_row() {
    local v d=$scratch/repos/pin-match cg; cg=$(mkcg); write_record
    v=$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$repo/.claude-plugin/plugin.json" | head -n1)
    [[ -n $v ]] || fail "no version in plugin.json"
    live_run ""
    live_has "| codeo | $v |"

    git_repo "$d" main
    mkdir -p "$d/.codeo"
    printf '{"codename":"codeo","plugin":{"ref":"v%s"}}\n' "$v" > "$d/.codeo/config.json"
    live_cwd=$d live_run "$cg"
    live_has "| codeo | $v (matches pin v$v) |"

    printf '{"codename":"codeo","plugin":{"ref":"v9.9.9"}}\n' > "$d/.codeo/config.json"
    live_cwd=$d live_run "$cg"
    live_has "| codeo | $v (⚠️ pin is v9.9.9) |"
    unset live_cwd
}

image_freshness_formats_status_and_shortens_sha() {
    local d=$scratch/repos/img-test cg h sha40=814a0f61968202ec63f21c419274f4918c8b7b13
    cg=$(mkcg); write_record
    git_repo "$d" main
    # Without a Dockerfile, no-dockerfile is omitted cleanly.
    live_cwd=$d live_run "$cg" CODEO_CMD_MODE=1
    live_lacks 'Image freshness'

    mkdir -p "$d/.devcontainer"
    printf 'FROM ubuntu:26.04\n' > "$d/.devcontainer/Dockerfile"
    h=$(tr -d '\r' <"$d/.devcontainer/Dockerfile" | shasum -a 256 2>/dev/null | cut -d' ' -f1 || tr -d '\r' <"$d/.devcontainer/Dockerfile" | sha256sum | cut -d' ' -f1)
    # Match: ✅ + 12-char commit SHA (not 40-char)
    live_cwd=$d live_run "$cg" CODEO_CMD_MODE=1 CODEO_IMAGE_DOCKERFILE_SHA256="$h" CODEO_IMAGE_REF="$sha40"
    live_has "| Image freshness | ✅ the Dockerfile matches the image's (${h:0:12}, built from ${sha40:0:12}) |"
    live_lacks "$sha40"

    # Mismatch: ❌ + 12-char commit SHA
    live_cwd=$d live_run "$cg" CODEO_CMD_MODE=1 CODEO_IMAGE_DOCKERFILE_SHA256="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" CODEO_IMAGE_REF="$sha40"
    grep -qF "| Image freshness | ❌ the image was built from a different Dockerfile" <<<"$live" || fail "mismatch mark missing: $live"
    grep -qF "built from ${sha40:0:12};" <<<"$live" || fail "mismatch ref not shortened: $live"
    live_lacks "$sha40"

    # Unverifiable: ⚠️
    live_cwd=$d live_run "$cg" CODEO_CMD_MODE=1
    grep -qF '| Image freshness | ⚠️ the image records no Dockerfile hash:' <<<"$live" || fail "unverifiable mark missing: $live"
    unset live_cwd
}

verbose_and_full_show_developer_details_without_secrets() {
    local d=$scratch/repos/v-test cg stubbin=$scratch/vbin out_v out_f
    cg=$(mkcg); write_record
    git_repo "$d" main
    mkdir -p "$d/.codeo" "$stubbin" "$scratch/vhome/.claude"
    printf '{"codename":"codeo","suites":[{"name":"shell"}],"tools":["faketool","missingtool"],"gate":{"mode":"local","macHost":"studio.lan"},"wiki":{"publish":true}}\n' > "$d/.codeo/config.json"
    : > "$scratch/vhome/.claude/settings.json"
    cat > "$stubbin/faketool" <<'TOOL'
#!/bin/bash
echo "faketool banner"
echo "version: 3.4.5"
TOOL
    chmod +x "$stubbin/faketool"

    # Default mode omits all verbose-only rows.
    live_cwd=$d live_run "$cg"
    for rowname in 'Workspace' 'Uptime & TZ' 'Git identity' 'Auth & SSH' 'Project config' 'Core CLIs' 'Project tools'; do
        live_lacks "| $rowname |"
    done

    # --verbose and --full produce identical output and include all developer rows, with zero secret values leaked.
    local nv nf
    live_args=(--verbose)
    live_cwd=$d live_run "$cg" PATH="$stubbin:$PATH" HOME="$scratch/vhome" GH_TOKEN="supersecret_token_value" GIT_CONFIG_GLOBAL="$scratch/no-gitcfg" SSH_AUTH_SOCK=""
    out_v=$out

    live_args=(--full)
    live_cwd=$d live_run "$cg" PATH="$stubbin:$PATH" HOME="$scratch/vhome" GH_TOKEN="supersecret_token_value" GIT_CONFIG_GLOBAL="$scratch/no-gitcfg" SSH_AUTH_SOCK=""
    out_f=$out
    unset live_args live_cwd

    # Live free disk space and uptime can tick between two back-to-back invocations under parallel test load.
    nv=$(sed -E -e 's/^(\| Workspace \| .+ · ).+( free \|)$/\1<FREE>\2/' -e 's/^(\| Uptime & TZ \| ).*(TZ [A-Za-z0-9_+-]+ \|)$/\1<UP>\2/' <<<"$out_v")
    nf=$(sed -E -e 's/^(\| Workspace \| .+ · ).+( free \|)$/\1<FREE>\2/' -e 's/^(\| Uptime & TZ \| ).*(TZ [A-Za-z0-9_+-]+ \|)$/\1<UP>\2/' <<<"$out_f")
    [[ $nv == "$nf" ]] || fail "--verbose and --full differ"
    ! grep -qF 'supersecret_token_value' <<<"$out_v" || fail "GH_TOKEN leaked into output"
    grep -qE '^\| Workspace \| .+ · .+ free \|$' <<<"$out_v" || fail "Workspace row missing: $out_v"
    grep -qE '^\| Workspace \| .+ · .+ free \|$' <<<"$out_f" || fail "Workspace row missing (--full): $out_f"
    grep -qE '^\| Uptime & TZ \| .*TZ [A-Za-z0-9_+-]+ \|$' <<<"$out_v" || fail "Uptime & TZ row missing: $out_v"
    grep -qE '^\| Uptime & TZ \| .*TZ [A-Za-z0-9_+-]+ \|$' <<<"$out_f" || fail "Uptime & TZ row missing (--full): $out_f"
    grep -qF '| Git identity | ' <<<"$out_v" || fail "Git identity row missing: $out_v"
    grep -qF '| Auth & SSH | gh: token in env · claude: configured · agy: not configured · SSH agent: unset |' <<<"$out_v" || fail "Auth & SSH wrong: $out_v"
    grep -qF '| Project config | suites: shell · gate: local (studio.lan) · wiki: on |' <<<"$out_v" || fail "Project config wrong: $out_v"
    grep -qF '| Core CLIs | ' <<<"$out_v" || fail "Core CLIs row missing: $out_v"
    grep -qF 'bash ' <<<"$out_v" || fail "bash version missing in Core CLIs: $out_v"
    grep -qF '| Project tools | ✅ faketool 3.4.5 · ❌ missingtool (missing) |' <<<"$out_v" || fail "Project tools wrong: $out_v"
}

sandbox_heading_for_a_sandbox_record() {
    write_record; sed_edit 's/^source=.*/source=sandbox/' "$record"; live_run ""
    has '### This sandbox, now'
    [[ $out != *'This container, now'* ]] || fail "container heading on a sandbox"
}

live_table_after_the_missing_record_hint() {
    local first
    : > "$scratch/sandbox-mark"
    out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/sandbox-mark" bash "$script" "$scratch/absent")
    first=$(head -n1 <<<"$out")
    [[ $first == 'No host record: this sandbox was created without a record. Run codeo issue <N> --sandbox on the host to write one.' ]] || fail "sandbox hint first: $first"
    [[ $(sed -n 2,6p <<<"$out") == $'\n### This sandbox, now\n\n| Fact | Value |\n|---|---|' ]] || fail "sandbox table shape: $out"
    out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/dockerenv-live" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$scratch/absent")
    first=$(head -n1 <<<"$out")
    [[ $first == 'No host record: this container has none.'* ]] || fail "container hint first: $first"
    [[ $(sed -n 2,6p <<<"$out") == $'\n### This container, now\n\n| Fact | Value |\n|---|---|' ]] || fail "container table shape: $out"
}

live_failing_helpers_never_break_the_script() {
    local d=$scratch/nogit; mkdir -p "$d"; write_record
    live_cwd=$d live_run "" GIT_CEILING_DIRECTORIES="$scratch"
    unset live_cwd
    has '### This container, now'
}

# host_run [script]: no record, no markers, the given CODEO_HOST (default the stub); the output in $out.
host_run() {
    out=$(cd "${live_cwd:-$scratch/work}" && env CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" CODEO_HOST="${1:-$scratch/host-stub.sh}" bash "$script" ${host_args[@]+"${host_args[@]}"} "$scratch/absent" 2>"$scratch/host-err")
}
host_note='Host checkout: no container or sandbox markers found, so the facts below were read live from this machine. (If you expected an sbx sandbox whose start script has not run yet, run codeo issue <N> --sandbox on the host.)'

host_checkout_prints_checkout_then_host_facts() {
    local want_out d=$scratch/repos/odd sha
    git_repo "$d" topic
    sha=$(git -C "$d" rev-parse --short HEAD)
    live_cwd=$d host_run; unset live_cwd
    want_out=$(cat <<GOLD
$host_note

### This checkout, now

| Fact | Value |
|---|---|
| Checkout | stray on topic @ $sha (clean) |

### This host, now

| Fact | Value |
|---|---|
| Host name | Dev Box |
| Pool role | controller |
| Pool host | main-pool |
| Host user | dev |
| Host OS | Ubuntu 24.04 |
| Architecture | x86_64 |
| CPUs | 8 |
| Memory | 32 GiB |
| Engine | Docker 27.0 |
| LAN IP | 10.0.0.5 |
| Wi-Fi | none |
GOLD
)
    [[ $(sed -e '/^| codeo |/d' -e '/^| Host mode |/d' <<<"$out") == "$want_out" ]] || fail "host output differs: $out"
    grep -q '^| codeo | ' <<<"$out" || fail "no codeo row: $out"
    grep -qE '^\| Host mode \| (claude|agy) \|$' <<<"$out" || fail "no Host mode row: $out"
    not_has 'No host record:'
    not_has 'restricted agent terminal sandbox'
    not_has 'Container'; not_has 'Image'; not_has 'Captured'; not_has 'Created by'; not_has '⚠️'
    not_has 'Memory limit'; not_has 'CPU limit'; not_has 'Likely stale'; not_has 'Runtime'
    [[ $(tail -n1 "$scratch/host-calls") == 'capture --source host' ]] || fail "stub args: $(cat "$scratch/host-calls")"
    [[ ! -s $scratch/host-err ]] || fail "stderr: $(cat "$scratch/host-err")"
}

host_checkout_without_the_script() {
    local st=0
    out=$(cd "$scratch/work" && env CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" CODEO_HOST="$scratch/missing.sh" bash "$script" "$scratch/absent" 2>&1) || st=$?
    [[ $st -eq 0 ]] || fail "status $st"
    has "$host_note"
    has '### This checkout, now'
    grep -q '^| codeo | ' <<<"$out" || fail "no codeo row: $out"
    has "Host facts unavailable: $scratch/missing.sh was not found, did not run or printed nothing."
    not_has '### This host, now'; not_has '| Host name |'
}

host_checkout_with_a_silent_script() {
    printf '#!/usr/bin/env bash\nexit 0\n' > "$scratch/silent.sh"
    host_run "$scratch/silent.sh"
    has "Host facts unavailable: $scratch/silent.sh was not found, did not run or printed nothing."
    not_has '| Host name |'
    has '### This checkout, now'
}

host_checkout_with_a_failing_script() {
    printf '#!/usr/bin/env bash\necho host_name=Partial\necho oops >&2\nexit 3\n' > "$scratch/failing.sh"
    host_run "$scratch/failing.sh"
    has "Host facts unavailable: $scratch/failing.sh was not found, did not run or printed nothing."
    not_has 'Partial'; not_has 'oops'
    [[ ! -s $scratch/host-err ]] || fail "stderr leaked: $(cat "$scratch/host-err")"
    has '### This checkout, now'
}

host_values_are_escaped() {
    printf '#!/usr/bin/env bash\necho "host_name=a|b"\necho "host_user=\\$(touch %s/pwned2)"\n' "$scratch" > "$scratch/pipe.sh"
    host_run "$scratch/pipe.sh"
    has '| Host name | a\|b |'
    has "| Host user | \$(touch $scratch/pwned2) |"
    [[ ! -e $scratch/pwned2 ]] || fail "value was evaluated"
    has '| Pool role | unknown: not recorded |'
}

host_values_escape_backslashes() {
    printf '#!/usr/bin/env bash\necho "host_name=a\\\\b|c"\n' > "$scratch/bs.sh"
    host_run "$scratch/bs.sh"
    has '| Host name | a\\b\|c |'
}

host_checkout_with_an_unwritable_tmpdir() {
    local st=0
    out=$(cd "$scratch/work" && env TMPDIR="$scratch/no-such-tmp" CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" CODEO_HOST="$scratch/host-stub.sh" bash "$script" "$scratch/absent" 2>"$scratch/host-err") || st=$?
    [[ $st -eq 0 ]] || fail "status $st"
    [[ ! -s $scratch/host-err ]] || fail "stderr: $(cat "$scratch/host-err")"
    has 'Host facts unavailable: no temporary file could be created.'
    not_has "$scratch/host-stub.sh"
    has '### This checkout, now'
}

# serve_repo <dir> [codename]: a scratch repository whose config holds the given codename (or none).
serve_repo() {
    git_repo "$1" main
    mkdir -p "$1/.codeo"
    printf '{"schema":1%s}\n' "${2:+,\"codename\":\"$2\"}" > "$1/.codeo/config.json"
}
# serve_seen [env...]: run in $live_cwd with the extra env; the stub's last CODEO_SERVE_HOME / CODEO_HOME line.
serve_seen() {
    : > "$scratch/serve-calls"
    (cd "$live_cwd" && env "$@" CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" CODEO_HOST="$scratch/host-stub.sh" bash "$script" "$scratch/absent" >/dev/null 2>&1)
    tail -n1 "$scratch/serve-calls"
}

host_checkout_passes_the_project_serve_home() {
    local d=$scratch/repos/shop got
    serve_repo "$d" shop
    live_cwd=$d; got=$(serve_seen A=1); unset live_cwd
    [[ $got == "CODEO_SERVE_HOME=$HOME/shop CODEO_HOME=<unset>" ]] || fail "got: $got"
}

host_checkout_keeps_a_given_serve_home() {
    local d=$scratch/repos/shop2 got
    serve_repo "$d" shop
    live_cwd=$d
    got=$(serve_seen CODEO_SERVE_HOME=/given/serve)
    [[ $got == 'CODEO_SERVE_HOME=/given/serve CODEO_HOME=<unset>' ]] || fail "serve home: $got"
    got=$(serve_seen CODEO_HOME=/given/home)
    [[ $got == 'CODEO_SERVE_HOME=<unset> CODEO_HOME=/given/home' ]] || fail "home: $got"
    unset live_cwd
}

host_checkout_without_a_codename_passes_nothing() {
    local d=$scratch/repos/nocode got
    live_cwd=$scratch/work; got=$(serve_seen A=1)
    [[ $got == 'CODEO_SERVE_HOME=<unset> CODEO_HOME=<unset>' ]] || fail "no config: $got"
    serve_repo "$d"
    live_cwd=$d; got=$(serve_seen A=1)
    [[ $got == 'CODEO_SERVE_HOME=<unset> CODEO_HOME=<unset>' ]] || fail "no codename: $got"
    serve_repo "$d" '../x'
    got=$(serve_seen A=1)
    [[ $got == 'CODEO_SERVE_HOME=<unset> CODEO_HOME=<unset>' ]] || fail "invalid codename: $got"
    unset live_cwd
}

host_checkout_names_the_sandbox_pointer() {
    host_run
    grep -qF 'If you expected an sbx sandbox whose start script has not run yet' <<<"$out" || fail "no sandbox sentence: $out"
    grep -qF 'codeo issue <N> --sandbox' <<<"$out" || fail "no recovery pointer: $out"
    grep -qF 'Host checkout:' <<<"$out" || fail "host checkout prefix lost: $out"
    not_has 'No host record:'
}

host_mode_and_agy_auth_wiring() {
    local cg ahome="$scratch/agy-home"
    cg=$(mkcg); write_record
    mkdir -p "$ahome/.gemini/antigravity-cli"
    printf 'secret-oauth-token-should-never-appear\n' > "$ahome/.gemini/antigravity-cli/antigravity-oauth-token"

    live_args=(--verbose)
    live_run "$cg" HOME="$ahome" CODEO_HOST_MODE=agy SSH_AUTH_SOCK=""
    live_has '| Host mode | agy |'
    grep -qF 'agy: configured' <<<"$live" || fail "agy configured missing: $live"
    ! grep -qF 'secret-oauth-token-should-never-appear' <<<"$out" || fail "agy secret leaked"

    live_run "$cg" HOME="$scratch/empty-home" CODEO_HOST_MODE=claude SSH_AUTH_SOCK=""
    live_has '| Host mode | claude |'
    grep -qF 'agy: not configured' <<<"$live" || fail "agy not configured missing: $live"

    live_run "$cg" HOME="$ahome" env -u CODEO_HOST_MODE ANTIGRAVITY_AGENT=1 SSH_AUTH_SOCK=""
    live_has '| Host mode | agy |'
    unset live_args
}

host_checkout_uptime_linux_and_bsd_and_fallback() {
    local upf="$scratch/proc-uptime" sbin="$scratch/bsd-bin" nosys="$scratch/no-sysctl-bin"
    printf '3661.25 100.00\n' > "$upf"
    # 1. Linux /proc/uptime
    out=$(cd "$scratch/work" && env CODEO_NOW="$now_epoch" CODEO_PROC_UPTIME="$upf" CODEO_DOCKERENV="$scratch/none" \
        CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" CODEO_HOST="$scratch/host-stub.sh" \
        bash "$script" --verbose "$scratch/absent")
    grep -qE '^\| Uptime & TZ \| up 1h 1m · TZ [A-Za-z0-9_+-]+ \|$' <<<"$out" || fail "Linux host uptime wrong: $out"

    # 2. macOS/BSD sysctl -n kern.boottime when /proc/uptime is absent
    mkdir -p "$sbin"
    cat > "$sbin/sysctl" <<EOF
#!/usr/bin/env bash
if [[ "\$*" == "-n kern.boottime" ]]; then
    echo "{ sec = $((now_epoch - 7200)), usec = 0 } Thu Jan  1 00:00:00 1970"
fi
EOF
    chmod +x "$sbin/sysctl"
    out=$(cd "$scratch/work" && env PATH="$sbin:$mirror" CODEO_NOW="$now_epoch" CODEO_PROC_UPTIME="$scratch/no-proc-uptime" \
        CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" \
        CODEO_HOST="$scratch/host-stub.sh" bash "$script" --verbose "$scratch/absent")
    grep -qE '^\| Uptime & TZ \| up 2h · TZ [A-Za-z0-9_+-]+ \|$' <<<"$out" || fail "BSD host uptime wrong: $out"

    # 3. Fallback to TZ-only when neither /proc/uptime nor sysctl answers
    mkdir -p "$nosys"
    cat > "$nosys/sysctl" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
    chmod +x "$nosys/sysctl"
    out=$(cd "$scratch/work" && env PATH="$nosys:$mirror" CODEO_NOW="$now_epoch" CODEO_PROC_UPTIME="$scratch/no-proc-uptime" \
        CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" \
        CODEO_HOST="$scratch/host-stub.sh" bash "$script" --verbose "$scratch/absent")
    grep -qE '^\| Uptime & TZ \| TZ [A-Za-z0-9_+-]+ \|$' <<<"$out" || fail "TZ-only fallback wrong: $out"
}

core_clis_includes_codeo_and_root_plugin_json_fallback() {
    local cg cbin="$scratch/cli-bin" proot="$scratch/agy-plugin"
    cg=$(mkcg); write_record
    mkdir -p "$cbin" "$proot/scripts" "$proot/lib"
    printf '#!/usr/bin/env bash\necho "codeo 1.15.0"\n' > "$cbin/codeo"
    chmod +x "$cbin/codeo"
    cp "$repo/scripts/meta.sh" "$proot/scripts/meta.sh"
    cp "$repo/lib/mdcell.sh" "$repo/lib/engine.sh" "$proot/lib/"
    printf '{"name":"codeo","version":"2.3.4"}\n' > "$proot/plugin.json"

    out=$(cd "$scratch/work" && env PATH="$cbin:$mirror" CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/dockerenv-live" \
        CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" CODEO_CGROUP="$cg" \
        CODEO_OS_RELEASE="$scratch/no-os-release" bash "$proot/scripts/meta.sh" --verbose "$record")
    grep -qF '| codeo | 2.3.4 |' <<<"$out" || fail "root plugin.json fallback failed: $out"
    grep -qE '^\| Core CLIs \| .*codeo 1\.15\.0' <<<"$out" || fail "codeo missing from Core CLIs: $out"
}

git_identity_reports_ssh_and_gpg_signing() {
    local cg d="$scratch/repos/sign-test"
    cg=$(mkcg); write_record
    git_repo "$d" main
    git -C "$d" config user.name "Alice"
    git -C "$d" config user.email "alice@example.com"
    git -C "$d" config commit.gpgsign true
    git -C "$d" config gpg.format ssh

    live_args=(--verbose)
    live_cwd=$d live_run "$cg" GIT_CONFIG_GLOBAL="$scratch/no-gitcfg"
    live_has '| Git identity | Alice <alice@example.com> (SSH sign on) |'

    git -C "$d" config --unset gpg.format
    live_cwd=$d live_run "$cg" GIT_CONFIG_GLOBAL="$scratch/no-gitcfg"
    live_has '| Git identity | Alice <alice@example.com> (GPG sign on) |'
    unset live_args live_cwd
}

host_checkout_prints_terminal_sandbox_note_when_masked() {
    cat > "$scratch/sandbox-host.sh" <<'STUB'
#!/usr/bin/env bash
cat <<'REC'
# codeo host record
captured=2026-12-15T08:00:00Z
source=host
host_name=sandbox
pool_role=none
pool_name=none
host_user=dev
host_os=Ubuntu 24.04
host_arch=x86_64
host_cpus=8
host_memory=32 GiB
engine=unknown: docker printed nothing
lan_ip=unknown: ip printed nothing usable
wifi=none
REC
STUB
    chmod +x "$scratch/sandbox-host.sh"
    host_run "$scratch/sandbox-host.sh"
    grep -qF 'restricted agent terminal sandbox' <<<"$out" || fail "sandbox note missing for host_name=sandbox: $out"
    grep -qF 'codeo meta --verbose' <<<"$out" || fail "sandbox note lacks codeo meta --verbose hint: $out"
}

host_checkout_antigravity_sandbox_note_matches_engine_vars() {
    cat > "$scratch/agy-masked-host.sh" <<'STUB'
#!/usr/bin/env bash
cat <<'REC'
# codeo host record
captured=2026-12-15T08:00:00Z
source=host
host_name=devbox
pool_role=none
pool_name=none
host_user=dev
host_os=Ubuntu 24.04
host_arch=x86_64
host_cpus=8
host_memory=32 GiB
engine=unknown: docker printed nothing
lan_ip=unknown: ip printed nothing usable
wifi=none
REC
STUB
    chmod +x "$scratch/agy-masked-host.sh"

    # Without any ANTIGRAVITY_* variable and non-sandbox hostname -> no terminal sandbox note.
    out=$(cd "$scratch/work" && env -u CODEO_HOST_MODE -u ANTIGRAVITY_AGENT -u ANTIGRAVITY_CONVERSATION_ID \
        -u ANTIGRAVITY_PROJECT_ID -u ANTIGRAVITY_CLI CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/none" \
        CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" \
        CODEO_HOST="$scratch/agy-masked-host.sh" bash "$script" "$scratch/absent")
    ! grep -qF 'restricted agent terminal sandbox' <<<"$out" || fail "unexpected sandbox note without ANTIGRAVITY_*: $out"

    # Arbitrary exported ANTIGRAVITY_* variable (beyond the 4 common names) -> triggers sandbox note just like lib/engine.sh.
    out=$(cd "$scratch/work" && env -u CODEO_HOST_MODE -u ANTIGRAVITY_AGENT -u ANTIGRAVITY_CONVERSATION_ID \
        -u ANTIGRAVITY_PROJECT_ID -u ANTIGRAVITY_CLI ANTIGRAVITY_CUSTOM_SESSION=1 CODEO_NOW="$now_epoch" \
        CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" \
        CODEO_HOST="$scratch/agy-masked-host.sh" bash "$script" "$scratch/absent")
    grep -qF 'restricted agent terminal sandbox' <<<"$out" || fail "sandbox note missing for arbitrary ANTIGRAVITY_* var: $out"
}

invalid_host_mode_is_reported_not_silently_claude() {
    local cg
    cg=$(mkcg); write_record
    live_run "$cg" CODEO_HOST_MODE=bogus
    live_has '| Host mode | ⚠️ invalid CODEO_HOST_MODE (bogus; expected claude or agy) |'
    ! grep -qxF '| Host mode | claude |' <<<"$live" || fail "invalid CODEO_HOST_MODE silently fell back to claude: $live"
}

live_codeo_reads_top_level_version_without_jq() {
    local cg nojq="$scratch/nojq-bin" proot="$scratch/nojq-plugin" t p
    cg=$(mkcg); write_record
    mkdir -p "$nojq" "$proot/scripts" "$proot/lib"
    for t in bash env awk cat grep sed tr head cut date sort mkdir rm git dirname basename mktemp; do
        p=$(PATH="$mirror" command -v "$t" 2>/dev/null) || continue
        ln -sf "$p" "$nojq/$t"
    done
    cp "$repo/scripts/meta.sh" "$proot/scripts/meta.sh"
    cp "$repo/lib/mdcell.sh" "$repo/lib/engine.sh" "$proot/lib/"

    # 1. Minified JSON with a nested "version" AFTER top-level "version" (greedy sed would pick 9.9.9)
    printf '{"name":"codeo","version":"2.4.0","nested":{"version":"9.9.9"}}\n' > "$proot/plugin.json"
    out=$(cd "$scratch/work" && env PATH="$nojq" CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/dockerenv-live" \
        CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" CODEO_CGROUP="$cg" \
        CODEO_OS_RELEASE="$scratch/no-os-release" bash "$proot/scripts/meta.sh" "$record")
    grep -qF '| codeo | 2.4.0 |' <<<"$out" || fail "nojq trailing nested version picked wrong value: $out"

    # 2. Minified JSON with a nested "version" BEFORE top-level "version" and escaped "version" in a string
    printf '{"name":"codeo","nested":{"version":"9.9.9"},"description":"see \\"version\\": \\"8.8.8\\"","version":"2.4.1-dev"}\n' > "$proot/plugin.json"
    out=$(cd "$scratch/work" && env PATH="$nojq" CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/dockerenv-live" \
        CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" CODEO_CGROUP="$cg" \
        CODEO_OS_RELEASE="$scratch/no-os-release" bash "$proot/scripts/meta.sh" "$record")
    grep -qF '| codeo | 2.4.1-dev |' <<<"$out" || fail "nojq leading nested/escaped version picked wrong value: $out"

    # 3. Non-string top-level "version" with nested string "version" -> omits codeo row
    printf '{"name":"codeo","version":123,"nested":{"version":"9.9.9"}}\n' > "$proot/plugin.json"
    out=$(cd "$scratch/work" && env PATH="$nojq" CODEO_NOW="$now_epoch" CODEO_DOCKERENV="$scratch/dockerenv-live" \
        CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" CODEO_CGROUP="$cg" \
        CODEO_OS_RELEASE="$scratch/no-os-release" bash "$proot/scripts/meta.sh" "$record")
    ! grep -qF '| codeo |' <<<"$out" || fail "nojq non-string top-level version should omit row: $out"
}

help_text_matches_options_and_unreadable_record() {
    run -h
    grep -qF -- '--verbose, --full' <<<"$out" || fail "no --verbose, --full option"
    grep -qF 'one line and no live table' <<<"$out" || fail "no unreadable-record wording"
    grep -qF 'CODEO_SERVE_HOME' <<<"$out" || fail "no CODEO_SERVE_HOME"
    grep -qF 'CODEO_OS_RELEASE' <<<"$out" || fail "no CODEO_OS_RELEASE"
}

host_mode_never_runs_when_a_record_exists() {
    write_record
    : > "$scratch/host-calls"
    run "$record"
    [[ ! -s $scratch/host-calls ]] || fail "host script ran with a record: $(cat "$scratch/host-calls")"
    not_has 'This host, now'
    live_run ""
    [[ ! -s $scratch/host-calls ]] || fail "host script ran in a container with a record"
    chmod 000 "$record"
    if [[ $(id -u) != 0 ]]; then
        run "$record"
        [[ ! -s $scratch/host-calls ]] || fail "host script ran for an unreadable record"
    fi
    chmod 600 "$record"
}

container_without_a_record_never_runs_the_script() {
    : > "$scratch/host-calls"
    : > "$scratch/sandbox-mark"
    out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/sandbox-mark" bash "$script" "$scratch/absent")
    has '### This sandbox, now'
    [[ ! -s $scratch/host-calls ]] || fail "host script ran in a sandbox"
    out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/dockerenv-live" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$scratch/absent")
    has '### This container, now'
    [[ ! -s $scratch/host-calls ]] || fail "host script ran in a container"
}

# The host table is render_host_table's output: this pins its header and rows, in order, under ### This host, now.
host_table_has_exactly_the_host_rows() {
    local tbl
    host_run
    tbl=$(sed -n '/^### This host, now$/,$p' <<<"$out" | grep '^|')
    [[ $(cut -d'|' -f2 <<<"$tbl" | tr -d ' ' | paste -sd, -) == 'Fact,---,Hostname,Poolrole,Poolhost,Hostuser,HostOS,Architecture,CPUs,Memory,Engine,LANIP,Wi-Fi' ]] || fail "rows: $tbl"
    [[ $(head -n2 <<<"$tbl") == $'| Fact | Value |\n|---|---|' ]] || fail "header: $tbl"
    [[ $(grep -c '' <<<"$tbl") == 13 ]] || fail "line count: $tbl"
    [[ $(grep -Ec '^\| [^|]* \| [^|]* \||^\|---\|---\|$' <<<"$tbl") == 13 ]] || fail "not two columns: $tbl"
}

# One end-to-end case: the real codeo-host.sh with every seam on scratch or missing paths; only the shape and Pool role.
host_checkout_real_script() {
    mkdir -p "$scratch/real-home"
    out=$(cd "$scratch/work" && env CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" \
        CODEO_HOST="$repo/.devcontainer/codeo-host.sh" CODEO_SERVE_HOME="$scratch/real-home" CODEO_OS_RELEASE="$scratch/none" CODEO_MEMINFO="$scratch/none" CODEO_SYS_NET="$scratch/none" \
        bash "$script" "$scratch/absent")
    has "$host_note"
    has '### This checkout, now'
    has '### This host, now'
    has '| Pool role | none |'
    local f
    for f in 'Host name' 'Pool host' 'Host user' 'Host OS' 'Architecture' 'CPUs' 'Memory' 'Engine' 'LAN IP' 'Wi-Fi'; do
        grep -q "^| $f | " <<<"$out" || fail "no $f row: $out"
    done
    not_has 'Host facts unavailable'
}

cases=(prints_every_fact_and_the_capture_time snapshot_golden_shape pool_rows_of_an_old_record pool_none_is_a_clean_value
    pool_name_is_escaped sandbox_source_says_sandbox captured_shows_its_rounded_age source_labels unknown_fact_prints_its_reason
    late_record_says_captured_after_creation late_record_says_recorded_by timely_record_still_says_created_by
    missing_key_prints_not_recorded no_record_in_a_container_says_created_before
    no_record_in_a_sandbox_names_issue_sandbox no_record_advice_says_where_devcontainer_start_runs no_record_in_a_container_still_names_shell_home_rebuild
    no_record_on_the_host_says_not_a_container works_in_an_empty_directory_with_no_repo
    value_is_printed_verbatim_not_evaluated public_ip_never_appears
    real_capture_round_trips_through_the_display late_record_heading_and_footer_say_after_creation
    crlf_record_prints_clean_values unreadable_record_says_so a_pipe_or_backslash_stays_in_one_cell no_record_cases_print_two_column_tables
    no_record_text_never_claims_a_sandbox_is_not_a_container
    live_table_precedes_the_snapshot runtime_row_reads_os_release memory_limit_and_usage_from_cgroup_v2 memory_max_word_handling memory_limit_from_cgroup_v1
    v1_uncapped_sentinel_shows_no_row non_numeric_limit_shows_no_row cpu_limit_from_cpu_max checkout_and_lock_rows_in_a_clone
    no_checkout_row_outside_a_repository checkout_reads_role_and_branch_outside_home codeo_version_and_pin_row image_freshness_formats_status_and_shortens_sha
    verbose_and_full_show_developer_details_without_secrets sandbox_heading_for_a_sandbox_record
    live_table_after_the_missing_record_hint live_failing_helpers_never_break_the_script
    host_checkout_prints_checkout_then_host_facts host_checkout_without_the_script host_checkout_with_a_silent_script host_checkout_with_a_failing_script
    host_values_are_escaped host_values_escape_backslashes host_checkout_with_an_unwritable_tmpdir host_mode_never_runs_when_a_record_exists container_without_a_record_never_runs_the_script
    host_table_has_exactly_the_host_rows host_checkout_real_script
    host_checkout_passes_the_project_serve_home host_checkout_keeps_a_given_serve_home host_checkout_without_a_codename_passes_nothing
    host_checkout_names_the_sandbox_pointer
    host_mode_and_agy_auth_wiring
    host_checkout_uptime_linux_and_bsd_and_fallback
    core_clis_includes_codeo_and_root_plugin_json_fallback
    git_identity_reports_ssh_and_gpg_signing
    host_checkout_prints_terminal_sandbox_note_when_masked
    host_checkout_antigravity_sandbox_note_matches_engine_vars
    invalid_host_mode_is_reported_not_silently_claude
    live_codeo_reads_top_level_version_without_jq
    help_text_matches_options_and_unreadable_record
    help_exits_zero_and_is_not_a_record bad_option_is_a_usage_error double_dash_ends_options two_paths_are_a_usage_error)
for current in "${cases[@]}"; do "$current"; done

if ((failures)); then echo "$failures failure(s)"; exit 1; fi
echo "all cases passed"
