#!/usr/bin/env bash
# Guards .devcontainer/codeo, the host command, for codeo update, second half of its cases (the first half is in tests/codeo-command-update.test.sh).
# Split out of tests/codeo-command.test.sh (issue #409); the stubbed host, the helpers and the tool mirror live in
# tests/fixtures/codeo-command-lib.sh. Each case is a function named in the final cases=( ... ) array.
#
#   bash tests/codeo-command-update-2.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

# shellcheck source=fixtures/codeo-command-lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/fixtures/codeo-command-lib.sh"

t_update_never_runs_the_projects_root_script() {
    local new=9.9.9
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "update: exit $cm_status: $cm_err"
    [[ ! -e "$cm_dir/ran" ]] || fail "update ran the project's codeo-root.sh (CODEO_ROOT)"
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md" ]] || fail "update skew line: $cm_out"
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    cm_run update --check
    [[ ! -e "$cm_dir/ran" ]] || fail "update --check ran the project's codeo-root.sh (CODEO_ROOT)"
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md" ]] || fail "check skew line: $cm_out"
    # The registry route: no CODEO_ROOT, the plugin found in $HOME/.claude.
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.13 v1.0.13
    unset CODEO_ROOT
    mkdir -p "$cm_dir/h/.claude/plugins"
    printf '{"plugins":{"codeo@codeo":[{"installPath":"%s"}]}}\n' "$cm_dir/plug" >"$cm_dir/h/.claude/plugins/installed_plugins.json"
    cm_run update --check
    [[ ! -e "$cm_dir/ran" ]] || fail "update --check ran the project's codeo-root.sh (registry)"
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md" ]] || fail "registry check skew line: $cm_out"
    cm_run update
    [[ ! -e "$cm_dir/ran" ]] || fail "update ran the project's codeo-root.sh (registry)"
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md" ]] || fail "registry skew line: $cm_out"
}

# expect_curl_urls <fragment>: every curl call names a URL holding <fragment> and none names /main/.
expect_curl_urls() {
    local calls
    calls=$(grep '^curl ' "$cm_dir/calls" || true)
    [[ -n "$calls" ]] || fail "no curl call"
    [[ "$(grep -vc "$1" <<<"$calls")" -eq 0 ]] || fail "a curl URL lacks $1: $calls"
    ! grep -q '/main/' <<<"$calls" || fail "a curl URL names main: $calls"
}

t_update_downloads_the_highest_release_tag() {
    update_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    expect_curl_urls "/v1.0.14/"
}

t_update_version_flag_picks_a_release() {
    local v
    for v in v1.0.13 1.0.13; do
        update_setup "$current-$v"
        cm_run update --version "$v"
        [[ "$cm_status" -eq 0 ]] || fail "$v: exit $cm_status: $cm_err"
        expect_curl_urls "/v1.0.13/"
    done
}

# A stale token on a public repository: the API rejects it and the public URL has no such file, which is the
# no-token outcome (the release does not hold the script), not a failed download.
t_update_version_rejected_token_then_public_404_skips_the_optional_script() {
    update_setup "$current"
    printf '#!/bin/bash\n# old serve\n' >"$cm_home/codeo-serve.sh"
    echo 401 >"$cm_dir/api_status_codeo-serve.sh"
    echo 404 >"$cm_dir/raw_status_codeo-serve.sh"
    GH_TOKEN=tok_secret123 cm_run update --version v1.0.14
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" == *"codeo: codeo-serve.sh is not in v1.0.14; the installed one is kept"* ]] || fail "no serve note: $cm_err"
    grep -q 'old serve' "$cm_home/codeo-serve.sh" || fail "serve script replaced"
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked"
}

t_update_version_older_than_the_pool_keeps_the_installed_script() {
    update_setup "$current"
    printf '#!/bin/bash\n# old serve\n' >"$cm_home/codeo-serve.sh"
    printf '#!/bin/bash\n# old pool\n' >"$cm_home/codeo-pool.sh"
    echo 404 >"$cm_dir/status_codeo-serve.sh"
    echo 404 >"$cm_dir/status_codeo-pool.sh"
    cm_run update --version v1.0.14
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" == *"codeo: codeo-serve.sh is not in v1.0.14; the installed one is kept"* ]] || fail "no serve note: $cm_err"
    [[ "$cm_err" == *"codeo: codeo-pool.sh is not in v1.0.14; the installed one is kept"* ]] || fail "no pool note: $cm_err"
    grep -q 'old serve' "$cm_home/codeo-serve.sh" || fail "serve script replaced"
    grep -q 'old pool' "$cm_home/codeo-pool.sh" || fail "pool script replaced"
    grep -q 'new codeo-container.sh' "$cm_home/codeo-container.sh" || fail "container script not replaced"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    grep -q 'codeo v.* → v' <<<"$cm_out" || fail "no version line: $cm_out"
}

t_update_version_still_dies_for_another_missing_file() {
    update_setup "$current"
    echo 404 >"$cm_dir/status_codeo-track.sh"
    local before
    before=$(update_snapshot)
    cm_run update --version v1.0.14
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == *"nothing changed" ]] || fail "stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "installed files changed"
}

t_update_unknown_release_refused() {
    update_setup "$current"
    local before
    before=$(update_snapshot)
    cm_run update --version v9.9.9
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 && "$cm_err" == codeo:*v9.9.9* ]] || fail "stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "installed files changed"
    ! grep -q '^curl ' "$cm_dir/calls" || fail "something was fetched"
}

t_update_unreadable_releases_refused() {
    update_setup "$current"
    local before
    before=$(update_snapshot)
    CODEO_REPO_URL="$cm_dir/missing.git" cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == codeo:*"cannot read the releases"* ]] || fail "stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "installed files changed"
    update_setup "$current-nogit"
    rm -f "$cm_dir/bin/git"
    before=$(update_snapshot)
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "no git: exit $cm_status, want 1"
    [[ "$cm_err" == codeo:*git*needed* ]] || fail "no git: stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "no git: installed files changed"
}

t_update_raw_url_is_the_whole_base() {
    update_setup "$current"
    CODEO_RAW_URL=https://example.test/x/ cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q ' https://example.test/x/.devcontainer/codeo$' "$cm_dir/calls" || fail "calls: $(cat "$cm_dir/calls")"
    ! grep -q '^curl .*example.test/x//' "$cm_dir/calls" || fail "double slash in a URL"
    ! grep -q '^git ' "$cm_dir/calls" || fail "git was run"
    update_setup "$current-version"
    CODEO_RAW_URL=https://example.test/x/ cm_run update --version v1.0.13
    [[ "$cm_status" -eq 2 ]] || fail "--version with CODEO_RAW_URL: exit $cm_status, want 2"
    [[ ! -s "$cm_dir/calls" ]] || fail "calls: $(cat "$cm_dir/calls")"
}

# adopted_setup <name>: update_setup with an adopted command and a repository with no tag at all.
adopted_setup() {
    update_setup "$1"
    adopt_command
    git init -q --bare "$cm_dir/notags.git"
    cm_repo="$cm_dir/notags.git"
}

t_update_adopted_project_follows_its_base_branch() {
    adopted_setup "$current"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    expect_branch_urls
    grep -q '^Fetched 9 files' <<<"$cm_out" || fail "stdout: $cm_out"
    grep -q 'new codeo-container.sh' "$cm_home/codeo-container.sh" || fail "container script not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    [[ -e "$(update_man)" ]] || fail "man page not installed"
}

t_update_private_branch_mode_no_sums_is_silent() {
    adopted_setup "$current"
    echo 404 >"$cm_dir/status_SHA256SUMS"
    GH_TOKEN=tok_secret123 cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" != *"could not fetch SHA256SUMS"* ]] || fail "a refusal in branch mode: $cm_err"
    grep -q " -K - .* https://api.github.com/repos/acme/widgets/contents/.devcontainer/codeo-container.sh?ref=main\$" "$cm_dir/calls" || fail "no API fetch under the base branch: $(cat "$cm_dir/calls")"
    ! grep -q 'raw.githubusercontent.com' "$cm_dir/calls" || fail "a raw URL was used with a token"
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked"
}

# A dead token must not remove the public path of an adopted project: the API answers 401, the public retry 404
# (a base branch publishes no SHA256SUMS), and the update goes on silently and unverified.
t_update_private_branch_mode_rejected_token_no_sums_is_silent() {
    adopted_setup "$current"
    echo 401 >"$cm_dir/api_status_SHA256SUMS"
    echo 404 >"$cm_dir/raw_status_SHA256SUMS"
    GH_TOKEN=tok_secret123 cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_err" != *"could not fetch SHA256SUMS"* ]] || fail "a refusal in branch mode: $cm_err"
    [[ "$cm_err" != *"not verified"* ]] || fail "a note in branch mode: $cm_err"
    ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "the token leaked"
}

# A rejected token whose public retry fails any way but a 404 (a 5xx, a timeout, another curl error) cannot be told
# from a base branch that publishes no sums: the update is refused, never carried on unverified.
t_update_private_branch_mode_rejected_token_failed_retry_refuses() {
    local mode want before
    for mode in status500 exit28 exit6; do
        adopted_setup "$current-$mode"
        echo 401 >"$cm_dir/api_status_SHA256SUMS"
        case "$mode" in
            status500) echo 500 >"$cm_dir/raw_status_SHA256SUMS" ;;
            exit28) echo 28 >"$cm_dir/exit_SHA256SUMS" ;;
            exit6) echo 6 >"$cm_dir/exit_SHA256SUMS" ;;
        esac
        before=$(update_snapshot)
        GH_TOKEN=tok_secret123 cm_run update
        want="could not fetch SHA256SUMS: HTTP 401 (check GH_TOKEN, GITHUB_TOKEN or gh auth login); nothing changed"
        [[ "$cm_status" -eq 1 ]] || fail "$mode: exit $cm_status, want 1: $cm_err"
        [[ "$cm_err" == *"$want"* ]] || fail "$mode: stderr: $cm_err"
        [[ "$(update_snapshot)" == "$before" ]] || fail "$mode: installed files changed"
        ! grep -rq tok_secret123 "$cm_dir/calls" "$cm_dir/out" "$cm_dir/err" || fail "$mode: the token leaked"
    done
}

t_update_adopted_project_ignores_its_own_tags() {
    adopted_setup "$current"
    cm_repo="$cm_dir/tagged.git"
    git init -q "$cm_dir/tagged.work" && git init -q --bare "$cm_repo"
    git -C "$cm_dir/tagged.work" -c user.name=t -c user.email=t@example.test commit -q --allow-empty -m release
    git -C "$cm_dir/tagged.work" tag v3.2.0
    git -C "$cm_dir/tagged.work" tag v3.3.0
    git -C "$cm_dir/tagged.work" push -q "$cm_repo" --tags
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    expect_branch_urls
    ! grep -q '^curl .*/v3\.' "$cm_dir/calls" || fail "a curl URL names a tag: $(cat "$cm_dir/calls")"
}

t_update_adopted_project_version_flag_refused() {
    adopted_setup "$current"
    local before
    before=$(update_snapshot)
    cm_run update --version v1.0.13
    [[ "$cm_status" -eq 2 ]] || fail "exit $cm_status, want 2"
    grep -qx "codeo: this project does not publish codeo releases; --version is for codeo's own command" "$cm_dir/err" ||
        fail "stderr: $cm_err"
    [[ ! -s "$cm_dir/calls" ]] || fail "calls: $(cat "$cm_dir/calls")"
    [[ "$(update_snapshot)" == "$before" ]] || fail "installed files changed"
}

t_update_adopted_project_without_sums_is_silent() {
    local before
    adopted_setup "$current"
    echo 404 >"$cm_dir/status_SHA256SUMS"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    adopted_setup "$current-wrong"
    update_sums
    edit_in_place "/  .devcontainer\/codeo-track.sh\$/ s/^[0-9a-f]\{64\}/$(printf 'e%.0s' {1..64})/" "$cm_dir/body_SHA256SUMS"
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" .devcontainer/codeo-track.sh
    [[ "$cm_err" == *"does not match SHA256SUMS; nothing changed" ]] || fail "stderr: $cm_err"
}

t_update_current_host_installs_missing_completions() {
    local old
    update_same_everything
    old=$(update_old_version)
    rm -f "$(update_comp_bash)" "$(update_comp_zsh)"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_out" == "codeo is already the newest version (v$old)."$'\ninstalling bash completion\ninstalled bash completion\ninstalling zsh completion\ninstalled zsh completion' ]] ||
        fail "stdout: $cm_out"
    rm -f "$(update_comp_bash)"
    cm_run update
    [[ "$cm_out" == "codeo is already the newest version (v$old)."$'\ninstalling bash completion\ninstalled bash completion' ]] ||
        fail "bash missing: stdout: $cm_out"
    [[ -s "$(update_comp_bash)" ]] || fail "bash completion not restored"
    cm_run update
    [[ "$cm_out" == "codeo is already the newest version (v$old)." && -z "$cm_err" ]] || fail "identical: $cm_out / $cm_err"
    rm -f "$(update_comp_bash)"
    cm_run update --check
    [[ "$cm_status" -eq 100 && "$cm_out" == "Would install bash completion"* ]] || fail "--check: $cm_status $cm_out"
    [[ ! -e "$(update_comp_bash)" ]] || fail "--check wrote a completion"
}

t_update_rewrites_a_stale_completion() {
    local good
    update_same_everything
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "first update: exit $cm_status: $cm_err"
    good=$(cat "$(update_comp_bash)")
    printf '# stale bash completion\n' >"$(update_comp_bash)"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$cm_out" == *"codeo is already the newest version"*$'\ninstalling bash completion\ninstalled bash completion' ]] || fail "stdout: $cm_out"
    ! grep -q zsh <<<"$cm_out" || fail "an identical zsh completion was named: $cm_out"
    [[ "$(cat "$(update_comp_bash)")" == "$good" ]] || fail "bash completion not replaced"
}

t_update_usage_errors() {
    local a before
    for a in "now" "--color=pink" "--version" "--version vx" "--version 1.0" "-x"; do
        update_setup "$current"
        before=$(update_snapshot)
        # shellcheck disable=SC2086
        cm_run update $a
        [[ "$cm_status" -eq 2 ]] || fail "'$a': exit $cm_status, want 2"
        grep -q '^usage: codeo update ' "$cm_dir/err" || fail "'$a': no usage line: $cm_err"
        [[ ! -s "$cm_dir/calls" ]] || fail "'$a': made calls: $(cat "$cm_dir/calls")"
        [[ "$(update_snapshot)" == "$before" ]] || fail "'$a': installed files changed"
    done
    update_setup "$current-ok"
    cm_run update --dry-run --check -q --color=never
    [[ "$cm_status" -eq 100 ]] || fail "accepted options: exit $cm_status: $cm_err"
}

# update_keys: the nine repo paths codeo update fetches.
update_keys() {
    printf '%s\n' .devcontainer/codeo .devcontainer/codeo-container.sh .devcontainer/codeo-host.sh \
        .devcontainer/codeo-track.sh .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/codeo-worktree.sh .devcontainer/codeo.1 .sbx/codeo-sandbox.sh
}

# update_sums: serve a SHA256SUMS listing the right hash of each of the nine bodies (hashed on the host).
update_sums() {
    bash "$cm_dir/mksums.sh" >"$cm_dir/body_SHA256SUMS"
}

# expect_update_ok: update exited 0 with nothing on stderr.
expect_update_ok() {
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -z "$cm_err" ]] || fail "stderr: $cm_err"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
}

t_update_verifies_every_download() {
    update_setup "$current"
    update_sums
    cm_run update
    expect_update_ok
    [[ "$(grep -m1 '^curl ' "$cm_dir/calls")" == *"/v1.0.14/SHA256SUMS" ]] || fail "SHA256SUMS not fetched first: $(cat "$cm_dir/calls")"
    [[ "$(grep -c '^curl ' "$cm_dir/calls")" -eq 10 ]] || fail "want ten curl calls"
}

t_update_checksum_mismatch_changes_nothing() {
    local key before
    while IFS= read -r key; do
        update_setup "$current-${key//\//_}"
        update_sums
        edit_in_place "/  ${key//\//\\/}\$/ s/^[0-9a-f]\{64\}/$(printf 'e%.0s' {1..64})/" "$cm_dir/body_SHA256SUMS"
        before=$(update_snapshot)
        cm_run update
        expect_update_untouched "$before" "$key"
        [[ "$cm_err" == *"does not match SHA256SUMS; nothing changed" ]] || fail "$key: stderr: $cm_err"
    done < <(update_keys)
}

t_update_sums_missing_a_file_refused() {
    local key before
    for key in .devcontainer/codeo.1 .devcontainer/codeo-track.sh; do
        update_setup "$current-${key//\//_}"
        update_sums
        grep -v "  $key\$" "$cm_dir/body_SHA256SUMS" >"$cm_dir/s" && mv "$cm_dir/s" "$cm_dir/body_SHA256SUMS"
        before=$(update_snapshot)
        cm_run update
        expect_update_untouched "$before" "$key"
        [[ "$cm_err" == *"is not listed in SHA256SUMS; nothing changed" ]] || fail "$key: stderr: $cm_err"
    done
}

t_update_no_sums_is_one_note() {
    # Releases >= v1.0.12 fail closed on SHA256SUMS HTTP 404.
    local before
    update_setup "$current"
    echo 404 >"$cm_dir/status_SHA256SUMS"
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" "HTTP 404"
    [[ "$cm_err" == "codeo: could not fetch SHA256SUMS: HTTP 404 (v1.0.14 requires SHA256SUMS); nothing changed" ]] || fail "v1.0.14 404 stderr: $cm_err"
    # Pre-v1.0.12 explicit --version still allows missing SHA256SUMS with a note.
    update_setup "$current-old"
    echo 404 >"$cm_dir/status_SHA256SUMS"
    cm_run update --version v1.0.9
    [[ "$cm_status" -eq 0 ]] || fail "v1.0.9 exit $cm_status: $cm_err"
    [[ "$cm_err" == "codeo: note: this release publishes no SHA256SUMS; the downloads were not verified" ]] || fail "v1.0.9 stderr: $cm_err"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    [[ -e "$(update_man)" ]] || fail "man page not installed"
}

t_update_sums_fetch_failure_refuses() {
    local want a before i
    local -a modes=(status timeout exit6) wants=("HTTP 500" "timed out" "curl exit 6")
    for i in 0 1 2; do
        for a in update "update --check"; do
            update_setup "$current-$i-${a// /}"
            case "${modes[i]}" in
                status) echo 500 >"$cm_dir/status_SHA256SUMS" ;;
                timeout) echo 28 >"$cm_dir/exit_SHA256SUMS" ;;
                exit6) echo 6 >"$cm_dir/exit_SHA256SUMS" ;;
            esac
            before=$(update_snapshot)
            # shellcheck disable=SC2086
            cm_run $a
            want="codeo: could not fetch SHA256SUMS: ${wants[i]}; nothing changed"
            [[ "$cm_status" -eq 1 ]] || fail "$a ${modes[i]}: exit $cm_status, want 1: $cm_err"
            [[ "$cm_err" == "$want" ]] || fail "$a ${modes[i]}: stderr: $cm_err"
            [[ "$(update_snapshot)" == "$before" ]] || fail "$a ${modes[i]}: installed files changed"
            [[ -z "$(find "$cm_home" "${cm_tmp:-$cm_home}" -name '.update.*' -o -name 'codeo-check.*' 2>/dev/null)" ]] ||
                fail "$a ${modes[i]}: a temporary directory is left"
            [[ "$(grep -c '^curl ' "$cm_dir/calls")" -eq 1 ]] || fail "$a ${modes[i]}: more than the sums fetched: $(cat "$cm_dir/calls")"
        done
    done
}

t_update_raw_url_skips_the_sums() {
    local a
    update_setup "$current"
    printf '%s  .devcontainer/codeo\n' 0000000000000000000000000000000000000000000000000000000000000000 >"$cm_dir/body_SHA256SUMS"
    CODEO_RAW_URL=https://example.test/x/ cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    ! grep -q 'SHA256SUMS' "$cm_dir/calls" || fail "the sums were fetched: $(cat "$cm_dir/calls")"
    [[ "$cm_err" == "codeo: note: CODEO_RAW_URL is set; the downloads were not verified" ]] || fail "stderr: $cm_err"
    for a in -q --quiet; do
        update_setup "$current-$a"
        CODEO_RAW_URL=https://example.test/x/ cm_run update "$a"
        [[ "$cm_status" -eq 0 && -z "$cm_err" ]] || fail "$a: $cm_status: $cm_err"
    done
}

t_update_sums_formats() {
    update_setup "$current-binary"
    update_sums
    edit_in_place 's/  / */' "$cm_dir/body_SHA256SUMS"
    grep -q ' \*\.' "$cm_dir/body_SHA256SUMS" || fail "fixture has no binary markers"
    cm_run update
    expect_update_ok
    update_setup "$current-crlf"
    update_sums
    edit_in_place "s/\$/$(printf '\r')/" "$cm_dir/body_SHA256SUMS"
    grep -q $'\r$' "$cm_dir/body_SHA256SUMS" || fail "fixture has no CRLF"
    cm_run update
    expect_update_ok
}

t_update_shasum_fallback() {
    local before
    update_setup "$current-shasum"
    update_sums
    rm -f "$cm_dir/sys/sha256sum" "$cm_dir/sys/shasum"
    local real_sha
    real_sha=$(command -v sha256sum) || real_sha="$(command -v shasum) -a 256"
    printf '#!/bin/bash\necho "shasum $*" >>"%s/calls"\nshift 2\nexec %s "$@"\n' "$cm_dir" "$real_sha" >"$cm_dir/bin/shasum"
    chmod +x "$cm_dir/bin/shasum"
    cm_run update
    expect_update_ok
    grep -q '^shasum -a 256 ' "$cm_dir/calls" || fail "shasum was not used"
    update_setup "$current-neither"
    update_sums
    rm -f "$cm_dir/sys/sha256sum" "$cm_dir/sys/shasum"
    before=$(update_snapshot)
    cm_run update
    expect_update_untouched "$before" "neither sha256sum nor shasum"
    update_setup "$current-neither-nosums"
    echo 404 >"$cm_dir/status_SHA256SUMS"
    rm -f "$cm_dir/sys/sha256sum" "$cm_dir/sys/shasum"
    cm_run update --version v1.0.9
    [[ "$cm_status" -eq 0 ]] || fail "no sums, no hash tool (v1.0.9): exit $cm_status: $cm_err"
    [[ "$cm_err" == "codeo: note: this release publishes no SHA256SUMS; the downloads were not verified" ]] || fail "stderr: $cm_err"
}

t_update_failure_at_any_mv_changes_nothing() {
    local n before
    for n in 1 2 3 4 5 6 7 9; do
        update_setup "$current-$n"
        echo "$n" >"$cm_dir/mv_fail_at"
        before=$(update_snapshot)
        cm_run update
        expect_update_untouched "$before" "could not be installed; nothing was changed"
        [[ "$cm_err" == "codeo: update failed: "* ]] || fail "mv $n: stderr: $cm_err"
    done
}

# An INT (or TERM) arriving right after the Nth move must roll the install back, exit 130 (143) with one
# "interrupted" line, and leave every installed file as it was.
t_update_signal_during_swap_changes_nothing() {
    local n before
    for n in 1 2 3 4 5 6 7 8 9; do
        update_setup "$current-$n"
        echo "$n INT" >"$cm_dir/mv_sig_at"
        before=$(update_snapshot)
        cm_run update
        [[ "$cm_status" -eq 130 ]] || fail "INT after mv $n: exit $cm_status, want 130: $cm_err"
        [[ "$cm_err" == "codeo: interrupted; nothing was changed" ]] || fail "INT after mv $n: stderr: $cm_err"
        [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "INT after mv $n: stderr is not one line"
        [[ "$(update_snapshot)" == "$before" ]] || fail "INT after mv $n: installed files changed"
        [[ -z "$(find "$cm_home" -mindepth 1 \( -name '.update.*' -o -name '*.part' \))" ]] || fail "INT after mv $n: leftovers"
        [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "INT after mv $n: inst holds more than codeo"
    done
    update_setup "$current-term"
    echo "3 TERM" >"$cm_dir/mv_sig_at"
    before=$(update_snapshot)
    cm_run update
    [[ "$cm_status" -eq 143 ]] || fail "TERM: exit $cm_status, want 143: $cm_err"
    [[ "$cm_err" == "codeo: interrupted; nothing was changed" ]] || fail "TERM: stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "TERM: installed files changed"
}

# A Ctrl-C that kills the mv itself (status 130, 143 for TERM) is an interrupt too: roll back, exit with the signal.
t_update_interrupt_inside_mv_changes_nothing() {
    local n before
    for n in 1 2 3 4 5 6 7 8 9; do
        update_setup "$current-$n"
        echo "$n" >"$cm_dir/mv_int_at"
        before=$(update_snapshot)
        cm_run update
        [[ "$cm_status" -eq 130 ]] || fail "INT in mv $n: exit $cm_status, want 130: $cm_err"
        [[ "$cm_err" == "codeo: interrupted; nothing was changed" ]] || fail "INT in mv $n: stderr: $cm_err"
        [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "INT in mv $n: stderr is not one line"
        [[ "$(update_snapshot)" == "$before" ]] || fail "INT in mv $n: installed files changed"
        [[ -z "$(find "$cm_home" -mindepth 1 \( -name '.update.*' -o -name '*.part' \))" ]] || fail "INT in mv $n: leftovers"
        [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "INT in mv $n: inst holds more than codeo"
    done
    update_setup "$current-term"
    echo "3 TERM" >"$cm_dir/mv_int_at"
    before=$(update_snapshot)
    cm_run update
    [[ "$cm_status" -eq 143 ]] || fail "TERM in mv: exit $cm_status, want 143: $cm_err"
    [[ "$cm_err" == "codeo: interrupted; nothing was changed" ]] || fail "TERM in mv: stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "TERM in mv: installed files changed"
}

t_update_rollback_failure_names_files() {
    update_setup "$current"
    echo "3 4" >"$cm_dir/mv_fail_at"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1"
    [[ "$cm_err" == "codeo: update failed part-way: codeo-sandbox.sh is new, codeo-container.sh, codeo-host.sh, codeo-track.sh, codeo-serve.sh, codeo-pool.sh, codeo-worktree.sh, codeo.1, codeo are still old; run codeo update again to finish" ]] ||
        fail "stderr: $cm_err"
    [[ "$(wc -l <"$cm_dir/err")" -eq 1 ]] || fail "stderr is not one line"
    [[ -z "$(find "$cm_home" -name '.update.*')" ]] || fail "temp directory left"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo"
}

# One file moved and one left: the lists say "is" on both sides.
t_update_rollback_failure_one_each() {
    update_same_everything
    printf '#!/bin/bash\n# changed container\n' >"$cm_dir/body_codeo-container.sh"
    update_codeo_body 9.9.9 >"$cm_dir/body_codeo"
    echo "2 3" >"$cm_dir/mv_fail_at"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    [[ "$cm_err" == "codeo: update failed part-way: codeo-container.sh is new, codeo is still old; run codeo update again to finish" ]] ||
        fail "stderr: $cm_err"
}

t_update_through_symlink() {
    update_setup "$current"
    ln -s "$cm_dir/inst/codeo" "$cm_dir/link"
    cm_script="$cm_dir/link"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -L "$cm_dir/link" ]] || fail "symlink replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "target not replaced"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo"
}

# bsd_readlink: a readlink that refuses -f, as on macOS before 12.3; anything else goes to the real one.
bsd_readlink() {
    cat >"$cm_dir/bin/readlink" <<EOF
#!/bin/bash
if [[ "\$1" == -f ]]; then
    echo "readlink: illegal option -- f" >&2
    exit 1
fi
exec "$cm_dir/sys/readlink" "\$@"
EOF
    chmod +x "$cm_dir/bin/readlink"
}

t_update_through_symlink_without_readlink_f() {
    update_setup "$current"
    bsd_readlink
    ln -s "$cm_dir/inst/codeo" "$cm_dir/link"
    cm_script="$cm_dir/link"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -L "$cm_dir/link" ]] || fail "symlink replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "target not replaced"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo"
}

t_update_through_relative_symlink_chain() {
    update_setup "$current"
    bsd_readlink
    mkdir "$cm_dir/a"
    ln -s ../inst/codeo "$cm_dir/a/link"
    ln -s a/link "$cm_dir/link2"
    cm_script="$cm_dir/link2"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ -L "$cm_dir/link2" && -L "$cm_dir/a/link" ]] || fail "a symlink was replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "target not replaced"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo"
}

t_update_run_by_bare_name() {
    update_setup "$current"
    bsd_readlink
    cm_cwd="$cm_dir/inst"
    cm_script=codeo
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo"
}

# CDPATH must not leak into the path resolution: with CDPATH=.: a cd to a relative "inst" prints the directory.
t_update_with_cdpath_set() {
    update_setup "$current"
    bsd_readlink
    cm_cwd="$cm_dir"
    cm_script=inst/codeo
    CM_CDPATH=.:
    cm_run update
    CM_CDPATH=
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
    [[ "$(ls -A "$cm_dir/inst")" == codeo ]] || fail "inst holds more than codeo"
}

t_update_finishes_with_stdout_closed() {
    update_setup "$current"
    cat >"$cm_dir/wrap" <<STUB
#!/bin/bash
exec "$bash_abs" "$cm_dir/inst/codeo" "\$@" >&-
STUB
    chmod +x "$cm_dir/wrap"
    cm_script="$cm_dir/wrap"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q 'new codeo-container.sh' "$cm_home/codeo-container.sh" || fail "container script not replaced"
    grep -q 'new codeo-sandbox.sh' "$cm_home/codeo-sandbox.sh" || fail "sandbox script not replaced"
    grep -q 'new codeo-track.sh' "$cm_home/codeo-track.sh" || fail "tracker not replaced"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "codeo not replaced"
}

t_update_raw_url_with_an_adopted_command_skips_the_sums() {
    adopted_setup "$current"
    CODEO_RAW_URL=https://example.test/x/ cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    local calls bad
    calls=$(grep '^curl ' "$cm_dir/calls" || true)
    [[ -n "$calls" ]] || fail "no curl call"
    bad=$(grep -v ' https://example.test/x/' <<<"$calls" || true)
    [[ -z "$bad" ]] || fail "a curl URL is not under CODEO_RAW_URL: $bad"
    ! grep -q 'raw.githubusercontent.com' "$cm_dir/calls" || fail "raw.githubusercontent.com used: $(cat "$cm_dir/calls")"
    ! grep -q '^git ls-remote' "$cm_dir/calls" || fail "git ls-remote ran"
    ! grep -q 'SHA256SUMS' "$cm_dir/calls" || fail "the sums were fetched: $(cat "$cm_dir/calls")"
    [[ "$cm_err" == "codeo: note: CODEO_RAW_URL is set; the downloads were not verified" ]] || fail "stderr: $cm_err"
}

t_update_adopted_project_sums_500_refuses() {
    adopted_setup "$current"
    echo 500 >"$cm_dir/status_SHA256SUMS"
    local before
    before=$(update_snapshot)
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    [[ "$cm_err" == "codeo: could not fetch SHA256SUMS: HTTP 500; nothing changed" ]] || fail "stderr: $cm_err"
    [[ "$(update_snapshot)" == "$before" ]] || fail "installed files changed"
}

# update_timeout_stub <name>...: a stand-in under each name in $cm_dir/bin that logs "<name> <args>" to calls, then runs the command.
update_timeout_stub() {
    local n
    for n in "$@"; do
        # shellcheck disable=SC2016
        printf '#!/bin/bash\necho "${0##*/} $*" >>"%s/calls"\nshift\nexec "$@"\n' "$cm_dir" >"$cm_dir/bin/$n"
        chmod +x "$cm_dir/bin/$n"
    done
}

t_update_release_lookup_uses_gtimeout_when_timeout_is_absent() {
    update_setup "$current"
    rm -f "$cm_dir/sys/timeout" "$cm_dir/sys/gtimeout"
    update_timeout_stub gtimeout
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q '^gtimeout 20 git ls-remote ' "$cm_dir/calls" || fail "calls: $(cat "$cm_dir/calls")"
    ! grep -q '^timeout ' "$cm_dir/calls" || fail "timeout was called"
}

t_update_release_lookup_runs_without_a_timeout_binary() {
    update_setup "$current"
    rm -f "$cm_dir/sys/timeout" "$cm_dir/sys/gtimeout"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q '^git ls-remote ' "$cm_dir/calls" || fail "calls: $(cat "$cm_dir/calls")"
    ! grep -q '^timeout \|^gtimeout ' "$cm_dir/calls" || fail "a timeout binary was called"
}

t_update_release_lookup_prefers_timeout() {
    update_setup "$current"
    rm -f "$cm_dir/sys/timeout" "$cm_dir/sys/gtimeout"
    update_timeout_stub timeout gtimeout
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -q '^timeout 20 git ls-remote ' "$cm_dir/calls" || fail "calls: $(cat "$cm_dir/calls")"
    ! grep -q '^gtimeout ' "$cm_dir/calls" || fail "gtimeout was called"
}

t_update_version_invalid_token_note_shown() {
    update_setup "$current"
    GH_TOKEN='bad token' cm_run update --version v1.0.14
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qxF 'codeo: GH_TOKEN is not a valid token and is ignored' <<<"$cm_err" || fail "invalid token note lost on --version: $cm_err"
}

t_update_sync_plugin_refuses_unlisted_or_mismatched_install_sh() {
    # When install.sh is omitted from SHA256SUMS during upd_sync_plugin, fail closed and never execute install.sh.
    update_setup "$current-unlisted"
    rm -f "$cm_dir/bin/jq"
    printf '#!/bin/bash\necho "claude $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/bin/claude"
    chmod +x "$cm_dir/bin/claude"
    mkdir -p "$cm_dir/h/.claude/plugins" "$cm_dir/plug/.claude-plugin"
    printf '{"plugins":{"codeo@codeo":[{"installPath":"%s","version":"1.0.13"}]}}\n' "$cm_dir/plug" >"$cm_dir/h/.claude/plugins/installed_plugins.json"
    printf '{"codeo":{"source":{"repo":"kbajpai/codeo","ref":"v1.0.13"}}}\n' >"$cm_dir/h/.claude/plugins/known_marketplaces.json"
    printf '{"version":"1.0.13"}\n' >"$cm_dir/plug/.claude-plugin/plugin.json"
    printf '#!/bin/bash\necho "install.sh $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/body_install.sh"
    update_sums
    grep -v '  install\.sh$' "$cm_dir/body_SHA256SUMS" >"$cm_dir/s" && mv "$cm_dir/s" "$cm_dir/body_SHA256SUMS"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "unlisted install.sh exit $cm_status, want 1 (err: $cm_err)"
    ! grep -q '^install.sh ' "$cm_dir/calls" || fail "unlisted install.sh was executed: $(cat "$cm_dir/calls")"
    grep -qF 'install.sh is not listed in SHA256SUMS' <<<"$cm_err" || fail "unlisted stderr: $cm_err"

    # Mismatched install.sh hash also fails closed and never executes install.sh.
    update_setup "$current-mismatch"
    rm -f "$cm_dir/bin/jq"
    printf '#!/bin/bash\necho "claude $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/bin/claude"
    chmod +x "$cm_dir/bin/claude"
    mkdir -p "$cm_dir/h/.claude/plugins" "$cm_dir/plug/.claude-plugin"
    printf '{"plugins":{"codeo@codeo":[{"installPath":"%s","version":"1.0.13"}]}}\n' "$cm_dir/plug" >"$cm_dir/h/.claude/plugins/installed_plugins.json"
    printf '{"codeo":{"source":{"repo":"kbajpai/codeo","ref":"v1.0.13"}}}\n' >"$cm_dir/h/.claude/plugins/known_marketplaces.json"
    printf '{"version":"1.0.13"}\n' >"$cm_dir/plug/.claude-plugin/plugin.json"
    printf '#!/bin/bash\necho "install.sh $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/body_install.sh"
    update_sums
    edit_in_place "/  install\.sh\$/ s/^[0-9a-f]\{64\}/$(printf 'e%.0s' {1..64})/" "$cm_dir/body_SHA256SUMS"
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "mismatched install.sh exit $cm_status, want 1 (err: $cm_err)"
    ! grep -q '^install.sh ' "$cm_dir/calls" || fail "mismatched install.sh was executed: $(cat "$cm_dir/calls")"
    grep -qF 'install.sh does not match SHA256SUMS' <<<"$cm_err" || fail "mismatched stderr: $cm_err"
}

t_update_syncs_host_plugin_and_honours_cli_only() {
    # When claude is present and codeo@codeo is at an older tag, codeo update runs install.sh --plugin-only --version <tag>.
    update_setup "$current"
    rm -f "$cm_dir/bin/jq"
    printf '#!/bin/bash\necho "claude $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/bin/claude"
    chmod +x "$cm_dir/bin/claude"
    mkdir -p "$cm_dir/h/.claude/plugins" "$cm_dir/plug/.claude-plugin"
    printf '{"plugins":{"codeo@codeo":[{"installPath":"%s","version":"1.0.13"}]}}\n' "$cm_dir/plug" >"$cm_dir/h/.claude/plugins/installed_plugins.json"
    printf '{"codeo":{"source":{"repo":"kbajpai/codeo","ref":"v1.0.13"}}}\n' >"$cm_dir/h/.claude/plugins/known_marketplaces.json"
    printf '{"version":"1.0.13"}\n' >"$cm_dir/plug/.claude-plugin/plugin.json"
    printf '#!/bin/bash\necho "install.sh $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/body_install.sh"
    # --check reports Would update host plugin and exits 100 without running install.sh
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "--check: exit $cm_status: $cm_err"
    grep -qF 'Would update host plugin v1.0.13 → v1.0.14' <<<"$cm_out" || fail "--check stdout: $cm_out"
    ! grep -q '^install.sh ' "$cm_dir/calls" || fail "--check ran install.sh"
    # --cli-only skips the host plugin update
    cm_run update --cli-only
    [[ "$cm_status" -eq 0 ]] || fail "--cli-only: exit $cm_status: $cm_err"
    ! grep -q '^install.sh ' "$cm_dir/calls" || fail "--cli-only ran install.sh"
    # Normal update syncs the host plugin and reminds to restart Claude Code sessions
    update_setup "$current-sync"
    rm -f "$cm_dir/bin/jq"
    printf '#!/bin/bash\necho "claude $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/bin/claude"
    chmod +x "$cm_dir/bin/claude"
    mkdir -p "$cm_dir/h/.claude/plugins" "$cm_dir/plug/.claude-plugin"
    printf '{"plugins":{"codeo@codeo":[{"installPath":"%s","version":"1.0.13"}]}}\n' "$cm_dir/plug" >"$cm_dir/h/.claude/plugins/installed_plugins.json"
    printf '{"codeo":{"source":{"repo":"kbajpai/codeo","ref":"v1.0.13"}}}\n' >"$cm_dir/h/.claude/plugins/known_marketplaces.json"
    printf '#!/bin/bash\necho "install.sh $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/body_install.sh"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "sync: exit $cm_status: $cm_err"
    grep -qxF 'install.sh --plugin-only --version v1.0.14 --engine claude' "$cm_dir/calls" || fail "install.sh not run: $(cat "$cm_dir/calls")"
    grep -qF 'host plugin v1.0.13 → v1.0.14' <<<"$cm_out" || fail "no plugin line: $cm_out"
    grep -qF 'restart any Claude Code sessions already open' <<<"$cm_out" || fail "no restart reminder: $cm_out"
}

# agy_update_setup <name> <installed-version-or-empty>: update_setup plus an agy stub that logs its calls, the codeo
# plugin of that version in agy's default plugins folder (none when empty), and an install.sh that logs its
# arguments and the CODEO_HOST_MODE it got.
agy_update_setup() {
    update_setup "$1"
    rm -f "$cm_dir/bin/jq"
    printf '#!/bin/bash\necho "agy $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/bin/agy"
    chmod +x "$cm_dir/bin/agy"
    if [[ -n "$2" ]]; then
        mkdir -p "$cm_dir/h/.gemini/config/plugins/codeo"
        printf '{"version":"%s"}\n' "$2" >"$cm_dir/h/.gemini/config/plugins/codeo/plugin.json"
    fi
    printf '#!/bin/bash\necho "install.sh $*" >>"%s/calls"\necho "install.sh mode=${CODEO_HOST_MODE-unset}" >>"%s/calls"\n' \
        "$cm_dir" "$cm_dir" >"$cm_dir/body_install.sh"
    [[ "${3:-}" == stuck ]] ||
        printf 'f="$HOME/.gemini/config/plugins/codeo/plugin.json"\n[[ ! -f "$f" ]] || printf '\''{"version":"%%s"}\\n'\'' "${3#v}" >"$f"\n' >>"$cm_dir/body_install.sh"
}

t_update_syncs_an_agy_only_install() {
    agy_update_setup "$current" 1.0.13
    CODEO_HOST_MODE=claude cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qxF 'install.sh --plugin-only --version v1.0.14 --engine agy' "$cm_dir/calls" || fail "install.sh not run: $(cat "$cm_dir/calls")"
    grep -qxF 'install.sh mode=unset' "$cm_dir/calls" || fail "CODEO_HOST_MODE reached install.sh: $(cat "$cm_dir/calls")"
    grep -qF 'host agy plugin v1.0.13 → v1.0.14' <<<"$cm_out" || fail "no plugin line: $cm_out"
    grep -qF 'restart any agy sessions already open' <<<"$cm_out" || fail "no restart reminder: $cm_out"
    ! grep -qF 'Claude Code sessions' <<<"$cm_out" || fail "Claude reminder without claude: $cm_out"
    ! grep -q '^agy ' "$cm_dir/calls" || fail "update ran agy itself: $(cat "$cm_dir/calls")"
}

# install.sh can exit 0 and leave agy as it was (it did not pick agy): no update is claimed.
t_update_does_not_claim_an_agy_update_that_did_not_happen() {
    agy_update_setup "$current" 1.0.13 stuck
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    ! grep -qF 'host agy plugin v' <<<"$cm_out" || fail "claimed an update: $cm_out"
    ! grep -qF 'restart any agy sessions' <<<"$cm_out" || fail "restart reminder: $cm_out"
    grep -q '^codeo: note: .*agy plugin.*v1\.0\.14' <<<"$cm_err" || fail "no note: $cm_err"
}

t_update_check_reports_a_stale_agy_plugin() {
    agy_update_setup "$current" 1.0.13
    cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status: $cm_err"
    grep -qF 'Would update host agy plugin v1.0.13 → v1.0.14' <<<"$cm_out" || fail "--check stdout: $cm_out"
    ! grep -q '^install.sh ' "$cm_dir/calls" || fail "--check ran install.sh"
}

t_update_leaves_agy_alone_without_codeo() {
    agy_update_setup "$current" ""
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    ! grep -q '^install.sh ' "$cm_dir/calls" || fail "install.sh ran: $(cat "$cm_dir/calls")"
    ! grep -qF 'agy plugin' <<<"$cm_out" || fail "agy plugin line: $cm_out"
}

t_update_syncs_a_stale_agy_beside_a_current_claude() {
    agy_update_setup "$current" 1.0.13
    printf '#!/bin/bash\necho "claude $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/bin/claude"
    chmod +x "$cm_dir/bin/claude"
    mkdir -p "$cm_dir/h/.claude/plugins"
    printf '{"plugins":{"codeo@codeo":[{"scope":"project","projectPath":"%s/proj","installPath":"%s","version":"1.0.14"}]}}\n' "$cm_dir" "$cm_dir/plug" >"$cm_dir/h/.claude/plugins/installed_plugins.json"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(grep -c '^install.sh --' "$cm_dir/calls")" -eq 1 ]] || fail "install.sh not run once: $(cat "$cm_dir/calls")"
    grep -qxF 'install.sh --plugin-only --version v1.0.14 --engine agy' "$cm_dir/calls" || fail "wrong --engine: $(cat "$cm_dir/calls")"
    ! grep -q '^claude ' "$cm_dir/calls" || fail "claude was called: $(cat "$cm_dir/calls")"
    grep -qF 'host agy plugin v1.0.13 → v1.0.14' <<<"$cm_out" || fail "no agy line: $cm_out"
    ! grep -qF 'host plugin v' <<<"$cm_out" || fail "current claude reported: $cm_out"
}

t_update_passes_engine_matching_stale_plugins() {
    # Stale claude beside current agy passes --engine claude only
    agy_update_setup "$current-claude" 1.0.14
    printf '#!/bin/bash\necho "claude $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/bin/claude"
    chmod +x "$cm_dir/bin/claude"
    mkdir -p "$cm_dir/h/.claude/plugins" "$cm_dir/plug/.claude-plugin"
    printf '{"plugins":{"codeo@codeo":[{"installPath":"%s","version":"1.0.13"}]}}\n' "$cm_dir/plug" >"$cm_dir/h/.claude/plugins/installed_plugins.json"
    printf '{"codeo":{"source":{"repo":"kbajpai/codeo","ref":"v1.0.13"}}}\n' >"$cm_dir/h/.claude/plugins/known_marketplaces.json"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "claude-only: exit $cm_status: $cm_err"
    grep -qxF 'install.sh --plugin-only --version v1.0.14 --engine claude' "$cm_dir/calls" || fail "claude-only calls: $(cat "$cm_dir/calls")"
    ! grep -qF -- '--engine agy' "$cm_dir/calls" || fail "claude-only touched agy: $(cat "$cm_dir/calls")"
    # Single-engine agy stale beside an empty codeo@codeo registry entry still passes --engine agy (never touches claude)
    agy_update_setup "$current-empty-claude" 1.0.13
    printf '#!/bin/bash\necho "claude $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/bin/claude"
    chmod +x "$cm_dir/bin/claude"
    mkdir -p "$cm_dir/h/.claude/plugins"
    printf '{"plugins":{"codeo@codeo":[]}}\n' >"$cm_dir/h/.claude/plugins/installed_plugins.json"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "empty-claude: exit $cm_status: $cm_err"
    grep -qxF 'install.sh --plugin-only --version v1.0.14 --engine agy' "$cm_dir/calls" || fail "empty-claude calls: $(cat "$cm_dir/calls")"
    ! grep -q '^claude ' "$cm_dir/calls" || fail "empty-claude called claude: $(cat "$cm_dir/calls")"
}

t_update_quiet_on_agy_only_host_prints_nothing() {
    local flag
    # Control: without -q, the agy-only PATH notice is printed on stderr when no engine is saved.
    agy_update_setup "$current-loud" ""
    rm -f "$cm_dir/bin/claude" "$cm_dir/sys/claude" "$cm_home/engine"
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "loud: exit $cm_status: $cm_err"
    grep -qF 'codeo: engine: agy, because agy is on PATH and claude is not' <<<"$cm_err" || fail "loud: missing notice: $cm_err"
    # With -q or --quiet, stdout and stderr are both empty on success.
    for flag in -q --quiet; do
        agy_update_setup "$current$flag" ""
        rm -f "$cm_dir/bin/claude" "$cm_dir/sys/claude" "$cm_home/engine"
        cm_run update "$flag"
        [[ "$cm_status" -eq 0 ]] || fail "$flag: exit $cm_status: $cm_err"
        [[ -z "$cm_out" ]] || fail "$flag: stdout not empty: $cm_out"
        [[ -z "$cm_err" ]] || fail "$flag: stderr not empty: $cm_err"
    done
    # Errors (e.g. invalid saved engine) still print under -q and exit 2.
    agy_update_setup "$current-bad" ""
    rm -f "$cm_dir/bin/claude" "$cm_dir/sys/claude"
    echo bogus >"$cm_home/engine"
    cm_run update -q
    [[ "$cm_status" -eq 2 ]] || fail "bad engine: exit $cm_status, want 2"
    grep -qF "must be claude or agy (got 'bogus')" <<<"$cm_err" || fail "bad engine: stderr: $cm_err"
}

# both_update_setup <name> <fail-which>: sets up both Claude (v1.0.13) and agy (v1.0.13) stale host plugins,
# with a stub body_install.sh that honours --engine claude|agy and fails whichever engine <fail-which> names
# (claude, agy, both, or none).
both_update_setup() {
    local name=$1 fail_which=${2:-none}
    agy_update_setup "$name" 1.0.13
    printf '#!/bin/bash\necho "claude $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/bin/claude"
    chmod +x "$cm_dir/bin/claude"
    mkdir -p "$cm_dir/h/.claude/plugins" "$cm_dir/plug/.claude-plugin"
    printf '{"plugins":{"codeo@codeo":[{"installPath":"%s","version":"1.0.13"}]}}\n' "$cm_dir/plug" >"$cm_dir/h/.claude/plugins/installed_plugins.json"
    printf '{"codeo":{"source":{"repo":"kbajpai/codeo","ref":"v1.0.13"}}}\n' >"$cm_dir/h/.claude/plugins/known_marketplaces.json"
    printf '{"version":"1.0.13"}\n' >"$cm_dir/plug/.claude-plugin/plugin.json"
    cat >"$cm_dir/body_install.sh" <<STUB
#!/bin/bash
echo "install.sh \$*" >>"$cm_dir/calls"
eng=""
args=("\$@")
for ((i = 0; i < \${#args[@]}; i++)); do
    if [[ "\${args[i]}" == --engine ]]; then
        eng="\${args[i + 1]:-}"
    fi
done
if [[ "\$eng" == claude ]]; then
    if [[ "$fail_which" == claude || "$fail_which" == both ]]; then
        echo "install: codeo is not installed: stub claude failed" >&2
        exit 1
    fi
    exit 0
fi
if [[ "\$eng" == agy ]]; then
    if [[ "$fail_which" == agy || "$fail_which" == both ]]; then
        echo "install: codeo stays at v1.0.13 in agy: stub agy failed" >&2
        exit 1
    fi
    f="\$HOME/.gemini/config/plugins/codeo/plugin.json"
    [[ ! -f "\$f" ]] || printf '{"version":"%s"}\\n' "\${3#v}" >"\$f"
    exit 0
fi
echo "install: unexpected call without --engine: \$*" >&2
exit 1
STUB
}

t_update_both_engines_claude_failure_still_updates_agy() {
    both_update_setup "$current" claude
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1 (out: $cm_out / err: $cm_err)"
    grep -q 'new codeo$' "$cm_dir/inst/codeo" || fail "CLI update was not kept"
    grep -qxF 'install.sh --plugin-only --version v1.0.14 --engine claude' "$cm_dir/calls" || fail "claude install.sh not run: $(cat "$cm_dir/calls")"
    grep -qxF 'install.sh --plugin-only --version v1.0.14 --engine agy' "$cm_dir/calls" || fail "agy install.sh not run: $(cat "$cm_dir/calls")"
    [[ "$(jq -r .version "$cm_dir/h/.gemini/config/plugins/codeo/plugin.json")" == 1.0.14 ]] || fail "agy plugin not updated"
    grep -qF 'host agy plugin v1.0.13 → v1.0.14' <<<"$cm_out" || fail "missing agy update line: $cm_out"
    grep -qF 'restart any agy sessions already open' <<<"$cm_out" || fail "missing agy restart reminder: $cm_out"
    ! grep -qF 'host Claude plugin' <<<"$cm_out" || fail "claimed Claude updated: $cm_out"
    ! grep -qF 'Claude Code sessions' <<<"$cm_out" || fail "Claude restart reminder shown: $cm_out"
    grep -q 'codeo: could not update host Claude plugin to v1\.0\.14: install: codeo is not installed: stub claude failed' <<<"$cm_err" || fail "missing Claude error: $cm_err"
}

t_update_both_engines_agy_failure_reports_claude_updated() {
    both_update_setup "$current" agy
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1 (out: $cm_out / err: $cm_err)"
    grep -qxF 'install.sh --plugin-only --version v1.0.14 --engine claude' "$cm_dir/calls" || fail "claude install.sh not run: $(cat "$cm_dir/calls")"
    grep -qxF 'install.sh --plugin-only --version v1.0.14 --engine agy' "$cm_dir/calls" || fail "agy install.sh not run: $(cat "$cm_dir/calls")"
    [[ "$(jq -r .version "$cm_dir/h/.gemini/config/plugins/codeo/plugin.json")" == 1.0.13 ]] || fail "agy plugin should stay at 1.0.13"
    grep -qF 'host Claude plugin v1.0.13 → v1.0.14' <<<"$cm_out" || fail "missing Claude update line: $cm_out"
    grep -qF 'restart any Claude Code sessions already open' <<<"$cm_out" || fail "missing Claude restart reminder: $cm_out"
    ! grep -qF 'host agy plugin v' <<<"$cm_out" || fail "claimed agy updated: $cm_out"
    ! grep -qF 'restart any agy sessions' <<<"$cm_out" || fail "agy restart reminder shown: $cm_out"
    grep -q 'codeo: could not update host agy plugin to v1\.0\.14: install: codeo stays at v1\.0\.13 in agy: stub agy failed' <<<"$cm_err" || fail "missing agy error: $cm_err"
}

t_update_both_engines_already_newest_cli_partial_failure() {
    # Make all CLI files match the release so cmd_update enters the gets == 0 branch.
    update_same_everything
    # Re-add both stale plugins and stub install.sh after update_same_everything reset the fixture.
    rm -f "$cm_dir/bin/jq"
    printf '#!/bin/bash\necho "agy $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/bin/agy"
    printf '#!/bin/bash\necho "claude $*" >>"%s/calls"\n' "$cm_dir" >"$cm_dir/bin/claude"
    chmod +x "$cm_dir/bin/agy" "$cm_dir/bin/claude"
    mkdir -p "$cm_dir/h/.gemini/config/plugins/codeo" "$cm_dir/h/.claude/plugins" "$cm_dir/plug/.claude-plugin"
    printf '{"version":"1.0.13"}\n' >"$cm_dir/h/.gemini/config/plugins/codeo/plugin.json"
    printf '{"plugins":{"codeo@codeo":[{"installPath":"%s","version":"1.0.13"}]}}\n' "$cm_dir/plug" >"$cm_dir/h/.claude/plugins/installed_plugins.json"
    printf '{"codeo":{"source":{"repo":"kbajpai/codeo","ref":"v1.0.13"}}}\n' >"$cm_dir/h/.claude/plugins/known_marketplaces.json"
    printf '{"version":"1.0.13"}\n' >"$cm_dir/plug/.claude-plugin/plugin.json"
    cat >"$cm_dir/body_install.sh" <<STUB
#!/bin/bash
echo "install.sh \$*" >>"$cm_dir/calls"
if [[ " \$* " == *" --engine claude "* ]]; then
    echo "install: claude failed" >&2
    exit 1
fi
f="\$HOME/.gemini/config/plugins/codeo/plugin.json"
printf '{"version":"%s"}\\n' "\${3#v}" >"\$f"
STUB
    cm_run update
    [[ "$cm_status" -eq 1 ]] || fail "gets==0 exit $cm_status, want 1 (out: $cm_out / err: $cm_err)"
    grep -qF 'codeo is already the newest version' <<<"$cm_out" || fail "did not enter gets==0 branch: $cm_out"
    grep -qF 'host agy plugin v1.0.13 → v1.0.14' <<<"$cm_out" || fail "missing agy update line: $cm_out"
    grep -q 'codeo: could not update host Claude plugin to v1\.0\.14: install: claude failed' <<<"$cm_err" || fail "missing Claude error: $cm_err"
}

t_update_both_engines_both_succeed() {
    both_update_setup "$current" none
    cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, want 0 (out: $cm_out / err: $cm_err)"
    grep -qF 'host Claude plugin v1.0.13 → v1.0.14' <<<"$cm_out" || fail "missing Claude line: $cm_out"
    grep -qF 'restart any Claude Code sessions already open' <<<"$cm_out" || fail "missing Claude restart: $cm_out"
    grep -qF 'host agy plugin v1.0.13 → v1.0.14' <<<"$cm_out" || fail "missing agy line: $cm_out"
    grep -qF 'restart any agy sessions already open' <<<"$cm_out" || fail "missing agy restart: $cm_out"
}

t_update_skew_line_reads_the_agy_plugin_json() {
    local new=9.9.9
    update_setup "$current"
    update_codeo_body "$new" >"$cm_dir/body_codeo"
    skew_project 1.0.11 v1.0.13
    printf '{"version":"1.0.13"}\n' >"$cm_dir/plug/plugin.json"
    CODEO_HOST_MODE=agy cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    [[ "$(tail -n 1 <<<"$cm_out")" == "codeo: this host command is v$new, the installed plugin is v1.0.13 and plugin.ref is v1.0.13; see docs/updating.md" ]] || fail "skew line: $cm_out"
}

t_update_syncs_home_clone_and_reports_worker_drift() {
    update_setup "$current"
    update_codeo_body 1.0.14 >"$cm_dir/body_codeo"
    # Configure a CODEO_HOME_CLONE with a stub home-sync.sh
    mkdir -p "$cm_dir/clone/.devcontainer/scripts"
    printf '#!/bin/bash\necho "home-sync ran" >>"%s/calls"\necho "home: fast-forwarded main (aaa → bbb)"\n' "$cm_dir" >"$cm_dir/clone/.devcontainer/scripts/home-sync.sh"
    chmod +x "$cm_dir/clone/.devcontainer/scripts/home-sync.sh"
    # An unconfigured host with a pool.conf: one outdated worker and one unreachable worker
    printf 'w1 eng 10.0.0.2 22\nw2 eng 10.0.0.3 22\n' >"$cm_home/pool.conf"
    cat >"$cm_dir/bin/ssh" <<STUB
#!/bin/bash
if [[ "\$*" == *"10.0.0.2"* ]]; then
    echo "codeo 1.0.10"
    exit 0
fi
exit 255
STUB
    chmod +x "$cm_dir/bin/ssh"
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status: $cm_err"
    grep -qxF 'home-sync ran' "$cm_dir/calls" || fail "home-sync did not run"
    grep -qF 'home: fast-forwarded main (aaa → bbb)' <<<"$cm_out" || fail "no home sync line: $cm_out"
    grep -qF 'pool worker(s) on another version than v1.0.14: w1 (v1.0.10); run codeo update on each' <<<"$cm_out" || fail "no worker drift line: $cm_out"
    grep -qF 'codeo: note: could not check pool worker w2' <<<"$cm_err" || fail "no unreachable worker note: $cm_err"
}

t_check_leaves_the_home_checkouts_index_alone() {
    local c before
    update_setup "$current"
    update_codeo_body 1.0.14 >"$cm_dir/body_codeo"
    c="$cm_dir/clone"
    # A clean checkout of main, one commit behind origin/main, with a tracked file whose stat data is stale.
    git init -q "$c"
    git -C "$c" symbolic-ref HEAD refs/heads/main
    echo a >"$c/f"
    git -C "$c" add f
    git -C "$c" -c user.name=t -c user.email=t@example.test commit -q -m one
    git -C "$c" -c user.name=t -c user.email=t@example.test commit -q --allow-empty -m two
    git -C "$c" update-ref refs/remotes/origin/main HEAD
    git -C "$c" reset -q --hard HEAD~1
    touch -t 202001010000 "$c/f"
    before=$(cksum <"$c/.git/index")
    CODEO_HOME_CLONE="$c" cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "exit $cm_status, want 100: $cm_err"
    grep -qF "Would fast-forward home checkout ($c)" <<<"$cm_out" || fail "no would-fast-forward line: $cm_out"
    [[ "$(cksum <"$c/.git/index")" == "$before" ]] || fail "--check rewrote .git/index"
    # The guard: this checkout is one whose index a plain git status does rewrite.
    git -C "$c" status --porcelain >/dev/null
    [[ "$(cksum <"$c/.git/index")" != "$before" ]] || fail "the fixture's index was never stale"
    # A real change is still not a fast-forward.
    echo b >"$c/f"
    CODEO_HOME_CLONE="$c" cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "dirty checkout: exit $cm_status, want 100: $cm_err"
    ! grep -qF "Would fast-forward home checkout" <<<"$cm_out" || fail "a dirty checkout was reported: $cm_out"
}

t_check_reads_a_failed_git_status_as_not_clean() {
    local c
    update_setup "$current"
    update_codeo_body 1.0.14 >"$cm_dir/body_codeo"
    c="$cm_dir/clone"
    # A checkout of main, one commit behind origin/main, with a real change, under a git that cannot run the status.
    git init -q "$c"
    git -C "$c" symbolic-ref HEAD refs/heads/main
    echo a >"$c/f"
    git -C "$c" add f
    git -C "$c" -c user.name=t -c user.email=t@example.test commit -q -m one
    git -C "$c" -c user.name=t -c user.email=t@example.test commit -q --allow-empty -m two
    git -C "$c" update-ref refs/remotes/origin/main HEAD
    git -C "$c" reset -q --hard HEAD~1
    echo b >"$c/f"
    cat >"$cm_dir/bin/git" <<STUB
#!/bin/bash
for a in "\$@"; do
    [[ "\$a" != --no-optional-locks ]] || { echo "error: unknown option: --no-optional-locks" >&2; exit 129; }
done
exec $(command -v git) "\$@"
STUB
    chmod +x "$cm_dir/bin/git"
    CODEO_HOME_CLONE="$c" cm_run update --check
    [[ "$cm_status" -eq 100 ]] || fail "--check exited $cm_status, not 100: $cm_out"
    ! grep -qF "Would fast-forward home checkout" <<<"$cm_out" || fail "a checkout git status could not read was reported: $cm_out"
}

t_check_takes_no_optional_lock_in_the_home_container() {
    update_setup "$current"
    echo codeo-alice-2bd806c9-home >"$cm_dir/docker_out"
    cat >"$cm_dir/bin/docker" <<'STUB'
#!/bin/bash
d=${0%/bin/*}
echo "docker $*" >>"$d/calls"
case "$*" in
    *symbolic-ref*) echo main ;;
    *" status --porcelain"* | *rev-parse* | *merge-base*) ;;
    *) cat "$d/docker_out" 2>/dev/null || true ;;
esac
STUB
    chmod +x "$cm_dir/bin/docker"
    cm_run update --check --cli-only
    grep -q '^docker exec codeo-alice-2bd806c9-home git -C /workspaces/codeo-home --no-optional-locks status --porcelain$' "$cm_dir/calls" ||
        fail "status call: $(grep 'status' "$cm_dir/calls")"
    ! grep -q 'home-sync\.sh' "$cm_dir/calls" || fail "--check ran the sync"
}

t_update_passes_the_agy_engine_to_the_home_container_sync() {
    local e
    for e in agy claude; do
        update_setup "$current-$e"
        echo "$e" >"$cm_home/engine"
        echo codeo-alice-2bd806c9-home >"$cm_dir/docker_out"
        cm_run update --cli-only
        [[ "$cm_status" -eq 0 ]] || fail "$e: exit $cm_status: $cm_err"
        grep -q '^docker exec .*home-sync\.sh$' "$cm_dir/calls" || fail "$e: no home sync exec: $(grep '^docker ' "$cm_dir/calls")"
        if [[ $e == agy ]]; then
            grep -q '^docker exec .*-e CODEO_HOST_MODE=agy .*home-sync\.sh$' "$cm_dir/calls" || fail "agy: exec lacks the engine: $(grep '^docker exec' "$cm_dir/calls")"
        else
            ! grep -q 'CODEO_HOST_MODE' "$cm_dir/calls" || fail "claude: the engine was passed: $(grep '^docker exec' "$cm_dir/calls")"
        fi
    done
}

t_update_drift_validates_pool_conf_and_hardens_ssh() {
    # Held apart so that no line writes these into a PATH (system-path.test.sh).
    local worker_dirs=/opt/homebrew/bin:/usr/local/bin
    update_setup "$current"
    printf 'role=controller\nowner=alice\nname=local\n' >"$cm_home/serve.conf"
    cat >"$cm_home/pool.conf" <<'EOF'
spark eng 10.0.0.2 2222
-badname eng 10.0.0.3 22
badaddr eng -oProxyCommand=evil 22
badport eng 10.0.0.4 99999
EOF
    cat >"$cm_dir/bin/ssh" <<STUB
#!/bin/bash
echo "ssh \$*" >>"$cm_dir/calls"
echo "codeo 1.6.0"
STUB
    chmod +x "$cm_dir/bin/ssh"
    cm_run update --cli-only
    [[ "$cm_status" -eq 1 ]] || fail "exit $cm_status, want 1: $cm_err"
    local bad
    for bad in '2 (-badname)' '3 (badaddr)' '4 (badport)'; do
        grep -qxF "codeo: pool.conf line $bad: invalid, worker not updated" <<<"$cm_err" || fail "line $bad: $cm_err"
    done
    grep -qF -- "ssh -o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ForwardAgent=no -o ClearAllForwardings=yes -p 2222 -- eng@10.0.0.2 bash -lc 'export CODEO_NO_MAN_PAGE=1 GIT_OPTIONAL_LOCKS=0; d=\$HOME/.local/bin:$worker_dirs; c=\$(PATH=\$PATH:\$d; type -P codeo || true); PATH=\$d:\$PATH; export PATH; if [ -n \"\$c\" ]; then \"\$c\" --version; else (exit 127); fi'" "$cm_dir/calls" ||
        fail "hardened ssh call missing: $(grep '^ssh ' "$cm_dir/calls" || true)"
    if grep -qE '10\.0\.0\.[34]|ProxyCommand' "$cm_dir/calls"; then
        fail "invalid pool.conf entry reached ssh: $(grep '^ssh ' "$cm_dir/calls")"
    fi
}

t_update_unreadable_gh_with_running_home_container_syncs_plugin_and_clone() {
    agy_update_setup "$current" 1.0.13 1.0.14
    echo codeo-alice-2bd806c9-home >"$cm_dir/docker_out"
    printf '#!/bin/bash\nexit 1\n' >"$cm_dir/bin/gh"
    chmod +x "$cm_dir/bin/gh"
    mkdir -p "$cm_dir/clone/.devcontainer/scripts"
    printf '#!/bin/bash\necho "home-sync ran" >>"%s/calls"\necho "home: fast-forwarded main (aaa → bbb)"\n' "$cm_dir" >"$cm_dir/clone/.devcontainer/scripts/home-sync.sh"
    chmod +x "$cm_dir/clone/.devcontainer/scripts/home-sync.sh"
    CODEO_HOME_CLONE="$cm_dir/clone" cm_run update
    [[ "$cm_status" -eq 0 ]] || fail "exit $cm_status, want 0 (out: $cm_out / err: $cm_err)"
    grep -qF 'host agy plugin v1.0.13 → v1.0.14' <<<"$cm_out" || fail "host plugin did not update: $cm_out"
    grep -qxF 'home-sync ran' "$cm_dir/calls" || fail "CODEO_HOME_CLONE sync did not run"
    grep -qF 'codeo: note: home container was not synced: cannot tell who you are' <<<"$cm_err" || fail "missing note: $cm_err"
    ! grep -q '^docker exec .*home-sync\.sh$' "$cm_dir/calls" || fail "docker exec home-sync ran despite failed gh"
    # With CODEO_HOME_SYNC=off, no home container sync note is emitted.
    update_setup "$current-off"
    echo codeo-alice-2bd806c9-home >"$cm_dir/docker_out"
    printf '#!/bin/bash\nexit 1\n' >"$cm_dir/bin/gh"
    chmod +x "$cm_dir/bin/gh"
    CODEO_HOME_SYNC=off cm_run update --cli-only
    [[ "$cm_status" -eq 0 ]] || fail "off: exit $cm_status, want 0: $cm_err"
    ! grep -qF 'home container was not synced' <<<"$cm_err" || fail "off: unexpected note: $cm_err"
}

t_update_check_unreadable_gh_with_running_home_container() {
    # Something would change (new release 1.0.14): exits 100 despite failed gh and running home container.
    update_setup "$current-avail"
    update_codeo_body 1.0.14 >"$cm_dir/body_codeo"
    echo codeo-alice-2bd806c9-home >"$cm_dir/docker_out"
    printf '#!/bin/bash\nexit 1\n' >"$cm_dir/bin/gh"
    chmod +x "$cm_dir/bin/gh"
    cm_run update --check --cli-only
    [[ "$cm_status" -eq 100 ]] || fail "avail: exit $cm_status, want 100 (out: $cm_out / err: $cm_err)"
    # Nothing would change (all files and completions identical): exits 0 despite failed gh.
    check_setup
    echo codeo-alice-2bd806c9-home >"$cm_dir/docker_out"
    printf '#!/bin/bash\nexit 1\n' >"$cm_dir/bin/gh"
    chmod +x "$cm_dir/bin/gh"
    cm_run update --check --cli-only
    [[ "$cm_status" -eq 0 ]] || fail "same: exit $cm_status, want 0 (out: $cm_out / err: $cm_err)"
}

t_update_unusable_home_clone_prints_note() {
    update_setup "$current-missing"
    CODEO_HOME_CLONE="$cm_dir/does-not-exist" cm_run update --cli-only
    [[ "$cm_status" -eq 0 ]] || fail "missing: exit $cm_status, want 0: $cm_err"
    grep -qF "codeo: note: home checkout was not synced ($cm_dir/does-not-exist): directory does not exist" <<<"$cm_err" ||
        fail "missing: wrong note: $cm_err"
    update_setup "$current-nosync"
    mkdir -p "$cm_dir/empty-clone"
    CODEO_HOME_CLONE="$cm_dir/empty-clone" cm_run update --cli-only
    [[ "$cm_status" -eq 0 ]] || fail "nosync: exit $cm_status, want 0: $cm_err"
    grep -qF "codeo: note: home checkout was not synced ($cm_dir/empty-clone): no .devcontainer/scripts/home-sync.sh" <<<"$cm_err" ||
        fail "nosync: wrong note: $cm_err"
}

cases=(
    t_update_passes_the_agy_engine_to_the_home_container_sync
    t_update_drift_validates_pool_conf_and_hardens_ssh
    t_update_unreadable_gh_with_running_home_container_syncs_plugin_and_clone
    t_update_check_unreadable_gh_with_running_home_container
    t_update_unusable_home_clone_prints_note
    t_update_sync_plugin_refuses_unlisted_or_mismatched_install_sh
    t_update_syncs_host_plugin_and_honours_cli_only
    t_update_syncs_an_agy_only_install
    t_update_does_not_claim_an_agy_update_that_did_not_happen
    t_update_check_reports_a_stale_agy_plugin
    t_update_leaves_agy_alone_without_codeo
    t_update_syncs_a_stale_agy_beside_a_current_claude
    t_update_passes_engine_matching_stale_plugins
    t_update_quiet_on_agy_only_host_prints_nothing
    t_update_both_engines_claude_failure_still_updates_agy
    t_update_both_engines_agy_failure_reports_claude_updated
    t_update_both_engines_already_newest_cli_partial_failure
    t_update_both_engines_both_succeed
    t_update_skew_line_reads_the_agy_plugin_json
    t_update_syncs_home_clone_and_reports_worker_drift
    t_check_leaves_the_home_checkouts_index_alone
    t_check_reads_a_failed_git_status_as_not_clean
    t_check_takes_no_optional_lock_in_the_home_container
    t_update_through_symlink
    t_update_through_symlink_without_readlink_f
    t_update_through_relative_symlink_chain
    t_update_run_by_bare_name
    t_update_with_cdpath_set
    t_update_finishes_with_stdout_closed
    t_update_downloads_the_highest_release_tag
    t_update_version_flag_picks_a_release
    t_update_unknown_release_refused
    t_update_version_older_than_the_pool_keeps_the_installed_script
    t_update_version_rejected_token_then_public_404_skips_the_optional_script
    t_update_version_still_dies_for_another_missing_file
    t_update_unreadable_releases_refused
    t_update_release_lookup_uses_gtimeout_when_timeout_is_absent
    t_update_release_lookup_runs_without_a_timeout_binary
    t_update_release_lookup_prefers_timeout
    t_update_version_invalid_token_note_shown
    t_update_raw_url_is_the_whole_base
    t_update_adopted_project_follows_its_base_branch
    t_update_private_branch_mode_no_sums_is_silent
    t_update_private_branch_mode_rejected_token_no_sums_is_silent
    t_update_private_branch_mode_rejected_token_failed_retry_refuses
    t_update_adopted_project_ignores_its_own_tags
    t_update_adopted_project_version_flag_refused
    t_update_adopted_project_without_sums_is_silent
    t_update_current_host_installs_missing_completions
    t_update_rewrites_a_stale_completion
    t_update_usage_errors
    t_update_verifies_every_download
    t_update_checksum_mismatch_changes_nothing
    t_update_sums_missing_a_file_refused
    t_update_no_sums_is_one_note
    t_update_sums_fetch_failure_refuses
    t_update_raw_url_with_an_adopted_command_skips_the_sums
    t_update_adopted_project_sums_500_refuses
    t_update_raw_url_skips_the_sums
    t_update_sums_formats
    t_update_never_runs_the_projects_root_script
    t_update_shasum_fallback
    t_update_failure_at_any_mv_changes_nothing
    t_update_signal_during_swap_changes_nothing
    t_update_interrupt_inside_mv_changes_nothing
    t_update_rollback_failure_names_files
    t_update_rollback_failure_one_each
)

for current in "${cases[@]}"; do
    "$current"
done

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
