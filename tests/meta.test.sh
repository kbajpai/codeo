#!/usr/bin/env bash
# Exercises scripts/meta.sh: the host record shown as a Markdown table, unknown facts, a late capture, a missing key,
# the two no-record messages, an empty HOME with no repository, verbatim values and no public IP.
# Touches no real HOME, network or container engine.
#
#   meta.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail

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
row() { if [[ ${3:-} == stale ]]; then has "| $1 | $2 | ⚠️ |"; else has "| $1 | $2 | |"; fi; }

prints_every_fact_and_the_capture_time() {
    write_record; run "$record"
    has '| Fact | Value | Likely stale |'
    has '|---|---|---|'
    [[ $(grep '^|' <<<"$out" | sed -n 3p) == '| Captured | 2026-11-28T10:15:30Z | |' ]] || fail "Captured is not the first row: $out"
    row 'Captured' '2026-11-28T10:15:30Z'
    row 'Created by' 'the codeo host command'
    row 'Container' 'codeo-223'
    row 'Image' 'codeo-img:1'
    row 'Host name' "Kunal's Mac"
    row 'Host user' 'dev'
    row 'Host OS' 'macOS 15.1' stale
    row 'Architecture' 'arm64'
    row 'CPUs' '10'
    row 'Memory' '16 GiB'
    row 'Engine' 'Docker Desktop 4.5.0' stale
    row 'LAN IP' '192.168.1.20' stale
    row 'Wi-Fi' 'HomeNet' stale
    if grep -q 'after creation' <<<"$out"; then fail "late line on a timely record"; fi
}

source_labels() {
    write_record
    sed -i 's/^source=.*/source=sandbox/' "$record"; run "$record"; row 'Created by' 'an sbx sandbox'
    sed -i 's/^source=.*/source=dev-container/' "$record"; run "$record"; row 'Created by' 'a VS Code dev container'
}

unknown_fact_prints_its_reason() {
    write_record
    sed -i 's/^wifi=.*/wifi=unknown: no Wi-Fi tool on this host/' "$record"; run "$record"
    row 'Wi-Fi' 'unknown: no Wi-Fi tool on this host' stale
}

stale_column_marks_exactly_four_rows() {
    write_record; run "$record"
    local marked f last; marked=$(grep '^| ' <<<"$out" | grep '⚠️' || true)
    [[ $(grep -c '' <<<"$marked") == 4 ]] || fail "expected 4 marked rows: $marked"
    for f in 'Host OS' 'Engine' 'LAN IP' 'Wi-Fi'; do
        [[ $marked == *"| $f |"* ]] || fail "$f not marked: $marked"
    done
    last=$(tail -n 1 <<<"$out")
    [[ $last == 'This is a snapshot taken when the container was created, not a live reading; ⚠️ marks the facts most likely to have changed since.' ]] || fail "timely note wrong: $last"
    not_has 'Most likely stale'
}

late_record_says_captured_after_creation() {
    write_record
    sed -i 's/^source=.*/&\nafter_creation=yes/' "$record"; run "$record"
    grep -q '^Captured after creation: yes — ' <<<"$out" || fail "no late line: $out"
    local line2 line3 line4 tablelines first
    line2=$(sed -n 2p <<<"$out"); line3=$(sed -n 3p <<<"$out"); line4=$(sed -n 4p <<<"$out"); tablelines=$(grep -c '^| ' <<<"$out")
    [[ -z $line2 ]] || fail "line 2 of a late record is not empty: '$line2'"
    [[ $line3 == 'Captured after creation: yes — '* ]] || fail "line 3 of a late record is: '$line3'"
    [[ -z $line4 ]] || fail "line 4 of a late record is not empty: '$line4'"
    [[ $tablelines -eq 14 ]] || fail "a late record has $tablelines table lines, not 14: $out"
    write_record; run "$record"
    line2=$(sed -n 2p <<<"$out"); first=$(grep -n -m1 '^| ' <<<"$out"); first=${first%%:*}
    [[ -z $line2 ]] || fail "line 2 of a timely record is not empty: '$line2'"
    [[ $first -eq 3 ]] || fail "a timely record's table starts at line $first, not 3: $out"
}

late_record_says_recorded_by() {
    write_record
    sed -i 's/^source=.*/&\nafter_creation=yes/' "$record"; run "$record"
    row 'Recorded by' 'the codeo host command'
    if grep -q '^| Created by |' <<<"$out"; then fail "Created by row on a late record: $out"; fi
    grep -q '^Captured after creation: yes — ' <<<"$out" || fail "late line gone: $out"
}

timely_record_still_says_created_by() {
    write_record; run "$record"
    row 'Created by' 'the codeo host command'
    if grep -q '^| Recorded by |' <<<"$out"; then fail "Recorded by row on a timely record: $out"; fi
    has 'Host that created this container'
    not_has 'Host record, written after'
    grep -q '^This is a snapshot taken when the container was created, not a live reading; ' <<<"$out" || fail "timely note gone: $out"
}

late_record_heading_and_footer_say_after_creation() {
    write_record
    sed -i 's/^source=.*/&\nafter_creation=yes/' "$record"; run "$record"
    has 'Host record, written after this container was created'
    not_has 'Host that created this container'
    local last; last=$(tail -n 1 <<<"$out")
    [[ $last == 'This is a snapshot taken when the record was written, after the container was created, not a live reading; ⚠️ marks the facts most likely to have changed since.' ]] || fail "late note wrong: $last"
}

crlf_record_prints_clean_values() {
    write_record
    sed -i 's/$/\r/' "$record"; run "$record"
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
    run "$scratch/absent"
    local l; l=$(grep '^No host record:' <<<"$out")
    [[ $l == *sandbox* ]] || fail "no sandbox in: $l"
    [[ $l == *'codeo issue <N> --sandbox'* ]] || fail "no --sandbox hint in: $l"
}

missing_key_prints_not_recorded() {
    write_record
    sed -i '/^lan_ip=/d' "$record"; run "$record"
    row 'LAN IP' 'unknown: not recorded' stale
    row 'Wi-Fi' 'HomeNet' stale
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
    row 'Host name' "Kunal's Mac"
    rm -f "$HOME/.codeo-host"
}

value_is_printed_verbatim_not_evaluated() {
    write_record
    grep -v '^host_name=' "$record" > "$record.new"
    printf '%s\n' 'host_name=$(touch '"$scratch"'/pwned) `id` a=b=c \n *' >> "$record.new"
    mv "$record.new" "$record"; run "$record"
    has '| Host name | $(touch '"$scratch"'/pwned) `id` a=b=c \\n * | |'
    [[ ! -e $scratch/pwned ]] || fail "value was evaluated"
}

a_pipe_or_backslash_stays_in_one_cell() {
    write_record
    grep -v '^host_name=' "$record" > "$record.new"
    printf '%s\n' 'host_name=a|b\c' >> "$record.new"
    mv "$record.new" "$record"; run "$record"
    has '| Host name | a\|b\\c | |'
    local got line
    while IFS= read -r line; do
        got=$(sed 's/\\.//g' <<<"$line" | tr -cd '|' | wc -c)
        [[ $got == 4 ]] || fail "table line has $got unescaped pipes, wanted 4: $line"
    done < <(grep '^|' <<<"$out")
    [[ $(grep -c '^|' <<<"$out") == 15 ]] || fail "expected 15 table lines: $out"
}

no_record_cases_print_no_table() {
    : > "$scratch/dockerenv2"; : > "$scratch/mark2"
    run "$scratch/absent"
    [[ $(grep -c '^|' <<<"$out" || true) == 0 ]] || fail "table on the host case"
    out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/dockerenv2" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/no-sandbox-mark" bash "$script" "$scratch/absent")
    [[ $(grep -c '^|' <<<"$out" || true) == 0 ]] || fail "table on the container case"
    out=$(cd "$scratch/work" && CODEO_DOCKERENV="$scratch/none" CODEO_CONTAINERENV="$scratch/none" CODEO_SANDBOX_MARK="$scratch/mark2" bash "$script" "$scratch/absent")
    [[ $(grep -c '^|' <<<"$out" || true) == 0 ]] || fail "table on the sandbox case"
}

public_ip_never_appears() {
    write_record; run "$record"
    if grep -qi 'public' <<<"$out"; then fail "public appears"; fi
}

real_capture_round_trips_through_the_display() {
    local stubs=$scratch/rt/bin sys=$scratch/rt/sys t p n
    mkdir -p "$stubs" "$sys"
    for t in bash env cat grep sed tr head cut date sort mkdir rm; do
        # A fixed list of plain tools, never a host-only sbx, docker or code, so the mirror's copy is the same one.
        p=$(PATH="$mirror" command -v "$t" 2>/dev/null) || continue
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
    row 'Created by' 'the codeo host command'
    row 'Container' 'c'
    row 'Image' 'i:1'
    row 'Host name' "Kunal's Mac"
    row 'Host user' 'dev'
    row 'Host OS' 'macOS 15.1' stale
    row 'Architecture' 'arm64'
    row 'CPUs' '10'
    row 'Memory' '16 GiB'
    row 'Engine' 'Docker Desktop 4.5.0' stale
    row 'LAN IP' '192.168.1.20 (on en0, the default route was not read)' stale
    row 'Wi-Fi' 'HomeNet' stale
    grep -q '^| Captured | 20' <<<"$out" || fail "no Captured time: $out"
    not_has 'unknown: not recorded'
    # The guard can fail: a key meta.sh does not read shows up as not recorded.
    sed 's/^lan_ip=/lan_addr=/' "$scratch/rt/record" > "$scratch/rt/renamed"
    run "$scratch/rt/renamed"
    row 'LAN IP' 'unknown: not recorded' stale
}

help_exits_zero_and_is_not_a_record() {
    local a st
    write_record
    for a in -h --help "$record -h" "$record --help"; do
        st=0
        # shellcheck disable=SC2086
        run $a || st=$?
        [[ $st -eq 0 ]] || fail "$a: status $st"
        grep -qx 'NAME' <<<"$out" || fail "$a: no NAME section"
        not_has '| Captured |'
    done
    run -h
    for a in SYNOPSIS DESCRIPTION OPTIONS 'EXIT STATUS' ENVIRONMENT EXAMPLES; do has "$a"; done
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
    out=$(cd "$scratch/work" && bash "$script" -- -h 2>/dev/null) || st=$?
    [[ $st -eq 2 ]] || fail "-- -h: status $st, want 2"
}

two_paths_are_a_usage_error() {
    local st=0
    write_record
    out=$(cd "$scratch/work" && bash "$script" "$record" "$record" 2>"$scratch/err") || st=$?
    [[ $st -eq 2 ]] || fail "status $st, want 2"
    [[ -z $out ]] || fail "stdout: $out"
    grep -q '^usage: meta.sh' "$scratch/err" || fail "no usage line"
}

cases=(prints_every_fact_and_the_capture_time source_labels unknown_fact_prints_its_reason
    stale_column_marks_exactly_four_rows late_record_says_captured_after_creation
    late_record_says_recorded_by timely_record_still_says_created_by
    missing_key_prints_not_recorded no_record_in_a_container_says_created_before
    no_record_in_a_sandbox_names_issue_sandbox no_record_advice_says_where_devcontainer_start_runs no_record_in_a_container_still_names_shell_home_rebuild
    no_record_on_the_host_says_not_a_container works_in_an_empty_directory_with_no_repo
    value_is_printed_verbatim_not_evaluated public_ip_never_appears
    real_capture_round_trips_through_the_display late_record_heading_and_footer_say_after_creation
    crlf_record_prints_clean_values unreadable_record_says_so a_pipe_or_backslash_stays_in_one_cell no_record_cases_print_no_table
    no_record_text_never_claims_a_sandbox_is_not_a_container
    help_exits_zero_and_is_not_a_record bad_option_is_a_usage_error double_dash_ends_options two_paths_are_a_usage_error)
for current in "${cases[@]}"; do "$current"; done

if ((failures)); then echo "$failures failure(s)"; exit 1; fi
echo "all cases passed"
