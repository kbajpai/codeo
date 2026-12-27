#!/usr/bin/env bash
# End-to-end tests for scripts/release.sh and `codeo release` host CLI dispatch.
# Runs entirely offline against scratch git repos and stub gh / gate / pins / release tools.
# Portable to Bash 3.2+ (Linux & macOS).
#
#   bash tests/release-runner.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

unset CODEO_HOST_MODE CODEO_AGY_PLUGINS_DIR ANTIGRAVITY_AGENT ANTIGRAVITY_CONVERSATION_ID

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
runner="$repo/scripts/release.sh"
codeo_cli="$repo/.devcontainer/codeo"

scratch=$(mktemp -d "${TMPDIR:-/tmp}/codeo-release-runner-test.XXXXXX")
trap 'rm -rf "$scratch"' EXIT

failures=0
case_name=""
rc=0
out=""
err=""

fail() {
    printf 'FAIL %s: %s\n' "$case_name" "$1"
    failures=$((failures + 1))
}

assert_eq() {
    [[ "$3" == "$2" ]] || fail "$1: want [$2] got [$3]"
}

assert_contains() {
    [[ "$3" == *"$2"* ]] || fail "$1: want substring [$2] in [$3]"
}

assert_not_contains() {
    [[ "$3" != *"$2"* ]] || fail "$1: unexpected substring [$2] in [$3]"
}

# Build a realistic scratch "codeo" repo + bare origin + stub bin directory.
# Usage: make_fixture <name> [current_ver] [frag_body] [wiki_publish]
make_fixture() {
    local name=$1 cur_ver=${2:-1.9.0} frag_body=${3-- Fixed a small bug (#608).} wiki_pub=${4:-true}
    fx="$scratch/$name"
    origin="$fx/origin.git"
    work="$fx/codeo-home"
    stubbin="$fx/bin"
    logdir="$fx/logs"
    mkdir -p "$origin" "$work" "$stubbin" "$logdir"

    git init -q --bare "$origin"
    git -C "$origin" symbolic-ref HEAD refs/heads/main

    git init -q "$work"
    git -C "$work" config user.name "Test Engineer"
    git -C "$work" config user.email "test@example.com"
    git -C "$work" checkout -q -b main
    git -C "$work" remote add origin "$origin"

    mkdir -p "$work/.codeo" "$work/.claude-plugin" "$work/tools" "$work/scripts" "$work/tests" "$work/templates" "$work/changelog.d"
    cat >"$work/.codeo/config.json" <<EOF
{
  "schema": 1,
  "codename": "codeo",
  "baseBranch": "main",
  "repo": { "owner": "kbajpai", "name": "codeo" },
  "wiki": { "publish": $wiki_pub },
  "gate": { "mode": "local" }
}
EOF
    printf '{"name":"codeo","version":"%s"}\n' "$cur_ver" >"$work/.claude-plugin/plugin.json"
    printf '#!/usr/bin/env bash\necho "real tools/release.sh should be stubbed"\nexit 99\n' >"$work/tools/release.sh"
    printf '#!/usr/bin/env bash\necho "real tools/pins.sh should be stubbed"\nexit 99\n' >"$work/tools/pins.sh"
    printf '#!/usr/bin/env bash\necho "containers check ok"\nexit 0\n' >"$work/scripts/containers.sh"
    printf '#!/usr/bin/env bash\necho "shellcheck ok"\nexit 0\n' >"$work/tools/shellcheck.sh"
    printf '#!/usr/bin/env bash\necho "all cases passed"\nexit 0\n' >"$work/tests/run.sh"
    chmod +x "$work/tools/release.sh" "$work/tools/pins.sh" "$work/scripts/containers.sh" "$work/tools/shellcheck.sh" "$work/tests/run.sh"
    printf 'manifest\n' >"$work/templates/containers.manifest"
    printf 'hello\n' >"$work/install.sh"
    # Real codeo CHANGELOG.md heading format: "## vX.Y.Z — YYYY-MM-DD"
    printf '# Changelog\n\n## v%s — 2026-12-20\n\nConfig schema: 1 (unchanged)\n\n- Initial\n' "$cur_ver" >"$work/CHANGELOG.md"
    if [[ -n $frag_body ]]; then
        printf '%s\n' "$frag_body" >"$work/changelog.d/608.md"
    fi

    git -C "$work" add -A
    git -C "$work" commit -qm "initial"
    git -C "$work" push -q -u origin main

    # Stub gh binary supporting auth status, open PR list, PR create (capturing body), commit status,
    # PR get, and squash merge (returning real .sha, optional lag retry, optional post-merge main move,
    # optional head-modified 409, optional drifted tree sabotage), plus the reads of lib/gate-bypass.sh:
    # `pr view` (reviewDecision is STUB_REVIEW_DECISION, empty by default) and a solo repository whose
    # bypass holds, unless STUB_SECOND_PUSHER is set or $logdir/open-thread exists.
    cat >"$stubbin/gh" <<'GHEOF'
#!/usr/bin/env bash
set -euo pipefail
logdir=${STUB_LOGDIR:?}
origin=${STUB_ORIGIN:?}
echo "gh $*" >>"$logdir/gh.log"
if [[ "${1:-}" == "auth" && "${2:-}" == "status" ]]; then
    echo "Logged in to github.com as testuser"
    exit 0
fi
release_head() {
    local ref
    ref=$(git -C "$origin" for-each-ref --format='%(refname:short)' 'refs/heads/release/*' | head -n 1 || true)
    [[ -z $ref ]] || git -C "$origin" rev-parse "refs/heads/$ref"
}
if [[ "${1:-}" == "pr" && "${2:-}" == "view" ]]; then
    if [[ -n ${STUB_BYPASS_PR_FAIL:-} ]]; then
        echo "gh: Internal Server Error (HTTP 500)" >&2
        exit 1
    fi
    if [[ -n ${STUB_BYPASS_PR_FAIL_LATER:-} && -f "$logdir/pr-view-seen" ]]; then
        echo "gh: Internal Server Error (HTTP 500)" >&2
        exit 1
    fi
    decision=${STUB_REVIEW_DECISION:-}
    [[ ! -f "$logdir/require-review" ]] || decision=REVIEW_REQUIRED
    hsha=$(release_head)
    if [[ -n ${STUB_BYPASS_MOVE_HEAD_LATER:-} && -f "$logdir/pr-view-seen" ]]; then
        hsha="2222222222222222222222222222222222222222"
    fi
    : >"$logdir/pr-view-seen"
    echo "{\"reviewDecision\":\"$decision\",\"headRefOid\":\"$hsha\",\"baseRefName\":\"main\"}"
    exit 0
fi
if [[ "${1:-}" == "api" ]]; then
    shift
    method="GET"
    endpoint=""
    head_arg=""
    body_file=""
    query=""
    while (($# > 0)); do
        case $1 in
            -X) method=$2; shift 2 ;;
            -f|-F)
                case $2 in
                    head=*) head_arg=${2#head=} ;;
                    body=@*) body_file=${2#body=@} ;;
                    query=*) query=$2 ;;
                esac
                shift 2
                ;;
            --jq) shift 2 ;;
            -*) shift ;;
            *) [[ -z $endpoint ]] && endpoint=$1; shift ;;
        esac
    done
    gate_rule='{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"codeo/gate"}]}}'
    case "$method $endpoint" in
        "GET repos/"*"/collaborators"*)
            second=""
            [[ -z ${STUB_SECOND_PUSHER:-} ]] || second=',{"login":"bob","type":"User","permissions":{"push":true}}'
            echo "[{\"login\":\"alice\",\"type\":\"User\",\"permissions\":{\"push\":true}}$second]"
            exit 0
            ;;
        "GET repos/"*"/rules/branches/"*)
            checks_rule=",{\"ruleset_id\":2,${gate_rule#\{}"
            [[ -z ${STUB_NO_GATE_RULE:-} ]] || checks_rule=""
            echo "[{\"type\":\"pull_request\",\"ruleset_id\":1,\"parameters\":{\"required_approving_review_count\":1}}$checks_rule]"
            exit 0
            ;;
        "GET repos/"*"/rulesets/1")
            echo '{"rules":[{"type":"pull_request","parameters":{"required_approving_review_count":1}}],"bypass_actors":[{"actor_id":5}],"current_user_can_bypass":"pull_requests_only"}'
            exit 0
            ;;
        "GET repos/"*"/rulesets/2")
            echo "{\"rules\":[$gate_rule],\"bypass_actors\":[],\"current_user_can_bypass\":\"never\"}"
            exit 0
            ;;
        "GET repos/"*"/branches/"*"/protection")
            if [[ -n ${STUB_CLASSIC_ENFORCE_ADMINS:-} ]]; then
                echo '{"enforce_admins":{"enabled":true},"required_pull_request_reviews":{"required_approving_review_count":1,"require_code_owner_reviews":false,"require_last_push_approval":false}}'
            else
                echo '{"enforce_admins":{"enabled":false},"required_pull_request_reviews":null}'
            fi
            exit 0
            ;;
        "GET repos/"*"/branches/"*)
            prot_enabled=false
            [[ -z ${STUB_CLASSIC_ENFORCE_ADMINS:-} ]] || prot_enabled=true
            echo "{\"protection\":{\"enabled\":$prot_enabled,\"required_status_checks\":{\"contexts\":[],\"checks\":[]}}}"
            exit 0
            ;;
        "GET repos/"*"/check-runs"*)
            echo '{"check_runs":[]}'
            exit 0
            ;;
        "GET repos/"*"/commits/"*"/status"*)
            echo '{"statuses":[]}'
            exit 0
            ;;
        "GET graphql")
            if [[ $query == *reviewThreads* ]]; then
                nodes='[]'
                [[ ! -f "$logdir/open-thread" ]] || nodes='[{"isResolved":false}]'
                echo "{\"data\":{\"repository\":{\"pullRequest\":{\"reviewThreads\":{\"pageInfo\":{\"hasNextPage\":false},\"nodes\":$nodes}}}}}"
            else
                rollup_n=0
                [[ ! -f "$logdir/rollup-count" ]] || rollup_n=$(cat "$logdir/rollup-count")
                rollup_n=$((rollup_n + 1))
                echo "$rollup_n" >"$logdir/rollup-count"
                if [[ -n ${STUB_BYPASS_MOVE_MAIN_ON_CALL:-} && $rollup_n -eq ${STUB_BYPASS_MOVE_MAIN_ON_CALL} ]]; then
                    tmp=$(mktemp -d)
                    git clone -q "$origin" "$tmp/c"
                    git -C "$tmp/c" config user.name "Test"
                    git -C "$tmp/c" config user.email "t@example.com"
                    echo "during-bypass" >"$tmp/c/BYPASS-MOVE.txt"
                    git -C "$tmp/c" add BYPASS-MOVE.txt
                    git -C "$tmp/c" commit -qm "concurrent push during bypass"
                    git -C "$tmp/c" push -q origin main
                    rm -rf "$tmp"
                fi
                echo "{\"data\":{\"repository\":{\"pullRequest\":{\"commits\":{\"nodes\":[{\"commit\":{\"oid\":\"$(release_head)\",\"statusCheckRollup\":null}}]}}}}}"
            fi
            exit 0
            ;;
        "GET repos/"*"/pulls")
            if [[ -n ${STUB_GH_PULLS_FAIL:-} ]]; then
                echo "API rate limit exceeded" >&2
                exit 1
            fi
            if [[ -f "$logdir/open-prs.json" ]]; then
                cat "$logdir/open-prs.json"
            else
                echo "[]"
            fi
            exit 0
            ;;
        "GET repos/"*"/pulls/"*)
            rel_ref=$(git -C "$origin" for-each-ref --format='%(refname:short)' 'refs/heads/release/*' | head -n 1 || true)
            hsha=""
            if [[ -n $rel_ref ]]; then
                hsha=$(git -C "$origin" rev-parse "refs/heads/$rel_ref" 2>/dev/null || true)
            fi
            echo "{\"merged\":false,\"head\":{\"sha\":\"$hsha\"}}"
            exit 0
            ;;
        "POST repos/"*"/pulls")
            pr_num=${STUB_NEXT_PR:-777}
            if [[ -n $body_file && -f $body_file ]]; then
                cp "$body_file" "$logdir/pr-body.txt"
            fi
            echo "{\"number\":$pr_num,\"html_url\":\"https://github.com/kbajpai/codeo/pull/$pr_num\",\"head\":{\"ref\":\"$head_arg\"}}"
            exit 0
            ;;
        "POST repos/"*"/statuses/"*)
            echo "{\"state\":\"success\"}"
            exit 0
            ;;
        "PUT repos/"*"/pulls/"*"/merge")
            if [[ -n ${STUB_MERGE_HEAD_MODIFIED:-} ]]; then
                echo "gh: Head branch was modified. Review and try the merge again. (HTTP 409)" >&2
                exit 1
            fi
            if [[ -n ${STUB_MERGE_LAG_ONCE:-} && ! -f "$logdir/merge-lagged" ]]; then
                : >"$logdir/merge-lagged"
                [[ -z ${STUB_LAG_OPEN_THREAD:-} ]] || : >"$logdir/open-thread"
                [[ -z ${STUB_LAG_REQUIRE_REVIEW:-} ]] || : >"$logdir/require-review"
                echo "gh: Required status check \"codeo/gate\" is expected. (HTTP 405)" >&2
                exit 1
            fi
            tmp=$(mktemp -d)
            git clone -q "$origin" "$tmp/c"
            git -C "$tmp/c" config user.name "Test"
            git -C "$tmp/c" config user.email "t@example.com"
            if [[ -n ${STUB_MERGE_MOVE_MAIN:-} ]]; then
                echo "drifted" >"$tmp/c/DRIFT.txt"
                git -C "$tmp/c" add DRIFT.txt
                git -C "$tmp/c" commit -qm "drifted merge"
                msha=$(git -C "$tmp/c" rev-parse HEAD)
                git -C "$tmp/c" push -q origin main
            else
                rel_ref=$(git -C "$origin" for-each-ref --format='%(refname:short)' 'refs/heads/release/*' | head -n 1)
                git -C "$tmp/c" fetch -q origin "$rel_ref" >/dev/null 2>&1
                git -C "$tmp/c" merge --squash -q "origin/$rel_ref" >/dev/null 2>&1
                git -C "$tmp/c" commit -qm "release squash merge" >/dev/null 2>&1
                msha=$(git -C "$tmp/c" rev-parse HEAD)
                git -C "$tmp/c" push -q origin main >/dev/null 2>&1
                if [[ -n ${STUB_POST_MERGE_EXTRA_COMMIT:-} ]]; then
                    echo "later" >"$tmp/c/LATER.txt"
                    git -C "$tmp/c" add LATER.txt
                    git -C "$tmp/c" commit -qm "concurrent post-merge commit" >/dev/null 2>&1
                    git -C "$tmp/c" push -q origin main >/dev/null 2>&1
                fi
            fi
            rm -rf "$tmp"
            echo "{\"merged\":true,\"sha\":\"$msha\"}"
            exit 0
            ;;
    esac
fi
echo "stub gh: unhandled: $*" >&2
exit 1
GHEOF
    chmod +x "$stubbin/gh"

    # Stub pins tool
    cat >"$stubbin/stub-pins.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "pins $*" >>"${STUB_LOGDIR:?}/pins.log"
if [[ -n ${STUB_PINS_ANOMALY:-} ]]; then
    echo "pins: CHANGED under the same version: node 22"
    exit 0
fi
exit 0
EOF
    chmod +x "$stubbin/stub-pins.sh"

    # Stub docs check tool
    cat >"$stubbin/stub-docs-check.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "docs-check" >>"${STUB_LOGDIR:?}/docs.log"
exit "${STUB_DOCS_RC:-0}"
EOF
    chmod +x "$stubbin/stub-docs-check.sh"

    # Stub tools/release.sh (prepare creates real "## vX.Y.Z — YYYY-MM-DD" CHANGELOG section + SHA256SUMS)
    cat >"$stubbin/stub-release-tool.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "release-tool $*" >>"${STUB_LOGDIR:?}/release-tool.log"
sub=${1:-}
tag=${2:-}
ver=${tag#v}
case $sub in
    prepare)
        rm -f changelog.d/*.md
        {
            printf '# Changelog\n\n## %s — 2026-12-25\n\nConfig schema: 1 (unchanged)\n\n- Prepared release %s with real notes\n\n' "$tag" "$tag"
            tail -n +2 CHANGELOG.md
        } >CHANGELOG.md.new
        mv CHANGELOG.md.new CHANGELOG.md
        printf '{"name":"codeo","version":"%s"}\n' "$ver" >.claude-plugin/plugin.json
        if command -v sha256sum >/dev/null 2>&1; then # gnu-free: ok
            sha256sum install.sh >SHA256SUMS # gnu-free: ok
        else
            shasum -a 256 install.sh >SHA256SUMS
        fi
        exit 0
        ;;
    publish)
        exit "${STUB_PUBLISH_RC:-0}"
        ;;
esac
exit 1
EOF
    chmod +x "$stubbin/stub-release-tool.sh"

    # Stub gate.sh
    cat >"$stubbin/stub-gate.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "gate $*" >>"${STUB_LOGDIR:?}/gate.log"
if [[ "${1:-}" == "settings" ]]; then
    mode=${STUB_GATE_MODE:-local}
    settings_rc=0
    if (($(grep -c '^gate settings' "$STUB_LOGDIR/gate.log") > 1)); then
        mode=${STUB_GATE_MODE_LATER:-$mode}
        settings_rc=${STUB_GATE_SETTINGS_LATER_RC:-0}
    fi
    echo "mode=$mode"
    exit "$settings_rc"
fi
echo "codeo gate: all 167 linux tests and 29 macOS tests passed"
[[ -z ${STUB_GATE_OPEN_THREAD:-} ]] || : >"${STUB_LOGDIR:?}/open-thread"
[[ -z ${STUB_GATE_REQUIRE_REVIEW:-} ]] || : >"${STUB_LOGDIR:?}/require-review"
if [[ -n ${STUB_GATE_MOVE_MAIN:-} ]]; then
    tmp=$(mktemp -d)
    git clone -q "${STUB_ORIGIN:?}" "$tmp/c"
    git -C "$tmp/c" config user.name "Test"
    git -C "$tmp/c" config user.email "t@example.com"
    echo "concurrent" >"$tmp/c/CONCURRENT.txt"
    git -C "$tmp/c" add CONCURRENT.txt
    git -C "$tmp/c" commit -qm "concurrent push"
    git -C "$tmp/c" push -q origin main
    rm -rf "$tmp"
fi
exit "${STUB_GATE_RC:-0}"
EOF
    chmod +x "$stubbin/stub-gate.sh"

    # Stub wiki hook
    cat >"$stubbin/stub-wiki.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "wiki-hook" >>"${STUB_LOGDIR:?}/wiki.log"
exit 0
EOF
    chmod +x "$stubbin/stub-wiki.sh"
}

run_runner() {
    local stdin_text=${1:-}
    shift || true
    rc=0
    out=$(
        cd "$work" && \
        PATH="$stubbin:$PATH" \
        STUB_LOGDIR="$logdir" \
        STUB_ORIGIN="$origin" \
        CODEO_PROGRESS=0 \
        CODEO_RELEASE_MERGE_RETRY_DELAY=0 \
        CODEO_DOCKERENV="$fx/no-dockerenv" \
        CODEO_CONTAINERENV="$fx/no-containerenv" \
        CODEO_SANDBOX_MARK="$fx/no-sandbox" \
        CODEO_RELEASE_PINS_CMD="$stubbin/stub-pins.sh" \
        CODEO_RELEASE_DOCS_CHECK_CMD="$stubbin/stub-docs-check.sh" \
        CODEO_RELEASE_TOOL_CMD="$stubbin/stub-release-tool.sh" \
        CODEO_RELEASE_GATE_CMD="$stubbin/stub-gate.sh" \
        CODEO_RELEASE_WIKI_CMD="$stubbin/stub-wiki.sh" \
        bash "$runner" "$@" <<<"$stdin_text" 2>"$fx/err"
    ) || rc=$?
    err=$(cat "$fx/err")
}

# --- Case 1: --help and --yes rejection (and --help does not advertise CODEO_RELEASE_CONFIRM) ---
case_name="help_and_yes_rejected"
make_fixture c1
run_runner "" --help
assert_eq "help rc" 0 "$rc"
assert_contains "help usage" "usage: codeo release" "$out"
assert_contains "help lists --prepare-only" "--prepare-only" "$out"
assert_not_contains "help hides CODEO_RELEASE_CONFIRM" "CODEO_RELEASE_CONFIRM" "$out"
run_runner "" --yes
assert_eq "--yes rc" 2 "$rc"
assert_contains "--yes msg" "--yes is not accepted" "$err"

# --- Case 2: non-codeo repo refused with zero mutations ---
case_name="non_codeo_repo_refused"
make_fixture c2
rm -f "$work/tools/release.sh"
run_runner "" --preview
assert_eq "non-codeo rc" 1 "$rc"
assert_contains "non-codeo msg" "is not codeo" "$err"
[[ ! -f "$logdir/gh.log" ]] || fail "gh was called for non-codeo repo"

# --- Case 3: empty changelog.d refused ---
case_name="empty_changelog_refused"
make_fixture c3 1.9.0 ""
run_runner "" --preview
assert_eq "empty changelog rc" 1 "$rc"
assert_contains "empty changelog msg" "changelog.d/ has no pending fragments" "$err"

# --- Case 4: --preview suggests patch/minor/major cleanly (and does not false-match defeat:) ---
case_name="preview_semver_recommendations"
make_fixture c4_patch 1.9.0 "- Fixed edge case to defeat: race condition (#608)."
run_runner "" --preview
assert_eq "patch rc" 0 "$rc"
assert_contains "patch sug" "v1.9.0 → suggested v1.9.1 (patch)" "$out"
assert_contains "patch host cmd" "codeo release v1.9.1" "$out"

make_fixture c4_minor 1.9.0 "- Added new release command (#608)."
run_runner "" --preview
assert_eq "minor rc" 0 "$rc"
assert_contains "minor sug" "v1.9.0 → suggested v1.10.0 (minor)" "$out"

make_fixture c4_major 1.9.0 "BREAKING CHANGE: schema v2"
run_runner "" --preview
assert_eq "major rc" 0 "$rc"
assert_contains "major sug" "v1.9.0 → suggested v2.0.0 (major)" "$out"
[[ ! -f "$logdir/gh.log" ]] || fail "preview called gh"

# --- Case 5: inside dev container prints preview and refuses mutations ---
case_name="inside_container_previews_only"
make_fixture c5 1.9.0 "- Added release skill (#608)."
: >"$fx/fake-dockerenv"
rc=0
out=$(
    cd "$work" && \
    PATH="$stubbin:$PATH" \
    STUB_LOGDIR="$logdir" \
    STUB_ORIGIN="$origin" \
    CODEO_PROGRESS=0 \
    CODEO_DOCKERENV="$fx/fake-dockerenv" \
    CODEO_CONTAINERENV="$fx/no-containerenv" \
    CODEO_SANDBOX_MARK="$fx/no-sandbox" \
    bash "$runner" --skip-docs 2>"$fx/err"
) || rc=$?
err=$(cat "$fx/err")
assert_eq "container preview rc" 0 "$rc"
assert_contains "container notice" "running inside a dev container or sandbox" "$out"
assert_contains "host command preserves flag" "codeo release v1.10.0 --skip-docs" "$out"
[[ ! -f "$logdir/gh.log" ]] || fail "container mode called gh"

# --- Case 6: non-TTY refused without --dry-run or --prepare-only ---
case_name="non_tty_refused_without_dry_run"
make_fixture c6 1.9.0 "- Fixed bug (#608)."
rc=0
out=$(
    cd "$work" && \
    PATH="$stubbin:$PATH" \
    STUB_LOGDIR="$logdir" \
    STUB_ORIGIN="$origin" \
    CODEO_PROGRESS=0 \
    CODEO_DOCKERENV="$fx/no-dockerenv" \
    CODEO_CONTAINERENV="$fx/no-containerenv" \
    CODEO_SANDBOX_MARK="$fx/no-sandbox" \
    CODEO_RELEASE_CONFIRM=0 \
    bash "$runner" v1.9.1 </dev/null 2>"$fx/err"
) || rc=$?
err=$(cat "$fx/err")
assert_eq "non-tty rc" 1 "$rc"
assert_contains "non-tty msg" "interactive terminal required" "$err"

# --- Case 7: --dry-run WITHOUT CODEO_RELEASE_GATE_CMD runs real local checks (and fails when tests fail) ---
case_name="dry_run_runs_real_validation_without_gate_override"
make_fixture c7 1.9.0 "- Added feature (#608)."
base_before=$(git -C "$origin" rev-parse main)
rc=0
out=$(
    cd "$work" && \
    PATH="$stubbin:$PATH" \
    STUB_LOGDIR="$logdir" \
    STUB_ORIGIN="$origin" \
    CODEO_PROGRESS=0 \
    CODEO_DOCKERENV="$fx/no-dockerenv" \
    CODEO_CONTAINERENV="$fx/no-containerenv" \
    CODEO_SANDBOX_MARK="$fx/no-sandbox" \
    CODEO_RELEASE_PINS_CMD="$stubbin/stub-pins.sh" \
    CODEO_RELEASE_DOCS_CHECK_CMD="$stubbin/stub-docs-check.sh" \
    CODEO_RELEASE_TOOL_CMD="$stubbin/stub-release-tool.sh" \
    bash "$runner" --dry-run --date 2026-12-25 </dev/null 2>"$fx/err"
) || rc=$?
err=$(cat "$fx/err")
assert_eq "real dry-run rc" 0 "$rc"
assert_contains "summary header" "=== Release Summary: v1.10.0 ===" "$out"
assert_contains "summary has gate results" "--- Gate Results ---" "$out"
assert_contains "gate results show real dry-run checks" "containers check ok" "$out"
assert_contains "summary has real release notes" "Prepared release v1.10.0 with real notes" "$out"
assert_eq "origin main unchanged" "$base_before" "$(git -C "$origin" rev-parse main)"
assert_eq "no release branch on origin" "" "$(git -C "$origin" for-each-ref --format='%(refname)' 'refs/heads/release/*')"
[[ ! -d "$fx/codeo-release-v1.10.0" ]] || fail "dry-run left worktree behind"

# Now break tests/run.sh in the fixture and prove real --dry-run fails closed!
printf '#!/usr/bin/env bash\necho "REAL TEST FAILED" >&2\nexit 1\n' >"$work/tests/run.sh"
git -C "$work" add tests/run.sh && git -C "$work" commit -qm "break test" && git -C "$work" push -q origin main
rc=0
out=$(
    cd "$work" && \
    PATH="$stubbin:$PATH" \
    STUB_LOGDIR="$logdir" \
    STUB_ORIGIN="$origin" \
    CODEO_PROGRESS=0 \
    CODEO_DOCKERENV="$fx/no-dockerenv" \
    CODEO_CONTAINERENV="$fx/no-containerenv" \
    CODEO_SANDBOX_MARK="$fx/no-sandbox" \
    CODEO_RELEASE_PINS_CMD="$stubbin/stub-pins.sh" \
    CODEO_RELEASE_DOCS_CHECK_CMD="$stubbin/stub-docs-check.sh" \
    CODEO_RELEASE_TOOL_CMD="$stubbin/stub-release-tool.sh" \
    bash "$runner" --dry-run </dev/null 2>"$fx/err"
) || rc=$?
err=$(cat "$fx/err")
assert_eq "failing real dry-run rc" 1 "$rc"
assert_contains "failing dry-run surfaced test error" "REAL TEST FAILED" "$err"

# --- Case 8: --prepare-only works non-TTY, opens PR with real Release Notes, runs gate --no-merge, never merges/publishes ---
case_name="prepare_only_non_tty_handoff"
make_fixture c8_prep 1.9.0 "- Added release command (#608)." true
base_before=$(git -C "$origin" rev-parse main)
rc=0
out=$(
    cd "$work" && \
    PATH="$stubbin:$PATH" \
    STUB_LOGDIR="$logdir" \
    STUB_ORIGIN="$origin" \
    CODEO_PROGRESS=0 \
    CODEO_DOCKERENV="$fx/no-dockerenv" \
    CODEO_CONTAINERENV="$fx/no-containerenv" \
    CODEO_SANDBOX_MARK="$fx/no-sandbox" \
    CODEO_RELEASE_PINS_CMD="$stubbin/stub-pins.sh" \
    CODEO_RELEASE_DOCS_CHECK_CMD="$stubbin/stub-docs-check.sh" \
    CODEO_RELEASE_TOOL_CMD="$stubbin/stub-release-tool.sh" \
    CODEO_RELEASE_GATE_CMD="$stubbin/stub-gate.sh" \
    CODEO_RELEASE_WIKI_CMD="$stubbin/stub-wiki.sh" \
    bash "$runner" v1.10.0 --prepare-only </dev/null 2>"$fx/err"
) || rc=$?
err=$(cat "$fx/err")
assert_eq "prepare-only rc" 0 "$rc"
assert_contains "prepare-only summary" "=== Release Summary: v1.10.0 ===" "$out"
assert_contains "prepare-only gate results" "all 167 linux tests and 29 macOS tests passed" "$out"
assert_contains "prepare-only release notes" "Prepared release v1.10.0 with real notes" "$out"
assert_contains "prepare-only hand-off cmd" "codeo release v1.10.0" "$out"
assert_contains "PR body has real release notes" "Prepared release v1.10.0 with real notes" "$(cat "$logdir/pr-body.txt")"
assert_eq "origin main untouched" "$base_before" "$(git -C "$origin" rev-parse main)"
assert_not_contains "no merge in prepare-only" "/merge" "$(cat "$logdir/gh.log")"
assert_not_contains "no publish in prepare-only" "publish" "$(cat "$logdir/release-tool.log")"
[[ ! -f "$logdir/wiki.log" ]] || fail "wiki ran in prepare-only"

# --- Case 9: engineer declines final approval -> exit 1, main/tags/publish/wiki untouched ---
case_name="decline_final_approval_leaves_main_and_publish_untouched"
make_fixture c9 1.9.0 "- Fixed bug (#608)."
base_before=$(git -C "$origin" rev-parse main)
CODEO_RELEASE_CONFIRM=1 run_runner $'\nn\n'
assert_eq "decline rc" 1 "$rc"
assert_contains "summary shown" "=== Release Summary: v1.9.1 ===" "$out"
assert_contains "summary has release notes" "Prepared release v1.9.1 with real notes" "$out"
assert_contains "aborted msg" "aborted by engineer; main, tags, GitHub Releases, and wiki untouched" "$err"
assert_eq "origin main unchanged" "$base_before" "$(git -C "$origin" rev-parse main)"
assert_contains "gate ran with --no-merge" "gate run 777 --no-merge" "$(cat "$logdir/gate.log")"
assert_not_contains "publish not called" "publish" "$(cat "$logdir/release-tool.log")"
[[ ! -f "$logdir/wiki.log" ]] || fail "wiki ran after decline"

# --- Case 10: full happy path + status lag retry + concurrent post-merge commit on main ---
case_name="happy_path_with_status_lag_retry_and_post_merge_commit"
make_fixture c10 1.9.0 "- Added release skill (#608)." true
STUB_MERGE_LAG_ONCE=1 STUB_POST_MERGE_EXTRA_COMMIT=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.10.0 --date 2026-12-25
assert_eq "happy rc" 0 "$rc"
assert_contains "summary shown" "=== Release Summary: v1.10.0 ===" "$out"
assert_contains "summary has gate results" "all 167 linux tests and 29 macOS tests passed" "$out"
assert_contains "summary has release notes" "Prepared release v1.10.0 with real notes" "$out"
assert_contains "published msg" "codeo release: published v1.10.0 at" "$out"
assert_contains "next steps" "codeo update" "$out"
[[ -f "$logdir/merge-lagged" ]] || fail "status lag retry path was not exercised"
gh_log=$(cat "$logdir/gh.log")
assert_contains "opened PR" "POST repos/kbajpai/codeo/pulls" "$gh_log"
assert_contains "posted gate status" "POST repos/kbajpai/codeo/statuses/" "$gh_log"
assert_contains "squash merged PR" "PUT repos/kbajpai/codeo/pulls/777/merge" "$gh_log"
rt_log=$(cat "$logdir/release-tool.log")
assert_contains "prepare ran" "release-tool prepare v1.10.0 --date 2026-12-25" "$rt_log"
assert_contains "publish passed --verified-tree" "--verified-tree " "$rt_log"
assert_contains "publish passed --yes" " --yes" "$rt_log"
[[ -f "$logdir/wiki.log" ]] || fail "wiki hook did not run when wiki.publish=true"
assert_eq "remote release branch deleted" "" "$(git -C "$origin" for-each-ref --format='%(refname)' 'refs/heads/release/*')"
[[ ! -d "$fx/codeo-release-v1.10.0" ]] || fail "release worktree not cleaned up"
assert_eq "home fast-forwarded" "$(git -C "$origin" rev-parse main)" "$(git -C "$work" rev-parse HEAD)"

# --- Case 11: drifted merged tree fails closed BEFORE publish ---
case_name="drifted_merged_tree_fails_closed"
make_fixture c11 1.9.0 "- Fixed bug (#608)." false
STUB_MERGE_MOVE_MAIN=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "drifted tree rc" 1 "$rc"
assert_contains "drifted tree msg" "differs from gated tree" "$err"
assert_not_contains "publish aborted on tree drift" "publish" "$(cat "$logdir/release-tool.log")"

# --- Case 12: --skip-docs and --skip-pins skip pins, docs check, and wiki hook ---
case_name="skip_docs_and_skip_pins"
make_fixture c12 1.9.0 "- Fixed bug (#608)." true
CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1 --skip-docs --skip-pins
assert_eq "skip flags rc" 0 "$rc"
[[ ! -f "$logdir/pins.log" ]] || fail "pins ran despite --skip-pins"
[[ ! -f "$logdir/docs.log" ]] || fail "docs check ran despite --skip-docs"
[[ ! -f "$logdir/wiki.log" ]] || fail "wiki ran despite --skip-docs"

# --- Case 13: resumability ignores fork/wrong-base PRs and validates resumed PR ---
case_name="resumes_open_release_pr_and_ignores_fork_or_wrong_base"
make_fixture c13 1.9.0 "- Fixed bug (#608)." false
tmp_wt="$fx/pre-rel"
git -C "$work" worktree add -q -b release/v1.9.1 "$tmp_wt" origin/main
(cd "$tmp_wt" && STUB_LOGDIR="$logdir" bash "$stubbin/stub-release-tool.sh" prepare v1.9.1 && git add -A && git commit -qm "release v1.9.1" && git push -q -u origin release/v1.9.1)
pre_head=$(git -C "$tmp_wt" rev-parse HEAD)
# Put a fork PR and a wrong-base PR ahead of the real PR #888 — only #888 should match!
cat >"$logdir/open-prs.json" <<EOF
[
  {"number":901,"base":{"ref":"main"},"head":{"ref":"release/v9.9.9","sha":"$pre_head","repo":{"full_name":"evil/codeo"}},"html_url":"https://github.com/kbajpai/codeo/pull/901"},
  {"number":902,"base":{"ref":"dev"},"head":{"ref":"release/v8.8.8","sha":"$pre_head","repo":{"full_name":"kbajpai/codeo"}},"html_url":"https://github.com/kbajpai/codeo/pull/902"},
  {"number":888,"base":{"ref":"main"},"head":{"ref":"release/v1.9.1","sha":"$pre_head","repo":{"full_name":"kbajpai/codeo"}},"html_url":"https://github.com/kbajpai/codeo/pull/888"}
]
EOF
rm -f "$logdir/release-tool.log"
CODEO_RELEASE_CONFIRM=1 run_runner $'y\n'
assert_eq "resume rc" 0 "$rc"
assert_contains "resumed real PR #888" "PR #888" "$out"
assert_not_contains "ignored fork PR #901" "901" "$out"
assert_not_contains "did not re-run prepare" "prepare" "$(cat "$logdir/release-tool.log")"
assert_contains "ran gate on resumed PR" "gate run 888 --no-merge" "$(cat "$logdir/gate.log")"
assert_contains "published resumed PR" "release-tool publish v1.9.1" "$(cat "$logdir/release-tool.log")"

# gh api failure when querying open PRs fails cleanly (does not silently pretend none exist)
make_fixture c13_fail 1.9.0 "- Fixed bug (#608)." false
STUB_GH_PULLS_FAIL=1 run_runner "" v1.9.1 --dry-run
assert_eq "gh pulls fail rc" 1 "$rc"
assert_contains "gh pulls fail msg" "cannot query open pull requests" "$err"

# --- Case 14: moved base during gate / gate exit 3 / head modified during merge -> all exit 3 ---
case_name="moved_refs_exit_3"
make_fixture c14a 1.9.0 "- Fixed bug (#608)." false
STUB_GATE_MOVE_MAIN=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "moved base during gate rc" 3 "$rc"
assert_contains "moved base msg" "moved from" "$err"
assert_not_contains "nothing merged" "/merge" "$(cat "$logdir/gh.log")"

make_fixture c14b 1.9.0 "- Fixed bug (#608)." false
STUB_GATE_RC=3 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "gate exit 3 propagated" 3 "$rc"
assert_not_contains "nothing merged on gate exit 3" "/merge" "$(cat "$logdir/gh.log")"

make_fixture c14c 1.9.0 "- Fixed bug (#608)." false
STUB_MERGE_HEAD_MODIFIED=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "head modified at merge rc" 3 "$rc"
assert_contains "head modified msg" "head moved before merge" "$err"

# --- Case 15: existing local release branch with unpushed commits is NOT deleted ---
case_name="refuses_clobbering_local_release_branch_with_commits"
make_fixture c15 1.9.0 "- Fixed bug (#608)." false
(
    cd "$work"
    git checkout -q -b release/v1.9.1
    echo "local work" >LOCAL.txt
    git add LOCAL.txt
    git commit -qm "unpushed local release work"
    git checkout -q main
)
run_runner "" v1.9.1 --dry-run
assert_eq "unpushed branch rc" 1 "$rc"
assert_contains "unpushed branch msg" "already exists with commits not on origin/main" "$err"

# --- Case 16: pin anomaly stops before prepare ---
case_name="pin_anomaly_stops_before_prepare"
make_fixture c16 1.9.0 "- Fixed bug (#608)." false
STUB_PINS_ANOMALY=1 run_runner "" v1.9.1 --dry-run
assert_eq "pin anomaly rc" 1 "$rc"
assert_contains "pin anomaly msg" "requiring engineer confirmation" "$err"
[[ ! -f "$logdir/release-tool.log" ]] || fail "prepare ran after pin anomaly"

# --- Case 17: `codeo release` host CLI dispatches (including --project) and exits 4 when plugin missing ---
case_name="codeo_cli_release_dispatch_and_project_flag"
make_fixture c17 1.9.0 "- Added CLI test (#608)." false
rc=0
out=$(
    cd "$work" && \
    CODEO_ROOT="$repo" \
    CODEO_HOME="$fx/codeo-home-state" \
    CODEO_NO_MAN_PAGE=1 \
    CODEO_PROGRESS=0 \
    CODEO_DOCKERENV="$fx/no-dockerenv" \
    CODEO_CONTAINERENV="$fx/no-containerenv" \
    CODEO_SANDBOX_MARK="$fx/no-sandbox" \
    bash "$codeo_cli" release --preview 2>"$fx/err"
) || rc=$?
err=$(cat "$fx/err")
assert_eq "cli preview rc" 0 "$rc"
assert_contains "cli preview output" "v1.9.0 → suggested v1.10.0 (minor)" "$out"

# Test --project <codename> from an unrelated directory outside the checkout
mkdir -p "$fx/xdg/codeo" "$fx/outside"
cat >"$fx/xdg/codeo/projects.json" <<EOF
{"schema":1,"default":"codeo","projects":{"codeo":{"repo":"kbajpai/codeo","baseBranch":"main","path":"$work"}}}
EOF
rc=0
out=$(
    cd "$fx/outside" && \
    XDG_CONFIG_HOME="$fx/xdg" \
    CODEO_ROOT="$repo" \
    CODEO_HOME="$fx/codeo-home-state" \
    CODEO_NO_MAN_PAGE=1 \
    CODEO_PROGRESS=0 \
    CODEO_DOCKERENV="$fx/no-dockerenv" \
    CODEO_CONTAINERENV="$fx/no-containerenv" \
    CODEO_SANDBOX_MARK="$fx/no-sandbox" \
    bash "$codeo_cli" release --project codeo --preview 2>"$fx/err"
) || rc=$?
err=$(cat "$fx/err")
assert_eq "--project preview rc" 0 "$rc"
assert_contains "--project preview output" "v1.9.0 → suggested v1.10.0 (minor)" "$out"

# Missing plugin exits 4
rc=0
out=$(
    cd "$work" && \
    CODEO_ROOT="$fx/no-such-plugin" \
    CODEO_HOME="$fx/codeo-home-state" \
    CODEO_NO_MAN_PAGE=1 \
    bash "$codeo_cli" release --preview 2>"$fx/err"
) || rc=$?
err=$(cat "$fx/err")
assert_eq "missing plugin rc" 4 "$rc"
assert_contains "missing plugin msg" "cannot find the codeo plugin" "$err"

# --- Case 18: solo admin bypass of a required review (#677) ---
case_name="solo_bypass_merges_and_summary_records_it"
make_fixture c18 1.9.0 "- Fixed bug (#608)." false
STUB_REVIEW_DECISION=REVIEW_REQUIRED CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 0 "$rc"
assert_contains "summary records bypass" "Review:   required; will be bypassed (solo repository: alice)" "$out"
assert_contains "merged" "PUT repos/kbajpai/codeo/pulls/777/merge" "$(cat "$logdir/gh.log")"

case_name="blocked_refused_before_gate"
make_fixture c19 1.9.0 "- Fixed bug (#608)." false
STUB_REVIEW_DECISION=REVIEW_REQUIRED STUB_SECOND_PUSHER=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 1 "$rc"
assert_contains "msg" "PR #777 needs a review the release cannot bypass: " "$err"
assert_not_contains "gate not run" "run 777" "$(cat "$logdir/gate.log" 2>/dev/null || true)"
assert_not_contains "no status written" "statuses/" "$(cat "$logdir/gh.log")"
assert_not_contains "nothing merged" "/merge" "$(cat "$logdir/gh.log")"

case_name="blocked_after_approval"
make_fixture c20 1.9.0 "- Fixed bug (#608)." false
STUB_REVIEW_DECISION=REVIEW_REQUIRED STUB_GATE_OPEN_THREAD=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 1 "$rc"
assert_contains "first check passed" "will be bypassed" "$out"
assert_contains "msg" "PR #777 needs a review the release cannot bypass: PR #777 has an unresolved review thread" "$err"
assert_contains "last status" "state=error" "$(grep '/statuses/' "$logdir/gh.log" | tail -n 1 || true)"
assert_contains "status reason" "description=not merged: PR #777 has an unresolved review thread" "$(cat "$logdir/gh.log")"
assert_not_contains "nothing merged" "/merge" "$(cat "$logdir/gh.log")"

case_name="blocked_after_approval_github_mode"
make_fixture c27 1.9.0 "- Fixed bug (#608)." false
STUB_GATE_MODE=github STUB_REVIEW_DECISION=REVIEW_REQUIRED STUB_GATE_OPEN_THREAD=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 1 "$rc"
assert_contains "msg" "unresolved review thread" "$err"
assert_not_contains "no status written" "statuses/" "$(cat "$logdir/gh.log")"
assert_not_contains "nothing merged" "/merge" "$(cat "$logdir/gh.log")"

case_name="mode_read_again_after_approval"
make_fixture c28 1.9.0 "- Fixed bug (#608)." false
STUB_GATE_MODE_LATER=github STUB_REVIEW_DECISION=REVIEW_REQUIRED CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 0 "$rc"
assert_contains "merged" "PUT repos/kbajpai/codeo/pulls/777/merge" "$(cat "$logdir/gh.log")"
assert_not_contains "no status written" "statuses/" "$(cat "$logdir/gh.log")"

case_name="github_mode_does_not_ask_for_the_gate_ruleset"
make_fixture c29 1.9.0 "- Fixed bug (#608)." false
STUB_NO_GATE_RULE=1 STUB_GATE_MODE=github STUB_REVIEW_DECISION=REVIEW_REQUIRED CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "github rc" 0 "$rc"
assert_contains "merged" "PUT repos/kbajpai/codeo/pulls/777/merge" "$(cat "$logdir/gh.log")"
make_fixture c30 1.9.0 "- Fixed bug (#608)." false
STUB_NO_GATE_RULE=1 STUB_GATE_MODE=local STUB_REVIEW_DECISION=REVIEW_REQUIRED CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "local rc" 1 "$rc"
assert_contains "local msg" "codeo/gate" "$err"
assert_not_contains "nothing merged" "/merge" "$(cat "$logdir/gh.log")"

# a mode= line from a failed settings call is not used: the mode is unreadable, so codeo/gate stays required
case_name="failed_second_mode_read_keeps_the_gate_requirement"
make_fixture c31 1.9.0 "- Fixed bug (#608)." false
STUB_NO_GATE_RULE=1 STUB_GATE_MODE=github STUB_GATE_SETTINGS_LATER_RC=1 STUB_REVIEW_DECISION=REVIEW_REQUIRED CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 1 "$rc"
assert_contains "refused after approval" "will be bypassed" "$out"
assert_contains "msg" "codeo/gate" "$err"
assert_not_contains "nothing merged" "/merge" "$(cat "$logdir/gh.log")"

case_name="prepare_only_skips_guard"
make_fixture c21 1.9.0 "- Fixed bug (#608)." false
STUB_REVIEW_DECISION=REVIEW_REQUIRED STUB_SECOND_PUSHER=1 CODEO_RELEASE_CONFIRM=1 run_runner "" v1.9.1 --prepare-only
assert_eq "rc" 0 "$rc"
assert_not_contains "no review read" "pr view" "$(cat "$logdir/gh.log")"

# requireApproval follows the base branch: gate.requireApproval if set, else the committed ruleset file
case_name="require_approval_from_base_ruleset_refused"
make_fixture c22 1.9.0 "- Fixed bug (#608)." false
mkdir -p "$work/.github/rulesets"
echo '{"rules":[{"type":"pull_request","parameters":{"required_approving_review_count":1}}]}' >"$work/.github/rulesets/default-branch.json"
git -C "$work" add -A && git -C "$work" commit -qm "require approval" && git -C "$work" push -q origin main
STUB_REVIEW_DECISION=REVIEW_REQUIRED CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 1 "$rc"
assert_contains "msg" "requireApproval" "$err"
assert_not_contains "nothing merged" "/merge" "$(cat "$logdir/gh.log")"

# the guard runs again before a retried merge; codeo/gate is already success, so a refusal turns it to error
puts() { grep -c '^gh api -X PUT .*/merge ' "$logdir/gh.log" || true; }
last_status() { grep '/statuses/' "$logdir/gh.log" | tail -n 1 || true; }

case_name="blocked_before_retried_merge"
make_fixture c23 1.9.0 "- Fixed bug (#608)." false
STUB_REVIEW_DECISION=REVIEW_REQUIRED STUB_MERGE_LAG_ONCE=1 STUB_LAG_OPEN_THREAD=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 1 "$rc"
assert_contains "msg" "cannot bypass: PR #777 has an unresolved review thread" "$err"
assert_eq "one merge attempt" 1 "$(puts)"
assert_contains "last status" "state=error" "$(last_status)"
assert_contains "status reason" "description=not merged: PR #777 has an unresolved review thread" "$(last_status)"

# a bypass the summary never showed is not used
case_name="review_required_after_first_check_refused"
make_fixture c24 1.9.0 "- Fixed bug (#608)." false
STUB_GATE_REQUIRE_REVIEW=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 1 "$rc"
assert_contains "msg" "re-run 'codeo release v1.9.1'" "$err"
assert_not_contains "not a bypass failure" "cannot bypass" "$err"
assert_contains "last status" "state=error" "$(last_status)"
assert_contains "status reason" "description=not merged: the release summary did not show the bypass" "$(last_status)"
assert_eq "no merge attempt" 0 "$(puts)"

case_name="review_required_before_retried_merge_refused"
make_fixture c25 1.9.0 "- Fixed bug (#608)." false
STUB_MERGE_LAG_ONCE=1 STUB_LAG_REQUIRE_REVIEW=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 1 "$rc"
assert_contains "msg" "re-run 'codeo release v1.9.1'" "$err"
assert_not_contains "not a bypass failure" "cannot bypass" "$err"
assert_eq "one merge attempt" 1 "$(puts)"
assert_contains "last status" "state=error" "$(last_status)"

case_name="unparseable_base_ruleset_refused"
make_fixture c26 1.9.0 "- Fixed bug (#608)." false
mkdir -p "$work/.github/rulesets"
echo 'not json' >"$work/.github/rulesets/default-branch.json"
git -C "$work" add -A && git -C "$work" commit -qm "broken ruleset" && git -C "$work" push -q origin main
STUB_REVIEW_DECISION=REVIEW_REQUIRED CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 1 "$rc"
assert_contains "msg" "requireApproval" "$err"
assert_eq "no merge attempt" 0 "$(puts)"

# --- Case 19: #682 solo bypass gap regressions in release.sh ---
case_name="base_commit_during_post_approval_bypass_exits_3_and_does_not_merge"
make_fixture c32 1.9.0 "- Fixed bug (#608)." false
STUB_REVIEW_DECISION=REVIEW_REQUIRED STUB_BYPASS_MOVE_MAIN_ON_CALL=2 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 3 "$rc"
assert_contains "msg" "moved from" "$err"
assert_eq "no merge attempt" 0 "$(puts)"

case_name="base_commit_during_retry_bypass_exits_3_and_resets_pending"
make_fixture c36 1.9.0 "- Fixed bug (#608)." false
STUB_REVIEW_DECISION=REVIEW_REQUIRED STUB_MERGE_LAG_ONCE=1 STUB_BYPASS_MOVE_MAIN_ON_CALL=3 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 3 "$rc"
assert_contains "msg" "moved from" "$err"
assert_eq "one merge attempt" 1 "$(puts)"
assert_contains "reset to pending" "state=pending" "$(last_status)"

case_name="head_moved_during_post_approval_bypass_exits_3"
make_fixture c33 1.9.0 "- Fixed bug (#608)." false
STUB_REVIEW_DECISION=REVIEW_REQUIRED STUB_BYPASS_MOVE_HEAD_LATER=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 3 "$rc"
assert_contains "msg" "head moved" "$err"
assert_eq "no merge attempt" 0 "$(puts)"

case_name="classic_protection_enforce_admins_refused_before_gate"
make_fixture c34 1.9.0 "- Fixed bug (#608)." false
STUB_REVIEW_DECISION=REVIEW_REQUIRED STUB_CLASSIC_ENFORCE_ADMINS=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 1 "$rc"
assert_contains "msg" "classic branch protection" "$err"
assert_not_contains "gate not run" "run 777" "$(cat "$logdir/gate.log" 2>/dev/null || true)"
assert_eq "no merge attempt" 0 "$(puts)"

case_name="unreadable_bypass_read_reports_infra_error_not_review_refusal"
make_fixture c35 1.9.0 "- Fixed bug (#608)." false
STUB_BYPASS_PR_FAIL=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 1 "$rc"
assert_contains "infra msg" "could not check the review bypass" "$err"
assert_not_contains "not review refusal" "needs a review" "$err"
assert_eq "no merge attempt" 0 "$(puts)"

case_name="unreadable_bypass_read_after_approval_reports_infra_and_sets_error"
make_fixture c37 1.9.0 "- Fixed bug (#608)." false
STUB_REVIEW_DECISION=REVIEW_REQUIRED STUB_BYPASS_PR_FAIL_LATER=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "rc" 1 "$rc"
assert_contains "infra msg" "could not check the review bypass" "$err"
assert_not_contains "not review refusal" "needs a review" "$err"
assert_contains "last status error" "state=error" "$(last_status)"
assert_eq "no merge attempt" 0 "$(puts)"

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
