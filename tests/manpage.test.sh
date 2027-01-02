#!/usr/bin/env bash
# Guards the codeo(1) man page, .devcontainer/codeo.1 and its template: the page exists with mode 644, names the
# version, has its sections in order and describes every command, flag, variable and exit code the help texts do.
# The page is read as text (roff escapes normalised), not rendered, so no man renderer is needed.
#
#   bash tests/manpage.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$repo/.devcontainer/codeo"
page="$repo/.devcontainer/codeo.1"
tpl="$repo/templates/containers/.devcontainer/codeo.1"
# shellcheck source=fixtures/help-harness.sh
source "$repo/tests/fixtures/help-harness.sh"

commands="home issue shell open list ls rm go done default engine project update serve gate release doctor meta completion help"
sections=$'NAME\nSYNOPSIS\nDESCRIPTION\nCOMMANDS\nOPTIONS\nEXIT STATUS\nENVIRONMENT\nFILES\nEXAMPLES\nSEE ALSO'
case_name=""

fail() { h_fail "$case_name" "$1"; }

# text <page>: the page with roff escapes and font changes removed, as plain text.
text() { sed -e 's/\\-/-/g' -e 's/\\f[BIRP]//g' -e 's/\\&//g' "$1"; }

# flat: stdin on one line with runs of spaces squeezed, so wrapping cannot break a phrase.
flat() { tr '\n' ' ' | tr -s ' '; }

# section <page> <title>: the normalised text of one .SH section.
section() { text "$1" | awk -v t="$2" '/^\.SH /{s=$0; sub(/^\.SH +"?/,"",s); sub(/"$/,"",s); on=(s==t); next} on'; }

# help_of <args...>: the stdout of codeo <args> --help.
help_of() { h_setup; h_run "$script" "$@" --help; printf '%s\n' "$h_out"; }

# in_section <text> <heading>: the lines of a help section.
in_section() { awk -v t="$2" '/^[A-Z][A-Z ]*$/{on=($0==t); next} on' <<<"$1"; }

case_page_exists_and_is_not_executable() {
    local f rel
    for f in "$page" "$tpl"; do
        [[ -f $f ]] || fail "$f: No such file"
        [[ ! -x $f ]] || fail "$f is executable"
        rel=${f#"$repo"/}
        [[ $(git -C "$repo" ls-files -s -- "$rel" | cut -d' ' -f1) == 100644 ]] || fail "$rel is not mode 100644 in git"
    done
}

case_th_names_the_version() {
    local ver f th
    ver=$(sed -n 's/^CODEO_VERSION=//p' "$script" | head -n1)
    for f in "$page" "$tpl"; do
        th=$(grep -m1 '^\.TH ' "$f" || true)
        [[ $th =~ ^\.TH\ CODEO\ 1\ \"[0-9]{4}-[0-9]{2}-[0-9]{2}\"\ \"codeo\ $ver\"\ \"codeo\ manual\"$ ]] || fail "$f: .TH is '$th'"
    done
}

case_sections_in_order() {
    local f got
    for f in "$page" "$tpl"; do
        got=$(sed -n 's/^\.SH  *"\{0,1\}\([^"]*\)"\{0,1\}$/\1/p' "$f")
        [[ $got == "$sections" ]] || fail "$f: sections are $(tr '\n' '|' <<<"$got")"
    done
}

case_every_command_is_described() {
    local overview c listed
    overview=$(help_of)
    listed=$(in_section "$overview" DESCRIPTION | sed -n 's/^    \([a-z]*\)  .*/\1/p' | tr '\n' ' ')
    [[ ${listed% } == "$commands" ]] || fail "overview lists '$listed', the test expects '$commands'"
    for c in $listed; do
        grep -qF "\\fBcodeo $c" "$page" || fail "no \\fBcodeo $c tag"
    done
}

case_every_flag_is_described() {
    local c out flags f opts
    opts=$(section "$page" OPTIONS)
    for c in $commands; do
        out=$(help_of "$c")
        flags=$(in_section "$out" OPTIONS | grep -E '^  -' | sed 's/^ *//;s/  .*//' | grep -oE -- '--?[a-zA-Z][a-zA-Z-]*' | sort -u || true)
        [[ -n $flags ]] || fail "codeo $c: no flag was extracted from its help OPTIONS"
        for f in $flags; do
            grep -qF -- "$f" <<<"$opts" || fail "codeo $c: $f is not in OPTIONS"
        done
    done
    for f in --version -v -h --help --override --cli-only; do
        grep -qF -- "$f" <<<"$opts" || fail "$f is not in OPTIONS"
    done
}

# tag_lines <page> <title>: the normalised tag lines of one .SH section: the line after .TP or .TQ, and each further
# line joined to it by .br.
# A tag line split with \c is joined first.
tag_lines() { section "$1" "$2" | awk '{ while (sub(/\\c$/, "") && (getline more) > 0) $0 = $0 more } /^\.T[PQ]/{tag=1; next} tag==1{print; tag=2; next} tag==2 && /^\.br/{tag=1; next} {tag=0}'; }

case_synopsis_flags_have_one_option_entry() {
    local f flag flags tags n twice line
    for f in "$page" "$tpl"; do
        flags=$(tag_lines "$f" COMMANDS | grep -oE -- '--[a-z][a-z-]*' | sort -u || true)
        [[ -n $flags ]] || fail "$f: no flag on any COMMANDS tag line"
        tags=$(tag_lines "$f" OPTIONS)
        for flag in $flags; do
            n=$(grep -cE -- "(^|[^a-z-])$flag([^a-z-]|\$)" <<<"$tags" || true)
            [[ $n -eq 1 ]] || fail "$f: $flag is on $n OPTIONS tag lines, not 1"
        done
        twice=$(while IFS= read -r line; do grep -oE -- '--[a-z][a-z-]*' <<<"$line" | sort -u || true; done <<<"$tags" | sort | uniq -d | tr '\n' ' ')
        [[ -z $twice ]] || fail "$f: on two OPTIONS tag lines: $twice"
    done
}

case_commands_are_grouped() {
    local f got want
    want=$(printf '%s\n' '.SS Workspaces' home issue go shell open list rm done '.SS Settings' default engine project \
        '.SS Host service and pool' serve '.SS Merge queue' gate '.SS Maintenance' update release doctor meta completion help)
    for f in "$page" "$tpl"; do
        # the .SS titles and, outside .RS, the command of each .TP tag, in page order
        got=$(section "$f" COMMANDS | awk '
            /^\.SS /{t=$0; sub(/^\.SS +"?/,"",t); sub(/"$/,"",t); print ".SS " t; next}
            /^\.RS/{depth++} /^\.RE/{depth--}
            /^\.TP/ && !depth {tag=1; next}
            tag {print ($1=="codeo" ? $2 : $0); tag=0}')
        [[ $got == "$want" ]] || fail "$f: COMMANDS is grouped as $(tr '\n' '|' <<<"$got")"
    done
}

case_help_synopsis_flags_are_in_options() {
    local c out rows flags f
    for c in overview $commands; do
        if [[ $c == overview ]]; then out=$(help_of); else out=$(help_of "$c"); fi
        # one flag per line from the start of each OPTIONS row: "--verbose, --full" gives both, values are dropped
        rows=$(in_section "$out" OPTIONS | grep -E '^  -' | sed 's/^ *//;s/  .*//;s/ <[^>]*>//' | tr ',' '\n' | sed 's/^ *//;s/=.*//' || true)
        flags=$(in_section "$out" SYNOPSIS | grep -oE -- '--[a-z][a-z-]*' | sort -u || true)
        for f in $flags; do
            grep -qxF -- "$f" <<<"$rows" || fail "codeo $c: $f is in SYNOPSIS but starts no OPTIONS row"
        done
    done
}

case_every_variable_is_described() {
    local v
    for v in $(in_section "$(help_of)" ENVIRONMENT | grep -oE '^  CODEO_[A-Z_]+' | tr -d ' ') CODEO_CODE NO_COLOR; do
        grep -qF "$v" <<<"$(section "$page" ENVIRONMENT)" || fail "$v is not in ENVIRONMENT"
    done
}

case_exit_codes_are_described() {
    local n body
    body=$(section "$page" "EXIT STATUS")
    for n in 0 1 2 100 130 143; do
        grep -qE "(^|[^0-9])$n([^0-9]|$)" <<<"$body" || fail "EXIT STATUS lacks $n"
    done
}

case_files_and_lagging_summaries() {
    local f files cmds
    for f in "$page" "$tpl"; do
        files=$(section "$f" FILES | flat)
        for n in serve.conf serve.known_hosts pool.known_hosts docker-config/config.json; do
            grep -qF -- "$n" <<<"$files" || fail "$f: FILES lacks $n"
        done
        cmds=$(section "$f" COMMANDS | flat)
        grep -qF 'config get' <<<"$cmds" || fail "$f: COMMANDS lacks gate config get"
        grep -qF 're-reads its settings' <<<"$cmds" || fail "$f: COMMANDS lacks gate watch settings re-read"
        grep -qF 'recovered from permission denial(s)' <<<"$cmds" || fail "$f: COMMANDS lacks go denial recovery note"
        grep -qF 'volume' <<<"$cmds" || fail "$f: COMMANDS lacks list volume kind"
    done
}

case_files_names_the_privileged_opt_in() {
    local f
    for f in "$page" "$tpl"; do
        grep -qF -- 'codeo/privileged.json' <<<"$(section "$f" FILES | flat)" || fail "$f: FILES lacks privileged.json"
    done
}

case_template_matches_the_live_page() {
    (cd "$repo" && bash scripts/containers.sh --check >"$h_scratch/check.out" 2>&1) || { cat "$h_scratch/check.out" >&2; fail "containers.sh --check failed"; }
    grep -qxF 'containers: ok .devcontainer/codeo.1' "$h_scratch/check.out" || fail "no 'containers: ok .devcontainer/codeo.1' line"
}

case_no_placeholder_survives_a_render() {
    local n rendered
    grep -q '@CODENAME@' "$tpl" || fail "the template page has no @CODENAME@ placeholder"
    rendered=$(CODENAME=acme REPO_SLUG=acme/shop BASE_BRANCH=trunk perl -pe 's/\@CODENAME\@/$ENV{CODENAME}/g; s/\@REPO_SLUG\@/$ENV{REPO_SLUG}/g; s/\@BASE_BRANCH\@/$ENV{BASE_BRANCH}/g' "$tpl")
    n=$(grep -c '@[A-Z_]*@' <<<"$rendered" || true)
    [[ $n -eq 0 ]] || fail "$n placeholder line(s) survive a render"
    local plain
    plain=$(sed 's/\\-/-/g' <<<"$rendered")
    grep -qF '~/acme' <<<"$plain" || fail "a render with codename acme has no ~/acme"
    ! grep -qF '~/codeo' <<<"$plain" || fail "a render with codename acme still names ~/codeo"
    ! grep -qF 'codeo-home' <<<"$plain" || fail "a render with codename acme still names codeo-home"
    ! grep -q 'kbajpai\|codeo-[0-9<]' <<<"$(sed 's/\\-/-/g' "$tpl")" || fail "the template names codeo's own repository or containers"
    for f in "$page" "$tpl"; do
        see_also=$(section "$f" "SEE ALSO")
        ! grep -q quickstart <<<"$see_also" || fail "$f: SEE ALSO names the quickstart, which an adopter does not have"
    done
}

# render_page <page>: renders the page with the best renderer on PATH. Returns 0 when it renders cleanly (or prints
# "skip: no man renderer"), 1 with the reason in render_msg. A bare man is not a renderer: Ubuntu's minimised image
# ships a man that only prints a notice.
render_page() {
    local err
    render_msg=""
    if command -v mandoc >/dev/null; then
        err=$(mandoc -T utf8 -W warning "$1" 2>&1 >/dev/null) || { render_msg="mandoc failed: $err"; return 1; }
        [[ -z $err ]] || { render_msg="mandoc warns: $err"; return 1; }
    elif [[ -n "${CI:-}" ]]; then
        render_msg="mandoc is not installed in CI"
        return 1
    elif command -v man >/dev/null && command -v nroff >/dev/null; then
        err=$(man -l "$1" 2>&1 >/dev/null) || { render_msg="man -l failed: $err"; return 1; }
        if grep -qi warning <<<"$err"; then render_msg="man warns: $err"; return 1; fi
    else
        echo "skip: no man renderer"
    fi
}

# empty_paragraphs <file>: one "FILE:LINE: empty .PP before .TP" line for each paragraph macro (.PP .LP .P alone on its
# line) that is directly followed, past comment lines, by a block macro, or by the end of the file. Needs no renderer.
empty_paragraphs() {
    awk -v f="$1" '
        /^\.\\"/ { next }
        pend && /^\.(SH|SS|PP|LP|P|TP|IP|HP|TH)([ \t]|$)/ { printf "%s:%d: empty %s before %s\n", f, pend, pm, $1 }
        /^\.(PP|LP|P)[ \t]*$/ { pend = FNR; pm = $1; next }
        { pend = 0 }
        END { if (pend) printf "%s:%d: empty %s at end of file\n", f, pend, pm }
    ' "$1"
}

case_no_empty_paragraph_macro() {
    local f out n probe="$h_scratch/empty-pp.1"
    for f in "$page" "$tpl"; do
        out=$(empty_paragraphs "$f")
        [[ -z $out ]] || fail "$out"
    done
    printf '.SH A\n.PP\n.TP\nx\n' >"$probe"
    n=$(empty_paragraphs "$probe" | wc -l); n=${n//[[:space:]]/}
    [[ $n -eq 1 ]] || fail "empty_paragraphs: .PP then .TP gave $n lines, not 1"
    printf '.SH A\n.PP\n.B x\n' >"$probe"
    n=$(empty_paragraphs "$probe" | wc -l); n=${n//[[:space:]]/}
    [[ $n -eq 0 ]] || fail "empty_paragraphs: .PP then .B x gave $n lines, not 0"
    printf '.SH A\ntext\n.PP\n' >"$probe"
    n=$(empty_paragraphs "$probe" | wc -l); n=${n//[[:space:]]/}
    [[ $n -eq 1 ]] || fail "empty_paragraphs: .PP as the last line gave $n lines, not 1"
    printf '.SH A\n.PP\n.\\" note\n.SH B\n' >"$probe"
    n=$(empty_paragraphs "$probe" | wc -l); n=${n//[[:space:]]/}
    [[ $n -eq 1 ]] || fail "empty_paragraphs: .PP, a comment, then .SH gave $n lines, not 1"
}

case_renders_when_a_renderer_exists() {
    render_page "$page" || fail "$page: $render_msg"
    CODENAME=acme REPO_SLUG=acme/shop BASE_BRANCH=trunk perl -pe 's/\@CODENAME\@/$ENV{CODENAME}/g; s/\@REPO_SLUG\@/$ENV{REPO_SLUG}/g; s/\@BASE_BRANCH\@/$ENV{BASE_BRANCH}/g' "$tpl" >"$h_scratch/codeo-tpl.1"
    render_page "$h_scratch/codeo-tpl.1" || fail "$tpl (rendered): $render_msg"
}

case_the_render_check_judges_mandoc_by_exit_and_stderr() {
    local bin="$h_scratch/fakebin" saved=$PATH
    mkdir -p "$bin"
    printf '#!/bin/sh\nexit 0\n' >"$bin/mandoc"
    chmod +x "$bin/mandoc"
    PATH="$bin:$saved"
    render_page "$page" || { PATH=$saved; fail "a silent mandoc exit 0 was judged a failure: $render_msg"; }
    printf '#!/bin/sh\necho "mandoc: x.1:3:1: WARNING: bad" >&2\nexit 0\n' >"$bin/mandoc"
    if render_page "$page"; then PATH=$saved; fail "a mandoc warning on stderr with exit 0 passed"; fi
    printf '#!/bin/sh\nexit 1\n' >"$bin/mandoc"
    if render_page "$page"; then PATH=$saved; fail "a mandoc exit 1 passed"; fi
    PATH=$saved
}

case_the_dev_image_has_a_renderer() {
    local dockerfile="$repo/.devcontainer/Dockerfile" tdocker="$repo/templates/containers/.devcontainer/Dockerfile"
    grep -Eq '^[[:space:]]+(.* )?mandoc( .*)?\\$' "$dockerfile" || fail "$dockerfile: mandoc is not on an apt-get install continuation line"
    if grep -qw mandoc "$tdocker"; then fail "$tdocker mentions mandoc"; fi
}

case_update_entry_describes_release_tags_and_check() {
    local f entry exit_text w
    for f in "$page" "$tpl"; do
        entry=$(section "$f" COMMANDS | awk '/^codeo update/{on=1; next} /^codeo help/{on=0} on')
        exit_text=$(section "$f" "EXIT STATUS")
        for w in --check --dry-run --version --quiet --color SHA256SUMS NO_COLOR; do
            grep -qF -- "$w" <<<"$entry" || fail "$f: the update entry does not name $w"
        done
        grep -qE '(^|[^0-9])100([^0-9]|$)' <<<"$exit_text" || fail "$f: EXIT STATUS does not list 100"
    done
}

case_environment_gives_the_branch_condition_for_the_local_checkout() {
    local f env_page
    for f in "$page" "$tpl"; do
        env_page=$(section "$f" ENVIRONMENT | flat)
        grep -qF -- 'on the base branch for' <<<"$env_page" || fail "$f: ENVIRONMENT lacks 'on the base branch for'"
        grep -qF -- "on the issue's branch for" <<<"$env_page" || fail "$f: ENVIRONMENT lacks 'on the issue's branch for'"
    done
}

case_cannot_tell_list_matches_the_code() {
    local f entry c
    for f in "$page" "$tpl"; do
        entry=$(awk '/^\.SH /{env=($0 ~ /ENVIRONMENT/)} env && /^\.B CODEO_OWNER/{on=1; next} /^\.TP/{on=0} on' "$f" | flat) # raw roff: the tokens are \fB..\fR
        [[ -n $entry ]] || fail "$f: no CODEO_OWNER entry in ENVIRONMENT"
        for c in open list rm shell home issue "serve install" "serve check" "serve uninstall" "serve add" "serve remove" "serve sync"; do
            grep -qF -- "\\fB$c\\fR" <<<"$entry" || fail "$f: the CODEO_OWNER entry does not name \\fB$c\\fR"
        done
        # serve hosts, authorize, deauthorize and holds never ask gh, and serve is not named whole
        for c in "serve" "serve hosts" "serve authorize" "serve deauthorize" "serve holds"; do
            if grep -qF -- "\\fB$c\\fR" <<<"$entry"; then fail "$f: the CODEO_OWNER entry names \\fB$c\\fR, which does not ask gh"; fi
        done
        if grep -qF -- pool <<<"$entry"; then fail "$f: the CODEO_OWNER entry names pool, which is not a command"; fi
        grep -qF -- 'when the kind it starts is a sandbox' <<<"$entry" || fail "$f: the CODEO_OWNER entry does not say issue asks unless the kind is a sandbox"
        grep -qF -- '\fBDocker is not available\fR' <<<"$entry" || fail "$f: the CODEO_OWNER entry does not say Docker is checked first"
        grep -qF -- 'when it starts a container' <<<"$entry" || fail "$f: the CODEO_OWNER entry does not limit issue's Docker check to a container"
    done
}

case_serve_variables_are_in_help_and_page() {
    local v f env_help env_page
    env_help=$(in_section "$(help_of serve)" ENVIRONMENT)
    for v in CODEO_SERVE_HOME CODEO_SERVE_PORT; do
        grep -qE "^  $v( |\$)" <<<"$env_help" || fail "serve --help: $v is not in ENVIRONMENT"
        for f in "$page" "$tpl"; do
            env_page=$(section "$f" ENVIRONMENT)
            grep -qF -- "$v" <<<"$env_page" || fail "$f: $v is not in ENVIRONMENT"
        done
    done
}

case_list_says_whose_rows_it_shows() {
    local f
    for f in "$page" "$tpl"; do
        local text
        text=$({ section "$f" DESCRIPTION; section "$f" COMMANDS; } | flat)
        grep -qF "caller's containers, sandboxes and worktrees" <<<"$text" || fail "$f: the list paragraph does not say whose rows it prints"
        grep -qF "unowned" <<<"$text" || fail "$f: the list paragraph does not name the unowned kind"
        grep -qF "owner label" <<<"$text" || fail "$f: the list paragraph does not name the owner label"
        ! grep -qF "and this repository" <<<"$text" || fail "$f: the list paragraph claims to filter by repository"
    done
}

case_content_is_complete() {
    local f name body phrase flag sentence
    for f in "$page" "$tpl"; do
        while IFS='|' read -r name phrase; do
            body=$(section "$f" "$name" | flat)
            grep -qF -- "$phrase" <<<"$body" || fail "$f: $name lacks '$phrase'"
        done <<'PHRASES'
NAME|git worktree
DESCRIPTION|worktree
DESCRIPTION|codeo project
DESCRIPTION|codeo gate
DESCRIPTION|pool
COMMANDS|--print-path
COMMANDS|--pool-rows
COMMANDS|caps=
EXAMPLES|codeo project
EXAMPLES|codeo engine
EXAMPLES|codeo gate
EXAMPLES|codeo serve hosts
EXAMPLES|--worktree
EXAMPLES|--caps
EXAMPLES|codeo home --verbose
ENVIRONMENT|CODEO_NO_MAN_PAGE
ENVIRONMENT|TMPDIR
FILES|codeo-worktree.sh
FILES|projects.json
FILES|gate.json
FILES|pool.conf
FILES|worktrees
SEE ALSO|codeo-worktree.sh
PHRASES
        for flag in --print-path --pool-rows; do
            sentence=$(section "$f" COMMANDS | flat | sed 's/\. /.\n/g' | grep -F -- "$flag" || true)
            grep -qw internal <<<"$sentence" || fail "$f: the sentence naming $flag does not say it is internal"
        done
    done
}

case_list_entry_names_the_verbose_flags() {
    local f entry
    for f in "$page" "$tpl"; do
        entry=$(text "$f" | awk '/^codeo list \[/{on=1; next} /^\.TP/{on=0} on')
        grep -qF -- "--verbose" <<<"$entry" || fail "$f: the list entry lacks --verbose"
        grep -qF -- "--full" <<<"$entry" || fail "$f: the list entry lacks --full"
    done
}

case_serve_install_names_the_rebuild_and_the_pool_timeout_is_listed() {
    local f raw
    for f in "$page" "$tpl"; do
        raw=$(flat <"$f")
        grep -qF 'run \fBcodeo home \-\-rebuild\fR' <<<"$raw" || fail "$f: the serve entry does not say codeo home --rebuild"
        ! grep -qF 'run \fBcodeo home\fR first' <<<"$raw" || fail "$f: the serve entry still says run codeo home first"
        grep -qF 'CODEO_POOL_TIMEOUT' <<<"$(section "$f" ENVIRONMENT)" || fail "$f: CODEO_POOL_TIMEOUT is not in ENVIRONMENT"
    done
}

# unescaped <page>: one line for each byte or hyphen of the page that is not written as roff wants it. English
# compounds in plain text keep a plain "-"; a flag, or anything in a bold or italic span or font macro, needs "\-".
unescaped() {
    LC_ALL=C grep -n $'[^\t -~]' "$1" | sed 's/^/not printable ASCII: /' || true
    perl -0777 -ne '
        s/^\.\\".*\n//mg;
        s/\\-//g;
        print "unescaped flag: $1\n" while /(\S*--[A-Za-z]\S*)/g;
        while (/\\f[BI]((?:(?!\\f[RPBI]).)*?-(?:(?!\\f[RPBI]).)*)/sg) { (my $s = $1) =~ tr{\n}{ }; print "unescaped hyphen in a font span: $s\n" }
        print "unescaped hyphen in a font macro: $1\n" while /^(\.(?:B|I|BR|IR|BI|RB|IB)[ \t].*-.*)$/mg;
    ' "$1"
}

case_no_unescaped_hyphens_or_non_ascii() {
    local f out n probe="$h_scratch/hyphens.1"
    for f in "$page" "$tpl"; do
        out=$(unescaped "$f")
        [[ -z $out ]] || fail "$f: $(wc -l <<<"$out") problem(s), first: $(head -n 3 <<<"$out" | tr '\n' '|')"
    done
    printf '.\\" a-b --c \xe2\x9c\x93\nread-only \\fBa\\-b\\fR\n.B \\-x\n' | LC_ALL=C sed '1s/[^ -~]//g' >"$probe"
    out=$(unescaped "$probe")
    [[ -z $out ]] || fail "unescaped: a clean probe gave $out"
    printf 'see --x\n\\fIa\nb-c\\fR\n.BR a-b (1)\n\xe2\x9c\x93\n' >"$probe"
    n=$(unescaped "$probe" | wc -l); n=${n//[[:space:]]/}
    [[ $n -eq 4 ]] || fail "unescaped: a probe with four problems gave $n lines"
}

# mandoc_lint <page>: runs mandoc -T lint on <page>. Returns 0 when mandoc exits 0 with no output (or outside
# CI when mandoc is missing); returns 1 with lint_msg on any warning, non-zero exit, or missing mandoc in CI.
mandoc_lint() {
    local out rc=0
    lint_msg=""
    if ! command -v mandoc >/dev/null; then
        if [[ -n "${CI:-}" ]]; then
            lint_msg="mandoc is not installed in CI"
            return 1
        fi
        echo "skip: no mandoc"
        return 0
    fi
    out=$(mandoc -T lint "$1" 2>&1) || rc=$?
    if [[ $rc -ne 0 || -n $out ]]; then
        lint_msg="exit $rc, $(wc -l <<<"$out" | tr -d ' ') message(s), first: $(head -n 1 <<<"$out")"
        return 1
    fi
}

case_mandoc_lint_is_silent() {
    local f
    for f in "$page" "$tpl"; do
        mandoc_lint "$f" || fail "$f: $lint_msg"
    done
}

case_mandoc_lint_judges_warnings_and_ci() {
    local bin="$h_scratch/lintbin" empty="$h_scratch/emptybin" saved=$PATH saved_ci=${CI:-}
    mkdir -p "$bin" "$empty"
    printf '#!/bin/sh\nexit 0\n' >"$bin/mandoc"
    chmod +x "$bin/mandoc"
    PATH="$bin:$saved"
    mandoc_lint "$page" || { PATH=$saved; fail "a silent mandoc exit 0 failed: $lint_msg"; }
    printf '#!/bin/sh\necho "mandoc: codeo.1:3:1: WARNING: bad" >&2\nexit 0\n' >"$bin/mandoc"
    if mandoc_lint "$page"; then PATH=$saved; fail "a mandoc warning on stderr with exit 0 passed"; fi
    printf '#!/bin/sh\necho "mandoc: codeo.1:3:1: STYLE: bad"\nexit 0\n' >"$bin/mandoc"
    if mandoc_lint "$page"; then PATH=$saved; fail "a mandoc style warning on stdout with exit 0 passed"; fi
    printf '#!/bin/sh\nexit 1\n' >"$bin/mandoc"
    if mandoc_lint "$page"; then PATH=$saved; fail "a mandoc exit 1 passed"; fi
    PATH="$empty"
    CI=true
    if mandoc_lint "$page" >/dev/null; then PATH=$saved; CI=$saved_ci; fail "missing mandoc in CI passed instead of failing"; fi
    CI=""
    if ! mandoc_lint "$page" >/dev/null; then PATH=$saved; CI=$saved_ci; fail "missing mandoc outside CI failed: $lint_msg"; fi
    PATH=$saved
    if [[ -n $saved_ci ]]; then CI=$saved_ci; else unset CI; fi
}

case_serve_sync_is_a_command_of_the_controller() {
    local f cmds internal
    for f in "$page" "$tpl"; do
        cmds=$(section "$f" COMMANDS | flat)
        grep -qF 'run only on the controller. So does sync.' <<<"$cmds" ||
            fail "$f: sync is not said to run only on the controller"
        # the paragraph of the SSH-only verbs: from authorize to "None of them is run by hand"
        internal=${cmds#*authorize type blob name}
        internal=${internal%%None of them is run by hand*}
        if grep -qw sync <<<"$internal"; then
            fail "$f: sync is described among the verbs that are not run by hand"
        fi
    done
}

case_project_verbs_are_described() {
    local f verb tags
    for f in "$page" "$tpl"; do
        # the line after each .TP between the codeo project tag and the next .SS
        tags=$(awk '/^codeo project/{on=1} /^\.SS/{on=0} on && tag {print} {tag=(/^\.TP/)}' <<<"$(section "$f" COMMANDS)")
        for verb in 'add [path]' 'list, ls' 'use codename' 'remove codename, rm codename' 'current'; do
            grep -qF -- "$verb" <<<"$tags" || fail "$f: codeo project has no paragraph for '$verb'"
        done
    done
}

case_gate_exit_1_and_variables_are_described() {
    local f one v vars
    for f in "$page" "$tpl"; do
        one=$(awk '/^\.B 1$/{on=1; next} /^\.TP/{on=0} on' <<<"$(section "$f" "EXIT STATUS")" | flat)
        for v in 'gate' 'trial merge' 'config get'; do
            grep -qF -- "$v" <<<"$one" || fail "$f: EXIT STATUS 1 lacks '$v'"
        done
        vars=$(section "$f" ENVIRONMENT)
        for v in CODEO_GATE_HEARTBEAT CODEO_TEST_JOBS; do
            grep -qxF ".B $v" <<<"$vars" || fail "$f: ENVIRONMENT has no $v entry"
        done
    done
}

case_rm_with_nothing_to_remove_is_a_failure() {
    local f exits zero out
    for f in "$page" "$tpl"; do
        exits=$(section "$f" "EXIT STATUS")
        zero=$(awk '/^\.B 0$/{on=1; next} /^\.TP/{on=0} on' <<<"$exits" | flat)
        ! grep -qF 'nothing to remove' <<<"$zero" || fail "$f: EXIT STATUS 0 claims nothing to remove"
        grep -qF 'nothing to remove' <<<"$exits" || fail "$f: EXIT STATUS lacks nothing to remove"
    done
    out=$(in_section "$(help_of rm)" "EXIT STATUS")
    ! grep -qE '^  0 .*nothing to remove' <<<"$out" || fail "rm --help: status 0 claims nothing to remove"
    grep -qE '^  1 .*nothing to remove' <<<"$out" || fail "rm --help: status 1 lacks nothing to remove"
}

# long_input_lines <file>: one "FILE:LINE (BYTES): TEXT" line for each non-macro input text line
# exceeding 80 bytes (matching mandoc -T lint's STYLE check, without requiring mandoc on PATH).
long_input_lines() {
    LC_ALL=C awk -v f="$1" '!/^\./ && length > 80 { printf "%s:%d (%d): %s\n", f, FNR, length, $0 }' "$1"
}

case_input_lines_fit_80_bytes() {
    local f out n probe="$h_scratch/long-line.1"
    for f in "$page" "$tpl"; do
        out=$(long_input_lines "$f")
        [[ -z $out ]] || fail "$f: $(wc -l <<<"$out" | tr -d ' ') input text line(s) over 80 bytes, first: $(head -n 1 <<<"$out")"
    done
    printf '.SH A\n.%s\n%s\n' "$(printf '%085d' 0)" "$(printf '%080d' 0)" >"$probe"
    n=$(long_input_lines "$probe" | wc -l); n=${n//[[:space:]]/}
    [[ $n -eq 0 ]] || fail "long_input_lines: 80-byte text and 86-byte macro gave $n lines, not 0"
    printf '.SH A\n%s\n' "$(printf '%081d' 0)" >"$probe"
    n=$(long_input_lines "$probe" | wc -l); n=${n//[[:space:]]/}
    [[ $n -eq 1 ]] || fail "long_input_lines: 81-byte text line gave $n lines, not 1"
}

case_rendered_lines_fit_80_columns() {
    local f long bs
    if ! command -v mandoc >/dev/null; then
        if [[ -n "${CI:-}" ]]; then
            fail "mandoc is not installed in CI"
            return 0
        fi
        echo "skip: no mandoc"
        return 0
    fi
    bs=$(printf '\b')
    for f in "$page" "$tpl"; do
        # overstrike (bold and underline) is a character, a backspace and the character shown
        long=$(mandoc -T ascii -O width=80 "$f" | sed "s/.$bs//g" | awk 'length > 80')
        [[ -z $long ]] || fail "$f: $(wc -l <<<"$long") rendered line(s) over 80 columns, first: $(head -n 1 <<<"$long")"
    done
}

case_632_page_gaps_are_fixed() {
    local f env four hosts_text pool_tmo chome comp_text st
    for f in "$page" "$tpl"; do
        env=$(section "$f" ENVIRONMENT)
        grep -qxF '.B DOCKER_HOST' <<<"$env" || fail "$f: ENVIRONMENT has no DOCKER_HOST entry"
        grep -qF 'unix://' <<<"$(awk '/^\.B DOCKER_HOST$/{on=1; next} /^\.TP/{on=0} on' <<<"$env" | flat)" ||
            fail "$f: DOCKER_HOST entry does not explain unix:// socket mounting"
        hosts_text=$(section "$f" COMMANDS | awk '/^codeo serve /{on=1} /^\.SS /{on=0} on' | flat)
        for st in up timeout refused down unprobed; do
            grep -qw -- "$st" <<<"$hosts_text" || fail "$f: serve hosts does not explain STATUS value '$st'"
        done
        pool_tmo=$(awk '/^\.B CODEO_POOL_TIMEOUT$/{on=1; next} /^\.TP/{on=0} on' <<<"$env" | flat)
        grep -qF 'timeout' <<<"$pool_tmo" || fail "$f: CODEO_POOL_TIMEOUT does not note timeout for serve hosts"
        four=$(awk '/^\.B 4$/{on=1; next} /^\.TP/{on=0} on' <<<"$(section "$f" "EXIT STATUS")" | flat)
        ! grep -qF 'could not remove).' <<<"$four" || fail "$f: EXIT STATUS 4 still has stray ')'"
        grep -qF 'preflight' <<<"$four" || fail "$f: EXIT STATUS 4 does not mention suite preflight"
        grep -qF 'Docker' <<<"$four" || fail "$f: EXIT STATUS 4 does not mention Docker"
        chome=$(awk '/^\.B CODEO_HOME$/{on=1; next} /^\.TP/{on=0} on' <<<"$env" | flat)
        grep -qF 'another registered project' <<<"$chome" || fail "$f: CODEO_HOME does not explain another project's codename default"
        comp_text=$(section "$f" COMMANDS | awk '/^codeo completion /{on=1; next} /^codeo help/{on=0} on' | flat)
        ! grep -qF 'not run or config' <<<"$comp_text" || fail "$f: codeo completion still says 'not run or config'"
        grep -qw run <<<"$comp_text" || fail "$f: codeo completion does not list run"
        grep -qw config <<<"$comp_text" || fail "$f: codeo completion does not list config"
    done
}

cases=(
    case_page_exists_and_is_not_executable
    case_th_names_the_version
    case_sections_in_order
    case_every_command_is_described
    case_every_flag_is_described
    case_help_synopsis_flags_are_in_options
    case_synopsis_flags_have_one_option_entry
    case_commands_are_grouped
    case_every_variable_is_described
    case_exit_codes_are_described
    case_files_and_lagging_summaries
    case_update_entry_describes_release_tags_and_check
    case_environment_gives_the_branch_condition_for_the_local_checkout
    case_cannot_tell_list_matches_the_code
    case_serve_variables_are_in_help_and_page
    case_serve_install_names_the_rebuild_and_the_pool_timeout_is_listed
    case_list_says_whose_rows_it_shows
    case_content_is_complete
    case_list_entry_names_the_verbose_flags
    case_template_matches_the_live_page
    case_no_placeholder_survives_a_render
    case_no_empty_paragraph_macro
    case_no_unescaped_hyphens_or_non_ascii
    case_mandoc_lint_is_silent
    case_mandoc_lint_judges_warnings_and_ci
    case_renders_when_a_renderer_exists
    case_the_render_check_judges_mandoc_by_exit_and_stderr
    case_the_dev_image_has_a_renderer
    case_serve_sync_is_a_command_of_the_controller
    case_project_verbs_are_described
    case_gate_exit_1_and_variables_are_described
    case_rm_with_nothing_to_remove_is_a_failure
    case_files_names_the_privileged_opt_in
    case_input_lines_fit_80_bytes
    case_rendered_lines_fit_80_columns
    case_632_page_gaps_are_fixed
)
for case_name in "${cases[@]}"; do
    "$case_name"
done
h_finish
