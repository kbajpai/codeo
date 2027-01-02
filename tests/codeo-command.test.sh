#!/usr/bin/env bash
# Guards .devcontainer/codeo, the host command that wraps codeo-container.sh and codeo-sandbox.sh.
# Each case is a function named in the final cases=( ... ) array; add a case by writing a function
# and listing it. The command runs under env -i with PATH holding only stub docker, sbx, git and
# curl plus sys/ links to plain system tools (never docker, sbx, git or curl) against a scratch
# directory whose calls file logs every stub call
# and every call of the stub scripts in a stub $CODEO_HOME. It checks the argument checks (usage on
# stderr, exit 2, no call made), the help text, and that the file is committed executable with a
# bash shebang and covered by the config suite. The helpers (cm_setup, cm_run, the tool mirror) live in
# tests/fixtures/codeo-command-lib.sh. The rm, check, go/done/serve and update cases live in the sibling
# tests/codeo-command-*.test.sh files (issue #409); this one holds the core cases.
#
#   bash tests/codeo-command.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# shellcheck source=fixtures/codeo-command-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/fixtures/codeo-command-lib.sh"

t_no_args_usage() { expect_usage; }

t_unknown_command_usage() { expect_usage frobnicate; }

t_bad_number_usage() {
    local a
    for a in "issue abc" "issue 0" "issue 07" "shell x" "rm 1x" "shell 0"; do
        # shellcheck disable=SC2086
        expect_usage $a
    done
}

t_bad_branch_usage() {
    expect_usage issue 5 -x
    expect_usage issue 5 a..b
    expect_usage issue 5 'a b'
}

t_missing_arg_usage() {
    local a
    for a in issue shell rm open; do expect_usage "$a"; done
}

t_home_runs_script() {
    cm_setup "$current"
    cd "$cm_dir/h"
    cm_run home --rebuild
    cd "$repo"
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status"
    expect_call "codeo-container.sh home --rebuild pwd=$cm_home"
}

t_codeo_issue_does_not_need_codeo_serve_sh() {
    cm_setup "$current"
    rm -f "$cm_home/codeo-serve.sh" "$cm_home/codeo-pool.sh"
    printf 'codeo-serve.sh\ncodeo-pool.sh\n' >"$cm_dir/missing"
    cm_run issue 5 fix/x
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
    ! grep -q 'codeo-serve.sh\|codeo-pool.sh' "$cm_dir/calls" || fail "fetched a serve script: $(cat "$cm_dir/calls")"
}

t_codeo_serve_needs_it() {
    cm_setup "$current"
    rm -f "$cm_home/codeo-serve.sh"
    printf 'codeo-serve.sh\n' >"$cm_dir/missing"
    cm_run serve check
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"could not download "*"/codeo-serve.sh" ]] || fail "stderr: $cm_err"
}

t_gate_without_args_usage() { expect_usage gate; }

# expect_engine <value>: codeo engine prints it and exits 0.
expect_engine() {
    [[ "$cm_status" -eq 0 && "$cm_out" == "$1" ]] || fail "${2:-engine}: exit $cm_status, printed '$cm_out', want '$1'; stderr: $cm_err"
}

# expect_host_mode <value>: the CODEO_HOST_MODE the stub script saw.
expect_host_mode() {
    [[ "$(cat "$cm_dir/host_mode" 2>/dev/null)" == "$1" ]] || fail "${2:-script}: CODEO_HOST_MODE was '$(cat "$cm_dir/host_mode" 2>/dev/null)', want '$1'; stderr: $cm_err"
}

t_engine_saves_and_prints() {
    cm_setup "$current"
    cm_run engine
    expect_engine claude unsaved
    cm_run engine agy
    [[ "$cm_status" -eq 0 && -z "$cm_out" ]] || fail "engine agy: exit $cm_status, out '$cm_out', err $cm_err"
    [[ "$(cat "$cm_home/engine")" == agy ]] || fail "not saved in \$CODEO_HOME/engine"
    cm_run engine
    expect_engine agy saved
    cm_run engine claude
    cm_run engine
    expect_engine claude resaved
    [[ ! -s "$cm_dir/calls" ]] || fail "made calls: $(cat "$cm_dir/calls")"
}

t_engine_precedence_flag_env_saved_detect() {
    cm_setup "$current"
    ANTIGRAVITY_AGENT=1 cm_run engine
    expect_engine agy ANTIGRAVITY_AGENT
    ANTIGRAVITY_CONVERSATION_ID=c1 cm_run engine
    expect_engine agy ANTIGRAVITY_CONVERSATION_ID
    printf '#!/bin/bash\n' >"$cm_dir/bin/agy"
    chmod +x "$cm_dir/bin/agy"
    cm_run engine
    expect_engine claude "agy and claude on PATH"
    rm "$cm_dir/bin/claude"
    cm_run engine
    expect_engine agy "only agy on PATH"
    echo claude >"$cm_home/engine"
    ANTIGRAVITY_AGENT=1 cm_run engine
    expect_engine claude "saved over detection"
    CODEO_HOST_MODE=agy cm_run engine
    expect_engine agy "environment over saved"
    # the flag beats the environment and the saved engine
    CODEO_HOST_MODE=claude cm_run issue 5 fix/x --engine agy
    [[ "$cm_status" -eq 0 ]] || fail "--engine agy: exit $cm_status: $cm_err"
    expect_host_mode agy "--engine over CODEO_HOST_MODE"
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
    echo agy >"$cm_home/engine"
    cm_run home --engine claude
    expect_host_mode claude "home --engine over saved"
    cm_run home
    expect_host_mode agy "home with the saved engine"
}

t_engine_rejects_other_values() {
    local a
    for a in "engine gemini" "engine claude agy" "issue 5 fix/x --engine gemini" "issue 5 --engine" "home --engine x" "go 5 --engine x" "go 5 --engine"; do
        # shellcheck disable=SC2086
        expect_usage $a
    done
    cm_setup "$current"
    CODEO_HOST_MODE=gemini cm_run engine
    [[ "$cm_status" -eq 2 && "$cm_err" == "codeo: engine: CODEO_HOST_MODE must be claude or agy (got 'gemini')" ]] || fail "env: exit $cm_status: $cm_err"
    CODEO_HOST_MODE=gemini cm_run home
    [[ "$cm_status" -eq 2 ]] || fail "home with a bad CODEO_HOST_MODE: exit $cm_status"
    expect_no_script
    echo gemini >"$cm_home/engine"
    cm_run engine
    [[ "$cm_status" -eq 2 && "$cm_err" == "codeo: engine: $cm_home/engine must be claude or agy (got 'gemini')" ]] || fail "saved: exit $cm_status: $cm_err"
}

t_issue_sandbox_agy_is_refused() {
    cm_setup "$current"
    local a cmd
    for a in "issue 5 fix/x --sandbox --engine agy" "go 5 --sandbox --engine agy"; do
        cmd=${a%% *}
        # shellcheck disable=SC2086
        cm_run $a
        [[ "$cm_status" -eq 1 && "$cm_err" == "codeo: $cmd: --sandbox does not support agy; use --container" ]] || fail "$a: exit $cm_status: $cm_err"
    done
    echo sandbox >"$cm_home/default"
    echo agy >"$cm_home/engine"
    for cmd in issue go; do
        cm_run "$cmd" 5
        [[ "$cm_status" -eq 1 && "$cm_err" == "codeo: $cmd: --sandbox does not support agy; use --container" ]] || fail "saved default, $cmd: exit $cm_status: $cm_err"
    done
    [[ ! -s "$cm_dir/calls" ]] || fail "made calls: $(cat "$cm_dir/calls")"
    cm_run issue 5 fix/x --sandbox --engine claude
    [[ "$cm_status" -eq 0 ]] || fail "claude sandbox: exit $cm_status: $cm_err"
    expect_call "codeo-sandbox.sh issue 5 fix/x pwd=$cm_home"
}

t_shell_and_open_home_resolve_the_engine() {
    cm_setup "$current"
    printf '#!/bin/bash\n' >"$cm_dir/bin/agy"
    chmod +x "$cm_dir/bin/agy"
    rm "$cm_dir/bin/claude"
    local c
    for c in shell open; do
        rm -f "$cm_dir/host_mode"
        cm_run "$c" home
        expect_host_mode agy "$c home on an agy-only host"
    done
}

t_agy_by_path_alone_says_so() {
    local note='codeo: engine: agy, because agy is on PATH and claude is not; to choose, run: codeo engine claude|agy'
    cm_setup "$current"
    printf '#!/bin/bash\n' >"$cm_dir/bin/agy"
    chmod +x "$cm_dir/bin/agy"
    rm "$cm_dir/bin/claude"
    cm_run engine
    [[ "$cm_out" == agy && "$cm_err" == "$note" ]] || fail "path alone: '$cm_out' / '$cm_err'"
    ANTIGRAVITY_AGENT=1 cm_run engine
    [[ -z "$cm_err" ]] || fail "ANTIGRAVITY_AGENT: $cm_err"
    CODEO_HOST_MODE=agy cm_run engine
    [[ -z "$cm_err" ]] || fail "environment: $cm_err"
    cm_run home --engine agy
    [[ "$cm_err" != *'codeo: engine:'* ]] || fail "flag: $cm_err"
    echo agy >"$cm_home/engine"
    cm_run engine
    [[ -z "$cm_err" ]] || fail "saved: $cm_err"
}

t_shell_and_open_home_export_only_agy() {
    cm_setup "$current"
    local c
    for c in shell open; do
        rm -f "$cm_dir/host_mode"
        cm_run "$c" home
        expect_host_mode unset "$c home under claude"
        CODEO_HOST_MODE=claude cm_run "$c" home
        expect_host_mode claude "$c home keeps the caller's own value"
    done
}

t_gate_honours_the_saved_agy_engine() {
    cm_setup "$current"
    local agy="$cm_dir/agy"
    mkdir -p "$agy/codeo/scripts"
    : >"$agy/codeo/scripts/lock.sh"
    printf '#!/bin/bash\necho "gate under ${CODEO_HOST_MODE-unset}"\n' >"$agy/codeo/scripts/gate.sh"
    rm -f "$cm_dir/bin/jq" # upd_plugin_root needs a jq on PATH; the real one is in sys/
    echo agy >"$cm_home/engine"
    CODEO_AGY_PLUGINS_DIR=$agy cm_run gate status
    [[ "$cm_status" -eq 0 && "$cm_out" == 'gate under agy' ]] || fail "exit $cm_status, out '$cm_out', err $cm_err"
}

t_gate_execs_the_plugin_gate_sh() {
    cm_setup "$current"
    local root="$cm_dir/plugin"
    mkdir -p "$root/scripts"
    : >"$root/scripts/lock.sh"
    printf '#!/bin/bash\nprintf "gate:%%s\\n" "$@"\nexit 7\n' >"$root/scripts/gate.sh"
    CODEO_ROOT=$root cm_run gate run 12 --dry-run
    [[ "$cm_status" -eq 7 ]] || fail "exit $cm_status, want 7"
    [[ "$cm_out" == $'gate:run\ngate:12\ngate:--dry-run' ]] || fail "arguments: $cm_out"
    [[ ! -s "$cm_dir/calls" ]] || fail "made calls: $(cat "$cm_dir/calls")"
}

t_gate_without_a_plugin_exits_4() {
    cm_setup "$current"
    local root="$cm_dir/noplugin"
    mkdir -p "$root/scripts"
    : >"$root/scripts/lock.sh" # a plugin root without scripts/gate.sh
    CODEO_ROOT=$root cm_run gate status
    [[ "$cm_status" -eq 4 ]] || fail "exit $cm_status, want 4"
    [[ "$cm_err" == 'codeo: gate: cannot find the codeo plugin; install it, or set CODEO_ROOT to its directory' ]] || fail "stderr: $cm_err"
    CODEO_ROOT=$cm_dir/nowhere cm_run gate status
    [[ "$cm_status" -eq 4 ]] || fail "no root: exit $cm_status, want 4"
    [[ "$cm_err" == 'codeo: gate: cannot find the codeo plugin; '* ]] || fail "no root: stderr: $cm_err"
}

t_runs_from_any_directory() {
    cm_setup "$current"
    cd "$cm_dir/h"
    cm_run issue 5 fix/x
    cd "$repo"
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
}

t_issue_with_branch() {
    cm_setup "$current"
    cm_run issue 5 fix/x
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status"
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
    ! grep -qE '^git .*(clone|for-each-ref|fetch)' "$cm_dir/calls" || fail "branch lookup run with a branch given"
}

t_issue_accepts_valid_branch() {
    cm_setup "$current"
    cm_run issue 7 a/b.c-d
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh issue 7 a/b.c-d pwd=$cm_home"
}

t_issue_rebuild_flag() {
    cm_setup "$current"
    cm_run issue 5 fix/x --rebuild --container
    expect_call "codeo-container.sh issue 5 fix/x --rebuild pwd=$cm_home"
    cm_setup "$current-2"
    printf 'fix/x\n' >"$cm_dir/branches"
    printf 'fix/x\n' >"$cm_dir/has"
    cm_run issue 5 --rebuild
    expect_call "codeo-container.sh issue 5 fix/x --rebuild pwd=$cm_home"
}

t_the_image_check_fix_text_is_accepted_with_a_sandbox_default() {
    cm_setup "$current"
    cm_run default sandbox
    printf 'fix/x\n' >"$cm_dir/branches"
    printf 'fix/x\n' >"$cm_dir/has"
    cm_run issue 5 --container --rebuild
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh issue 5 fix/x --rebuild pwd=$cm_home"
}

t_issue_verbose_flag_sets_codeo_verbose_and_is_not_forwarded() {
    local args
    for args in "5 feat/5-x --verbose" "5 --verbose feat/5-x"; do
        cm_setup "$current"
        # shellcheck disable=SC2086
        cm_run issue $args
        [[ "$cm_status" -eq 0 ]] || fail "issue $args: exit $cm_status, err: $cm_err"
        expect_call "codeo-container.sh issue 5 feat/5-x pwd=$cm_home"
        [[ "$(cat "$cm_dir/verbose_seen")" == 1 ]] || fail "issue $args: CODEO_VERBOSE is $(cat "$cm_dir/verbose_seen"), want 1"
    done
}

t_home_verbose_flag_in_either_order() {
    local args want
    for args in "--verbose" "--verbose --rebuild" "--rebuild --verbose"; do
        cm_setup "$current"
        # shellcheck disable=SC2086
        cm_run home $args
        [[ "$cm_status" -eq 0 ]] || fail "home $args: exit $cm_status, err: $cm_err"
        want="codeo-container.sh home pwd=$cm_home"
        [[ "$args" == *--rebuild* ]] && want="codeo-container.sh home --rebuild pwd=$cm_home"
        expect_call "$want"
        [[ "$(cat "$cm_dir/verbose_seen")" == 1 ]] || fail "home $args: CODEO_VERBOSE is $(cat "$cm_dir/verbose_seen"), want 1"
    done
}

t_codeo_verbose_env_is_passed_through() {
    local v
    for v in 1 0; do
        cm_setup "$current"
        CODEO_VERBOSE=$v cm_run issue 5 feat/5-x
        [[ "$cm_status" -eq 0 ]] || fail "CODEO_VERBOSE=$v: exit $cm_status, err: $cm_err"
        [[ "$(cat "$cm_dir/verbose_seen")" == "$v" ]] || fail "CODEO_VERBOSE=$v: the script saw $(cat "$cm_dir/verbose_seen")"
    done
}

t_verbose_is_rejected_where_it_does_not_apply() {
    expect_usage shell home --verbose
    expect_usage rm 5 --verbose
}

t_help_lists_verbose() {
    local c page
    for c in go issue home; do
        cm_setup "$current"
        cm_run "$c" --help
        [[ "$cm_status" -eq 0 ]] || fail "$c --help: exit $cm_status"
        page=$cm_out
        section=$(sed -n '/^SYNOPSIS$/,/^DESCRIPTION$/p' <<<"$page")
        grep -qF -- '--verbose' <<<"$section" || fail "$c: SYNOPSIS lacks --verbose"
        section=$(sed -n '/^OPTIONS$/,/^EXIT STATUS$/p' <<<"$page")
        grep -qF -- '--verbose' <<<"$section" || fail "$c: OPTIONS lacks --verbose"
        section=$(sed -n '/^ENVIRONMENT$/,/^EXAMPLES$/p' <<<"$page")
        grep -qF 'CODEO_VERBOSE' <<<"$section" || fail "$c: ENVIRONMENT lacks CODEO_VERBOSE"
    done
}

t_home_bad_flag_usage() { expect_usage home --bogus; }

t_issue_branch_lookup_one() {
    cm_setup "$current"
    printf 'feat/a\nfeat/b\n' >"$cm_dir/branches"
    printf 'feat/b\n' >"$cm_dir/has"
    cm_run issue 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh issue 5 feat/b pwd=$cm_home"
    grep -q '^git .*clone --bare -q --filter=blob:none https://github.com/kbajpai/codeo.git ' "$cm_dir/calls" || fail "no blob-less bare clone"
    grep -q 'fetch -q --prune origin' "$cm_dir/calls" || fail "no fetch"
}

t_issue_lookup_none() {
    cm_setup "$current"
    printf 'feat/a\n' >"$cm_dir/branches"
    cm_run issue 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "stderr not one line: $cm_err"
    [[ "$cm_err" == "codeo: "* ]] || fail "stderr lacks 'codeo: ' prefix: $cm_err"
    grep -q '5' <<<"$cm_err" || fail "stderr does not name the issue: $cm_err"
    expect_no_script
}

t_issue_lookup_several() {
    cm_setup "$current"
    printf 'feat/a\nfeat/b\n' >"$cm_dir/branches"
    printf 'feat/a\nfeat/b\n' >"$cm_dir/has"
    cm_run issue 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "stderr not one line: $cm_err"
    [[ "$cm_err" == "codeo: "* ]] || fail "stderr lacks 'codeo: ' prefix: $cm_err"
    { grep -q 'feat/a' <<<"$cm_err" && grep -q 'feat/b' <<<"$cm_err"; } || fail "stderr does not name both: $cm_err"
    expect_no_script
}

t_shell_container() {
    cm_setup "$current"
    printf 'codeo-alice-2bd806c9-5\n' >"$cm_dir/docker_out"
    cm_run shell 5
    expect_call "codeo-container.sh shell 5 pwd=$cm_home"
    cm_setup "$current-2"
    cm_run shell home
    expect_call "codeo-container.sh shell home pwd=$cm_home"
    ! grep -q '^\(git\|docker\|sbx\) ' "$cm_dir/calls" || fail "lookup called for shell home"
}

t_first_use_downloads() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local f
    for f in .devcontainer/codeo-container.sh .sbx/codeo-sandbox.sh; do
        grep -q "^curl --connect-timeout 10 --max-time 60 -fsSL -o $cm_home/.* https://raw.githubusercontent.com/kbajpai/codeo/main/$f\$" "$cm_dir/calls" || fail "no download of $f"
    done
    ! grep -q 'codeo-serve.sh\|codeo-pool.sh' "$cm_dir/calls" || fail "home fetched a serve script"
    [[ -f "$cm_home/codeo-container.sh" && -f "$cm_home/codeo-sandbox.sh" ]] || fail "scripts not installed"
}

t_creates_home() {
    cm_setup "$current"
    rm -rf "$cm_home"
    cm_run home
    [[ -f "$cm_home/codeo-container.sh" ]] || fail "home not created and populated"
}

# expect_short_usage <err> [<synopsis>]: the usage error is two lines: "usage: " and the called command's one synopsis line (the generic line
# when none is given), then the Try line.
expect_short_usage() {
    local want=${2:-codeo <command> [args]}
    local try=codeo w2
    w2=$(cut -d" " -f2 <<<"$want")
    [[ "$w2" == "<command>" ]] || try="codeo $w2"
    [[ "$1" == "usage: $want"$'\n'"Try '$try --help' for more information." ]] || fail "usage is not the short form of $want: $1"
}

t_help_lists_commands() {
    cm_setup "$current"
    cm_run help
    [[ "$cm_status" -eq 0 ]] || fail "help exit $cm_status, want 0"
    local c
    for c in home issue shell open list ls rm default update completion help; do
        grep -qw "$c" <<<"$cm_out" || fail "help does not name $c"
    done
    grep -q 'export PATH="$HOME/.local/bin:$PATH"' <<<"$cm_out" || fail "help lacks the PATH line"
    cm_run list --help
    grep -qF stderr <<<"$cm_out" && grep -q '^  1 ' <<<"$cm_out" || fail "list --help does not say a failed listing warns on stderr and exits 1: $cm_out"
    [[ ! -s "$cm_dir/calls" ]] || fail "help made calls"
}

t_executable_bash() {
    local mode
    mode=$(git -C "$repo" ls-files -s .devcontainer/codeo | cut -d' ' -f1)
    [[ "$mode" == 100755 ]] || fail "mode is '$mode', want 100755"
    [[ "$(head -n1 "$script")" == '#!/usr/bin/env bash' ]] || fail "first line is not '#!/usr/bin/env bash'"
}

t_suite_covers() {
    jq -e '.suites[] | select(.name == "tests" or .name == "shell") | .paths | any(. == ".devcontainer/**" or . == ".devcontainer/codeo")' \
        "$repo/.codeo/config.json" >/dev/null || fail "tests suite does not cover .devcontainer/codeo"
}

t_exit_status_passthrough() {
    cm_setup "$current"
    echo 7 >"$cm_dir/status"
    cm_run home
    [[ "$cm_status" -eq 7 ]] || fail "exit $cm_status, want 7"
}

t_download_failure() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    touch "$cm_dir/curl_fail"
    cm_run home
    [[ "$cm_status" -ne 0 ]] || fail "exit 0 after a failed download"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "stderr not one codeo: line: $cm_err"
    ! compgen -G "$cm_home/*.part" >/dev/null || fail ".part left behind"
    expect_no_script
}

t_download_not_script() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    printf '<html>404</html>\n' >"$cm_dir/curl_body"
    cm_run home
    [[ "$cm_status" -ne 0 ]] || fail "exit 0 for a non-script download"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "stderr not one codeo: line: $cm_err"
    ! compgen -G "$cm_home/*.part" >/dev/null || fail ".part left behind"
    [[ ! -e "$cm_home/codeo-container.sh" ]] || fail "bad file installed"
    expect_no_script
}

t_lookup_clone_atomic() {
    cm_setup "$current"
    mkdir -p "$cm_home/.lookup.git.part"
    touch "$cm_home/.lookup.git.part/stale"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    cm_run issue 5
    local target
    target=$(grep -o "clone --bare .* $cm_home/\.lookup\.[^ ]*\$" "$cm_dir/calls" | sed 's/.* //') || true
    [[ -n "$target" && "$target" != "$cm_home/.lookup.git" && "$target" != "$cm_home/.lookup.git.part" ]] ||
        fail "clone not into a temporary .lookup.* directory: $(tr '\n' '|' <"$cm_dir/calls")"
    [[ ! -e "$target" ]] || fail "temporary clone directory left behind"
    [[ -d "$cm_home/.lookup.git" ]] || fail "no .lookup.git"
    [[ ! -e "$cm_home/.lookup.git/stale" ]] || fail "stale part read as the clone"
}

t_lookup_checks_file_without_blob() {
    cm_setup "$current"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    cm_run issue 5
    grep -qF -- "rev-parse -q --verify refs/heads/feat/a:.codeo/5/init.md" "$cm_dir/calls" || fail "no rev-parse --verify: $(tr '\n' '|' <"$cm_dir/calls")"
    ! grep -q "cat-file" "$cm_dir/calls" || fail "cat-file fetches a blob"
}

t_concurrent_first_use() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    touch "$cm_dir/slow"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    local pid1 pid2 s1=0 s2=0 f
    env -i HOME="$cm_dir/h" CODEO_HOME="$cm_home" PATH="$cm_dir/bin:$cm_dir/sys" \
        "$bash_abs" "$script" issue 5 >"$cm_dir/out1" 2>"$cm_dir/err1" &
    pid1=$!
    env -i HOME="$cm_dir/h" CODEO_HOME="$cm_home" PATH="$cm_dir/bin:$cm_dir/sys" \
        "$bash_abs" "$script" issue 5 >"$cm_dir/out2" 2>"$cm_dir/err2" &
    pid2=$!
    wait "$pid1" || s1=$?
    wait "$pid2" || s2=$?
    [[ "$s1" -eq 0 && "$s2" -eq 0 ]] || fail "exit $s1 and $s2: $(cat "$cm_dir/err1" "$cm_dir/err2")"
    for f in codeo-container.sh codeo-sandbox.sh; do
        [[ -s "$cm_home/$f" && "$(head -c2 "$cm_home/$f")" == "#!" ]] || fail "$f missing or not a script"
    done
    [[ -d "$cm_home/.lookup.git" ]] || fail "no .lookup.git"
    [[ -z "$(find "$cm_home" -maxdepth 1 -name ".lookup.*" ! -name .lookup.git ! -name .lookup.lock)" ]] || fail "temporary .lookup.* left behind"
    ! compgen -G "$cm_home/.lookup.git?*" >/dev/null || fail ".lookup.git.* left behind"
    ! compgen -G "$cm_home/*.part" >/dev/null || fail ".part left behind"
    ! compgen -G "$cm_home/.codeo-*" >/dev/null || fail ".codeo-* left behind"
    [[ "$(grep -c '^git clone' "$cm_dir/calls")" -eq 1 ]] || fail "clones: $(grep -c '^git clone' "$cm_dir/calls")"
}

t_lookup_repoints_clone_at_url() {
    cm_setup "$current"
    mkdir -p "$cm_home/.lookup.git"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    CODEO_REPO_URL=https://example.test/new.git cm_run issue 5
    local set fetch
    set=$(grep -n "remote set-url origin https://example.test/new.git$" "$cm_dir/calls" | head -1 | cut -d: -f1) || true
    fetch=$(grep -n "fetch -q --prune origin" "$cm_dir/calls" | head -1 | cut -d: -f1) || true
    [[ -n "$set" && -n "$fetch" && "$set" -lt "$fetch" ]] || fail "set-url not before fetch: $(tr '\n' '|' <"$cm_dir/calls")"
}

t_lookup_uses_lstrip() {
    cm_setup "$current"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    cm_run issue 5
    grep -q 'for-each-ref --format=%(refname:lstrip=2) refs/heads' "$cm_dir/calls" || fail "no lstrip=2"
}

t_issue_sandbox_flag() {
    cm_setup "$current"
    cm_run issue 5 fix/x --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh issue 5 fix/x pwd=$cm_home"
}

t_issue_default_sandbox() {
    cm_setup "$current"
    cm_run default sandbox
    cm_run issue 5 fix/x
    expect_call "codeo-sandbox.sh issue 5 fix/x pwd=$cm_home"
    cm_setup "$current-2"
    echo sandbox >"$cm_home/default"
    cm_run issue 5 fix/x --container
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
    cm_setup "$current-3"
    echo bogus >"$cm_home/default"
    cm_run issue 5 fix/x
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
}

t_issue_rebuild_sandbox_usage() {
    expect_usage issue 5 fix/x --rebuild --sandbox
    expect_usage issue 5 --container --sandbox
}

t_default_show_and_save() {
    cm_setup "$current"
    cm_run default
    [[ "$cm_out" == container ]] || fail "no file: printed '$cm_out'"
    cm_run default sandbox
    [[ "$(cat "$cm_home/default")" == sandbox ]] || fail "default not saved"
    cm_run default
    [[ "$cm_out" == sandbox ]] || fail "printed '$cm_out', want sandbox"
    expect_usage default bogus
    expect_usage default sandbox extra
}

t_shell_sandbox() {
    cm_setup "$current"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\ncodeo-55 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
}

t_shell_neither() {
    cm_setup "$current"
    printf 'NAME AGENT STATUS\ncodeo-55 claude running\n' >"$cm_dir/sbx_out"
    printf 'codeo-6\n' >"$cm_dir/docker_out"
    cm_run shell 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "not one line: $cm_err"
    grep -q 'codeo issue 5' <<<"$cm_err" || fail "does not name codeo issue 5: $cm_err"
    expect_no_script
}

t_shell_both() {
    cm_setup "$current"
    printf 'codeo-alice-2bd806c9-5\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "not one line: $cm_err"
    { grep -q -- '--container' <<<"$cm_err" && grep -q -- '--sandbox' <<<"$cm_err"; } || fail "no flags named: $cm_err"
    expect_no_script
    cm_run shell 5 --sandbox
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
    cm_run shell --container 5
    expect_call "codeo-container.sh shell 5 pwd=$cm_home"
}

t_shell_container_found() {
    cm_setup "$current"
    printf 'codeo-alice-2bd806c9-5\n' >"$cm_dir/docker_out"
    cm_run shell 5
    expect_call "codeo-container.sh shell 5 pwd=$cm_home"
}

t_open_sandbox() {
    cm_setup "$current"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run open 5
    expect_call "codeo-sandbox.sh open 5 pwd=$cm_home"
}

t_open_container_runs_codeo_container_open() {
    cm_setup "$current"
    printf 'codeo-alice-2bd806c9-5\n' >"$cm_dir/docker_out"
    cm_run open 5
    expect_call "codeo-container.sh open 5 pwd=$cm_home"
    cm_run open --container 5
    expect_call "codeo-container.sh open 5 pwd=$cm_home"
}

t_open_home_runs_codeo_container_open_home() {
    cm_setup "$current"
    cm_run open home
    expect_call "codeo-container.sh open home pwd=$cm_home"
    ! grep -q '^\(git\|docker\|sbx\) ' "$cm_dir/calls" || fail "lookup called for open home"
}

t_open_container_passes_override() {
    cm_setup "$current"
    printf 'codeo-alice-2bd806c9-5\n' >"$cm_dir/docker_out"
    cm_run open 5 --override "pairing with Sam"
    expect_call "codeo-container.sh open 5 --override pairing with Sam pwd=$cm_home"
}

t_open_pool_host_is_not_supported() {
    cm_setup "$current"
    cp "$repo/.devcontainer/codeo-pool.sh" "$cm_home/codeo-pool.sh"
    printf 'b eng 10.0.0.2 22\n' >"$cm_home/pool.conf"
    printf 'serve: holds codeo-alice-2bd806c9-5\n' >"$cm_dir/ssh_out"
    cat >"$cm_dir/bin/ssh" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "ssh $*" >>"$d/calls"
case "$*" in *'serve env'*) exit 0 ;; esac
cat "$d/ssh_out"
STUB
    chmod +x "$cm_dir/bin/ssh"
    cm_run open 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "not one line: $cm_err"
    [[ "$cm_err" == "codeo: codeo-5 is on pool host b; open does not support pool hosts" ]] || fail "wrong text: $cm_err"
    grep -q '^ssh ' "$cm_dir/calls" || fail "the pool was not asked"
    ! grep -q "bash -lc 'codeo open" "$cm_dir/calls" || fail "open was run on the holder"
    expect_no_script
}

t_open_sandbox_is_unchanged() {
    cm_setup "$current"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run open 5 --sandbox
    expect_call "codeo-sandbox.sh open 5 pwd=$cm_home"
}

t_open_sandbox_without_a_flag_asks_for_the_login_as_before() {
    # detect_kind builds the container name from the login, so a flagless open needs it, as it did before this change;
    # --sandbox does not.
    cm_setup "$current"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    STUB_LOGIN= cm_run open 5
    [[ "$cm_status" -eq 1 && "$cm_err" == *"cannot tell who you are"* ]] || fail "exit $cm_status, err: $cm_err"
    expect_no_script
    STUB_LOGIN= cm_run open 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "--sandbox: exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh open 5 pwd=$cm_home"
}

t_open_home_with_a_flag_is_usage() {
    expect_usage open home --sandbox
    expect_usage open home --container
    expect_usage open home --override why
}

t_open_sandbox_with_override_is_usage() {
    cm_setup "$current"
    cm_run open 5 --sandbox --override why
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh open 5 --override why pwd=$cm_home"
}

t_run_path_has_no_host_programs() {
    cm_setup "$current"
    # A real docker, sbx, git or curl on the host's PATH must not be visible to a run.
    local fake="$scratch/hostbin" n out
    mkdir -p "$fake"
    for n in docker sbx git curl; do printf '#!/bin/bash\necho host-%s\n' "$n" >"$fake/$n"; chmod +x "$fake/$n"; done
    rm -f "$cm_dir/bin/docker" "$cm_dir/bin/sbx" "$cm_dir/bin/git" "$cm_dir/bin/curl"
    out=$(PATH="$fake:$PATH" env -i PATH="$cm_dir/bin:$cm_dir/sys" "$bash_abs" -c 'command -v docker sbx git curl' 2>&1) || true
    [[ -z "$out" ]] || fail "a run's PATH finds host programs: $out"
    PATH="$fake:$PATH" cm_run list
    [[ "$cm_status" -eq 1 && "$cm_err" == "codeo: neither docker nor sbx is installed"* ]] || fail "list: $cm_status $cm_err"
}

t_no_docker_program() {
    cm_setup "$current"
    rm -f "$cm_dir/bin/docker"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
}

t_sandbox_uses_home_clone() {
    cm_setup "$current"
    mkdir -p "$cm_dir/h/codeo-5"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cd "$cm_dir/h"
    cm_run shell 5
    cd "$repo"
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
}

# list_cell <line> <column> [<next column>]: the cell of a codeo list line under a column of the header (the first line of
# $cm_out), found by the header's offsets, without its padding.
list_cell() {
    local hdr=${cm_out%%$'\n'*} pre nx cell
    pre=${hdr%%"$2"*}
    cell=${1:${#pre}}
    if [[ -n "${3:-}" ]]; then
        nx=${hdr%%"$3"*}
        cell=${1:${#pre}:$((${#nx} - ${#pre}))}
    fi
    cell=${cell%"${cell##*[! ]}"}
    printf '%s' "$cell"
}

# list_line <text>: the line of $cm_out that holds the text.
list_line() {
    local l
    while IFS= read -r l; do
        if [[ "$l" == *"$1"* ]]; then printf '%s' "$l"; return 0; fi
    done <<<"$cm_out"
    fail "no line with '$1': $cm_out"
}

t_list_rows() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    local t=$'\t'
    printf 'codeo-alice-2bd806c9-140\texited\tExited (0) 2 days ago\ncodeo-home\trunning\tUp 1 hour\ncodeo-bob-81b637d8-home\trunning\tUp 1 hour\ncodeo-alice-2bd806c9-home\trunning\tUp 4 hours\ncodeo-alice-2bd806c9-131\trunning\tUp 3 hours\ncodeo-alice-2bd806c9-9\tpaused\tUp 5 minutes (Paused)\ncodeo-alice-2bd806c9-10\trestarting\tRestarting (1) 3 seconds ago\nother\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    printf 'img%scodeo-alice-2bd806c9-131\n' "$t" >"$cm_dir/dinfo_codeo-alice-2bd806c9-131"
    printf 'fix/a\nclean\n0\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-131"
    printf 'main\ndirty\n0\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-home"
    printf 'NAME AGENT STATUS\ncodeo-133 claude running\ncodeo-12 claude stopped\ncodeo-5 claude running (detached)\nnotcodeo-7 claude running\n' >"$cm_dir/sbx_out"
    printf 'feat/s\n' >"$cm_dir/gbranch_codeo-133"
    mkdir -p "$cm_home/codeo-133"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local want
    local ws=$cm_home/codeo-133 w_h w_d w_v
    printf -v w_h '%-*s' ${#ws} WORKSPACE
    printf -v w_d '%-*s' ${#ws} -
    printf -v w_v '%-*s' ${#ws} codeo-alice-2bd806c9-131
    want="ISSUE  KIND       NAME                       $w_h  STATE       UP/AGE              TREE   BRANCH
home   container  codeo-alice-2bd806c9-home  $w_d  running     4 hours             dirty  main
#9     container  codeo-alice-2bd806c9-9     $w_d  paused      5 minutes (Paused)  -      -
#10    container  codeo-alice-2bd806c9-10    $w_d  restarting  3 seconds           -      -
#131   container  codeo-alice-2bd806c9-131   $w_v  running     3 hours             clean  fix/a
#140   container  codeo-alice-2bd806c9-140   $w_d  stopped     2 days              -      -
#5     sandbox    codeo-5                    $w_d  detached    -                   -      -
#12    sandbox    codeo-12                   $w_d  stopped     -                   -      -
#133   sandbox    codeo-133                  $ws  running     -                   -      feat/s"
    [[ "$cm_out" == "$want" ]] || fail "output: $cm_out"
    ! grep -qE '^(docker (start|run|stop|rm|exec codeo-alice-2bd806c9-(140|9|10) )|sbx exec|curl)' "$cm_dir/calls" || fail "started something: $(cat "$cm_dir/calls")"
    [[ ! -e "$cm_home/codeo-container.sh" ]] || fail "downloaded a script"
    grep -q "^git -C $cm_home/codeo-133 branch --show-current" "$cm_dir/calls" || fail "no sandbox branch read"
    ! grep -qE '^git .* (status|rev-list)( |$)' "$cm_dir/calls" || fail "host git status or rev-list ran: $(cat "$cm_dir/calls")"
    grep -q '^docker exec codeo-alice-2bd806c9-131 bash -c ' "$cm_dir/calls" || fail "no container probe"
    [[ "$(grep -c '^docker inspect --format .*Mounts' "$cm_dir/calls")" -eq 1 ]] || fail "not one batched inspect: $(cat "$cm_dir/calls")"
}

t_list_shows_own_home_first() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    printf 'codeo-alice-2bd806c9-3\trunning\tUp 1 hour\ncodeo-alice-2bd806c9-home\trunning\tUp 2 hours\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    printf 'main\nclean\n1\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-home"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local second
    second=$(sed -n 2p <<<"$cm_out")
    [[ "$second" == home\ * ]] || fail "home not first: $cm_out"
    [[ "$(list_cell "$second" KIND NAME)" == container && "$(list_cell "$second" NAME WORKSPACE)" == codeo-alice-2bd806c9-home && "$(list_cell "$second" BRANCH)" == main ]] || fail "home row: $second"
    grep -q '^docker exec codeo-alice-2bd806c9-home bash -c .*/workspaces/codeo-home$' "$cm_dir/calls" || fail "no probe of codeo-home: $(cat "$cm_dir/calls")"
}

t_list_never_shows_another_owners_home() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    printf 'codeo-bob-home\trunning\tUp 1 hour\ncodeo-home\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == "no issue containers or sandboxes" ]] || fail "output: $cm_out"
    ! grep -q '^docker exec' "$cm_dir/calls" || fail "ran something in it: $(cat "$cm_dir/calls")"
}

t_list_empty() {
    cm_setup "$current"
    list_stubs
    printf 'codeo-home\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status"
    [[ "$cm_out" == "no issue containers or sandboxes" ]] || fail "output: $cm_out"
}

t_list_no_programs() {
    cm_setup "$current"
    rm -f "$cm_dir/bin/docker" "$cm_dir/bin/sbx"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "stderr not one codeo: line: $cm_err"
}

t_list_docker_down() {
    cm_setup "$current"
    list_stubs
    touch "$cm_dir/docker_fail"
    printf 'Cannot connect to the Docker daemon\nsecond line\n' >"$cm_dir/docker_err"
    printf 'NAME AGENT STATUS\ncodeo-133 claude running\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_out" == $'ISSUE  KIND     NAME       WORKSPACE  STATE    UP/AGE  TREE  BRANCH\n#133   sandbox  codeo-133  -          running  -       -     -' ]] || fail "output: $cm_out"
    [[ "$cm_err" == $'codeo: could not list docker containers\n  Cannot connect to the Docker daemon' ]] || fail "stderr: $cm_err"
    cm_setup "$current-2"
    rm -f "$cm_dir/bin/sbx"
    printf 'codeo-alice-2bd806c9-4\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    list_stubs
    cm_run list
    [[ "$(list_cell "$(list_line '#4')" KIND NAME)" == container && "$cm_status" -eq 0 && -z "$cm_err" ]] || fail "sbx missing: $cm_status $cm_out $cm_err"
}

t_list_sbx_down() {
    cm_setup "$current"
    list_stubs
    sbx_down_stub
    printf 'daemon not running\n' >"$cm_dir/sbx_err"
    printf 'codeo-alice-2bd806c9-4\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(list_cell "$(list_line '#4')" KIND NAME)" == container ]] || fail "output: $cm_out"
    [[ "$cm_err" == $'codeo: could not list sbx sandboxes\n  daemon not running' ]] || fail "stderr: $cm_err"
}

t_list_worktree_down() {
    # 1. Failing worktree script (multi-line stderr) alongside docker container and sbx sandbox rows.
    cm_setup "$current"
    list_stubs
    printf 'codeo-alice-2bd806c9-4\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\ncodeo-133 claude running\n' >"$cm_dir/sbx_out"
    cat >"$cm_home/codeo-worktree.sh" <<'STUB'
#!/bin/bash
printf 'worktree: cannot tell who you are\nsecond line\n' >&2
exit 1
STUB
    chmod +x "$cm_home/codeo-worktree.sh"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "multi-line failure: exit $cm_status, want 1"
    [[ "$(list_cell "$(list_line '#4')" KIND NAME)" == container ]] || fail "missing container row: $cm_out"
    [[ "$(list_cell "$(list_line '#133')" KIND NAME)" == sandbox ]] || fail "missing sandbox row: $cm_out"
    [[ "$cm_err" == $'codeo: could not list worktrees\n  worktree: cannot tell who you are' ]] || fail "stderr: $cm_err"

    # 2. Partial stdout row followed by stderr failure: partial worktree row is dropped and stderr reason is reported.
    cat >"$cm_home/codeo-worktree.sh" <<'STUB'
#!/bin/bash
printf '1\t9\t#9\tworktree\tcodeo-9\t/tmp/wt/codeo-9\tready\t1h\tclean\tfeat/9\n'
printf 'worktree: metadata corrupt\n' >&2
exit 1
STUB
    chmod +x "$cm_home/codeo-worktree.sh"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "partial stdout failure: exit $cm_status, want 1"
    [[ "$(list_cell "$(list_line '#4')" KIND NAME)" == container ]] || fail "partial: missing container: $cm_out"
    [[ "$(list_cell "$(list_line '#133')" KIND NAME)" == sandbox ]] || fail "partial: missing sandbox: $cm_out"
    ! grep -qF '#9' <<<"$cm_out" || fail "partial worktree row leaked into output: $cm_out"
    [[ "$cm_err" == $'codeo: could not list worktrees\n  worktree: metadata corrupt' ]] || fail "partial stderr: $cm_err"

    # 3. Failing worktree script with empty stderr and empty docker/sbx: empty stdout, single warning line, exit 1.
    : >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cat >"$cm_home/codeo-worktree.sh" <<'STUB'
#!/bin/bash
exit 1
STUB
    chmod +x "$cm_home/codeo-worktree.sh"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "silent failure: exit $cm_status, want 1"
    [[ -z "$cm_out" ]] || fail "silent failure printed stdout: $cm_out"
    [[ "$cm_err" == "codeo: could not list worktrees" ]] || fail "silent failure stderr: $cm_err"

    # 4. Neither docker nor sbx installed, worktree script fails: reports worktree error, not missing programs.
    cm_setup "$current-no-progs"
    rm -f "$cm_dir/bin/docker" "$cm_dir/bin/sbx"
    cat >"$cm_home/codeo-worktree.sh" <<'STUB'
#!/bin/bash
printf 'worktree: CODEO_WORKTREE_ROOT must be an absolute path\n' >&2
exit 1
STUB
    chmod +x "$cm_home/codeo-worktree.sh"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "no-progs failure: exit $cm_status, want 1"
    [[ -z "$cm_out" ]] || fail "no-progs failure printed stdout: $cm_out"
    [[ "$cm_err" == $'codeo: could not list worktrees\n  worktree: CODEO_WORKTREE_ROOT must be an absolute path' ]] || fail "no-progs stderr: $cm_err"

    # 5. --pool-rows mode: container rows still print, worktree error reported on stderr, exit 1.
    cm_setup "$current-pool-rows"
    list_stubs
    printf 'codeo-alice-2bd806c9-4\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    cat >"$cm_home/codeo-worktree.sh" <<'STUB'
#!/bin/bash
printf 'worktree: pool worker failure\n' >&2
exit 1
STUB
    chmod +x "$cm_home/codeo-worktree.sh"
    cm_run list --pool-rows
    [[ "$cm_status" -eq 1 ]] || fail "pool-rows failure: exit $cm_status, want 1"
    grep -qF $'\t#4\tcontainer\tcodeo-alice-2bd806c9-4\t' <<<"$cm_out" || fail "pool-rows missing container: $cm_out"
    [[ "$cm_err" == $'codeo: could not list worktrees\n  worktree: pool worker failure' ]] || fail "pool-rows stderr: $cm_err"

    # 6. Succeeding worktree script (even with stray stderr): exit 0, empty stderr, all three kinds listed cleanly.
    cm_setup "$current-ok"
    list_stubs
    printf 'codeo-alice-2bd806c9-4\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\ncodeo-133 claude running\n' >"$cm_dir/sbx_out"
    cat >"$cm_home/codeo-worktree.sh" <<'STUB'
#!/bin/bash
printf 'hint: stray git note\n' >&2
printf '1\t9\t#9\tworktree\tcodeo-9\t/tmp/wt/codeo-9\tready\t1h\tclean\tfeat/9\n'
exit 0
STUB
    chmod +x "$cm_home/codeo-worktree.sh"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "success case: exit $cm_status, err: $cm_err"
    [[ -z "$cm_err" ]] || fail "success case wrote stderr: $cm_err"
    [[ "$(list_cell "$(list_line '#4')" KIND NAME)" == container ]] || fail "ok: missing container: $cm_out"
    [[ "$(list_cell "$(list_line '#9')" KIND NAME)" == worktree ]] || fail "ok: missing worktree: $cm_out"
    [[ "$(list_cell "$(list_line '#133')" KIND NAME)" == sandbox ]] || fail "ok: missing sandbox: $cm_out"
}

t_list_one_down_nothing_shown() {
    cm_setup "$current"
    list_stubs
    touch "$cm_dir/docker_fail"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ -z "$cm_out" ]] || fail "printed on stdout: $cm_out"
    [[ "$cm_err" == "codeo: could not list docker containers" ]] || fail "stderr: $cm_err"
    cm_setup "$current-2"
    list_stubs
    touch "$cm_dir/docker_fail"
    rm -f "$cm_dir/bin/sbx"
    cm_run list
    [[ "$cm_status" -eq 1 && -z "$cm_out" ]] || fail "docker only, failing: $cm_status $cm_out"
    grep -q 'could not list docker containers' <<<"$cm_err" || fail "no warning: $cm_err"
}

t_shell_listing_down_nothing_found() {
    detect_down_setup "$current"
    cm_run shell 5
    expect_could_not_ask
    expect_no_script
}

t_shell_docker_down_sandbox_found() {
    cm_setup "$current"
    list_stubs
    touch "$cm_dir/docker_fail"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -q 'could not list docker containers' <<<"$cm_err" || fail "no warning: $cm_err"
    grep -q 'as the other kind; pick one with --container or --sandbox' <<<"$cm_err" || fail "no die: $cm_err"
    expect_no_script
}

t_shell_docker_down_sandbox_flag() {
    cm_setup "$current"
    list_stubs
    touch "$cm_dir/docker_fail"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5 --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
}

t_home_rebuild_twice_usage() { expect_usage home --rebuild --rebuild; }

t_lookup_quiet_git() {
    cm_setup "$current"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    cm_run issue 5
    grep -q '^git clone --bare -q ' "$cm_dir/calls" || fail "clone not quiet: $(cat "$cm_dir/calls")"
    grep -q 'fetch -q --prune origin' "$cm_dir/calls" || fail "fetch not quiet"
}

t_lookup_branch_list_failure() {
    cm_setup "$current"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    touch "$cm_dir/foreach_fail"
    cm_run issue 5
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    grep -q 'could not list branches of' <<<"$cm_err" || fail "stderr: $cm_err"
    expect_no_script
}

t_credentials_in_the_repo_url_never_reach_a_message() {
    local url f
    for url in 'https://alice:s3cr3t@github.com/o/n.git' 'https://s3cr3t@github.com/o/n.git' 'https://alice:s3@cr3t@github.com/o/n.git'; do
        for f in clone_fail seturl_fail fetch_fail foreach_fail; do
            rm -rf "${scratch:?}/$current"
            cm_setup "$current"
            printf 'feat/a\n' >"$cm_dir/branches"
            printf 'feat/a\n' >"$cm_dir/has"
            if [[ "$f" == seturl_fail || "$f" == fetch_fail || "$f" == foreach_fail ]]; then mkdir -p "$cm_home/.lookup.git"; fi
            touch "$cm_dir/$f"
            CODEO_REPO_URL=$url cm_run issue 5
            [[ "$cm_status" -ne 0 ]] || fail "$f: exit 0"
            grep -q 'could not' <<<"$cm_err" || fail "$f: no message: $cm_err"
            [[ "$f" == foreach_fail ]] || grep -q 'unable to access' <<<"$cm_err" || fail "$f: git's own error was not relayed: $cm_err"
            if grep -q 's3cr3t\|cr3t@' "$cm_dir/out" "$cm_dir/err"; then fail "$f/$url: a credential reached the output: $cm_err"; fi
        done
    done
}

t_help_names_kind_flags() {
    cm_setup "$current"
    local c w
    for w in shell open rm; do
        cm_run "$w" --help
        case "$w" in
            shell) c='shell home|<N> [--container|--sandbox|--worktree] [--runtime container|worktree]' ;;
            open) c='open home|<N> [--container|--sandbox|--worktree] [--runtime container|worktree] [--override <words>]' ;;
            rm) c='rm <N> [--force] [--container|--sandbox|--worktree] [--runtime container|worktree]' ;;
        esac
        grep -qF -- "$c" <<<"$cm_out" || fail "help $w lacks '$c'"
    done
    cm_run frob
    expect_short_usage "$cm_err"
    cm_run rm
    expect_short_usage "$cm_err" "codeo rm <N> [--force] [--container|--sandbox|--worktree] [--runtime container|worktree] [--override <words>]"
}

t_shell_ignores_another_owners_legacy_named_container() {
    cm_setup "$current"
    list_stubs
    printf 'codeo-12\n' >"$cm_dir/docker_out"
    printf 'bob\n' >"$cm_dir/downer_codeo-12"
    cm_run shell 12
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "not one line: $cm_err"
    grep -q 'codeo issue 12' <<<"$cm_err" || fail "does not name codeo issue 12: $cm_err"
    ! grep -q '^docker exec' "$cm_dir/calls" || fail "ran docker exec: $(tr '\n' '|' <"$cm_dir/calls")"
    expect_no_script
}

t_resolve_reads_no_label_when_the_listing_fails() {
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/ps_fail" "$cm_dir/fetch_fail"
    cm_run rm 12 --container
    ! grep -q 'codeo.owner.* codeo-12$' "$cm_dir/calls" || fail "read the legacy label: $(tr '\n' '|' <"$cm_dir/calls")"
}

# t_comments_within_120_columns: a comment line of .devcontainer/codeo is at most 120 columns (code lines may be longer).
t_comments_within_120_columns() {
    local long
    long=$(awk '/^[[:space:]]*#/ && length($0) > 120 { printf "%d(%d) ", NR, length($0) }' "$repo/.devcontainer/codeo") || true
    [[ -z "$long" ]] || fail "comment lines over 120 columns: $long"
}

t_list_extra_args_usage() { expect_usage list now; }

# t_ls_is_list: codeo ls (with --verbose and --full) prints the same stdout and stderr and exits the same as codeo list,
# with both programs listing and with docker failing.
t_ls_is_list() {
    cm_setup "$current"
    list_stubs
    printf 'codeo-alice-2bd806c9-131\trunning\tUp 3 hours\ncodeo-alice-2bd806c9-140\texited\tExited (0) 2 days ago\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\ncodeo-133 claude running\n' >"$cm_dir/sbx_out"
    local a want_out want_err want_status
    for a in "" --verbose --full; do
        cm_run list $a
        want_out=$cm_out want_err=$cm_err want_status=$cm_status
        [[ "$want_status" -eq 0 && "$want_out" == ISSUE* ]] || fail "list $a: $want_status $want_out"
        cm_run ls $a
        [[ "$cm_out" == "$want_out" ]] || fail "ls $a stdout differs from list: $cm_out"
        [[ "$cm_err" == "$want_err" ]] || fail "ls $a stderr differs from list: $cm_err"
        [[ "$cm_status" -eq "$want_status" ]] || fail "ls $a exit $cm_status, list $want_status"
    done
    touch "$cm_dir/docker_fail"
    printf 'Cannot connect to the Docker daemon\n' >"$cm_dir/docker_err"
    cm_run list
    want_out=$cm_out want_err=$cm_err want_status=$cm_status
    [[ "$want_status" -eq 1 ]] || fail "list with docker down exit $want_status, want 1"
    cm_run ls
    [[ "$cm_out" == "$want_out" && "$cm_err" == "$want_err" && "$cm_status" -eq 1 ]] || fail "ls with docker down differs: $cm_status $cm_out $cm_err"
}

# t_ls_help_forms: codeo ls --help, -h and help ls print the ls page, which says it is the same as list; a bad argument
# prints the ls usage line.
t_ls_help_forms() {
    cm_setup "$current"
    local f first
    for f in "ls --help" "ls -h" "help ls"; do
        cm_run $f
        [[ "$cm_status" -eq 0 ]] || fail "$f exit $cm_status"
        first=$(sed -n '2p' <<<"$cm_out")
        [[ "$first" == "  codeo ls - "* ]] || fail "$f: NAME line is '$first'"
        grep -qF 'codeo ls is the same command as codeo list' <<<"$cm_out" || fail "$f: the page does not say it is codeo list: $cm_out"
        grep -qxF '  codeo ls [--verbose | --full]' <<<"$cm_out" || fail "$f: SYNOPSIS lacks the ls line"
        ! grep -q '^  codeo list' <<<"$cm_out" || fail "$f: a line still starts with codeo list"
    done
    cm_run ls --nope
    [[ "$cm_status" -eq 2 ]] || fail "ls --nope exit $cm_status, want 2"
    [[ "$cm_err" == "usage: codeo ls [--verbose | --full]"$'\n'"Try 'codeo ls --help' for more information."* ]] || fail "ls --nope: $cm_err"
    [[ ! -s "$cm_dir/calls" ]] || fail "ls help made calls"
}

# t_ls_usage_survives_a_early_reader: short_usage keeps the SYNOPSIS line however the scheduler splits the writer and the
# reader of the help page (a pipe let sed's early exit kill the writer with SIGPIPE under pipefail).
t_ls_usage_survives_a_early_reader() {
    cm_setup "$current"
    local i c
    for i in $(seq 1 40); do
        for c in ls list; do
            cm_run $c --nope
            [[ "$cm_err" == "usage: codeo $c [--verbose | --full]"$'\n'* ]] || fail "round $i: $c --nope: $cm_err"
        done
    done
}

# t_list_sandbox_clone_is_never_hashed: a sandbox clone is writable by the sandbox, and git status or rev-list there can run
# a filter or program its config names, so list only checks the repository and reads the branch; TREE is -.
t_list_sandbox_clone_is_never_hashed() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    : >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\ncodeo-8 claude running\n' >"$cm_dir/sbx_out"
    mkdir -p "$cm_home/codeo-8"
    printf 'feat/8\n' >"$cm_dir/gbranch_codeo-8"
    printf ' M f\n' >"$cm_dir/gstatus_codeo-8"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -qE '^git .* (status|rev-list)( |$)' "$cm_dir/calls" || fail "a host git status or rev-list ran: $(cat "$cm_dir/calls")"
    grep -q "^git -C $cm_home/codeo-8 rev-parse " "$cm_dir/calls" || fail "no rev-parse: $(cat "$cm_dir/calls")"
    grep -q "^git -C $cm_home/codeo-8 branch --show-current" "$cm_dir/calls" || fail "no branch read: $(cat "$cm_dir/calls")"
    [[ "$(list_cell "$(list_line '#8 ')" TREE BRANCH)" == - ]] || fail "TREE is not -: $cm_out"
    [[ "$(list_cell "$(list_line '#8 ')" BRANCH)" == feat/8 ]] || fail "BRANCH not shown: $cm_out"
}

t_host_kinds_exact_name() {
    cm_setup "$current"
    printf 'codeo-50\ncodeo-home\n' >"$cm_dir/docker_out"
    cm_run shell 5
    [[ "$cm_status" -eq 1 ]] || fail "codeo-50 matched codeo-5: exit $cm_status"
    expect_no_script
    cm_setup "$current-2"
    printf 'NAME AGENT STATUS\ncodeo-9 codeo-5 running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    [[ "$cm_status" -eq 1 ]] || fail "codeo-5 in column 2 matched: exit $cm_status"
    expect_no_script
}

# The plugin root the update line reads must be the one .devcontainer/scripts/codeo-root.sh prints, in all of
# these registry and CODEO_ROOT states.
t_plugin_root_matches_codeo_root_sh() {
    local new=9.9.9 scen entries want v
    local reg
    for scen in a b c d e f g h i j k l m; do
        update_setup "$current"
        update_codeo_body "$new" >"$cm_dir/body_codeo"
        rm -f "$cm_dir/bin/jq"
        reg="$cm_dir/h/.claude/plugins/installed_plugins.json"
        mkdir -p "$cm_dir/h/.claude/plugins" "$cm_dir/proj/.devcontainer/scripts" "$cm_dir/proj/.codeo" "$cm_dir/elsewhere"
        for v in 1.0.1 1.0.2 1.0.3 1.0.4 1.0.5; do
            mkdir -p "$cm_dir/pl/$v/scripts" "$cm_dir/pl/$v/.claude-plugin"
            echo '#!/bin/bash' >"$cm_dir/pl/$v/scripts/lock.sh"
            printf '{"version":"%s"}\n' "$v" >"$cm_dir/pl/$v/.claude-plugin/plugin.json"
        done
        mkdir -p "$cm_dir/bad"
        cp "$repo/.devcontainer/scripts/codeo-root.sh" "$repo/.devcontainer/scripts/host-mode.sh" "$cm_dir/proj/.devcontainer/scripts/"
        git -C "$cm_dir/proj" init -q 2>/dev/null || fail "git init"
        cm_cwd="$cm_dir/proj"
        local mine="{\"projectPath\":\"$cm_dir/proj\",\"installPath\":\"$cm_dir/pl/1.0.1\"}"
        local noproj="{\"installPath\":\"$cm_dir/pl/1.0.2\"}"
        local foreign="{\"projectPath\":\"$cm_dir/elsewhere\",\"installPath\":\"$cm_dir/pl/1.0.3\"}"
        local env_root="" mode="" agent="" conv=""
        rm -rf "$cm_dir/agy"
        case "$scen" in
            a) entries="$foreign,$mine,$noproj" ;;
            b) entries="{\"projectPath\":\"$cm_dir/proj/\",\"installPath\":\"$cm_dir/pl/1.0.1\"}" ;;
            c) entries="$foreign" ;;
            d) entries="$foreign,$noproj" ;;
            e) entries="$noproj,$mine" ;;
            f) entries="{\"projectPath\":\"$cm_dir/proj\"},$noproj" ;;
            g) entries="$mine"; env_root="$cm_dir/pl/1.0.4" ;;
            h) entries="$mine"; env_root="$cm_dir/bad" ;;
            # agy: its own plugin folder, never the claude registry (k: none installed there; l: a bad mode).
            i) entries="$mine"; mode=agy ;;
            j) entries="$mine"; agent=1 ;;
            k) entries="$mine"; mode=agy ;;
            l) entries="$mine"; mode=gemini ;;
            m) entries="$mine"; conv=c1 ;;
        esac
        case "$scen" in
            i | j | m)
                mkdir -p "$cm_dir/agy" && cp -r "$cm_dir/pl/1.0.5" "$cm_dir/agy/codeo"
                # agy's manifest is the plugin.json at the top.
                cp "$cm_dir/pl/1.0.5/.claude-plugin/plugin.json" "$cm_dir/agy/codeo/plugin.json"
                ;;
        esac
        printf '{"plugins":{"codeo@codeo":[%s]}}\n' "$entries" >"$reg"
        want=$(cd "$cm_dir/proj" && env -i HOME="$cm_dir/h" PATH="$cm_dir/sys:$mirror" CODEO_AGY_PLUGINS_DIR="$cm_dir/agy" CODEO_HOST_MODE="$mode" \
            ANTIGRAVITY_AGENT="$agent" ANTIGRAVITY_CONVERSATION_ID="$conv" ${env_root:+CODEO_ROOT="$env_root"} bash .devcontainer/scripts/codeo-root.sh 2>/dev/null) || want=""
        case "$scen" in
            i | j | m) [[ "$want" == "$cm_dir/agy/codeo" ]] || fail "($scen) script printed '$want', not the agy install" ;;
            k | l) [[ -z "$want" ]] || fail "($scen) script printed '$want', want nothing" ;;
        esac
        CODEO_AGY_PLUGINS_DIR="$cm_dir/agy" CODEO_HOST_MODE="$mode" ANTIGRAVITY_AGENT="$agent" ANTIGRAVITY_CONVERSATION_ID="$conv" CODEO_ROOT="$env_root"
        cm_run update
        unset CODEO_ROOT CODEO_AGY_PLUGINS_DIR CODEO_HOST_MODE ANTIGRAVITY_AGENT ANTIGRAVITY_CONVERSATION_ID
        [[ "$cm_status" -eq 0 ]] || fail "($scen) exit $cm_status: $cm_err"
        if [[ -n "$want" ]]; then
            v=$(jq -r .version "$want/.claude-plugin/plugin.json")
            [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new and the installed plugin is v$v; see docs/updating.md" ]] || fail "($scen) script printed $want (v$v); update said: $cm_out"
        else
            [[ "$cm_out" != *"installed plugin"* ]] || fail "($scen) script failed; update said: $cm_out"
        fi
    done
}

# bootstrap_page: where codeo writes its own man page when it is missing (#264).
bootstrap_page() { printf '%s\n' "$cm_dir/h/.local/share/man/man1/codeo.1"; }

# repo_page_body: the repository's codeo.1 without its codeo-template stamp line, the text codeo embeds.
repo_page_body() {
    if [[ "$(head -n 1 "$repo/.devcontainer/codeo.1")" == '.\" codeo-template:'* ]]; then
        tail -n +2 "$repo/.devcontainer/codeo.1"
    else
        cat "$repo/.devcontainer/codeo.1"
    fi
}

t_bootstrap_installs_a_missing_man_page() {
    cm_setup "$current"
    cm_run help
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
    repo_page_body >"$cm_dir/expected"
    cmp -s "$cm_dir/expected" "$(bootstrap_page)" || fail "page missing or different"
    [[ "$(mode_of "$(bootstrap_page)")" == 644 ]] || fail "mode is not 644"
    [[ -z "$(find "$cm_dir/h/.local/share/man/man1" -name '.codeo*')" ]] || fail "temporary file left"
}

t_bootstrap_leaves_an_existing_page() {
    cm_setup "$current"
    mkdir -p "$cm_dir/h/.local/share/man/man1"
    printf 'mine\n' >"$(bootstrap_page)"
    cm_run list
    [[ "$(cat "$(bootstrap_page)")" == mine ]] || fail "page changed"
}

t_bootstrap_without_home_is_silent() {
    cm_setup "$current"
    cm_run help
    local status=$cm_status out=$cm_out err=$cm_err
    rm -rf "$cm_dir/h/.local"
    printf '#!/bin/bash\nHOME=\nexport HOME\nexec "%s" "%s" "$@"\n' "$bash_abs" "$script" >"$cm_dir/wrap"
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    cm_run help
    [[ "$cm_status" == "$status" && "$cm_out" == "$out" && "$cm_err" == "$err" ]] || fail "differs from the run with HOME set: $cm_err"
    [[ ! -e "$(bootstrap_page)" ]] || fail "wrote a page"
}

t_bootstrap_unwritable_is_silent() {
    cm_setup "$current"
    : >"$cm_dir/h/.local"
    cm_run help
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
    [[ -z "$(find "$cm_dir/h" -name '.codeo*')" ]] || fail "temporary file left"
}

t_bootstrap_is_skipped_by_update() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(cat "$(bootstrap_page)")" == '.TH TEST 1' ]] || fail "page is not the downloaded one"
}

t_bootstrap_is_skipped_for_the_update_completion_run() {
    cm_setup "$current"
    env -i HOME="$cm_dir/h" CODEO_NO_MAN_PAGE=1 PATH="$cm_dir/bin:$cm_dir/sys" "$bash_abs" "$script" completion bash >"$cm_dir/out" 2>"$cm_dir/err" ||
        fail "exit $?: $(cat "$cm_dir/err")"
    [[ ! -e "$(bootstrap_page)" ]] || fail "wrote the page with CODEO_NO_MAN_PAGE set"
    env -i HOME="$cm_dir/h" PATH="$cm_dir/bin:$cm_dir/sys" "$bash_abs" "$script" completion bash >"$cm_dir/out" 2>"$cm_dir/err" ||
        fail "exit $?: $(cat "$cm_dir/err")"
    [[ -e "$(bootstrap_page)" ]] || fail "the run without CODEO_NO_MAN_PAGE did not write the page"
}

t_one_update_from_a_codeo_without_the_man_page_installs_it() {
    update_setup "$current"
    [[ $(grep -c 'codeo\.1' "$repo/tests/fixtures/codeo-1.0.12") == 0 ]] || fail "the fixture mentions codeo.1"
    cp "$repo/tests/fixtures/codeo-1.0.12" "$cm_dir/inst/codeo"
    cp "$script" "$cm_dir/body_codeo"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "update: exit $cm_status: $cm_err"
    [[ ! -e "$(bootstrap_page)" ]] || fail "the old command installed a page"
    cmp -s "$script" "$cm_dir/inst/codeo" || fail "codeo was not replaced by the current one"
    cm_run help
    [[ "$cm_status" -eq 0 ]] || fail "help: exit $cm_status: $cm_err"
    repo_page_body >"$cm_dir/expected"
    cmp -s "$cm_dir/expected" "$(bootstrap_page)" || fail "page missing or different after the next command"
    cksum <"$(bootstrap_page)" >"$cm_dir/sum"
    cm_run help
    [[ "$cm_status" -eq 0 ]] || fail "second help: exit $cm_status: $cm_err"
    [[ "$(cksum <"$(bootstrap_page)")" == "$(cat "$cm_dir/sum")" ]] || fail "page changed on the second command"
}

t_first_use_downloads_codeo_host() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    cm_run home
    grep -q "^curl --connect-timeout 10 --max-time 60 -fsSL -o $cm_home/.* https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-host.sh\$" "$cm_dir/calls" || fail "no download of codeo-host.sh"
    [[ -x "$cm_home/codeo-host.sh" ]] || fail "codeo-host.sh not installed executable"
}

t_relative_overrides_made_absolute() {
    cm_setup "$current"
    mkdir -p "$cm_dir/w"
    cd "$cm_dir/w"
    CODEO_CONTEXT=./ctx CODEO_SBX_IMAGE=pin cm_run home
    cd "$repo"
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local e
    e=$(cat "$cm_dir/env" 2>/dev/null || true)
    case $e in
        "ctx=$cm_dir/w/./ctx img=$cm_dir/w/pin "* | "ctx=$cm_dir/w/ctx img=$cm_dir/w/pin "*) ;;
        *) fail "env is '$e'" ;;
    esac
    cm_setup "$current-2"
    CODEO_SBX=mysbx cm_run home
    e=$(cat "$cm_dir/env" 2>/dev/null || true)
    [[ "$e" == *" sbx=mysbx" ]] || fail "bare CODEO_SBX changed: '$e'"
    mkdir -p "$cm_dir/w"
    cd "$cm_dir/w"
    CODEO_SBX=./mysbx cm_run home
    cd "$repo"
    e=$(cat "$cm_dir/env" 2>/dev/null || true)
    case $e in
        *" sbx=$cm_dir/w/./mysbx" | *" sbx=$cm_dir/w/mysbx") ;;
        *) fail "relative CODEO_SBX not made absolute: '$e'" ;;
    esac
}

# home_untouched: nothing but .git is in the ~/codeo checkout of the collision case.
home_untouched() {
    local extra
    extra=$(ls -A "$cm_dir/h/codeo" | grep -vxF .git || true)
    [[ -z "$extra" ]] || fail "$1 wrote into ~/codeo: $extra"
}

t_home_checkout_collision() {
    cm_setup "$current"
    mkdir -p "$cm_dir/h/codeo/.git"
    cm_nohome=1 cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "list with git clone at ~/codeo: exit $cm_status, err: $cm_err"
    home_untouched list
    cm_nohome=1 cm_run default sandbox
    [[ "$cm_status" -eq 0 ]] || fail "default sandbox with git clone at ~/codeo: exit $cm_status, err: $cm_err"
    home_untouched default
    [[ "$(cat "$cm_dir/h/.local/share/codeo/default")" == sandbox ]] || fail "default not written to XDG home"
    cm_nohome=1 cm_run default
    [[ "$cm_status" -eq 0 && "$cm_out" == sandbox ]] || fail "default read: exit $cm_status out='$cm_out' err='$cm_err'"
    cm_nohome=1 cm_run default bogus
    [[ "$cm_status" -eq 2 ]] || fail "default bogus: exit $cm_status, want 2"
    grep -q "^usage:" "$cm_dir/err" || fail "default bogus: no usage"
    home_untouched "default bogus"
    cm_nohome=1 cm_run help
    [[ "$cm_status" -eq 0 ]] || fail "help: exit $cm_status, want 0"
    cm_nohome=1 cm_run rm 5 --bogus
    [[ "$cm_status" -eq 2 ]] || fail "rm --bogus: exit $cm_status, want 2"
    grep -q '^usage:' "$cm_dir/err" || fail "rm --bogus: no usage"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "with CODEO_HOME: exit $cm_status, err: $cm_err"
}

t_home_checkout_collision_stops_go_and_sandbox_done() {
    cm_setup "$current"
    mkdir -p "$cm_dir/h/codeo/.git" "$cm_dir/h/.local/share/codeo"
    printf '#!/bin/bash\necho "codeo-sandbox.sh $* pwd=$PWD" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/h/.local/share/codeo/codeo-sandbox.sh"
    printf '#!/bin/bash\nexit 0\n' >"$cm_dir/h/.local/share/codeo/codeo-host.sh"
    chmod +x "$cm_dir/h/.local/share/codeo/codeo-sandbox.sh" "$cm_dir/h/.local/share/codeo/codeo-host.sh"
    cm_nohome=1 cm_run issue 5 feat/5-x --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "issue --sandbox with git clone at ~/codeo: exit $cm_status, err: $cm_err"
    home_untouched "issue --sandbox"
    expect_call "codeo-sandbox.sh issue 5 feat/5-x pwd=$cm_dir/h/.local/share/codeo"
}

t_home_checkout_collision_git_file() {
    cm_setup "$current"
    mkdir -p "$cm_dir/h/codeo"
    echo "gitdir: elsewhere" >"$cm_dir/h/codeo/.git"
    cm_nohome=1 cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "list with .git file at ~/codeo: exit $cm_status, err: $cm_err"
    home_untouched list
    cm_nohome=1 cm_run default sandbox
    [[ "$cm_status" -eq 0 ]] || fail "default with .git file at ~/codeo: exit $cm_status, err: $cm_err"
    home_untouched default
    [[ "$(cat "$cm_dir/h/.local/share/codeo/default")" == sandbox ]] || fail "default not written to XDG home"
    cm_nohome=1 cm_run default bogus
    [[ "$cm_status" -eq 2 ]] || fail "default bogus: exit $cm_status, want 2"
    grep -q '^usage:' "$cm_dir/err" || fail "default bogus: no usage"
    home_untouched "default bogus"
}

t_home_dir_xdg_and_legacy_precedence() {
    # 1. Fresh host: uses ~/.local/share/codeo and never creates ~/codeo.
    cm_setup "$current-fresh"
    cm_nohome=1 cm_run default sandbox
    [[ "$cm_status" -eq 0 ]] || fail "fresh: exit $cm_status, err: $cm_err"
    [[ "$(cat "$cm_dir/h/.local/share/codeo/default")" == sandbox ]] || fail "fresh: default not in ~/.local/share/codeo"
    [[ ! -e "$cm_dir/h/codeo" ]] || fail "fresh: ~/codeo was created"

    # 2. XDG_DATA_HOME override (with trailing slash) and relative XDG_DATA_HOME ignored.
    cm_setup "$current-xdg"
    XDG_DATA_HOME="$cm_dir/xdg/" cm_nohome=1 cm_run default sandbox
    [[ "$cm_status" -eq 0 ]] || fail "xdg: exit $cm_status, err: $cm_err"
    [[ "$(cat "$cm_dir/xdg/codeo/default")" == sandbox ]] || fail "xdg: default not in \$XDG_DATA_HOME/codeo"
    [[ ! -e "$cm_dir/h/codeo" && ! -e "$cm_dir/h/.local/share/codeo" ]] || fail "xdg: created fallback dirs"
    XDG_DATA_HOME="rel/xdg" cm_nohome=1 cm_run default container
    [[ "$cm_status" -eq 0 ]] || fail "rel xdg: exit $cm_status, err: $cm_err"
    [[ "$(cat "$cm_dir/h/.local/share/codeo/default")" == container ]] || fail "rel xdg: did not fall back to ~/.local/share/codeo"

    # 3. Legacy ~/codeo (existing dir without .git) wins over XDG_DATA_HOME.
    cm_setup "$current-legacy"
    mkdir -p "$cm_dir/h/codeo"
    XDG_DATA_HOME="$cm_dir/xdg" cm_nohome=1 cm_run default sandbox
    [[ "$cm_status" -eq 0 ]] || fail "legacy: exit $cm_status, err: $cm_err"
    [[ "$(cat "$cm_dir/h/codeo/default")" == sandbox ]] || fail "legacy: default not in ~/codeo"
    [[ ! -e "$cm_dir/xdg/codeo" && ! -e "$cm_dir/h/.local/share/codeo" ]] || fail "legacy: wrote XDG dir"

    # 4. Explicit CODEO_HOME always wins over both legacy ~/codeo and XDG_DATA_HOME.
    cm_setup "$current-explicit"
    mkdir -p "$cm_dir/h/codeo"
    XDG_DATA_HOME="$cm_dir/xdg" cm_run default sandbox
    [[ "$cm_status" -eq 0 ]] || fail "explicit: exit $cm_status, err: $cm_err"
    [[ "$(cat "$cm_home/default")" == sandbox ]] || fail "explicit: default not in CODEO_HOME"
    [[ ! -e "$cm_dir/h/codeo/default" && ! -e "$cm_dir/xdg/codeo" ]] || fail "explicit: wrote outside CODEO_HOME"
}

t_default_mkdir_failure_is_one_line() {
    cm_setup "$current"
    : >"$cm_dir/file"
    cm_home="$cm_dir/file/sub"
    cm_run default sandbox
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == "codeo: could not create $cm_home" ]] || fail "stderr is '$cm_err'"
}

t_relative_codeo_home() {
    cm_setup "$current"
    cd "$cm_dir"
    cm_status=0
    env -i HOME="$cm_dir/h" CODEO_HOME=home PATH="$cm_dir/bin:$cm_dir/sys" \
        "$bash_abs" "$script" home >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    cd "$repo"
    cm_err=$(cat "$cm_dir/err")
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh home pwd=$cm_home"
}

t_relative_codeo_home_rm() {
    cm_setup "$current"
    cd "$cm_dir"
    cm_status=0
    env -i HOME="$cm_dir/h" CODEO_HOME=home PATH="$cm_dir/bin:$cm_dir/sys" \
        "$bash_abs" "$script" rm 5 --sandbox >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    cd "$repo"
    cm_err=$(cat "$cm_dir/err")
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh end 5 pwd=$cm_home"
    [[ "$cm_err" != *mktemp* ]] || fail "stderr names mktemp: $cm_err"
    [[ "$cm_err" != *home/home* ]] || fail "stderr names home/home: $cm_err"
}

t_home_unset() {
    cm_setup "$current"
    cm_status=0
    env -i PATH="$cm_dir/bin:$cm_dir/sys" "$bash_abs" "$script" help >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    [[ "$cm_status" -eq 0 ]] || fail "help with HOME unset: exit $cm_status, err: $(cat "$cm_dir/err")"
    grep -q 'export PATH=' "$cm_dir/out" || fail "help lacks the PATH line"
    cm_status=0
    env -i PATH="$cm_dir/bin:$cm_dir/sys" "$bash_abs" "$script" home >"$cm_dir/out" 2>"$cm_dir/err" || cm_status=$?
    cm_err=$(cat "$cm_dir/err")
    [[ "$cm_status" -eq 1 && "$cm_err" == "codeo: set CODEO_HOME or HOME" ]] || fail "home: $cm_status $cm_err"
    [[ ! -s "$cm_dir/calls" ]] || fail "made calls: $(cat "$cm_dir/calls")"
}

t_home_dir_uncreatable() {
    cm_setup "$current"
    : >"$cm_dir/afile"
    cm_home="$cm_dir/afile/sub"
    cm_run home
    [[ "$cm_status" -eq 1 && "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: could not create $cm_home" ]] ||
        fail "$cm_status $cm_err"
    [[ ! -s "$cm_dir/calls" ]] || fail "made calls: $(cat "$cm_dir/calls")"
}

t_rebuild_saved_sandbox_usage() {
    cm_setup "$current"
    echo sandbox >"$cm_home/default"
    cm_run issue 5 fix/x --rebuild
    [[ "$cm_status" -eq 2 ]] || fail "exit $cm_status, want 2"
    grep -q '^usage:' "$cm_dir/err" || fail "no usage: line"
    grep -q '^codeo: --rebuild applies only to a container' "$cm_dir/err" || fail "no reason: $cm_err"
    [[ ! -s "$cm_dir/calls" ]] || fail "made calls: $(cat "$cm_dir/calls")"
}

t_shell_home_sandbox_usage() { expect_usage shell home --sandbox; }

t_codeo_has_no_readlink_f() {
    local f hit
    for f in "$script" "$(repo_root)/templates/containers/.devcontainer/codeo"; do
        hit=$(grep -vE '^[[:space:]]*#' "$f" | grep -nF 'readlink -f') || hit=''
        [[ -z "$hit" ]] || fail "$f uses readlink -f: $hit"
    done
}

t_codeo_sbx_honoured() {
    cm_setup "$current"
    mkdir -p "$cm_dir/alt"
    rm -f "$cm_dir/bin/sbx"
    cat >"$cm_dir/alt/mysbx" <<'STUB'
#!/bin/bash
d=${0%/alt/*}
echo "mysbx $*" >>"$d/calls"
printf 'NAME AGENT STATUS\ncodeo-5 claude running\n'
STUB
    chmod +x "$cm_dir/alt/mysbx"
    CODEO_SBX="$cm_dir/alt/mysbx" cm_run shell 5
    [[ "$cm_status" -eq 0 ]] || fail "shell: exit $cm_status, err: $cm_err"
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
    grep -qx 'mysbx ls' "$cm_dir/calls" || fail "CODEO_SBX not used by host_kinds"
    : >"$cm_dir/calls"
    CODEO_SBX="$cm_dir/alt/mysbx" cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "list: exit $cm_status, err: $cm_err"
    grep -q '^#5 .*sandbox' <<<"$cm_out" || fail "list lacks the sandbox: $cm_out"
    grep -qx 'mysbx ls' "$cm_dir/calls" || fail "CODEO_SBX not used by list"
}

t_issue_lookup_invalid_branch() {
    cm_setup "$current"
    printf 'feat/a b\n' >"$cm_dir/branches"
    printf 'feat/a b\n' >"$cm_dir/has"
    cm_run issue 5
    [[ "$cm_status" -eq 1 && "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: "* ]] || fail "$cm_status $cm_err"
    grep -qF 'is not a name codeo accepts; pass a branch: codeo issue 5 <branch>' <<<"$cm_err" || fail "stderr: $cm_err"
    expect_no_script
}

t_issue_yes_passthrough() {
    cm_setup "$current"
    cm_run issue 152 b --yes
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    expect_call "codeo-container.sh issue 152 b --yes pwd=$cm_home"
    cm_setup "$current-2"
    cm_run issue 152 b --rebuild --yes --container
    expect_call "codeo-container.sh issue 152 b --rebuild --yes pwd=$cm_home"
    cm_setup "$current-3"
    cm_run issue 152 --sandbox b --yes
    expect_call "codeo-sandbox.sh issue 152 b --yes pwd=$cm_home"
}

t_yes_refused_elsewhere() {
    expect_usage home --yes
    expect_usage shell 5 --yes
    expect_usage open 5 --yes
    expect_usage list --yes
    expect_usage rm 5 --yes
    expect_usage default --yes
    expect_usage update --yes
}

t_usage_and_help_list_yes() {
    cm_setup "$current"
    cm_run issue --help
    grep -qF 'issue <N> [<branch>] [--rebuild] [--container|--sandbox|--worktree] [--runtime container|worktree] [--host <name>] [--caps <c1,c2,...>] [--engine claude|agy] [--yes]' <<<"$cm_out" || fail "help lacks --yes: $cm_out"
    cm_run issue
    expect_short_usage "$cm_err" "codeo issue <N> [<branch>] [--rebuild] [--container|--sandbox|--worktree] [--runtime container|worktree] [--host <name>] [--caps <c1,c2,...>] [--engine claude|agy] [--yes] [--verbose] [--allow-privileged] [--allow-branch-container] [--override <words>]"
}

t_version_flags_print_the_constant() {
    cm_setup "$current"
    local f want
    want=$(jq -r .version "$repo/.claude-plugin/plugin.json")
    for f in --version -v; do
        cm_run "$f"
        [[ "$cm_status" -eq 0 ]] || fail "$f: exit $cm_status, want 0"
        [[ "$cm_out" == "codeo $want" ]] || fail "$f: stdout '$cm_out', want 'codeo $want'"
        [[ -z "$cm_err" ]] || fail "$f: stderr '$cm_err', want empty"
        [[ ! -s "$cm_dir/calls" ]] || fail "$f: made calls: $(cat "$cm_dir/calls")"
    done
}

t_version_equals_plugin_json() {
    local want got f
    want=$(jq -r .version "$repo/.claude-plugin/plugin.json")
    for f in .devcontainer/codeo templates/containers/.devcontainer/codeo; do
        got=$(sed -n 's/^CODEO_VERSION=//p' "$repo/$f")
        [[ "$got" == "$want" ]] || fail "$f: CODEO_VERSION is '$got', plugin.json says '$want'"
    done
}

t_version_extra_args_usage() {
    expect_usage --version x
    expect_usage -v x
}

t_help_and_usage_list_version() {
    cm_setup "$current"
    cm_run help
    grep -qF -- '--version, -v' <<<"$cm_out" || fail "help lacks --version: $cm_out"
    cm_run
    expect_short_usage "$cm_err"
}

t_keychain_locked_stops_before_any_call() {
    cm_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    echo 36 >"$cm_dir/security_status"
    cm_clone "$cm_dir/clone" home
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run go 5
    [[ $cm_status -eq 1 ]] || fail "status $cm_status"
    local want="codeo: go: home: the login keychain is locked, and claude on this host reads it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db"
    [[ "${cm_err##*$'\n'}" == "$want" ]] || fail "stderr: $cm_err"
    [[ "$(cat "$cm_dir/calls")" == "security show-keychain-info $cm_dir/h/Library/Keychains/login.keychain-db" ]] ||
        fail "calls: $(cat "$cm_dir/calls")"
}

t_home_go_and_done_refuse_on_a_worker() {
    cm_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    printf 'name=w1\n' >"$cm_home/serve.conf"
    local c
    for c in "home" "home --rebuild" "go 5" "done 5"; do
        # shellcheck disable=SC2086
        cm_run $c
        [[ $cm_status -eq 1 ]] || fail "$c: status $cm_status"
        local want="codeo: ${c%% *}: this host is a worker (w1); run codeo ${c%% *} on the controller"
        [[ "$cm_err" == "$want" ]] || fail "$c: stderr: $cm_err"
        [[ -z "$cm_out" ]] || fail "$c: stdout: $cm_out"
    done
    expect_no_script
    [[ ! -s "$cm_dir/calls" ]] || fail "calls: $(cat "$cm_dir/calls")"
    printf 'role=worker\n' >"$cm_home/serve.conf"
    cm_run done 5
    [[ "$cm_err" == "codeo: done: this host is a worker (unnamed); run codeo done on the controller" ]] || fail "unnamed: $cm_err"
}

t_home_go_and_done_go_on_on_a_controller_and_an_unconfigured_host() {
    cm_setup "$current"
    printf 'kind=installed\nname=local\n' >"$cm_home/serve.conf"
    cm_run home
    [[ $cm_status -eq 0 ]] || fail "controller home: $cm_status: $cm_err"
    expect_call "codeo-container.sh home pwd=$cm_home"
    cm_run go 5
    if grep -q 'this host is a worker' <<<"$cm_err"; then fail "controller go refused: $cm_err"; fi
    cm_run done 5
    if grep -q 'this host is a worker' <<<"$cm_err"; then fail "controller done refused: $cm_err"; fi
    cm_setup "$current-u"
    cm_run home
    [[ $cm_status -eq 0 ]] || fail "unconfigured home: $cm_status: $cm_err"
    cm_run done 5
    if grep -q 'this host is a worker' <<<"$cm_err"; then fail "unconfigured done refused: $cm_err"; fi
}

t_a_worker_still_runs_issue_shell_and_rm() {
    cm_setup "$current"
    printf 'name=w1\n' >"$cm_home/serve.conf"
    local c
    for c in "issue 5" "shell 5" "rm 5"; do
        # shellcheck disable=SC2086
        cm_run $c
        if grep -q 'this host is a worker' <<<"$cm_err"; then fail "$c refused: $cm_err"; fi
    done
}

t_keychain_unlocked_goes_on() {
    cm_setup "$current"
    cm_keychain
    echo Darwin >"$cm_dir/uname_out"
    cm_clone "$cm_dir/clone" home
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run go 5
    if grep -q "keychain is locked" <<<"$cm_err"; then fail "keychain line present: $cm_err"; fi
    grep -qxF "security show-keychain-info $cm_dir/h/Library/Keychains/login.keychain-db" "$cm_dir/calls" || fail "security not called: $(cat "$cm_dir/calls")"
}

t_keychain_skipped_off_macos() {
    cm_setup "$current"
    echo Linux >"$cm_dir/uname_out"
    cm_clone "$cm_dir/clone" stray
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run go 5
    if grep -q '^security' "$cm_dir/calls"; then fail "security called"; fi
    grep -qF "is not a codeo home checkout" <<<"$cm_err" || fail "did not carry on to the home check: $cm_err"
}

t_home_clone_refuses_a_non_home_checkout() {
    cm_setup "$current"
    cm_clone "$cm_dir/clone" stray
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run go 5
    [[ $cm_status -eq 1 ]] || fail "status $cm_status"
    grep -qxF "codeo: go: home: $cm_dir/clone is not a codeo home checkout (its role is stray); run this in your codeo-home clone, set CODEO_HOME_CLONE, or unset CODEO_HOME_CLONE to use the home container" "$cm_dir/err" ||
        fail "stderr: $cm_err"
}

t_home_clone_env_wins_over_cwd() {
    cm_setup "$current"
    cm_clone "$cm_dir/clone" home
    cm_clone "$cm_dir/cwd" stray
    pushd "$cm_dir/cwd" >/dev/null
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run go 5
    popd >/dev/null
    if grep -q "not a codeo home checkout" <<<"$cm_err"; then fail "env clone refused: $cm_err"; fi
    pushd "$cm_dir/cwd" >/dev/null
    cm_run go 5
    popd >/dev/null
    grep -q '^codeo: go: home: no home container and no home checkout: ' "$cm_dir/err" || fail "cwd not checked: $cm_err"
}

t_bad_arguments_are_usage_before_the_keychain() {
    cm_setup "$current"
    echo Darwin >"$cm_dir/uname_out"
    local a
    for a in "go x" "done" "go 5 --force" "done 5 --yes"; do
        # shellcheck disable=SC2086
        cm_run $a
        [[ $cm_status -eq 2 ]] || fail "$a: status $cm_status"
    done
    [[ ! -s "$cm_dir/calls" ]] || fail "calls: $(cat "$cm_dir/calls")"
}

t_usage_and_help_list_go_and_done() {
    cm_setup "$current"
    cm_run go --help
    grep -q 'codeo go <N>' <<<"$cm_out" || fail "help go: $cm_out"
    cm_run done --help
    grep -q 'codeo done <N>' <<<"$cm_out" || fail "help done: $cm_out"
    cm_run help
    { grep -qF "start the issue and open its container" <<<"$cm_out" && grep -qF "prove the issue finished and remove its container, sandbox or worktree" <<<"$cm_out"; } || fail "help text: $cm_out"
    cm_run
    expect_short_usage "$cm_err"
}

t_override_with_old_tracker_names_update() {
    cm_setup "$current"
    rm_stubs
    echo bob >"$cm_dir/owner"
    echo 2 >"$cm_dir/track_status"
    cm_run rm 5 --override "bob is out"
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"codeo-track.sh refused the override command"*"run codeo update"* ]] || fail "stderr: $cm_err"
    expect_no_docker_change
}

t_list_reads_the_branch_of_a_running_owner_container() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    printf 'codeo-alice-2bd806c9-5\trunning\tUp 2 hours\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    printf 'feat/5-x\nclean\n0\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-5"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#5')" BRANCH)" == feat/5-x ]] || fail "output: $cm_out"
    grep -q '^docker exec codeo-alice-2bd806c9-5 bash -c .*/workspaces/codeo-5$' "$cm_dir/calls" || fail "no probe of codeo-5: $(cat "$cm_dir/calls")"
    ! grep -q '/workspaces/codeo-alice-' "$cm_dir/calls" || fail "owner-named folder: $(cat "$cm_dir/calls")"
}

t_list_shows_only_own_and_legacy() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    printf 'codeo-alice-2bd806c9-5\trunning\tUp 1 hour\ncodeo-bob-6\trunning\tUp 1 hour\ncodeo-7\texited\tExited (0) 1 day ago\ncodeo-alice-2bd806c9-8\texited\tExited (0) 1 day ago\n' >"$cm_dir/docker_out"
    echo alice >"$cm_dir/downer_codeo-7"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#5')" NAME WORKSPACE)" == codeo-alice-2bd806c9-5 && "$(list_cell "$(list_line '#7')" KIND NAME)" == container && "$(list_cell "$(list_line '#8')" NAME WORKSPACE)" == codeo-alice-2bd806c9-8 ]] || fail "output: $cm_out"
    [[ "$cm_out" != *'#6'* ]] || fail "listed bob's: $cm_out"
}

t_list_shows_an_unlabelled_container_as_unowned() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    printf 'codeo-7\texited\tExited (0) 1 day ago\ncodeo-8\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#7')" KIND NAME)" == unowned && "$(list_cell "$(list_line '#8')" KIND NAME)" == unowned ]] || fail "output: $cm_out"
    ! grep -q '^docker exec' "$cm_dir/calls" || fail "ran something in it: $(cat "$cm_dir/calls")"
}

t_list_skips_another_owners_legacy_named_container_without_exec() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    printf 'codeo-6\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    echo bob >"$cm_dir/downer_codeo-6"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" == "no issue containers or sandboxes" ]] || fail "output: $cm_out"
    ! grep -q '^docker exec' "$cm_dir/calls" || fail "ran something in it: $(cat "$cm_dir/calls")"
}

t_list_prints_one_row_for_an_issue_the_caller_owns() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    printf 'codeo-alice-2bd806c9-5\trunning\tUp 1 hour\ncodeo-5\trunning\tUp 1 hour\ncodeo-9\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    echo Alice >"$cm_dir/downer_codeo-5"
    echo alice >"$cm_dir/downer_codeo-9"
    printf 'feat/5-x\nclean\n0\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-5"
    printf 'feat/9-y\nclean\n0\n' >"$cm_dir/dprobe_codeo-9"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c '^#5 ' <<<"$cm_out")" -eq 1 && "$cm_out" == *'feat/5-x'* && "$cm_out" == *'feat/9-y'* && "$cm_out" == *'codeo-9'* ]] || fail "output: $cm_out"
}

t_list_header_and_alignment() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    printf 'codeo-alice-2bd806c9-7\trunning\tUp 3 hours\ncodeo-alice-2bd806c9-1234\texited\tExited (0) 2 days ago\n' >"$cm_dir/docker_out"
    printf 'feat/7-a-long-branch-name\ndirty\n2\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-7"
    printf 'NAME AGENT STATUS\ncodeo-3 claude running\n' >"$cm_dir/sbx_out"
    printf 'b\n' >"$cm_dir/gbranch_codeo-3"
    mkdir -p "$cm_home/codeo-3"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local hdr=${cm_out%%$'\n'*} line col pre off
    [[ "$hdr" =~ ^ISSUE\ \ KIND\ +NAME\ +WORKSPACE\ +STATE\ +UP/AGE\ +TREE\ +BRANCH$ ]] || fail "header first: $cm_out"
    while IFS= read -r line; do
        [[ "$line" != *' ' ]] || fail "trailing space: '$line'"
        for col in KIND NAME WORKSPACE STATE UP/AGE TREE BRANCH; do
            pre=${hdr%%"$col"*}
            off=${#pre}
            [[ "${line:$((off - 2)):2}" == '  ' && "${line:$off:1}" != ' ' ]] || fail "column $col not aligned in '$line' (offset $off)"
        done
    done <<<"$cm_out"
    [[ "$(grep -c . <<<"$cm_out")" -eq 4 ]] || fail "lines: $cm_out"
}

t_list_kind_column() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    printf 'codeo-alice-2bd806c9-5\trunning\tUp 1 hour\ncodeo-7\texited\tExited (0) 1 day ago\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\ncodeo-9 claude stopped\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#5')" KIND NAME)" == container ]] || fail "owned: $cm_out"
    [[ "$(list_cell "$(list_line '#7')" KIND NAME)" == unowned ]] || fail "legacy: $cm_out"
    [[ "$(list_cell "$(list_line '#9')" KIND NAME)" == sandbox ]] || fail "sandbox: $cm_out"
}

t_list_tree_state() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    printf 'codeo-alice-2bd806c9-1\trunning\tUp 1 hour\ncodeo-alice-2bd806c9-2\trunning\tUp 1 hour\ncodeo-alice-2bd806c9-3\trunning\tUp 1 hour\ncodeo-alice-2bd806c9-4\trunning\tUp 1 hour\ncodeo-alice-2bd806c9-5\texited\tExited (0) 1 day ago\ncodeo-6\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    printf 'b\nclean\n0\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-1"
    printf 'b\ndirty\n0\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-2"
    printf 'b\nclean\n2\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-3"
    printf 'b\ndirty\n  12\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-4"
    printf 'b\ndirty\n9\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-5"
    printf 'b\ndirty\n9\n' >"$cm_dir/dprobe_codeo-6"
    printf 'NAME AGENT STATUS\ncodeo-8 claude running\ncodeo-9 claude stopped\n' >"$cm_dir/sbx_out"
    mkdir -p "$cm_home/codeo-8"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local want_1=clean want_2=dirty want_3='clean +2' want_4='dirty +12' want_5=- want_6=- want_8=- want_9=- i w
    for i in 1 2 3 4 5 6 8 9; do
        w=want_$i
        [[ "$(list_cell "$(list_line "#$i ")" TREE BRANCH)" == "${!w}" ]] || fail "#$i TREE: $(list_line "#$i ") in $cm_out"
    done
    ! grep -q '^docker exec codeo-alice-2bd806c9-5 \|^docker exec codeo-6 ' "$cm_dir/calls" || fail "exec into a stopped or unowned container: $(cat "$cm_dir/calls")"
}

t_list_up_age() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    printf 'codeo-alice-2bd806c9-1\trunning\tUp 3 hours\ncodeo-alice-2bd806c9-2\texited\tExited (0) 2 days ago\ncodeo-alice-2bd806c9-3\trunning\tUp About an hour\ncodeo-alice-2bd806c9-4\texited\tExited (137) 5 minutes ago\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#1 ')" UP/AGE TREE)" == '3 hours' ]] || fail "up: $cm_out"
    [[ "$(list_cell "$(list_line '#2 ')" UP/AGE TREE)" == '2 days' ]] || fail "exited: $cm_out"
    [[ "$(list_cell "$(list_line '#3 ')" UP/AGE TREE)" == 'About an hour' ]] || fail "about: $cm_out"
    [[ "$(list_cell "$(list_line '#4 ')" UP/AGE TREE)" == '5 minutes' ]] || fail "exit code: $cm_out"
}

t_list_workspace_column() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    local t=$'\t'
    printf 'codeo-alice-2bd806c9-1\trunning\tUp 1 hour\ncodeo-alice-2bd806c9-2\trunning\tUp 1 hour\ncodeo-alice-2bd806c9-3\texited\tExited (0) 1 day ago\n' >"$cm_dir/docker_out"
    printf 'img%svol-one\n' "$t" >"$cm_dir/dinfo_codeo-alice-2bd806c9-1"
    printf 'img%sbind /srv/work\n' "$t" >"$cm_dir/dinfo_codeo-alice-2bd806c9-2"
    printf 'img%s\n' "$t" >"$cm_dir/dinfo_codeo-alice-2bd806c9-3"
    printf 'NAME AGENT STATUS\ncodeo-8 claude stopped\n' >"$cm_dir/sbx_out"
    mkdir -p "$cm_home/codeo-8"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#1 ')" WORKSPACE STATE)" == vol-one ]] || fail "volume: $cm_out"
    [[ "$(list_cell "$(list_line '#2 ')" WORKSPACE STATE)" == 'bind /srv/work' ]] || fail "bind: $cm_out"
    [[ "$(list_cell "$(list_line '#3 ')" WORKSPACE STATE)" == - ]] || fail "no mount: $cm_out"
    [[ "$(list_cell "$(list_line '#8 ')" WORKSPACE STATE)" == "$cm_home/codeo-8" ]] || fail "sandbox clone: $cm_out"
}

t_list_inspect_failure_keeps_rows() {
    cm_setup "$current"
    list_stubs
    printf 'codeo-alice-2bd806c9-1\trunning\tUp 1 hour\ncodeo-alice-2bd806c9-2\texited\tExited (0) 1 day ago\n' >"$cm_dir/docker_out"
    printf 'b\nclean\n0\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-1"
    touch "$cm_dir/dinfo_fail"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == 'codeo: could not list docker containers'* ]] || fail "stderr: $cm_err"
    [[ "$(list_cell "$(list_line '#1 ')" WORKSPACE STATE)" == - && "$(list_cell "$(list_line '#2 ')" NAME WORKSPACE)" == codeo-alice-2bd806c9-2 ]] || fail "rows dropped: $cm_out"
    [[ "$(list_cell "$(list_line '#1 ')" TREE BRANCH)" == clean ]] || fail "tree: $cm_out"
}

t_list_inspect_noise_does_not_shift_workspaces() {
    cm_setup "$current"
    list_stubs
    local t=$'\t'
    printf 'codeo-alice-2bd806c9-1\texited\tExited (0) 1 day ago\ncodeo-alice-2bd806c9-2\texited\tExited (0) 1 day ago\n' >"$cm_dir/docker_out"
    printf 'img%svol-one\n' "$t" >"$cm_dir/dinfo_codeo-alice-2bd806c9-1"
    printf 'img%svol-two\n' "$t" >"$cm_dir/dinfo_codeo-alice-2bd806c9-2"
    touch "$cm_dir/dinfo_noise"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#1 ')" WORKSPACE STATE)" == vol-one && "$(list_cell "$(list_line '#2 ')" WORKSPACE STATE)" == vol-two ]] || fail "shifted: $cm_out"
}

t_list_detached_head_still_shows_the_tree() {
    cm_setup "$current"
    list_stubs
    printf 'codeo-alice-2bd806c9-1\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    printf '\ndirty\n1\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-1"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#1 ')" TREE BRANCH)" == 'dirty +1' && "$(list_cell "$(list_line '#1 ')" BRANCH)" == - ]] || fail "output: $cm_out"
    grep -q '^docker exec codeo-alice-2bd806c9-1 bash -c .*echo "\$(git' "$cm_dir/calls" || fail "branch not on a guaranteed line: $(cat "$cm_dir/calls")"
}

t_list_a_sandbox_clone_that_is_not_a_repository_has_no_tree() {
    cm_setup "$current"
    list_stubs
    printf 'NAME AGENT STATUS\ncodeo-4 claude stopped\n' >"$cm_dir/sbx_out"
    mkdir -p "$cm_home/codeo-4"
    touch "$cm_dir/gnorepo_codeo-4"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#4 ')" TREE BRANCH)" == - && "$(list_cell "$(list_line '#4 ')" BRANCH)" == - ]] || fail "output: $cm_out"
}

# list_verbose_setup: a running owned container (#1), one with nothing readable (#2), a stopped one (#3), an unowned
# running one (#7), the home container and a sandbox (#8), for the --verbose tests.
list_verbose_setup() {
    cm_setup "$current"
    list_stubs
    rm -f "${cm_home:?}"/*.sh
    local t=$'\t'
    printf 'codeo-alice-2bd806c9-1\trunning\tUp 1 hour\ncodeo-alice-2bd806c9-2\trunning\tUp 1 hour\ncodeo-alice-2bd806c9-3\texited\tExited (0) 1 day ago\ncodeo-7\trunning\tUp 1 hour\ncodeo-alice-2bd806c9-home\trunning\tUp 4 hours\n' >"$cm_dir/docker_out"
    printf 'img1%svol-1%sAlice%skbajpai/codeo%scontainer%s/workspaces=volume:vol-1 /cache=volume:ccache /src=bind:/srv/src\n' "$t" "$t" "$t" "$t" "$t" >"$cm_dir/dinfo_codeo-alice-2bd806c9-1"
    printf 'img2%svol-2\n' "$t" >"$cm_dir/dinfo_codeo-alice-2bd806c9-2"
    printf 'img3%svol-3\n' "$t" >"$cm_dir/dinfo_codeo-alice-2bd806c9-3"
    printf 'imgh%svol-h\n' "$t" >"$cm_dir/dinfo_codeo-alice-2bd806c9-home"
    printf 'b1\nclean\n0\n' >"$cm_dir/dprobe_codeo-alice-2bd806c9-1"
    printf 'match: the Dockerfile matches the image'"'"'s (abc, built from main)\n' >"$cm_dir/dimg_codeo-alice-2bd806c9-1"
    printf 'issue: 1\nstarted: 2026-12-19T10:00:00Z\nhost: devbox\nuser: alice\n' >"$cm_dir/dlock_codeo-alice-2bd806c9-1"
    printf 'mismatch: other\n' >"$cm_dir/dimg_codeo-alice-2bd806c9-home"
    printf 'codeo-alice-2bd806c9-1\t0.30%%\t210MiB / 4GiB\ncodeo-alice-2bd806c9-home\t1.00%%\t1GiB / 8GiB\n' >"$cm_dir/dstats_out"
    printf 'feat/3-x\n' >"$cm_dir/dvol_vol-3"
    echo 'NAME AGENT STATUS
codeo-8 claude stopped' >"$cm_dir/sbx_out"
    mkdir -p "$cm_home/codeo-8/.codeo"
    printf 'issue: 8\nstarted: 2026-12-18T09:00:00Z\nhost: laptop\nuser: bob\n' >"$cm_home/codeo-8/.codeo/active"
}

t_list_verbose_columns() {
    list_verbose_setup
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -qE '^docker (stats|volume)|image-check|\.codeo/active' "$cm_dir/calls" || fail "default list made a verbose call: $(cat "$cm_dir/calls")"
    [[ "$cm_out" != *'    labels:'* && "$cm_out" != *IMAGE* ]] || fail "default list shows verbose output: $cm_out"
    cm_run list --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local hdr=${cm_out%%$'\n'*} verbose=$cm_out
    [[ "$hdr" =~ ^ISSUE\ \ KIND\ +NAME\ +WORKSPACE\ +STATE\ +UP/AGE\ +TREE\ +IMAGE\ +FRESH\ +RESOURCES\ +LOCK\ +BRANCH$ ]] || fail "header: $cm_out"
    [[ "$(list_cell "$(list_line '#1 ')" IMAGE FRESH)" == img1 ]] || fail "image: $cm_out"
    cm_run list --full
    [[ "$cm_status" -eq 0 && "$cm_out" == "$verbose" ]] || fail "--full differs from --verbose: $cm_out"
}

t_list_verbose_details() {
    list_verbose_setup
    cm_run list --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local l1 next
    l1=$(grep -nF '#1 ' <<<"$cm_out" | head -n1 | cut -d: -f1)
    next=$(sed -n "$((l1 + 1))p" <<<"$cm_out")
    [[ "$next" == '    labels: codeo.owner=Alice codeo.repo=kbajpai/codeo codeo.kind=container' ]] || fail "labels line: '$next' in $cm_out"
    next=$(sed -n "$((l1 + 2))p" <<<"$cm_out")
    [[ "$next" == '    mounts: /workspaces=volume:vol-1 /cache=volume:ccache (shared) /src=bind:/srv/src (shared)' ]] || fail "mounts line: '$next' in $cm_out"
    grep -qxF '    labels: -' <<<"$cm_out" || fail "unreadable labels not '-': $cm_out"
    grep -qxF '    mounts: -' <<<"$cm_out" || fail "unreadable mounts not '-': $cm_out"
    [[ "$(grep -c '^    labels:' <<<"$cm_out")" -eq 5 && "$(grep -c '^    mounts:' <<<"$cm_out")" -eq 5 ]] || fail "one pair per container, none for the sandbox: $cm_out"
    local sb
    sb=$(grep -nF '#8 ' <<<"$cm_out" | cut -d: -f1)
    [[ -z "$(sed -n "$((sb + 1))p" <<<"$cm_out")" ]] || fail "detail under the sandbox: $cm_out"
}

t_list_verbose_freshness_and_lock() {
    list_verbose_setup
    cm_run list --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#1 ')" FRESH RESOURCES)" == match ]] || fail "match: $cm_out"
    [[ "$(list_cell "$(list_line '#1 ')" LOCK BRANCH)" == 'alice@devbox since 2026-12-19T10:00:00Z' ]] || fail "lock: $cm_out"
    [[ "$(list_cell "$(list_line 'home ')" FRESH RESOURCES)" == mismatch ]] || fail "home: $cm_out"
    [[ "$(list_cell "$(list_line '#2 ')" FRESH RESOURCES)" == - && "$(list_cell "$(list_line '#2 ')" LOCK BRANCH)" == - ]] || fail "unreadable: $cm_out"
    [[ "$(list_cell "$(list_line '#3 ')" FRESH RESOURCES)" == - && "$(list_cell "$(list_line '#3 ')" LOCK BRANCH)" == - ]] || fail "stopped: $cm_out"
    [[ "$(list_cell "$(list_line '#7 ')" FRESH RESOURCES)" == - && "$(list_cell "$(list_line '#7 ')" LOCK BRANCH)" == - ]] || fail "unowned: $cm_out"
    [[ "$(list_cell "$(list_line '#8 ')" FRESH RESOURCES)" == - && "$(list_cell "$(list_line '#8 ')" LOCK BRANCH)" == 'bob@laptop since 2026-12-18T09:00:00Z' ]] || fail "sandbox: $cm_out"
    expect_call 'docker exec codeo-alice-2bd806c9-1 bash /workspaces/codeo-1/.devcontainer/scripts/image-check.sh /workspaces/codeo-1'
    expect_call 'docker exec codeo-alice-2bd806c9-1 cat /workspaces/codeo-1/.codeo/active'
    expect_call 'docker exec codeo-alice-2bd806c9-home cat /workspaces/codeo-home/.codeo/active'
    ! grep -qE '^docker exec codeo-(alice-3|7) ' "$cm_dir/calls" || fail "exec into a stopped or unowned container: $(cat "$cm_dir/calls")"
}

t_list_verbose_resources() {
    list_verbose_setup
    cm_run list --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#1 ')" RESOURCES LOCK)" == '0.30% 210MiB/4GiB' ]] || fail "cpu and memory: $cm_out"
    [[ "$(list_cell "$(list_line 'home ')" RESOURCES LOCK)" == '1.00% 1GiB/8GiB' ]] || fail "home: $cm_out"
    [[ "$(list_cell "$(list_line '#2 ')" RESOURCES LOCK)" == - && "$(list_cell "$(list_line '#3 ')" RESOURCES LOCK)" == - ]] || fail "no stats: $cm_out"
    [[ "$(grep -c '^docker stats' "$cm_dir/calls")" -eq 1 ]] || fail "not one stats call: $(cat "$cm_dir/calls")"
    grep -q '^docker stats --no-stream --format .* codeo-alice-2bd806c9-1 codeo-alice-2bd806c9-2 codeo-alice-2bd806c9-home$' "$cm_dir/calls" || fail "stats names: $(cat "$cm_dir/calls")"
    cm_setup "$current"
    list_stubs
    printf 'codeo-alice-2bd806c9-3\texited\tExited (0) 1 day ago\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q '^docker stats' "$cm_dir/calls" || fail "stats with nothing running: $(cat "$cm_dir/calls")"
}

t_list_verbose_stopped_branch_from_volume_label() {
    list_verbose_setup
    printf '\n' >"$cm_dir/dvol_vol-empty"
    printf 'codeo-alice-2bd806c9-3\texited\tExited (0) 1 day ago\ncodeo-alice-2bd806c9-4\texited\tExited (0) 1 day ago\n' >"$cm_dir/docker_out"
    printf 'img\tvol-empty\n' >"$cm_dir/dinfo_codeo-alice-2bd806c9-4"
    cm_run list --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#3 ')" BRANCH)" == 'feat/3-x (label)' ]] || fail "label: $cm_out"
    [[ "$(list_cell "$(list_line '#4 ')" BRANCH)" == - ]] || fail "empty label: $cm_out"
    grep -qF 'docker volume inspect --format {{index .Labels "codeo.branch"}} vol-3' "$cm_dir/calls" || fail "no volume inspect: $(cat "$cm_dir/calls")"
    ! grep -qE '^docker (start|exec codeo-alice-[34] )' "$cm_dir/calls" || fail "touched a stopped container: $(cat "$cm_dir/calls")"
}

t_list_verbose_changes_nothing() {
    list_verbose_setup
    cm_run list --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -qE '^docker (start|run|stop|rm|pull|build|volume (rm|create))( |$)|^sbx (run|rm|stop|exec)' "$cm_dir/calls" || fail "changed something: $(cat "$cm_dir/calls")"
    [[ ! -e "$cm_home/codeo-container.sh" ]] || fail "downloaded a script"
}

t_list_verbose_orphan_volumes() {
    cm_setup "$current"
    list_stubs
    local t=$'\t'
    printf 'codeo-alice-2bd806c9-5\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    printf 'img%scodeo-alice-2bd806c9-5\n' "$t" >"$cm_dir/dinfo_codeo-alice-2bd806c9-5"
    printf 'NAME AGENT STATUS\ncodeo-8 claude stopped\n' >"$cm_dir/sbx_out"
    printf 'codeo-alice-2bd806c9-7\ncodeo-alice-2bd806c9-home\ncodeo-gh-alice\ncodeo-bob-9\ncodeo-alice-2bd806c9-5\ncodeo-3\ncodeo-alice-2bd806c9-12\n' >"$cm_dir/dvols_out"
    printf 'feat/7-x\n' >"$cm_dir/dvol_codeo-alice-2bd806c9-7"
    cm_run list --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(grep -c '^docker volume ls' "$cm_dir/calls")" -eq 1 ]] || fail "not one volume ls: $(cat "$cm_dir/calls")"
    grep -qF 'docker volume ls --format {{.Name}}' "$cm_dir/calls" || fail "volume ls call: $(cat "$cm_dir/calls")"
    local l7 lh l12 last_other first_orphan
    l7=$(list_line '#7 ')
    lh=$(list_line 'codeo-alice-2bd806c9-home')
    l12=$(list_line '#12 ')
    [[ "$(list_cell "$l7" KIND NAME)" == volume && "$(list_cell "$l7" WORKSPACE STATE)" == codeo-alice-2bd806c9-7 ]] || fail "#7: $cm_out"
    [[ "$(list_cell "$l7" STATE UP/AGE)" == 'no container' && "$(list_cell "$l7" UP/AGE TREE)" == - ]] || fail "#7 state: $cm_out"
    [[ "$(list_cell "$l7" BRANCH)" == 'feat/7-x (label)' && "$(list_cell "$l7" IMAGE FRESH)" == - && "$(list_cell "$l7" LOCK BRANCH)" == - ]] || fail "#7 cells: $cm_out"
    [[ "$(list_cell "$lh" ISSUE KIND)" == home && "$(list_cell "$lh" KIND NAME)" == volume && "$(list_cell "$lh" BRANCH)" == - ]] || fail "home: $cm_out"
    [[ "$(list_cell "$l12" KIND NAME)" == volume ]] || fail "#12: $cm_out"
    [[ "$(grep -c ' volume ' <<<"$cm_out")" -eq 3 ]] || fail "rows: $cm_out"
    ! grep -qE 'bob-9|gh-alice|codeo-3|alice-5 +no container' <<<"$cm_out" || fail "listed a volume that is not an orphan of the caller: $cm_out"
    last_other=$(grep -nE '^[#h][^ ]* +(sandbox|container|unowned) ' <<<"$cm_out" | tail -n1 | cut -d: -f1)
    first_orphan=$(grep -nE ' volume ' <<<"$cm_out" | head -n1 | cut -d: -f1)
    ((first_orphan > last_other)) || fail "orphans not last: $cm_out"
    [[ "$(grep -n 'codeo-alice-2bd806c9-home' <<<"$cm_out" | cut -d: -f1)" -lt "$(grep -n 'codeo-alice-2bd806c9-7' <<<"$cm_out" | cut -d: -f1)" ]] || fail "home not first: $cm_out"
    [[ "$(grep -n 'codeo-alice-2bd806c9-7' <<<"$cm_out" | cut -d: -f1)" -lt "$(grep -n 'codeo-alice-2bd806c9-12' <<<"$cm_out" | cut -d: -f1)" ]] || fail "not numeric order: $cm_out"
    [[ "$(grep -c '^    labels:' <<<"$cm_out")" -eq 1 ]] || fail "detail lines for orphans: $cm_out"
    ! grep -qE '^docker volume (rm|create)' "$cm_dir/calls" || fail "changed a volume"
}

# t_list_lock_control_characters_are_stripped: .codeo/active is written by the container's or sandbox's agent, so a TAB or
# an ESC in a user, host or started value must neither reach the terminal nor shift a column.
t_list_lock_control_characters_are_stripped() {
    list_verbose_setup
    local esc=$'\033' t=$'\t' want
    printf 'issue: 1\nstarted: 2026-12-19T10:00:00Z%s\nhost: dev%s[0mbox\nuser: al%sice%s[31m\n' "$t" "$esc" "$t" "$esc" >"$cm_dir/dlock_codeo-alice-2bd806c9-1"
    printf 'issue: 8\nstarted: 2026-12-18%sT09:00:00Z\nhost: lap%s[2Jtop\nuser: b%sob%s[31m\n' "$t" "$esc" "$t" "$esc" >"$cm_home/codeo-8/.codeo/active"
    printf 'feat/8\n' >"$cm_dir/gbranch_codeo-8"
    cm_run list --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" != *"$esc"* ]] || fail "an ESC reached the output: $cm_out"
    [[ "$cm_out" != *"$t"* ]] || fail "a TAB reached the output: $cm_out"
    want='alice[31m@dev[0mbox since 2026-12-19T10:00:00Z'
    [[ "$(list_cell "$(list_line '#1 ')" LOCK BRANCH)" == "$want" ]] || fail "container lock: $cm_out"
    [[ "$(list_cell "$(list_line '#1 ')" BRANCH)" == b1 ]] || fail "container BRANCH shifted: $cm_out"
    want='bob[31m@lap[2Jtop since 2026-12-18T09:00:00Z'
    [[ "$(list_cell "$(list_line '#8 ')" LOCK BRANCH)" == "$want" ]] || fail "sandbox lock: $cm_out"
    [[ "$(list_cell "$(list_line '#8 ')" BRANCH)" == feat/8 ]] || fail "sandbox BRANCH shifted: $cm_out"
}

# t_list_branch_and_label_control_characters_are_stripped: a branch read in a container and a codeo.branch label are the
# agent's text too.
t_list_branch_and_label_control_characters_are_stripped() {
    list_verbose_setup
    local esc=$'\033' t=$'\t'
    printf 'b%s1%s[31mx\nclean\n0\n' "$t" "$esc" >"$cm_dir/dprobe_codeo-alice-2bd806c9-1"
    printf 'feat%s/3%s[0m-x\n' "$t" "$esc" >"$cm_dir/dvol_vol-3"
    cm_run list --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$cm_out" != *"$esc"* && "$cm_out" != *"$t"* ]] || fail "a control character reached the output: $cm_out"
    [[ "$(list_cell "$(list_line '#1 ')" BRANCH)" == 'b1[31mx' ]] || fail "branch: $cm_out"
    [[ "$(list_cell "$(list_line '#3 ')" BRANCH)" == 'feat/3[0m-x (label)' ]] || fail "label: $cm_out"
}

t_list_verbose_orphan_volumes_only() {
    cm_setup "$current"
    list_stubs
    : >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    printf 'codeo-alice-2bd806c9-7\n' >"$cm_dir/dvols_out"
    cm_run list --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "${cm_out%%$'\n'*}" == ISSUE* && "$cm_out" == *$'\n'*'#7 '*volume* ]] || fail "orphan-only output: $cm_out"
    printf '\n' >"$cm_dir/dvols_out"
    cm_run list --verbose
    [[ "$cm_status" -eq 0 && "$cm_out" == "no issue containers or sandboxes" ]] || fail "empty: $cm_out"
}

t_list_default_does_not_list_volumes() {
    cm_setup "$current"
    list_stubs
    printf 'codeo-alice-2bd806c9-5\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    printf 'codeo-alice-2bd806c9-7\n' >"$cm_dir/dvols_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    ! grep -q '^docker volume ls' "$cm_dir/calls" || fail "listed volumes: $(cat "$cm_dir/calls")"
    [[ "$cm_out" != *volume* ]] || fail "orphan shown: $cm_out"
}

t_list_volume_listing_failure() {
    cm_setup "$current"
    list_stubs
    printf 'codeo-alice-2bd806c9-5\trunning\tUp 1 hour\n' >"$cm_dir/docker_out"
    printf 'NAME AGENT STATUS\n' >"$cm_dir/sbx_out"
    touch "$cm_dir/dvols_fail"
    printf 'volume daemon down\n' >"$cm_dir/dvols_err"
    cm_run list --verbose
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == $'codeo: could not list docker volumes\n  volume daemon down' ]] || fail "stderr: $cm_err"
    [[ "$cm_out" == *'#5 '* ]] || fail "other rows lost: $cm_out"
}

t_list_rejects_unknown_option() {
    cm_setup "$current"
    expect_usage list --nope
    expect_usage list extra
    expect_usage list --verbose extra
}

t_first_use_downloads_tracker() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    cm_run home
    grep -q "^curl --connect-timeout 10 --max-time 60 -fsSL -o $cm_home/.* https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-track.sh\$" "$cm_dir/calls" || fail "no download of the tracker"
    [[ -x "$cm_home/codeo-track.sh" ]] || fail "tracker not installed executable"
}

t_shell_uses_a_tty_and_runs_on_the_holder() {
    cm_setup "$current"
    cp "$repo/.devcontainer/codeo-pool.sh" "$cm_home/codeo-pool.sh"
    printf 'b eng 10.0.0.2 22\n' >"$cm_home/pool.conf"
    printf 'serve: holds codeo-alice-2bd806c9-5\n' >"$cm_dir/ssh_out"
    cat >"$cm_dir/bin/ssh" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "ssh $*" >>"$d/calls"
case "$*" in *'serve env'*) exit 0 ;; esac # the host records no docker setting
cat "$d/ssh_out"
STUB
    chmod +x "$cm_dir/bin/ssh"
    cm_run shell 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -qF -- "ssh -t -o BatchMode=yes -o ConnectTimeout=10 -o ForwardAgent=no -o ClearAllForwardings=yes -- eng@10.0.0.2 bash -lc '" "$cm_dir/calls" &&
        grep -qF -- 'codeo shell 5 --container ;;' <(grep '^ssh -t ' "$cm_dir/calls") ||
        fail "calls lack ssh -t shell 5: $(cat "$cm_dir/calls")"

    expect_no_script
}

t_a_pool_conf_without_the_pool_script_says_so_and_goes_local() {
    cm_setup "$current"
    rm -f "$cm_home/codeo-pool.sh"
    printf 'b eng 10.0.0.2 22\n' >"$cm_home/pool.conf"
    cm_run shell 5
    [[ "$cm_err" == *"codeo: pool.conf exists but codeo-pool.sh is not installed; run codeo serve hosts to fetch it"* ]] || fail "no note: $cm_err"
    ! grep -q 'codeo-pool.sh' "$cm_dir/calls" || fail "the pool script was called"
}

t_shell_runs_on_the_holder_from_the_home() {
    cm_setup "$current"
    pool_stub
    echo b >"$cm_dir/holder_out"
    echo 7 >"$cm_dir/run_rc"
    cm_run shell 5
    [[ "$cm_status" -eq 7 ]] || fail "exit $cm_status, want 7"
    expect_call "codeo-pool.sh holder 5 pwd=$cm_home"
    expect_call "codeo-pool.sh run b shell 5 pwd=$cm_home"
    expect_no_script_but_pool
}

# A TERM while the holder lookup runs leaves no .holder-err file in the home directory (and exits 143).
t_pool_holder_removes_its_temp_file_on_interrupt() {
    cm_setup "$current"
    cat >"$cm_home/codeo-pool.sh" <<'STUB'
#!/bin/bash
d=${0%/home/*}
: >"$d/holder_started"
sleep 2
echo local
STUB
    chmod +x "$cm_home/codeo-pool.sh"
    local pid st=0 i
    (exec env -i HOME="$cm_dir/h" STUB_LOGIN=alice CODEO_HOME="$cm_home" PATH="$cm_dir/bin:$cm_dir/sys" CODEO_REPO_URL="$cm_repo" \
        "$bash_abs" "$script" shell 5 >"$cm_dir/out" 2>"$cm_dir/err") &
    pid=$!
    for i in $(seq 1 50); do
        [[ -e "$cm_dir/holder_started" ]] && break
        sleep 0.1
    done
    [[ -e "$cm_dir/holder_started" ]] || fail "the holder lookup never started: $(cat "$cm_dir/err")"
    [[ -n "$(ls -A "$cm_home" | grep '^\.holder-err' || true)" ]] || fail "no temp file while the lookup ran"
    kill -TERM "$pid" 2>/dev/null || true
    wait "$pid" || st=$?
    [[ "$st" -eq 143 ]] || fail "exit $st, want 143"
    [[ -z "$(ls -A "$cm_home" | grep '^\.holder-err' || true)" ]] || fail "temp file left behind: $(ls -A "$cm_home")"
}

t_shell_local_holder_is_today() {
    cm_setup "$current"
    pool_stub
    printf 'codeo-alice-2bd806c9-5\n' >"$cm_dir/docker_out"
    cm_run shell 5
    expect_call "codeo-container.sh shell 5 pwd=$cm_home"
    ! grep -q '^codeo-pool.sh run' "$cm_dir/calls" || fail "ran on a host"
}

t_shell_names_docker_when_this_docker_did_not_answer() {
    cm_setup "$current"
    pool_stub
    echo "pool: this machine's docker did not answer" >"$cm_dir/holder_err"
    echo 4 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run shell 5
    [[ "$cm_status" -eq 1 && "$cm_err" == *"this machine's docker did not answer"* ]] || fail "exit $cm_status err=$cm_err"
    ! grep -q '^codeo-container.sh' "$cm_dir/calls" || fail "went local"
    cm_setup "$current-2"
    pool_stub
    echo "pool: this machine's docker did not answer" >"$cm_dir/holder_err"
    echo 4 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run shell 5 --container
    expect_call "codeo-container.sh shell 5 pwd=$cm_home"
}

t_sandbox_flag_stays_local() {
    cm_setup "$current"
    pool_stub
    echo b >"$cm_dir/holder_out"
    cm_run shell 5 --sandbox
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
    ! grep -q '^codeo-pool.sh' "$cm_dir/calls" || fail "asked the pool: $(cat "$cm_dir/calls")"
    cm_setup "$current-rm"
    pool_stub
    echo b >"$cm_dir/holder_out"
    cm_run rm 5 --sandbox
    expect_call "codeo-sandbox.sh end 5 pwd=$cm_home"
    ! grep -q '^codeo-pool.sh' "$cm_dir/calls" || fail "rm asked the pool"
}

t_remote_holder_does_not_win_over_a_local_sandbox() {
    local verb
    for verb in "shell 5" "rm 5 --force"; do
        cm_setup "$current-${verb%% *}"
        pool_stub
        echo b >"$cm_dir/holder_out"
        printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
        # shellcheck disable=SC2086
        cm_run $verb
        [[ "$cm_status" -eq 1 ]] || fail "$verb: exit $cm_status, want 1"
        [[ "$cm_err" == *"both a container (on b) and a sandbox (codeo-5) exist; add --container or --sandbox to pick one"* ]] || fail "$verb: text: $cm_err"
        ! grep -q '^codeo-pool.sh run' "$cm_dir/calls" || fail "$verb: ran on the host: $(cat "$cm_dir/calls")"
        expect_no_script_but_pool
    done
    done_setup "$current-done"
    pool_stub
    echo b >"$cm_dir/holder_out"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    done_run done 5
    [[ "$cm_status" -eq 1 ]] || fail "done: exit $cm_status, want 1"
    [[ "$cm_err" == *"both a container (on b) and a sandbox (codeo-5) exist"* ]] || fail "done: text: $cm_err"
    ! grep -q '^codeo-pool.sh run' "$cm_dir/calls" || fail "done: ran on the host"
    ! grep -qE 'cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "done: recorded"
}

# A host that did not answer (5) or several holders (1) stop the command even when a local sandbox of the issue
# exists: the container may be alive on a pool host. Only "no host holds it" (3, 4) goes on to the sandbox.
t_failed_lookup_with_a_local_sandbox_stops_for_an_unanswered_or_ambiguous_holder() {
    local rc verb msg
    for rc in 5 1; do
        if [[ "$rc" -eq 5 ]]; then msg='skipped c: did not answer'; else msg='more than one pool host holds #5'; fi
        for verb in "rm 5" "rm 5 --force" "shell 5"; do
            cm_setup "$current-$rc-${verb// /_}"
            pool_stub
            echo "$msg" >"$cm_dir/holder_err"
            echo "$rc" >"$cm_dir/holder_rc"
            : >"$cm_dir/holder_out"
            printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
            # shellcheck disable=SC2086
            cm_run $verb
            [[ "$cm_status" -eq 1 && "$cm_err" == *"$msg"* ]] || fail "rc $rc $verb: exit $cm_status err=$cm_err"
            ! grep -qE '^codeo-(sandbox|container)\.sh ' "$cm_dir/calls" || fail "rc $rc $verb: ran: $(cat "$cm_dir/calls")"
        done
        done_setup "$current-$rc-done"
        pool_stub
        echo "$msg" >"$cm_dir/holder_err"
        echo "$rc" >"$cm_dir/holder_rc"
        : >"$cm_dir/holder_out"
        printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
        done_run done 5
        [[ "$cm_status" -eq 1 && "$cm_err" == *"$msg"* ]] || fail "rc $rc done: exit $cm_status err=$cm_err"
        ! grep -qE '^codeo-(sandbox|container)\.sh |cleanup.sh record|intake.sh' "$cm_dir/calls" || fail "rc $rc done: ran: $(cat "$cm_dir/calls")"
    done
    cm_setup "$current-3"
    pool_stub
    echo 'pool: no pool host holds #5' >"$cm_dir/holder_err"
    echo 3 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    expect_call "codeo-sandbox.sh shell 5 pwd=$cm_home"
}

t_remote_holder_with_container_flag_or_no_sandbox_runs_remotely() {
    cm_setup "$current-flag"
    pool_stub
    echo b >"$cm_dir/holder_out"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5 --container
    expect_call "codeo-pool.sh run b shell 5 pwd=$cm_home"
    cm_setup "$current-rmflag"
    pool_stub
    echo b >"$cm_dir/holder_out"
    printf 'NAME AGENT STATUS\ncodeo-5 claude running\n' >"$cm_dir/sbx_out"
    cm_run rm 5 --container --force
    expect_call "codeo-pool.sh run b rm 5 --force pwd=$cm_home"
    cm_setup "$current-none"
    pool_stub
    echo b >"$cm_dir/holder_out"
    printf 'NAME AGENT STATUS\ncodeo-6 claude running\n' >"$cm_dir/sbx_out"
    cm_run shell 5
    expect_call "codeo-pool.sh run b shell 5 pwd=$cm_home"
    cm_setup "$current-down"
    pool_stub
    echo b >"$cm_dir/holder_out"
    sbx_down_stub
    printf 'daemon not running\n' >"$cm_dir/sbx_err"
    cm_run shell 5
    expect_call "codeo-pool.sh run b shell 5 pwd=$cm_home"
}

t_keychain_missing_file_goes_on() {
    cm_setup "$current"
    echo Darwin >"$cm_dir/uname_out"
    echo 36 >"$cm_dir/security_status"
    cm_clone "$cm_dir/clone" stray
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run go 5
    if grep -q "keychain is locked" <<<"$cm_err"; then fail "locked message without a keychain file: $cm_err"; fi
    grep -qF "is not a codeo home checkout" <<<"$cm_err" || fail "did not go on: $cm_err"
}

# The stream the init check reads: noise, a hook event, then the init event.
init_stream() {
    printf 'warning: not json\n{"type":"system","subtype":"hook"}\n'
    printf '{"type":"system","subtype":"init","slash_commands":%s}\n' "$1"
}

t_init_check_finds_codeo_init_past_noise() {
    local msg
    msg=$(check_init_command "$(init_stream '["codeo:init","x"]')") || fail "refused a stream holding codeo:init: $msg"
}

t_init_check_names_slash_commands_seen() {
    local msg
    if msg=$(check_init_command "$(init_stream '["x","y"]')"); then
        fail "accepted a stream without codeo:init"
    else
        [[ "$msg" == *'["x","y"]'* ]] || fail "message does not name the slash_commands seen: $msg"
    fi
    if msg=$(check_init_command 'warning: only noise'); then
        fail "accepted a stream with no init event"
    else
        [[ "$msg" == *"no system init event"* ]] || fail "no-init message: $msg"
    fi
}

# check_init_command <stream>: succeeds when the first system init event in the stream, read line by
# line and skipping any line that is not JSON, lists codeo:init; otherwise prints why and fails.
check_init_command() {
    local init
    init=$(printf '%s\n' "$1" |
        jq -R -c 'fromjson? | select(type == "object" and .type == "system" and .subtype == "init")' |
        head -n 1) || true
    if [[ -z "$init" ]]; then
        printf 'no system init event found in claude output: %s\n' "${1:0:300}"
        return 1
    fi
    if ! printf '%s' "$init" | jq -e '.slash_commands | index("codeo:init")' >/dev/null 2>&1; then
        printf 'slash_commands lacks codeo:init, got: %s\n' "$(printf '%s' "$init" | jq -c '.slash_commands')"
        return 1
    fi
}

# Live check, skipped unless CODEO_LIVE_CLAUDE=1: the real claude on the real PATH, run from a scratch
# directory, lists the plugin's codeo:init slash command in its init event. No issue is touched.
t_live_claude_lists_the_init_command() {
    if [[ "${CODEO_LIVE_CLAUDE:-}" != 1 ]]; then
        echo "skip $current (set CODEO_LIVE_CLAUDE=1 to run)"
        return 0
    fi
    command -v claude >/dev/null 2>&1 || { fail "claude is not on PATH"; return 0; }
    command -v jq >/dev/null 2>&1 || { fail "jq is not on PATH"; return 0; }
    local dir out msg
    dir="$scratch/live"
    mkdir -p "$dir"
    out=$(cd "$dir" && claude -p "hello" --output-format stream-json --verbose --max-turns 1 \
        2>"$dir/stderr") || true
    msg=$(check_init_command "$out") || fail "$msg (stderr: $(head -c 300 "$dir/stderr"))"
}

# cm_fakeclone <origin> [nodockerfile]: a fake clone in $cm_dir/clone that the git stub reports as the work tree
# root, with the given origin and, unless the second argument is given, a .devcontainer/Dockerfile.
cm_fakeclone() {
    mkdir -p "$cm_dir/clone/.devcontainer"
    [[ -n "${2:-}" ]] || : >"$cm_dir/clone/.devcontainer/Dockerfile"
    printf '%s\n' "$cm_dir/clone" >"$cm_dir/toplevel"
    printf '%s\n' "$1" >"$cm_dir/origin"
}

# cm_checkout: the checkout= field the last script stub recorded.
cm_checkout() {
    local e
    e=$(cat "$cm_dir/env" 2>/dev/null || true)
    e=${e#* checkout=}
    printf '%s\n' "${e% sbx=*}"
}

t_home_passes_the_clone_it_was_started_in() {
    cm_setup "$current"
    cm_fakeclone git@github.com:kbajpai/codeo.git
    cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(cm_checkout)" == "$cm_dir/clone" ]] || fail "checkout is '$(cm_checkout)'"
}

t_home_passes_the_clone_whatever_the_case_of_its_origin() {
    cm_setup "$current"
    cm_fakeclone git@github.com:KBajpai/Codeo.git
    cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(cm_checkout)" == "$cm_dir/clone" ]] || fail "checkout is '$(cm_checkout)'"
}

t_home_passes_nothing_from_another_repository() {
    cm_setup "$current"
    cm_fakeclone git@github.com:someone/other.git
    cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -z "$(cm_checkout)" ]] || fail "checkout is '$(cm_checkout)'"
}

t_home_passes_nothing_without_a_dockerfile() {
    cm_setup "$current"
    cm_fakeclone https://github.com/kbajpai/codeo/ nodockerfile
    cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -z "$(cm_checkout)" ]] || fail "checkout is '$(cm_checkout)'"
}

t_home_passes_nothing_when_repo_url_is_set() {
    cm_setup "$current"
    cm_fakeclone https://github.com/kbajpai/codeo.git
    CODEO_REPO_URL=https://github.com/kbajpai/codeo.git cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -z "$(cm_checkout)" ]] || fail "checkout is '$(cm_checkout)'"
}

t_issue_passes_the_clone_for_a_container_not_a_sandbox() {
    cm_setup "$current"
    cm_fakeclone https://github.com/kbajpai/codeo.git
    cm_run issue 5 fix/x --container
    [[ "$cm_status" -eq 0 ]] || fail "container: exit $cm_status, err: $cm_err"
    [[ "$(cm_checkout)" == "$cm_dir/clone" ]] || fail "container: checkout is '$(cm_checkout)'"
    cm_run issue 5 fix/x --sandbox
    [[ "$cm_status" -eq 0 ]] || fail "sandbox: exit $cm_status, err: $cm_err"
    [[ -z "$(cm_checkout)" ]] || fail "sandbox: checkout is '$(cm_checkout)'"
}

t_issue_dispatches_to_pool_by_default_on_a_controller() {
    local mode
    for mode in default fallback prio11; do
        cm_setup "$current-$mode"
        pool_stub
        echo b >"$cm_dir/pick_out"
        case "$mode" in
            default) printf 'role=controller\n' >"$cm_home/serve.conf" ;;
            fallback) printf 'role=controller\ncontroller_role=fallback\n' >"$cm_home/serve.conf" ;;
            prio11) printf 'role=controller\npriority=11\n' >"$cm_home/serve.conf" ;;
        esac
        printf 'b eng 10.0.0.2 22\n' >"$cm_home/pool.conf"
        cm_run issue 5 fix/x
        [[ "$cm_status" -eq 0 ]] || fail "$mode: exit $cm_status, err: $cm_err"
        [[ "$cm_err" != *"note: starting"* ]] || fail "$mode: unexpected local note: $cm_err"
        expect_call "codeo-pool.sh pick pwd=$cm_home"
        expect_call "codeo-pool.sh start --runtime container --engine claude b 5 fix/x pwd=$cm_home"
        expect_no_script_but_pool
    done

    # Explicit --host local keeps the start on the controller without calling pick or printing the pool note.
    cm_setup "$current-host-local"
    pool_stub
    echo b >"$cm_dir/pick_out"
    printf 'role=controller\n' >"$cm_home/serve.conf"
    printf 'b eng 10.0.0.2 22\n' >"$cm_home/pool.conf"
    cm_run issue 5 fix/x --host local
    [[ "$cm_status" -eq 0 ]] || fail "--host local: exit $cm_status, err: $cm_err"
    [[ "$cm_err" != *"note: starting"* ]] || fail "--host local: unexpected local note: $cm_err"
    ! grep -q '^codeo-pool.sh pick' "$cm_dir/calls" || fail "--host local called pick: $(cat "$cm_dir/calls")"
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
}

t_issue_notes_the_local_start_when_controller_is_active() {
    local mode
    for mode in active prio10; do
        cm_setup "$current-$mode"
        pool_stub
        echo b >"$cm_dir/pick_out"
        case "$mode" in
            active) printf 'role=controller\ncontroller_role=active\n' >"$cm_home/serve.conf" ;;
            prio10) printf 'role=controller\npriority=10\n' >"$cm_home/serve.conf" ;;
        esac
        printf 'b eng 10.0.0.2 22\n' >"$cm_home/pool.conf"
        cm_run issue 5 fix/x
        [[ "$cm_status" -eq 0 ]] || fail "$mode: exit $cm_status, err: $cm_err"
        [[ "$cm_err" == *"codeo: note: starting on this machine; codeo go 5 or /codeo:init starts it on a pool host"* ]] || fail "$mode: no note: $cm_err"
        ! grep -q '^codeo-pool.sh pick' "$cm_dir/calls" || fail "$mode: called pick: $(cat "$cm_dir/calls")"
        expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
    done
}

t_issue_prints_no_note_without_a_pool() {
    cm_setup "$current"
    pool_stub
    echo b >"$cm_dir/pick_out"
    printf 'role=controller\n' >"$cm_home/serve.conf"
    cm_run issue 5 fix/x
    [[ "$cm_status" -eq 0 && "$cm_err" != *"note: starting"* ]] || fail "no pool.conf: exit $cm_status err=$cm_err"
    ! grep -q '^codeo-pool.sh pick' "$cm_dir/calls" || fail "no pool.conf called pick"
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
    : >"$cm_home/pool.conf"
    : >"$cm_dir/calls"
    cm_run issue 5 fix/x
    [[ "$cm_status" -eq 0 && "$cm_err" != *"note: starting"* ]] || fail "empty pool.conf: exit $cm_status err=$cm_err"
    ! grep -q '^codeo-pool.sh pick' "$cm_dir/calls" || fail "empty pool.conf called pick"
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
    printf '# no workers configured\n   \n' >"$cm_home/pool.conf"
    : >"$cm_dir/calls"
    cm_run issue 5 fix/x
    [[ "$cm_status" -eq 0 && "$cm_err" != *"note: starting"* ]] || fail "comments-only pool.conf: exit $cm_status err=$cm_err"
    ! grep -q '^codeo-pool.sh pick' "$cm_dir/calls" || fail "comments-only pool.conf called pick"
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
    cm_setup "$current-2"
    pool_stub
    echo b >"$cm_dir/pick_out"
    printf 'b eng 10.0.0.2 22\n' >"$cm_home/pool.conf"
    cm_run issue 5 fix/x
    [[ "$cm_status" -eq 0 && "$cm_err" != *"note: starting"* ]] || fail "unconfigured: exit $cm_status err=$cm_err"
    ! grep -q '^codeo-pool.sh pick' "$cm_dir/calls" || fail "unconfigured called pick"
    expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
}

t_issue_prints_no_note_for_a_sandbox() {
    cm_setup "$current"
    pool_stub
    printf 'role=controller\n' >"$cm_home/serve.conf"
    printf 'b eng 10.0.0.2 22\n' >"$cm_home/pool.conf"
    cm_run issue 5 fix/x --sandbox
    [[ "$cm_status" -eq 0 && "$cm_err" != *"note: starting"* ]] || fail "exit $cm_status err=$cm_err"
    expect_call "codeo-sandbox.sh issue 5 fix/x pwd=$cm_home"
    ! grep -q '^codeo-pool.sh' "$cm_dir/calls" || fail "asked the pool"
}

t_issue_refuses_when_a_pool_host_holds_it() {
    cm_setup "$current"
    pool_stub
    echo pool2 >"$cm_dir/holder_out"
    cm_run issue 5 fix/x
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status"
    [[ "$cm_err" == *"codeo: issue: #5's container is on pool2; enter it with codeo shell 5"* ]] || fail "err: $cm_err"
    ! grep -q '^codeo-container.sh' "$cm_dir/calls" || fail "ran locally: $(cat "$cm_dir/calls")"
}

t_issue_goes_on_when_no_host_holds_it() {
    local rc
    for rc in 3 4; do
        cm_setup "$current-$rc"
        pool_stub
        echo "$rc" >"$cm_dir/holder_rc"
        : >"$cm_dir/holder_out"
        cm_run issue 5 fix/x
        [[ "$cm_status" -eq 0 ]] || fail "holder $rc: exit $cm_status err=$cm_err"
        expect_call "codeo-container.sh issue 5 fix/x pwd=$cm_home"
    done
}

t_issue_stops_when_a_host_does_not_answer() {
    cm_setup "$current"
    pool_stub
    echo "pool: host b did not answer" >"$cm_dir/holder_err"
    echo 5 >"$cm_dir/holder_rc"
    : >"$cm_dir/holder_out"
    cm_run issue 5 fix/x
    [[ "$cm_status" -eq 1 && "$cm_err" == *"host b did not answer"* ]] || fail "exit $cm_status err=$cm_err"
    ! grep -q '^codeo-container.sh' "$cm_dir/calls" || fail "went local"
}

t_an_inherited_codeo_checkout_is_dropped() {
    cm_setup "$current"
    CODEO_CHECKOUT=/some/where cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ -z "$(cm_checkout)" ]] || fail "checkout is '$(cm_checkout)'"
}

t_every_fetch_has_timeouts() {
    update_setup "$current"
    rm -f "$cm_home"/*.sh
    cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "home: exit $cm_status, err: $cm_err"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "update: exit $cm_status, err: $cm_err"
    local n=0 line
    while IFS= read -r line; do
        n=$((n + 1))
        [[ "$line" == *"--connect-timeout 10"* && "$line" == *"--max-time 60"* ]] || fail "no timeouts: $line"
    done < <(grep '^curl ' "$cm_dir/calls")
    [[ "$n" -ge 10 ]] || fail "want the downloads of update and home, saw $n curl calls"
}

t_updating_docs_have_no_known_wording_defects() {
    local f
    ! grep -qF 'the files it downloaded' "$repo/docs/updating.md" || fail "docs/updating.md says 'the files it downloaded'"
    for f in docs/updating.md CHANGELOG.md .devcontainer/README.md changelog.d/289.md; do
        ! grep -qE '(^|[ `])codeo --check' "$repo/$f" || fail "$f names 'codeo --check' (the verb is 'codeo update --check')"
    done
}

t_a_second_setup_under_one_name_restores_a_removed_tool() {
    cm_setup twice
    rm -f "$cm_dir/sys/cmp"
    [[ ! -e "$cm_dir/sys/cmp" ]] || fail "setup: cmp is still there after rm"
    cm_setup twice
    [[ -e "$cm_dir/sys/cmp" ]] || fail "a second cm_setup under the same name left cmp missing"
    [[ ! -e "$cm_dir/sys/sys-shared" ]] || fail "a second cm_setup nested a sys-shared directory"
    [[ -e "$cm_sys_shared/cmp" ]] || fail "the shared mirror lost cmp"
}

t_ensure_home_private() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    GH_TOKEN=tok_secret123 cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local f
    for f in .devcontainer/codeo-container.sh .sbx/codeo-sandbox.sh .devcontainer/codeo-host.sh; do
        grep -q " -K - .* https://api.github.com/repos/kbajpai/codeo/contents/$f?ref=main\$" "$cm_dir/calls" || fail "no API fetch of $f: $(cat "$cm_dir/calls")"
    done
    ! grep -q 'raw.githubusercontent.com' "$cm_dir/calls" || fail "a raw URL was used with a token"
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked"
    grep -q 'Authorization: Bearer tok_secret123' "$cm_dir/curl-stdin" || fail "no config on stdin"
    [[ -x "$cm_home/codeo-container.sh" ]] || fail "helper not executable"
}

t_ensure_home_private_rejected_token_retries_public() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    echo 401 >"$cm_dir/api_status"
    GH_TOKEN=tok_secret123 cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q "^curl .* https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-container.sh\$" "$cm_dir/calls" || fail "no public retry: $(cat "$cm_dir/calls")"
    [[ "$(grep 'raw.githubusercontent.com' "$cm_dir/calls" || true)" != *' -K '* ]] || fail "a public retry carried the config"
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked"
    [[ -x "$cm_home/codeo-container.sh" ]] || fail "helper not installed"
}

t_ensure_home_private_rejected_then_raw_fails() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    echo 403 >"$cm_dir/api_status"
    echo 404 >"$cm_dir/raw_status"
    GH_TOKEN=tok_secret123 cm_run home
    [[ ! -e "$cm_home/codeo-container.sh" ]] || fail "a helper was installed"
    [[ "$cm_status" -ne 0 ]] || fail "a rejected token and a failing raw fetch exited 0"
    [[ "$cm_err" == *'codeo: could not download https://api.github.com/repos/kbajpai/codeo/contents/.devcontainer/codeo-container.sh?ref=main: HTTP 403 (check GH_TOKEN, GITHUB_TOKEN or gh auth login)'* ]] || fail "wrong failure message: $cm_err"
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked"
}

# With no token the failure message names the raw URL exactly as it always did.
t_ensure_home_public_failure_message_unchanged() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    echo 404 >"$cm_dir/raw_status"
    GH_TOKEN= GITHUB_TOKEN= cm_run home
    [[ "$cm_status" -ne 0 ]] || fail "a failing raw fetch exited 0"
    [[ "$cm_err" == *'codeo: could not download https://raw.githubusercontent.com/kbajpai/codeo/main/.devcontainer/codeo-container.sh'* ]] || fail "wrong failure message: $cm_err"
    [[ "$cm_err" != *'api.github.com'* && "$cm_err" != *'check GH_TOKEN'* ]] || fail "the public message changed: $cm_err"
}

# ensure_home looks for a token only when a download is about to happen.
t_ensure_home_no_token_lookup_when_nothing_is_fetched() {
    cm_setup "$current"
    local n
    for n in codeo-container.sh codeo-sandbox.sh codeo-host.sh codeo-track.sh; do
        [[ -s "$cm_home/$n" ]] || printf '#!/bin/bash\nexit 0\n' >"$cm_home/$n"
    done
    GH_TOKEN= GITHUB_TOKEN= cm_run home
    [[ "$cm_status" -eq 0 ]] || fail "home exited $cm_status: $cm_err"
    [[ ! -s "$cm_dir/gh_calls" ]] || fail "gh was run though every helper was installed: $(cat "$cm_dir/gh_calls")"
    rm -f "$cm_home"/codeo-container.sh "$cm_dir/gh_calls"
    GH_TOKEN= GITHUB_TOKEN= cm_run home
    [[ "$(grep -c '^auth token' "$cm_dir/gh_calls")" -eq 1 ]] || fail "gh auth token not run once for a missing helper: $(cat "$cm_dir/gh_calls" 2>&1)"
}

# A value that is not a token is noted once on stderr even though the first load happens before a silent fetch.
t_ensure_home_invalid_token_note_shown() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    GH_TOKEN='bad token' cm_run home
    [[ "$cm_err" == *'codeo: GH_TOKEN is not a valid token and is ignored'* ]] || fail "no invalid-token note: $cm_err"
    [[ "$(grep -c 'GH_TOKEN is not a valid token' <<<"$cm_err")" -eq 1 ]] || fail "the note was not shown exactly once: $cm_err"
}

t_ensure_tracker_private() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    GH_TOKEN=tok_secret123 cm_run home
    grep -q " -K - .* https://api.github.com/repos/kbajpai/codeo/contents/.devcontainer/codeo-track.sh?ref=main\$" "$cm_dir/calls" || fail "no API fetch of the tracker: $(cat "$cm_dir/calls")"
    [[ -x "$cm_home/codeo-track.sh" ]] || fail "tracker not installed executable"
}

t_ensure_home_raw_url_never_gets_the_token() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    GH_TOKEN=tok_secret123 CODEO_RAW_URL=https://example.test/x cm_run home
    ! grep -q ' -K \|api.github.com' "$cm_dir/calls" || fail "an authenticated call under CODEO_RAW_URL: $(cat "$cm_dir/calls")"
    [[ ! -e "$cm_dir/curl-stdin" ]] || fail "curl was given the config"
}

# With CODEO_RAW_URL set and no token, the URL asked for and the one a failure names are the base exactly as given,
# a trailing slash included.
t_ensure_home_raw_url_keeps_the_base_as_given() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    GH_TOKEN= GITHUB_TOKEN= CODEO_RAW_URL=https://example.test/x/ cm_run home
    grep -q '^curl .* https://example.test/x//.devcontainer/codeo-container.sh$' "$cm_dir/calls" || fail "the base was altered: $(cat "$cm_dir/calls")"
    ! grep -q '^curl .* https://example.test/x/.devcontainer/' "$cm_dir/calls" || fail "a stripped URL was requested: $(cat "$cm_dir/calls")"
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    echo 404 >"$cm_dir/raw_status"
    GH_TOKEN= GITHUB_TOKEN= CODEO_RAW_URL=https://example.test/x/ cm_run home
    [[ "$cm_err" == *'codeo: could not download https://example.test/x//.devcontainer/codeo-container.sh'* ]] || fail "failure names another URL: $cm_err"
}

t_ensure_tracker_raw_url_keeps_the_base_as_given() {
    cm_setup "$current"
    rm -f "$cm_home"/*.sh
    GH_TOKEN= GITHUB_TOKEN= CODEO_RAW_URL=https://example.test/x/ cm_run home
    grep -q '^curl .* https://example.test/x//.devcontainer/codeo-track.sh$' "$cm_dir/calls" || fail "the tracker base was altered: $(cat "$cm_dir/calls")"
}

t_issue_branch_lookup_uses_scoped_helper() {
    cm_setup "$current"
    printf 'feat/a\n' >"$cm_dir/branches"
    printf 'feat/a\n' >"$cm_dir/has"
    GH_TOKEN=tok_secret123 cm_run issue 5
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    local sub line
    for sub in 'clone --bare' ' fetch -q --prune origin'; do
        line=$(grep -F -- "$sub" "$cm_dir/git-env" | head -1) || true
        [[ -n "$line" ]] || fail "no '$sub' recorded: $(cat "$cm_dir/git-env")"
        [[ "$line" == *'GH_TOKEN=tok_secret123'* && "$line" == *'GIT_CONFIG_COUNT=2'* && "$line" == *'GIT_CONFIG_KEY_1=credential.https://github.com.helper'* ]] || fail "'$sub' not under the scoped helper: $line"
    done
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked"
}

t_rm_proof_fetch_forwards_the_token_by_name() {
    # Never inject host GH_TOKEN into a running issue container: when container fetch fails and host holds
    # GH_TOKEN, verify local branch tips strictly on the host via `git ls-remote` with GH_TOKEN.
    cm_setup "$current"
    rm_stubs
    touch "$cm_dir/fetch_unauth_fail"
    printf 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\trefs/heads/main\n' >"$cm_dir/ls_remote_out"
    printf 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa main\n' >"$cm_dir/g_for-each-ref"
    STUB_GH_TOKEN=tok_secret123 cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "pushed branch: exit $cm_status, err: $cm_err"
    ! grep -q -- '-e GH_TOKEN' "$cm_dir/calls" || fail "GH_TOKEN was injected into docker exec: $(cat "$cm_dir/calls")"
    ! grep -q 'GH_TOKEN=tok_secret123' "$cm_dir/docker-env" || fail "GH_TOKEN entered docker exec environment: $(cat "$cm_dir/docker-env")"
    grep -q '^git ls-remote ' "$cm_dir/calls" || fail "host git ls-remote did not run: $(cat "$cm_dir/calls")"
    grep -q 'ls-remote .*GH_TOKEN=tok_secret123' "$cm_dir/git-env" || fail "host git ls-remote did not use GH_TOKEN: $(cat "$cm_dir/git-env")"
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked into argv, stdout or stderr"
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "not removed"

    # Unpushed local branch tip (SHA absent from host ls-remote) is refused without removing anything.
    cm_setup "$current-unpushed"
    rm_stubs
    touch "$cm_dir/fetch_unauth_fail"
    printf 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\trefs/heads/main\n' >"$cm_dir/ls_remote_out"
    printf 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa feat/5-local\n' >"$cm_dir/g_for-each-ref"
    GH_TOKEN=tok_secret123 cm_run rm 5 --container
    [[ "$cm_status" -eq 1 ]] || fail "unpushed: want exit 1, got $cm_status"
    grep -qF 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa feat/5-local' <<<"$cm_err" || fail "unpushed branch not reported: $cm_err"
    ! grep -q -- '-e GH_TOKEN' "$cm_dir/calls" || fail "unpushed: GH_TOKEN entered docker exec"
    expect_nothing_removed

    # Host ls-remote failure refuses cleanly without removing anything.
    cm_setup "$current-lsfail"
    rm_stubs
    touch "$cm_dir/fetch_unauth_fail" "$cm_dir/ls_remote_fail"
    GH_TOKEN=tok_secret123 cm_run rm 5 --container
    [[ "$cm_status" -eq 1 ]] || fail "lsfail: want exit 1, got $cm_status"
    ! grep -q -- '-e GH_TOKEN' "$cm_dir/calls" || fail "lsfail: GH_TOKEN entered docker exec"
    expect_nothing_removed
}

t_rm_proof_fetch_uses_container_credentials_first() {
    cm_setup "$current"
    rm_stubs
    # Host token lacks access, while container's own credentials succeed; host token never enters docker exec.
    touch "$cm_dir/fetch_auth_fail"
    STUB_GH_TOKEN=tok_no_access cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "host token lacking access broke codeo rm: exit $cm_status, err: $cm_err"
    ! grep -q -- '-e GH_TOKEN' "$cm_dir/calls" || fail "host token was forwarded though container credentials worked: $(cat "$cm_dir/calls")"
    ! grep -q 'GH_TOKEN=tok_no_access' "$cm_dir/docker-env" || fail "host token entered docker exec environment"
    grep -q '^docker rm -f codeo-alice-2bd806c9-5' "$cm_dir/calls" || fail "not removed"
}

t_rm_proof_fetch_refuses_host_token_on_unsafe_repo_config() {
    # Even when a container's .git/config has hostile keys, host GH_TOKEN NEVER enters docker exec;
    # verification runs strictly on the host via git ls-remote and uncredentialed read-only container commands.
    local bad_key
    for bad_key in http.proxy http.https://github.com.sslverify url.https://evil.example/.insteadof credential.helper include.path remote.origin.proxy core.hookspath; do
        cm_setup "$current-${bad_key//[^a-zA-Z0-9]/_}"
        rm_stubs
        touch "$cm_dir/fetch_unauth_fail"
        printf 'core.bare\n%s\n' "$bad_key" >"$cm_dir/g_config"
        printf 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\trefs/heads/main\n' >"$cm_dir/ls_remote_out"
        printf 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa feat/5-dirty\n' >"$cm_dir/g_for-each-ref"
        STUB_GH_TOKEN=tok_secret123 cm_run rm 5 --container
        [[ "$cm_status" -eq 1 ]] || fail "$bad_key: want refusal (exit 1), got $cm_status"
        ! grep -q -- '-e GH_TOKEN' "$cm_dir/calls" || fail "$bad_key: forwarded GH_TOKEN into docker exec: $(cat "$cm_dir/calls")"
        ! grep -q 'GH_TOKEN=tok_secret123' "$cm_dir/docker-env" || fail "$bad_key: GH_TOKEN entered docker exec environment"
        expect_nothing_removed
    done
}

t_rm_proof_fetch_unchanged_without_a_token() {
    cm_setup "$current"
    rm_stubs
    cm_run rm 5 --container
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    grep -q '^docker exec codeo-alice-2bd806c9-5 git -C [^ ]* fetch --prune origin$' "$cm_dir/calls" || fail "the fetch argv changed: $(cat "$cm_dir/calls")"
    grep -q '^docker exec codeo-alice-2bd806c9-5 git -C [^ ]* fetch origin +refs/pull/\*/head:refs/remotes/origin/pr/\*$' "$cm_dir/calls" || fail "the pr fetch argv changed: $(cat "$cm_dir/calls")"
    ! grep -q '^docker exec -e' "$cm_dir/calls" || fail "-e without a token"
}

t_stale_container_script_warns_to_run_update() {
    cm_setup "$current"
    printf '#!/bin/bash\n' >"$cm_home/codeo-sandbox.sh"
    printf '#!/bin/bash\n' >"$cm_home/codeo-host.sh"
    printf '#!/bin/bash\n' >"$cm_home/codeo-track.sh"
    cat >"$cm_home/codeo-container.sh" <<'OLD'
#!/usr/bin/env bash
echo 'usage: codeo-container.sh home | issue | shell' >&2
case "${1:-}" in
    home | issue | shell) exit 0 ;;
    *) exit 2 ;;
esac
OLD
    chmod +x "$cm_home/codeo-container.sh"
    cm_run open home
    [[ "$cm_status" -eq 1 ]] || fail "stale open exit $cm_status, want 1: $cm_err"
    [[ "$cm_err" == *"$cm_home/codeo-container.sh"* && "$cm_err" == *"codeo update"* ]] || fail "stale stderr: $cm_err"
    ! grep -q '^curl ' "$cm_dir/calls" || fail "made a network call"
    # A genuinely unknown verb still prints usage and exits 2.
    cm_run frobnicate
    [[ "$cm_status" -eq 2 && "$cm_err" == *"usage: codeo"* ]] || fail "unknown verb: rc=$cm_status err=$cm_err"
}

t_list_sandbox_lock_without_trailing_newline() {
    list_verbose_setup
    printf 'user: bob\nhost: laptop\nstarted: 2026-12-18T09:00:00Z' >"$cm_home/codeo-8/.codeo/active"
    cm_run list --verbose
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, err: $cm_err"
    [[ "$(list_cell "$(list_line '#8 ')" LOCK BRANCH)" == 'bob@laptop since 2026-12-18T09:00:00Z' ]] || fail "lock without trailing newline: $cm_out"
}

t_list_pool_aware_on_controller() {
    cm_setup "$current"
    list_stubs
    # Without pool.conf, output has no HOST column.
    printf 'codeo-alice-2bd806c9-5\trunning\tUp 2 hours\n' >"$cm_dir/docker_out"
    printf '/codeo-alice-2bd806c9-5\timg:5\tcodeo-alice-2bd806c9-5\talice\tkbajpai/codeo\tissue\t/workspaces=volume:codeo-alice-2bd806c9-5\n' >"$cm_dir/inspect_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "unpooled exit $cm_status, err: $cm_err"
    [[ "$(head -n 1 <<<"$cm_out")" != *HOST* ]] || fail "unpooled had HOST column: $cm_out"

    # Controller with pool.conf + stubbed codeo-pool.sh: adds HOST column, merges remote rows, keeps local sandbox, handles down worker.
    printf 'role=controller\nname=local\nowner=alice\n' >"$cm_home/serve.conf"
    printf 'mac eng@mac.lan 22\ndown eng@down.lan 22\n' >"$cm_home/pool.conf"
    cat >"$cm_home/codeo-pool.sh" <<POOLSTUB
#!/usr/bin/env bash
if [[ "\${1:-}" == list ]]; then
    printf 'mac\t1\t5\t#5\tcontainer\tcodeo-alice-2bd806c9-5\tcodeo-alice-2bd806c9-5\trunning\t1 hour\tclean\tfeat/5-mac\n'
    printf 'mac\t1\t9\t#9\tcontainer\tcodeo-alice-2bd806c9-9\tcodeo-alice-2bd806c9-9\tstopped\t3 hours\t-\t-\n'
    if [[ -e "$cm_dir/pool_fail" ]]; then
        echo "codeo: skipped down: did not answer" >&2
        exit 1
    fi
    exit 0
fi
exit 0
POOLSTUB
    chmod +x "$cm_home/codeo-pool.sh"
    printf 'codeo-7  claude  running (detached)\n' >"$cm_dir/sbx_out"
    cm_run list
    [[ "$cm_status" -eq 0 ]] || fail "pooled exit $cm_status, err: $cm_err"
    [[ "$(head -n 1 <<<"$cm_out")" == *BRANCH*HOST ]] || fail "pooled header missing HOST: $cm_out"
    # Duplicate issue #5 appears twice (local and mac), #9 on mac, local sandbox #7 gets local.
    [[ "$(grep -c '^#5 ' <<<"$cm_out")" -eq 2 ]] || fail "duplicate #5 not both shown: $cm_out"
    grep -qE '^#5 .* local$' <<<"$cm_out" || fail "missing local #5: $cm_out"
    grep -qE '^#5 .* mac$' <<<"$cm_out" || fail "missing mac #5: $cm_out"
    grep -qE '^#9 .* mac$' <<<"$cm_out" || fail "missing mac #9: $cm_out"
    grep -qE '^#7 .*sandbox.* local$' <<<"$cm_out" || fail "sandbox missing local host: $cm_out"

    # Unreachable worker reported on stderr, responding hosts still printed, exit 1.
    touch "$cm_dir/pool_fail"
    cm_run list
    [[ "$cm_status" -eq 1 ]] || fail "partial failure exit $cm_status, want 1"
    [[ "$cm_err" == *"codeo: skipped down: did not answer"* ]] || fail "stderr: $cm_err"
    grep -qE '^#9 .* mac$' <<<"$cm_out" || fail "responding host omitted on partial failure: $cm_out"
}

# The tool directory holds the host's own bash and lock and hash tools: on a Mac /usr/bin and /bin have bash 3.2 and no flock.
t_harness_tool_dir_has_the_hosts_tools() {
    cm_setup "$current"
    [[ "$cm_dir/sys/bash" -ef "$bash_abs" ]] || fail "sys/bash is not $bash_abs"
    local t
    for t in flock jq sha256sum shasum; do
        command -v "$t" >/dev/null 2>&1 || continue
        [[ -x "$cm_dir/sys/$t" ]] || fail "sys/$t is missing"
    done
    [[ "$scratch" == "$(cd "$scratch" && pwd -P)" ]] || fail "scratch is not a physical path: $scratch"
}

cases=(
    t_harness_tool_dir_has_the_hosts_tools
    t_stale_container_script_warns_to_run_update
    t_list_sandbox_lock_without_trailing_newline
    t_list_pool_aware_on_controller
    t_issue_branch_lookup_uses_scoped_helper
    t_rm_proof_fetch_forwards_the_token_by_name
    t_rm_proof_fetch_uses_container_credentials_first
    t_rm_proof_fetch_refuses_host_token_on_unsafe_repo_config
    t_rm_proof_fetch_unchanged_without_a_token
    t_gate_without_args_usage
    t_engine_saves_and_prints
    t_engine_precedence_flag_env_saved_detect
    t_engine_rejects_other_values
    t_issue_sandbox_agy_is_refused
    t_shell_and_open_home_resolve_the_engine
    t_agy_by_path_alone_says_so
    t_shell_and_open_home_export_only_agy
    t_gate_honours_the_saved_agy_engine
    t_gate_execs_the_plugin_gate_sh
    t_gate_without_a_plugin_exits_4
    t_shell_ignores_another_owners_legacy_named_container
    t_resolve_reads_no_label_when_the_listing_fails
    t_home_passes_the_clone_it_was_started_in
    t_every_fetch_has_timeouts
    t_home_passes_the_clone_whatever_the_case_of_its_origin
    t_home_passes_nothing_from_another_repository
    t_home_passes_nothing_without_a_dockerfile
    t_home_passes_nothing_when_repo_url_is_set
    t_issue_passes_the_clone_for_a_container_not_a_sandbox
    t_an_inherited_codeo_checkout_is_dropped
    t_issue_dispatches_to_pool_by_default_on_a_controller
    t_issue_notes_the_local_start_when_controller_is_active
    t_issue_prints_no_note_without_a_pool
    t_issue_prints_no_note_for_a_sandbox
    t_issue_refuses_when_a_pool_host_holds_it
    t_issue_goes_on_when_no_host_holds_it
    t_issue_stops_when_a_host_does_not_answer
    t_no_args_usage
    t_unknown_command_usage
    t_bad_number_usage
    t_bad_branch_usage
    t_missing_arg_usage
    t_home_runs_script
    t_codeo_issue_does_not_need_codeo_serve_sh
    t_codeo_serve_needs_it
    t_runs_from_any_directory
    t_issue_with_branch
    t_issue_accepts_valid_branch
    t_issue_rebuild_flag
    t_the_image_check_fix_text_is_accepted_with_a_sandbox_default
    t_home_bad_flag_usage
    t_issue_branch_lookup_one
    t_issue_lookup_none
    t_issue_lookup_several
    t_shell_container
    t_first_use_downloads
    t_creates_home
    t_help_lists_commands
    t_executable_bash
    t_suite_covers
    t_exit_status_passthrough
    t_download_failure
    t_download_not_script
    t_lookup_clone_atomic
    t_lookup_checks_file_without_blob
    t_concurrent_first_use
    t_lookup_repoints_clone_at_url
    t_lookup_uses_lstrip
    t_issue_sandbox_flag
    t_issue_default_sandbox
    t_issue_rebuild_sandbox_usage
    t_default_show_and_save
    t_shell_sandbox
    t_shell_neither
    t_shell_both
    t_shell_container_found
    t_open_sandbox
    t_open_container_runs_codeo_container_open
    t_open_home_runs_codeo_container_open_home
    t_open_container_passes_override
    t_open_pool_host_is_not_supported
    t_open_sandbox_is_unchanged
    t_open_sandbox_without_a_flag_asks_for_the_login_as_before
    t_open_home_with_a_flag_is_usage
    t_open_sandbox_with_override_is_usage
    t_run_path_has_no_host_programs
    t_no_docker_program
    t_sandbox_uses_home_clone
    t_list_rows
    t_list_empty
    t_list_no_programs
    t_list_docker_down
    t_list_sbx_down
    t_list_worktree_down
    t_list_one_down_nothing_shown
    t_shell_listing_down_nothing_found
    t_shell_docker_down_sandbox_found
    t_shell_docker_down_sandbox_flag
    t_home_rebuild_twice_usage
    t_lookup_quiet_git
    t_lookup_branch_list_failure
    t_credentials_in_the_repo_url_never_reach_a_message
    t_help_names_kind_flags
    t_comments_within_120_columns
    t_list_extra_args_usage
    t_ls_is_list
    t_ls_help_forms
    t_ls_usage_survives_a_early_reader
    t_list_sandbox_clone_is_never_hashed
    t_host_kinds_exact_name
    t_bootstrap_installs_a_missing_man_page
    t_bootstrap_leaves_an_existing_page
    t_bootstrap_without_home_is_silent
    t_bootstrap_unwritable_is_silent
    t_bootstrap_is_skipped_by_update
    t_bootstrap_is_skipped_for_the_update_completion_run
    t_one_update_from_a_codeo_without_the_man_page_installs_it
    t_first_use_downloads_codeo_host
    t_codeo_has_no_readlink_f
    t_relative_codeo_home
    t_relative_codeo_home_rm
    t_relative_overrides_made_absolute
    t_home_checkout_collision
    t_home_checkout_collision_git_file
    t_home_checkout_collision_stops_go_and_sandbox_done
    t_home_dir_xdg_and_legacy_precedence
    t_default_mkdir_failure_is_one_line
    t_home_unset
    t_home_dir_uncreatable
    t_rebuild_saved_sandbox_usage
    t_shell_home_sandbox_usage
    t_codeo_sbx_honoured
    t_issue_lookup_invalid_branch
    t_issue_yes_passthrough
    t_yes_refused_elsewhere
    t_usage_and_help_list_yes
    t_version_flags_print_the_constant
    t_version_equals_plugin_json
    t_version_extra_args_usage
    t_help_and_usage_list_version
    t_keychain_locked_stops_before_any_call
    t_home_go_and_done_refuse_on_a_worker
    t_home_go_and_done_go_on_on_a_controller_and_an_unconfigured_host
    t_a_worker_still_runs_issue_shell_and_rm
    t_keychain_unlocked_goes_on
    t_keychain_skipped_off_macos
    t_home_clone_refuses_a_non_home_checkout
    t_home_clone_env_wins_over_cwd
    t_bad_arguments_are_usage_before_the_keychain
    t_usage_and_help_list_go_and_done
    t_override_with_old_tracker_names_update
    t_list_shows_only_own_and_legacy
    t_list_shows_an_unlabelled_container_as_unowned
    t_list_skips_another_owners_legacy_named_container_without_exec
    t_list_prints_one_row_for_an_issue_the_caller_owns
    t_list_reads_the_branch_of_a_running_owner_container
    t_list_header_and_alignment
    t_list_kind_column
    t_list_shows_own_home_first
    t_list_never_shows_another_owners_home
    t_list_tree_state
    t_list_up_age
    t_list_workspace_column
    t_list_inspect_failure_keeps_rows
    t_list_inspect_noise_does_not_shift_workspaces
    t_list_detached_head_still_shows_the_tree
    t_list_a_sandbox_clone_that_is_not_a_repository_has_no_tree
    t_list_verbose_columns
    t_list_verbose_details
    t_list_verbose_freshness_and_lock
    t_list_verbose_resources
    t_list_verbose_stopped_branch_from_volume_label
    t_list_verbose_changes_nothing
    t_list_verbose_orphan_volumes
    t_list_verbose_orphan_volumes_only
    t_list_lock_control_characters_are_stripped
    t_list_branch_and_label_control_characters_are_stripped
    t_list_default_does_not_list_volumes
    t_list_volume_listing_failure
    t_list_rejects_unknown_option
    t_first_use_downloads_tracker
    t_shell_uses_a_tty_and_runs_on_the_holder
    t_shell_runs_on_the_holder_from_the_home
    t_a_pool_conf_without_the_pool_script_says_so_and_goes_local
    t_pool_holder_removes_its_temp_file_on_interrupt
    t_shell_local_holder_is_today
    t_remote_holder_does_not_win_over_a_local_sandbox
    t_failed_lookup_with_a_local_sandbox_stops_for_an_unanswered_or_ambiguous_holder
    t_remote_holder_with_container_flag_or_no_sandbox_runs_remotely
    t_shell_names_docker_when_this_docker_did_not_answer
    t_sandbox_flag_stays_local
    t_issue_verbose_flag_sets_codeo_verbose_and_is_not_forwarded
    t_home_verbose_flag_in_either_order
    t_codeo_verbose_env_is_passed_through
    t_verbose_is_rejected_where_it_does_not_apply
    t_help_lists_verbose
    t_updating_docs_have_no_known_wording_defects
    t_plugin_root_matches_codeo_root_sh
    t_keychain_missing_file_goes_on
    t_init_check_finds_codeo_init_past_noise
    t_init_check_names_slash_commands_seen
    t_live_claude_lists_the_init_command
    t_a_second_setup_under_one_name_restores_a_removed_tool
    t_ensure_home_private
    t_ensure_home_private_rejected_token_retries_public
    t_ensure_home_private_rejected_then_raw_fails
    t_ensure_home_public_failure_message_unchanged
    t_ensure_home_invalid_token_note_shown
    t_ensure_home_no_token_lookup_when_nothing_is_fetched
    t_ensure_tracker_private
    t_ensure_home_raw_url_never_gets_the_token
    t_ensure_home_raw_url_keeps_the_base_as_given
    t_ensure_tracker_raw_url_keeps_the_base_as_given
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
