#!/usr/bin/env bash
# Knows which codeo wrote what. Source it; it is safe under `set -euo pipefail` and does nothing at
# source time. A "stamp" is a version a codeo wrote into a file: the `cost: codeo <v>` field of a
# dossier Log line, or a lock's `codeo: <v>` line (written after `host:`).
#
# Functions:
#   codeo_version            print this plugin's version, read from
#                            $CODEO_PLUGIN_ROOT/.claude-plugin/plugin.json (the directory above lib/
#                            when CODEO_PLUGIN_ROOT is unset). Prints nothing and returns 1 when the
#                            file or its version is unreadable.
#   codeo_version_cmp A B    print -1, 0 or 1 as A is older than, equal to or newer than B; print ?
#                            when either is not exactly X.Y.Z (digits only), so it cannot be compared.
#   codeo_stamps_of          read stdin, print one stamp per line: the text after ` · cost: codeo `
#                            in a Log line, after ` · ` (up to the next space), and the text after a `codeo: ` lock
#                            line. A Log line without that field prints nothing. The stamp is the raw
#                            text, so a mangled one such as `1.0` is printed for the caller to report.
#                            Lines inside a fenced code block (opened and closed by a line that starts, after at
#                            most three spaces, with three backticks or three tildes) are examples, not stamps, and are ignored. A fence
#                            that is never closed swallows the rest of the input: it fails open.

codeo_version() {
    local root v
    root=${CODEO_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
    v=$(jq -er '.version | select(type == "string" and length > 0)' \
        "$root/.claude-plugin/plugin.json" 2>/dev/null) || return 1
    printf '%s\n' "$v"
}

# codeo_version_stampable   succeeds only when codeo_version prints an exact X.Y.Z. A development build
# (1.0.14-dev) is not stampable: it writes no stamp and skips the skew check, since others could not
# read its stamp.
codeo_version_stampable() {
    local v re='^[0-9]+\.[0-9]+\.[0-9]+$'
    v=$(codeo_version) && [[ $v =~ $re ]]
}

codeo_version_cmp() {
    local re='^[0-9]+\.[0-9]+\.[0-9]+$' a b i
    [[ ${1:-} =~ $re && ${2:-} =~ $re ]] || { echo '?'; return 0; }
    IFS=. read -r -a a <<< "$1"
    IFS=. read -r -a b <<< "$2"
    for i in 0 1 2; do
        if ((10#${a[i]} < 10#${b[i]})); then echo -1; return 0; fi
        if ((10#${a[i]} > 10#${b[i]})); then echo 1; return 0; fi
    done
    echo 0
}

codeo_stamps_of() {
    tr -d '\r' | awk '/^ ? ? ?(```|~~~)/ { fenced = !fenced; next } !fenced' | sed -nE \
        -e 's/^codeo: (v?[0-9][0-9A-Za-z._-]*) *$/\1/p' \
        -e 's/^- .* · cost: codeo (v?[0-9][0-9A-Za-z._-]*)( ·.*)?$/\1/p'
}

# codeo_skew_warn <M>   read dossier text on stdin (all of workflow #M's files), and when its newest
#                       stamp is newer than this plugin, or cannot be read as X.Y.Z, print one line on
#                       stderr: `codeo: #<M> was written by codeo <X>, this is codeo <Y>; its footprint
#                       may be read wrongly`. Prints nothing for an older or absent stamp or when this
#                       plugin's own version is unreadable. Always returns 0: it never fails a caller.
codeo_skew_warn() {
    local m=$1 mine stamp newest= c
    mine=$(codeo_version) || { cat >/dev/null; return 0; }
    while IFS= read -r stamp; do
        c=$(codeo_version_cmp "$stamp" "$mine")
        if [[ $c == '?' ]]; then newest=$stamp; break; fi
        [[ $c == 1 ]] || continue
        if [[ -z $newest ]] || [[ $(codeo_version_cmp "$stamp" "$newest") == 1 ]]; then newest=$stamp; fi
    done < <(codeo_stamps_of)
    [[ -z $newest ]] || echo "codeo: #$m was written by codeo $newest, this is codeo $mine; its footprint may be read wrongly" >&2
    return 0
}
