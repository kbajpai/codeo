#!/usr/bin/env bash
# Knows which codeo wrote what. Source it; it is safe under `set -euo pipefail` and does nothing at
# source time. A "stamp" is a version a codeo wrote into a file: the `cost: codeo <v>` field of a
# dossier Log line, or a lock's `codeo: <v>` line (written after `host:`).
#
# Functions:
#   codeo_version            print this plugin's version, read from
#                            $CODEO_PLUGIN_ROOT/.claude-plugin/plugin.json (falling back to
#                            $CODEO_PLUGIN_ROOT/plugin.json; the directory above lib/ when
#                            CODEO_PLUGIN_ROOT is unset). Prints nothing and returns 1 when the
#                            file or its version is unreadable.
#   codeo_agy_installed_version [plugins-dir]
#                            print the version of the codeo plugin installed under Antigravity
#                            (<plugins-dir>/codeo/plugin.json, default
#                            ${CODEO_AGY_PLUGINS_DIR:-$HOME/.gemini/config/plugins}/codeo/plugin.json).
#                            Prints nothing and returns 1 when missing or unreadable.
#   codeo_installed_version [plugins-file [project-root]]
#                            print the version of the installed codeo plugin, read from the installed-
#                            plugins file (default: $CODEO_PLUGINS_FILE, else
#                            $CLAUDE_CONFIG_DIR/plugins/installed_plugins.json, else
#                            ~/.claude/plugins/installed_plugins.json). Only keys starting `codeo@`
#                            count. An entry for project-root (default $CODEO_PROJECT_ROOT) wins over a
#                            user entry (one without projectPath); another project's entry is never used.
#                            Prints nothing and returns 1 when the file, a usable entry or its version is
#                            missing or unreadable.
#   codeo_version_cmp A B    print -1, 0 or 1 as A is older than, equal to or newer than B; print ?
#                            when either is not exactly X.Y.Z (digits only), so it cannot be compared.
#   codeo_stamps_of          read the text of ONE dossier file on stdin, print one stamp per line: the
#                            text after ` · cost: codeo ` (up to the next space) in each bullet under the
#                            file's `## Log` heading, up to the next `## ` heading. A Log line without that
#                            field prints nothing; text outside the Log section never counts. The stamp is
#                            the raw text, so a mangled one such as `1.0` is printed for the caller to
#                            report. Lines inside a fenced code block are examples, not stamps. A fence
#                            opens on a line that, after at most three spaces, starts with three or more
#                            backticks or tildes, and closes on a later line that is only that character,
#                            at least as many times as the opener (after at most three spaces); an
#                            unclosed fence hides the rest of that one file, since fence state is local to
#                            each call.
#   codeo_lock_stamp_of      read the text of the lock file on stdin, print the value of its first
#                            `codeo: <v>` line (at column 0). Nothing else counts as a lock stamp.
#   codeo_skew_warn M        read stamp lines on stdin, print one stderr line when the newest is newer than
#                            this plugin or unreadable; silent when this plugin's version is not X.Y.Z.

codeo_version() {
    local root v f
    root=${CODEO_PLUGIN_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
    for f in "$root/.claude-plugin/plugin.json" "$root/plugin.json"; do
        [[ -r "$f" ]] || continue
        v=$(jq -er '.version | select(type == "string" and length > 0)' "$f" 2>/dev/null) || continue
        printf '%s\n' "$v"
        return 0
    done
    return 1
}

codeo_agy_installed_version() {
    local dir=${1:-${CODEO_AGY_PLUGINS_DIR:-${HOME:-}/.gemini/config/plugins}} v
    v=$(jq -er '.version | select(type == "string" and length > 0)' \
        "$dir/codeo/plugin.json" 2>/dev/null) || return 1
    printf '%s\n' "$v"
}

# codeo_installed_version [plugins-file [project-root]]   see the header.
codeo_installed_version() {
    local f=${1:-${CODEO_PLUGINS_FILE:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json}} root=${2:-${CODEO_PROJECT_ROOT:-}}
    jq -er --arg root "$root" '
        [.plugins | to_entries[] | select(.key | startswith("codeo@")) | .value[]? | select(type == "object")
         | select((.version | type) == "string" and (.version | length) > 0)] as $e
        | ([$e[] | select(.projectPath == $root)] + [$e[] | select(has("projectPath") | not)]) | first | .version // empty' "$f" 2>/dev/null || return 1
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

# codeo_stamps_of   read the text of ONE dossier file on stdin, print the stamp of each bullet under its
# `## Log` heading, one per line (see the header). Fence state is local to the call.
codeo_stamps_of() {
    tr -d '\r' | awk '
        function lead(s) { match(s, /^ ? ? ?/); return substr(s, RLENGTH + 1) }
        function run(s, ch,   n) { n = 0; while (substr(s, n + 1, 1) == ch) n++; return n }
        {
            r = lead($0)
            ch = substr(r, 1, 1)
            if (ch == "`" || ch == "~") {
                n = run(r, ch)
                if (fch == "" && n >= 3) { fch = ch; flen = n; next }
                if (fch == ch && n >= flen && substr(r, n + 1) ~ /^ *$/) { fch = ""; flen = 0; next }
            }
            if (fch != "") next
            if ($0 ~ /^## Log[ \t]*$/) { inlog = 1; next }
            if ($0 ~ /^## /) { inlog = 0; next }
            if (inlog) print
        }' | sed -nE 's/^- .* · cost: codeo (v?[0-9][0-9A-Za-z._-]*)( ·.*)?$/\1/p'
}

# codeo_lock_stamp_of   read the text of the lock file on stdin, print the value of its first `codeo: <v>`
# line (at column 0). Nothing else counts as a lock stamp.
codeo_lock_stamp_of() {
    tr -d '\r' | sed -nE 's/^codeo: (v?[0-9][0-9A-Za-z._-]*) *$/\1/p' | sed -n 1p
}

# codeo_skew_warn <M>   read stamp lines on stdin (as codeo_stamps_of prints them, from all of workflow
#                       #M's files), and when the newest is newer than this plugin, or cannot be read as
#                       X.Y.Z, print one line on stderr: `codeo: #<M> was written by codeo <X>, this is
#                       codeo <Y>; its footprint may be read wrongly`. Prints nothing for an older or absent
#                       stamp or when this plugin's own version is not stampable (unreadable or not X.Y.Z).
#                       Always returns 0: it never fails a caller.
codeo_skew_warn() {
    local m=$1 mine stamp newest= c
    if ! codeo_version_stampable; then cat >/dev/null; return 0; fi
    mine=$(codeo_version)
    while IFS= read -r stamp; do
        [[ -n $stamp ]] || continue
        c=$(codeo_version_cmp "$stamp" "$mine")
        if [[ $c == '?' ]]; then newest=$stamp; break; fi
        [[ $c == 1 ]] || continue
        if [[ -z $newest ]] || [[ $(codeo_version_cmp "$stamp" "$newest") == 1 ]]; then newest=$stamp; fi
    done
    [[ -z $newest ]] || echo "codeo: #$m was written by codeo $newest, this is codeo $mine; its footprint may be read wrongly" >&2
    cat >/dev/null
    return 0
}
