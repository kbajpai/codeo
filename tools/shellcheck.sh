#!/usr/bin/env bash
# The shellcheck gate for this repository's shipped shell scripts (issue #366). It owns the scope (which
# files) and the flags, so CI, tests/run.sh and a developer all run the same check. Run it from any
# directory; it runs from the repository root so repository-relative paths resolve cleanly. This repository
# only, not part of the shipped plugin scripts.
#
#   tools/shellcheck.sh
#       Runs shellcheck --severity=warning over the scope: every tracked file under scripts/ lib/ hooks/
#       tools/ install.sh .devcontainer/ .sbx/ templates/containers/ whose name ends .sh or whose first
#       line is a bash or sh shebang. Prints shellcheck's findings, one per line, as file:line:col.
#   tools/shellcheck.sh <file>...
#       Runs the same gate over exactly those files.
#   tools/shellcheck.sh --list
#       Prints the scope, one repository-relative path per line, sorted.
#   tools/shellcheck.sh --pin
#       Prints the pinned shellcheck version.
#   tools/shellcheck.sh --check-host
#       Verifies shellcheck is installed on PATH and matches the pinned version (exits 0 on match, 1 otherwise).
#   tools/shellcheck.sh -h | --help
#       Prints this text.
#
# Exit codes: 0 clean, 1 findings, 2 a usage error or shellcheck is not installed (shellcheck's own non-zero
# exit codes, 1 to 4, pass through unchanged).
set -euo pipefail

pin=0.11.0
roots=(scripts lib hooks tools install.sh .devcontainer .sbx templates/containers)

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

usage_text() { sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p;}' "${BASH_SOURCE[0]}"; }
usage_error() { echo "shellcheck.sh: $*" >&2; usage_text >&2; exit 2; }

# scope: the tracked shell files under the roots, sorted.
scope() {
    local f
    git -C "$root" ls-files -- "${roots[@]}" | while IFS= read -r f; do
        if [[ $f == *.sh ]] || grep -qE '^#![[:space:]]*(/[^[:space:]]*/)?(env[[:space:]]+(-S[[:space:]]+)?)?(ba)?sh([[:space:]]|$)' <(head -n 1 -- "$root/$f" 2>/dev/null); then
            printf '%s\n' "$f"
        fi
    done | LC_ALL=C sort
}

case ${1:-} in
    -h | --help) usage_text; exit 0 ;;
    --pin) [[ $# -eq 1 ]] || usage_error "--pin takes no argument"; echo "$pin"; exit 0 ;;
    --check-host)
        [[ $# -eq 1 ]] || usage_error "--check-host takes no argument"
        if ! command -v shellcheck >/dev/null 2>&1; then
            echo "shellcheck is not installed" >&2
            exit 1
        fi
        installed=$(shellcheck --version 2>/dev/null </dev/null | tr -d '\r' | awk '$1 == "version:" { print $2; exit }')
        if [[ $installed != "$pin" ]]; then
            echo "shellcheck ${installed:-unknown} is installed but tools/shellcheck.sh pins $pin" >&2
            exit 1
        fi
        exit 0
        ;;
    --list) [[ $# -eq 1 ]] || usage_error "--list takes no argument"; scope; exit 0 ;;
    -*) usage_error "unknown option $1" ;;
esac

files=()
if [[ $# -gt 0 ]]; then
    # Make each path absolute before changing directory.
    for f in "$@"; do
        [[ -f $f ]] || usage_error "no such file: $f"
        files+=("$(cd "$(dirname "$f")" && pwd)/$(basename "$f")")
    done
else
    while IFS= read -r f; do files+=("$f"); done < <(scope)
    [[ ${#files[@]} -gt 0 ]] || usage_error "the scope is empty"
fi

command -v shellcheck >/dev/null 2>&1 || { echo "shellcheck: not installed" >&2; exit 2; }

cd "$root"
rc=0
shellcheck --severity=warning --format=gcc "${files[@]}" || rc=$?
exit "$rc"
