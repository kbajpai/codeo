#!/usr/bin/env bash
# Guards the help framework of .devcontainer/codeo: -h/--help and `codeo help`, the overview, the
# `--` rule and the short usage error. Each case is a function named in the cases=( ... ) array.
#
#   bash tests/codeo-help.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$repo/.devcontainer/codeo"
# shellcheck source=fixtures/help-harness.sh
source "$repo/tests/fixtures/help-harness.sh"

commands="home issue shell open list ls rm go done default engine project update serve gate doctor meta release completion help"
seven=$'NAME\nSYNOPSIS\nDESCRIPTION\nOPTIONS\nEXIT STATUS\nENVIRONMENT\nEXAMPLES'
case_name=""

fail() { h_fail "$case_name" "$1"; }

case_overview_forms_agree() {
    h_setup
    local f first="" out
    for f in --help -h help; do
        h_run "$script" "$f"
        [[ "$h_status" -eq 0 ]] || fail "$f: status $h_status, want 0"
        [[ -z "$h_err" ]] || fail "$f: stderr '$h_err', want empty"
        [[ ! -s "$h_dir/calls" ]] || fail "$f: made calls: $(cat "$h_dir/calls")"
        if [[ -z "$first" ]]; then first=$h_out; else [[ "$h_out" == "$first" ]] || fail "$f: stdout differs from --help"; fi
    done
    out=$(h_headings "$first")
    [[ "$out" == "$seven" ]] || fail "headings are: $(tr '\n' '|' <<<"$out")"
    local c
    for c in $commands --version; do
        grep -qF -- "$c" <<<"$first" || fail "overview does not name $c"
    done
}

case_overview_has_the_path_hint_only_when_off_path() {
    h_setup
    h_run "$script" help
    [[ "$(tail -n1 <<<"$h_out")" == 'export PATH="$HOME/.local/bin:$PATH"' ]] || fail "off PATH: last line is not the export line"
    h_status=0
    env -i HOME="$h_dir/home" PATH="$h_dir/home/.local/bin:$h_dir/bin:$h_mirror" CODEO_HOME="$h_dir/codeo" \
        bash "$script" help >"$h_dir/out" 2>"$h_dir/err" || h_status=$?
    [[ "$h_status" -eq 0 ]] || fail "on PATH: status $h_status, want 0"
    ! grep -qF 'export PATH=' "$h_dir/out" || fail "on PATH: the export line is printed"
}

case_help_about_help() {
    h_setup
    local a
    for a in "help help" "help --help"; do
        # shellcheck disable=SC2086
        h_run "$script" $a
        [[ "$h_status" -eq 0 ]] || fail "$a: status $h_status"
        grep -qxF '  codeo help - show help for codeo or one of its commands' <<<"$h_out" || fail "$a: NAME line missing"
        [[ "$(h_headings "$h_out")" == "$seven" ]] || fail "$a: headings wrong"
    done
}

case_help_needs_nothing() {
    h_setup
    h_status=0
    env -i PATH="$h_dir/bin:$h_mirror" bash "$script" --help >"$h_dir/out" 2>"$h_dir/err" || h_status=$?
    [[ "$h_status" -eq 0 ]] || fail "HOME unset: status $h_status"
    mkdir -p "$h_dir/checkout/.git"
    h_status=0
    env -i HOME="$h_dir/home" PATH="$h_dir/bin:$h_mirror" CODEO_HOME="$h_dir/checkout" bash "$script" --help \
        >"$h_dir/out" 2>"$h_dir/err" || h_status=$?
    [[ "$h_status" -eq 0 ]] || fail "CODEO_HOME with .git: status $h_status"
    h_run "$script" --help
    [[ "$h_status" -eq 0 && ! -e "$h_dir/codeo" ]] || fail "absent CODEO_HOME: status $h_status or it was created"
    [[ ! -s "$h_dir/calls" ]] || fail "made calls: $(cat "$h_dir/calls")"
}

case_dashdash() {
    h_setup
    h_run "$script" default -- sandbox
    [[ "$h_status" -eq 0 ]] || fail "default -- sandbox: status $h_status, err $h_err"
    h_run "$script" default
    [[ "$h_out" == sandbox ]] || fail "default then prints '$h_out', want sandbox"
    h_run "$script" default sandbox -- --force
    [[ "$h_status" -eq 2 ]] || fail "default sandbox -- --force: status $h_status, want 2"
    h_run "$script" default -- --help
    [[ "$h_status" -eq 2 ]] || fail "default -- --help: status $h_status, want 2"
}

case_usage_is_short() {
    h_setup
    local a want=$'usage: codeo <command> [args]\nTry '"'codeo --help'"' for more information.'
    for a in "" frob "help frob" "frob --help" "help rm extra" "--help rm" "--version x" "-h extra" "help rm --help" "help -- rm"; do
        # shellcheck disable=SC2086
        h_run "$script" $a
        [[ "$h_status" -eq 2 ]] || fail "'$a': status $h_status, want 2"
        [[ -z "$h_out" ]] || fail "'$a': stdout '$h_out'"
        [[ "$h_err" == "$want" ]] || fail "'$a': stderr is: $h_err"
    done
}

case_every_variable_is_documented() {
    h_setup
    h_run "$script" --help
    local v env_section
    env_section=$(sed -n '/^ENVIRONMENT$/,/^EXAMPLES$/p' <<<"$h_out")
    while read -r v; do
        [[ "$v" == CODEO_VERSION || "$v" == CODEO_NO_MAN_PAGE || "$v" == CODEO_UPDATE_REMOTE || "$v" == CODEO_ISSUE_HOST_FILE ]] && continue # internal, not settings
        grep -qw "$v" <<<"$env_section" || fail "$v is read but not in the overview's ENVIRONMENT"
    done < <(grep -oE '\$\{?CODEO_[A-Z_]+' "$script" | tr -d '${' | sort -u)
}

case_every_command_has_a_page_of_help() {
    local got want c
    got=$(grep -E '^ +[a-z| -]+\) cmd_' "$script" | grep -oE 'cmd_[a-z]+' | sed 's/^cmd_//' | sort -u | tr '\n' ' ')
    want=$(printf '%s\n' $commands version | grep -vx ls | sort | tr '\n' ' ')
    [[ "$got" == "$want" ]] || fail "main dispatches: $got; want: $want"
    h_setup
    for c in $got; do
        [[ "$c" != version ]] || continue # version is the --version flag, not a command word
        h_run "$script" "$c" --help
        [[ "$h_status" -eq 0 ]] || fail "$c --help: status $h_status, want 0"
    done
}

# page_section <text> <heading>: print the non-blank lines of one section of a help page, indent kept.
page_section() {
    awk -v h="$2" '$0 == h { on = 1; next } /^[A-Z][A-Z ]*$/ { on = 0 } on && NF' <<<"$1"
}

hostcommands="home issue shell open list ls rm go done default engine project update serve gate doctor meta release completion"

case_every_command_three_ways() {
    h_setup
    local c f first n
    for c in $hostcommands help; do
        first=""
        for f in "$c --help" "$c -h" "help $c"; do
            # shellcheck disable=SC2086
            h_run "$script" $f
            [[ "$h_status" -eq 0 ]] || fail "$f: status $h_status, want 0"
            [[ -z "$h_err" ]] || fail "$f: stderr '$h_err', want empty"
            [[ ! -s "$h_dir/calls" ]] || fail "$f: made calls: $(cat "$h_dir/calls")"
            if [[ -z "$first" ]]; then first=$h_out; else [[ "$h_out" == "$first" ]] || fail "$f: stdout differs from '$c --help'"; fi
        done
        [[ "$(h_headings "$first")" == "$seven" ]] || fail "$c: headings are: $(h_headings "$first" | tr '\n' '|')"
        n=$(page_section "$first" NAME)
        [[ "$n" == "  codeo $c - "* ]] || fail "$c: NAME line is '$n'"
        ! grep -qF 'export PATH=' <<<"$first" || fail "$c: has the PATH hint"
    done
}

case_help_anywhere_wins_over_validation() {
    h_setup
    local a c
    for a in "issue 5 --help" "issue abc --help" "rm 5 6 --help" "home --bogus -h" "go x --help"; do
        c=${a%% *}
        # shellcheck disable=SC2086
        h_run "$script" $a
        [[ "$h_status" -eq 0 ]] || fail "$a: status $h_status, want 0"
        [[ ! -s "$h_dir/calls" ]] || fail "$a: made calls"
        [[ "$(page_section "$h_out" NAME)" == "  codeo $c - "* ]] || fail "$a: not the $c page"
    done
}

case_synopsis_matches_the_usage_error() {
    h_setup
    local a c want
    for a in "issue abc" "rm 5 6" "go x" "done" "shell"; do
        c=${a%% *}
        h_run "$script" "$c" --help
        want="usage: $(page_section "$h_out" SYNOPSIS | sed 's/^ *//')"
        # shellcheck disable=SC2086
        h_run "$script" $a
        [[ "$h_status" -eq 2 ]] || fail "$a: status $h_status, want 2"
        [[ -z "$h_out" ]] || fail "$a: stdout '$h_out'"
        [[ "$(sed -n 1p <<<"$h_err")" == "$want" ]] || fail "$a: first stderr line is '$(sed -n 1p <<<"$h_err")', want '$want'"
        [[ "$(sed -n 2p <<<"$h_err")" == "Try 'codeo $c --help' for more information." ]] || fail "$a: second line is '$(sed -n 2p <<<"$h_err")'"
    done
}

case_messaged_usage_keeps_its_message_last() {
    h_setup
    mkdir -p "$h_dir/.git"
    h_run "$script" issue 5 --sandbox --rebuild
    [[ "$h_status" -eq 2 ]] || fail "status $h_status, want 2"
    [[ "$(tail -n1 <<<"$h_err")" == 'codeo: --rebuild applies only to a container, and the kind here is a sandbox' ]] ||
        fail "last stderr line is: $(tail -n1 <<<"$h_err")"
}

case_exit_status_names_0_and_2() {
    h_setup
    local c s
    for c in $hostcommands; do
        h_run "$script" "$c" --help
        s=$(page_section "$h_out" "EXIT STATUS")
        grep -q '^  0' <<<"$s" || fail "$c: EXIT STATUS has no line for 0"
        grep -q '^  2' <<<"$s" || fail "$c: EXIT STATUS has no line for 2"
    done
}

case_examples_are_accepted() {
    h_setup
    local c line ex
    for c in $hostcommands; do
        h_run "$script" "$c" --help
        ex=$(page_section "$h_out" EXAMPLES)
        [[ -n "$ex" ]] || fail "$c: no EXAMPLES"
        while read -r line; do
            [[ "$line" == "codeo "* ]] || fail "$c: example '$line' does not start with codeo"
            line=${line%% >*} # an install redirect is the shell's, not an argument
            # shellcheck disable=SC2086
            h_run "$script" ${line#codeo }
            [[ "$h_status" -ne 2 ]] || fail "$c: example '$line' is a usage error: $h_err"
        done <<<"$ex"
    done
}

case_every_variable_is_in_some_page() {
    h_setup
    local c want env_section got
    local all="CODEO_HOME CODEO_RAW_URL CODEO_REPO_URL CODEO_TRACK CODEO_CONTEXT CODEO_SBX CODEO_SBX_IMAGE CODEO_HOME_CLONE"
    for c in $hostcommands; do
        # What the command can read: its own reads plus those of the scripts it runs, from the code of each command.
        case "$c" in
            home) want="CODEO_OWNER CODEO_HOME CODEO_RAW_URL CODEO_REPO_URL CODEO_TRACK CODEO_CONTEXT CODEO_NO_GH_AUTH CODEO_VERBOSE" ;;
            issue) want="CODEO_ALLOW_BRANCH_CONTAINER CODEO_OWNER CODEO_HOME CODEO_RAW_URL CODEO_REPO_URL CODEO_TRACK CODEO_CONTEXT CODEO_SBX CODEO_SBX_IMAGE CODEO_NO_GH_AUTH CODEO_VERBOSE CODEO_WORKTREE_ROOT" ;;
            shell) want="CODEO_OWNER CODEO_HOME CODEO_RAW_URL CODEO_REPO_URL CODEO_TRACK CODEO_CONTEXT CODEO_SBX CODEO_SBX_IMAGE CODEO_NO_GH_AUTH CODEO_WORKTREE_ROOT" ;;
            open) want="CODEO_OWNER CODEO_HOME CODEO_RAW_URL CODEO_REPO_URL CODEO_SBX CODEO_SBX_IMAGE CODEO_CODE CODEO_SSH_HOST CODEO_NO_GH_AUTH CODEO_WORKTREE_ROOT" ;;
            list | ls) want="CODEO_OWNER CODEO_HOME CODEO_POOL_TIMEOUT CODEO_SBX CODEO_SERVE_HOME CODEO_WORKTREE_ROOT" ;;
            rm) want="CODEO_OWNER CODEO_HOME CODEO_RAW_URL CODEO_SBX CODEO_TRACK CODEO_REPO_URL CODEO_NO_GH_AUTH CODEO_WORKTREE_ROOT" ;;
            go) want="$all CODEO_OWNER CODEO_NO_GH_AUTH CODEO_VERBOSE CODEO_WORKTREE_ROOT" ;;
            done) want="CODEO_HOME_CLONE CODEO_HOME CODEO_RAW_URL CODEO_REPO_URL CODEO_TRACK CODEO_SBX CODEO_NO_GH_AUTH CODEO_WORKTREE_ROOT" ;;
            default) want="CODEO_HOME" ;;
            engine) want="CODEO_HOME CODEO_HOST_MODE" ;;
            project) want="" ;;
            update) want="CODEO_HOME CODEO_NO_GH_AUTH CODEO_RAW_URL CODEO_REPO_URL" ;;
            serve) want="CODEO_HOME CODEO_RAW_URL CODEO_SERVE_HOME CODEO_SERVE_PORT CODEO_NO_GH_AUTH CODEO_POOL_TIMEOUT CODEO_POOL_CONNECT_TIMEOUT CODEO_PROGRESS" ;;
            gate) want="CODEO_ROOT CODEO_GATE_MAC_HOST CODEO_GATE_LINUX_HOST CODEO_GATE_HEARTBEAT CODEO_TEST_JOBS" ;;
            doctor) want="CODEO_ROOT CODEO_HOST_MODE" ;;
            meta) want="CODEO_ROOT CODEO_HOST_MODE" ;;
            release) want="CODEO_ROOT CODEO_HOST_MODE" ;;
            completion) want="" ;;
        esac
        h_run "$script" "$c" --help
        env_section=$(page_section "$h_out" ENVIRONMENT)
        got=$(grep -oE '^  CODEO_[A-Z_]+' <<<"$env_section" | tr -d ' ' | sort | tr '\n' ' ' || true)
        want=$(printf '%s\n' $want | sed '/^$/d' | sort | tr '\n' ' ')
        [[ "$got" == "$want" ]] || fail "$c: ENVIRONMENT lists '$got', the command reads '$want'"
        if [[ "$c" == open ]]; then
            grep -qw CODEO_CODE <<<"$h_out" || fail "open: the page does not name CODEO_CODE"
        fi
    done
}

case_per_command_help_says_whose_containers_it_means() {
    h_setup
    local c env_section
    for c in home issue shell list ls rm go; do
        h_run "$script" "$c" --help
        env_section=$(page_section "$h_out" ENVIRONMENT)
        grep -q '^  CODEO_OWNER  *not read' <<<"$env_section" || fail "$c: ENVIRONMENT does not list CODEO_OWNER as not read"
    done
    h_run "$script" rm --help
    grep -q "^  CODEO_REPO_URL.*decides which repository's containers count" <<<"$(page_section "$h_out" ENVIRONMENT)" \
        || fail "rm: CODEO_REPO_URL does not say it decides which repository's containers count"
}

case_list_says_whose_rows_it_shows() {
    h_setup
    h_run "$script" list --help
    [[ "$h_out" == *"caller's containers, sandboxes and worktrees"* ]] || fail "list --help does not say whose rows it prints"
    [[ "$h_out" == *unowned* ]] || fail "list --help does not name the unowned kind"
    [[ "$h_out" == *"owner label"* ]] || fail "list --help does not name the owner label"
    [[ "$h_out" != *"and this repository"* ]] || fail "list --help claims to filter by repository"
}

case_list_page_has_the_verbose_row() {
    h_setup
    h_run "$script" list --help
    grep -qE '^  --verbose, --full  [^ ]' <<<"$(page_section "$h_out" OPTIONS)" || fail "list --help: no OPTIONS row for --verbose, --full"
    grep -qF 'codeo list [--verbose | --full]' <<<"$(page_section "$h_out" SYNOPSIS)" || fail "list --help: SYNOPSIS lacks the flags"
    [[ "$h_out" == *"starts nothing"* ]] || fail "list --help does not say nothing is started"
}

case_sbx_image_is_a_file() {
    h_setup
    local c
    for c in overview issue shell open go; do
        if [[ "$c" == overview ]]; then h_run "$script" --help; else h_run "$script" "$c" --help; fi
        grep -q 'a file holding the one-line image pin' <<<"$(grep -E '^  CODEO_SBX_IMAGE' <<<"$h_out")" ||
            fail "$c: CODEO_SBX_IMAGE is not described as a file holding the image pin"
    done
}

case_default_names_exit_1() {
    h_setup
    h_run "$script" default --help
    grep -q '^  1' <<<"$(page_section "$h_out" "EXIT STATUS")" || fail "default: EXIT STATUS has no line for 1"
}

case_rm_dashdash_help_is_usage() {
    h_setup
    h_run "$script" rm 5 -- --help
    [[ "$h_status" -eq 2 ]] || fail "rm 5 -- --help: status $h_status, want 2"
    [[ -z "$h_out" ]] || fail "rm 5 -- --help: stdout '$h_out'"
    [[ "$h_err" == usage:* ]] || fail "rm 5 -- --help: stderr is: $h_err"
    [[ ! -s "$h_dir/calls" ]] || fail "rm 5 -- --help: made calls"
}

case_rm_unknown_option_names_its_own_help() {
    h_setup
    h_run "$script" rm 42 --frob
    [[ "$h_status" -eq 2 ]] || fail "rm 42 --frob: status $h_status, want 2"
    [[ -z "$h_out" ]] || fail "rm 42 --frob: stdout '$h_out'"
    [[ "$(sed -n 1p <<<"$h_err")" == "usage: codeo rm"* ]] || fail "rm 42 --frob: first line is '$(sed -n 1p <<<"$h_err")'"
    [[ "$(sed -n 2p <<<"$h_err")" == "Try 'codeo rm --help' for more information." ]] || fail "rm 42 --frob: second line is '$(sed -n 2p <<<"$h_err")'"
    [[ ! -s "$h_dir/calls" ]] || fail "rm 42 --frob: made calls"
}

case_help_unknown_command_names_the_overview() {
    h_setup
    h_run "$script" help frob
    [[ "$h_status" -eq 2 ]] || fail "help frob: status $h_status, want 2"
    [[ "$(sed -n 2p <<<"$h_err")" == "Try 'codeo --help' for more information." ]] || fail "help frob: second line is '$(sed -n 2p <<<"$h_err")'"
    h_run "$script" frob --help
    [[ "$(sed -n 2p <<<"$h_err")" == "Try 'codeo --help' for more information." ]] || fail "frob --help: second line is '$(sed -n 2p <<<"$h_err")'"
}

case_overview_and_open_pages_state_status_and_code() {
    h_setup
    local sec
    h_run "$script" --help
    grep -q "otherwise the script's status" <<<"$(page_section "$h_out" "EXIT STATUS")" || fail "overview EXIT STATUS lacks the script's status"
    grep -q '^  CODEO_CODE ' <<<"$(page_section "$h_out" ENVIRONMENT)" || fail "overview ENVIRONMENT lacks CODEO_CODE"
    h_run "$script" open --help
    grep -q '^  CODEO_CODE ' <<<"$(page_section "$h_out" ENVIRONMENT)" || fail "open ENVIRONMENT lacks CODEO_CODE"
    sec=$(page_section "$h_out" "EXIT STATUS")
    grep -q 'no container or sandbox' <<<"$sec" || fail "open EXIT STATUS lacks the none-found failure"
    grep -q 'both a container and a sandbox' <<<"$sec" || fail "open EXIT STATUS lacks the both-found failure"
    grep -q 'could not ask docker or sbx' <<<"$sec" || fail "open EXIT STATUS lacks the listing failure"
    grep -q 'could not download' <<<"$sec" || fail "open EXIT STATUS lacks the download failure"
    grep -q 'could not create' <<<"$sec" || fail "open EXIT STATUS lacks the create failure"
}

# A command page needs nothing from the host, whatever CODEO_HOME is.
case_command_help_needs_nothing() {
    h_setup
    local mode
    mkdir -p "$h_dir/checkout/.git" "$h_dir/home2/codeo/.git"
    for mode in unset gitdir missing; do
        h_status=0
        case "$mode" in
            unset) env -i PATH="$h_dir/bin:$h_mirror" bash "$script" issue 5 --help >"$h_dir/out" 2>"$h_dir/err" || h_status=$? ;;
            gitdir) env -i HOME="$h_dir/home2" PATH="$h_dir/bin:$h_mirror" CODEO_HOME="$h_dir/checkout" bash "$script" issue 5 --help \
                >"$h_dir/out" 2>"$h_dir/err" || h_status=$? ;;
            missing) env -i HOME="$h_dir/home" PATH="$h_dir/bin:$h_mirror" CODEO_HOME="$h_dir/nonexistent" bash "$script" issue 5 --help \
                >"$h_dir/out" 2>"$h_dir/err" || h_status=$? ;;
        esac
        h_out=$(cat "$h_dir/out")
        h_err=$(cat "$h_dir/err")
        [[ "$h_status" -eq 0 ]] || fail "$mode: status $h_status, err $h_err"
        [[ -z "$h_err" ]] || fail "$mode: stderr '$h_err'"
        [[ "$(h_headings "$h_out")" == "$seven" ]] || fail "$mode: headings wrong"
        [[ ! -s "$h_dir/calls" ]] || fail "$mode: made calls"
        [[ "$mode" != missing || ! -e "$h_dir/nonexistent" ]] || fail "missing: CODEO_HOME was created"
    done
}

case_serve_names_who_runs_the_pool_verbs() {
    h_setup
    h_run "$script" help serve
    [[ "$h_status" -eq 0 ]] || fail "status $h_status"
    local flat
    flat=$(tr '\n' ' ' <<<"$h_out" | tr -s ' ')
    [[ "$flat" == *"authorize and deauthorize are the verbs add and remove use over SSH"* ]] || fail "no authorize/deauthorize sentence: $flat"
    [[ "$flat" == *"authorize <type> <blob> <name> [<login>]"* ]] || fail "no [<login>] on authorize: $flat"
    [[ "$flat" == *"holds is what the holder lookup of codeo shell, rm and done asks each host"* ]] || fail "no holds sentence"
    [[ "$flat" != *"authorize, deauthorize and holds are"* ]] || fail "holds is still tied to add and remove"
    [[ "$flat" == *"run codeo home --rebuild"* ]] || fail "help serve does not say to run codeo home --rebuild"
    [[ "$flat" != *"run codeo home first"* ]] || fail "help serve still says run codeo home first"
    h_run "$script" help
    [[ "$h_out" == *"CODEO_POOL_TIMEOUT"* ]] || fail "help does not name CODEO_POOL_TIMEOUT"
    [[ "$(tr -s ' \n' '  ' <"$repo/.devcontainer/codeo.1")" == *"holds"*"\\fIN\\fR is what the holder lookup"* ]] || fail "man page lacks the holds sentence"
}

h_norm_login() {
    local t=$1
    t=${t//\`/}
    t=${t//\\fB/}
    t=${t//\\fR/}
    t=${t//\\fI/}
    t=${t//\\-/-}
    tr -s ' \t\n' ' ' <<<"$t"
}

case_serve_login_sentence_is_the_same_everywhere() {
    h_setup
    h_run "$script" help serve
    [[ "$h_status" -eq 0 ]] || fail "status $h_status"
    local sentence='add sends your GitHub login; authorize records it when the host has none and refuses when the host records another'
    local raw_man man readme help_text
    raw_man=$(<"$repo/templates/containers/.devcontainer/codeo.1")
    help_text=$(h_norm_login "$h_out")
    man=$(h_norm_login "$raw_man")
    readme=$(h_norm_login "$(<"$repo/.devcontainer/README.md")")
    [[ $help_text == *"$sentence"* ]] || fail "help serve lacks the sentence"
    [[ $man == *"$sentence"* ]] || fail "man page lacks the sentence"
    [[ $readme == *"$sentence"* ]] || fail "README lacks the sentence"
    [[ $raw_man == *'[\fIlogin\fR]'* ]] || fail "man page lacks [\\fIlogin\\fR]"
    [[ $raw_man != *'(not \fBcodeo serve install\fR)'* ]] || fail "man page keeps the install parenthesis"
}

case_serve_roles_sentence_is_the_same_everywhere() {
    h_setup
    h_run "$script" help serve
    [[ "$h_status" -eq 0 ]] || fail "status $h_status"
    local sentence='a pool has one controller; every other host is a worker, and add, remove, hosts, home, go and done run only on the controller'
    local man readme help_text c
    help_text=$(h_norm_login "$h_out")
    man=$(h_norm_login "$(<"$repo/templates/containers/.devcontainer/codeo.1")")
    readme=$(h_norm_login "$(<"$repo/.devcontainer/README.md")")
    [[ $help_text == *"$sentence"* ]] || fail "help serve lacks the roles sentence"
    [[ $man == *"$sentence"* ]] || fail "man page lacks the roles sentence"
    [[ $readme == *"$sentence"* ]] || fail "README lacks the roles sentence"
    [[ $readme == *'run only on the controller. So does sync.'* ]] || fail "README does not include sync among controller-only verbs"
    local trouble
    trouble=$(h_norm_login "$(<"$repo/docs/troubleshooting.md")")
    [[ $trouble == *'add, remove, hosts, sync, home, go and done run only on the controller'* ]] || fail "troubleshooting.md does not include sync among controller-only verbs"
    for c in home go done; do
        h_run "$script" help "$c"
        [[ "$h_status" -eq 0 ]] || fail "help $c status $h_status"
        [[ $h_out == *controller* ]] || fail "help $c does not say controller"
    done
}

case_single_home_wording() {
    h_setup
    local page
    h_run "$script" help go
    page=$h_out
    grep -qF 'home container' <<<"$page" || fail "help go does not name the home container"
    grep -qF 'host:' <<<"$page" || fail "help go does not name the host: line"
    grep -qF 'Ready' <<<"$page" || fail "help go does not name Ready"
    page=$(tr -s ' \n' '  ' <<<"$page")
    grep -qF 'Ready on the board when a board is configured' <<<"$page" || fail "help go does not say Ready only when a board is configured"
    ! grep -qF 'Backlog' <<<"$page" || fail "help go names Backlog"
    local man
    man=$(sed -e 's/\\f[BIRP]//g' -e 's/\\-/-/g' "$repo/templates/containers/.devcontainer/codeo.1" | tr -s ' \n' '  ')
    grep -qF 'when a board is configured' <<<"$man" || fail "man page does not say Ready only when a board is configured"
    local go_needles=(
        'The container step asks from the home for a container or worktree'
        "host: line, the pool host's name, the address a single-host service answers on, or local"
        'codeo issue refuses (a second container here could duplicate the one on that host)'
        'codeo serve remove'
    )
    local needle
    for needle in "${go_needles[@]}"; do
        grep -qF -- "$needle" <<<"$page" || fail "help go lacks: $needle"
        grep -qF -- "$needle" <<<"$man" || fail "man page go lacks: $needle"
    done
    h_run "$script" help done
    grep -qF 'home container' <<<"$h_out" || fail "help done does not name the home container"
    page=$(tr -s ' \n' '  ' <<<"$h_out")
    needle='the current directory when it is a home checkout and there is no home container'
    grep -qF -- "$needle" <<<"$page" || fail "help done lacks: $needle"
    grep -qF -- "$needle" <<<"$man" || fail "man page done lacks: $needle"
    h_run "$script" help issue
    grep -qF 'pool' <<<"$h_out" || fail "help issue does not name the pool"
    page=$(tr -s ' \n' '  ' <<<"$h_out")
    needle='refuses when a pool host holds the container or worktree, or did not answer'
    grep -qF -- "$needle" <<<"$page" || fail "help issue lacks: $needle"
    grep -qF -- "$needle" <<<"$man" || fail "man page issue lacks: $needle"
    h_run "$script" help
    grep -qF 'the explicit fallback home checkout; without it go and done use the home container' <<<"$h_out" ||
        fail "overview lists CODEO_HOME_CLONE with the old wording"
}

case_gate_names_the_per_user_switch() {
    h_setup
    h_run "$script" gate --help
    [[ "$h_status" -eq 0 ]] || fail "status $h_status"
    local flat
    flat=$(tr -s ' \n' '  ' <<<"$h_out")
    grep -qF 'config set' <<<"$h_out" || fail "gate help lacks config set"
    grep -qF 'queue' <<<"$h_out" || fail "gate help lacks queue"
    grep -qF 'unqueue' <<<"$h_out" || fail "gate help lacks unqueue"
    grep -qF -- '--sources' <<<"$h_out" || fail "gate help lacks --sources"
    grep -qF '(env), (user), (repo) or (default)' <<<"$flat" || fail "gate help does not list env among the sources"
    grep -qF 'XDG_CONFIG_HOME' <<<"$h_out" || fail "gate help lacks XDG_CONFIG_HOME"
    grep -qF 'the effective gate.mode is not local' <<<"$flat" || fail "gate help lacks the effective-mode exit line"
    local page
    page=$(sed -e 's/\\f[BIRP]//g' -e 's/\\-/-/g' "$repo/templates/containers/.devcontainer/codeo.1" | tr -s ' \n' '  ')
    grep -qF 'config set' <<<"$page" || fail "man page lacks config set"
    grep -qF -- '--sources' <<<"$page" || fail "man page lacks --sources"
    grep -qF 'env, user, repo or default' <<<"$page" || fail "man page does not list env among the sources"
    grep -qF 'XDG_CONFIG_HOME' <<<"$page" || fail "man page lacks XDG_CONFIG_HOME"
}

case_context_help_has_otherwise_and_completion_has_gate() {
    h_setup
    local c flat
    for c in home issue; do
        h_run "$script" "$c" --help
        [[ "$h_status" -eq 0 ]] || fail "$c --help: status $h_status"
        flat=$(tr -s ' \n' '  ' <<<"$h_out")
        grep -qF 'it overrides the local checkout and the remote otherwise the image is built from the local checkout' <<<"$flat" ||
            fail "$c --help: CODEO_CONTEXT omits 'otherwise'"
    done
    h_run "$script" completion --help
    [[ "$h_status" -eq 0 ]] || fail "completion --help: status $h_status"
    ! grep -qF 'not run or config' <<<"$h_out" || fail "completion --help still says 'not run or config'"
}

cases=(
    case_gate_names_the_per_user_switch
    case_context_help_has_otherwise_and_completion_has_gate
    case_serve_names_who_runs_the_pool_verbs
    case_overview_forms_agree
    case_overview_has_the_path_hint_only_when_off_path
    case_help_about_help
    case_help_needs_nothing
    case_dashdash
    case_usage_is_short
    case_every_variable_is_documented
    case_every_command_has_a_page_of_help
    case_every_command_three_ways
    case_help_anywhere_wins_over_validation
    case_synopsis_matches_the_usage_error
    case_messaged_usage_keeps_its_message_last
    case_exit_status_names_0_and_2
    case_examples_are_accepted
    case_every_variable_is_in_some_page
    case_sbx_image_is_a_file
    case_per_command_help_says_whose_containers_it_means
    case_list_says_whose_rows_it_shows
    case_list_page_has_the_verbose_row
    case_default_names_exit_1
    case_rm_dashdash_help_is_usage
    case_rm_unknown_option_names_its_own_help
    case_help_unknown_command_names_the_overview
    case_overview_and_open_pages_state_status_and_code
    case_command_help_needs_nothing
    case_serve_login_sentence_is_the_same_everywhere
    case_serve_roles_sentence_is_the_same_everywhere
    case_single_home_wording
)
for case_name in "${cases[@]}"; do
    "$case_name"
done
h_finish
