#!/usr/bin/env bash
# Exercises tools/rulesets.sh against a stubbed gh: check passing, naming a missing ruleset, a bypass
# that differs, a CODEOWNERS file lacking a required path, apply creating and updating, and the
# shape of the ruleset files. Makes no network call.
#
#   rulesets.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/bin" "$work/root/tools" "$work/root/.github" "$work/live"

cp "$plugin_root/tools/rulesets.sh" "$work/root/tools/rulesets.sh" 2>/dev/null || true
cp -r "$plugin_root/.github/rulesets" "$work/root/.github/rulesets" 2>/dev/null || true
cp "$plugin_root/.github/CODEOWNERS" "$work/root/.github/CODEOWNERS" 2>/dev/null || true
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
if [[ "$1" == -X ]]; then method=$2; shift 2; fi
endpoint=$1
case "$method $endpoint" in
    "GET repos/"*"/rulesets") cat "$GH_LIVE/list.json" ;;
    "GET repos/"*"/rulesets/"*) cat "$GH_LIVE/${endpoint##*/}.json" ;;
    "POST "*|"PUT "*)
        [[ -z "${GH_FAIL_ON:-}" ]] || { echo "boom" >&2; exit 1; }
        while [[ $# -gt 0 && "$1" != --input ]]; do shift; done
        cp "$2" "$GH_LIVE/last-body.json" ;;
    *) echo "unexpected gh $*" >&2; exit 1 ;;
esac
STUB
chmod +x "$work/bin/gh"
export PATH="$work/bin:$PATH"

fail() { echo "FAIL: $1" >&2; echo "${out:-}" >&2; exit 1; }
run() { out=$(bash "$script" "$@" 2>&1) && rc=0 || rc=$?; }

# Makes the live state equal to the files, plus the extra default keys GitHub returns.
live_matches() {
    rm -f "$work"/live/*.json "$GH_LOG"
    local i=0 f
    echo '[]' > "$work/live/list.json"
    for f in "$work"/root/.github/rulesets/*.json; do
        i=$((i + 1))
        jq --argjson id "$i" '. + {id:$id, source_type:"Repository"}
            | .rules |= map(if .parameters then .parameters += {extra_default:false} else . end)' "$f" > "$work/live/$i.json"
        jq --slurpfile l "$work/live/list.json" --argjson id "$i" --slurpfile f "$f" -n \
            '$l[0] + [{id:$id, name:$f[0].name}]' > "$work/live/list.tmp" && mv "$work/live/list.tmp" "$work/live/list.json"
    done
}

id_of() { jq -r --arg n "$1" '.[] | select(.name == $n) | .id' "$work/live/list.json"; }

rulesets_check_passes_when_live_matches() {
    live_matches
    run check --repo acme/widgets
    [[ $rc -eq 0 ]] || fail "expected exit 0, got $rc"
    [[ -z "$out" ]] || fail "expected no output"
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
             /lib/env.sh /tests/ /.devcontainer/ /templates/containers/ /tools/ \
             /lib/version.sh /scripts/inflight.sh /hooks/ /.claude/settings.json /.claude-plugin/ /install.sh; do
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
    [[ $(grep -c -- '-X PUT' "$GH_LOG") -eq 3 ]] || fail "expected three PUTs"
}

rulesets_apply_names_the_failing_ruleset() {
    live_matches
    GH_FAIL_ON=1 run apply --repo acme/widgets
    [[ $rc -eq 1 ]] || fail "expected exit 1, got $rc"
    grep -q '^rulesets: .*: apply failed' <<<"$out" || fail "failing ruleset not named"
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
    for p in feat fix docs chore issue; do
        jq -e --arg p "refs/heads/$p/**" '.conditions.ref_name.include | index($p) != null' "$f" >/dev/null || fail "issue-branches.json does not include refs/heads/$p/**"
    done
}

rulesets_files_are_valid_gh_bodies() {
    local f
    for f in "$plugin_root"/.github/rulesets/*.json; do
        jq -e 'has("name") and has("target") and has("enforcement") and has("rules")' "$f" >/dev/null || fail "$f is not a valid body"
    done
    [[ $(ls "$plugin_root"/.github/rulesets/*.json | wc -l) -eq 4 ]] || fail "expected four ruleset files"
}

qc_wf="$plugin_root/.github/workflows/qc-verdict.yml"

qc_workflow_triggers_on_pull_request_target() {
    [[ -f "$qc_wf" ]] || fail "$qc_wf is missing"
    grep -q '^  pull_request_target:' "$qc_wf" || fail "not triggered by pull_request_target"
    grep -Eq 'types: \[opened, synchronize, reopened\]' "$qc_wf" || fail "trigger types are not opened, synchronize, reopened"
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
}

qc_workflow_fetch_step_gets_its_token_through_env() {
    [[ -f "$qc_wf" ]] || fail "$qc_wf is missing"
    grep -q '^          GH_TOKEN: \${{ github.token }}$' "$qc_wf" || fail "GH_TOKEN not bound in an env block"
    grep -q 'fetch --no-tags origin "refs/pull/\${PR_NUMBER}/head"' "$qc_wf" || fail "head fetch missing"
    grep -q 'extraheader=AUTHORIZATION: basic .*\$GH_TOKEN' "$qc_wf" || fail "fetch does not authenticate with GH_TOKEN"
}

qc_workflow_job_is_named_qc_verdict() {
    [[ -f "$qc_wf" ]] || fail "$qc_wf is missing"
    grep -q '^name: qc-verdict$' "$qc_wf" || fail "workflow is not named qc-verdict"
    grep -q '^  qc-verdict:$' "$qc_wf" || fail "job is not named qc-verdict"
    [[ $(grep -c '^  [a-z-]*:$' <<<"$(sed -n '/^jobs:/,$p' "$qc_wf")") -eq 1 ]] || fail "expected exactly one job"
}

for c in rulesets_check_passes_when_live_matches rulesets_check_names_a_missing_ruleset \
    rulesets_check_fails_when_the_bypass_differs rulesets_check_fails_when_a_rule_differs \
    rulesets_check_fails_when_codeowners_lacks_a_path \
    rulesets_apply_posts_a_missing_ruleset_and_puts_an_existing_one rulesets_apply_names_the_failing_ruleset \
    rulesets_usage_errors_exit_two rulesets_files_keep_main_checks_free_of_a_review_rule \
    rulesets_issue_branches_file_covers_every_prefix_codeo_cuts rulesets_files_are_valid_gh_bodies qc_workflow_triggers_on_pull_request_target \
    qc_workflow_never_checks_out_the_head qc_workflow_passes_untrusted_values_through_env \
    qc_workflow_job_is_named_qc_verdict qc_workflow_fetch_step_gets_its_token_through_env; do
    "$c"
done
echo "all cases passed"
