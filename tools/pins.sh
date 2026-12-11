#!/usr/bin/env bash
# Checks the pins of the dev container image: the nine ARG lines (the base image digest, the gh key fingerprints, and the
# Claude Code and agy downloads with their checksums) that the three Dockerfiles hold. This repository only, not part of
# the shipped plugin scripts. Run it from any directory; it works at the repository root, or at PINS_ROOT when that is set.
#
#   pins.sh check
#       Read-only. For each of templates/containers/.devcontainer/Dockerfile, .devcontainer/Dockerfile and
#       examples/csharp-angular/.devcontainer/Dockerfile: all nine pins are present once and well formed; the three files
#       agree on every value; the first FROM is "FROM ubuntu:<tag>@${UBUNTU_DIGEST}"; and, outside the toolchain section,
#       no line pipes curl or wget into a shell and every instruction that runs curl or wget also checks what it fetched
#       (sha256sum -c, sha512sum -c or gpg --show-keys). Prints one "pins: <path>: <what is wrong>" line per fault;
#       prints nothing when all is well.
#   pins.sh refresh
#       Not written yet.
#
# PINS_ROOT names the repository root (default: the parent of this script's directory); tests set it to a scratch copy.
# Exit codes: 0 ok, 1 a fault found, 2 a bad call (a "usage: pins.sh ..." line on stderr).
set -euo pipefail

PINS_ROOT=${PINS_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}

readonly PIN_NAMES=(UBUNTU_DIGEST GH_KEY_FINGERPRINTS CLAUDE_VERSION CLAUDE_SHA256_AMD64 CLAUDE_SHA256_ARM64
    AGY_URL_AMD64 AGY_SHA512_AMD64 AGY_URL_ARM64 AGY_SHA512_ARM64)

usage_error() { echo "usage: pins.sh check | refresh" >&2; exit 2; }

# The three Dockerfiles, relative to PINS_ROOT, the template first.
pin_files() {
    printf '%s\n' templates/containers/.devcontainer/Dockerfile .devcontainer/Dockerfile \
        examples/csharp-angular/.devcontainer/Dockerfile
}

# pin_value <file> <NAME>: prints the value of the one "ARG NAME=" line; returns 1 when there are none or more than one.
pin_value() {
    local file=$1 name=$2 lines
    lines=$(grep -E "^ARG ${name}=" "$file" || true)
    [[ -n $lines && $lines != *$'\n'* ]] || return 1
    printf '%s\n' "${lines#ARG "${name}"=}"
}

# pin_ok <NAME> <value>: the format rule for each pin.
pin_ok() {
    local name=$1 value=$2 sorted
    case "$name" in
        UBUNTU_DIGEST) [[ $value =~ ^sha256:[0-9a-f]{64}$ ]] ;;
        GH_KEY_FINGERPRINTS)
            [[ $value =~ ^[0-9A-F]{40}(,[0-9A-F]{40})*$ ]] || return 1
            sorted=$(printf '%s\n' "${value//,/$'\n'}" | LC_ALL=C sort -u | paste -sd,)
            [[ $sorted == "$value" ]] ;;
        CLAUDE_VERSION) [[ $value =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ;;
        CLAUDE_SHA256_*) [[ $value =~ ^[0-9a-f]{64}$ ]] ;;
        AGY_SHA512_*) [[ $value =~ ^[0-9a-f]{128}$ ]] ;;
        AGY_URL_*) [[ $value =~ ^https://storage\.googleapis\.com/antigravity-public/[^[:space:]]+$ ]] ;;
        *) return 1 ;;
    esac
}

# key_fingerprints: reads "gpg --show-keys --with-colons" output on stdin and prints the fingerprint of each primary key,
# not of its subkeys. This awk program is the one the template Dockerfile runs; tests/pins.test.sh compares the two.
key_fingerprints() { awk -F: '$1=="pub"{n=1} $1=="fpr"&&n{print $10;n=0}'; }

faults=0
fault() { echo "pins: $1: $2"; faults=$((faults + 1)); }

# check_instructions <relative path>: the FROM line and the download rules, on the file outside its toolchain section.
check_instructions() {
    local rel=$1 line instr="" start=0 n=0 in_section=0 seen_from=0
    local run_re='(^|[^[:alnum:]_./-])(curl|wget)([^[:alnum:]_.-]|$)' apt_re='(apt-get|apt)[[:space:]]+install[^;&|]*' stripped
    # curl or wget as a command word anywhere, except as a package name in an apt-get install argument list.
    local pipe_re='(curl|wget)[^|]*\|[[:space:]]*(sudo[[:space:]]+)?(ba|da|z)?sh([[:space:];&]|$)'
    flush() {
        [[ -n $instr ]] || return 0
        stripped=$instr
        while [[ $stripped =~ $apt_re ]]; do stripped=${stripped/"${BASH_REMATCH[0]}"/ }; done
        if [[ $stripped =~ $run_re ]]; then
            if [[ $instr =~ $pipe_re ]]; then
                fault "$rel" "line $start pipes curl or wget into a shell"
            fi
            if [[ $instr != *"sha256sum -c"* && $instr != *"sha512sum -c"* && $instr != *"gpg --show-keys"* ]]; then
                fault "$rel" "line $start downloads with curl or wget and the download is not checked (sha256sum -c, sha512sum -c or gpg --show-keys)"
            fi
        fi
        instr=""
    }
    while IFS= read -r line || [[ -n $line ]]; do
        n=$((n + 1))
        if [[ $line == "# ---- Project toolchain"* ]]; then flush; in_section=1; continue; fi
        if [[ $line == "# ---- End project toolchain"* ]]; then in_section=0; continue; fi
        [[ $in_section -eq 0 ]] || continue
        if [[ $seen_from -eq 0 && $line == FROM\ * ]]; then
            seen_from=1
            [[ $line =~ ^FROM\ ubuntu:[^@[:space:]]+@\$\{UBUNTU_DIGEST\}$ ]] \
                || fault "$rel" "line $n: the first FROM must be FROM ubuntu:<tag>@\${UBUNTU_DIGEST}"
        fi
        [[ $line =~ ^[[:space:]]*# ]] && continue
        [[ -n $instr ]] || start=$n
        if [[ $line == *\\ ]]; then
            instr+="${line%\\} "
        else
            instr+="$line"
            flush
        fi
    done < "$PINS_ROOT/$rel"
    flush
    [[ $seen_from -eq 1 ]] || fault "$rel" "no FROM line"
}

check() {
    local rel name value
    local -A seen=() seen_in=()
    while IFS= read -r rel; do
        if [[ ! -f $PINS_ROOT/$rel ]]; then fault "$rel" "file not found"; continue; fi
        for name in "${PIN_NAMES[@]}"; do
            if ! value=$(pin_value "$PINS_ROOT/$rel" "$name"); then
                fault "$rel" "$name: want exactly one ARG $name= line"
                continue
            fi
            if ! pin_ok "$name" "$value"; then
                fault "$rel" "$name: malformed value [$value]"
                continue
            fi
            if [[ -z ${seen[$name]+set} ]]; then
                seen[$name]=$value seen_in[$name]=$rel
            elif [[ ${seen[$name]} != "$value" ]]; then
                fault "$rel" "$name is [$value] but ${seen_in[$name]} has [${seen[$name]}]"
            fi
        done
        check_instructions "$rel"
    done < <(pin_files)
    [[ $faults -eq 0 ]]
}

main() {
    case "${1:-}" in
        check) [[ $# -eq 1 ]] || usage_error; check || exit 1 ;;
        refresh) [[ $# -eq 1 ]] || usage_error; echo "pins: refresh is not written yet"; exit 2 ;;
        *) usage_error ;;
    esac
}

main "$@"
