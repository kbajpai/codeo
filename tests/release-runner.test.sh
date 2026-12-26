#!/usr/bin/env bash
# End-to-end tests for scripts/release.sh and `codeo release` host CLI dispatch.
# Runs entirely offline against scratch git repos and stub gh / gate / pins / release tools.
# Portable to Bash 3.2+ (Linux & macOS).
#
#   bash tests/release-runner.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail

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

    mkdir -p "$work/.codeo" "$work/.claude-plugin" "$work/tools" "$work/templates" "$work/changelog.d"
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
    chmod +x "$work/tools/release.sh" "$work/tools/pins.sh"
    printf 'manifest\n' >"$work/templates/containers.manifest"
    printf 'hello\n' >"$work/install.sh"
    printf '# Changelog\n\n## [%s] - 2026-12-20\n\nConfig schema: 1 (unchanged)\n\n- Initial\n' "$cur_ver" >"$work/CHANGELOG.md"
    if [[ -n $frag_body ]]; then
        printf '%s\n' "$frag_body" >"$work/changelog.d/608.md"
    fi

    git -C "$work" add -A
    git -C "$work" commit -qm "initial"
    git -C "$work" push -q -u origin main

    # Stub gh binary supporting auth status, open PR list, PR create, commit status, and squash merge
    # (squash merge actually commits the PR branch tree onto origin's main so rev-parse/tree checks run for real!).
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
if [[ "${1:-}" == "api" ]]; then
    shift
    method="GET"
    endpoint=""
    head_arg=""
    while (($# > 0)); do
        case $1 in
            -X) method=$2; shift 2 ;;
            -f|-F)
                case $2 in
                    head=*) head_arg=${2#head=} ;;
                esac
                shift 2
                ;;
            -*) shift ;;
            *) [[ -z $endpoint ]] && endpoint=$1; shift ;;
        esac
    done
    case "$method $endpoint" in
        "GET repos/"*"/pulls")
            if [[ -f "$logdir/open-prs.json" ]]; then
                cat "$logdir/open-prs.json"
            else
                echo "[]"
            fi
            exit 0
            ;;
        "POST repos/"*"/pulls")
            pr_num=${STUB_NEXT_PR:-777}
            echo "{\"number\":$pr_num,\"html_url\":\"https://github.com/kbajpai/codeo/pull/$pr_num\",\"head\":{\"ref\":\"$head_arg\"}}"
            exit 0
            ;;
        "POST repos/"*"/statuses/"*)
            echo "{\"state\":\"success\"}"
            exit 0
            ;;
        "PUT repos/"*"/pulls/"*"/merge")
            # Simulate a real squash merge on bare origin by merging origin/release/* tree onto origin/main.
            if [[ -n ${STUB_MERGE_MOVE_MAIN:-} ]]; then
                # Optional sabotage: mutate tree differently so verified_tree check must fail closed.
                tmp=$(mktemp -d)
                git clone -q "$origin" "$tmp/c"
                git -C "$tmp/c" config user.name "Test"
                git -C "$tmp/c" config user.email "t@example.com"
                echo "drifted" >"$tmp/c/DRIFT.txt"
                git -C "$tmp/c" add DRIFT.txt
                git -C "$tmp/c" commit -qm "drifted merge"
                git -C "$tmp/c" push -q origin main
                rm -rf "$tmp"
            else
                tmp=$(mktemp -d)
                git clone -q "$origin" "$tmp/c"
                git -C "$tmp/c" config user.name "Test"
                git -C "$tmp/c" config user.email "t@example.com"
                rel_ref=$(git -C "$origin" for-each-ref --format='%(refname:short)' 'refs/heads/release/*' | head -n 1)
                git -C "$tmp/c" fetch -q origin "$rel_ref"
                git -C "$tmp/c" merge --squash -q "origin/$rel_ref"
                git -C "$tmp/c" commit -qm "release squash merge"
                git -C "$tmp/c" push -q origin main
                rm -rf "$tmp"
            fi
            echo "{\"merged\":true}"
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

    # Stub tools/release.sh (prepare creates CHANGELOG section + SHA256SUMS; publish logs args)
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
            printf '# Changelog\n\n## [%s] - 2026-12-25\n\nConfig schema: 1 (unchanged)\n\n- Prepared %s\n\n' "$ver" "$tag"
            tail -n +2 CHANGELOG.md
        } >CHANGELOG.md.new
        mv CHANGELOG.md.new CHANGELOG.md
        printf '{"name":"codeo","version":"%s"}\n' "$ver" >.claude-plugin/plugin.json
        if command -v sha256sum >/dev/null 2>&1; then
            sha256sum install.sh >SHA256SUMS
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
    echo "mode=local"
    exit 0
fi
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

# --- Case 1: --help and --yes rejection ---
case_name="help_and_yes_rejected"
make_fixture c1
run_runner "" --help
assert_eq "help rc" 0 "$rc"
assert_contains "help usage" "usage: codeo release" "$out"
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

# --- Case 4: --preview suggests patch/minor/major cleanly with zero mutation ---
case_name="preview_semver_recommendations"
make_fixture c4_patch 1.9.0 "- Fixed edge case (#608)."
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

# --- Case 6: non-TTY refused without --dry-run ---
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

# --- Case 7: --dry-run runs pins, docs check, prepare, gate --dry-run, cleans up worktree, mutates nothing on origin ---
case_name="dry_run_validates_with_zero_remote_mutation"
make_fixture c7 1.9.0 "- Added feature (#608)."
base_before=$(git -C "$origin" rev-parse main)
run_runner "" --dry-run --date 2026-12-25
assert_eq "dry-run rc" 0 "$rc"
assert_contains "dry-run summary" "=== Release Summary: v1.10.0 ===" "$out"
assert_contains "dry-run done" "dry-run complete for v1.10.0" "$out"
assert_eq "origin main unchanged" "$base_before" "$(git -C "$origin" rev-parse main)"
assert_eq "no release branch on origin" "" "$(git -C "$origin" for-each-ref --format='%(refname)' 'refs/heads/release/*')"
[[ -f "$logdir/pins.log" ]] || fail "pins not run"
[[ -f "$logdir/docs.log" ]] || fail "docs check not run"
[[ -f "$logdir/gate.log" ]] || fail "gate not run"
[[ ! -f "$logdir/wiki.log" ]] || fail "wiki ran during dry-run"
[[ ! -d "$fx/codeo-release-v1.10.0" ]] || fail "dry-run left worktree behind"

# --- Case 8: engineer declines final approval -> exit 1, main/tags/publish/wiki untouched ---
case_name="decline_final_approval_leaves_main_and_publish_untouched"
make_fixture c8 1.9.0 "- Fixed bug (#608)."
base_before=$(git -C "$origin" rev-parse main)
CODEO_RELEASE_CONFIRM=1 run_runner $'\nn\n'
assert_eq "decline rc" 1 "$rc"
assert_contains "summary shown" "=== Release Summary: v1.9.1 ===" "$out"
assert_contains "aborted msg" "aborted by engineer; main, tags, GitHub Releases, and wiki untouched" "$err"
assert_eq "origin main unchanged" "$base_before" "$(git -C "$origin" rev-parse main)"
assert_contains "gate ran with --no-merge" "gate run 777 --no-merge" "$(cat "$logdir/gate.log")"
assert_not_contains "publish not called" "publish" "$(cat "$logdir/release-tool.log")"
[[ ! -f "$logdir/wiki.log" ]] || fail "wiki ran after decline"

# --- Case 9: full happy path (explicit approve) -> gate, status, merge, publish --verified-tree, cleanup, wiki ---
case_name="happy_path_full_release_with_verified_tree_and_wiki"
make_fixture c9 1.9.0 "- Added release skill (#608)." true
CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.10.0 --date 2026-12-25
assert_eq "happy rc" 0 "$rc"
assert_contains "summary shown" "=== Release Summary: v1.10.0 ===" "$out"
assert_contains "published msg" "codeo release: published v1.10.0 at" "$out"
assert_contains "next steps" "codeo update" "$out"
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
# Home checkout fast-forwarded to merged origin/main
assert_eq "home fast-forwarded" "$(git -C "$origin" rev-parse main)" "$(git -C "$work" rev-parse HEAD)"

# --- Case 10: --skip-docs and --skip-pins skip pins, docs check, and wiki hook ---
case_name="skip_docs_and_skip_pins"
make_fixture c10 1.9.0 "- Fixed bug (#608)." true
CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1 --skip-docs --skip-pins
assert_eq "skip flags rc" 0 "$rc"
[[ ! -f "$logdir/pins.log" ]] || fail "pins ran despite --skip-pins"
[[ ! -f "$logdir/docs.log" ]] || fail "docs check ran despite --skip-docs"
[[ ! -f "$logdir/wiki.log" ]] || fail "wiki ran despite --skip-docs"

# --- Case 11: resumability when an open release/v* PR already exists ---
case_name="resumes_open_release_pr"
make_fixture c11 1.9.0 "- Fixed bug (#608)." false
# Pre-create an open release/v1.9.1 branch on origin
tmp_wt="$fx/pre-rel"
git -C "$work" worktree add -q -b release/v1.9.1 "$tmp_wt" origin/main
(cd "$tmp_wt" && STUB_LOGDIR="$logdir" bash "$stubbin/stub-release-tool.sh" prepare v1.9.1 && git add -A && git commit -qm "release v1.9.1" && git push -q -u origin release/v1.9.1)
pre_head=$(git -C "$tmp_wt" rev-parse HEAD)
cat >"$logdir/open-prs.json" <<EOF
[{"number":888,"head":{"ref":"release/v1.9.1","sha":"$pre_head"},"html_url":"https://github.com/kbajpai/codeo/pull/888"}]
EOF
rm -f "$logdir/release-tool.log"
CODEO_RELEASE_CONFIRM=1 run_runner $'y\n'
assert_eq "resume rc" 0 "$rc"
assert_contains "resumed PR #888" "PR #888" "$out"
assert_not_contains "did not re-run prepare" "prepare" "$(cat "$logdir/release-tool.log")"
assert_contains "ran gate on resumed PR" "gate run 888 --no-merge" "$(cat "$logdir/gate.log")"
assert_contains "published resumed PR" "release-tool publish v1.9.1" "$(cat "$logdir/release-tool.log")"

# --- Case 12: origin/main moves during gate -> exit 3, nothing merged ---
case_name="moved_base_during_gate_exits_3"
make_fixture c12 1.9.0 "- Fixed bug (#608)." false
STUB_GATE_MOVE_MAIN=1 CODEO_RELEASE_CONFIRM=1 run_runner $'y\n' v1.9.1
assert_eq "moved base rc" 3 "$rc"
assert_contains "moved base msg" "moved from" "$err"
assert_not_contains "nothing merged" "/merge" "$(cat "$logdir/gh.log")"

# --- Case 13: pin anomaly stops before prepare ---
case_name="pin_anomaly_stops_before_prepare"
make_fixture c13 1.9.0 "- Fixed bug (#608)." false
STUB_PINS_ANOMALY=1 run_runner "" v1.9.1 --dry-run
assert_eq "pin anomaly rc" 1 "$rc"
assert_contains "pin anomaly msg" "requiring engineer confirmation" "$err"
[[ ! -f "$logdir/release-tool.log" ]] || fail "prepare ran after pin anomaly"

# --- Case 14: `codeo release` host CLI dispatches to CODEO_ROOT/scripts/release.sh ---
case_name="codeo_cli_release_dispatch"
make_fixture c14 1.9.0 "- Added CLI test (#608)." false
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

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
