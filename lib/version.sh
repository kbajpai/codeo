#!/usr/bin/env bash
# Knows which codeo wrote what. Source it; it is safe under `set -euo pipefail` and does nothing at
# source time. A "stamp" is a version a codeo wrote into a file: the `cost: codeo <v>` field of a
# dossier Log line, or a lock's leading `codeo: <v>` line.
#
# Functions:
#   codeo_version            print this plugin's version, read from
#                            $CODEO_PLUGIN_ROOT/.claude-plugin/plugin.json (the directory above lib/
#                            when CODEO_PLUGIN_ROOT is unset). Prints nothing and returns 1 when the
#                            file or its version is unreadable.
#   codeo_version_cmp A B    print -1, 0 or 1 as A is older than, equal to or newer than B; print ?
#                            when either is not exactly X.Y.Z (digits only), so it cannot be compared.
#   codeo_stamps_of          read stdin, print one stamp per line: the text right after `cost: codeo `
#                            in a Log line (up to the next space), and the text after a `codeo: ` lock
#                            line. A Log line without that field prints nothing. The stamp is the raw
#                            text, so a mangled one such as `1.0` is printed for the caller to report.

codeo_version() {
    local root v
    root=${CODEO_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
    v=$(jq -er '.version | select(type == "string" and length > 0)' \
        "$root/.claude-plugin/plugin.json" 2>/dev/null) || return 1
    printf '%s\n' "$v"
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
    sed -nE \
        -e 's/^codeo: ([^ ]+)[[:space:]]*$/\1/p' \
        -e 's/^- .*cost: codeo ([^ ]+).*$/\1/p; t' \
        -e 's/^- .*cost: codeo ([^ ]+)$/\1/p'
}
