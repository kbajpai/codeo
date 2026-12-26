#!/usr/bin/env bash
# codeo-template: 26
# Records an issue's branch, containers, images, volumes and sandboxes, and their removal, in ONE
# comment on the issue (found by its hidden marker, created once, then edited). Bash 3.2 and
# macOS portable; needs only `gh` (api, --paginate, --jq, -F body=@file, -X PATCH, -X DELETE), `hostname`,
# `date` and coreutils. Never needs jq.
#
#   codeo-track.sh add <N> <kind> <name>
#   codeo-track.sh mark <N> <kind> <name> removed|deleted
#   codeo-track.sh confirm <N> [--yes] [--local <text>]
#   codeo-track.sh holder <N>
#   codeo-track.sh override <N> <owner> <words>
#
# -h or --help prints the help on stdout (exit 0).
# kinds: branch container image volume sandbox worktree.   Exit: add/mark 0 recorded or nothing to do,
# 3 not recorded (one `track:` line printed), 2 usage. confirm: 0 go on, 1 refused (also when the
# tracking comment cannot be read). holder: read-only; prints the Host of the issue's newest container or worktree row
# that is not removed, exit 0, or one `track:` line and exit 3 when there is none or the comment cannot be read.
# override: appends `- <date> — override: <login> over <owner>: "<words>"` below the table (the text outside it is kept);
# the login is `gh api user`'s. Exit 0 recorded, 3 not recorded (login or comment unreadable, write unverified; one `track:`
# line, nothing written), 2 usage: a caller that acts only after it exits 0 must stop on any other status.
# A failed record must never fail a creation: callers ignore the status.
# Seams: CODEO_REPO_URL, CODEO_TRACK_HOST, CODEO_TRACK_NOW, CODEO_TRACK_TTY=1 (read the answer
# of `confirm` from stdin instead of requiring a terminal).
set -uo pipefail

marker='<!-- codeo:tracking -->'
header='| Kind | Name | Host | Status | Created (UTC) | Removed (UTC) |'
separator='|---|---|---|---|---|---|'
nl=$'\n'

# cur_cmd is the command being run, once main has named it; usage prints that command's synopsis.
cur_cmd=

# usage: print the usage (the called command's synopsis, or all three), then the pointer to the help,
# on stderr and exit 2.
usage() {
    {
        case $cur_cmd in
            add) echo 'usage: codeo-track.sh add <N> <kind> <name>' ;;
            mark) echo 'usage: codeo-track.sh mark <N> <kind> <name> removed|deleted' ;;
            confirm) echo 'usage: codeo-track.sh confirm <N> [--yes] [--local <text>]' ;;
            holder) echo 'usage: codeo-track.sh holder <N>' ;;
            override) echo 'usage: codeo-track.sh override <N> <owner> <words>' ;;
            *)
                echo 'usage: codeo-track.sh add <N> <kind> <name>'
                echo '       codeo-track.sh mark <N> <kind> <name> removed|deleted'
                echo '       codeo-track.sh confirm <N> [--yes] [--local <text>]'
                echo '       codeo-track.sh holder <N>'
                echo '       codeo-track.sh override <N> <owner> <words>'
                ;;
        esac
        case $cur_cmd in add | mark | '') echo 'kinds: branch container image volume sandbox worktree' ;; esac
        echo "Try 'codeo-track.sh --help' for more information."
    } >&2
    exit 2
}

# help_text: print the help of the script on stdout.
help_text() {
    cat <<'HELP'
NAME
  codeo-track.sh - record an issue's branches, containers and sandboxes on the issue

SYNOPSIS
  codeo-track.sh add <N> <kind> <name>
  codeo-track.sh mark <N> <kind> <name> removed|deleted
  codeo-track.sh confirm <N> [--yes] [--local <text>]
  codeo-track.sh holder <N>
  codeo-track.sh override <N> <owner> <words>

DESCRIPTION
  Keep one comment on GitHub issue <N>, found by its hidden marker at the start of a comment by the
  repository's owner, a member or a collaborator, and created on first use, that
  lists the issue's branches, containers, images, volumes and sandboxes and when each was removed.
  It needs only gh, hostname, date and coreutils.

  Commands:
    add      add a row for <name> of the given kind, status active, created now; a matching active
             row on this host is left alone
    mark     set the active row of <name> to removed, or to deleted (a branch only); says so on
             stdout when there is no such row
    confirm  list the active containers and sandboxes on record for the issue and ask whether to
             create another; --yes goes on without asking
             and refuse (status 1) when the comment cannot be read; an issue with no comment is fine
    holder   print the host of the issue's container or worktree row that is not removed (the most recently
             created one when there are several); read-only, writes nothing
    override append one line below the table, `- <date> — override: <login> over <owner>: "<words>"`, where
             <login> is the GitHub login `gh api user` answers; the rows and the other text are kept; each call
             adds a line

  kinds: branch, container, image, volume, sandbox, worktree

  A failed record must never fail a creation, so callers ignore the status of add and mark.

  -h or --help among the arguments of a command, before any --, prints this help; after a --, an
  argument that begins with - is a usage error. A bad or missing argument, or an unknown command,
  prints the usage on stderr, exits 2 and changes nothing.
  An option value that is -h or --help is not taken as a value: it prints this help.

OPTIONS
  --yes          (confirm) go on without asking
  --local <text> (confirm) add <text> to the list of what the issue already has on this machine
  --             end of options; an argument after it that begins with - is a usage error
  -h, --help     print this help and exit

EXIT STATUS
  0  add, mark: recorded, or nothing to do; confirm: go on
  1  confirm: refused, not a terminal and no --yes, or the tracking comment cannot be read (no gh,
     a failed read, no recognisable table or a malformed row), whatever --yes and --local say
  2  usage error
  3  add, mark, override: not recorded, with one track: line on stdout (override: also when the GitHub login
     cannot be read or the write cannot be verified, and then nothing is written); holder: no container row that is not
     removed, or the comment cannot be read, with one track: line on stdout

ENVIRONMENT
  CODEO_REPO_URL    the repository whose issue is edited (default: origin of the current directory,
                    else https://github.com/@REPO_SLUG@.git)
  CODEO_TRACK_HOST  the host name written to a row, instead of the pool name in serve.conf (not local), else hostname
  CODEO_SERVE_HOME  where serve.conf is read for the host name when CODEO_TRACK_HOST is unset (default $CODEO_HOME)
  CODEO_HOME        the codeo home (default ~/@CODENAME@)
  CODEO_TRACK_NOW   the time written to a row, instead of the current UTC time
  CODEO_TRACK_TTY   set to 1, confirm reads the answer from stdin instead of requiring a terminal

EXAMPLES
  codeo-track.sh add 42 container @CODENAME@-42
  codeo-track.sh mark 42 container @CODENAME@-42 removed
  codeo-track.sh confirm 42 --yes
  codeo-track.sh holder 42
  codeo-track.sh override 42 alice "alice is out until Monday"
HELP
}

# wants_help <args...>: succeed when -h or --help appears before any --.
wants_help() {
    local a
    for a in "$@"; do
        case $a in
            --) return 1 ;;
            -h | --help) return 0 ;;
        esac
    done
    return 1
}

repo_slug() {
    local url=${CODEO_REPO_URL:-} path
    if [[ -z $url ]] && command -v git >/dev/null 2>&1; then url=$(git -C . remote get-url origin 2>/dev/null) || url=; fi
    [[ -n $url ]] || url=https://github.com/@REPO_SLUG@.git
    case $url in
        https://*|http://*) path=${url#*://}; path=${path#*/} ;;
        git@*:*) path=${url#*:} ;;
        ssh://*) path=${url#*://}; path=${path#*/} ;;
        *) return 1 ;;
    esac
    path=${path%/}
    path=${path%.git}
    case $path in */*) printf '%s\n' "$path" ;; *) return 1 ;; esac
}

now() { if [[ -n ${CODEO_TRACK_NOW:-} ]]; then printf '%s\n' "$CODEO_TRACK_NOW"; else date -u +%Y-%m-%dT%H:%M:%SZ; fi; }
machine_host() { { hostname || uname -n; } 2>/dev/null || true; }
# The service exports CODEO_TRACK_HOST when it starts a container (the pool name serve.conf gives the host, or the
# machine's hostname when that name is local), so a row it wrote names that host; `rm` runs without it. With no
# CODEO_TRACK_HOST the name= line of serve.conf (read with a line loop, never sourced, and only when it is a valid pool
# name other than local: `install` writes local on every machine, so it names none) stands in; else the machine's hostname.
conf_name() {
    local conf="${CODEO_SERVE_HOME:-${CODEO_HOME:-$HOME/@CODENAME@}}/serve.conf" line v=
    [[ -r $conf ]] || return 1
    while IFS= read -r line || [[ -n $line ]]; do
        case $line in name=*) v=${line#name=} ;; esac
    done < "$conf"
    [[ $v =~ ^[a-z][a-z0-9-]{0,23}$ && $v != local ]] || return 1
    printf '%s\n' "$v"
}
this_host() {
    if [[ -n ${CODEO_TRACK_HOST:-} ]]; then printf '%s\n' "$CODEO_TRACK_HOST"
    elif conf_name; then :
    else machine_host; fi
}

tmp_files=()
cleanup() { local f; for f in ${tmp_files[@]+"${tmp_files[@]}"}; do rm -f "$f"; done; }
trap cleanup EXIT
tmp_file=
new_tmp() { tmp_file=$(mktemp "${TMPDIR:-/tmp}/codeo-track.XXXXXX") || return 1; tmp_files+=("$tmp_file"); }

# The scratch file for gh's stderr, made once so gh_call works inside $(...) too.
err_file=
new_tmp 2>/dev/null && err_file=$tmp_file

# gh_call <gh args...>: run gh with its stderr kept in $err_file (cleared on success), so a failure can name its cause.
gh_call() {
    local rc
    gh "$@" 2>"${err_file:-/dev/null}"; rc=$?
    [[ $rc -eq 0 && -n $err_file ]] && : >"$err_file"
    return $rc
}

# redact_credentials: standard input to standard output, each credential replaced by `<redacted>`. The one place the
# rules live; it reads no variable and writes nothing else. The rules run in this order: GitHub token prefixes; the word
# after `Bearer`; everything after an `Authorization` header name (a quote or spaces may come before the colon, a quote
# after it) to the end of the line, a `Bearer`, `Basic` or `token` scheme word kept, except when the name occurs once on
# the line and its tail is three or more lowercase words (prose) whose first is not `bearer`, `basic` or `token`; 20 or
# more token characters after `token` and a space, `=`, `:` or quote that do not start like a path; the rest of a
# `Cookie` or `Set-Cookie` line, which needs a colon (a quote or backslash may come before it) and is redacted to its
# end; the value after `api_key`, `api-key`, `apikey`, `password`, `passwd`, `secret`, `secret_key`, `secret-key`,
# `secret_access_key` or `secret-access-key` (a name that ends in one counts), an optional quote, whitespace, one or more
# of `=` and `:` and an optional `>`, whitespace and an optional quote: up to its closing quote when it opens with one (a
# quote that never closes: to the end of the line; in one level of JSON escaping an escaped quote or backslash inside the
# value does not end it; a single-quoted value may open with `\'`), otherwise up to a space, quote or `&`; the name may be
# followed by a quote of either kind, plain or escaped (`\"`), whatever quotes the value, with one level of JSON escaping; the
# value of `code`, `access_token`, `refresh_token`, `id_token` and `key` in a URL query or fragment; the userinfo of a
# URL, up to the last `@` before the first `/` or, when a `:` comes first, before the next space; 40 or more hex digits.
# Keywords match in any case.
redact_credentials() {
    awk '
        BEGIN { in_pem = 0 }
        {
            line = $0
            if (in_pem) {
                if (match(line, /-----END ([A-Za-z0-9 ]+ )?PRIVATE KEY-----/)) {
                    line = substr(line, RSTART + RLENGTH)
                    in_pem = 0
                    if (line == "" || line == "\r") next
                } else {
                    next
                }
            }
            while (match(line, /-----BEGIN ([A-Za-z0-9 ]+ )?PRIVATE KEY-----/)) {
                pre = substr(line, 1, RSTART - 1)
                rest = substr(line, RSTART + RLENGTH)
                if (match(rest, /-----END ([A-Za-z0-9 ]+ )?PRIVATE KEY-----/)) {
                    line = pre "<redacted>" substr(rest, RSTART + RLENGTH)
                } else {
                    print pre "<redacted>"
                    in_pem = 1
                    next
                }
            }
            print line
        }
    ' | sed -E '
        s/(ghp_|gho_|ghu_|ghs_|ghr_|github_pat_)[A-Za-z0-9_]*/<redacted>/g
        s/(^|[^A-Za-z0-9])(AKIA|ASIA)[0-9A-Z]{16}([^A-Za-z0-9]|$)/\1<redacted>\3/g
        s/(^|[^A-Za-z0-9])(AKIA|ASIA)[0-9A-Z]{16}([^A-Za-z0-9]|$)/\1<redacted>\3/g
        s/(sk_live_|rk_live_)[A-Za-z0-9_]{8,}/<redacted>/g
        s/sk-ant-[A-Za-z0-9_-]{8,}/<redacted>/g
        s/(^|[^A-Za-z0-9_-])sk-(proj-)?[A-Za-z0-9_-]{20,}/\1<redacted>/g
        s/xox[baprs]-[0-9A-Za-z-]{10,}/<redacted>/g
        s/npm_[A-Za-z0-9]{10,}/<redacted>/g
        s/pypi-[A-Za-z0-9_-]{10,}/<redacted>/g
        s/(^|[^A-Za-z0-9_-])eyJ[A-Za-z0-9_-]{6,}\.eyJ[A-Za-z0-9_-]{6,}\.[A-Za-z0-9_=-]{6,}/\1<redacted>/g
        s/([Bb][Ee][Aa][Rr][Ee][Rr]) +[^ ]+/\1 <redacted>/g
        /[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn].*[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]/b header
        /[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn] ?: ?(bearer|basic|token) /b header
        /[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn] ?: ?([a-z]+ +){2,}[a-z]+( \(HTTP [0-9]{3}\))?$/b rest
        :header
        s/([Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]["'"'"']? *: *["'"'"']?)(([Bb][Ee][Aa][Rr][Ee][Rr]|[Bb][Aa][Ss][Ii][Cc]|[Tt][Oo][Kk][Ee][Nn]) +)?[^ ].*/\1\2<redacted>/
        :rest
        s#([Tt][Oo][Kk][Ee][Nn])([ =:"'"'"']+)[A-Za-z0-9_+-][A-Za-z0-9_.~+/=-]{19,}#\1\2<redacted>#g
        s#(^|[^A-Za-z0-9])([Cc][Oo][Oo][Kk][Ii][Ee]\\?["'"'"']? *: *\\?["'"'"']?)[^ ].*#\1\2<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?\\"(\\\\\\"|\\\\\\\\|\\\\[^\\]|\\[^"\\]|[^\\])+\\"#\1\\"<redacted>\\"#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?\\"(\\\\\\"|\\\\\\\\|\\\\[^\\]|\\[^"\\]|[^\\])+$#\1\\"<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?"([^"\\]|\\.)+"#\1"<redacted>"#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?"([^"\\]|\\.)+$#\1"<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?(\\?'"'"')[^'"'"']+'"'"'#\1\5<redacted>'"'"'#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?(\\?'"'"')[^'"'"']+$#\1\5<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)(\\[^"'"'"']|>[^[:space:]"'"'"'&]|[^[:space:]"'"'"'&=:>\\])[^[:space:]"'"'"'&]*#\1<redacted>#g
        s#(([?&#]|\\[Uu]0026|&[Aa][Mm][Pp];|%26)([Cc][Oo][Dd][Ee]|[Aa][Cc][Cc][Ee][Ss][Ss][_-]?[Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-]?[Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-]?[Tt][Oo][Kk][Ee][Nn]|[Kk][Ee][Yy])=)[^& #"'"'"'<>\\]+#\1<redacted>#g
        s#://[^/ ]*(:[^ ]*)?@#://<redacted>@#g
        s/[0-9A-Fa-f]{40,}/<redacted>/g'
}

# gh_cause [write]: print ` (gh: <cause>)` for the last failed gh_call, or nothing. The first line only, one leading
# `gh: ` dropped, a tab counted as a space, other control characters dropped, credentials replaced by
# redact_credentials (the forms are listed there), then at most 200 characters. With `write`, a 403 or 404 adds what a
# fine-grained token needs.
gh_cause() {
    local raw c
    [[ -n $err_file ]] || return 0
    raw=$(head -n 1 "$err_file" 2>/dev/null | tr '\t' ' ' | tr -d '\000-\037')
    raw=${raw#gh: }
    [[ -n $raw ]] || return 0
    c=$(printf '%s' "$raw" | redact_credentials)
    c=${c:0:200}
    if [[ ${1:-} == write && $raw =~ (HTTP\ 40[34]|Resource\ not\ accessible) ]]; then
        c="$c; a fine-grained token needs Issues: Read and write"
    fi
    printf ' (gh: %s)' "$c"
}

trim() { local v=$1; v=${v#"${v%%[![:space:]]*}"}; v=${v%"${v##*[![:space:]]}"}; printf '%s' "$v"; }

# `find_comment <N>` sets cid (empty when none): the oldest comment whose body starts with the marker
# and whose author is the repository's own (OWNER, MEMBER or COLLABORATOR), so a stranger quoting the
# marker is never edited. Returns 1 when gh cannot answer. The selection is gh's built-in --jq.
find_comment() {
    local ids
    command -v gh >/dev/null 2>&1 || return 1
    ids=$(gh_call api --paginate "repos/$slug/issues/$1/comments" \
        --jq ".[] | select((.body | startswith(\"$marker\")) and (.author_association == \"OWNER\" or .author_association == \"MEMBER\" or .author_association == \"COLLABORATOR\")) | .id") || return 1
    cid=${ids%%$'\n'*}
}

read_body() { gh_call api "repos/$slug/issues/comments/$1" --jq .body; }

# parse_body <body>: sets head_text (through the separator), rows[] (kind|name|host|status|created|removed),
# tail_text (after the table). Returns 1 when there is no recognisable table.
rows=()
head_text=; tail_text=; bad_row=
parse_body() {
    local line l state=0 f1 f2 f3 f4 f5 f6 lineno=0 pipes st_ok
    rows=(); head_text=; tail_text=; bad_row=
    while IFS= read -r line || [[ -n $line ]]; do
        lineno=$((lineno + 1))
        l=${line%$'\r'}
        case $state in
            0) head_text="$head_text$line$nl"; [[ $l == "$header" ]] && state=1 ;;
            1) if [[ $l == '|'*---* ]]; then head_text="$head_text$line$nl"; state=2; else return 1; fi ;;
            2) if [[ $l == '|'* ]]; then
                   l=$(trim "$l"); pipes=${l//[!|]/}
                   IFS='|' read -r _ f1 f2 f3 f4 f5 f6 _ <<< "$l"
                   f1=$(trim "$f1"); f4=$(trim "$f4")
                   case $f4 in active|removed|deleted) st_ok=1 ;; *) st_ok=0 ;; esac
                   if [[ $l != *"|" || ${#pipes} -ne 7 || $st_ok -ne 1 ]] || ! valid_kind "$f1"; then
                       bad_row="line $lineno: $l"; return 2
                   fi
                   rows+=("$f1|$(trim "${f2//\`/}")|$(trim "$f3")|$f4|$(trim "$f5")|$(trim "$f6")")
               else tail_text="$tail_text$line$nl"; state=3; fi ;;
            3) tail_text="$tail_text$line$nl" ;;
        esac
    done <<< "$1"
    [[ $state -ge 1 ]] && [[ $state -ge 2 ]]
}

# fmt_row <kind|name|host|status|created|removed> -> markdown row
fmt_row() {
    local k n h s c r out f
    IFS='|' read -r k n h s c r <<< "$1"
    out='|'
    for f in "$k" "\`$n\`" "$h" "$s" "$c" "$r"; do
        if [[ -z $f ]]; then out="$out |"; else out="$out $f |"; fi
    done
    printf '%s\n' "$out"
}

build_table_text() { local r; for r in ${rows[@]+"${rows[@]}"}; do fmt_row "$r"; done; }

# fail_record <message>: one track: line, exit 3
fail_record() { printf 'track: %s\n' "$1"; exit 3; }

# load <N> <manual-hint>: sets slug, cid, rows, head_text, tail_text and loaded_body (the body it read,
# empty when there is no comment yet); exits 3 on trouble.
loaded_body=
load() {
    local n=$1 hint=$2 body
    loaded_body=
    slug=$(repo_slug) || fail_record "cannot read owner/repo from CODEO_REPO_URL; $hint"
    find_comment "$n" || fail_record "could not read the comments of #$n$(gh_cause); $hint"
    if [[ -z $cid ]]; then
        head_text="$marker${nl}Codeo tracking for #$n: branches, containers and their removal.$nl$nl$header$nl$separator$nl"
        tail_text="${nl}Edited by codeo; the table is rewritten, text outside it is kept.$nl"
        rows=()
        return 0
    fi
    body=$(read_body "$cid") || fail_record "could not read tracking comment $cid on #$n$(gh_cause); $hint"
    loaded_body=$body
    parse_body "$body"
    case $? in
        0) ;;
        2) fail_record "tracking comment $cid on #$n has a malformed row ($bad_row) and was left untouched; $hint" ;;
        *) fail_record "tracking comment $cid on #$n has no recognisable table and was left untouched; $hint" ;;
    esac
}

# The effect the caller wants written: eff_cmd (add|mark), eff_kind, eff_name and eff_host (for override:
# eff_line, the line to append, and eff_before, how many such lines the text outside the table held before it). `effect_present` reads the rows[] just parsed and succeeds when it is there: for add an active
# row of that kind, name and host; for mark no active row of that kind and name (on this host unless a
# branch) is left. It is a check of the effect, not of the bytes, so a later writer that merged our row
# keeps it true. `wrote` is 1 once this run has written the comment.
eff_cmd=; eff_kind=; eff_name=; eff_host=
eff_line=; eff_before=0
wrote=0
effect_present() {
    local r k nm h s c found=0 l n=0
    if [[ $eff_cmd == override ]]; then
        while IFS= read -r l || [[ -n $l ]]; do [[ ${l%$'\r'} == "$eff_line" ]] && n=$((n + 1)); done <<< "$tail_text"
        [[ $n -gt $eff_before ]]
        return
    fi
    for r in ${rows[@]+"${rows[@]}"}; do
        IFS='|' read -r k nm h s c _ <<< "$r"
        [[ $k == "$eff_kind" && $nm == "$eff_name" ]] || continue
        case $eff_cmd in
            add) [[ $h == "$eff_host" && $s == active ]] && found=1 ;;
            mark) { [[ $k == branch ]] || [[ $h == "$eff_host" ]]; } && [[ $s == active ]] && found=1 ;;
        esac
    done
    if [[ $eff_cmd == add ]]; then [[ $found -eq 1 ]]; else [[ $found -eq 0 ]]; fi
}

# verify_write <N> <hint>: read the comment again after a PATCH. Succeeds when the effect is there; returns 10
# when another writer's later write erased it (the caller starts again from the fresh body); a failed read
# or an unreadable table ends the run with exit 3.
verify_write() {
    local n=$1 hint=$2 vbody
    vbody=$(read_body "$cid") || fail_record "could not verify tracking comment $cid on #$n after updating it$(gh_cause); $hint"
    parse_body "$vbody" || fail_record "could not verify tracking comment $cid on #$n after updating it; $hint"
    effect_present || return 10
    return 0
}

# save <N> <manual-hint>: POST (no comment yet) or PATCH the rebuilt body. Just before a PATCH the comment
# is read again: when it is no longer the body load read, nothing is written and save returns 10 (the
# caller starts again from the fresh body). After every PATCH the comment is read once more and the
# caller's effect checked; when another writer's write erased it, save returns 10 too. After a POST the
# comments are listed again: when an older tracking comment now exists (two first creations raced), our
# rows are merged into it, the comment just created is deleted, and the merge is verified like any PATCH,
# so the issue keeps one. A created comment that is not recognised is deleted again.
save() {
    local n=$1 hint=$2 f newid r have x body mine=() msg
    new_tmp || fail_record "could not write a temporary file; $hint"
    f=$tmp_file
    { printf '%s' "$head_text"; build_table_text; printf '%s' "$tail_text"; } > "$f"
    if [[ -z $cid ]]; then
        newid=$(gh_call api -X POST "repos/$slug/issues/$n/comments" -F "body=@$f" --jq .id)             || fail_record "could not create the tracking comment on #$n$(gh_cause write); $hint"
        newid=${newid%%$'\n'*}
        find_comment "$n" || fail_record "could not verify the tracking comment on #$n after creating it$(gh_cause); $hint"
        if [[ -z $cid || -z $newid ]]; then
            msg="the created comment ${newid:-(id unknown)} on #$n is not recognised as the tracking comment (marker or author association); $hint"
            if [[ -n $newid ]] && ! gh_call api -X DELETE "repos/$slug/issues/comments/$newid" >/dev/null; then
                msg="$msg; the created comment $newid could not be deleted$(gh_cause write) — delete it by hand"
            fi
            fail_record "$msg"
        fi
        [[ $cid != "$newid" ]] || return 0
        mine=(${rows[@]+"${rows[@]}"})
        body=$(read_body "$cid") || fail_record "could not read tracking comment $cid on #$n$(gh_cause); $hint"
        parse_body "$body" || fail_record "tracking comment $cid on #$n has no recognisable table and was left untouched; $hint"
        for r in ${mine[@]+"${mine[@]}"}; do
            have=0
            for x in ${rows[@]+"${rows[@]}"}; do [[ $x == "$r" ]] && have=1; done
            [[ $have -eq 1 ]] || rows+=("$r")
        done
        { printf '%s' "$head_text"; build_table_text; printf '%s' "$tail_text"; } > "$f"
        gh_call api -X PATCH "repos/$slug/issues/comments/$cid" -F "body=@$f" >/dev/null \
            || fail_record "could not update tracking comment $cid on #$n$(gh_cause write); $hint"
        wrote=1
        gh_call api -X DELETE "repos/$slug/issues/comments/$newid" >/dev/null \
            || fail_record "could not delete the duplicate tracking comment $newid on #$n$(gh_cause write); $hint"
        verify_write "$n" "$hint"
    else
        body=$(read_body "$cid") || fail_record "could not read tracking comment $cid on #$n$(gh_cause); $hint"
        [[ $body == "$loaded_body" ]] || return 10
        gh_call api -X PATCH "repos/$slug/issues/comments/$cid" -F "body=@$f" >/dev/null \
            || fail_record "could not update tracking comment $cid on #$n$(gh_cause write); $hint"
        wrote=1
        verify_write "$n" "$hint"
    fi
}

max_attempts=5

valid_kind() { case $1 in branch|container|image|volume|sandbox|worktree) return 0 ;; *) return 1 ;; esac; }
valid_text() { case $1 in ''|*'|'*|*'`'*|*$'\n'*) return 1 ;; esac; return 0; }
valid_num() { case $1 in ''|*[!0-9]*) return 1 ;; esac; return 0; }

cmd_add() {
    [[ $# -eq 3 ]] || usage
    local n=$1 kind=$2 name=$3 host= created row r k nm h s c hint
    valid_num "$n" && valid_kind "$kind" && valid_text "$name" || usage
    [[ $kind == branch ]] || host=$(this_host)
    created=$(now)
    row="| $kind | \`$name\` | $host | active | $created | |"
    [[ -n $host ]] || row="| $kind | \`$name\` | | active | $created | |"
    hint="add this row by hand: $row"
    eff_cmd=add; eff_kind=$kind; eff_name=$name; eff_host=$host
    local attempt=0 rc dup
    while [[ $attempt -lt $max_attempts ]]; do
        attempt=$((attempt + 1))
        load "$n" "$hint"
        dup=0
        for r in ${rows[@]+"${rows[@]}"}; do
            IFS='|' read -r k nm h s c _ <<< "$r"
            if [[ $k == "$kind" && $nm == "$name" && $h == "$host" && $s == active ]]; then dup=1; fi
        done
        [[ $dup -eq 0 ]] || return 0
        rows+=("$kind|$name|$host|active|$created|")
        save "$n" "$hint"; rc=$?
        [[ $rc -eq 10 ]] || return $rc
    done
    fail_record "tracking comment $cid on #$n kept changing; not recorded; $hint"
}

cmd_mark() {
    [[ $# -eq 4 ]] || usage
    local n=$1 kind=$2 name=$3 status=$4 host mhost removed r k nm h s c changed=0 i=0 hint note
    valid_num "$n" && valid_kind "$kind" && valid_text "$name" || usage
    case $status in
        removed) ;;
        deleted) [[ $kind == branch ]] || usage ;;
        *) usage ;;
    esac
    host=$(this_host); mhost=$(machine_host)
    removed=$(now)
    hint="set $kind \`$name\` to $status ($removed) in the tracking comment by hand"
    local attempt=0 rc
    note="track: no active $kind $name row on $host in #$n's tracking comment; nothing changed"
    eff_cmd=mark; eff_kind=$kind; eff_name=$name; eff_host=$host
    while [[ $attempt -lt $max_attempts ]]; do
        attempt=$((attempt + 1))
        changed=0; i=0
        load "$n" "$hint"
        [[ -n $cid ]] || { printf '%s\n' "$note"; return 0; }
        for r in ${rows[@]+"${rows[@]}"}; do
            IFS='|' read -r k nm h s c _ <<< "$r"
            if [[ $k == "$kind" && $nm == "$name" && $s == active ]] && { [[ $kind == branch ]] || [[ $h == "$host" || $h == "$mhost" ]]; }; then
                rows[$i]="$k|$nm|$h|$status|$c|$removed"
                changed=1
            fi
            i=$((i + 1))
        done
        # After a write of this run, no active row left is the effect already in place: say nothing.
        [[ $changed -eq 1 ]] || { [[ $wrote -eq 1 ]] || printf '%s\n' "$note"; return 0; }
        save "$n" "$hint"; rc=$?
        [[ $rc -eq 10 ]] || return $rc
    done
    fail_record "tracking comment $cid on #$n kept changing; not recorded; $hint"
}

cmd_confirm() {
    [[ $# -ge 1 ]] || usage
    local n=$1 yes=0 local_text= lines= r k nm h s c ans body
    shift
    valid_num "$n" || usage
    while [[ $# -gt 0 ]]; do
        case $1 in
            --yes) yes=1; shift ;;
            --local) [[ $# -ge 2 ]] || usage; local_text=$2; shift 2 ;;
            *) usage ;;
        esac
    done
    slug=; cid=
    if slug=$(repo_slug) && find_comment "$n" && { [[ -z $cid ]] || { body=$(read_body "$cid") && { parse_body "$body"; [[ $? -eq 0 ]]; }; }; }; then
        for r in ${rows[@]+"${rows[@]}"}; do
            IFS='|' read -r k nm h s c _ <<< "$r"
            [[ $s == active && ( $k == container || $k == sandbox || $k == worktree ) ]] || continue
            lines="$lines  - $k \`$nm\` on host ${h:-unknown}, created $c, status $s$nl"
        done
    else
        printf 'track: could not read the tracking comment for #%s%s; not going on\n' "$n" "$(gh_cause)"
        return 1
    fi
    [[ -n $lines || -n $local_text ]] || return 0
    printf 'Issue #%s already has containers on record:\n' "$n"
    [[ -z $lines ]] || printf '%s' "$lines"
    [[ -z $local_text ]] || printf '  - %s\n' "$local_text"
    printf 'A row on another host is not proof the container still exists.\n'
    [[ $yes -eq 1 ]] && return 0
    if [[ -t 0 || ${CODEO_TRACK_TTY:-} == 1 ]]; then
        printf 'Create another? [y/N] '
        ans=
        read -r ans || true
        printf '\n'
        case $ans in y|Y) return 0 ;; *) return 1 ;; esac
    fi
    printf 'track: not a terminal; pass --yes to go on\n'
    return 1
}

# cmd_holder <N>: print the Host of the issue's container row whose status is not removed (deleted is
# a branch-only status); the newest Created (UTC) wins when several are live, the later row on a tie.
# Read-only: it only calls load, which only reads.
cmd_holder() {
    [[ $# -eq 1 ]] || usage
    valid_num "$1" || usage
    local r k nm h s c best= best_c=
    load "$1" "see the tracking comment of #$1 by hand"
    for r in ${rows[@]+"${rows[@]}"}; do
        IFS='|' read -r k nm h s c _ <<< "$r"
        [[ ( $k == container || $k == worktree ) && $s == active ]] || continue
        if [[ -z $best_c || ! $c < $best_c ]]; then best=$h; best_c=$c; fi
    done
    [[ -n $best ]] || fail_record "no container of #$1 that is not removed is on record"
    printf '%s\n' "$best"
}

# cmd_override <N> <owner> <words>: append `- <date> — override: <login> over <owner>: "<words>"` to the text below
# the table, so the engineer's override is on the issue for good. The login is `gh api user`'s; when it cannot be
# read nothing is written. Fails closed (exit 3) when the comment or the login cannot be read or the write is not seen
# again: the caller (the container owner gate) touches nothing on any non-zero status.
cmd_override() {
    [[ $# -eq 3 ]] || usage
    local n=$1 owner=$2 words=$3 login day line hint attempt=0 rc l c=0
    valid_num "$n" || usage
    [[ -n $owner && -n $words && $owner != *$'\n'* && $words != *$'\n'* && $owner != *$'\r'* && $words != *$'\r'* ]] || usage
    command -v gh >/dev/null 2>&1 || fail_record "could not read your GitHub login (gh is not installed); the override was not recorded on #$n"
    login=$(gh_call api user --jq .login) || login=
    login=$(trim "${login%%$'\n'*}")
    [[ -n $login && $login != *' '* ]] || fail_record "could not read your GitHub login (gh api user failed)$(gh_cause); the override was not recorded on #$n"
    day=$(now); day=${day%%T*}
    line="- $day — override: $login over $owner: \"$words\""
    hint="add this line below the table of the tracking comment by hand: $line"
    eff_cmd=override; eff_line=$line
    while [[ $attempt -lt $max_attempts ]]; do
        attempt=$((attempt + 1))
        load "$n" "$hint"
        c=0
        while IFS= read -r l || [[ -n $l ]]; do [[ ${l%$'\r'} == "$line" ]] && c=$((c + 1)); done <<< "$tail_text"
        eff_before=$c
        tail_text="$tail_text$line$nl"
        save "$n" "$hint"; rc=$?
        [[ $rc -eq 10 ]] || return $rc
    done
    fail_record "tracking comment $cid on #$n kept changing; not recorded; $hint"
}

main() {
    [[ $# -ge 1 ]] || usage
    local cmd=$1
    shift
    case $cmd in
        -h | --help)
            [[ $# -eq 0 ]] || usage
            help_text
            exit 0
            ;;
        add | mark | confirm | holder | override) cur_cmd=$cmd ;;
        *) usage ;;
    esac
    # override takes free text (an owner, the engineer's words) that may be -h: its help request is only a
    # first argument, so a value is always recorded and never taken for a request to print the help.
    if [[ $cmd == override ]]; then
        case ${1:-} in -h | --help) help_text; exit 0 ;; esac
    elif wants_help "$@"; then
        help_text
        exit 0
    fi
    # Drop the first --; an argument after it that begins with - is a usage error, since no positional
    # of this script begins with one (--yes and --local are accepted only before any --). The kept
    # arguments are rotated to the end of "$@".
    local n=$# seen= a
    while ((n > 0)); do
        a=$1
        shift
        n=$((n - 1))
        if [[ -z $seen && $a == -- ]]; then
            seen=1
            continue
        fi
        [[ -z $seen || $a != -* ]] || usage
        set -- "$@" "$a"
    done
    case $cmd in
        add) cmd_add "$@" ;;
        mark) cmd_mark "$@" ;;
        confirm) cmd_confirm "$@" ;;
        holder) cmd_holder "$@" ;;
        override) cmd_override "$@" ;;
    esac
}

main "$@"
