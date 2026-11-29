# Used by pipefail_hits in tests/readme.test.sh and tests/pipefail-safe.test.sh: prints "<line>:<text>" for each
# statement that ends a pipeline in an early-exit consumer (grep with -q, --quiet, --silent, -m or --max-count
# among its options, or head), <line> being the statement's first physical line. POSIX awk only (BSD awk, mawk, gawk).
#
# Variable only: unset, every early-exit consumer above is reported. -v only=quiet narrows it to grep with -q, a
# flag cluster containing q, --quiet or --silent; head and grep -m / --max-count are then not reported.
#
# A physical line ending in a single | is joined with the next. Full-line comments are dropped; single- and
# double-quoted strings and a trailing " #" comment are blanked before the test.
# Limits: `|&`, `| command grep -q`, `| sudo grep -q` and `xargs`/`egrep`/`fgrep` consumers are missed;
# `grep -e -q x` is flagged although -q is the pattern; lines inside a multi-line quoted string or a heredoc
# body are read as code, so they can be flagged; an unmatched quote hides a later consumer.
function strip(s,    out, i, c, q, n) {
    out = ""; q = ""; n = length(s)
    for (i = 1; i <= n; i++) {
        c = substr(s, i, 1)
        if (q != "") {
            if (q == "\"" && c == "\\") { i++; continue }
            if (c == q) q = ""
            continue
        }
        if (c == "'" || c == "\"") { q = c; out = out " "; continue }
        if (c == "#" && (i == 1 || substr(s, i - 1, 1) ~ /[ \t]/)) break
        out = out c
    }
    return out
}
function early(seg,    t, k, n, w) {
    sub(/^[ \t]+/, "", seg)
    sub(/[;&].*$/, "", seg)
    n = split(seg, t, /[ \t]+/)
    if (t[1] == "head") return only == "quiet" ? 0 : 1
    if (t[1] != "grep") return 0
    for (k = 2; k <= n; k++) {
        w = t[k]
        if (w ~ /^--(quiet|silent)/) return 1
        if (only != "quiet" && w ~ /^--max-count/) return 1
        if (w ~ /^-[a-zA-Z0-9]*q/) return 1
        if (only != "quiet" && w ~ /^-[a-zA-Z0-9]*m/) return 1
    }
    return 0
}
function check(text, line,    p, n, k) {
    gsub(/\|\|/, "  ", text)
    n = split(text, p, /\|/)
    for (k = 2; k <= n; k++)
        if (early(p[k])) { print line ":" first; return }
}
{
    if (acc == "" && $0 ~ /^[ \t]*#/) next
    if (acc == "") { first = $0; start = NR }
    code = strip($0)
    acc = acc " " code
    if (code ~ /(^|[^|])\|[ \t]*$/) next
    check(acc, start)
    acc = ""
}
END { if (acc != "") check(acc, start) }
