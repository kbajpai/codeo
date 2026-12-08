#!/usr/bin/env bash
# Adds the "How to start this issue" section to an issue body, and fills in the issue number once
# the issue exists. The section is wrapped in <!-- codeo: how-to-start --> markers so `fill` changes
# it and nothing else, and so `add` is idempotent.
#
#   issue-start.sh add <body-file>
#       Prints the body with the section placed before the first "### Reference" line, or at the end
#       after a blank line. A body that already has the opening marker is printed unchanged.
#   issue-start.sh fill <N> <body-file>
#       Prints the body with "<N>" replaced by N between the markers only.
#
# The section's text is the issue/start-section overlay point when the project sets one, else
# lib/issue-start.md. A broken overlay prints its one "codeo:" line on stderr and the default is used.
#
# Exit codes: 0 done, 1 a fault (one "codeo:" line, e.g. the body has no section to fill),
# 2 a usage error.
set -euo pipefail

# shellcheck source=../lib/env.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"

usage() {
    echo "codeo: usage: issue-start.sh add <body-file> | fill <N> <body-file>" >&2
    exit 2
}

open_marker='<!-- codeo: how-to-start -->'
close_marker='<!-- /codeo: how-to-start -->'

[[ $# -ge 1 ]] || usage
mode=$1
case "$mode" in
    add) [[ $# -eq 2 ]] || usage; body=$2 ;;
    fill)
        [[ $# -eq 3 ]] || usage
        [[ "$2" =~ ^[1-9][0-9]*$ ]] || usage
        number=$2
        body=$3
        ;;
    *) usage ;;
esac
[[ -f "$body" && -r "$body" ]] || codeo_die "$body is not a readable file"

if [[ "$mode" == add ]]; then
    # The overlay is read here, where the text is needed. Exit 3 is "no overlay": use the default.
    rc=0
    errfile=$(mktemp 2>/dev/null) || errfile=
    trap '[[ -z "${errfile:-}" ]] || rm -f "$errfile"' EXIT
    if [[ -n "$errfile" ]]; then
        text=$(bash "$CODEO_PLUGIN_ROOT/scripts/overlay.sh" issue start-section 2>"$errfile") || rc=$?
    else
        # No temp file: let the overlay's own stderr line through directly.
        text=$(bash "$CODEO_PLUGIN_ROOT/scripts/overlay.sh" issue start-section) || rc=$?
    fi
    if [[ "$rc" -ne 0 ]]; then
        [[ "$rc" -eq 3 || -z "$errfile" ]] || cat "$errfile" >&2 || true
        text=$(cat "$CODEO_PLUGIN_ROOT/lib/issue-start.md")
    fi

    # Through ENVIRON, not awk -v: -v interprets backslash escapes in the text.
    TEXT=$text OPEN=$open_marker CLOSE=$close_marker awk '
        BEGIN { open = ENVIRON["OPEN"]; close_ = ENVIRON["CLOSE"] }
        { lines[++n] = $0; sub(/\r$/, "", $0); if ($0 == open) has = 1 }
        function section() {
            print open
            print "### How to start this issue"
            print ""
            print ENVIRON["TEXT"]
            print close_
        }
        END {
            if (has) { for (i = 1; i <= n; i++) print lines[i]; exit }
            ref = 0
            for (i = 1; i <= n; i++) {
                t = lines[i]; sub(/[ \t\r]+$/, "", t)
                if (t == "### Reference") { ref = i; break }
            }
            if (ref) {
                for (i = 1; i < ref; i++) print lines[i]
                section(); print ""
                for (i = ref; i <= n; i++) print lines[i]
            } else {
                for (i = 1; i <= n; i++) print lines[i]
                if (n > 0 && lines[n] !~ /^[ \t\r]*$/) print ""
                section()
            }
        }
    ' "$body"
    exit 0
fi

# fill: output goes to a file first, so a body with no section prints nothing.
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
rc=0
N=$number OPEN=$open_marker CLOSE=$close_marker awk '
    BEGIN { open = ENVIRON["OPEN"]; close_ = ENVIRON["CLOSE"]; n = ENVIRON["N"]; state = 0 }
    {
        line = $0; cmp = $0; sub(/\r$/, "", cmp)
        if (state == 0 && cmp == open) state = 1
        else if (state == 1 && cmp == close_) state = 2
        else if (state == 1) gsub(/<N>/, n, line)
        print line
    }
    END { exit (state == 2 ? 0 : 1) }
' "$body" > "$tmp" || rc=$?
[[ "$rc" -eq 0 ]] || codeo_die "$body has no how-to-start section to fill"
cat "$tmp"
