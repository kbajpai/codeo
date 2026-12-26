#!/usr/bin/env bash
# Guards .devcontainer/codeo, the host command, for codeo update, first half of its cases (the second half is in tests/codeo-command-update-2.test.sh).
# Split out of tests/codeo-command.test.sh (issue #409); the stubbed host, the helpers and the tool mirror live in
# tests/fixtures/codeo-command-lib.sh. Each case is a function named in the final cases=( ... ) array.
#
#   bash tests/codeo-command-update.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# shellcheck source=fixtures/codeo-command-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/fixtures/codeo-command-lib.sh"

t_update_replaces_three() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q "^Fetched 9 files" <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q 'new codeo-container.sh' "$cm_home/codeo-container.sh" || fail "container script not replaced"
    grep -q 'new codeo-sandbox.sh' "$cm_home/codeo-sandbox.sh" || fail "sandbox script not replaced"
    grep -q 'new codeo-worktree.sh' "$cm_home/codeo-worktree.sh" || fail "worktree script not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    [[ -x "$cm_home/codeo-track.sh" && -x "$cm_home/codeo-worktree.sh" ]] || fail "tracker or worktree not executable"
    [[ -x "$cm_home/codeo-container.sh" && -x "$cm_home/codeo-sandbox.sh" && -x "$cm_dir/inst/codeo" ]] ||
        fail "an installed file is not executable"
    [[ "$(modes_of "$cm_home/codeo-container.sh" "$cm_home/codeo-sandbox.sh" "$cm_home/codeo-worktree.sh" "$cm_dir/inst/codeo")" == 755 ]] || fail "installed files are not all mode 755"
    [[ "$(grep -c "^curl " "$cm_dir/calls")" -eq 10 ]] || fail "want ten curl calls (SHA256SUMS and nine files): $(cat "$cm_dir/calls")"
    local mvs
    mvs=$(grep '^mv ' "$cm_dir/calls")
    [[ "$(grep -v "completion" <<<"$mvs" | tail -n 1)" == "mv "*" $cm_dir/inst/codeo" ]] || fail "last script mv is not onto codeo: $mvs"
    [[ "$(grep -c " $cm_dir/inst/codeo\$" <<<"$mvs")" -eq 1 ]] || fail "codeo moved more than once: $mvs"
    [[ "$mvs" == *" $cm_home/codeo-container.sh"* && "$mvs" == *" $cm_home/codeo-sandbox.sh"* ]] ||
        fail "scripts not moved into home: $mvs"
    [[ -z "$(find "$cm_home" -name '.update.*')" ]] || fail "temp directory left"
}

t_update_prints_get_and_hit_lines() {
    update_same_everything
    local old new=9.9.9 f out want n=0 size total=0
    old=$(update_old_version)
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    rm -f "$cm_dir/body_codeo-container.sh" "$cm_dir/body_codeo-sandbox.sh" "$cm_dir/body_codeo.1"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    for f in codeo-container.sh codeo-sandbox.sh codeo-host.sh codeo-track.sh codeo-serve.sh codeo-pool.sh codeo-worktree.sh codeo codeo.1; do
        n=$((n + 1))
        case "$f" in
            codeo-host.sh | codeo-track.sh | codeo-serve.sh | codeo-pool.sh | codeo-worktree.sh) want+="Hit:$n $f"$'\n' ;;
            *)
                case "$f" in
                    codeo) size=$(wc -c <"$cm_dir/body_codeo" | tr -d ' ') ;;
                    codeo.1) size=$(upd_bytes '.TH TEST 1\n') ;;
                    *) size=$(upd_bytes "#!/bin/bash\n# new $f\n") ;;
                esac
                total=$((total + size))
                want+="Get:$n $f [$size B]"$'\n'
                ;;
        esac
    done
    out=$(sed -E 's/^(Fetched 4 files \('"$total"' B\) in )[0-9]+s$/\1Ns/' < <(grep -v " completion\$" <<<"$cm_out"))
    want+="Fetched 4 files ($total B) in Ns"$'\n'"codeo v$old → v$new"
    [[ "$out" == "$want" ]] || fail "stdout: $cm_out"$'\n'"want: $want"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
}

t_update_already_newest() {
    update_same_everything
    local old f before after
    old=$(update_old_version)
    cm_run update
    [[ -s "$(update_comp_bash)" && -s "$(update_comp_zsh)" ]] || fail "completions not written"
    : >"$cm_dir/calls"
    snap() { for f in "$cm_home"/*.sh "$cm_dir/inst/codeo" "$(update_man)"; do mtime_inode_of "$f"; done; }
    before=$(snap)
    sleep 1.1
    cm_run update
    after=$(snap)
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_out" == "codeo is already the newest version (v$old)." ]] || fail "stdout: $cm_out"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
    [[ "$before" == "$after" ]] || fail "a file was written: $before / $after"
    ! grep -q '^mv ' "$cm_dir/calls" || fail "mv ran"
}

# expect_no_temp_copy: the install directory holds only codeo and nothing hidden is left in the home directory.
expect_no_temp_copy() {
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo: $(ls -A "$cm_dir/inst")"
    [[ -z "$(find "$cm_home" -mindepth 1 \( -name '.codeo.*' -o -name '.update.*' \))" ]] || fail "temp file left in home"
}

t_update_same_version_files_differ() {
    update_same_everything
    local old
    old=$(update_old_version)
    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(grep -v " completion\$" <<<"$cm_out" | tail -n 1)" == "codeo v$old (files refreshed)" ]] || fail "stdout: $cm_out"
    grep -qE '^Fetched 1 files \(' <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q '^Hit:2 codeo-sandbox.sh$' <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q 'changed container' "$cm_home/codeo-container.sh" || fail "container not replaced"
    expect_no_temp_copy
    update_same_everything
    printf '.TH CODEO 1\n.SH NAME\nchanged\n' >"$cm_dir/body_codeo.1"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "man only: exit $cm_status: $cm_err"
    expect_no_temp_copy
}

t_update_without_cmp_refused() {
    update_setup "$current"
    local before
    before=$(update_snapshot)
    rm -f "$cm_dir/sys/cmp" "$cm_dir/bin/cmp"
    cm_run update
    expect_update_untouched "$before" "cmp is needed"
    [[ "$cm_err" == "codeo: cmp is needed to compare the downloads with the installed files; nothing changed" ]] || fail "stderr: $cm_err"
}

t_update_quiet() {
    local a
    for a in -q --quiet; do
        update_setup "$current-$a"
        printf '#!/bin/bash\n' >"$cm_dir/body_codeo.1"
        cm_run update "$a"
        [[ "$cm_status" -eq 0 ]] || fail "$a: exit $cm_status: $cm_err"
        [[ -z "$cm_out" && -z "$cm_err" ]] || fail "$a: output: $cm_out / $cm_err"
        grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "$a: codeo not replaced"
        update_setup "$current-nosums-$a"
        echo 404 >"$cm_dir/status_SHA256SUMS"
        cm_run update --version v1.0.9 "$a"
        [[ "$cm_status" -eq 0 && -z "$cm_out" && -z "$cm_err" ]] || fail "$a no sums: $cm_status $cm_out / $cm_err"
    done
    update_setup "$current-bad"
    printf '%s  .devcontainer/codeo\n' 0000000000000000000000000000000000000000000000000000000000000000 >"$cm_dir/body_SHA256SUMS"
    cm_run update -q
    [[ "$cm_status" -eq 1 && -z "$cm_out" ]] || fail "checksum under -q: $cm_status $cm_out"
    [[ "$cm_err" == codeo:* ]] || fail "no codeo: line on stderr: $cm_err"
}

t_update_colour() {
    local g=$'\033[32mGet:' h=$'\033[34mHit:' b=$'\033[1mcodeo v'
    update_same_everything
    printf '#!/bin/bash\n# changed\n' >"$cm_dir/body_codeo-container.sh"
    cm_run update
    ! grep -q $'\033' "$cm_dir/out" || fail "escape bytes in piped output"
    update_same_everything
    printf '#!/bin/bash\n# changed\n' >"$cm_dir/body_codeo-container.sh"
    cm_run update --color=always
    grep -qF "$g" "$cm_dir/out" || fail "no green Get: $(cat -v "$cm_dir/out")"
    grep -qF "$h" "$cm_dir/out" || fail "no blue Hit: $(cat -v "$cm_dir/out")"
    grep -qF "$b" "$cm_dir/out" || fail "no bold summary: $(cat -v "$cm_dir/out")"
    grep -qF $'\033[0m' "$cm_dir/out" || fail "no reset"
    update_same_everything
    printf '#!/bin/bash\n# changed\n' >"$cm_dir/body_codeo-container.sh"
    NO_COLOR=1 cm_nocolor_run update --color=always
    grep -qF "$g" "$cm_dir/out" || fail "NO_COLOR beat --color=always"
    update_same_everything
    printf '#!/bin/bash\n# changed\n' >"$cm_dir/body_codeo-container.sh"
    cm_run update --color=never
    ! grep -q $'\033' "$cm_dir/out" || fail "escape bytes with --color=never"
    # A pseudo-terminal: --color=auto colours, unless NO_COLOR is set.
    if ! command -v script >/dev/null 2>&1; then
        echo "skip $current: tty sub-case (no script(1) on this host)"
        return 0
    fi
    update_same_everything
    printf '#!/bin/bash\n# changed\n' >"$cm_dir/body_codeo-container.sh"
    cm_tty update --color=auto
    grep -qF "$g" "$cm_dir/tty" || fail "no colour on a tty: $(cat -v "$cm_dir/tty")"
    update_same_everything
    printf '#!/bin/bash\n# changed\n' >"$cm_dir/body_codeo-container.sh"
    NO_COLOR=1 cm_tty update --color=auto
    grep -q 'Get:1' "$cm_dir/tty" || fail "tty run printed no Get line: $(cat -v "$cm_dir/tty")"
    ! grep -q $'\033' "$cm_dir/tty" || fail "NO_COLOR ignored on a tty: $(cat -v "$cm_dir/tty")"
}

# cm_nocolor_run <args...>: cm_run with NO_COLOR=1 in codeo's environment.
cm_nocolor_run() {
    local s=${cm_script:-$script}
    printf '#!/bin/bash\nexport NO_COLOR=1\nexec "%s" "%s" "$@"\n' "$bash_abs" "$s" >"$cm_dir/nocolor"
    chmod +x "$cm_dir/nocolor"
    cm_script="$cm_dir/nocolor" cm_run "$@"
}

# cm_tty <args...>: codeo run under script(1), so stdout is a terminal; the transcript is $cm_dir/tty.
cm_tty() {
    local s=${cm_script:-$script} nc=""
    [[ -z "${NO_COLOR:-}" ]] || nc="NO_COLOR=${NO_COLOR}"
    printf '#!/bin/bash\n%s\nexec "%s" "%s" "$@"\n' "${nc:+export $nc}" "$bash_abs" "$s" >"$cm_dir/ttyrun"
    chmod +x "$cm_dir/ttyrun"
    make_pty_run "$cm_dir/pty_run" "$bash_abs"
    (cd "${cm_cwd:-.}" && env -i HOME="$cm_dir/h" CODEO_HOME="$cm_home" PATH="$cm_dir/bin:$cm_dir/sys:$mirror" \
        CODEO_REPO_URL="$cm_repo" "$cm_dir/pty_run" "$cm_dir/tty" "$cm_dir/ttyrun $*" </dev/null >/dev/null 2>&1) || true
}

t_update_skew_line() {
    local new=9.9.9 want
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    want="codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md"
    [[ "$(tail -n 1 <<<"$cm_out")" == "$want" ]] || fail "stdout: $cm_out"
    # Only one source: only its clause.
    rm "$cm_dir/proj/.codeo/config.json"
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    rm "$cm_dir/proj/.codeo/config.json"
    cm_run update
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new and the installed plugin is v1.0.13; see docs/updating.md" ]] || fail "one source: $cm_out"
    # Everything equal to the new version: no line.
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project "$new" "v$new"
    cm_run update
    ! grep -q '^codeo: ' <<<"$cm_out" || fail "line though equal: $cm_out"
    # No project: no line.
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    cm_run update
    ! grep -q '^codeo: ' <<<"$cm_out" || fail "line without a project: $cm_out"
    # jq hidden: no line, no error.
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    rm -f "$cm_dir/sys/jq" "$cm_dir/bin/jq"
    cm_run update
    [[ "$cm_status" -eq 0 && -z "$cm_err" ]] || fail "jq hidden: $cm_status $cm_err"
    ! grep -q '^codeo: ' <<<"$cm_out" || fail "line without jq: $cm_out"
    # -q silences it.
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    cm_run update -q
    [[ -z "$cm_out" && -z "$cm_err" ]] || fail "-q: $cm_out / $cm_err"
}

t_update_size_format() {
    # shellcheck disable=SC1090
    eval "$(sed -n '/^upd_size() {/,/^}/p' "$script")"
    [[ "$(upd_size 0)" == "0 B" && "$(upd_size 999)" == "999 B" ]] || fail "bytes: $(upd_size 999)"
    [[ "$(upd_size 1000)" == "1.0 kB" && "$(upd_size 1234)" == "1.2 kB" && "$(upd_size 999949)" == "999.9 kB" ]] || fail "kB: $(upd_size 1234)"
    [[ "$(upd_size 2500000)" == "2.5 MB" && "$(upd_size 1000000)" == "1.0 MB" ]] || fail "MB: $(upd_size 2500000)"
}

t_update_old_download_says_unknown() {
    update_setup "$current"
    local old
    old=$(update_old_version)
    update_codeo_body >"$cm_dir/body_codeo"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qxF "codeo v$old → vunknown" <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q "^Fetched 9 files" <<<"$cm_out" || fail "stdout: $cm_out"
}

t_update_failed_download_changes_nothing() {
    update_setup "$current"
    echo codeo-sandbox.sh >"$cm_dir/fail"
    local before
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" codeo-sandbox.sh
    ! grep -q '^mv ' "$cm_dir/calls" || fail "mv ran: $(grep '^mv ' "$cm_dir/calls")"
    ! grep -q '^installed ' "$cm_dir/out" || fail "stdout has an installed line: $cm_out"
}

t_update_empty_file_refused() {
    update_setup "$current"
    : >"$cm_dir/body_codeo-sandbox.sh"
    local before
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" codeo-sandbox.sh
    ! grep -q '^installed ' "$cm_dir/out" || fail "stdout has an installed line: $cm_out"
}

t_update_not_a_script_refused() {
    update_setup "$current"
    printf '<html><body>404: Not Found</body></html>\n' >"$cm_dir/body_codeo"
    local before
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" codeo
    ! grep -q '^installed ' "$cm_dir/out" || fail "stdout has an installed line: $cm_out"
}

t_update_without_scripts() {
    update_setup "$current"
    rm -rf "$cm_home"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -s "$cm_home/codeo-container.sh" && -s "$cm_home/codeo-sandbox.sh" ]] || fail "scripts not installed"
}

# expect_man_note <what>: update went on without the man page, with one note line and no codeo.1 line.
expect_man_note() {
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" == "codeo: note: $1; the man page was not updated" ]] || fail "stderr: $cm_err"
    [[ "$(grep -v " completion\$" <<<"$cm_out" | tail -n 1)" == "codeo v"* ]] || fail "stdout: $cm_out"
    ! grep -q 'codeo\.1' <<<"$cm_out" || fail "stdout names codeo.1: $cm_out"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    [[ ! -e "$(update_man)" ]] || fail "a man page was installed"
    [[ -z "$(find "$cm_home" -name '.update.*')" ]] || fail "temp directory left"
}

t_update_completion_run_is_told_not_to_write_the_man_page() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(cat "$cm_dir/h/nomanenv")" == $'1\n1' ]] || fail "env seen by the completion runs: $(cat "$cm_dir/h/nomanenv" 2>&1)"
}

t_update_installs_the_man_page() {
    update_setup "$current"
    printf '.TH CODEO 1\n.SH NAME\ncodeo\n' >"$cm_dir/body_codeo.1"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    cmp -s "$cm_dir/body_codeo.1" "$(update_man)" || fail "page missing or different"
    [[ "$(mode_of "$(update_man)")" == 644 ]] || fail "mode is not 644"
    [[ "$(grep '^mv ' "$cm_dir/calls" | grep -v completion | tail -n 1)" == "mv "*" $cm_dir/inst/codeo" ]] || fail "last mv is not onto codeo"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
}

t_update_man_page_download_failure_is_a_note() {
    update_setup "$current"
    echo codeo.1 >"$cm_dir/fail"
    cm_run update
    expect_man_note "could not download https://raw.githubusercontent.com/kbajpai/codeo/v1.0.14/.devcontainer/codeo.1"
    ! grep -q 'codeo\.1' <<<"$cm_out" || fail "stdout names codeo.1: $cm_out"
}

t_update_man_page_not_roff_is_a_note() {
    update_setup "$current"
    printf '#!/bin/bash\n' >"$cm_dir/body_codeo.1"
    cm_run update
    expect_man_note "https://raw.githubusercontent.com/kbajpai/codeo/v1.0.14/.devcontainer/codeo.1 is not a man page"
    ! grep -q 'codeo\.1' <<<"$cm_out" || fail "stdout names codeo.1: $cm_out"
    update_setup "$current-2"
    : >"$cm_dir/body_codeo.1"
    cm_run update
    expect_man_note "https://raw.githubusercontent.com/kbajpai/codeo/v1.0.14/.devcontainer/codeo.1 is not a man page"
}

t_update_man_dir_unwritable_is_a_note() {
    update_setup "$current"
    mkdir -p "$cm_dir/h/.local/share/man"
    : >"$cm_dir/h/.local/share/man/man1"
    cm_run update
    expect_man_note "could not install the man page into $cm_dir/h/.local/share/man/man1"
    ! grep -q 'codeo\.1' <<<"$cm_out" || fail "stdout names codeo.1 though it was not installed: $cm_out"
}

t_update_man_page_mv_failure_is_a_note() {
    update_setup "$current"
    echo 8 >"$cm_dir/mv_fail_at"
    cm_run update
    expect_man_note "could not install the man page into $cm_dir/h/.local/share/man/man1"
}

# expect_update_without_man_note: update went on to the end with the scripts and codeo installed.
expect_update_without_man_note() {
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(grep -v " completion\$" <<<"$cm_out" | tail -n 1)" == "codeo v"* ]] || fail "stdout: $cm_out"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
}

t_update_man_note_with_stderr_closed() {
    update_setup "$current"
    echo codeo.1 >"$cm_dir/fail"
    printf '#!/bin/bash\nexec "%s" "%s/inst/codeo" "$@" 2>&-\n' "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    cm_run update
    expect_update_without_man_note
}

t_update_man_page_without_home_is_a_note() {
    local mode
    for mode in unset empty; do
        update_setup "$current-$mode"
        if [[ "$mode" == unset ]]; then
            printf '#!/bin/bash\nunset HOME\nexec "%s" "%s/inst/codeo" "$@"\n' "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
        else
            printf '#!/bin/bash\nHOME=\nexport HOME\nexec "%s" "%s/inst/codeo" "$@"\n' "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
        fi
        chmod +x "$cm_dir/wrap"
        cm_script="$cm_dir/wrap"
        cm_run update
        [[ "$cm_err" == "codeo: note: HOME is not set; the man page was not updated"$'\n'"codeo: note: HOME is not set; the bash and zsh completions were not updated" ]] || fail "$mode: stderr: $cm_err"
        expect_update_without_man_note
    done
}

t_update_script_failure_leaves_the_man_page() {
    update_setup "$current"
    echo codeo-track.sh >"$cm_dir/fail"
    local before
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" codeo-track.sh
    [[ ! -e "$(update_man)" ]] || fail "a man page was installed"
}

t_update_installs_codeo_host() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q "^Get:3 codeo-host.sh" <<<"$cm_out" || fail "no Get line for codeo-host.sh: $cm_out"
    grep -q 'new codeo-host.sh' "$cm_home/codeo-host.sh" || fail "codeo-host.sh not replaced"
    [[ -x "$cm_home/codeo-host.sh" ]] || fail "codeo-host.sh not executable"
}

# update_serve_codeo <body>: serve a codeo whose body is the given shell text.
update_serve_codeo() {
    printf '#!/bin/bash\n# new codeo\n%s\n' "$1" >"$cm_dir/body_codeo"
}

# expect_update_whole: the scripts and codeo are installed, the update ended on the full success line.
expect_update_whole() {
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q "^codeo v" <<<"$cm_out" || fail "stdout lacks the version line: $cm_out"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    [[ -z "$(find "$cm_home" -name '.update.*')" ]] || fail "temp directory left"
}

t_update_installs_completions() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(cat "$(update_comp_bash)")" == "# bash completion stub" ]] || fail "bash file: $(cat "$(update_comp_bash)" 2>&1)"
    [[ "$(cat "$(update_comp_zsh)")" == "#compdef codeo" ]] || fail "zsh file: $(cat "$(update_comp_zsh)" 2>&1)"
    [[ "$(modes_of "$(update_comp_bash)" "$(update_comp_zsh)")" == 644 ]] || fail "modes are not 644"
    [[ "$(grep -A4 "^codeo v" <<<"$cm_out" | tail -n +2)" == $'installing bash completion\ninstalled bash completion\ninstalling zsh completion\ninstalled zsh completion' ]] ||
        fail "stdout: $cm_out"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
}

t_update_check_writes_no_completion() {
    local a
    for a in --check --dry-run; do
        update_setup "$current-$a"
        cm_run update "$a"
        [[ "$cm_status" -eq 100 ]] || fail "$a: exit $cm_status: $cm_err"
        [[ ! -e "$(update_comp_bash)" && ! -e "$(update_comp_zsh)" ]] || fail "$a: a completion was written"
        ! grep -q completion <<<"$cm_out" || fail "$a: stdout names a completion: $cm_out"
        ! grep -q completion "$cm_dir/calls" || fail "$a: completion call: $(cat "$cm_dir/calls")"
    done
}

t_update_quiet_silences_completion_lines() {
    update_setup "$current"
    cm_run update -q
    [[ "$cm_status" -eq 0 && -z "$cm_out" && -z "$cm_err" ]] || fail "-q: $cm_status $cm_out / $cm_err"
    [[ -s "$(update_comp_bash)" && -s "$(update_comp_zsh)" ]] || fail "-q: completions not written"
}

t_update_completion_failure_keeps_the_update_successful() {
    update_setup "$current"
    update_serve_codeo 'case "$1" in completion) exit 1 ;; esac'
    mkdir -p "$(dirname "$(update_comp_bash)")" "$(dirname "$(update_comp_zsh)")"
    printf '# old bash\n' >"$(update_comp_bash)"
    printf '#compdef old\n' >"$(update_comp_zsh)"
    cm_run update
    expect_update_whole
    [[ "$(grep -c '^codeo: note: ' "$cm_dir/err")" -eq 2 && "$(wc -l <"$cm_dir/err")" -eq 2 ]] || fail "stderr: $cm_err"
    grep -qx 'codeo: note: .*; the bash completion was not updated' "$cm_dir/err" || fail "no bash note: $cm_err"
    grep -qx 'codeo: note: .*; the zsh completion was not updated' "$cm_dir/err" || fail "no zsh note: $cm_err"
    [[ "$(cat "$(update_comp_bash)")" == "# old bash" ]] || fail "bash file changed"
    [[ "$(cat "$(update_comp_zsh)")" == "#compdef old" ]] || fail "zsh file changed"
}

t_update_completion_empty_output_is_refused() {
    update_setup "$current"
    update_serve_codeo 'case "$*" in "completion bash") echo "# bash completion stub" ;; esac'
    cm_run update
    expect_update_whole
    [[ "$(cat "$(update_comp_bash)")" == "# bash completion stub" ]] || fail "bash file missing"
    [[ ! -e "$(update_comp_zsh)" ]] || fail "zsh file written"
    [[ "$cm_err" == "codeo: note: "*"; the zsh completion was not updated" && "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "stderr: $cm_err"
}

t_update_completion_not_a_comment_is_refused() {
    update_setup "$current"
    update_serve_codeo 'case "$1" in completion) echo "oops" ;; esac'
    cm_run update
    expect_update_whole
    [[ ! -e "$(update_comp_bash)" && ! -e "$(update_comp_zsh)" ]] || fail "a completion was written"
    [[ "$(grep -c '^codeo: note: ' "$cm_dir/err")" -eq 2 ]] || fail "stderr: $cm_err"
}

t_update_completion_unwritable_directory() {
    update_setup "$current"
    mkdir -p "$cm_dir/h/.local/share"
    : >"$cm_dir/h/.local/share/bash-completion"
    cm_run update
    expect_update_whole
    [[ "$(cat "$(update_comp_zsh)")" == "#compdef codeo" ]] || fail "zsh file missing"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == "codeo: note: "*"$cm_dir/h/.local/share/bash-completion/completions"*"; the bash completion was not updated" ]] ||
        fail "stderr: $cm_err"
}

t_update_completion_home_unset() {
    update_setup "$current"
    printf '#!/bin/bash\nunset HOME\nexec "%s" "%s/inst/codeo" "$@"\n' "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(grep -c "the bash and zsh completions were not updated" "$cm_dir/err")" -eq 1 && "$(grep -c "^codeo: note: " "$cm_dir/err")" -eq 2 ]] || fail "stderr: $cm_err"
    grep -q "^codeo: note: HOME is not set; the man page was not updated\$" "$cm_dir/err" || fail "no man note: $cm_err"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
}

t_update_quiet_silences_completion_notes() {
    update_setup "$current"
    update_serve_codeo 'case "$1" in completion) exit 1 ;; esac'
    cm_run update -q
    [[ "$cm_status" -eq 0 && -z "$cm_out" && -z "$cm_err" ]] || fail "-q, completion fails: $cm_status $cm_out / $cm_err"
    update_setup "$current-nohome"
    printf '#!/bin/bash\nunset HOME\nexec "%s" "%s/inst/codeo" "$@"\n' "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    cm_run update -q
    [[ "$cm_status" -eq 0 && -z "$cm_out" && -z "$cm_err" ]] || fail "-q, HOME unset: $cm_status $cm_out / $cm_err"
}

t_update_non_executable_identical_script_is_installed() {
    check_setup
    chmod 644 "$cm_home/codeo-host.sh"
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "--check: exit $cm_status: $cm_err"
    grep -q '^Would get:3 codeo-host.sh ' <<<"$cm_out" || fail "--check: stdout: $cm_out"
    grep -q '^Hit:5 codeo-serve.sh$' <<<"$cm_out" || fail "--check: serve not a hit: $cm_out"
    grep -q '^Hit:9 codeo.1$' <<<"$cm_out" || fail "--check: man page not a hit: $cm_out"
    [[ ! -x "$cm_home/codeo-host.sh" ]] || fail "--check changed the mode"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q '^Get:3 codeo-host.sh ' <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q '^Hit:9 codeo.1$' <<<"$cm_out" || fail "man page not a hit: $cm_out"
    [[ -x "$cm_home/codeo-host.sh" ]] || fail "codeo-host.sh not executable after update"
    [[ "$(mode_of "$cm_home/codeo-host.sh")" == 755 ]] || fail "mode is not 755"
}

t_update_usage_extra_args() { expect_usage update now; }

t_update_hung_fetch_ends_within_the_timeout() {
    update_setup "$current"
    local before
    sed -e 's/^fetch_connect_timeout=.*/fetch_connect_timeout=1/' -e 's/^fetch_max_time=.*/fetch_max_time=2/' "$cm_dir/inst/codeo" >"$cm_dir/inst/codeo.short"
    mv "$cm_dir/inst/codeo.short" "$cm_dir/inst/codeo"
    local guard
    if ! guard=$(command -v timeout || command -v gtimeout); then
        guard="$cm_dir/guard"
        printf '#!/bin/sh\nexec perl -e "alarm shift; exec @ARGV" "$@"\n' >"$guard"
        chmod +x "$guard"
        # cm_run's PATH holds only the harness tools, so the guard's perl is linked in.
        ln -sf "$(command -v perl)" "$cm_dir/bin/perl"
    fi
    printf '#!/bin/bash\nexec "%s" 30 "%s" "%s/inst/codeo" "$@"\n' "$guard" "$bash_abs" "$cm_dir" >"$cm_dir/wrap"
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    touch "$cm_dir/hang_codeo-pool.sh"
    before=$(update_snapshot)
    SECONDS=0
    cm_run update
    [[ "$SECONDS" -lt 15 ]] || fail "took $SECONDS seconds"
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1; err: $cm_err"
    [[ "$cm_err" == "codeo: could not download "*"codeo-pool.sh; nothing changed" ]] || fail "stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "installed files changed"
}

t_update_help_scopes_releases_to_codeos_own_repository() {
    cm_setup "$current"
    cm_run update --help
    [[ "$cm_status" -eq 0 ]] || fail "update --help: exit $cm_status; err: $cm_err"
    local desc=${cm_out#*DESCRIPTION} before
    before=${desc%%--version*}
    [[ "$before" == *"in codeo's own repository"* ]] || fail "no 'in codeo's own repository' before --version"
    [[ "$cm_out" == *CODEO_RAW_URL* ]] || fail "no CODEO_RAW_URL"
    [[ "$cm_out" == *"SHA256SUMS is not checked"* ]] || fail "no 'SHA256SUMS is not checked'"
    [[ "$cm_out" == *"missing or differing completion"* || "$cm_out" == *"Would install"* ]] || fail "no missing-or-differing completion in the help"
}

t_public_downloads_unchanged() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    local n
    n=$(grep -c "^curl --connect-timeout 10 --max-time 60 -sSL -o .*SHA256SUMS -w %{http_code} https://raw.githubusercontent.com/kbajpai/codeo/v1.0.14/SHA256SUMS\$" "$cm_dir/calls" || true)
    [[ "$n" -eq 1 ]] || fail "the SHA256SUMS call changed: $(cat "$cm_dir/calls")"
    n=$(grep -c "^curl --connect-timeout 10 --max-time 60 -fsSL -o .* https://raw.githubusercontent.com/kbajpai/codeo/v1.0.14/" "$cm_dir/calls" || true)
    [[ "$n" -eq 9 ]] || fail "want nine public file calls, got $n: $(cat "$cm_dir/calls")"
    ! grep -q ' -K \|api.github.com' "$cm_dir/calls" || fail "an authenticated call without a token"
    [[ ! -e "$cm_dir/curl-stdin" ]] || fail "curl was given a config without a token"
}

t_update_private_fetches_through_the_api() {
    update_setup "$current"
    GH_TOKEN=tok_secret123 cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    local f
    for f in SHA256SUMS .devcontainer/codeo-container.sh .sbx/codeo-sandbox.sh .devcontainer/codeo-host.sh .devcontainer/codeo-track.sh .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo-worktree.sh .devcontainer/codeo .devcontainer/codeo.1; do
        grep -q " -K - .* https://api.github.com/repos/kbajpai/codeo/contents/$f?ref=v1.0.14\$" "$cm_dir/calls" || fail "no API fetch of $f: $(cat "$cm_dir/calls")"
    done
    ! grep -q 'raw.githubusercontent.com' "$cm_dir/calls" || fail "a raw URL was used with a token"
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked into calls, stdout or stderr"
    grep -q 'Authorization: Bearer tok_secret123' "$cm_dir/curl-stdin" || fail "the config did not reach curl on stdin"
    grep -q 'new codeo-container.sh' "$cm_home/codeo-container.sh" || fail "container script not replaced"
}

t_update_private_sums_404_refuses() {
    update_setup "$current"
    echo 404 >"$cm_dir/status_SHA256SUMS"
    local before
    before=$(update_snapshot)
    GH_TOKEN=tok_secret123 cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"SHA256SUMS"*"404"*"nothing changed"* ]] || fail "stderr: $cm_err"
    [[ "$cm_err" == *"set CODEO_NO_GH_AUTH=1 to use the public URL"* ]] || fail "the refusal does not name the opt-out: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "something changed"
    [[ "$(grep -c '^curl ' "$cm_dir/calls")" -eq 1 ]] || fail "files were fetched after the refusal: $(cat "$cm_dir/calls")"
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked"
}

t_update_no_gh_auth_goes_on_without_sums() {
    # Pre-v1.0.12 release without SHA256SUMS goes on unverified under CODEO_NO_GH_AUTH=1 without sending any token.
    update_setup "$current"
    echo 404 >"$cm_dir/status_SHA256SUMS"
    GH_TOKEN=tok_secret123 GITHUB_TOKEN=tok_other456 STUB_GH_TOKEN=tok_gh789 CODEO_NO_GH_AUTH=1 cm_run update --version v1.0.9
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" == *"this release publishes no SHA256SUMS; the downloads were not verified"* ]] || fail "stderr: $cm_err"
    ! grep -q ' -K \|api.github.com' "$cm_dir/calls" || fail "an authenticated call: $(cat "$cm_dir/calls")"
    [[ ! -e "$cm_dir/curl-stdin" ]] || fail "curl was given a config"
    [[ ! -e "$cm_dir/gh_calls" ]] || ! grep -q 'auth token' "$cm_dir/gh_calls" || fail "gh auth token was called"
    grep -q 'new codeo-container.sh' "$cm_home/codeo-container.sh" || fail "container script not replaced"
}

# update_files: the file names update downloads, as the curl stub sees them (the last URL segment).
update_files="SHA256SUMS codeo-container.sh codeo-sandbox.sh codeo-host.sh codeo-track.sh codeo-serve.sh codeo-pool.sh codeo-worktree.sh codeo codeo.1"

t_update_private_rejected_token_retries_public() {
    local f code
    for code in 401 403; do
        update_setup "$current"
        for f in $update_files; do echo "$code" >"$cm_dir/api_status_$f"; done
        GH_TOKEN=tok_secret123 cm_run update
        [[ "$cm_status" -eq 0 ]] || { fail "$code: exit $cm_status: $cm_err"; continue; }
        [[ "$(grep -c 'api.github.com' "$cm_dir/calls")" -eq 10 ]] || fail "$code: want ten API attempts: $(cat "$cm_dir/calls")"
        [[ "$(grep -c "^curl .* https://raw.githubusercontent.com/kbajpai/codeo/v1.0.14/" "$cm_dir/calls")" -eq 10 ]] || fail "$code: want ten public retries: $(cat "$cm_dir/calls")"
        [[ "$(grep 'raw.githubusercontent.com' "$cm_dir/calls" || true)" != *' -K '* ]] || fail "$code: a public retry carried the config"
        ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "$code: the token leaked"
        grep -q 'new codeo-container.sh' "$cm_home/codeo-container.sh" || fail "$code: container script not replaced"
        [[ "$cm_err" != *"not verified"* ]] || fail "$code: the downloads were called unverified: $cm_err"
    done
}

t_update_private_rejected_file_then_raw_404_fails() {
    update_setup "$current"
    echo 403 >"$cm_dir/api_status_codeo-pool.sh"
    echo 404 >"$cm_dir/raw_status_codeo-pool.sh"
    local before
    before=$(update_snapshot)
    GH_TOKEN=tok_secret123 cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == "codeo: could not download https://api.github.com/repos/kbajpai/codeo/contents/.devcontainer/codeo-pool.sh?ref=v1.0.14: HTTP 403 (check GH_TOKEN, GITHUB_TOKEN or gh auth login); nothing changed" ]] || fail "stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "something changed"
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked"
}

t_update_private_sums_rejected_then_raw_404_fails() {
    update_setup "$current"
    echo 401 >"$cm_dir/api_status_SHA256SUMS"
    echo 404 >"$cm_dir/raw_status_SHA256SUMS"
    local before
    before=$(update_snapshot)
    GH_TOKEN=tok_secret123 cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"could not fetch SHA256SUMS: HTTP 401 (check GH_TOKEN, GITHUB_TOKEN or gh auth login); nothing changed"* ]] || fail "stderr: $cm_err"
    [[ "$cm_err" != *"not verified"* ]] || fail "read as unverified: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "something changed"
    [[ "$(grep -c '^curl ' "$cm_dir/calls")" -eq 2 ]] || fail "want the API attempt and one retry only: $(cat "$cm_dir/calls")"
}

t_update_private_sums_rejected_then_raw_200_verifies() {
    update_setup "$current"
    echo 401 >"$cm_dir/api_status_SHA256SUMS"
    GH_TOKEN=tok_secret123 cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" != *"not verified"* ]] || fail "the downloads were called unverified: $cm_err"
    grep -q "^curl .* https://raw.githubusercontent.com/kbajpai/codeo/v1.0.14/SHA256SUMS\$" "$cm_dir/calls" || fail "no public sums retry: $(cat "$cm_dir/calls")"
    [[ "$(grep 'raw.githubusercontent.com' "$cm_dir/calls" || true)" != *' -K '* ]] || fail "a public retry carried the config"
}

t_update_raw_url_never_gets_the_token() {
    update_setup "$current"
    GH_TOKEN=tok_secret123 CODEO_RAW_URL=https://example.test/x/ cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    ! grep -q ' -K \|api.github.com' "$cm_dir/calls" || fail "an authenticated call under CODEO_RAW_URL: $(cat "$cm_dir/calls")"
    [[ ! -e "$cm_dir/curl-stdin" ]] || fail "curl was given the config under CODEO_RAW_URL"
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked"
    [[ "$cm_err" == *"downloads were not verified"* ]] || fail "no unverified note: $cm_err"
}

t_update_ls_remote_uses_scoped_helper() {
    update_setup "$current"
    GH_TOKEN=tok_secret123 cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    local line
    line=$(grep '^ls-remote ' "$cm_dir/git-env" | head -1) || true
    [[ -n "$line" ]] || fail "no ls-remote recorded: $(cat "$cm_dir/git-env")"
    [[ "$line" == *'GH_TOKEN=tok_secret123'* ]] || fail "the token did not reach git: $line"
    [[ "$line" == *'GIT_CONFIG_COUNT=2'* && "$line" == *'GIT_CONFIG_KEY_0=credential.https://github.com.helper'* && "$line" == *'GIT_CONFIG_VALUE_0= '* ]] || fail "no scoped helper reset: $line"
    [[ "$line" == *'GIT_CONFIG_VALUE_1=!gh auth git-credential'* ]] || fail "no gh helper: $line"
    grep -q '^timeout 20 git ls-remote \|^git ls-remote ' "$cm_dir/calls" || fail "ls-remote argv changed: $(cat "$cm_dir/calls")"
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked into calls, stdout or stderr"
}

t_git_paths_unchanged_without_a_token() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q '^ls-remote ' "$cm_dir/git-env" || fail "no ls-remote recorded"
    [[ -z "$(grep -v 'GH_TOKEN=unset |$' "$cm_dir/git-env" || true)" ]] || fail "a git call had a token or GIT_CONFIG_*: $(cat "$cm_dir/git-env")"
}

cases=(
    t_update_ls_remote_uses_scoped_helper
    t_git_paths_unchanged_without_a_token
    t_update_help_scopes_releases_to_codeos_own_repository
    t_update_hung_fetch_ends_within_the_timeout
    t_update_replaces_three
    t_update_prints_get_and_hit_lines
    t_update_already_newest
    t_update_same_version_files_differ
    t_update_without_cmp_refused
    t_update_quiet
    t_update_colour
    t_update_skew_line
    t_update_size_format
    t_update_old_download_says_unknown
    t_update_failed_download_changes_nothing
    t_update_empty_file_refused
    t_update_not_a_script_refused
    t_update_without_scripts
    t_update_usage_extra_args
    t_update_installs_codeo_host
    t_update_installs_completions
    t_update_check_writes_no_completion
    t_update_quiet_silences_completion_lines
    t_update_completion_failure_keeps_the_update_successful
    t_update_completion_empty_output_is_refused
    t_update_completion_not_a_comment_is_refused
    t_update_completion_unwritable_directory
    t_update_completion_home_unset
    t_update_quiet_silences_completion_notes
    t_update_non_executable_identical_script_is_installed
    t_update_installs_the_man_page
    t_update_completion_run_is_told_not_to_write_the_man_page
    t_update_man_page_download_failure_is_a_note
    t_update_man_page_not_roff_is_a_note
    t_update_man_dir_unwritable_is_a_note
    t_update_man_page_mv_failure_is_a_note
    t_update_script_failure_leaves_the_man_page
    t_update_man_note_with_stderr_closed
    t_update_man_page_without_home_is_a_note
    t_public_downloads_unchanged
    t_update_private_fetches_through_the_api
    t_update_private_sums_404_refuses
    t_update_no_gh_auth_goes_on_without_sums
    t_update_private_rejected_token_retries_public
    t_update_private_rejected_file_then_raw_404_fails
    t_update_private_sums_rejected_then_raw_404_fails
    t_update_private_sums_rejected_then_raw_200_verifies
    t_update_raw_url_never_gets_the_token
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
