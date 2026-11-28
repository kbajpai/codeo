# Used by pipefail_hits in tests/readme.test.sh: prints "<line>:<text>" for each statement that ends a pipeline
# in an early-exit consumer (grep with -q, --quiet, --silent, -m or --max-count among its options, or head),
# <line> being the statement's first physical line. POSIX awk only (BSD awk, mawk, gawk).
#
# A physical line ending in a single | is joined with the next. Full-line comments are dropped; single- and
# double-quoted strings and a trailing " #" comment are blanked before the test. A line with an unmatched
# quote is read to its end as a string, so a consumer after it is missed.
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
    if (t[1] == "head") return 1
    if (t[1] != "grep") return 0
    for (k = 2; k <= n; k++) {
        w = t[k]
        if (w ~ /^--(quiet|silent|max-count)/) return 1
        if (w ~ /^-[a-zA-Z0-9]*[qm]/) return 1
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
