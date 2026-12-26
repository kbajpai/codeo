#!/usr/bin/env bash
# Who is acting. Source it; it defines functions only and prints nothing at source time.
#
# Functions:
#   codeo_is_web_session   exit 0 in a Claude Code on the web session (CLAUDE_CODE_REMOTE=true)
#   codeo_whoami           stdout "<login><TAB><type>" and exit 0 when GET /user answers with type
#                          User, or, in a web session only, when GET /user is refused and
#                          $CODEO_GITHUB_LOGIN is set (type "unverified": it names the actor for display and for the
#                          owner comparison, but lock.sh verify never accepts it without --override).
#                          Otherwise stdout is
#                          empty, one "codeo:" line goes to stderr, and the exit is 1.
#   codeo_owner_of_init F  prints the owner login recorded in dossier file F (last resume line, else Owner row)
#   codeo_owner_date_of_init F  prints the date of the last accepted resume line in F, else nothing

# shellcheck source=markdown.sh
source "$(dirname "${BASH_SOURCE[0]}")/markdown.sh"

codeo_is_web_session() { [[ ${CLAUDE_CODE_REMOTE:-} == true ]]; }

codeo_whoami() {
    local row login type
    if row=$(gh api user -q '[.login,.type]|@tsv' 2>/dev/null); then
        login=${row%%$'\t'*}
        type=${row#*$'\t'}
        if [[ $type != User ]]; then
            echo "codeo: $login is a ${type:-unknown} account, not a person: sign in with your own GitHub login" >&2
            return 1
        fi
        printf '%s\t%s\n' "$login" "$type"
    elif codeo_is_web_session && [[ -n ${CODEO_GITHUB_LOGIN:-} ]]; then
        printf '%s\tunverified\n' "$CODEO_GITHUB_LOGIN"
    else
        echo 'codeo: cannot tell who you are: GET /user was refused, and $CODEO_GITHUB_LOGIN counts only in a hosted web session' >&2
        return 1
    fi
}

# codeo_owner_of_init <init.md path>: prints the owner login of a dossier. The login on the LAST
# "- <date> — resumed: by <login> after " line under `## Log` (or any non-fenced line when the file
# has no `## Log` section) wins, else the "| Owner | <login> |" row of the header table before the
# first `## ` heading (spacing and backticks around the login tolerated), else nothing. Fenced code
# blocks are ignored. Always exits 0.
codeo_owner_of_init() {
    local file=$1 owner
    [[ -f $file ]] || return 0
    owner=$(codeo_md_section_or_all Log < "$file" | sed -n 's/^- [0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\} — resumed: by \([^ ]\{1,\}\) after .*/\1/p' | tail -n1)
    [[ -n $owner ]] || owner=$(codeo_md_preamble < "$file" | sed -n 's/^| *Owner *| *`\{0,1\}\([^ |`]\{1,\}\)`\{0,1\} *|.*/\1/p' | head -n1)
    [[ -z $owner ]] || printf '%s\n' "$owner"
    return 0
}

# codeo_owner_date_of_init <init.md path>: prints the YYYY-MM-DD of the LAST resume line whose login
# is accepted (under `## Log`, ignoring fenced code blocks); nothing when the owner comes from the
# Owner row or there is none. Always exits 0.
codeo_owner_date_of_init() {
    local file=$1
    [[ -f $file ]] || return 0
    codeo_md_section_or_all Log < "$file" | sed -n 's/^- \([0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\}\) — resumed: by [^ ]\{1,\} after .*/\1/p' | tail -n1
    return 0
}
