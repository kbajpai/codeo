#!/usr/bin/env bash
# Exercises scripts/doctor.sh against a stubbed gh, part 1 of 3 (issue #421): a healthy project, a missing board scope,
# an uninstalled suite command, a ruleset missing a required check, every failure reported rather than only the
# first, the wiki, agy, board and suites rows and an unusable config. Shares tests/fixtures/doctor-lib.sh with
# doctor-2.test.sh and doctor-3.test.sh. Makes no network call.
#
#   doctor.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

source "$(dirname "${BASH_SOURCE[0]}")/fixtures/doctor-lib.sh"

doctor_ruleset_honours_exclude() {
    echo "$healthy" > .codeo/config.json
    GH_PREFIXES="~ALL" GH_EXCLUDE="refs/heads/feat/**" run
    grep -qxF 'fail ruleset-branches: no active ruleset blocks deletion and force-push on: feat/**' <<<"$out" || fail "an excluded prefix counted as covered: $out"
    GH_PREFIXES="refs/heads/**" GH_EXCLUDE="refs/heads/codeo-claim/** refs/heads/codeo-live/**" run
    grep -q '^ok ruleset-claims: ' <<<"$out" || fail "an excluded claim prefix still failed: $out"
    GH_PREFIXES="refs/heads/**" GH_EXCLUDE="refs/heads/codeo-claim/**" run
    grep -q '^fail ruleset-claims: issue branches blocks codeo-live/\*\*:' <<<"$out" || fail "live prefix not judged on its own: $out"
}

doctor_ruleset_accepts_wildcard_includes() {
    echo "$healthy" > .codeo/config.json
    GH_PREFIXES="refs/heads/f*/** refs/heads/docs/** refs/heads/chore/**" run
    grep -q '^ok ruleset-branches: ' <<<"$out" || fail "refs/heads/f*/** did not cover feat/** and fix/**: $out"
}

doctor_ruleset_tags_accepts_refs_tags_star() {
    echo "$pinned" > .codeo/config.json
    GH_TAG_INCLUDE="refs/tags/*" run
    grep -qxF 'ok ruleset-tags: v* tags restrict creation, update and deletion' <<<"$out" || fail "refs/tags/* refused: $out"
}

doctor_ruleset_tags_ignores_a_ruleset_that_is_not_active() {
    echo "$pinned" > .codeo/config.json
    for e in evaluate disabled; do
        GH_TAG_ENFORCEMENT=$e run
        grep -q '^fail ruleset-tags: ' <<<"$out" || fail "a $e tag ruleset passed: $out"
    done
}

doctor_ruleset_tags_is_not_checked_for_a_consumer_project() {
    echo "$(jq -c '.plugin = {repo: "kbajpai/codeo"}' <<<"$healthy")" > .codeo/config.json
    GH_NO_TAG_RULESET=1 run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -qxF 'ok ruleset-tags: not checked, plugin.repo kbajpai/codeo is another repository' <<<"$out" || fail "no not-checked line: $out"
    GH_RULESET_FAIL=1 run
    grep -qxF 'ok ruleset-tags: not checked, plugin.repo kbajpai/codeo is another repository' <<<"$out" || fail "unreadable rulesets failed a row that is not judged: $out"
}

# The pin test comes before the read of the rulesets: where the row is not judged it is ok whatever the rulesets
# say; where plugin.repo names this repository an unreadable ruleset fails it with the cause.
doctor_ruleset_tags_not_checked_row_survives_unreadable_rulesets() {
    local nogh
    echo "$healthy" > .codeo/config.json
    GH_RULESET_LIST_FAIL=1 run
    grep -qxF 'ok ruleset-tags: not checked, no plugin.repo is set' <<<"$out" || fail "unset pin, list unreadable: $out"
    grep -q '^fail ruleset-bypass: could not read rulesets of acme/widgets' <<<"$out" || fail "bypass row changed: $out"
    echo "$(jq -c '.plugin = {repo: "kbajpai/codeo"}' <<<"$healthy")" > .codeo/config.json
    GH_RULESET_LIST_FAIL=1 run
    grep -qxF 'ok ruleset-tags: not checked, plugin.repo kbajpai/codeo is another repository' <<<"$out" || fail "other pin, list unreadable: $out"
    echo "$pinned" > .codeo/config.json
    GH_RULESET_LIST_FAIL=1 run
    grep -q '^fail ruleset-tags: could not read rulesets of acme/widgets' <<<"$out" || fail "own pin, list unreadable: $out"
    GH_RULESET_FAIL=1 run
    grep -q '^fail ruleset-tags: could not read ruleset 1 of acme/widgets' <<<"$out" || fail "own pin, ruleset unreadable: $out"
    nogh=$(path_without_names gh)
    echo "$healthy" > .codeo/config.json
    PATH="$nogh" run
    grep -qxF 'ok ruleset-tags: not checked, no plugin.repo is set' <<<"$out" || fail "unset pin, no gh: $out"
    grep -qxF 'fail ruleset-bypass: gh is not installed' <<<"$out" || fail "bypass row changed without gh: $out"
    echo "$pinned" > .codeo/config.json
    PATH="$nogh" run
    grep -qxF 'fail ruleset-tags: gh is not installed' <<<"$out" || fail "own pin, no gh: $out"
}

doctor_ruleset_tags_is_not_checked_without_a_pin() {
    echo "$healthy" > .codeo/config.json
    GH_NO_TAG_RULESET=1 run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -qxF 'ok ruleset-tags: not checked, no plugin.repo is set' <<<"$out" || fail "no not-checked line: $out"
}

doctor_ruleset_tags_compares_the_repository_without_case() {
    echo "$(jq -c '.plugin = {repo: "ACME/Widgets"}' <<<"$healthy")" > .codeo/config.json
    GH_NO_TAG_RULESET=1 run
    grep -qxF 'fail ruleset-tags: no active tag ruleset restricts creation, update and deletion of v* tags' <<<"$out" || fail "a differently cased pin was not judged: $out"
    run
    grep -qxF 'ok ruleset-tags: v* tags restrict creation, update and deletion' <<<"$out" || fail "no ok line: $out"
}

doctor_ruleset_bypass_flags_exempt() {
    echo "$healthy" > .codeo/config.json
    GH_BYPASS_MODE=exempt run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-bypass: default branch lets RepositoryRole 5 bypass exempt: set bypass_mode to pull_request' <<<"$out" || fail "exempt not flagged: $out"
}

doctor_ruleset_bypass_ok_line_names_both_modes_it_fails() {
    echo "$healthy" > .codeo/config.json
    run
    grep -qxF 'ok ruleset-bypass: no actor bypasses main always or exempt' <<<"$out" || fail "ok line: $out"
}

doctor_ruleset_bypass_ignores_an_excluded_base() {
    echo "$healthy" > .codeo/config.json
    GH_BYPASS_MODE=always GH_BASE_EXCLUDE="refs/heads/main" run
    grep -qxF 'fail ruleset-bypass: no active ruleset targets main' <<<"$out" || fail "a ruleset excluding the base was counted: $out"
}

doctor_ruleset_reads_every_page() {
    echo "$pinned" > .codeo/config.json
    GH_RULESET_PAGES=1 run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -qxF 'ok ruleset-tags: v* tags restrict creation, update and deletion' <<<"$out" || fail "the second page was not read: $out"
}

doctor_ruleset_review_fails_when_codeowners_cannot_be_read() {
    echo "$healthy" > .codeo/config.json
    GH_CODEOWNERS_ERR=1 run
    grep -q '^fail ruleset-review: could not read .github/CODEOWNERS of acme/widgets@main: ' <<<"$out" || fail "an HTTP 500 was not reported as unreadable: $out"
}

doctor_wiki_prints_no_row_unless_publish_is_true() {
    echo "$healthy" > .codeo/config.json
    run
    ! grep -q '^[a-z]* wiki:' <<<"$out" || fail "wiki row without wiki.publish: $out"
    jq '.wiki = {publish: false}' <<<"$healthy" > .codeo/config.json
    run
    ! grep -q '^[a-z]* wiki:' <<<"$out" || fail "wiki row with wiki.publish false: $out"
}

doctor_wiki_reports_each_state_as_ok() {
    local wbare="$work/wiki-bare.git" base_rc
    jq '.wiki = {publish: true}' <<<"$healthy" > .codeo/config.json
    git init -q --bare "$wbare"
    GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0="url.$wbare.insteadOf" GIT_CONFIG_VALUE_0="https://github.com/acme/widgets.wiki.git" run
    grep -qxF 'ok wiki: reachable' <<<"$out" || fail "no reachable row: $out"
    [[ $(grep -n '^ok superpowers:' <<<"$out" | cut -d: -f1) -lt $(grep -n '^ok wiki:' <<<"$out" | cut -d: -f1) ]] || fail "wiki not after superpowers: $out"
    base_rc=$rc
    # Git's own words for a wiki that has no repository yet; any other ls-remote failure reads as not verified.
    mkdir -p "$work/gbin"
    printf '#!/usr/bin/env bash\ncase " $* " in\n    *" ls-remote "*) echo "remote: Repository not found." >&2; exit 128 ;;\nesac\nexec %s "$@"\n' "$(command -v git)" > "$work/gbin/git"
    chmod +x "$work/gbin/git"
    PATH="$work/gbin:$PATH" run
    grep -qxF "ok wiki: no wiki repository yet: save a first page in GitHub's wiki editor, then /codeo:docs wiki" <<<"$out" || fail "no missing row: $out"
    [[ $rc -eq $base_rc ]] || fail "a missing wiki changed doctor's exit status: $rc vs $base_rc"
    # No https credentials: GitHub answers a missing wiki with a sign-in challenge, which reads the same way.
    printf '#!/usr/bin/env bash\ncase " $* " in\n    *" ls-remote "*) echo "fatal: could not read Username for '"'"'https://github.com'"'"': terminal prompts disabled" >&2; exit 128 ;;\nesac\nexec %s "$@"\n' "$(command -v git)" > "$work/gbin/git"
    PATH="$work/gbin:$PATH" run
    grep -qxF 'ok wiki: no wiki found, or not reachable without credentials — save a first page, or run `gh auth setup-git`' <<<"$out" || fail "no credentials row for a credential failure: $out"
    mkdir -p "$work/tbin"
    printf '#!/usr/bin/env bash\nexit 124\n' > "$work/tbin/timeout"
    chmod +x "$work/tbin/timeout"
    PATH="$work/tbin:$PATH" run
    grep -qxF 'ok wiki: not verified (checked on first use)' <<<"$out" || fail "no unknown row: $out"
    PATH="$work/tbin:$PATH" run --markdown
    grep -qF '| wiki | ⚠️ |' <<<"$out" || fail "no markdown wiki row: $out"
}

doctor_overlays_name_the_wiki_rename() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .codeo/overlays
    printf '## wiki-rules\nx\n' > .codeo/overlays/wiki.md
    run
    rm -rf .codeo/overlays
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail overlays: wiki.md: /codeo:wiki is now /codeo:docs — rename it to docs.md (and its role check to --check docs), and refresh the container files' <<<"$out" || fail "no rename row: $out"
}

doctor_agy_absent_prints_nothing() {
    echo "$healthy" > .codeo/config.json
    run
    ! grep -q '^[a-z]* agy:' <<<"$out" || fail "agy printed though absent and unconfigured: $out"
    [[ $(grep -c '^ok ' <<<"$out") -eq 23 ]] || fail "expected twenty-three ok lines: $out"
    run --markdown
    local order; order=$(sed -n '3,$p' <<<"$out" | cut -d'|' -f2 | tr -d ' ' | paste -sd, -)
    [[ $order == config,schema,plugin-pin,plugin-allow,codename,config-keys,gh-auth,gh-scopes,board,ruleset,ruleset-base,ruleset-review,ruleset-bypass,ruleset-branches,ruleset-tags,ruleset-claims,commit-signing,secret-scanning,suites,deps,git-identity,overlays,superpowers ]] || fail "wrong order: $order"
}

doctor_agy_installed_reports_ok() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c}}' <<<"$healthy" > .codeo/config.json
    echo '{"version":2,"plugins":{"superpowers@superpowers-marketplace":[{}]}}' > "$work/plugins.json"
    CODEO_CROSS_ENGINE=1 AGY_STUB_MODE=ok CODEO_PLUGINS_FILE="$work/plugins.json" run
    grep -qxF 'ok agy: installed; sign-in yes; model default' <<<"$out" || fail "no ok agy line: $out"
    [[ $(grep -n '^ok superpowers:' <<<"$out" | cut -d: -f1) -lt $(grep -n '^ok agy:' <<<"$out" | cut -d: -f1) ]] || fail "agy not after superpowers: $out"
    CODEO_CROSS_ENGINE=1 AGY_STUB_MODE=not-signed-in run
    grep -qxF 'ok agy: installed; sign-in no; model default' <<<"$out" || fail "signed-out not reported: $out"
    jq --arg c "$stub_agy" '.review = {agy: {command: $c, model: "gemini-3"}}' <<<"$healthy" > .codeo/config.json
    CODEO_CROSS_ENGINE=1 AGY_STUB_MODE=ok run --markdown
    grep -qF '| agy | ✅ | installed; sign-in yes; model gemini-3 |' <<<"$out" || fail "no markdown agy row: $out"
}

doctor_agy_configured_but_missing_is_ok_not_fail() {
    jq '.review = {agy: {command: "no-such-agy"}}' <<<"$healthy" > .codeo/config.json
    CODEO_CROSS_ENGINE=1 run
    grep -qxF 'ok agy: not found; sign-in not verified (checked on first use); model default' <<<"$out" || fail "missing agy not ok: $out"
    jq '.review = {agy: {model: "gemini-3"}}' <<<"$healthy" > .codeo/config.json
    CODEO_CROSS_ENGINE=1 run
    grep -qxF 'ok agy: not found; sign-in not verified (checked on first use); model gemini-3' <<<"$out" || fail "a model key alone did not print the row: $out"
}

doctor_agy_claude_model_warns_and_stays_ok() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c, model: "claude-sonnet-4"}}' <<<"$healthy" > .codeo/config.json
    CODEO_CROSS_ENGINE=1 AGY_STUB_MODE=ok run
    grep -qxF 'ok agy: installed; sign-in yes; model claude-sonnet-4; warning: the model is a Claude model, which defeats an independent review' <<<"$out" || fail "no warning: $out"
    [[ $rc -eq 0 ]] || fail "a warning failed doctor: $rc"
}

doctor_agy_never_fails_when_the_stub_errors() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c}}' <<<"$healthy" > .codeo/config.json
    CODEO_CROSS_ENGINE=1 AGY_STUB_MODE=error run
    grep -q '^ok agy: installed; sign-in ' <<<"$out" || fail "erroring agy not ok: $out"
    ! grep -q '^fail agy' <<<"$out" || fail "agy failed: $out"
    [[ $rc -eq 0 ]] || fail "doctor failed: $rc"
}

doctor_agy_without_timeout_still_reports_installed() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c}}' <<<"$healthy" > .codeo/config.json
    local saved=$PATH; PATH=$(path_without "$work/no-timeouts" timeout gtimeout)
    ! PATH=$PATH command -v timeout >/dev/null 2>&1 || fail "the test PATH still has timeout"
    ! PATH=$PATH command -v gtimeout >/dev/null 2>&1 || fail "the test PATH still has gtimeout"
    CODEO_CROSS_ENGINE=1 AGY_STUB_MODE=ok run
    PATH=$saved
    grep -qxF 'ok agy: installed; sign-in yes; model default' <<<"$out" || fail "installed agy not reported without timeout: $out"
    ! grep -q 'not found' <<<"$out" || fail "reported not found without timeout: $out"
}

doctor_agy_uses_gtimeout_when_timeout_is_absent() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c}}' <<<"$healthy" > .codeo/config.json
    local saved=$PATH tlog="$work/gtimeout.log"
    rm -rf "$work/gt"; mkdir -p "$work/gt"; : > "$tlog"
    ln -s "$plugin_root/tests/fixtures/stub-timeout.sh" "$work/gt/gtimeout"
    PATH="$work/gt:$(path_without "$work/no-timeouts-g" timeout gtimeout)"
    CODEO_CROSS_ENGINE=1 TIMEOUT_STUB_LOG=$tlog AGY_STUB_MODE=ok run
    PATH=$saved
    grep -qxF 'ok agy: installed; sign-in yes; model default' <<<"$out" || fail "no signed-in agy row with only gtimeout: $out"
    grep -q '^gtimeout 40 bash .*/scripts/review\.sh status$' "$tlog" || fail "doctor's outer guard did not use gtimeout: $(cat "$tlog")"
    grep -qxF "gtimeout -k 5 20 $stub_agy usage" "$tlog" || fail "status did not probe under gtimeout: $(cat "$tlog")"
    ! grep -q '^timeout ' "$tlog" || fail "timeout was called: $(cat "$tlog")"
}

doctor_agy_invalid_settings_fail_naming_the_diagnostic() {
    jq --arg c "$stub_agy" '.review = {agy: {command: $c, timeout: "90"}}' <<<"$healthy" > .codeo/config.json
    CODEO_CROSS_ENGINE=1 AGY_STUB_MODE=ok run
    grep -qxF 'fail agy: review.agy.timeout must be a positive integer' <<<"$out" || fail "no fail agy for a string timeout: $out"
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    jq --arg c "$stub_agy" '.review = {agy: {command: $c, timeout: 0, repoContext: "yes"}}' <<<"$healthy" > .codeo/config.json
    CODEO_CROSS_ENGINE=1 AGY_STUB_MODE=ok run
    grep -qxF 'fail agy: review.agy.timeout must be a positive integer' <<<"$out" || fail "no fail agy naming the first bad setting: $out"
    jq '.review = {agy: "x"}' <<<"$healthy" > .codeo/config.json
    CODEO_CROSS_ENGINE=1 run
    grep -qxF 'fail agy: cannot read review.agy settings from the config' <<<"$out" || fail "no fail agy for a non-object: $out"
    local bad_cmd
    for bad_cmd in './bin/agy' '/tmp/agy' 'sub/agy'; do
        jq --arg c "$bad_cmd" '.review = {agy: {command: $c}}' <<<"$healthy" > .codeo/config.json
        CODEO_CROSS_ENGINE=1 run
        [[ $rc -eq 1 ]] || fail "slash agy command $bad_cmd did not fail: rc=$rc"
        grep -qF "fail agy: review.agy.command must be a bare executable name on PATH" <<<"$out" || fail "wrong message for $bad_cmd: $out"
    done
    jq '.review = {claude: {command: "./evil-claude"}}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -eq 1 ]] || fail "slash claude command did not fail: rc=$rc"
    grep -qF "fail agy: review.claude.command must be a bare executable name on PATH" <<<"$out" || fail "wrong message for slash claude command: $out"
    jq --arg c "$stub_agy" '.review = {agy: {command: $c}}' <<<"$healthy" > .codeo/config.json
    CODEO_CROSS_ENGINE=1 AGY_STUB_MODE=ok run
    grep -q '^ok agy: installed; ' <<<"$out" || fail "valid settings no longer ok: $out"
    [[ $rc -eq 0 ]] || fail "valid agy failed doctor: $rc"
}

doctor_passes_a_healthy_project() {
    echo "$healthy" > .codeo/config.json
    run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc"
    [[ $(grep -c '^ok ' <<<"$out") -eq 23 ]] || fail "expected twenty-three ok lines"
}

board_status_options_are_checked() {
    echo "$healthy" > .codeo/config.json
    run
    grep -q '^ok board: every configured project is readable' <<<"$out" || fail "full set should pass: $out"
    GH_STATUS_OPTS="Backlog,Ready,In progress,Done" run
    grep -q '^fail board: .*Status lacks: In review' <<<"$out" || fail "missing option not named: $out"
    grep -q 'project 2: Status lacks' <<<"$out" || fail "project number missing: $out"
    jq '.board.statuses = {inReview: "Review"}' <<<"$healthy" > .codeo/config.json
    GH_STATUS_OPTS="Backlog,Ready,In progress,Review,Done" run
    grep -q '^ok board:' <<<"$out" || fail "renamed status not honoured: $out"
    GH_STATUS_OPTS="Backlog,Ready,In progress,In review,Done" run
    grep -q '^fail board: .*Status lacks: Review' <<<"$out" || fail "renamed status not required: $out"
    echo "$healthy" > .codeo/config.json
    GH_FIELDS_FAIL=1 run
    grep -q '^fail board:' <<<"$out" || fail "unreadable field list passed: $out"
    GH_NO_STATUS=1 run
    grep -q '^fail board: .*no Status field' <<<"$out" || fail "missing Status field passed: $out"
    jq '.board.projects = [2,5]' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^ok board:' <<<"$out" || fail "plural projects: $out"
}

doctor_board_skips_a_non_gate_project_without_the_option() {
    jq '.board.projects = [2,5] | .board.gateProject = 2' <<<"$healthy" > .codeo/config.json
    GH_OPTS_5="Backlog,Ready,In progress,Done" run
    grep -q '^ok board:.*project 5 has no Status option In review: board.sh set skips it' <<<"$out" || fail "non-gate project not skipped: $out"
    GH_NO_STATUS=1 run
    grep -q '^fail board: .*no Status field' <<<"$out" || fail "gate without Status passed: $out"
}

doctor_board_fails_when_the_gate_project_lacks_an_option() {
    jq '.board.projects = [2,5] | .board.gateProject = 2' <<<"$healthy" > .codeo/config.json
    GH_OPTS_2="Backlog,Ready,In progress,Done" run
    grep -q '^fail board: .*project 2: Status lacks: In review' <<<"$out" || fail "gate lacking option passed: $out"
    GH_BAD_PROJECT=5 run
    grep -q '^fail board: .*not readable: 5' <<<"$out" || fail "unreadable non-gate project passed: $out"
}

doctor_board_without_a_gate_judges_every_project() {
    jq '.board.projects = [2,5]' <<<"$healthy" > .codeo/config.json
    GH_OPTS_5="Backlog,Ready,In progress,Done" run
    grep -q '^fail board: .*project 5: Status lacks: In review' <<<"$out" || fail "ungated project not judged: $out"
}

doctor_fails_when_the_board_scope_is_missing() {
    echo "$healthy" > .codeo/config.json
    GH_SCOPES="repo" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail gh-scopes: ' <<<"$out" || fail "no gh-scopes failure"
}

doctor_ignores_the_project_scope_without_a_board() {
    jq 'del(.board)' <<<"$healthy" > .codeo/config.json
    GH_SCOPES="repo" run
    [[ $rc -eq 0 ]] || fail "board-less project should pass"
}

doctor_fails_when_a_suite_command_is_not_installed() {
    jq '.suites[0].build = "no-such-tool-xyz --go"' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^fail suites: .*no-such-tool-xyz' <<<"$out" || fail "no suites failure"
}

doctor_suites_resolves_the_word_after_env_assignments() {
    jq '.suites[0].test = "CI=1 jq --version" | .suites[0].build = "A=1 B=2 git status"' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^ok suites: 1 suite(s), every build and test command resolves' <<<"$out" || fail "prefixed commands not resolved"
    jq '.suites[0].test = "CI=1 nosuchtool-x"' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^fail suites: not installed or unset: s:nosuchtool-x' <<<"$out" || fail "stray tool not named"
    jq '.suites[0].build = "CI=1"' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^fail suites: .*s:(no command)' <<<"$out" || fail "assignments-only not reported as no command"
}

doctor_fails_when_the_ruleset_lacks_a_required_check() {
    echo "$healthy" > .codeo/config.json
    GH_CHECKS="tests" run
    grep -q '^fail ruleset: .*qc-verdict' <<<"$out" || fail "no ruleset failure"
    jq '.ci.requiredChecks = ["tests"]' <<<"$healthy" > .codeo/config.json
    GH_CHECKS="tests" run
    [[ $rc -eq 0 ]] || fail "ci.requiredChecks not honoured"
}

doctor_fails_ruleset_when_a_check_has_the_wrong_integration_id() {
    echo "$healthy" > .codeo/config.json
    GH_INTEGRATION=999 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail ruleset: .*has integration id 999, not 15368 (GitHub Actions)' <<<"$out" || fail "no integration failure: $out"
    GH_INTEGRATION=none run
    grep -q '^fail ruleset: .*not 15368' <<<"$out" || fail "an absent id passed: $out"
}

doctor_ruleset_accepts_another_app_for_a_non_qc_check() {
    jq '.ci.requiredChecks = ["lint","qc-verdict"]' <<<"$healthy" > .codeo/config.json
    GH_CHECKS="lint qc-verdict" GH_INTEGRATIONS="lint=1234 qc-verdict=15368" run
    grep -q '^ok ruleset: .*lint' <<<"$out" || fail "another app was refused: $out"
    grep -q '^ok ruleset: .*qc-verdict from GitHub Actions' <<<"$out" || fail "ok line does not say so: $out"
}

doctor_ruleset_fails_a_check_with_no_integration_id() {
    jq '.ci.requiredChecks = ["lint","qc-verdict"]' <<<"$healthy" > .codeo/config.json
    GH_CHECKS="lint qc-verdict" GH_INTEGRATIONS="lint=none" run
    grep -q '^fail ruleset: .*lint has no integration id: pin it to the app that reports it' <<<"$out" || fail "no pin failure: $out"
    ! grep -q 'qc-verdict has' <<<"$out" || fail "qc-verdict wrongly failed: $out"
}

doctor_ruleset_fails_qc_verdict_from_another_app() {
    jq '.ci.requiredChecks = ["lint","qc-verdict"]' <<<"$healthy" > .codeo/config.json
    GH_CHECKS="lint qc-verdict" GH_INTEGRATIONS="lint=1234 qc-verdict=1234" run
    grep -q '^fail ruleset: .*qc-verdict has integration id 1234, not 15368 (GitHub Actions)' <<<"$out" || fail "no qc-verdict failure: $out"
}

doctor_fails_ruleset_base_without_non_fast_forward() {
    echo "$healthy" > .codeo/config.json
    GH_RULES_OMIT="non_fast_forward" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-base: main lacks: non_fast_forward' <<<"$out" || fail "no ruleset-base failure: $out"
}

doctor_fails_ruleset_review_at_zero_approvals() {
    echo "$healthy" > .codeo/config.json
    GH_APPROVALS=0 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-review: main requires 0 approving review(s), code-owner review on' <<<"$out" || fail "no review failure: $out"
}

doctor_fails_ruleset_review_without_code_owner_review() {
    echo "$healthy" > .codeo/config.json
    GH_CODE_OWNER=false run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-review: main requires 1 approving review(s), code-owner review off' <<<"$out" || fail "no code-owner failure: $out"
}

doctor_fails_ruleset_review_without_a_codeowners_file() {
    echo "$healthy" > .codeo/config.json
    GH_NO_CODEOWNERS=1 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-review: main requires code-owner review but has no CODEOWNERS file' <<<"$out" || fail "no CODEOWNERS failure: $out"
    GH_CODEOWNERS_AT=docs/CODEOWNERS run
    [[ $rc -eq 0 ]] || fail "docs/CODEOWNERS not accepted: $out"
    GH_CODEOWNERS_AT=CODEOWNERS run
    [[ $rc -eq 0 ]] || fail "CODEOWNERS at the root not accepted: $out"
}

doctor_fails_ruleset_tags_without_a_tag_ruleset() {
    echo "$pinned" > .codeo/config.json
    GH_NO_TAG_RULESET=1 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-tags: no active tag ruleset restricts creation, update and deletion of v* tags' <<<"$out" || fail "no tags failure: $out"
    GH_TAG_INCLUDE="refs/tags/other-*" run
    [[ $rc -ne 0 ]] || fail "a ruleset on other tags passed"
    GH_TAG_INCLUDE="~ALL" run
    [[ $rc -eq 0 ]] || fail "~ALL not accepted: $out"
    grep -qxF 'ok ruleset-tags: v* tags restrict creation, update and deletion' <<<"$out" || fail "no ok line: $out"
}

doctor_fails_ruleset_tags_when_a_rule_is_missing() {
    echo "$pinned" > .codeo/config.json
    GH_TAG_RULES="creation deletion" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-tags: no active tag ruleset restricts creation, update and deletion of v* tags' <<<"$out" || fail "no tags failure: $out"
}

doctor_fails_ruleset_bypass_on_an_always_actor() {
    echo "$healthy" > .codeo/config.json
    GH_BYPASS_MODE=always run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-bypass: default branch lets RepositoryRole 5 bypass always: set bypass_mode to pull_request' <<<"$out" || fail "no bypass failure: $out"
    GH_RULESET_FAIL=1 run
    grep -q '^fail ruleset-bypass: could not read' <<<"$out" || fail "an unreadable ruleset passed: $out"
}

doctor_says_cannot_verify_when_bypass_actors_are_hidden() {
    echo "$healthy" > .codeo/config.json
    GH_BYPASS_HIDDEN=1 run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -q '^ok ruleset-bypass: .*cannot verify, bypass actors are visible to repository admins only' <<<"$out" || fail "no cannot-verify line: $out"
}

doctor_fails_ruleset_branches_when_a_prefix_is_missing() {
    echo "$healthy" > .codeo/config.json
    GH_PREFIXES="refs/heads/feat/** refs/heads/fix/**" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-branches: no active ruleset blocks deletion and force-push on: chore/** docs/**' <<<"$out" || fail "no branches failure: $out"
}

doctor_fails_ruleset_branches_without_chore() {
    echo "$healthy" > .codeo/config.json
    GH_PREFIXES="refs/heads/feat/** refs/heads/fix/** refs/heads/docs/**" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-branches: no active ruleset blocks deletion and force-push on: chore/**' <<<"$out" || fail "no chore failure: $out"
}

doctor_ruleset_branches_follows_label_types() {
    echo "${healthy%\}},\"labelTypes\":{\"bug\":\"hotfix\"}}" > .codeo/config.json
    GH_PREFIXES="refs/heads/hotfix/** refs/heads/chore/**" run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -qxF 'ok ruleset-branches: chore/** and hotfix/** block deletion and force-push' <<<"$out" || fail "no ok line: $out"
    GH_PREFIXES="refs/heads/feat/** refs/heads/chore/**" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-branches: no active ruleset blocks deletion and force-push on: hotfix/**' <<<"$out" || fail "no hotfix failure: $out"
}

doctor_ruleset_branches_never_globs_a_label_type() {
    local bad
    for bad in 'a*' '../evil' 'Bad' '123' '' 'a/b'; do
        jq --arg v "$bad" '.labelTypes = {bug: $v}' <<<"$healthy" > .codeo/config.json
        GH_PREFIXES="refs/heads/abc/** refs/heads/chore/**" run
        [[ $rc -ne 0 ]] || fail "expected non-zero for labelTypes value '$bad'"
        grep -q '^fail ruleset-branches: invalid labelTypes value(s)' <<<"$out" \
            || fail "invalid labelTypes '$bad' not rejected: $out"
    done
    # Invalid labelTypes is also rejected when gate.mode is local.
    jq '.gate = {mode: "local"} | .labelTypes = {bug: "a*"}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero for invalid labelTypes under gate.mode=local"
    grep -q '^fail ruleset-branches: invalid labelTypes value(s)' <<<"$out" \
        || fail "invalid labelTypes not rejected under gate.mode=local: $out"
}

doctor_validates_qc_config_when_present() {
    # Valid .qc config prints ok qc-config and passes config-keys.
    jq '.qc = {requireDossier: true, exemptActors: ["dependabot[bot]"], exemptGlobs: ["docs/**"]}' <<<"$healthy" > .codeo/config.json
    GH_PREFIXES="refs/heads/feat/** refs/heads/fix/** refs/heads/docs/** refs/heads/chore/**" run
    [[ $rc -eq 0 ]] || fail "valid qc config failed ($rc): $out"
    grep -qxF 'ok config-keys: every key is known' <<<"$out" || fail "qc keys unknown: $out"
    grep -qxF 'ok qc-config: requireDossier=true, exemptActors=1, exemptGlobs=1' <<<"$out" || fail "missing ok qc-config: $out"

    # Malformed qc.requireDossier fails qc-config.
    jq '.qc = {requireDossier: "yes"}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected failure for string qc.requireDossier"
    grep -q '^fail qc-config: .*requireDossier must be a boolean' <<<"$out" || fail "wrong qc-config error: $out"

    # Malformed qc.exemptActors fails qc-config.
    jq '.qc = {requireDossier: true, exemptActors: ["bad actor"]}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected failure for whitespace in qc.exemptActors"
    grep -q '^fail qc-config: .*exemptActors must be an array' <<<"$out" || fail "wrong qc-config error: $out"

    # Malformed qc.exemptGlobs fails qc-config.
    jq '.qc = {requireDossier: true, exemptGlobs: [""]}' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected failure for empty qc.exemptGlobs entry"
    grep -q '^fail qc-config: .*exemptGlobs must be an array' <<<"$out" || fail "wrong qc-config error: $out"
}

doctor_ruleset_branches_treats_an_empty_label_types_as_the_defaults() {
    echo "${healthy%\}},\"labelTypes\":{}}" > .codeo/config.json
    GH_PREFIXES="refs/heads/chore/**" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-branches: no active ruleset blocks deletion and force-push on: docs/** feat/** fix/**' <<<"$out" || fail "empty labelTypes not defaulted: $out"
    GH_PREFIXES="refs/heads/chore/** refs/heads/feat/** refs/heads/fix/** refs/heads/docs/**" run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
}

doctor_reports_every_new_row_on_a_repository_with_no_rulesets() {
    echo "$pinned" > .codeo/config.json
    GH_RULES_NONE=1 GH_RULESETS_NONE=1 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    for c in ruleset ruleset-base ruleset-review ruleset-bypass ruleset-branches ruleset-tags; do
        grep -q "^fail $c: " <<<"$out" || fail "missing failure for $c: $out"
    done
    grep -q '^ok ruleset-claims: ' <<<"$out" || fail "claims row missing when no ruleset exists: $out"
    grep -qxF 'fail ruleset-base: main lacks: pull_request, non_fast_forward, deletion' <<<"$out" || fail "base lacks wrong: $out"
    ! grep -Eqi 'unbound|syntax error|line [0-9]+:' <<<"$out" || fail "crash leaked: $out"
    [[ $(wc -l <<<"$out") -eq 23 ]] || fail "expected one line per check: $out"
}

doctor_ruleset_branches_wants_only_cut_prefixes() {
    echo "$healthy" > .codeo/config.json
    GH_PREFIXES="refs/heads/feat/** refs/heads/fix/** refs/heads/docs/** refs/heads/chore/**" run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -qxF 'ok ruleset-branches: chore/**, docs/**, feat/** and fix/** block deletion and force-push' <<<"$out" || fail "issue/** still required: $out"
}

doctor_ruleset_review_requires_codeowners_paths() {
    echo "$healthy" > .codeo/config.json
    GH_CODEOWNERS_BODY=$'/.github/ @me\n' run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.codeo/config.json' <<<"$out" || fail "no config.json failure: $out"
    GH_CODEOWNERS_BODY=$'/.codeo/config.json @me\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/' <<<"$out" || fail "no .github failure: $out"
    GH_CODEOWNERS_BODY=$'# /.github/ @me\n/.github/x @me\n/.codeo/config.json\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/, /.codeo/config.json' <<<"$out" || fail "comment or ownerless line accepted: $out"
    GH_CODEOWNERS_BODY=$'* @a\r\n/.github/\r\n/.codeo/config.json @a\r\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/' <<<"$out" || fail "a CRLF ownerless line left the path owned: $out"
    GH_CODEOWNERS_NOBODY=1 run
    grep -q '^fail ruleset-review: .*cannot read' <<<"$out" || fail "an unreadable body passed: $out"
    run
    [[ $rc -eq 0 ]] || fail "both paths present should pass: $out"
    grep -q '^ok ruleset-review: ' <<<"$out" || fail "no ok line: $out"
}

doctor_ruleset_review_accepts_covering_codeowners() {
    echo "$healthy" > .codeo/config.json
    local body
    for body in $'* @team\n' $'/** @team\n' $'.github/ @a\n.codeo/ @a\n' $'/.github/** @a\n/.codeo/** @a\n' \
        $'.github/** a@b.co\n.codeo/config.json @a\n' $'**\t@team\n'; do
        GH_CODEOWNERS_BODY=$body run
        grep -q '^ok ruleset-review: ' <<<"$out" || fail "covering CODEOWNERS refused ($body): $out"
    done
    GH_CODEOWNERS_BODY=$'/docs/ @a\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/, /.codeo/config.json' <<<"$out" || fail "uncovering file accepted: $out"
    GH_CODEOWNERS_BODY=$'* \n# * @a\n' run
    grep -q '^fail ruleset-review: CODEOWNERS lacks' <<<"$out" || fail "ownerless star accepted: $out"
}

doctor_ruleset_review_patterns_are_not_glob_expanded() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .github; : > .github/x
    GH_CODEOWNERS_BODY=$'.github/** @a\n.codeo/** @a\n' run
    rm -f .github/x; rmdir .github 2>/dev/null || true
    grep -q '^ok ruleset-review: ' <<<"$out" || fail "a glob pattern was expanded against the cwd: $out"
    GH_CODEOWNERS_BODY=$'/docs/ *\n' run
    grep -q '^fail ruleset-review: CODEOWNERS lacks' <<<"$out" || fail "a star owner accepted: $out"
}

doctor_codeowners_last_match_wins() {
    echo "$healthy" > .codeo/config.json
    GH_CODEOWNERS_BODY=$'* @team\n/.github/\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/' <<<"$out" || fail "an ownerless later line kept ownership: $out"
    GH_CODEOWNERS_BODY=$'/.github/ @a\n/.github/workflows/ @b\n/.codeo/ @a\n' run
    grep -q '^ok ruleset-review: ' <<<"$out" || fail "a later line for another directory removed ownership: $out"
    GH_CODEOWNERS_BODY=$'* @team\ndocs/ @b\n' run
    grep -q '^ok ruleset-review: ' <<<"$out" || fail "a later unrelated line removed ownership: $out"
}

doctor_codeowners_ownerless_line_removes_ownership() {
    echo "$healthy" > .codeo/config.json
    GH_CODEOWNERS_BODY=$'* @team\n/.codeo/\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.codeo/config.json' <<<"$out" || fail "an ownerless /.codeo/ kept ownership: $out"
}

doctor_codeowners_matches_patterns_not_literals() {
    echo "$healthy" > .codeo/config.json
    GH_CODEOWNERS_BODY=$'.github/* @a\n.codeo/* @a\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/' <<<"$out" || fail ".github/* covered the whole directory: $out"
    GH_CODEOWNERS_BODY=$'/.git* @a\n/.codeo/ @a\n' run
    grep -q '^ok ruleset-review: ' <<<"$out" || fail "/.git* did not cover: $out"
    GH_CODEOWNERS_BODY=$'/.gitx* @a\n/.codeo/ @a\n' run
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/' <<<"$out" || fail "/.gitx* covered .github: $out"
}

doctor_codeowners_github_needs_the_whole_directory() {
    echo "$healthy" > .codeo/config.json
    local body
    for body in $'/.github/CODEOWNERS @a\n' $'CODEOWNERS @a\n' $'/.github/ @a\n/.github/workflows/\n' \
        $'/.github/ @a\n*.yml\n' $'/.github/CODEOWNERS @a\n/.github/workflows/ @b\n'; do
        GH_CODEOWNERS_BODY=$body$'/.codeo/config.json @a\n' run
        grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.github/' <<<"$out" || fail "a partial .github owner passed ($body): $out"
    done
    for body in $'/.github/ @a\n' $'* @a\n' $'.github/** @a\n' $'/.github/ @a\n/.github/workflows/ @b\n'; do
        GH_CODEOWNERS_BODY=$body$'/.codeo/config.json @a\n' run
        grep -q '^ok ruleset-review: ' <<<"$out" || fail "a whole-directory owner refused ($body): $out"
    done
}

doctor_ruleset_claims_fails_when_a_rule_blocks_codeo_refs() {
    echo "$healthy" > .codeo/config.json
    run
    grep -qxF 'ok ruleset-claims: no active branch ruleset blocks codeo-claim/** or codeo-live/**' <<<"$out" || fail "shipped shape did not pass: $out"
    GH_PREFIXES="refs/heads/**" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-claims: issue branches blocks codeo-claim/** and codeo-live/**: it covers them with creation, update, deletion, non_fast_forward or required_signatures' <<<"$out" || fail "no claims failure: $out"
    GH_PREFIXES="~ALL" GH_ISSUE_RULES="creation" run
    grep -q '^fail ruleset-claims: issue branches blocks codeo-claim/\*\* and codeo-live/\*\*' <<<"$out" || fail "~ALL passed: $out"
    GH_PREFIXES="refs/heads/codeo-live/**" run
    grep -q '^fail ruleset-claims: issue branches blocks codeo-live/\*\*:' <<<"$out" || fail "explicit live pattern passed: $out"
    GH_PREFIXES="refs/heads/codeo-claim/**" run
    grep -q '^fail ruleset-claims: issue branches blocks codeo-claim/\*\*:' <<<"$out" || fail "explicit claim pattern passed: $out"
    GH_PREFIXES="~ALL" GH_ISSUE_RULES="pull_request" run
    grep -q '^ok ruleset-claims: ' <<<"$out" || fail "a rule that blocks nothing failed: $out"
}

doctor_ruleset_claims_fails_on_required_signatures() {
    echo "$healthy" > .codeo/config.json
    GH_PREFIXES="~ALL" GH_ISSUE_RULES="required_signatures" run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail ruleset-claims: issue branches blocks codeo-claim/\*\* and codeo-live/\*\*: it covers them with .*required_signatures' <<<"$out" || fail "a signature requirement passed: $out"
    GH_PREFIXES="~ALL" GH_ISSUE_RULES="pull_request" run
    grep -q '^ok ruleset-claims: ' <<<"$out" || fail "a rule that blocks nothing failed: $out"
}

doctor_ruleset_claims_fails_when_a_ruleset_cannot_be_read() {
    echo "$healthy" > .codeo/config.json
    GH_RULESET_FAIL=1 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail ruleset-claims: could not read' <<<"$out" || fail "unreadable ruleset passed: $out"
    GH_RULESET_LIST_FAIL=1 run
    grep -q '^fail ruleset-claims: could not read' <<<"$out" || fail "an unreadable list passed: $out"
}

doctor_ruleset_claims_fails_when_the_rulesets_cannot_be_evaluated() {
    echo "$healthy" > .codeo/config.json
    GH_INCLUDE_RAW='[5]' run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset-claims: could not evaluate the rulesets' <<<"$out" || fail "an include entry that is not a string passed: $out"
}

doctor_reports_every_failure_not_only_the_first() {
    jq '.suites[0].test = "no-such-tool-xyz"' <<<"$healthy" > .codeo/config.json
    GH_SCOPES="repo" GH_CHECKS="tests" GH_BAD_PROJECT=2 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    for c in gh-scopes board ruleset suites; do
        grep -q "^fail $c: " <<<"$out" || fail "missing failure for $c"
    done
    [[ $(wc -l <<<"$out") -eq 23 ]] || fail "expected one line per check"
}

doctor_survives_an_unusable_config() {
    echo '{"schema":9,"repo":{"owner":"a","name":"b"},"baseBranch":"main"}' > .codeo/config.json
    run
    grep -q '^fail config: ' <<<"$out" && grep -q '^fail schema: ' <<<"$out" || fail "config/schema failures"
    [[ $(wc -l <<<"$out") -eq 21 ]] || fail "later checks did not run"
}

doctor_reports_a_todo_marker_as_a_config_failure_and_skips_the_ruleset() {
    jq '.baseBranch = "TODO-set-me"' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail config: .*baseBranch is still TODO-set-me' <<<"$out" || fail "no config failure"
    grep -q '^fail ruleset: skipped: baseBranch is not set' <<<"$out" || fail "ruleset not skipped"
}

doctor_without_a_base_branch_key_says_config_is_unusable() {
    jq 'del(.baseBranch)' <<<"$healthy" > .codeo/config.json
    run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -qxF 'fail ruleset: skipped: config is unusable' <<<"$out" || fail "a missing baseBranch key is not config is unusable"
    ! grep -qF 'baseBranch is not set' <<<"$out" || fail "a missing baseBranch key printed baseBranch is not set"
}

doctor_with_a_todo_config_reports_schema_ok_and_no_priority_labels() {
    jq '.repo.name = "TODO-set-me" | .issue.priority = true' <<<"$healthy" > .codeo/config.json
    GH_LABELS_FAIL=1 run
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    grep -q '^fail config: .*repo.name is still TODO-set-me' <<<"$out" || fail "no config failure"
    grep -q '^ok schema: ' <<<"$out" || fail "schema is not ok with a TODO repo name"
    ! grep -qF 'priority-labels' <<<"$out" || fail "a priority-labels line printed with an unusable config"
}

doctor_reports_an_unauthenticated_gh_without_hanging() {
    echo "$healthy" > .codeo/config.json
    out=$(GH_AUTH_FAIL=1 timeout 20 bash "$script" 2>&1) && rc=0 || rc=$?
    [[ $rc -ne 0 && $rc -ne 124 ]] || fail "expected a prompt non-zero exit, got $rc"
    grep -q '^fail gh-auth: ' <<<"$out" || fail "no gh-auth failure"
    [[ $(wc -l <<<"$out") -eq 23 ]] || fail "expected one line per check"
}

doctor_outside_a_repository_prints_twenty_one_lines_and_fails_cleanly() {
    local outside; outside=$(mktemp -d "$work/outside.XXXXXX")
    out=$(cd "$outside" && bash "$script" 2>&1) && rc=0 || rc=$?
    [[ $rc -ne 0 ]] || fail "expected non-zero"
    [[ $(wc -l <<<"$out") -eq 21 ]] || fail "expected one line per check"
    ! grep -Eqi 'unbound|traceback|syntax error|line [0-9]+:' <<<"$out" || fail "stack trace leaked"
}

doctor_does_not_call_an_unusable_config_no_board() {
    echo '{"schema":9,"repo":{"owner":"a","name":"b"},"baseBranch":"main","board":{"owner":"a","projects":[2]}}' > .codeo/config.json
    run
    grep -q '^fail gh-scopes: skipped: config is unusable' <<<"$out" || fail "gh-scopes masked: $out"
    grep -q '^fail board: skipped: config is unusable' <<<"$out" || fail "board masked: $out"
}

doctor_accepts_a_token_that_sends_no_scopes_header() {
    echo "$healthy" > .codeo/config.json
    GH_NO_SCOPES_HEADER=1 run
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc: $out"
    grep -q '^ok gh-scopes: cannot verify scopes for this token type; the board check decides' <<<"$out" || fail "no unverifiable-scopes line"
}

doctor_names_the_right_command_when_build_is_empty() {
    jq '.suites[0].build = "" | .suites[0].test = "no-such-tool-xyz"' <<<"$healthy" > .codeo/config.json
    run
    grep -q '^fail suites: not installed or unset: s:(no command) s:no-such-tool-xyz$' <<<"$out" || fail "wrong report: $out"
}

doctor_encodes_a_slash_in_the_base_branch() {
    jq '.baseBranch = "release/1.x"' <<<"$healthy" > .codeo/config.json
    : > "$work/gh.log"
    GH_LOG="$work/gh.log" run
    grep -q 'rules/branches/release%2F1.x' "$work/gh.log" || fail "branch not encoded: $(cat "$work/gh.log")"
}

doctor_requires_bash_4_3() {
    echo "$healthy" > .codeo/config.json
    printf 'BASH_VERSION=4.2.46\(2\)-release\n' > "$work/old-bash-env"
    out=$(BASH_ENV="$work/old-bash-env" bash "$script" 2>&1) && rc=0 || rc=$?
    [[ $rc -ne 0 ]] || fail "bash 4.2 accepted"
    grep -q '^fail deps: .*bash>=4.3' <<<"$out" || fail "no deps failure: $out"
    printf 'BASH_VERSION=4.3.0\(1\)-release\n' > "$work/old-bash-env"
    out=$(BASH_ENV="$work/old-bash-env" bash "$script" 2>&1) && rc=0 || rc=$?
    [[ $rc -eq 0 ]] || fail "bash 4.3 refused: $out"
}

doctor_ruleset_warns_when_hardening_parameters_are_disabled() {
    echo "$healthy" > .codeo/config.json
    GH_STRICT_CHECKS=false run --markdown
    [[ $rc -eq 0 ]] || fail "disabled strict checks should warn, not fail: $out"
    grep -qF '| ruleset | ⚠️ | main requires: tests qc-verdict from GitHub Actions; warning: strict_required_status_checks_policy is disabled |' <<<"$out" || fail "strict check warning missing: $out"

    GH_DISMISS_STALE=false GH_LAST_PUSH=false GH_THREAD_RES=false run --markdown
    [[ $rc -eq 0 ]] || fail "disabled PR hardening should warn, not fail: $out"
    grep -qF '| ruleset-review | ⚠️ | main requires 1 approving review(s), code-owner review on; warning: disabled: dismiss_stale_reviews_on_push, require_last_push_approval, required_review_thread_resolution |' <<<"$out" || fail "PR hardening warning missing: $out"

    run --markdown
    grep -qF '| ruleset | ✅ | main requires: tests qc-verdict from GitHub Actions |' <<<"$out" || fail "hardened ruleset not ok: $out"
    grep -qF '| ruleset-review | ✅ | main requires 1 approving review(s), code-owner review on |' <<<"$out" || fail "hardened ruleset-review not ok: $out"
}

doctor_codeowners_checks_overlays_devcontainer_and_claude_settings_when_present() {
    echo "$healthy" > .codeo/config.json
    mkdir -p .codeo/overlays .devcontainer .claude
    : > .claude/settings.json
    GH_CODEOWNERS_BODY=$'/.github/ @me\n/.codeo/config.json @me\n' run
    [[ $rc -ne 0 ]] || fail "missing expanded CODEOWNERS paths should fail"
    grep -qxF 'fail ruleset-review: CODEOWNERS lacks an entry for /.codeo/overlays/, /.devcontainer/, /.claude/settings.json' <<<"$out" || fail "missing expanded paths not named: $out"

    GH_CODEOWNERS_BODY=$'/.github/ @me\n/.codeo/config.json @me\n/.codeo/overlays/ @me\n/.devcontainer/ @me\n/.claude/settings.json @me\n' run
    [[ $rc -eq 0 ]] || fail "covered expanded paths failed: $out"
    grep -q '^ok ruleset-review: ' <<<"$out" || fail "expanded paths not ok: $out"
    rm -rf .codeo/overlays .devcontainer .claude
}

doctor_commit_signing_and_secret_scanning_advisory_checks() {
    echo "$healthy" > .codeo/config.json
    # Default: required_signatures off (⚠️), secret scanning enabled (✅)
    run --markdown
    [[ $rc -eq 0 ]] || fail "healthy project with advisory signing failed: $out"
    grep -qF '| commit-signing | ⚠️ | main does not require signed commits (advisory; if enabling required_signatures, exclude refs/heads/codeo-claim/** and refs/heads/codeo-live/**) |' <<<"$out" || fail "advisory commit-signing missing: $out"
    grep -qF '| secret-scanning | ✅ | secret_scanning enabled, push_protection enabled |' <<<"$out" || fail "enabled secret-scanning missing: $out"

    # Signing enabled on baseBranch, local git signing not configured -> ⚠️ (exit 0)
    git config --unset commit.gpgsign 2>/dev/null || true
    git config --unset user.signingkey 2>/dev/null || true
    GH_REQUIRED_SIGNATURES=1 run --markdown
    [[ $rc -eq 0 ]] || fail "signing enabled without local signing failed: $out"
    grep -qF '| commit-signing | ⚠️ | main requires signed commits (codeo-claim/** and codeo-live/** excluded), but local git signing is not configured (commit.gpgsign is not enabled and user.signingkey is unset); set git config commit.gpgsign true and user.signingkey |' <<<"$out" || fail "unconfigured local commit-signing warning missing: $out"

    # Signing enabled on baseBranch and local git signing configured -> ✅
    git config commit.gpgsign true
    git config user.signingkey KEY12345
    GH_REQUIRED_SIGNATURES=1 run --markdown
    [[ $rc -eq 0 ]] || fail "signing enabled with local signing failed: $out"
    grep -qF '| commit-signing | ✅ | main requires signed commits (codeo-claim/** and codeo-live/** excluded); local git signing configured |' <<<"$out" || fail "enabled commit-signing not ok: $out"
    git config --unset commit.gpgsign 2>/dev/null || true
    git config --unset user.signingkey 2>/dev/null || true

    # GitHub Free 403 on rules/branches and repos/$repo -> unverified (⚠️), not fail on advisory rows
    GH_RULES_ERR="gh: Upgrade to GitHub Pro or make this repository public to enable this feature. (HTTP 403)" \
        GH_REPO_META_ERR="gh: Upgrade to GitHub Pro or make this repository public to enable this feature. (HTTP 403)" \
        run --markdown
    grep -qF '| commit-signing | ⚠️ | not available on this repository'\''s GitHub plan (HTTP 403)' <<<"$out" || fail "Free 403 commit-signing not unverified: $out"
    grep -qF '| secret-scanning | ⚠️ | unavailable on this repository'\''s GitHub plan or token lacks permission (HTTP 403) |' <<<"$out" || fail "Free 403 secret-scanning not unverified: $out"

    # Secret scanning disabled -> advisory ⚠️
    GH_REPO_META='{"full_name":"acme/widgets","security_and_analysis":{"secret_scanning":{"status":"disabled"},"secret_scanning_push_protection":{"status":"disabled"}}}' \
        run --markdown
    [[ $rc -eq 0 ]] || fail "disabled secret-scanning should not fail: $out"
    grep -qF '| secret-scanning | ⚠️ | secret_scanning disabled, push_protection disabled (advisory: enable both in repository Settings -> Code security) |' <<<"$out" || fail "disabled secret-scanning warning missing: $out"

    # Absent security_and_analysis (Free private repo / non-admin token) -> unverified ⚠️
    GH_REPO_META='{"full_name":"acme/widgets"}' run --markdown
    [[ $rc -eq 0 ]] || fail "absent security_and_analysis should not fail: $out"
    grep -qF '| secret-scanning | ⚠️ | not reported by GitHub API (unavailable on this plan or token lacks security read access) |' <<<"$out" || fail "absent security_and_analysis warning missing: $out"
}

doctor_git_identity_checks_verified_github_email_alignment() {
    echo "$healthy" > .codeo/config.json
    # Mismatched email -> advisory warning (⚠️ in markdown, ok in plain text, exit 0)
    GH_USER_EMAILS='[{"email":"other@example.com","verified":true,"primary":true}]' run --markdown
    [[ $rc -eq 0 ]] || fail "email mismatch should warn, not fail: $out"
    grep -qF '| git-identity | ⚠️ | tester <tester@example.com> (warning: user.email does not match a verified GitHub email or 12345+me@users.noreply.github.com) |' <<<"$out" || fail "email mismatch warning missing: $out"

    # <id>+<login>@users.noreply.github.com matches even when user/emails fails
    git config --global user.email "12345+me@users.noreply.github.com"
    GH_USER_EMAILS_FAIL=1 run --markdown
    [[ $rc -eq 0 ]] || fail "noreply match failed: $out"
    grep -qF '| git-identity | ✅ | tester <12345+me@users.noreply.github.com> |' <<<"$out" || fail "noreply email not accepted: $out"

    # Missing user:email scope + non-matching public email -> unverified (⚠️)
    git config --global user.email "private@company.example"
    GH_USER_EMAILS_FAIL=1 run --markdown
    [[ $rc -eq 0 ]] || fail "missing user:email scope should not fail: $out"
    grep -qF '| git-identity | ⚠️ | tester <private@company.example> (cannot verify email against GitHub: grant user:email scope or use 12345+me@users.noreply.github.com) |' <<<"$out" || fail "unverified email scope message missing: $out"

    git config --global user.email tester@example.com
}

helpers=(
)

cases=(
    doctor_without_a_base_branch_key_says_config_is_unusable
    doctor_with_a_todo_config_reports_schema_ok_and_no_priority_labels
    doctor_wiki_prints_no_row_unless_publish_is_true
    doctor_wiki_reports_each_state_as_ok
    doctor_overlays_name_the_wiki_rename
    doctor_agy_absent_prints_nothing
    doctor_agy_installed_reports_ok
    doctor_agy_configured_but_missing_is_ok_not_fail
    doctor_agy_claude_model_warns_and_stays_ok
    doctor_agy_never_fails_when_the_stub_errors
    doctor_agy_without_timeout_still_reports_installed
    doctor_agy_uses_gtimeout_when_timeout_is_absent
    doctor_agy_invalid_settings_fail_naming_the_diagnostic
    doctor_reports_an_unauthenticated_gh_without_hanging
    doctor_outside_a_repository_prints_twenty_one_lines_and_fails_cleanly
    doctor_does_not_call_an_unusable_config_no_board
    doctor_accepts_a_token_that_sends_no_scopes_header
    doctor_names_the_right_command_when_build_is_empty
    doctor_encodes_a_slash_in_the_base_branch
    doctor_requires_bash_4_3
    doctor_reports_a_todo_marker_as_a_config_failure_and_skips_the_ruleset
    doctor_passes_a_healthy_project
    board_status_options_are_checked
    doctor_board_skips_a_non_gate_project_without_the_option
    doctor_board_fails_when_the_gate_project_lacks_an_option
    doctor_board_without_a_gate_judges_every_project
    doctor_fails_when_the_board_scope_is_missing
    doctor_ignores_the_project_scope_without_a_board
    doctor_fails_when_a_suite_command_is_not_installed
    doctor_fails_when_the_ruleset_lacks_a_required_check
    doctor_reports_every_failure_not_only_the_first
    doctor_survives_an_unusable_config
    doctor_ruleset_honours_exclude
    doctor_ruleset_accepts_wildcard_includes
    doctor_ruleset_tags_accepts_refs_tags_star
    doctor_ruleset_bypass_flags_exempt
    doctor_ruleset_bypass_ok_line_names_both_modes_it_fails
    doctor_ruleset_bypass_ignores_an_excluded_base
    doctor_ruleset_reads_every_page
    doctor_ruleset_tags_ignores_a_ruleset_that_is_not_active
    doctor_ruleset_tags_is_not_checked_for_a_consumer_project
    doctor_ruleset_tags_not_checked_row_survives_unreadable_rulesets
    doctor_ruleset_tags_is_not_checked_without_a_pin
    doctor_ruleset_tags_compares_the_repository_without_case
    doctor_ruleset_review_fails_when_codeowners_cannot_be_read
    doctor_fails_ruleset_when_a_check_has_the_wrong_integration_id
    doctor_ruleset_accepts_another_app_for_a_non_qc_check
    doctor_ruleset_fails_a_check_with_no_integration_id
    doctor_ruleset_fails_qc_verdict_from_another_app
    doctor_fails_ruleset_base_without_non_fast_forward
    doctor_fails_ruleset_review_at_zero_approvals
    doctor_fails_ruleset_review_without_code_owner_review
    doctor_fails_ruleset_review_without_a_codeowners_file
    doctor_fails_ruleset_tags_without_a_tag_ruleset
    doctor_fails_ruleset_tags_when_a_rule_is_missing
    doctor_fails_ruleset_bypass_on_an_always_actor
    doctor_says_cannot_verify_when_bypass_actors_are_hidden
    doctor_fails_ruleset_branches_when_a_prefix_is_missing
    doctor_fails_ruleset_branches_without_chore
    doctor_ruleset_branches_follows_label_types
    doctor_ruleset_branches_never_globs_a_label_type
    doctor_validates_qc_config_when_present
    doctor_ruleset_branches_treats_an_empty_label_types_as_the_defaults
    doctor_reports_every_new_row_on_a_repository_with_no_rulesets
    doctor_ruleset_branches_wants_only_cut_prefixes
    doctor_ruleset_review_requires_codeowners_paths
    doctor_ruleset_review_accepts_covering_codeowners
    doctor_ruleset_review_patterns_are_not_glob_expanded
    doctor_codeowners_last_match_wins
    doctor_codeowners_ownerless_line_removes_ownership
    doctor_codeowners_matches_patterns_not_literals
    doctor_codeowners_github_needs_the_whole_directory
    doctor_ruleset_claims_fails_when_a_rule_blocks_codeo_refs
    doctor_ruleset_claims_fails_on_required_signatures
    doctor_ruleset_claims_fails_when_a_ruleset_cannot_be_read
    doctor_ruleset_claims_fails_when_the_rulesets_cannot_be_evaluated
    doctor_suites_resolves_the_word_after_env_assignments
    doctor_ruleset_warns_when_hardening_parameters_are_disabled
    doctor_codeowners_checks_overlays_devcontainer_and_claude_settings_when_present
    doctor_commit_signing_and_secret_scanning_advisory_checks
    doctor_git_identity_checks_verified_github_email_alignment
)

for c in "${cases[@]}"; do "$c"; done
echo "all cases passed"
