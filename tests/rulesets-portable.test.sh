#!/usr/bin/env bash
# Exercises portable scripts/rulesets.sh and /codeo:setup --github templates (issue #615):
#   - setup.sh --github creates ci.yml, qc-verdict.yml, CODEOWNERS, actions-policies/qc-verdict.json,
#     and starter rulesets (default-branch without admin bypass, main-checks, issue-branches, codeo-gate)
#   - scripts/rulesets.sh --check (offline and against stubbed gh), apply / --apply / --dry-run
#   - reading repo, baseBranch, gate.mode, and ci.requiredChecks from .codeo/config.json
#   - CODEOWNERS coverage for /.github/, /.codeo/config.json, /.codeo/overlays/, /.devcontainer/,
#     and /.claude/settings.json when present
#   - template structural invariants (ci.yml calls run-suites.sh --base, untrusted values via env:)
# Makes no network call.
#
#   rulesets-portable.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
rulesets="$plugin_root/scripts/rulesets.sh"
setup="$plugin_root/scripts/setup.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export HOME="$work/home"
mkdir -p "$HOME" "$work/bin" "$work/live"
export GH_LIVE="$work/live" GH_LOG="$work/gh.log"
export CODEO_PLUGIN_URL="$work/no-such-release.git"

# Stub gh matching the GitHub rulesets API.
cat >"$work/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"$GH_LOG"
[[ "$1" == api ]] || { echo "unexpected gh $*" >&2; exit 1; }
shift
method=GET
if [[ "${1:-}" == --paginate ]]; then shift; fi
if [[ "${1:-}" == -X ]]; then method=$2; shift 2; fi
endpoint=$1
case "$method $endpoint" in
    "GET repos/"*"/rulesets") cat "$GH_LIVE/list.json" ;;
    "GET repos/"*"/rulesets/"*) cat "$GH_LIVE/${endpoint##*/}.json" ;;
    "POST "*|"PUT "*)
        while [[ $# -gt 0 && "$1" != --input ]]; do shift; done
        cp "$2" "$GH_LIVE/body-${2##*/}" ;;
    *) echo "unexpected gh $*" >&2; exit 1 ;;
esac
STUB
chmod +x "$work/bin/gh"
export PATH="$work/bin:$PATH"

fail() { echo "FAIL: $1" >&2; echo "${out:-}" >&2; exit 1; }

new_repo() {
    local d="$work/$1"
    rm -rf "$d"
    git init -q "$d"
    git -C "$d" remote add origin "https://github.com/${2:-acme-org/app}.git"
    git -C "$d" symbolic-ref refs/remotes/origin/HEAD "refs/remotes/origin/${3:-main}"
    echo "$d"
}

seed_live_from_repo() {
    local d=$1 i=0 f mode req_checks app_id
    rm -f "$GH_LIVE"/*.json "$GH_LOG"
    mode=$(jq -r '.gate.mode // "github"' "$d/.codeo/config.json")
    req_checks=$(jq -c '.ci.requiredChecks // []' "$d/.codeo/config.json")
    app_id=$(jq -c '.gate.appId // null' "$d/.codeo/config.json")
    echo '[]' >"$GH_LIVE/list.json"
    for f in "$d"/.github/rulesets/*.json; do
        i=$((i + 1))
        jq --argjson id "$i" --arg m "$mode" --arg b "${f##*/}" --argjson req "$req_checks" --argjson app_id "$app_id" '. + {id:$id}
            | if $b == "codeo-gate.json" then
                .enforcement = (if $m == "local" then "active" else "disabled" end)
                | if $app_id != null then
                    (.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) |=
                      map(if .context == "codeo/gate" then . + {integration_id: $app_id} else . end)
                  else . end
              elif $b == "main-checks.json" then
                .enforcement = (if $m == "local" then "disabled" else "active" end)
                | if ($req | length) > 0 then
                    (.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks) |= (
                      . as $orig | ($req | map(. as $c | (([$orig[] | select(.context == $c)] | first) // {context:$c, integration_id:15368})))
                    )
                  else . end
              else . end' "$f" >"$GH_LIVE/$i.json"
        jq --slurpfile l "$GH_LIVE/list.json" --argjson id "$i" --slurpfile f "$f" -n \
            '$l[0] + [{id:$id, name:$f[0].name}]' >"$GH_LIVE/list.tmp" && mv "$GH_LIVE/list.tmp" "$GH_LIVE/list.json"
    done
}

setup_github_installs_all_templates_and_passes_rulesets_check() {
    local d
    d=$(new_repo adopter acme-org/widgets trunk)
    out=$(cd "$d" && bash "$setup" --github 2>&1) || fail "setup --github failed: $out"

    # Config defaults to gate.mode=github and qc.requireDossier=true
    jq -e '.gate.mode == "github" and .qc.requireDossier == true' "$d/.codeo/config.json" >/dev/null \
        || fail "missing multi-dev defaults in config.json: $(cat "$d/.codeo/config.json")"

    # All 10 expected files exist (workflows, CODEOWNERS, Actions policy, rulesets, Issue Forms)
    local rel
    for rel in .github/workflows/ci.yml .github/workflows/qc-verdict.yml .github/CODEOWNERS \
               .github/actions-policies/qc-verdict.json \
               .github/rulesets/default-branch.json .github/rulesets/main-checks.json \
               .github/rulesets/issue-branches.json .github/rulesets/codeo-gate.json \
               .github/ISSUE_TEMPLATE/bug.yml .github/ISSUE_TEMPLATE/feature.yml; do
        [[ -f "$d/$rel" ]] || fail "missing $rel"
        ! grep -q '{{[A-Z0-9_]*}}' "$d/$rel" || fail "unrendered placeholder in $rel"
    done

    # Structured Issue Forms include codeo's required sections
    for rel in .github/ISSUE_TEMPLATE/bug.yml .github/ISSUE_TEMPLATE/feature.yml; do
        grep -q 'label: Description' "$d/$rel" || fail "$rel missing Description field"
        grep -q 'label: Key Requirements' "$d/$rel" || fail "$rel missing Key Requirements field"
        grep -q 'label: Acceptance Criteria' "$d/$rel" || fail "$rel missing Acceptance Criteria field"
        grep -q 'label: Priority' "$d/$rel" || fail "$rel missing Priority field"
    done

    # Portable default-branch.json omits admin bypass and enables hardening flags
    jq -e '.bypass_actors == []
        and ([.rules[] | select(.type == "pull_request") | .parameters] | length == 1
             and .[0].dismiss_stale_reviews_on_push == true
             and .[0].require_last_push_approval == true
             and .[0].required_review_thread_resolution == true
             and .[0].require_code_owner_review == true)' "$d/.github/rulesets/default-branch.json" >/dev/null \
        || fail "portable default-branch.json shape wrong: $(cat "$d/.github/rulesets/default-branch.json")"

    # Portable issue-branches.json targets ~ALL and excludes trunk, codeo-claim/**, codeo-live/**
    jq -e '.conditions.ref_name.include == ["~ALL"]
        and .conditions.ref_name.exclude == ["refs/heads/trunk", "refs/heads/codeo-claim/**", "refs/heads/codeo-live/**"]' \
        "$d/.github/rulesets/issue-branches.json" >/dev/null \
        || fail "issue-branches.json baseBranch rendering wrong: $(cat "$d/.github/rulesets/issue-branches.json")"

    # Portable ci.yml renders trunk and calls run-suites.sh --base without unsafe interpolation in run:
    grep -q 'branches: \[trunk\]' "$d/.github/workflows/ci.yml" || fail "ci.yml baseBranch not rendered"
    grep -q 'run-suites\.sh" --base "origin/\$BASE_REF" --head "\$HEAD_SHA"' "$d/.github/workflows/ci.yml" || fail "ci.yml does not call run-suites.sh --base"

    # Offline check passes
    out=$(cd "$d" && bash "$rulesets" --check --offline 2>&1) || fail "rulesets --check --offline failed: $out"

    # Live check passes against matching GitHub state (reads repo + baseBranch from config.json)
    seed_live_from_repo "$d"
    out=$(cd "$d" && bash "$rulesets" --check 2>&1) || fail "rulesets --check failed: $out"
    [[ -z "$out" ]] || fail "expected empty output on passing check, got: $out"
    grep -q 'repos/acme-org/widgets/rulesets' "$GH_LOG" || fail "did not read repo from config.json"
}

setup_github_does_not_overwrite_existing_files_and_works_over_existing_config() {
    local d
    d=$(new_repo keep acme-org/widgets main)
    (cd "$d" && bash "$setup" >/dev/null 2>&1) || fail "initial setup failed"
    mkdir -p "$d/.github/ISSUE_TEMPLATE"
    printf '/* @acme-org/maintainers\n' >"$d/.github/CODEOWNERS"
    printf 'name: Custom bug\n' >"$d/.github/ISSUE_TEMPLATE/bug.yml"
    out=$(cd "$d" && bash "$setup" --github 2>&1) || fail "setup --github over existing config failed: $out"
    grep -q '^codeo: github: skip \.github/CODEOWNERS (already exists)' <<<"$out" || fail "did not skip existing CODEOWNERS: $out"
    grep -qxF '/* @acme-org/maintainers' "$d/.github/CODEOWNERS" || fail "overwrote existing CODEOWNERS"
    grep -q '^codeo: github: skip \.github/ISSUE_TEMPLATE/bug\.yml (already exists)' <<<"$out" || fail "did not skip existing bug.yml: $out"
    grep -qxF 'name: Custom bug' "$d/.github/ISSUE_TEMPLATE/bug.yml" || fail "overwrote existing bug.yml"
    [[ -f "$d/.github/workflows/ci.yml" && -f "$d/.github/rulesets/default-branch.json" && -f "$d/.github/ISSUE_TEMPLATE/feature.yml" ]] || fail "did not write missing templates"
}

rulesets_respects_ci_required_checks_and_gate_mode() {
    local d
    d=$(new_repo customchecks acme-org/widgets main)
    (cd "$d" && bash "$setup" --github >/dev/null 2>&1) || fail "setup --github failed"
    jq '.ci = {requiredChecks: ["lint", "unit", "qc-verdict"]}' "$d/.codeo/config.json" >"$d/.codeo/config.json.new" \
        && mv "$d/.codeo/config.json.new" "$d/.codeo/config.json"

    # Apply to empty GitHub state and inspect posted main-checks.json body
    rm -f "$GH_LIVE"/*.json "$GH_LOG"
    echo '[]' >"$GH_LIVE/list.json"
    out=$(cd "$d" && bash "$rulesets" --apply 2>&1) || fail "apply failed: $out"
    jq -e '[.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks[].context] == ["lint","unit","qc-verdict"]' \
        "$GH_LIVE/body-main-checks.json" >/dev/null \
        || fail "main-checks body did not reflect ci.requiredChecks: $(cat "$GH_LIVE/body-main-checks.json")"
    [[ $(jq -r .enforcement "$GH_LIVE/body-codeo-gate.json") == disabled ]] || fail "codeo-gate should be disabled in github mode"

    # Dry-run apply makes no POST/PUT
    : >"$GH_LOG"
    out=$(cd "$d" && bash "$rulesets" apply --dry-run 2>&1) || fail "apply --dry-run failed: $out"
    grep -q '^rulesets: dry-run POST repos/acme-org/widgets/rulesets (main-checks)' <<<"$out" || fail "missing dry-run output: $out"
    ! grep -q -- '-X POST' "$GH_LOG" || fail "dry-run executed POST"

    # Switching to local mode flips codeo-gate active, main-checks disabled, PRESERVES default-branch approvals/CODEOWNERS, and pins gate.appId
    jq '.gate.mode = "local" | .gate.appId = 54321' "$d/.codeo/config.json" >"$d/.codeo/config.json.new" \
        && mv "$d/.codeo/config.json.new" "$d/.codeo/config.json"
    rm -f "$GH_LIVE"/*.json "$GH_LOG"
    echo '[]' >"$GH_LIVE/list.json"
    out=$(cd "$d" && bash "$rulesets" --apply 2>&1) || fail "local mode apply failed: $out"
    jq -e '[.rules[] | select(.type == "pull_request") | .parameters | select(.required_approving_review_count == 1 and .require_code_owner_review == true)] | length == 1' \
        "$GH_LIVE/body-default-branch.json" >/dev/null || fail "local mode zeroed default-branch review rules: $(cat "$GH_LIVE/body-default-branch.json")"
    jq -e '[.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks[]] == [{context:"codeo/gate", integration_id:54321}]' \
        "$GH_LIVE/body-codeo-gate.json" >/dev/null || fail "local mode did not pin gate.appId on codeo-gate: $(cat "$GH_LIVE/body-codeo-gate.json")"
    seed_live_from_repo "$d"
    out=$(cd "$d" && bash "$rulesets" check 2>&1) || fail "local mode check failed: $out"
}

rulesets_checks_expanded_codeowners_when_dirs_exist() {
    local d rc
    d=$(new_repo coexpand acme-org/widgets main)
    (cd "$d" && bash "$setup" --github >/dev/null 2>&1) || fail "setup --github failed"
    mkdir -p "$d/.codeo/overlays" "$d/.devcontainer" "$d/.claude"
    : >"$d/.claude/settings.json"
    printf '/.github/ @acme-org/owners\n/.codeo/config.json @acme-org/owners\n' >"$d/.github/CODEOWNERS"
    rc=0
    out=$(cd "$d" && bash "$rulesets" --check --offline 2>&1) || rc=$?
    [[ $rc -eq 1 ]] || fail "expected exit 1 for incomplete CODEOWNERS, got $rc"
    grep -qF 'rulesets: .github/CODEOWNERS: lacks coverage for /.codeo/overlays/' <<<"$out" || fail "missing overlays error: $out"
    grep -qF 'rulesets: .github/CODEOWNERS: lacks coverage for /.devcontainer/' <<<"$out" || fail "missing devcontainer error: $out"
    grep -qF 'rulesets: .github/CODEOWNERS: lacks coverage for /.claude/settings.json' <<<"$out" || fail "missing claude settings error: $out"

    # Team handle covering everything passes
    printf '* @acme-org/owners\n' >"$d/.github/CODEOWNERS"
    out=$(cd "$d" && bash "$rulesets" --check --offline 2>&1) || fail "wildcard team handle failed: $out"
}

rulesets_usage_and_placeholder_guards() {
    local d rc
    d=$(new_repo guards acme-org/widgets main)
    (cd "$d" && bash "$setup" --github >/dev/null 2>&1) || fail "setup --github failed"
    rc=0; out=$(cd "$d" && bash "$rulesets" --help 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "--help exited $rc"
    rc=0; out=$(cd "$d" && bash "$rulesets" 2>&1) || rc=$?
    [[ $rc -eq 2 ]] || fail "no args exited $rc"
    rc=0; out=$(cd "$d" && bash "$rulesets" apply --offline 2>&1) || rc=$?
    [[ $rc -eq 2 ]] || fail "apply --offline exited $rc"

    # Unrendered placeholder is refused
    cp "$plugin_root/templates/rulesets/issue-branches.json" "$d/.github/rulesets/issue-branches.json"
    rc=0; out=$(cd "$d" && bash "$rulesets" --check --offline 2>&1) || rc=$?
    [[ $rc -eq 1 ]] || fail "unrendered placeholder accepted"
    grep -q 'contains unrendered template placeholder' <<<"$out" || fail "placeholder error missing: $out"
}

template_ci_workflow_passes_untrusted_values_through_env() {
    local wf="$plugin_root/templates/workflows/ci.yml" hits body
    hits=$(awk '
        /^[[:space:]]*(- )?run:/ { match($0, /^[[:space:]]*/); ind = RLENGTH; inrun = 1; if ($0 ~ /\$\{\{/) print; next }
        inrun { match($0, /^[[:space:]]*/); if ($0 !~ /^[[:space:]]*$/ && RLENGTH <= ind) inrun = 0; else if ($0 ~ /\$\{\{/) print }
    ' "$wf")
    [[ -z "$hits" ]] || fail "expression inside run block of templates/workflows/ci.yml: $hits"
    body=$(cat "$wf")
    [[ "$body" == *"uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1"* ]] || fail "ci.yml does not SHA-pin actions/checkout"
    [[ "$body" != *"uses: actions/checkout@v7"* ]] || fail "ci.yml still uses mutable actions/checkout@v7"
    [[ "$body" == *"jq -er '.plugin.sha // empty'"* ]] || fail "ci.yml does not require plugin.sha"
    [[ "$body" == *'^v[0-9]+\.[0-9]+\.[0-9]+$'* ]] || fail "ci.yml does not enforce semver plugin.ref"
    [[ "$body" == *'origin "refs/tags/$ref"'* ]] || fail "ci.yml does not fetch explicit refs/tags/\$ref"
    [[ "$body" == *'CODEO_PLUGIN_TOKEN: ${{ secrets.CODEO_PLUGIN_TOKEN }}'* ]] || fail "ci.yml lacks optional CODEO_PLUGIN_TOKEN env"
}

for c in setup_github_installs_all_templates_and_passes_rulesets_check \
    setup_github_does_not_overwrite_existing_files_and_works_over_existing_config \
    rulesets_respects_ci_required_checks_and_gate_mode \
    rulesets_checks_expanded_codeowners_when_dirs_exist \
    rulesets_usage_and_placeholder_guards \
    template_ci_workflow_passes_untrusted_values_through_env; do
    "$c"
done
echo "all cases passed"
