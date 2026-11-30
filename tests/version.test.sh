#!/usr/bin/env bash
# Exercises lib/version.sh: codeo_version (the plugin's own version, from a scratch plugin root),
# codeo_version_cmp (ordering of X.Y.Z and the "?" for anything else) and codeo_stamps_of (the
# versions stamped into Log lines and a lock's codeo: line).
#
#   version.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
lib="$plugin_root/lib/version.sh"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

failures=()
check() { # name expected actual
    if [[ "$2" != "$3" ]]; then failures+=("$1: expected [$2] got [$3]"); fi
}

# shellcheck source=../lib/version.sh
source "$lib"

# codeo_version
mkdir -p "$scratch/p1/.claude-plugin" "$scratch/p2/.claude-plugin" "$scratch/p3"
printf '{"name":"codeo","version":"2.3.4"}\n' > "$scratch/p1/.claude-plugin/plugin.json"
printf '{"name":"codeo"}\n' > "$scratch/p2/.claude-plugin/plugin.json"
out=$(CODEO_PLUGIN_ROOT="$scratch/p1" codeo_version) && rc=0 || rc=$?
check "version reads plugin.json" "2.3.4" "$out"; check "version rc" "0" "$rc"
out=$(CODEO_PLUGIN_ROOT="$scratch/p2" codeo_version) && rc=0 || rc=$?
check "version missing key prints nothing" "" "$out"; check "version missing key rc" "1" "$rc"
out=$(CODEO_PLUGIN_ROOT="$scratch/p3" codeo_version) && rc=0 || rc=$?
check "version absent file prints nothing" "" "$out"; check "version absent file rc" "1" "$rc"

# codeo_version_cmp
cmp() { codeo_version_cmp "$1" "$2"; }
check "cmp 1.0.9 1.0.13" "-1" "$(cmp 1.0.9 1.0.13)"
check "cmp 1.0.13 1.0.9" "1" "$(cmp 1.0.13 1.0.9)"
check "cmp equal" "0" "$(cmp 1.0.13 1.0.13)"
check "cmp major" "1" "$(cmp 2.0.0 1.99.99)"
check "cmp short" "?" "$(cmp 1.0 1.0.1)"
check "cmp v prefix" "?" "$(cmp v1.0.1 1.0.1)"
check "cmp word" "?" "$(cmp x 1.0.1)"
check "cmp right bad" "?" "$(cmp 1.0.1 1.0.1-rc1)"
check "cmp empty" "?" "$(cmp '' 1.0.1)"

# codeo_stamps_of
stamps() { printf '%s\n' "$1" | codeo_stamps_of; }
check "stamp mid line" "1.0.14" "$(stamps '- 2026-11-30 — did X · cost: codeo 1.0.14 · 3m · model y')"
check "stamp end of line" "1.0.14" "$(stamps '- 2026-11-30 — did X · cost: codeo 1.0.14')"
check "stamp lock line" "1.0.13" "$(stamps 'codeo: 1.0.13')"
check "stamp unavailable" "" "$(stamps '- 2026-11-30 — did X · cost: unavailable')"
check "stamp no cost" "" "$(stamps '- 2026-11-30 — did X')"
check "stamp codeo outside cost" "" "$(stamps '- 2026-11-30 — ran codeo 1.0.2 · cost: unavailable')"
check "stamp mangled" "1.0" "$(stamps '- 2026-11-30 — did X · cost: codeo 1.0 · 3m')"
check "stamp crlf log" "1.0.14" "$(printf -- '- 2026-11-30 — x · cost: codeo 1.0.14 · 3m\r\n' | codeo_stamps_of)"
check "stamp crlf log end" "1.0.14" "$(printf -- '- 2026-11-30 — x · cost: codeo 1.0.14\r\n' | codeo_stamps_of)"
check "stamp crlf lock" "1.0.14" "$(printf 'codeo: 1.0.14\r\n' | codeo_stamps_of)"
check "stamp prose backticked" "" "$(stamps '- 2026-11-30 — docs: describe `cost: codeo <v> · ` in the log')"
check "stamp prose yes" "" "$(stamps '- 2026-11-30 — a · cost: codeo yes')"
check "stamp lock yes" "" "$(stamps 'codeo: yes')"
check "stamp lock placeholder" "" "$(stamps 'codeo: <v>')"
check "stamp lock mangled" "1.0" "$(stamps 'codeo: 1.0')"
check "stamp lock trailing spaces" "1.0.1" "$(stamps 'codeo: 1.0.1  ')"
check "stamp v prefix reported" "v1.0.14" "$(stamps '- 2026-11-30 — a · cost: codeo v1.0.14 · 3m')"
multi=$(printf '%s\n' 'codeo: 1.0.1' '# title' '- 2026-11-30 — a · cost: codeo 1.0.2 · x' '- 2026-11-30 — b · cost: codeo 1.0.3' | codeo_stamps_of)
check "stamp multi" $'1.0.1\n1.0.2\n1.0.3' "$multi"
fence=$'```'
check "stamp fenced lock example" "" "$(printf '%s\n' "$fence" 'codeo: 1.0.14' "$fence" | codeo_stamps_of)"
check "stamp fenced log line" "" "$(printf '%s\n' "$fence"text '- 2026-11-30 — a · cost: codeo 1.0.14 · 3m' "$fence" | codeo_stamps_of)"
check "stamp after closed fence" "1.0.2" "$(printf '%s\n' "$fence" 'codeo: 1.0.9' "$fence" '- 2026-11-30 — a · cost: codeo 1.0.2' | codeo_stamps_of)"
check "stamp before fence" "1.0.1" "$(printf '%s\n' 'codeo: 1.0.1' "$fence" 'codeo: 1.0.9' "$fence" | codeo_stamps_of)"
check "stamp unclosed fence swallows the rest" "" "$(printf '%s\n' "$fence" 'codeo: 1.0.9' | codeo_stamps_of)"
tilde=$'~~~'
check "stamp tilde fence" "" "$(printf '%s\n' "$tilde" 'codeo: 1.0.9' '- 2026-11-30 — a · cost: codeo 1.0.9 · 3m' "$tilde" | codeo_stamps_of)"
check "stamp after tilde fence" "1.0.2" "$(printf '%s\n' "$tilde" 'codeo: 1.0.9' "$tilde" 'codeo: 1.0.2' | codeo_stamps_of)"
check "stamp indented fence" "" "$(printf '%s\n' "  $fence" 'codeo: 1.0.9' '- 2026-11-30 — a · cost: codeo 1.0.9 · 3m' "  $fence" | codeo_stamps_of)"
check "stamp after indented fence" "1.0.2" "$(printf '%s\n' "  $fence" 'codeo: 1.0.9' "  $fence" 'codeo: 1.0.2' | codeo_stamps_of)"
check "stamp four-space indent is not a fence" "1.0.9" "$(printf '%s\n' "    $fence" 'codeo: 1.0.9' | codeo_stamps_of)"
check "stamp fenced crlf" "" "$(printf '%s\r\n' "$fence" 'codeo: 1.0.9' "$fence" | codeo_stamps_of)"

if ((${#failures[@]})); then
    printf 'FAIL %s\n' "${failures[@]}" >&2
    exit 1
fi
echo "all cases passed"
