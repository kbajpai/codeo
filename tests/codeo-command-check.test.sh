#!/usr/bin/env bash
# Guards .devcontainer/codeo, the host command, for codeo update --check and the --check alias, and the checks on a checked project.
# Split out of tests/codeo-command.test.sh (issue #409); the stubbed host, the helpers and the tool mirror live in
# tests/fixtures/codeo-command-lib.sh. Each case is a function named in the final cases=( ... ) array.
#
#   bash tests/codeo-command-check.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# shellcheck source=fixtures/codeo-command-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/fixtures/codeo-command-lib.sh"

t_check_skew_line_is_last() {
    local new=9.9.9
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md" ]] || fail "skew line not last: $cm_out"
    [[ "$(tail -n 2 <<<"$cm_out" | head -n 1)" == *" files would change; run codeo update" ]] || fail "would-change line not before it: $cm_out"
}

# check_listing: every file and directory under the home dir, the install dir and the man dir with its
# mtime, inode and checksum.
check_listing() {
    find "$cm_home" "$cm_dir/inst" "$cm_dir/h" | sort | while IFS= read -r f; do file_state "$f"; done
    update_snapshot
}

# expect_check_clean: the staging directory is gone and no curl call wrote outside it.
expect_check_clean() {
    [[ -z "$(ls -A "$cm_tmp")" ]] || fail "staging left in TMPDIR: $(ls -A "$cm_tmp")"
    local o
    while IFS= read -r o; do
        [[ "$o" == "$cm_tmp/codeo-check."*/* ]] || fail "curl wrote outside the staging directory: $o"
    done < <(grep '^curl ' "$cm_dir/calls" | sed -n 's/.* -o \([^ ]*\) .*/\1/p')
}

t_check_listing_sees_a_touched_file() {
    check_setup
    local before
    before=$(check_listing)
    [[ "$before" == *"$cm_dir/inst/codeo "* ]] || fail "listing has no state line for codeo: $before"
    sleep 1.1
    touch "$cm_dir/inst/codeo"
    [[ "$(check_listing)" != "$before" ]] || fail "a touched file left the listing unchanged"
}

t_check_exits_0_when_current() {
    local a old
    for a in --check --dry-run; do
        check_setup
        old=$(update_old_version)
        cm_run update "$a"
        [[ "$cm_status" -eq 0 ]] || fail "$a: exit $cm_status: $cm_err"
        [[ "$cm_out" == "codeo is already the newest version (v$old)." ]] || fail "$a: stdout: $cm_out"
        [[ -z "$cm_err" ]] || fail "$a: stderr: $cm_err"
        expect_check_clean
    done
}

t_check_lists_files_and_exits_100_when_behind() {
    local a old new=9.9.9 want size_c size_s size_t size_x
    for a in --check --dry-run; do
        check_setup
        old=$(update_old_version)
        printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
        printf '#!/bin/bash\n# changed sandbox\n' >"$cm_dir/body_codeo-sandbox.sh"
        printf '#!/bin/bash\n# changed track\n' >"$cm_dir/body_codeo-track.sh"
        update_codeo_body "$new" >"$cm_dir/body_codeo"
        echo codeo.1 >"$cm_dir/fail"
        size_c=$(upd_bytes '#!/bin/bash\n# changed container\n')
        size_s=$(upd_bytes '#!/bin/bash\n# changed sandbox\n')
        size_t=$(upd_bytes '#!/bin/bash\n# changed track\n')
        size_x=$(wc -c <"$cm_dir/body_codeo" | tr -d ' ')
        want="Would get:1 codeo-container.sh [$size_c B]"$'\n'"Would get:2 codeo-sandbox.sh [$size_s B]"$'\n'"Hit:3 codeo-host.sh"$'\n'
        want+="Would get:4 codeo-track.sh [$size_t B]"$'\n'"Hit:5 codeo-serve.sh"$'\n'"Hit:6 codeo-pool.sh"$'\n'"Hit:7 codeo-worktree.sh"$'\n'"Would get:8 codeo [$size_x B]"$'\n'
        want+="Would fetch 4 files ($((size_c + size_s + size_t + size_x)) B)"$'\n'"codeo v$old → v$new"$'\n'"4 files would change; run codeo update"
        cm_run update "$a"
        [[ "$cm_status" -eq 100 ]] || fail "$a: exit $cm_status: $cm_err"
        [[ "$cm_out" == "$want" ]] || fail "$a: stdout: $cm_out"$'\n'"want: $want"
        [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: note: could not download "* ]] || fail "$a: stderr: $cm_err"
        expect_check_clean
    done
}

t_check_changes_nothing() {
    local a variant before after
    for a in --check --dry-run; do
        for variant in newer same_script man_only missing_script; do
            check_setup
            case "$variant" in
                newer)
                    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
                    update_codeo_body 9.9.9 >"$cm_dir/body_codeo"
                    ;;
                same_script) printf '#!/bin/bash\n# changed track\n' >"$cm_dir/body_codeo-track.sh" ;;
                man_only) printf '.TH CODEO 1\n.SH NAME\nchanged\n' >"$cm_dir/body_codeo.1" ;;
                missing_script) rm -f "$cm_home/codeo-host.sh" ;;
            esac
            before=$(check_listing)
            : >"$cm_dir/calls"
            cm_run update "$a"
            after=$(check_listing)
            [[ "$cm_status" -eq 100 ]] || fail "$a $variant: exit $cm_status: $cm_err"
            [[ "$before" == "$after" ]] || fail "$a $variant: installed state changed"$'\n'"$(diff <(echo "$before") <(echo "$after"))"
            ! grep -q '^mv ' "$cm_dir/calls" || fail "$a $variant: mv ran: $(grep '^mv ' "$cm_dir/calls")"
            expect_check_clean
            [[ -n "$(grep -c '^curl ' "$cm_dir/calls")" ]] || fail "$a $variant: no download"
        done
    done
}

t_check_same_version_differing_files_is_behind() {
    local old
    check_setup
    old=$(update_old_version)
    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status: $cm_err"
    grep -qE '^Would get:1 codeo-container.sh \[' <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q '^Hit:2 codeo-sandbox.sh$' <<<"$cm_out" || fail "stdout: $cm_out"
    [[ "$(tail -n 2 <<<"$cm_out")" == "codeo v$old (files refreshed)"$'\n'"1 file would change; run codeo update" ]] || fail "stdout: $cm_out"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
}

t_check_without_codeo_home() {
    local a n
    for a in --check --dry-run; do
        update_setup "$current-$a"
        cm_tmp="$cm_dir/tmp"
        mkdir -p "$cm_tmp"
        rm -rf "$cm_home"
        cm_run update "$a"
        [[ "$cm_status" -eq 100 ]] || fail "$a: exit $cm_status: $cm_err"
        n=$(grep -c '^Would get:' <<<"$cm_out" || true)
        [[ "$n" -eq 9 ]] || fail "$a: $n Would get lines: $cm_out"
        grep -q '^Would fetch 9 files' <<<"$cm_out" || fail "$a: stdout: $cm_out"
        [[ ! -e "$cm_home" ]] || fail "$a: CODEO_HOME was created"
        expect_check_clean
    done
}

t_check_failures_are_1_not_100() {
    local c
    for c in download checksum version nocmp nosha; do
        check_setup
        case "$c" in
            download) echo codeo-track.sh >"$cm_dir/fail" ;;
            checksum) printf '%s  .devcontainer/codeo\n' 0000000000000000000000000000000000000000000000000000000000000000 >"$cm_dir/body_SHA256SUMS" ;;
            version) ;;
            nocmp) rm -f "$cm_dir/sys/cmp" "$cm_dir/bin/cmp" ;;
            nosha) rm -f "$cm_dir/sys/sha256sum" "$cm_dir/sys/shasum" "$cm_dir/bin/sha256sum" ;;
        esac
        printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
        if [[ "$c" == version ]]; then cm_run update --check --version v9.9.9; else cm_run update --check; fi
        [[ "$cm_status" -eq 1 ]] || fail "$c: exit $cm_status, want 1: $cm_out / $cm_err"
        [[ "$cm_err" == codeo:* ]] || fail "$c: no codeo: line: $cm_err"
        ! grep -qiE 'would|Get:|Hit:' <<<"$cm_out" || fail "$c: an update was listed: $cm_out"
        expect_check_clean
    done
}

t_check_man_page_problem_is_a_note() {
    check_setup
    echo codeo.1 >"$cm_dir/fail"
    cm_run update --check
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: note: could not download "*"codeo.1; the man page would not be updated" ]] || fail "stderr: $cm_err"
    [[ "$cm_out" == "codeo is already the newest version ("* ]] || fail "stdout: $cm_out"
    ! grep -q 'codeo.1' <<<"$cm_out" || fail "man page listed: $cm_out"
    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "differing: exit $cm_status: $cm_err"
    ! grep -q 'codeo.1' <<<"$cm_out" || fail "man page listed: $cm_out"
    grep -q '^1 file would change' <<<"$cm_out" || fail "stdout: $cm_out"
    expect_check_clean
}

t_check_quiet_is_exit_code_only() {
    local a
    for a in -q --quiet; do
        check_setup
        cm_run update --check "$a"
        [[ "$cm_status" -eq 0 && -z "$cm_out" && -z "$cm_err" ]] || fail "$a current: $cm_status $cm_out / $cm_err"
        printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
        echo codeo.1 >"$cm_dir/fail"
        cm_run update --dry-run "$a"
        [[ "$cm_status" -eq 100 && -z "$cm_out" && -z "$cm_err" ]] || fail "$a behind: $cm_status $cm_out / $cm_err"
        expect_check_clean
    done
}

# check_expect_completions <old> <n> <shell>...: --check and --dry-run on the current fixture list exactly the
# stale completions, then the refreshed line and the count; nothing else is written.
check_expect_completions() {
    local old=$1 n=$2 a want before after sh
    shift 2
    want=""
    for sh in "$@"; do want+="Would install $sh completion"$'\n'; done
    want+="codeo v$old (files refreshed)"$'\n'
    if [[ "$n" -eq 1 ]]; then want+="1 file would change; run codeo update"; else want+="$n files would change; run codeo update"; fi
    for a in --check --dry-run; do
        before=$(check_listing)
        cm_run update "$a"
        after=$(check_listing)
        [[ "$cm_status" -eq 100 ]] || fail "$a: exit $cm_status: $cm_err"
        [[ "$cm_out" == "$want" ]] || fail "$a: stdout: $cm_out"$'\n'"want: $want"
        [[ -z "$cm_err" ]] || fail "$a: stderr: $cm_err"
        [[ "$before" == "$after" ]] || fail "$a: installed state changed"$'\n'"$(diff <(echo "$before") <(echo "$after"))"
        expect_check_clean
    done
}

t_check_missing_completion_is_a_change() {
    local old
    check_setup
    old=$(update_old_version)
    rm -f "$(update_comp_bash)"
    check_expect_completions "$old" 1 bash
}

t_check_stale_completion_is_a_change() {
    local old
    check_setup
    old=$(update_old_version)
    printf '# stale\n' >"$(update_comp_zsh)"
    check_expect_completions "$old" 1 zsh
    printf '# stale\n' >"$(update_comp_bash)"
    check_expect_completions "$old" 2 bash zsh
    check_setup
    printf '# stale\n' >"$(update_comp_bash)"
    check_expect_completions "$old" 1 bash
}

t_check_completion_not_listed_when_a_file_differs() {
    check_setup
    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
    rm -f "$(update_comp_bash)"
    : >"$cm_dir/calls"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status: $cm_err"
    grep -q '^1 file would change' <<<"$cm_out" || fail "stdout: $cm_out"
    ! grep -q completion <<<"$cm_out" || fail "completion listed: $cm_out"
    ! grep -Eq ' completion (bash|zsh)' "$cm_dir/calls" || fail "completion call: $(cat "$cm_dir/calls")"
    expect_check_clean
}

t_check_quiet_completion_exit_code() {
    check_setup
    rm -f "$(update_comp_bash)"
    cm_run update --check -q
    [[ "$cm_status" -eq 100 && -z "$cm_out" && -z "$cm_err" ]] || fail "$cm_status $cm_out / $cm_err"
    expect_check_clean
}

t_check_home_unset_notes_and_lists_nothing() {
    check_setup
    printf '#!/bin/bash\nunset HOME\nexec "%s" "%s/inst/codeo" "$@"\n' "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    cm_run update --check
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" == "codeo: note: HOME is not set; the bash and zsh completions would not be updated" ]] || fail "stderr: $cm_err"
    ! grep -qiE 'would|Get:' <<<"$cm_out" || fail "something listed: $cm_out"
}

t_check_adopted_project() {
    local before after
    check_setup
    adopt_command
    cp "$cm_dir/inst/codeo" "$cm_dir/body_codeo"
    cm_repo="$cm_dir/notags.git"
    git init -q --bare "$cm_repo"
    cm_run update --check
    [[ "$cm_status" -eq 0 ]] || fail "identical: exit $cm_status: $cm_err"
    expect_check_clean
    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
    before=$(check_listing)
    : >"$cm_dir/calls"
    cm_run update --check
    after=$(check_listing)
    [[ "$cm_status" -eq 100 ]] || fail "differs: exit $cm_status: $cm_err"
    [[ "$before" == "$after" ]] || fail "installed state changed"
    expect_check_clean
    expect_branch_urls
    ! grep -q '^mv ' "$cm_dir/calls" || fail "mv ran"
}

cases=(
    t_check_listing_sees_a_touched_file
    t_check_exits_0_when_current
    t_check_lists_files_and_exits_100_when_behind
    t_check_changes_nothing
    t_check_same_version_differing_files_is_behind
    t_check_skew_line_is_last
    t_check_without_codeo_home
    t_check_failures_are_1_not_100
    t_check_man_page_problem_is_a_note
    t_check_quiet_is_exit_code_only
    t_check_missing_completion_is_a_change
    t_check_stale_completion_is_a_change
    t_check_completion_not_listed_when_a_file_differs
    t_check_quiet_completion_exit_code
    t_check_home_unset_notes_and_lists_nothing
    t_check_adopted_project
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
