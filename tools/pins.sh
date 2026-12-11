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
#   pins.sh refresh [--accept-key]
#       Network. Reads every pin from its vendor (the registry digest of the template's ubuntu tag, the Claude Code and agy
#       manifests, the gh keyring), checks all of them first, and only then rewrites the three Dockerfiles. Prints one line
#       per pin: "pins: <NAME> unchanged" or "pins: <NAME> <old> -> <new>" (with "CHANGED under the same version" for a
#       checksum that moved under an unmoved version). A changed gh key set stops with exit 1 and writes nothing unless
#       --accept-key is given. Needs curl, jq, gpg and sha256sum.
#
# PINS_ROOT names the repository root (default: the parent of this script's directory); tests set it to a scratch copy.
# Exit codes: 0 ok, 1 a fault found, 2 a bad call (a "usage: pins.sh ..." line on stderr).
set -euo pipefail

PINS_ROOT=${PINS_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}

readonly PIN_NAMES=(UBUNTU_DIGEST GH_KEY_FINGERPRINTS CLAUDE_VERSION CLAUDE_SHA256_AMD64 CLAUDE_SHA256_ARM64
    AGY_URL_AMD64 AGY_SHA512_AMD64 AGY_URL_ARM64 AGY_SHA512_ARM64)

usage_error() { echo "usage: pins.sh check | refresh [--accept-key]" >&2; exit 2; }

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

# ---- refresh -------------------------------------------------------------------------------------------------------

# NEW holds each pin's fetched value; the fetch_* functions fill it. Each returns 1 after printing one "pins:" line.
declare -A NEW=()
tmp=""

# get <url> [curl args...]: the body on stdout, or a "pins:" line and return 1.
get() {
    local url=$1; shift
    curl -fsSL --max-time 30 "$@" "$url" || { echo "pins: cannot fetch $url"; return 1; }
}

fetch_ubuntu() {
    local line tag token body digest
    line=$(grep -m1 '^FROM ubuntu:' "$PINS_ROOT/$(pin_files | head -n1)" || true)
    tag=${line#FROM ubuntu:}; tag=${tag%%@*}
    [[ -n $line && -n $tag ]] || { echo "pins: no FROM ubuntu:<tag>@ line in the template"; return 1; }
    token=$(get "https://auth.docker.io/token?service=registry.docker.io&scope=repository:library/ubuntu:pull" \
        | jq -r '.token // empty') || { echo "pins: no registry token"; return 1; }
    [[ -n $token ]] || { echo "pins: no registry token"; return 1; }
    body="$tmp/ubuntu-index.json"
    get "https://registry-1.docker.io/v2/library/ubuntu/manifests/$tag" -o "$body" \
        -H "Authorization: Bearer $token" -H "Accept: application/vnd.oci.image.index.v1+json" || return 1
    jq -e '.manifests | type == "array"' "$body" >/dev/null 2>&1 \
        || { echo "pins: ubuntu:$tag is not a multi-architecture index (no .manifests array)"; return 1; }
    digest="sha256:$(sha256sum "$body" | cut -d' ' -f1)"
    pin_ok UBUNTU_DIGEST "$digest" || { echo "pins: bad ubuntu digest [$digest]"; return 1; }
    NEW[UBUNTU_DIGEST]=$digest
}

fetch_claude() {
    local version manifest arch name sum
    version=$(get https://downloads.claude.ai/claude-code-releases/latest) || return 1
    version=${version//[$'\r\n ']/}
    pin_ok CLAUDE_VERSION "$version" || { echo "pins: the latest Claude Code version is not x.y.z: [$version]"; return 1; }
    manifest="$tmp/claude-manifest.json"
    get "https://downloads.claude.ai/claude-code-releases/$version/manifest.json" -o "$manifest" || return 1
    NEW[CLAUDE_VERSION]=$version
    for arch in amd64:linux-x64 arm64:linux-arm64; do
        name=CLAUDE_SHA256_${arch%%:*}; name=${name^^}
        sum=$(jq -r --arg p "${arch#*:}" '.platforms[$p].checksum // empty' "$manifest" 2>/dev/null) || sum=""
        pin_ok "$name" "$sum" || { echo "pins: Claude Code $version has no 64-hex checksum for ${arch#*:}: [$sum]"; return 1; }
        NEW[$name]=$sum
    done
}

fetch_agy() {
    local base=https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests arch up version="" v url sum f
    for arch in amd64 arm64; do
        up=${arch^^}
        f="$tmp/agy-$arch.json"
        get "$base/linux_$arch.json" -o "$f" || return 1
        v=$(jq -r '.version // empty' "$f" 2>/dev/null) || v=""
        url=$(jq -r '.url // empty' "$f" 2>/dev/null) || url=""
        sum=$(jq -r '.sha512 // empty' "$f" 2>/dev/null) || sum=""
        [[ -n $v ]] || { echo "pins: the agy $arch manifest has no version"; return 1; }
        if [[ -z $version ]]; then version=$v
        elif [[ $version != "$v" ]]; then
            echo "pins: the agy manifests disagree on the version: [$version] and [$v]"; return 1
        fi
        pin_ok "AGY_URL_$up" "$url" || { echo "pins: the agy $arch url is not under https://storage.googleapis.com/antigravity-public/: [$url]"; return 1; }
        pin_ok "AGY_SHA512_$up" "$sum" || { echo "pins: the agy $arch sha512 is not 128 hex: [$sum]"; return 1; }
        NEW[AGY_URL_$up]=$url NEW[AGY_SHA512_$up]=$sum
    done
}

fetch_gh_key() {
    local ring="$tmp/gh-keyring.gpg" fps
    get https://cli.github.com/packages/githubcli-archive-keyring.gpg -o "$ring" || return 1
    fps=$(gpg --show-keys --with-colons "$ring" 2>/dev/null | key_fingerprints | LC_ALL=C sort -u | paste -sd,) || fps=""
    pin_ok GH_KEY_FINGERPRINTS "$fps" || { echo "pins: cannot read the gh keyring's fingerprints: [$fps]"; return 1; }
    NEW[GH_KEY_FINGERPRINTS]=$fps
}

# rewrite_pin <NAME> <value>: sets the ARG NAME= line in each of the three files, through a temp file and mv.
rewrite_pin() {
    local name=$1 value=$2 rel file new line
    while IFS= read -r rel; do
        file="$PINS_ROOT/$rel"
        new=$(mktemp "$file.XXXXXX")
        cp -p "$file" "$new"
        while IFS= read -r line || [[ -n $line ]]; do
            if [[ $line == "ARG $name="* ]]; then printf '%s\n' "ARG $name=$value"; else printf '%s\n' "$line"; fi
        done < "$file" > "$new"
        mv "$new" "$file"
    done < <(pin_files)
}

refresh() {
    local accept=0 arg tool missing=() name new note changed=0 template
    for arg in "$@"; do
        if [[ $arg == --accept-key ]]; then accept=1; else usage_error; fi
    done
    for tool in curl jq gpg sha256sum; do command -v "$tool" >/dev/null 2>&1 || missing+=("$tool"); done
    if [[ ${#missing[@]} -gt 0 ]]; then echo "pins: needs ${missing[*]}"; exit 1; fi
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    export GNUPGHOME="$tmp/gnupg"; mkdir -m 700 "$GNUPGHOME"
    template="$PINS_ROOT/$(pin_files | head -n1)"
    [[ -f $template ]] || { echo "pins: $template: file not found"; exit 1; }

    fetch_ubuntu && fetch_claude && fetch_agy && fetch_gh_key || exit 1

    local -A OLD=() LINE=()
    for name in "${PIN_NAMES[@]}"; do
        OLD[$name]=$(pin_value "$template" "$name") || { echo "pins: the template has no single ARG $name= line"; exit 1; }
        new=${NEW[$name]}
        if [[ ${OLD[$name]} == "$new" ]]; then
            LINE[$name]="pins: $name unchanged"
            continue
        fi
        changed=1
        note=""
        case "$name" in
            CLAUDE_SHA256_*) [[ ${OLD[CLAUDE_VERSION]} == "${NEW[CLAUDE_VERSION]}" ]] && note=" CHANGED under the same version" ;;
            AGY_SHA512_*) [[ ${OLD[AGY_URL_${name#AGY_SHA512_}]} == "${NEW[AGY_URL_${name#AGY_SHA512_}]}" ]] \
                && note=" CHANGED under the same version" ;;
        esac
        LINE[$name]="pins: $name ${OLD[$name]} -> $new$note"
    done
    if [[ ${OLD[GH_KEY_FINGERPRINTS]} != "${NEW[GH_KEY_FINGERPRINTS]}" && $accept -eq 0 ]]; then
        echo "${LINE[GH_KEY_FINGERPRINTS]}"
        echo "pins: the gh apt key changed; read it, then run refresh --accept-key"
        exit 1
    fi
    for name in "${PIN_NAMES[@]}"; do echo "${LINE[$name]}"; done
    [[ $changed -eq 0 ]] && return 0
    for name in "${PIN_NAMES[@]}"; do
        [[ ${OLD[$name]} == "${NEW[$name]}" ]] || rewrite_pin "$name" "${NEW[$name]}"
    done
}

main() {
    case "${1:-}" in
        check) [[ $# -eq 1 ]] || usage_error; check || exit 1 ;;
        refresh) shift; refresh "$@" ;;
        *) usage_error ;;
    esac
}

main "$@"
