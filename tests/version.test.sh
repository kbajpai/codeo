#!/usr/bin/env bash
# Exercises lib/version.sh: codeo_version (the plugin's own version, from a scratch plugin root),
# codeo_version_cmp (ordering of X.Y.Z and the "?" for anything else), codeo_stamps_of (the Log stamps of one
# dossier file), codeo_lock_stamp_of (a lock's codeo: line), codeo_skew_warn and codeo_installed_version (the installed plugin's
# version from an installed-plugins file).
#
#   version.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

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

# codeo_stamps_of: only the bullets under `## Log`, one file per call
stamps() { printf '%s\n' "$1" | codeo_stamps_of; }
logof() { printf '## Log\n\n%s\n' "$1" | codeo_stamps_of; }
check "stamp mid line" "1.0.14" "$(logof '- 2026-11-30 — did X · cost: codeo 1.0.14 · 3m · model y')"
check "stamp end of line" "1.0.14" "$(logof '- 2026-11-30 — did X · cost: codeo 1.0.14')"
check "stamp unavailable" "" "$(logof '- 2026-11-30 — did X · cost: unavailable')"
check "stamp no cost" "" "$(logof '- 2026-11-30 — did X')"
check "stamp codeo outside cost" "" "$(logof '- 2026-11-30 — ran codeo 1.0.2 · cost: unavailable')"
check "stamp mangled" "1.0" "$(logof '- 2026-11-30 — did X · cost: codeo 1.0 · 3m')"
check "stamp crlf log" "1.0.14" "$(printf '## Log\r\n\r\n- 2026-11-30 — x · cost: codeo 1.0.14 · 3m\r\n' | codeo_stamps_of)"
check "stamp crlf log end" "1.0.14" "$(printf '## Log\r\n- 2026-11-30 — x · cost: codeo 1.0.14\r\n' | codeo_stamps_of)"
check "stamp log heading trailing blanks" "1.0.14" "$(printf '## Log  \n- 2026-11-30 — x · cost: codeo 1.0.14\n' | codeo_stamps_of)"
check "stamp prose backticked" "" "$(logof '- 2026-11-30 — docs: describe `cost: codeo <v> · ` in the log')"
check "stamp prose yes" "" "$(logof '- 2026-11-30 — a · cost: codeo yes')"
check "stamp v prefix reported" "v1.0.14" "$(logof '- 2026-11-30 — a · cost: codeo v1.0.14 · 3m')"
multi=$(printf '%s\n' '# title' '## Log' '- 2026-11-30 — a · cost: codeo 1.0.2 · x' '- 2026-11-30 — b · cost: codeo 1.0.3' | codeo_stamps_of)
check "stamp multi" $'1.0.2\n1.0.3' "$multi"
bullet='- 2026-11-30 — a · cost: codeo 1.0.9 · 3m'
check "stamp bullet under Notes is not read" "" "$(printf '%s\n' '## Notes' "$bullet" | codeo_stamps_of)"
check "stamp bullet before Log is not read" "" "$(printf '%s\n' '# t' "$bullet" '## Log' | codeo_stamps_of)"
check "stamp bullet after the next heading is not read" "1.0.1" "$(printf '%s\n' '## Log' '- 2026-11-30 — a · cost: codeo 1.0.1' '## Outcome' "$bullet" | codeo_stamps_of)"
check "stamp Log heading must be exact" "" "$(printf '%s\n' '## Log book' "$bullet" | codeo_stamps_of)"
check "stamp ### Log is not the section" "" "$(printf '%s\n' '### Log' "$bullet" | codeo_stamps_of)"
check "stamp lock line in dossier text is not read" "" "$(printf '%s\n' 'codeo: 9.9.9' '## Log' 'codeo: 9.9.9' | codeo_stamps_of)"
check "stamp lock line in dossier text is not read (no Log)" "" "$(stamps 'codeo: 9.9.9')"

# codeo_lock_stamp_of
lockstamp() { printf '%s\n' "$1" | codeo_lock_stamp_of; }
check "lock stamp" "1.0.13" "$(lockstamp 'codeo: 1.0.13')"
check "lock stamp crlf" "1.0.14" "$(printf 'codeo: 1.0.14\r\n' | codeo_lock_stamp_of)"
check "lock stamp yes" "" "$(lockstamp 'codeo: yes')"
check "lock stamp placeholder" "" "$(lockstamp 'codeo: <v>')"
check "lock stamp mangled" "1.0" "$(lockstamp 'codeo: 1.0')"
check "lock stamp trailing spaces" "1.0.1" "$(lockstamp 'codeo: 1.0.1  ')"
check "lock stamp ignores a bullet" "" "$(lockstamp '- 2026-11-30 — a · cost: codeo 1.0.9 · 3m')"
check "lock stamp ignores an indented line" "" "$(lockstamp '  codeo: 1.0.9')"
check "lock stamp in a real lock" "1.0.13" "$(printf 'issue:   38\nhost:    local\ncodeo: 1.0.13\nuser:    alice\n' | codeo_lock_stamp_of)"
check "lock stamp is the first one" "1.0.1" "$(printf 'codeo: 1.0.1\ncodeo: 1.0.2\n' | codeo_lock_stamp_of)"

# fences (local to one call)
fence=$'```'
tilde=$'~~~'
fl() { printf '## Log\n'; printf '%s\n' "$@"; }
check "stamp fenced log line" "" "$(fl "$fence"text "$bullet" "$fence" | codeo_stamps_of)"
check "stamp after closed fence" "1.0.2" "$(fl "$fence" "$bullet" "$fence" '- 2026-11-30 — a · cost: codeo 1.0.2' | codeo_stamps_of)"
check "stamp before fence" "1.0.1" "$(fl '- 2026-11-30 — a · cost: codeo 1.0.1' "$fence" "$bullet" "$fence" | codeo_stamps_of)"
check "stamp unclosed fence hides the rest of its call" "" "$(fl "$fence" "$bullet" | codeo_stamps_of)"
check "stamp unclosed fence does not reach the next call" "1.0.2" "$( { fl "$fence" "$bullet" | codeo_stamps_of; fl '- 2026-11-30 — a · cost: codeo 1.0.2' | codeo_stamps_of; } )"
check "stamp tilde fence" "" "$(fl "$tilde" "$bullet" "$tilde" | codeo_stamps_of)"
check "stamp after tilde fence" "1.0.2" "$(fl "$tilde" "$bullet" "$tilde" '- 2026-11-30 — a · cost: codeo 1.0.2' | codeo_stamps_of)"
check "stamp tilde block holding a backtick line is not closed by it" $'1.0.2' "$(fl "$tilde" "$fence" "$bullet" "$tilde" '- 2026-11-30 — a · cost: codeo 1.0.2' | codeo_stamps_of)"
check "stamp backtick block holding a tilde line is not closed by it" $'1.0.2' "$(fl "$fence" "$tilde" "$bullet" "$fence" '- 2026-11-30 — a · cost: codeo 1.0.2' | codeo_stamps_of)"
four='````'
check "stamp four-backtick fence is not closed by three" "1.0.2" "$(fl "$four" "$fence" "$bullet" "$four" '- 2026-11-30 — a · cost: codeo 1.0.2' | codeo_stamps_of)"
check "stamp four-backtick fence closes on five" "1.0.2" "$(fl "$four" "$bullet" '`````' '- 2026-11-30 — a · cost: codeo 1.0.2' | codeo_stamps_of)"
check "stamp closer may not carry text" "" "$(fl "$fence" "$fence"x "$bullet" | codeo_stamps_of)"
check "stamp indented fence" "" "$(fl "  $fence" "$bullet" "  $fence" | codeo_stamps_of)"
check "stamp after indented fence" "1.0.2" "$(fl "  $fence" "$bullet" "  $fence" '- 2026-11-30 — a · cost: codeo 1.0.2' | codeo_stamps_of)"
check "stamp four-space indent is not a fence" "1.0.9" "$(fl "    $fence" "$bullet" | codeo_stamps_of)"
check "stamp fenced crlf" "" "$(printf '## Log\r\n%s\r\n%s\r\n%s\r\n' "$fence" "$bullet" "$fence" | codeo_stamps_of)"

# codeo_installed_version: the installed codeo plugin's version from an installed-plugins file
pf="$scratch/installed.json"
iv() { # json [root]: sets iv_out and iv_rc, stdout and status captured apart
    printf '%s\n' "$1" > "$pf"
    iv_out=$(codeo_installed_version "$pf" "${2:-/proj}") && iv_rc=0 || iv_rc=$?
}
iv '{"plugins":{"codeo@codeo":[{"scope":"user","version":"1.3.0"}]}}'
check "installed user entry" "1.3.0" "$iv_out"; check "installed user entry rc" "0" "$iv_rc"
iv '{"plugins":{"codeo@codeo":[{"scope":"user","version":"1.3.0"},{"scope":"project","projectPath":"/proj","version":"1.4.0"}]}}'
check "installed project entry beats user" "1.4.0" "$iv_out"; check "installed project entry rc" "0" "$iv_rc"
iv '{"plugins":{"codeo@codeo":[{"scope":"user","version":"1.3.0"},{"scope":"project","projectPath":"/other","version":"1.4.0"}]}}'
check "installed other project ignored" "1.3.0" "$iv_out"; check "installed other project rc" "0" "$iv_rc"
iv '{"plugins":{"codeo@codeo":[{"scope":"project","projectPath":"/other","version":"1.4.0"}]}}'
check "installed only other root prints nothing" "" "$iv_out"; check "installed only other root rc" "1" "$iv_rc"
iv '{"plugins":{"codeo-extra@x":[{"scope":"user","version":"9.9.9"}],"superpowers@x":[{"scope":"user","version":"8.8.8"}]}}'
check "installed other keys ignored" "" "$iv_out"; check "installed other keys rc" "1" "$iv_rc"
iv '{"plugins":{"codeo-extra@x":[{"scope":"user","version":"9.9.9"}],"codeo@codeo":[{"scope":"user","version":"1.3.0"}]}}'
check "installed other keys beside codeo" "1.3.0" "$iv_out"; check "installed other keys beside codeo rc" "0" "$iv_rc"
iv '{"plugins":{"codeo@codeo":["str",{"scope":"user","version":"1.3.0"}]}}'
check "installed non-object element beside a valid entry" "1.3.0" "$iv_out"; check "installed non-object element rc" "0" "$iv_rc"
rm -f "$pf"
iv_out=$(codeo_installed_version "$pf" /proj) && iv_rc=0 || iv_rc=$?
check "installed absent file prints nothing" "" "$iv_out"; check "installed absent file rc" "1" "$iv_rc"
for bad in 'not json' '{}' '{"plugins":[]}' \
    '{"plugins":{"codeo@codeo":[{"scope":"user"}]}}' \
    '{"plugins":{"codeo@codeo":[{"scope":"user","version":""}]}}'; do
    iv "$bad"
    check "installed unusable [$bad] prints nothing" "" "$iv_out"; check "installed unusable [$bad] rc" "1" "$iv_rc"
done

if ((${#failures[@]})); then
    printf 'FAIL %s\n' "${failures[@]}" >&2
    exit 1
fi
echo "all cases passed"
