# Used by pipefail_hits in tests/readme.test.sh and tests/pipefail-safe.test.sh: prints "<line>:<text>" for each
# statement that ends a pipeline in an early-exit consumer (grep with -q, --quiet, --silent, -m or --max-count
# among its options, head, awk with exit outside END, or sed with a q command), <line> being the statement's
# first physical line. POSIX awk only (BSD awk, mawk, gawk).
#
# Variable only: unset, every early-exit consumer above is reported. -v only=hard narrows it to grep with -q, a
# flag cluster containing q, --quiet or --silent, awk with exit and sed with q; head and grep -m / --max-count are
# then not reported.
#
# A physical line ending in a single | is joined with the next. Full-line comments are dropped; single- and
# double-quoted strings and a trailing " #" comment are blanked before the test.
# Limits: `|&`, `| command grep -q`, `| sudo grep -q` and `xargs`/`egrep`/`fgrep` consumers are missed;
# `grep -e -q x` is flagged although -q is the pattern; lines inside a multi-line quoted string or a heredoc
# body are read as code, so they can be flagged; an unmatched quote hides a later consumer, and an awk or sed program that spans several lines is not read.
# `awk -f`/`sed -f` programs are not read; a quoted string with the text `exit` anywhere outside a one-level
# `END { … }` block flags an `awk` consumer, as a word, in an identifier or in a `/regex/` (`awk '{ n_exit++ }'` and `awk '/exited/'` are flagged) (`BEGIN { exit }` and `-v x=exit` included); `sed` with a delimiter other
# than `/` in `s` or `y` is read as code; the text of a sed `a`, `i` or `c` command is left out of the `q` test; a `}` nested inside an `END` block can leave an `exit` visible.
# Awk string literals are blanked before `exit` and `END` are looked for; sed `s` and `y` are read only at a command start (after `;`, `{`, `}`, `!`, an address or the start), then `/…/` addresses are removed; a `)` after `3q` closes a command substitution.
# A double-quoted `$(…)` is read as a statement of its own up to its matching `)`, so a pipe inside it is checked; backtick substitutions and `$((…))` are not read.
function cut(b, re,    out, lead) {
    out = ""
    while (match(b, re)) {
        lead = substr(b, RSTART, 1)
        out = out substr(b, 1, RSTART - 1) (lead == "s" || lead == "y" ? "" : lead)
        b = substr(b, RSTART + RLENGTH)
    }
    return out b
}
function marks(body,    b) {
    b = " " body
    gsub(/"[^"]*"/, "\"\"", b)
    if (b ~ /exit/) { gsub(/[^A-Za-z0-9_]END[ \t]*\{[^}]*\}/, " ", b); if (b ~ /exit/) return " AWKEXIT_ " }
    b = body
    b = cut(b, "(^|[;{}!0-9$,[:space:]])s/[^/]*/[^/]*/[a-zA-Z]*")
    b = cut(b, "(^|[;{}!0-9$,[:space:]])y/[^/]*/[^/]*/")
    gsub(/\/[^\/]*\//, "", b)
    gsub(/(^|[;{}0-9$,[:space:]])[aic]([ \t\\].*)?$/, "", b)
    if (b ~ /(^|[^A-Za-z0-9_])[0-9$]*[qQ][0-9]*[ \t]*(;|}|$)/) return " SEDQ_ "
    return " "
}
function subend(s, k,    n, depth, iq, c, j2) {
    n = length(s); depth = 1; iq = ""
    for (; k <= n; k++) {
        c = substr(s, k, 1)
        if (iq == "\"" && c == "\\") { k++; continue }
        if (iq == "\"" && c == "$" && substr(s, k + 1, 1) == "(") { j2 = subend(s, k + 2); if (j2 > 0) { k = j2; continue } }
        if (iq != "") { if (c == iq) iq = ""; continue }
        if (c == "'" || c == "\"") { iq = c; continue }
        if (c == "(") depth++
        else if (c == ")" && --depth == 0) return k
    }
    return 0
}
function strip(s,    out, i, c, q, n, body, j, t) {
    out = ""; q = ""; n = length(s); body = ""
    for (i = 1; i <= n; i++) {
        c = substr(s, i, 1)
        if (q != "") {
            if (q == "\"" && c == "\\") { i++; continue }
            if (q == "\"" && c == "$" && substr(s, i + 1, 1) == "(" && substr(s, i + 2, 1) != "(") {
                j = subend(s, i + 2)
                if (j > 0) { out = out marks(body) " "; body = ""; t = strip(substr(s, i + 2, j - i - 2)); subs[++nsub] = t; i = j; continue }
            }
            if (c == q) { q = ""; out = out marks(body); body = ""; continue }
            body = body c
            continue
        }
        if (c == "'" || c == "\"") { q = c; body = ""; continue }
        if (c == "#" && (i == 1 || substr(s, i - 1, 1) ~ /[ \t]/)) break
        out = out c
    }
    return out
}
function early(seg,    t, k, n, w) {
    sub(/^[ \t]+/, "", seg)
    sub(/[;&].*$/, "", seg)
    n = split(seg, t, /[ \t]+/)
    if (t[1] == "head") return only == "hard" ? 0 : 1
    if (t[1] ~ /^[gmn]?awk$/) return seg ~ /AWKEXIT_/
    if (t[1] == "sed") { for (k = 2; k <= n; k++) if (t[k] ~ /^[0-9$]*[qQ][0-9]*\)*$/) return 1; return seg ~ /SEDQ_/ }
    if (t[1] != "grep") return 0
    for (k = 2; k <= n; k++) {
        w = t[k]
        if (w ~ /^--(quiet|silent)/) return 1
        if (only != "hard" && w ~ /^--max-count/) return 1
        if (w ~ /^-[a-zA-Z0-9]*q/) return 1
        if (only != "hard" && w ~ /^-[a-zA-Z0-9]*m/) return 1
    }
    return 0
}
function check(text,    p, n, k) {
    gsub(/\|\|/, "  ", text)
    n = split(text, p, /\|/)
    for (k = 2; k <= n; k++)
        if (early(p[k])) return 1
    return 0
}
function report(text, line,    m, hit) {
    hit = check(text)
    for (m = 1; !hit && m <= nsub; m++) hit = check(subs[m])
    nsub = 0
    if (hit) print line ":" first
}
{
    if (acc == "" && $0 ~ /^[ \t]*#/) next
    if (acc == "") { first = $0; start = NR }
    code = strip($0)
    acc = acc " " code
    if (code ~ /(^|[^|])\|[ \t]*$/) next
    report(acc, start)
    acc = ""
}
END { if (acc != "") report(acc, start) }
