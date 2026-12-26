#!/usr/bin/env bash
# Fence-aware Markdown readers shared by dossier parsers (identity.sh, version.sh, claim.sh,
# lock.sh, qc-verdict.sh, base-moved.sh, inflight.sh). Source it; it defines functions only and
# prints nothing at source time. Safe under `set -euo pipefail` and Bash 3.2 / BSD awk.
#
# Fence rules (CommonMark-compatible, per call):
#   - CR (\r) is stripped before parsing.
#   - A fence opens on a line that, after 0-3 leading spaces, starts with 3+ "`" or "~" characters
#     (a backtick fence's info string may not contain "`", so inline ```code``` is not a fence).
#   - A fence closes on a later line that, after 0-3 leading spaces, has only the opening fence
#     character repeated at least as many times as the opener, followed by optional spaces/tabs.
#   - Fence delimiter lines and all lines inside a fence are suppressed. An unclosed fence hides
#     the rest of the input.
#
# Functions:
#   codeo_md_strip_fences            stdin -> non-fenced lines
#   codeo_md_preamble                stdin -> non-fenced lines before the first `## ` heading
#   codeo_md_section <heading>       stdin -> non-fenced lines under the first `## <heading>`
#                                    heading, up to the next `# ` or `## ` heading
#   codeo_md_section_or_all <heading>
#                                    stdin -> like codeo_md_section <heading> when `## <heading>`
#                                    is present outside fences; otherwise all non-fenced lines

codeo_md_strip_fences() {
    tr -d '\r' | awk '
        function lead(s,   i) { i = 0; while (i < 3 && substr(s, i + 1, 1) == " ") i++; return substr(s, i + 1) }
        function run(s, ch,   n) { n = 0; while (substr(s, n + 1, 1) == ch) n++; return n }
        {
            r = lead($0)
            ch = substr(r, 1, 1)
            if (fch == "") {
                if (ch == "`" || ch == "~") {
                    n = run(r, ch)
                    rest = substr(r, n + 1)
                    if (n >= 3 && (ch == "~" || index(rest, "`") == 0)) {
                        fch = ch; flen = n; next
                    }
                }
                print
            } else {
                if (ch == fch) {
                    n = run(r, ch)
                    if (n >= flen && substr(r, n + 1) ~ /^[ \t]*$/) {
                        fch = ""; flen = 0
                    }
                }
            }
        }'
}

codeo_md_preamble() {
    codeo_md_strip_fences | awk '
        /^## / { exit }
        { print }'
}

codeo_md_section() {
    local heading=$1
    codeo_md_strip_fences | awk -v h="$heading" '
        {
            if (in_sec) {
                if ($0 ~ /^##? /) exit
                print
            } else if (substr($0, 1, 3) == "## ") {
                t = substr($0, 4)
                sub(/[ \t]+$/, "", t)
                if (t == h) in_sec = 1
            }
        }'
}

codeo_md_section_or_all() {
    local heading=$1
    codeo_md_strip_fences | awk -v h="$heading" '
        {
            all[++n_all] = $0
            if (done_sec) next
            if (in_sec) {
                if ($0 ~ /^##? /) { in_sec = 0; done_sec = 1; next }
                sec[++n_sec] = $0
            } else if (substr($0, 1, 3) == "## ") {
                t = substr($0, 4)
                sub(/[ \t]+$/, "", t)
                if (t == h) { in_sec = 1; found = 1 }
            }
        }
        END {
            if (found) {
                for (i = 1; i <= n_sec; i++) print sec[i]
            } else {
                for (i = 1; i <= n_all; i++) print all[i]
            }
        }'
}
