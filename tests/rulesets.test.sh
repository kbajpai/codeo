#!/usr/bin/env bash
# Exercises tools/rulesets.sh against a stubbed gh: check passing, naming a missing ruleset, a bypass
# that differs, a CODEOWNERS file lacking a required path, apply creating and updating, the rulesets
# following the committed gate.mode, and the shape of the ruleset files. Makes no network call.
#
#   rulesets.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# A real agy may sit on this machine's PATH; no case may reach it.
# shellcheck source=fixtures/path-without.sh
source "$plugin_root/tests/fixtures/path-without.sh"
PATH="$(path_without "$work/.realpath" agy)"
export PATH
mkdir -p "$work/bin" "$work/root/tools" "$work/root/.github" "$work/live"

cp "$plugin_root/tools/rulesets.sh" "$work/root/tools/rulesets.sh" 2>/dev/null || true
cp -r "$plugin_root/.github/rulesets" "$work/root/.github/rulesets" 2>/dev/null || true
cp "$plugin_root/.github/CODEOWNERS" "$work/root/.github/CODEOWNERS" 2>/dev/null || true
cp -r "$plugin_root/lib" "$work/root/lib"
mkdir -p "$work/root/.codeo"
cp "$plugin_root/.codeo/config.json" "$work/root/.codeo/config.json"
script="$work/root/tools/rulesets.sh"
export GH_LIVE="$work/live" GH_LOG="$work/gh.log"

# Stub gh: `api repos/o/n/rulesets` lists $GH_LIVE/list.json; `api repos/o/n/rulesets/<id>` answers
# $GH_LIVE/<id>.json; POST and PUT log their arguments and the body they were given.
cat > "$work/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$GH_LOG"
[[ "$1" == api ]] || { echo "unexpected gh $*" >&2; exit 1; }
shift
method=GET
# --paginate answers every page one array after another, as gh does; without it only the first page.
paginate=""
if [[ "$1" == --paginate ]]; then paginate=1; shift; fi
if [[ "$1" == -X ]]; then method=$2; shift 2; fi
endpoint=$1
case "$method $endpoint" in
    "GET repos/"*"/rulesets") cat "$GH_LIVE/list.json"; [[ -z "$paginate" || ! -f "$GH_LIVE/list2.json" ]] || cat "$GH_LIVE/list2.json" ;;
    "GET repos/"*"/rulesets/"*) cat "$GH_LIVE/${endpoint##*/}.json" ;;
    "POST "*|"PUT "*)
        while [[ $# -gt 0 && "$1" != --input ]]; do shift; done
        # GH_FAIL_ON names the ruleset file whose write fails.
        [[ "${2##*/}" != "${GH_FAIL_ON:-}" ]] || { echo "boom" >&2; exit 1; }
        cp "$2" "$GH_LIVE/body-${2##*/}" ;;
    *) echo "unexpected gh $*" >&2; exit 1 ;;
esac
STUB
chmod +x "$work/bin/gh"
export PATH="$work/bin:$PATH"

fail() { echo "FAIL: $1" >&2; echo "${out:-}" >&2; exit 1; }
run() { out=$(bash "$script" "$@" 2>&1) && rc=0 || rc=$?; }

# Sets the committed gate.mode to $1 (github or local); "absent" removes it.
set_mode() {
    jq --arg m "$1" 'if $m == "absent" then del(.gate.mode) else .gate.mode = $m end | del(.gate.appId)' \
        "$plugin_root/.codeo/config.json" > "$work/root/.codeo/config.json"
}

current_mode() { jq -r '.gate.mode // "github"' "$work/root/.codeo/config.json"; }
current_app_id() { jq -c '.gate.appId // null' "$work/root/.codeo/config.json"; }

# Makes the live state equal to the files as the current mode wants them, plus the extra default keys
# GitHub returns.
live_matches() {
    rm -f "$work"/live/*.json "$GH_LOG"
    local i=0 f mode app_id
    mode=$(current_mode)
    app_id=$(current_app_id)
    echo '[]' > "$work/live/list.json"
    for f in "$work"/root/.github/rulesets/*.json; do
        i=$((i + 1))
        jq --argjson id "$i" --arg m "$mode" --arg b "${f##*/}" --argjson app_id "$app_id" '. + {id:$id, source_type:"Repository"}
            | if $b == "codeo-gate.json" then
                .enforcement = (if $m == "local" then "active" else "disabled" end)
                | if $app_id != null then
                    (.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) |=
                      map(if .context == "codeo/gate" then . + {integration_id: $app_id} else . end)
                  else . end
              elif $b == "main-checks.json" then .enforcement = (if $m == "local" then "disabled" else "active" end)
              else . end
            | .rules |= map(if .parameters then .parameters += {extra_default:false} else . end)' "$f" > "$work/live/$i.json"
        jq --slurpfile l "$work/live/list.json" --argjson id "$i" --slurpfile f "$f" -n \
            '$l[0] + [{id:$id, name:$f[0].name}]' > "$work/live/list.tmp" && mv "$work/live/list.tmp" "$work/live/list.json"
    done
}

id_of() { jq -r --arg n "$1" '.[] | select(.name == $n) | .id' "$work/live/list.json"; }

rulesets_check_passes_when_live_matches() {
    local mode
    for mode in local github; do
        set_mode "$mode"
        live_matches
        run check --repo acme/widgets
        [[ $rc -eq 0 ]] || fail "$mode: expected exit 0, got $rc"
        [[ -z "$out" ]] || fail "$mode: expected no output"
    done
    set_mode local
}

rulesets_check_names_a_missing_ruleset() {
    live_matches
    jq 'map(select(.name != "main-checks"))' "$work/live/list.json" > "$work/live/list.tmp"
    mv "$work/live/list.tmp" "$work/live/list.json"
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    grep -qx 'rulesets: main-checks: not found live' <<<"$out" || fail "missing ruleset not named"
}

rulesets_check_fails_when_the_bypass_differs() {
    live_matches
    local id
    id=$(id_of "default branch: PR only, no force-push, no delete")
    jq '.bypass_actors[0].bypass_mode = "always"' "$work/live/$id.json" > "$work/live/x" && mv "$work/live/x" "$work/live/$id.json"
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    grep -q '^rulesets: default branch: PR only, no force-push, no delete: bypass_actors differ' <<<"$out" || fail "bypass difference not named"
}

rulesets_check_fails_when_a_rule_differs() {
    live_matches
    local id
    id=$(id_of "main-checks")
    jq '.rules |= map(select(.type != "deletion"))' "$work/live/$id.json" > "$work/live/x" && mv "$work/live/x" "$work/live/$id.json"
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    grep -q '^rulesets: main-checks: rules differ' <<<"$out" || fail "rules difference not named"
}

rulesets_check_fails_when_codeowners_lacks_a_path() {
    local p
    for p in /.codeo/config.json /.codeo/overlays/ /.github/ /scripts/qc-verdict.sh /scripts/overlap.sh \
             /lib/env.sh /tests/ /.devcontainer/ /templates/ /templates/containers/ /tools/ \
             /lib/version.sh /lib/gate-user.sh /lib/gate-bypass.sh /lib/gate-app.sh /scripts/inflight.sh /scripts/gate*.sh /scripts/run-suites.sh \
             /scripts/scope.sh /scripts/doctor.sh /scripts/setup.sh /scripts/codeo-init.sh /scripts/review.sh \
             /scripts/rulesets.sh /hooks/ /.claude/settings.json /.claude-plugin/ /install.sh; do
        live_matches
        cp "$plugin_root/.github/CODEOWNERS" "$work/root/.github/CODEOWNERS"
        grep -vxF -e "$p @kbajpai" "$work/root/.github/CODEOWNERS" > "$work/co.tmp" || true
        mv "$work/co.tmp" "$work/root/.github/CODEOWNERS"
        run check --repo acme/widgets
        [[ $rc -eq 1 ]] || fail "expected exit 1 without $p, got $rc"
        grep -qxF "rulesets: .github/CODEOWNERS: lacks $p" <<<"$out" || fail "missing path $p not named"
    done
    cp "$plugin_root/.github/CODEOWNERS" "$work/root/.github/CODEOWNERS"
}

tags_name="release tags: owner only"
tags_file() { local f; for f in "$work"/root/.github/rulesets/*.json; do [[ $(jq -r .name "$f") == "$tags_name" ]] && { echo "$f"; return; }; done; }

# Sets the tags ruleset file's include to $1 and the live include to $2, live exclude to $3 (JSON arrays).
set_conditions() {
    local f id
    f=$(tags_file)
    cp "$plugin_root/.github/rulesets/$(basename "$f")" "$f"
    jq --argjson i "$1" '.conditions.ref_name.include = $i' "$f" > "$work/x" && mv "$work/x" "$f"
    live_matches
    id=$(id_of "$tags_name")
    jq --argjson i "$2" --argjson e "$3" '.conditions.ref_name.include = $i | .conditions.ref_name.exclude = $e' \
        "$work/live/$id.json" > "$work/x" && mv "$work/x" "$work/live/$id.json"
}

restore_tags_file() { local f; f=$(tags_file); cp "$plugin_root/.github/rulesets/$(basename "$f")" "$f"; }

rulesets_check_does_not_match_a_context_by_substring() {
    live_matches
    local id
    id=$(id_of "main-checks")
    jq '(.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks[] | select(.context == "tests") | .context) = "tests-extra"' \
        "$work/live/$id.json" > "$work/x" && mv "$work/x" "$work/live/$id.json"
    jq -e '[.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks[].context] | index("tests-extra") != null' "$work/live/$id.json" >/dev/null \
        || fail "fixture has no tests context to alter"
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    grep -q '^rulesets: main-checks: rules differ' <<<"$out" || fail "substring match was accepted"
}

rulesets_check_accepts_a_live_condition_that_covers_the_file() {
    set_conditions '["refs/tags/v*"]' '["refs/tags/*"]' '[]'
    run check --repo acme/widgets
    [[ $rc -eq 0 ]] || fail "wider live include rejected: $out"
    set_conditions '["refs/tags/v*"]' '["refs/tags/v1"]' '[]'
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "narrower live include accepted"
    grep -q "^rulesets: $tags_name: conditions differ" <<<"$out" || fail "conditions difference not named"
    restore_tags_file
}

rulesets_check_fails_when_an_exclude_removes_the_file_ref() {
    set_conditions '["refs/tags/v*"]' '["refs/tags/*"]' '["refs/tags/v*"]'
    run check --repo acme/widgets
    restore_tags_file
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    grep -q "^rulesets: $tags_name: conditions differ" <<<"$out" || fail "exclude not caught"
}

rulesets_check_and_doctor_share_one_matcher() {
    local case_ fi li le probe direct got
    for case_ in '["refs/tags/v*"]|["refs/tags/*"]|[]|refs/tags/vx' \
                 '["refs/tags/v*"]|["refs/tags/*"]|["refs/tags/v*"]|refs/tags/vx' \
                 '["refs/heads/feat/**"]|["refs/heads/feat/*"]|[]|refs/heads/feat/x/y'; do
        IFS='|' read -r fi li le probe <<<"$case_"
        direct=$(jq -n -L "$plugin_root/lib" --argjson i "$li" --argjson e "$le" --arg p "$probe" \
            'include "refmatch"; {conditions:{ref_name:{include:$i, exclude:$e}}} as $rs | rs_applies($rs; $p; "main")')
        set_conditions "$fi" "$li" "$le"
        run check --repo acme/widgets
        restore_tags_file
        if [[ $direct == true ]]; then got=0; else got=1; fi
        [[ $rc -eq $got ]] || fail "check (exit $rc) and refmatch ($direct) disagree on $case_"
    done
}

# One live fixture, judged by both scripts. This file's gh stub serves the calls both make (the paginated listing and
# each ruleset by id), so the doctor rows are read here rather than in tests/doctor.test.sh, whose stub builds its
# rulesets from environment variables and cannot serve check's file-for-file comparison. Doctor probes the one-segment
# refs/heads/<type>/probe codeo cuts; check probes a ** file include as two segments (feat/x/y).
rulesets_check_and_doctor_agree_on_one_live_fixture() {
    local ib_name ib_id tg_id proj="$work/proj"
    rm -rf "$proj"; mkdir -p "$proj/.codeo"
    git init -q "$proj"
    echo '{"schema":1,"repo":{"owner":"acme","name":"widgets"},"baseBranch":"main","plugin":{"repo":"acme/widgets"},"suites":[{"name":"s","paths":["a"],"build":"git status","test":"jq --version"}]}' > "$proj/.codeo/config.json"
    ib_name=$(jq -r .name "$plugin_root/.github/rulesets/issue-branches.json")
    # live: a wildcard include covering all non-excluded branches, excluding main + claim + live, and refs/tags/*
    live_matches
    ib_id=$(id_of "$ib_name"); tg_id=$(id_of "$tags_name")
    jq '.conditions.ref_name = {include: ["refs/heads/**"], exclude: ["refs/heads/main", "refs/heads/codeo-claim/**", "refs/heads/codeo-live/**"]}' "$work/live/$ib_id.json" > "$work/x" && mv "$work/x" "$work/live/$ib_id.json"
    jq '.conditions.ref_name = {include: ["refs/tags/*"], exclude: []}' "$work/live/$tg_id.json" > "$work/x" && mv "$work/x" "$work/live/$tg_id.json"
    run check --repo acme/widgets
    [[ $rc -eq 0 ]] || fail "check rejected the agreeing-ok fixture: $out"
    dout=$(cd "$proj" && bash "$plugin_root/scripts/doctor.sh" 2>&1) || true
    grep -q '^ok ruleset-branches: ' <<<"$dout" || fail "doctor: ruleset-branches not ok on the agreeing-ok fixture: $dout"
    grep -qxF 'ok ruleset-tags: v* tags restrict creation, update and deletion' <<<"$dout" || fail "doctor: ruleset-tags not ok on the agreeing-ok fixture: $dout"
    # live: missing the codeo-live/** exclusion fails both check and doctor's ruleset-claims
    jq '.conditions.ref_name.exclude = ["refs/heads/main", "refs/heads/codeo-claim/**"]' "$work/live/$ib_id.json" > "$work/x" && mv "$work/x" "$work/live/$ib_id.json"
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "check accepted missing codeo-live/** exclusion"
    grep -qxF "rulesets: $ib_name: conditions differ" <<<"$out" || fail "check did not flag missing exclusion: $out"
    # live: the exclude removes feat/** from the branches (using a narrower live include) and v* from the tags
    jq '.conditions.ref_name = {include: ["refs/heads/fix/**"], exclude: ["refs/heads/main", "refs/heads/codeo-claim/**", "refs/heads/codeo-live/**"]}' "$work/live/$ib_id.json" > "$work/x" && mv "$work/x" "$work/live/$ib_id.json"
    jq '.conditions.ref_name.exclude = ["refs/tags/v*"]' "$work/live/$tg_id.json" > "$work/x" && mv "$work/x" "$work/live/$tg_id.json"
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "check accepted the agreeing-fail fixture: $out"
    grep -qxF "rulesets: $ib_name: conditions differ" <<<"$out" || fail "check did not name the branch ruleset: $out"
    grep -qxF "rulesets: $tags_name: conditions differ" <<<"$out" || fail "check did not name the tag ruleset: $out"
    dout=$(cd "$proj" && bash "$plugin_root/scripts/doctor.sh" 2>&1) || true
    grep -qxF 'fail ruleset-branches: no active ruleset blocks deletion and force-push on: chore/** docs/** feat/**' <<<"$dout" || fail "doctor: ruleset-branches did not fail on the agreeing-fail fixture: $dout"
    grep -qxF 'fail ruleset-tags: no active tag ruleset restricts creation, update and deletion of v* tags' <<<"$dout" || fail "doctor: ruleset-tags did not fail on the agreeing-fail fixture: $dout"
}

rulesets_check_fails_when_codeowners_names_another_owner() {
    live_matches
    sed -i 's|^/tools/ @kbajpai$|/tools/ @someone-else|' "$work/root/.github/CODEOWNERS"
    run check --repo acme/widgets
    cp "$plugin_root/.github/CODEOWNERS" "$work/root/.github/CODEOWNERS"
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    grep -qxF 'rulesets: .github/CODEOWNERS: /tools/ is not owned by @kbajpai' <<<"$out" || fail "other owner not named"
}

rulesets_apply_posts_a_missing_ruleset_and_puts_an_existing_one() {
    live_matches
    jq 'map(select(.name != "main-checks"))' "$work/live/list.json" > "$work/live/list.tmp"
    mv "$work/live/list.tmp" "$work/live/list.json"
    local id
    id=$(id_of "release tags: owner only")
    run apply --repo acme/widgets
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc"
    grep -q '^api -X POST repos/acme/widgets/rulesets ' "$GH_LOG" || fail "no POST for the missing ruleset"
    grep -q "^api -X PUT repos/acme/widgets/rulesets/$id " "$GH_LOG" || fail "no PUT for the existing ruleset"
    [[ $(grep -c -- '-X POST' "$GH_LOG") -eq 1 ]] || fail "expected exactly one POST"
    [[ $(grep -c -- '-X PUT' "$GH_LOG") -eq 4 ]] || fail "expected four PUTs"
}

# A repository with more rulesets than one page holds: the ruleset a file names is on the second page.
rulesets_check_and_apply_read_every_page_of_the_listing() {
    live_matches
    local id
    id=$(id_of "main-checks")
    jq '[.[] | select(.name == "main-checks")]' "$work/live/list.json" > "$work/live/list2.json"
    jq 'map(select(.name != "main-checks"))' "$work/live/list.json" > "$work/live/list.tmp"
    mv "$work/live/list.tmp" "$work/live/list.json"
    run check --repo acme/widgets
    [[ $rc -eq 0 ]] || fail "a ruleset on the second page was not found: $out"
    : > "$GH_LOG"
    run apply --repo acme/widgets
    [[ $rc -eq 0 ]] || fail "apply failed: $out"
    grep -q "^api -X PUT repos/acme/widgets/rulesets/$id " "$GH_LOG" || fail "apply did not update the ruleset on the second page"
    ! grep -q -- '-X POST' "$GH_LOG" || fail "apply created a ruleset that exists on the second page"
    rm -f "$work/live/list2.json"
}

rulesets_apply_names_the_failing_ruleset() {
    live_matches
    GH_FAIL_ON=main-checks.json run apply --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    grep -q '^rulesets: main-checks: apply failed' <<<"$out" || fail "failing ruleset not named"
    grep -qxF 'rulesets: the remaining rulesets were not applied' <<<"$out" || fail "stop not said"
}

# Under local, codeo-gate is written first: if it fails, main-checks and the review rule stay as they were.
rulesets_apply_stops_at_a_failed_codeo_gate_write_under_local() {
    set_mode local
    live_matches
    GH_FAIL_ON=codeo-gate.json run apply --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    grep -q '^rulesets: codeo-gate: apply failed' <<<"$out" || fail "codeo-gate not named"
    grep -qxF 'rulesets: the remaining rulesets were not applied' <<<"$out" || fail "stop not said"
    [[ $(grep -cE -- '-X (POST|PUT)' "$GH_LOG") -eq 1 ]] || fail "wrote after the failed write: $(cat "$GH_LOG")"
}

# Under github, codeo-gate is written last: if main-checks fails, the required check stays active.
rulesets_apply_leaves_codeo_gate_alone_after_a_failure_under_github() {
    set_mode github
    live_matches
    GH_FAIL_ON=main-checks.json run apply --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    ! grep -q -- 'codeo-gate.json' "$GH_LOG" || fail "codeo-gate was written: $(cat "$GH_LOG")"
    : > "$GH_LOG"
    run apply --repo acme/widgets
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc"
    [[ $(grep -E -- '-X (POST|PUT)' "$GH_LOG" | tail -n 1) == *codeo-gate.json ]] || fail "codeo-gate not written last"
    set_mode local
}

rulesets_empty_ruleset_file_exits_1() {
    local cmd_ content
    for content in '' '  '; do
        printf '%s' "$content" > "$work/root/.github/rulesets/zz-empty.json"
        for cmd_ in check apply; do
            rm -f "$GH_LOG"
            run "$cmd_" --repo acme/widgets
            [[ $rc -eq 1 ]] || fail "$cmd_: expected exit 1, got $rc"
            grep -qxF 'rulesets: cannot read zz-empty.json' <<<"$out" || fail "$cmd_: empty file not named"
            [[ ! -e "$GH_LOG" ]] || fail "$cmd_: gh was called"
        done
    done
    rm -f "$work/root/.github/rulesets/zz-empty.json"
}

rulesets_usage_errors_exit_two() {
    run
    [[ $rc -eq 2 ]] || fail "no command: expected 2, got $rc"
    run bogus
    [[ $rc -eq 2 ]] || fail "bad command: expected 2, got $rc"
    run --help
    [[ $rc -eq 0 ]] || fail "--help: expected 0, got $rc"
}

rulesets_files_keep_main_checks_free_of_a_review_rule() {
    local f="$plugin_root/.github/rulesets/main-checks.json"
    [[ $(jq '[.rules[] | select(.type == "pull_request") | .parameters.required_approving_review_count] | first' "$f") == 0 ]] || fail "review count not 0"
    [[ $(jq '[.rules[] | select(.type == "pull_request") | .parameters.require_code_owner_review] | first' "$f") == false ]] || fail "code owner review required"
    [[ $(jq -c '.bypass_actors' "$f") == '[]' ]] || fail "main-checks has bypass actors"
}

rulesets_issue_branches_file_covers_every_prefix_codeo_cuts() {
    local f="$plugin_root/.github/rulesets/issue-branches.json" p
    jq -e '.conditions.ref_name.include == ["~ALL"]' "$f" >/dev/null || fail "issue-branches.json does not target ~ALL"
    for p in feat fix docs chore issue custom-branch; do
        jq -e -L "$plugin_root/lib" --arg r "refs/heads/$p/123" 'include "refmatch"; rs_applies(.; $r; "main")' "$f" >/dev/null \
            || fail "issue-branches.json does not cover refs/heads/$p/123"
    done
    for p in refs/heads/main refs/heads/codeo-claim/1 refs/heads/codeo-live/1/a/b; do
        jq -e -L "$plugin_root/lib" --arg r "$p" 'include "refmatch"; rs_applies(.; $r; "main") | not' "$f" >/dev/null \
            || fail "issue-branches.json must exclude $p"
    done
}

rulesets_files_enforce_hardening_defaults() {
    local db="$plugin_root/.github/rulesets/default-branch.json"
    local mc="$plugin_root/.github/rulesets/main-checks.json"
    jq -e '[.rules[] | select(.type == "pull_request") | .parameters] | length == 1
        and .[0].dismiss_stale_reviews_on_push == true
        and .[0].require_last_push_approval == true
        and .[0].required_review_thread_resolution == true
        and .[0].require_code_owner_review == true
        and .[0].required_approving_review_count >= 1
        and .[0].require_extra_approval_for_unattributed_changes == true
        and .[0].allowed_merge_methods == ["merge", "squash", "rebase"]' "$db" >/dev/null \
        || fail "default-branch.json does not enable PR hardening defaults"
    jq -e '[.rules[] | select(.type == "required_status_checks") | .parameters] | length == 1
        and .[0].strict_required_status_checks_policy == true' "$mc" >/dev/null \
        || fail "main-checks.json does not enable strict_required_status_checks_policy"
}

rulesets_files_are_valid_gh_bodies() {
    local f
    for f in "$plugin_root"/.github/rulesets/*.json; do
        jq -e 'has("name") and has("target") and has("enforcement") and has("rules")' "$f" >/dev/null || fail "$f is not a valid body"
    done
    [[ $(ls "$plugin_root"/.github/rulesets/*.json | wc -l) -eq 5 ]] || fail "expected five ruleset files"
}

default_name="default branch: PR only, no force-push, no delete"

# Applies under mode $1 to an empty listing and leaves the sent bodies in $work/live/body-*.json.
apply_to_nothing() {
    set_mode "$1"
    rm -f "$work"/live/*.json "$GH_LOG"
    echo '[]' > "$work/live/list.json"
    run apply --repo acme/widgets
    [[ $rc -eq 0 ]] || fail "$1: expected exit 0, got $rc"
    [[ $(grep -c -- '-X POST' "$GH_LOG") -eq 5 ]] || fail "$1: expected five POSTs"
}

# $1: codeo-gate enforcement, $2: main-checks enforcement, $3: review count, $4: code-owner review.
assert_bodies() {
    local got
    got=$(jq -r .enforcement "$work/live/body-codeo-gate.json")
    [[ $got == "$1" ]] || fail "codeo-gate enforcement is $got, not $1"
    got=$(jq -r .enforcement "$work/live/body-main-checks.json")
    [[ $got == "$2" ]] || fail "main-checks enforcement is $got, not $2"
    got=$(jq -r '.rules[] | select(.type == "pull_request") | .parameters
        | "\(.required_approving_review_count) \(.require_code_owner_review)"' "$work/live/body-default-branch.json")
    [[ $got == "$3 $4" ]] || fail "default branch pull_request is '$got', not '$3 $4'"
    local f
    for f in issue-branches.json release-tags.json; do
        [[ $(jq -S . "$work/live/body-$f") == "$(jq -S . "$plugin_root/.github/rulesets/$f")" ]] \
            || fail "the body sent for $f differs from the file"
    done
}

rulesets_apply_follows_local_mode() {
    apply_to_nothing local
    assert_bodies active disabled 1 true
    set_mode local
}

rulesets_apply_follows_github_mode() {
    local mode
    for mode in github absent; do
        apply_to_nothing "$mode"
        assert_bodies disabled active 1 true
    done
    set_mode local
}

rulesets_check_fails_under_the_other_mode() {
    set_mode github
    live_matches
    set_mode local
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    grep -qxF 'rulesets: codeo-gate: enforcement differs' <<<"$out" || fail "codeo-gate not named"
    grep -qxF 'rulesets: main-checks: enforcement differs' <<<"$out" || fail "main-checks not named"
    ! grep -qF "rulesets: $default_name:" <<<"$out" || fail "default branch should be preserved in local mode: $out"
}

rulesets_gate_app_id_pins_codeo_gate_integration_id() {
    set_mode local
    jq '.gate.appId = 98765' "$work/root/.codeo/config.json" > "$work/cfg.tmp" && mv "$work/cfg.tmp" "$work/root/.codeo/config.json"
    rm -f "$work"/live/*.json "$GH_LOG"
    echo '[]' > "$work/live/list.json"
    run apply --repo acme/widgets
    [[ $rc -eq 0 ]] || fail "apply with gate.appId failed: $out"
    jq -e '[.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks[]] == [{context:"codeo/gate", integration_id:98765}]' \
        "$work/live/body-codeo-gate.json" >/dev/null || fail "codeo-gate body did not pin integration_id 98765: $(cat "$work/live/body-codeo-gate.json")"

    live_matches
    run check --repo acme/widgets
    [[ $rc -eq 0 ]] || fail "check with matching gate.appId failed: $out"

    local id
    id=$(id_of codeo-gate)
    jq '(.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) = [{"context":"codeo/gate","integration_id":null}]' \
        "$work/live/$id.json" > "$work/x" && mv "$work/x" "$work/live/$id.json"
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "check should fail when live integration_id is null but gate.appId is 98765"
    grep -qxF 'rulesets: codeo-gate: rules differ' <<<"$out" || fail "missing rules differ for unpinned live check: $out"

    jq '.gate.appId = "bad"' "$work/root/.codeo/config.json" > "$work/cfg.tmp" && mv "$work/cfg.tmp" "$work/root/.codeo/config.json"
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "invalid gate.appId should exit 1"
    grep -qF 'rulesets: gate.appId must be a positive integer' <<<"$out" || fail "wrong error for bad gate.appId: $out"
    set_mode local
}

rulesets_check_requires_the_codeo_gate_context() {
    set_mode local
    live_matches
    local id
    id=$(id_of codeo-gate)
    jq '(.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) = []' \
        "$work/live/$id.json" > "$work/x" && mv "$work/x" "$work/live/$id.json"
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    grep -qxF 'rulesets: codeo-gate: rules differ' <<<"$out" || fail "missing context not named"
}

rulesets_check_rejects_pinned_integration_id_or_extra_context_on_codeo_gate() {
    set_mode local
    live_matches
    local id
    id=$(id_of codeo-gate)
    # Explicit integration_id: null matches an omitted integration_id in the file.
    jq '(.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) = [{"context":"codeo/gate","integration_id":null}]' \
        "$work/live/$id.json" > "$work/x" && mv "$work/x" "$work/live/$id.json"
    run check --repo acme/widgets
    [[ $rc -eq 0 ]] || fail "explicit null integration_id should pass, got $rc: $out"

    # A pinned non-null integration_id (e.g. GitHub Actions 15368) rejects a user token's commit status.
    jq '(.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) = [{"context":"codeo/gate","integration_id":15368}]' \
        "$work/live/$id.json" > "$work/x" && mv "$work/x" "$work/live/$id.json"
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "pinned integration_id should fail, got $rc: $out"
    grep -qxF 'rulesets: codeo-gate: rules differ' <<<"$out" || fail "pinned integration_id not named: $out"

    # An extra required status check context on live codeo-gate is also caught.
    jq '(.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) = [{"context":"codeo/gate","integration_id":null},{"context":"ci/extra","integration_id":null}]' \
        "$work/live/$id.json" > "$work/x" && mv "$work/x" "$work/live/$id.json"
    run check --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "extra context should fail, got $rc: $out"
    grep -qxF 'rulesets: codeo-gate: rules differ' <<<"$out" || fail "extra context not named: $out"
}

rulesets_ignore_the_users_own_mode() {
    mkdir -p "$work/xdg/codeo"
    echo '{"acme/widgets":{"mode":"github"}}' > "$work/xdg/codeo/gate.json"
    XDG_CONFIG_HOME="$work/xdg" apply_to_nothing local
    assert_bodies active disabled 1 true
}

rulesets_invalid_mode_exits_1() {
    local cmd_
    set_mode locale
    for cmd_ in check apply; do
        rm -f "$GH_LOG"
        run "$cmd_" --repo acme/widgets
        [[ $rc -eq 1 ]] || fail "$cmd_: expected exit 1, got $rc"
        [[ $out == 'rulesets: gate.mode must be "github" or "local"' ]] || fail "$cmd_: wrong message"
        [[ ! -e "$GH_LOG" ]] || fail "$cmd_: gh was called"
    done
    # A config that cannot be parsed must not read as github: apply would then re-enable main-checks.
    echo '{' > "$work/root/.codeo/config.json"
    run apply --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "unparseable config: expected exit 1, got $rc"
    [[ ! -e "$GH_LOG" ]] || fail "unparseable config: gh was called"
    set_mode local
}

rulesets_codeo_gate_file_has_no_bypass() {
    local f="$plugin_root/.github/rulesets/codeo-gate.json"
    [[ $(jq -c '.bypass_actors' "$f") == '[]' ]] || fail "codeo-gate has bypass actors"
    jq -e '[.rules[] | select(.type == "required_status_checks") | .parameters]
        | length == 1 and .[0].strict_required_status_checks_policy == false
          and .[0].required_status_checks == [{context: "codeo/gate"}]' "$f" >/dev/null \
        || fail "codeo-gate does not require exactly codeo/gate, unpinned and not strict"
}

qc_wf="$plugin_root/.github/workflows/qc-verdict.yml"

qc_workflow_triggers_on_pull_request_target() {
    [[ -f "$qc_wf" ]] || fail "$qc_wf is missing"
    grep -q '^  pull_request_target:' "$qc_wf" || fail "not triggered by pull_request_target"
    grep -Eq 'types: \[opened, synchronize, reopened, edited\]' "$qc_wf" || fail "trigger types are not opened, synchronize, reopened, edited"
    ! grep -Eq '^  pull_request:' "$qc_wf" || fail "also triggered by pull_request"
    grep -Eq '^  contents: read$' "$qc_wf" || fail "permissions are not contents: read"
}

qc_workflow_never_checks_out_the_head() {
    [[ -f "$qc_wf" ]] || fail "$qc_wf is missing"
    ! grep -Eq '^[[:space:]]+ref:' "$qc_wf" || fail "checkout names a ref"
    ! grep -q 'head_ref' "$qc_wf" || fail "workflow reads head_ref"
    ! grep -q 'head\.ref' "$qc_wf" || fail "workflow reads head.ref"
    grep -q 'persist-credentials: false' "$qc_wf" || fail "credentials persist"
}

qc_workflow_passes_untrusted_values_through_env() {
    [[ -f "$qc_wf" ]] || fail "$qc_wf is missing"
    local hits
    hits=$(awk '
        /^[[:space:]]*(- )?run:/ { match($0, /^[[:space:]]*/); ind = RLENGTH; inrun = 1; if ($0 ~ /\$\{\{/) print; next }
        inrun { match($0, /^[[:space:]]*/); if ($0 !~ /^[[:space:]]*$/ && RLENGTH <= ind) inrun = 0; else if ($0 ~ /\$\{\{/) print }
    ' "$qc_wf")
    [[ -z "$hits" ]] || fail "expression inside a run block: $hits"
    grep -q 'BASE_REF: \${{ github.base_ref }}' "$qc_wf" || fail "BASE_REF not passed through env"
    grep -q 'HEAD_SHA: \${{ github.event.pull_request.head.sha }}' "$qc_wf" || fail "HEAD_SHA not passed through env"
    grep -q 'CODEO_PR_AUTHOR: \${{ github.event.pull_request.user.login }}' "$qc_wf" || fail "CODEO_PR_AUTHOR not passed through env"
}

qc_workflow_fetch_step_gets_its_token_through_env() {
    [[ -f "$qc_wf" ]] || fail "$qc_wf is missing"
    grep -q '^          GH_TOKEN: \${{ github.token }}$' "$qc_wf" || fail "GH_TOKEN not bound in an env block"
    grep -q 'fetch --no-tags origin "\$HEAD_SHA"' "$qc_wf" || fail "head fetch by SHA missing"
    ! grep -q 'refs/pull' "$qc_wf" || fail "workflow fetches a pull ref"
    ! grep -q 'PR_NUMBER' "$qc_wf" || fail "workflow still reads the pull request number"
    [[ $(grep -c 'HEAD_SHA: \${{ github.event.pull_request.head.sha }}' "$qc_wf") -eq 2 ]] || fail "HEAD_SHA is not bound in both steps"
    grep -q 'GIT_CONFIG_COUNT=1' "$qc_wf" || fail "fetch does not pass GIT_CONFIG_COUNT=1"
    grep -q 'GIT_CONFIG_KEY_0="http.https://github.com/.extraheader"' "$qc_wf" || fail "fetch does not set GIT_CONFIG_KEY_0"
    grep -q 'GIT_CONFIG_VALUE_0="AUTHORIZATION: basic .*\$GH_TOKEN' "$qc_wf" || fail "fetch does not authenticate with GH_TOKEN via GIT_CONFIG_VALUE_0"
    ! grep -q 'git -c' "$qc_wf" || fail "fetch must not pass credentials via git -c CLI arguments"
}

qc_workflow_job_is_named_qc_verdict() {
    [[ -f "$qc_wf" ]] || fail "$qc_wf is missing"
    grep -q '^name: qc-verdict$' "$qc_wf" || fail "workflow is not named qc-verdict"
    grep -q '^  qc-verdict:$' "$qc_wf" || fail "job is not named qc-verdict"
    [[ $(grep -c '^  [a-z-]*:$' <<<"$(sed -n '/^jobs:/,$p' "$qc_wf")") -eq 1 ]] || fail "expected exactly one job"
}

qc_workflow_cancels_superseded_runs_per_pr() {
    [[ -f "$qc_wf" ]] || fail "$qc_wf is missing"
    local block
    block=$(sed -n '/^concurrency:/,/^[a-z]/p' "$qc_wf")
    grep -q 'group: qc-verdict-\${{ github\.event\.pull_request\.number }}' <<<"$block" || fail "qc-verdict.yml lacks PR-scoped concurrency group"
    grep -q 'cancel-in-progress: true' <<<"$block" || fail "qc-verdict.yml lacks cancel-in-progress: true"
}

actions_policy_file_allows_only_pull_request_target_for_the_qc_workflow() {
    local f="$plugin_root/.github/actions-policies/qc-verdict.json"
    [[ -f "$f" ]] || fail "$f is missing"
    jq -e '.enforcement == "active" and (.name | length > 0)
        and .conditions.workflow_path.include == [".github/workflows/qc-verdict.yml"]
        and .conditions.workflow_path.exclude == []
        and (.rules | length) == 1 and .rules[0].type == "restrict_action_events"
        and .rules[0].parameters.allowed_events == ["pull_request_target"]' "$f" >/dev/null \
        || fail "the policy is not active, scoped to qc-verdict.yml and allowing only pull_request_target"
}

ci_workflow_has_no_head_run_qc_verdict_job() {
    local ci="$plugin_root/.github/workflows/ci.yml"
    [[ -f "$ci" ]] || fail "$ci is missing"
    ! grep -q 'qc-verdict' "$ci" || fail "ci.yml still mentions qc-verdict"
    grep -q '^  tests:$' "$ci" || fail "ci.yml lost its tests job"
}

for c in rulesets_check_passes_when_live_matches rulesets_check_names_a_missing_ruleset \
    rulesets_check_fails_when_the_bypass_differs rulesets_check_fails_when_a_rule_differs \
    rulesets_check_fails_when_codeowners_lacks_a_path \
    rulesets_check_does_not_match_a_context_by_substring rulesets_check_accepts_a_live_condition_that_covers_the_file \
    rulesets_check_fails_when_an_exclude_removes_the_file_ref rulesets_check_and_doctor_share_one_matcher rulesets_check_and_doctor_agree_on_one_live_fixture \
    rulesets_check_fails_when_codeowners_names_another_owner \
    rulesets_apply_posts_a_missing_ruleset_and_puts_an_existing_one rulesets_check_and_apply_read_every_page_of_the_listing rulesets_apply_names_the_failing_ruleset \
    rulesets_usage_errors_exit_two rulesets_files_keep_main_checks_free_of_a_review_rule \
    rulesets_issue_branches_file_covers_every_prefix_codeo_cuts rulesets_files_enforce_hardening_defaults rulesets_files_are_valid_gh_bodies qc_workflow_triggers_on_pull_request_target \
    qc_workflow_never_checks_out_the_head qc_workflow_passes_untrusted_values_through_env \
    qc_workflow_job_is_named_qc_verdict qc_workflow_cancels_superseded_runs_per_pr qc_workflow_fetch_step_gets_its_token_through_env \
    actions_policy_file_allows_only_pull_request_target_for_the_qc_workflow \
    ci_workflow_has_no_head_run_qc_verdict_job rulesets_apply_follows_local_mode rulesets_apply_follows_github_mode \
    rulesets_check_fails_under_the_other_mode rulesets_gate_app_id_pins_codeo_gate_integration_id rulesets_check_requires_the_codeo_gate_context \
    rulesets_check_rejects_pinned_integration_id_or_extra_context_on_codeo_gate \
    rulesets_ignore_the_users_own_mode rulesets_invalid_mode_exits_1 rulesets_codeo_gate_file_has_no_bypass \
    rulesets_apply_stops_at_a_failed_codeo_gate_write_under_local \
    rulesets_apply_leaves_codeo_gate_alone_after_a_failure_under_github rulesets_empty_ruleset_file_exits_1; do
    "$c"
done
echo "all cases passed"
