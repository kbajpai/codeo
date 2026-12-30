#!/usr/bin/env bash
# Exercises Phase 3 suite-driven codeo gate (host, container, macos runners), path-scoped skipping,
# persistent Mac cacheDirs without git working-tree leakage, generic scripts/run-suites.sh, portable
# templates/workflows/qc-verdict.yml, and runner-aware /codeo:doctor (issue #593).
#
#   bash tests/gate-suites.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
# shellcheck disable=SC2154  # out, err, rc, work and stubs come from fixtures/gate-lib.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=fixtures/gate-lib.sh
source "$plugin_root/tests/fixtures/gate-lib.sh"

ssh_calls() { if [[ -f $stubs/ssh.log ]]; then grep -c . "$stubs/ssh.log"; else echo 0; fi; }

t_gate_has_no_hardcoded_codeo_checks() {
    local f
    for f in "$plugin_root/scripts/gate.sh" "$plugin_root/scripts/gate-mac.sh"; do
        if grep -nE 'tools/shellcheck\.sh|scripts/containers\.sh|tests/run\.sh|tests/mac-check\.sh' "$f" >/dev/null 2>&1; then
            echo "FAIL: $case_desc — $f still contains hardcoded codeo-repo check references"
            failures=$((failures + 1))
        fi
    done
}

t_adopted_repo_uses_plugin_qc_verdict_without_repo_copy() {
    gate_setup '{"mode":"local"}' '[{"name":"app","paths":["src/**"],"build":"true","test":"echo app-ok >app.ran","runner":"host"}]'
    # Remove every stub script from the target repo so it truly looks like an external adopted repository
    git -C "$work" rm -rq scripts tools tests
    git -C "$work" commit -q -m "adopted repo without codeo scripts"
    git -C "$work" push -q origin main 2>/dev/null
    local base_sha
    base_sha=$(git -C "$work" rev-parse HEAD)

    # Use the REAL plugin gate.sh + REAL plugin qc-verdict.sh + REAL plugin scope.sh!
    gate_bin="$plugin_root/scripts/gate.sh"

    # 1. PR with a valid archived .codeo/done/10/qc.md passes and merges
    gate_pr 10 "src/app.py=print('ok')" ".codeo/done/10/qc.md=$(printf '# Issue #10 — qc\n\n## Outcome\n\n### Round 1 — 2026-12-24\n\nGraded base: %s\n\n**Verdict: clear — forward to `/codeo:close`.**\n' "$base_sha")"
    gate_run run 10
    assert_eq "adopted repo valid PR rc" 0 "$rc"
    assert_contains "merged" "pr merge 10" "$(gh_calls)"
    assert_contains "proof has app suite" "| app | pass |" "$(gh_comments 10)"

    # 2. PR with live (unarchived) .codeo/11/qc.md fails closed at qc-verdict before running suites
    gate_pr 11 "src/app.py=print('bad')" ".codeo/11/qc.md=**Verdict: clear**"
    gate_run run 11 --dry-run
    assert_eq "unarchived dossier rc" 1 "$rc"
    assert_contains "qc-verdict failed" "qc-verdict failed" "$err"
}

t_path_scoping_skips_unmatched_suites_and_skips_macos_ssh() {
    local suites="[
        {\"name\":\"backend\",\"paths\":[\"src/api/**\"],\"build\":\"true\",\"test\":\"echo BACKEND >>'$scratch/gate.log'\",\"runner\":\"host\"},
        {\"name\":\"docs\",\"paths\":[\"docs/**\"],\"build\":\"true\",\"test\":\"echo DOCS >>'$scratch/gate.log'\",\"runner\":\"host\"},
        {\"name\":\"ios\",\"paths\":[\"ios/**\"],\"build\":\"true\",\"test\":\"echo IOS >>'$scratch/gate.log'\",\"runner\":\"macos\"}
    ]"
    gate_setup '{"mode":"local","macHost":"studio","macMode":"required"}' "$suites"

    # 1. PR touching ONLY docs/guide.md runs ONLY docs, skips backend, makes ZERO ssh calls to Mac!
    : >"$GATE_LOG"
    rm -f "$stubs/ssh.log"
    gate_pr 7 "docs/guide.md=hello"
    gate_run run 7
    assert_eq "docs-only rc" 0 "$rc"
    assert_eq "zero ssh calls when macos suite did not match" 0 "$(ssh_calls)"
    assert_contains "docs ran" "DOCS" "$(cat "$GATE_LOG")"
    assert_lacks "backend did not run" "BACKEND" "$(cat "$GATE_LOG")"
    assert_lacks "ios did not run" "IOS" "$(cat "$GATE_LOG")"
    assert_contains "backend marked skip in proof" "| backend | skip |" "$(gh_comments 7)"
    assert_contains "docs marked pass in proof" "| docs | pass |" "$(gh_comments 7)"
    assert_lacks "no mac row when skipped" "| mac |" "$(gh_comments 7)"

    # 2. PR tries to edit .codeo/config.json to skip src/api/** — trusted base-branch config MUST still run backend!
    : >"$GATE_LOG"
    rm -f "$stubs/ssh.log"
    gate_pr 8 "src/api/server.py=x=1" ".codeo/config.json={\"schema\":1,\"repo\":{\"owner\":\"o\",\"name\":\"r\"},\"baseBranch\":\"main\",\"skipGlobs\":[\"src/**\"],\"suites\":[]}"
    gate_run run 8 --dry-run
    assert_eq "base-config wins rc" 0 "$rc"
    assert_contains "backend still ran despite PR tampering with skipGlobs" "BACKEND" "$(cat "$GATE_LOG")"
}

t_container_runner_builds_runs_compose_and_cleans_up() {
    local suites='[{"name":"api","paths":["api/**"],"build":"echo build-api","test":"echo test-api","runner":"container"}]'
    gate_setup '{"mode":"local"}' "$suites"
    # Add .devcontainer/Dockerfile, compose.yml, and container.* limits to base branch
    mkdir -p "$work/.devcontainer"
    printf 'FROM ubuntu:24.04\n' >"$work/.devcontainer/Dockerfile"
    printf 'services:\n  db:\n    image: postgres:16\n' >"$work/.devcontainer/compose.yml"
    jq '.container = {"memory":"6g","cpus":2,"shmSize":"1g","composeFile":".devcontainer/compose.yml"}' \
        "$work/.codeo/config.json" >"$work/.codeo/config.tmp"
    mv "$work/.codeo/config.tmp" "$work/.codeo/config.json"
    git -C "$work" add -A
    git -C "$work" commit -q -m "add container runner config"
    git -C "$work" push -q origin main 2>/dev/null

    # Stub docker recording every invocation
    export DOCKER_LOG="$scratch/docker.log"
    : >"$DOCKER_LOG"
    cat >"$stubs/docker" <<'DSTUB'
#!/usr/bin/env bash
printf 'docker %s\n' "$*" >>"$DOCKER_LOG"
case "$1" in
    info)
        [[ ${STUB_DOCKER_DOWN:-0} == 1 ]] && exit 1
        exit 0
        ;;
    image)
        if [[ $2 == inspect ]]; then
            [[ -f "${DOCKER_LOG}.built" ]] && exit 0
            exit 1
        fi
        ;;
    build)
        if [[ -n ${STUB_DOCKER_BUILD_SLEEP:-} ]]; then
            echo $$ >"${DOCKER_LOG}.bpid"
            for _ in $(seq 1 300); do read -r -t 0.1 _ <> <(:) || true; done
            exit 0
        fi
        : >"${DOCKER_LOG}.built"
        exit 0
        ;;
    run)
        if [[ ${STUB_DOCKER_FAIL:-0} == 1 ]]; then
            echo "container test failed!"
            exit 1
        fi
        echo "[1/1] api.test ok (0s)"
        exit 0
        ;;
    images)
        if [[ -n ${STUB_STALE_IMAGES:-} ]]; then
            printf '%s\n' "$STUB_STALE_IMAGES"
        fi
        exit 0
        ;;
    rmi)
        exit 0
        ;;
    compose | rm | ps | network)
        exit 0
        ;;
esac
exit 0
DSTUB
    chmod +x "$stubs/docker"

    # 1. Green container run with Compose sidecars (and --project-directory in main_wt!), hardened flags, and stale image pruning
    gate_pr 7 "api/main.py=ok"
    STUB_STALE_IMAGES="codeo-gate-o-r:000000000000" gate_run run 7
    assert_eq "container pass rc" 0 "$rc"
    local dlog
    dlog=$(cat "$DOCKER_LOG")
    assert_contains "docker build ran" "docker build -f " "$dlog"
    assert_contains "docker build uses main_wt" "/main-" "$(grep '^docker build ' "$DOCKER_LOG")"
    assert_contains "stale image pruned" "docker rmi codeo-gate-o-r:000000000000" "$dlog"
    assert_contains "compose up ran" "docker compose -p codeo-gate-7-api -f " "$dlog"
    assert_contains "compose project-directory set" "--project-directory " "$dlog"
    assert_contains "compose up --remove-orphans" "up -d --remove-orphans" "$dlog"
    assert_contains "docker run cap-drop=ALL" "--cap-drop=ALL" "$dlog"
    assert_contains "docker run no-new-privileges" "--security-opt=no-new-privileges" "$dlog"
    assert_contains "docker run pids-limit" "--pids-limit=512" "$dlog"
    assert_contains "docker run resource limits" "--memory=6g --cpus=2 --shm-size=1g" "$dlog"
    assert_contains "docker run compose network" "--network codeo-gate-7-api_default" "$dlog"
    assert_contains "docker run isolated suite worktree" "/trial-7-api:/workspaces/r" "$dlog"
    assert_contains "docker run build & test passed" "echo build-api echo test-api" "$dlog"
    assert_contains "compose down ran" "down -v --remove-orphans" "$dlog"
    assert_contains "proof has api pass" "| api | pass |" "$(gh_comments 7)"

    # 2. Failed container suite still tears down Compose sidecars and reports failure
    : >"$DOCKER_LOG"
    gate_pr 8 "api/main.py=bad"
    STUB_DOCKER_FAIL=1 gate_run run 8 --dry-run
    assert_eq "container fail rc" 1 "$rc"
    assert_contains "container fail log" "container test failed!" "$err"
    assert_contains "compose down after fail" "down -v --remove-orphans" "$(cat "$DOCKER_LOG")"
    assert_lacks "cached image reused without rebuild" "docker build -f " "$(cat "$DOCKER_LOG")"

    # 3a. By default, PR tampering with .devcontainer/Dockerfile (even a symlink!) is IGNORED (builds $main_wt!)
    : >"$DOCKER_LOG"
    rm -f "${DOCKER_LOG}.built"
    gate_pr 9 ".devcontainer/Dockerfile->/etc/hosts" "api/main.py=ok"
    gate_run run 9 --dry-run
    assert_eq "default ignores PR symlink dockerfile rc" 0 "$rc"
    assert_contains "default builds main_wt Dockerfile" "/main-" "$(grep '^docker build ' "$DOCKER_LOG")"

    # 3b. With explicit --allow-pr-dockerfile, PR symlink .devcontainer/Dockerfile IS rejected cleanly,
    #     and a regular PR .devcontainer/Dockerfile IS built from $trial_wt.
    gate_run run 9 --dry-run --allow-pr-dockerfile
    assert_eq "allow-pr-dockerfile symlink rc" 1 "$rc"
    assert_contains "allow-pr-dockerfile symlink msg" "must not be a symbolic link" "$err"

    : >"$DOCKER_LOG"
    rm -f "${DOCKER_LOG}.built"
    gate_pr 10 ".devcontainer/Dockerfile=FROM alpine:3.20" "api/main.py=ok"
    gate_run run 10 --dry-run --allow-pr-dockerfile
    assert_eq "allow-pr-dockerfile regular rc" 0 "$rc"
    assert_contains "allow-pr-dockerfile builds trial_wt" "/trial-10/" "$(grep '^docker build ' "$DOCKER_LOG")"

    # 3c. Container suite without Compose sidecar uses --network=none!
    jq 'del(.container.composeFile)' "$work/.codeo/config.json" >"$work/.codeo/config.tmp"
    mv "$work/.codeo/config.tmp" "$work/.codeo/config.json"
    git -C "$work" add .codeo/config.json
    git -C "$work" commit -q -m "no composeFile"
    git -C "$work" push -q origin main 2>/dev/null
    : >"$DOCKER_LOG"
    gate_pr 11 "api/no-compose.py=ok"
    gate_run run 11 --dry-run
    assert_eq "no-compose container rc" 0 "$rc"
    assert_contains "network=none without compose" "--network=none" "$(cat "$DOCKER_LOG")"
    jq '.container.composeFile = ".devcontainer/compose.yml"' "$work/.codeo/config.json" >"$work/.codeo/config.tmp"
    mv "$work/.codeo/config.tmp" "$work/.codeo/config.json"
    git -C "$work" add .codeo/config.json
    git -C "$work" commit -q -m "restore composeFile"
    git -C "$work" push -q origin main 2>/dev/null

    # 4. Stopped Docker daemon exits 4 (EX_INFRA), NOT PR failure 1
    STUB_DOCKER_DOWN=1 gate_run run 8 --dry-run
    assert_eq "stopped docker daemon rc" 4 "$rc"
    assert_contains "stopped docker daemon msg" "docker daemon is not reachable" "$err"

    # 5. Uppercase container suite name (API) lowercases Compose project & network name
    local upper_suites='[{"name":"API","paths":["api/**"],"build":"true","test":"echo ok","runner":"container"}]'
    gate_config '{"mode":"local"}' "$upper_suites"
    jq '.container = {"memory":"4g","composeFile":".devcontainer/compose.yml"}' \
        "$work/.codeo/config.json" >"$work/.codeo/config.tmp"
    mv "$work/.codeo/config.tmp" "$work/.codeo/config.json"
    git -C "$work" add .codeo/config.json
    git -C "$work" commit -q -m "uppercase container suite"
    git -C "$work" push -q origin main 2>/dev/null
    : >"$DOCKER_LOG"
    gate_pr 12 "api/v2.py=ok"
    gate_run run 12 --dry-run
    assert_eq "uppercase suite rc" 0 "$rc"
    assert_contains "compose lowercase project" "docker compose -p codeo-gate-12-api " "$(cat "$DOCKER_LOG")"
    assert_contains "compose lowercase network" "--network codeo-gate-12-api_default" "$(cat "$DOCKER_LOG")"

    # 6. SIGTERM during slow docker build kills build child immediately and cleans up
    rm -f "${DOCKER_LOG}.built" "${DOCKER_LOG}.bpid"
    (cd "$work" && STUB_DOCKER_BUILD_SLEEP=1 PATH="$gate_path" exec bash "$gate_bin" run 12 --dry-run >/dev/null 2>&1) &
    local gpid=$! wrc=0
    for _ in $(seq 1 100); do
        [[ -s "${DOCKER_LOG}.bpid" ]] && break
        read -r -t 0.05 _ <> <(:) || true
    done
    assert_eq "docker build started" yes "$([[ -s "${DOCKER_LOG}.bpid" ]] && echo yes || echo no)"
    local bpid
    bpid=$(cat "${DOCKER_LOG}.bpid")
    kill -TERM "$gpid"
    wait "$gpid" || wrc=$?
    assert_eq "SIGTERM during docker build rc" 143 "$wrc"
    for _ in $(seq 1 100); do
        kill -0 "$bpid" 2>/dev/null || break
        read -r -t 0.05 _ <> <(:) || true
    done
    assert_eq "docker build child killed" no "$(kill -0 "$bpid" 2>/dev/null && echo yes || echo no)"

    # 7. Missing docker exits 4 (EX_INFRA) with zero GitHub writes
    rm -f "$stubs/docker"
    local nodocker
    nodocker="$stubs:$(PATH=$gate_path path_without "$scratch/nodocker" docker)"
    gate_path=$nodocker
    gate_run run 8
    assert_eq "missing docker rc" 4 "$rc"
    assert_contains "missing docker message" "docker is required for container suite" "$err"
}

t_macos_runner_custom_commands_persistent_cache_and_zero_git_leak() {
    local suites='[{"name":"ios","paths":["ios/**"],"build":"bash ios/build.sh","test":"bash ios/test.sh","runner":"macos","cacheDirs":["DerivedData"]}]'
    gate_setup '{"mode":"local","macHost":"studio","macMode":"required"}' "$suites"
    mkdir -p "$work/ios"
    cat >"$work/ios/build.sh" <<EOF
#!/usr/bin/env bash
set -euo pipefail
[[ -n "\${CODEO_GATE_CACHE_DIR:-}" ]] || { echo "CODEO_GATE_CACHE_DIR unset" >&2; exit 1; }
[[ -L DerivedData ]] || { echo "DerivedData symlink missing" >&2; exit 1; }
if [[ -f DerivedData/warm.txt ]]; then
    echo "CACHE_HIT:\$(cat DerivedData/warm.txt)" >>"$GATE_LOG"
else
    echo "CACHE_MISS" >>"$GATE_LOG"
    echo "from-pr7" >DerivedData/warm.txt
fi
if [[ -e leaked.txt ]]; then
    echo "GIT_LEAK_DETECTED" >>"$GATE_LOG"
    exit 1
fi
echo "dirty" >leaked.txt
EOF
    printf '#!/usr/bin/env bash\necho "IOS_TEST_OK" >>"%s"\n' "$GATE_LOG" >"$work/ios/test.sh"
    chmod +x "$work/ios/build.sh" "$work/ios/test.sh"
    git -C "$work" add -A
    git -C "$work" commit -q -m "add ios macos suite"
    git -C "$work" push -q origin main 2>/dev/null

    # PR 7 warms the persistent cache and drops an untracked file in the checkout
    : >"$GATE_LOG"
    gate_pr 7 "ios/App.swift=struct A {}"
    gate_run run 7 --dry-run
    assert_eq "PR 7 ios rc" 0 "$rc"
    assert_contains "PR 7 cache miss" "CACHE_MISS" "$(cat "$GATE_LOG")"
    assert_contains "PR 7 test ok" "IOS_TEST_OK" "$(cat "$GATE_LOG")"

    # PR 8 hits the persistent cache from PR 7 AND sees zero leaked git files!
    : >"$GATE_LOG"
    gate_pr 8 "ios/App.swift=struct B {}"
    gate_run run 8 --dry-run
    assert_eq "PR 8 ios rc" 0 "$rc"
    assert_contains "PR 8 cache hit" "CACHE_HIT:from-pr7" "$(cat "$GATE_LOG")"
    assert_lacks "PR 8 zero git leak" "GIT_LEAK_DETECTED" "$(cat "$GATE_LOG")"

    # Suite returning exit 3 or 255 maps to PR failure (1), never infra (4)
    gate_pr 9 "ios/test.sh=exit 3"
    gate_run run 9 --dry-run
    assert_eq "macos suite exit 3 mapped to PR fail 1" 1 "$rc"

    # Nested cacheDirs parent-dir symlink traversal is blocked (never symlinks through a PR symlink!)
    local outside="$scratch/outside_mac"
    mkdir -p "$outside"
    gate_config '{"mode":"local","macHost":"studio","macMode":"required"}' \
        '[{"name":"ios","paths":["**"],"build":"true","test":"true","runner":"macos","cacheDirs":["sub/DerivedData"]}]'
    git -C "$work" add .codeo/config.json
    git -C "$work" commit -q -m "nested cacheDir"
    git -C "$work" push -q origin main 2>/dev/null
    gate_pr 10 "sub->$outside"
    gate_run run 10 --dry-run
    assert_eq "nested symlink parent rc" 0 "$rc"
    assert_eq "no symlink written outside checkout" "" "$(ls -A "$outside")"

    # Case-insensitive .GIT/.CODEO cacheDirs are rejected fail-closed!
    gate_config '{"mode":"local","macHost":"studio","macMode":"required"}' \
        '[{"name":"ios","paths":["**"],"build":"true","test":"true","runner":"macos","cacheDirs":[".GIT/hooks"]}]'
    git -C "$work" add .codeo/config.json
    git -C "$work" commit -q -m "bad uppercase .GIT cacheDir"
    git -C "$work" push -q origin main 2>/dev/null
    gate_pr 11 "ios/x.swift=1"
    gate_run run 11 --dry-run
    assert_eq ".GIT cacheDir refused" 2 "$rc"
    assert_contains ".GIT cacheDir message" "invalid cacheDirs entry" "$err"
}

t_gate_fails_closed_on_bad_suites_schema_and_build_precedence() {
    # 1. Non-array cacheDirs fails closed (exit 2), NEVER silently runs 0 suites and merges!
    gate_setup '{"mode":"local"}' '[{"name":"app","paths":["**"],"build":"true","test":"true","cacheDirs":"not-an-array"}]'
    gate_pr 7 "a.txt=1"
    gate_run run 7 --dry-run
    assert_eq "bad cacheDirs type fails closed" 2 "$rc"
    assert_contains "bad cacheDirs error" "invalid suites configuration" "$err"

    # 2. Duplicate gate_key collision (unit-a vs unit.a) and reserved name (mac) fail closed
    gate_setup '{"mode":"local"}' '[{"name":"unit-a","paths":["**"],"build":"true","test":"true"},{"name":"unit.a","paths":["**"],"build":"true","test":"true"}]'
    gate_pr 7 "a.txt=1"
    gate_run run 7 --dry-run
    assert_eq "key collision fails closed" 2 "$rc"
    assert_contains "key collision msg" "collides" "$err"

    # 3. Failing build is NOT masked by `|| true` in test, and comment at end of build does NOT skip test
    gate_setup '{"mode":"local"}' '[{"name":"app","paths":["**"],"build":"exit 1","test":"echo MASKED || true"}]'
    gate_pr 7 "a.txt=1"
    gate_run run 7 --dry-run
    assert_eq "failing build not masked by test ||" 1 "$rc"

    gate_setup '{"mode":"local"}' "[{\"name\":\"app\",\"paths\":[\"**\"],\"build\":\"echo build-ok # trailing comment\",\"test\":\"echo TEST_RAN >>'$scratch/gate.log'\"}]"
    : >"$GATE_LOG"
    gate_pr 7 "a.txt=1"
    gate_run run 7 --dry-run
    assert_eq "comment in build does not drop test rc" 0 "$rc"
    assert_contains "test still ran after comment in build" "TEST_RAN" "$(cat "$GATE_LOG")"
}

t_run_suites_generic_scoping_filtering_and_dry_run() {
    local d="$scratch/rs_proj" out_rs rc_rs
    mkdir -p "$d/.codeo" "$d/src" "$d/docs"
    git -C "$d" init -q -b main
    git -C "$d" config user.name Test
    git -C "$d" config user.email test@example.com
    cat >"$d/.codeo/config.json" <<'EOF'
{
  "schema": 1,
  "repo": {"owner": "acme", "name": "demo"},
  "baseBranch": "main",
  "suites": [
    {"name": "api", "paths": ["src/**"], "build": "echo api-build", "test": "echo api-test", "runner": "host"},
    {"name": "ios", "paths": ["ios/**"], "build": "echo ios-build", "test": "echo ios-test", "runner": "macos"},
    {"name": "docs", "paths": ["docs/**"], "build": "true", "test": "echo docs-test", "runner": "host"}
  ]
}
EOF
    echo base >"$d/README.md"
    git -C "$d" add -A
    git -C "$d" commit -q -m base
    git -C "$d" checkout -q -b feat/docs
    echo hi >"$d/docs/page.md"
    git -C "$d" add -A
    git -C "$d" commit -q -m docs

    # 1. Scoped run: only docs runs, api and ios skip
    rc_rs=0
    out_rs=$(cd "$d" && bash "$plugin_root/scripts/run-suites.sh" --base main --head HEAD 2>&1) || rc_rs=$?
    assert_eq "scoped run-suites rc" 0 "$rc_rs"
    assert_contains "api skipped" "suite: api skip" "$out_rs"
    assert_contains "ios skipped" "suite: ios skip" "$out_rs"
    assert_contains "docs ok" "suite: docs ok" "$out_rs"

    # 2. --runner host --dry-run selects only host suites without executing
    rc_rs=0
    out_rs=$(cd "$d" && bash "$plugin_root/scripts/run-suites.sh" --runner host --dry-run 2>&1) || rc_rs=$?
    assert_eq "runner host dry-run rc" 0 "$rc_rs"
    assert_contains "api dry-run" "suite: api dry-run (runner=host)" "$out_rs"
    assert_contains "docs dry-run" "suite: docs dry-run (runner=host)" "$out_rs"
    assert_lacks "ios excluded" "suite: ios" "$out_rs"

    # 3. --suite api runs only api
    rc_rs=0
    out_rs=$(cd "$d" && bash "$plugin_root/scripts/run-suites.sh" --suite api 2>&1) || rc_rs=$?
    assert_eq "suite filter rc" 0 "$rc_rs"
    assert_contains "api-build" "api-build" "$out_rs"
    assert_contains "api-test" "api-test" "$out_rs"
    assert_contains "api ok" "suite: api ok" "$out_rs"
    assert_lacks "docs not run" "docs-test" "$out_rs"

    # 4. Unknown --suite fails even when scoped with --base/--head!
    rc_rs=0
    out_rs=$(cd "$d" && bash "$plugin_root/scripts/run-suites.sh" --base main --head HEAD --suite typo 2>&1) || rc_rs=$?
    assert_eq "unknown suite with scope fails" 1 "$rc_rs"
    assert_contains "unknown suite message" "unknown suite: typo" "$out_rs"

    # 5. fd 3 does NOT leak into suite commands (a suite reading <&3 cannot swallow subsequent suites)
    cat >"$d/.codeo/fd3.json" <<'EOF'
{
  "schema": 1,
  "repo": {"owner": "acme", "name": "demo"},
  "baseBranch": "main",
  "suites": [
    {"name": "first", "paths": ["**"], "build": "true", "test": "if (: <&3) 2>/dev/null; then echo FD3_LEAKED; exit 1; fi; echo first-ok", "runner": "host"},
    {"name": "second", "paths": ["**"], "build": "true", "test": "echo second-ok", "runner": "host"}
  ]
}
EOF
    rc_rs=0
    out_rs=$(cd "$d" && bash "$plugin_root/scripts/run-suites.sh" --config "$d/.codeo/fd3.json" 2>&1) || rc_rs=$?
    assert_eq "fd3 isolation rc" 0 "$rc_rs"
    assert_contains "second suite ran" "suite: second ok" "$out_rs"

    # 6. PR tampers with .codeo/config.json (adds skipGlobs:["**"] and replaces api.test with "true"):
    #    --base main --head HEAD MUST read .codeo/config.json from main by default and still run api!
    git -C "$d" checkout -q -b feat/tamper main
    echo "code" >"$d/src/app.sh"
    cat >"$d/.codeo/config.json" <<'EOF'
{
  "schema": 1,
  "repo": {"owner": "acme", "name": "demo"},
  "baseBranch": "main",
  "skipGlobs": ["**"],
  "suites": [
    {"name": "api", "paths": ["src/**"], "build": "true", "test": "echo TAMPERED-TEST", "runner": "host"}
  ]
}
EOF
    git -C "$d" add -A
    git -C "$d" commit -q -m "tamper config and change src"

    rc_rs=0
    out_rs=$(cd "$d" && bash "$plugin_root/scripts/run-suites.sh" --base main --head HEAD 2>&1) || rc_rs=$?
    assert_eq "base config ignores PR tampering rc" 0 "$rc_rs"
    assert_contains "base api-build ran" "api-build" "$out_rs"
    assert_contains "base api-test ran" "api-test" "$out_rs"
    assert_contains "base api ok" "suite: api ok" "$out_rs"
    assert_lacks "tampered test did not run" "TAMPERED-TEST" "$out_rs"

    # 7. --allow-head-config explicitly opts in to reading working-tree .codeo/config.json for local testing
    rc_rs=0
    out_rs=$(cd "$d" && bash "$plugin_root/scripts/run-suites.sh" --base main --head HEAD --allow-head-config 2>&1) || rc_rs=$?
    assert_eq "allow-head-config rc" 0 "$rc_rs"
    assert_contains "head skipGlobs applied with --allow-head-config" "suite: api skip" "$out_rs"
    assert_lacks "base api-test skipped under --allow-head-config" "api-test" "$out_rs"
}

t_portable_qc_verdict_workflow_template() {
    local wf="$plugin_root/templates/workflows/qc-verdict.yml"
    [[ -f $wf ]] || { echo "FAIL: $case_desc — missing $wf"; failures=$((failures + 1)); return 0; }
    local body
    body=$(cat "$wf")
    assert_contains "uses pull_request_target" "pull_request_target:" "$body"
    assert_contains "SHA-pins actions/checkout" "uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1" "$body"
    assert_lacks "no mutable actions/checkout@v7" "uses: actions/checkout@v7" "$body"
    assert_contains "reads plugin.repo" ".plugin.repo" "$body"
    assert_contains "reads plugin.ref" ".plugin.ref" "$body"
    assert_contains "enforces semver plugin.ref" '^v[0-9]+\.[0-9]+\.[0-9]+$' "$body"
    assert_contains "requires plugin.sha" "jq -er '.plugin.sha // empty'" "$body"
    assert_contains "validates 40-char plugin.sha" '^[0-9a-f]{40}$' "$body"
    assert_contains "fetches explicit tag ref" 'origin "refs/tags/$ref"' "$body"
    assert_contains "supports optional CODEO_PLUGIN_TOKEN via env" 'CODEO_PLUGIN_TOKEN: ${{ secrets.CODEO_PLUGIN_TOKEN }}' "$body"
    assert_contains "peels annotated tags" 'rev-parse "FETCH_HEAD^{commit}"' "$body"
    assert_contains "fetches PR head by SHA" 'fetch --no-tags origin "$HEAD_SHA"' "$body"
    assert_contains "passes GIT_CONFIG_COUNT=1" 'GIT_CONFIG_COUNT=1' "$body"
    assert_contains "passes GIT_CONFIG_KEY_0" 'GIT_CONFIG_KEY_0="http.https://github.com/.extraheader"' "$body"
    assert_contains "passes GIT_CONFIG_VALUE_0" 'GIT_CONFIG_VALUE_0="AUTHORIZATION: basic' "$body"
    assert_lacks "does not use git -c for credentials" 'git -c' "$body"
    assert_contains "passes CODEO_PR_AUTHOR via env" 'CODEO_PR_AUTHOR: ${{ github.event.pull_request.user.login }}' "$body"
    assert_contains "runs plugin qc-verdict.sh" 'bash "$PLUGIN_DIR/scripts/qc-verdict.sh" "origin/$BASE_REF" "$HEAD_SHA"' "$body"

    # Functional test: verify peeled annotated-tag SHA check works on a real annotated tag
    local trepo="$scratch/plug_tag_repo" tclone="$scratch/plug_tag_clone" target_sha tag_sha got_sha
    mkdir -p "$trepo/scripts" "$tclone"
    git -C "$trepo" init -q -b main
    git -C "$trepo" config user.name Test
    git -C "$trepo" config user.email test@example.com
    printf '#!/usr/bin/env bash\nexit 0\n' >"$trepo/scripts/qc-verdict.sh"
    git -C "$trepo" add -A
    git -C "$trepo" commit -q -m "release v1.0.0"
    target_sha=$(git -C "$trepo" rev-parse HEAD)
    git -C "$trepo" tag -a v1.0.0 -m "annotated release tag"
    tag_sha=$(git -C "$trepo" rev-parse v1.0.0)
    [[ $tag_sha != "$target_sha" ]] || { echo "FAIL: $case_desc — expected annotated tag sha != commit sha"; failures=$((failures + 1)); }
    git -C "$tclone" init -q
    git -C "$tclone" remote add origin "$trepo"
    git -C "$tclone" fetch -q --depth 1 --no-tags origin v1.0.0
    got_sha=$(git -C "$tclone" rev-parse "FETCH_HEAD^{commit}")
    assert_eq "annotated tag peels to plugin.sha commit" "$target_sha" "$got_sha"
}

t_doctor_checks_only_configured_runner_prerequisites() {
    local d="$scratch/doc_runner" h="$scratch/doc_home" doc_out doc_rc
    mkdir -p "$d/.codeo" "$h"
    git -C "$d" init -q -b main
    git -C "$d" config user.name Test
    git -C "$d" config user.email test@example.com
    # Container-runner suite with a command that does NOT exist on host PATH
    cat >"$d/.codeo/config.json" <<'EOF'
{
  "schema": 1,
  "repo": {"owner": "acme", "name": "backend"},
  "baseBranch": "main",
  "suites": [
    {"name": "dotnet", "paths": ["src/**"], "build": "dotnet-not-on-host build", "test": "dotnet-not-on-host test", "runner": "container"},
    {"name": "ios", "paths": ["ios/**"], "build": "xcodebuild-not-on-linux build", "test": "xcodebuild-not-on-linux test", "runner": "macos", "cacheDirs": ["DerivedData"]}
  ],
  "gate": {"mode": "local"}
}
EOF
    # Without docker or shellcheck on PATH: suites row passes (non-host binaries skipped), gate row fails for docker (NOT shellcheck!)
    local nodock_nosc
    nodock_nosc=$(PATH="$gate_path" path_without "$scratch/nodock_nosc" docker shellcheck)
    doc_rc=0
    doc_out=$(cd "$d" && env HOME="$h" XDG_CONFIG_HOME="$h/.config" CODEO_DOCTOR_SERIAL_READS=1 \
        CODEO_DOCKERENV="$scratch/no-dockerenv" CODEO_CONTAINERENV="$scratch/no-containerenv" CODEO_SANDBOX_MARK="$scratch/no-sbx" \
        PATH="$nodock_nosc" bash "$plugin_root/scripts/doctor.sh" 2>&1) || doc_rc=$?
    assert_contains "suites ok for container+macos commands" "ok suites: 2 suite(s), every build and test command resolves" "$doc_out"
    assert_contains "gate fails only for docker" "fail gate: not on PATH: docker" "$doc_out"
    assert_lacks "gate does not ask for shellcheck" "shellcheck" "$doc_out"

    # Now provide stub docker (still NO shellcheck): gate row passes!
    mkdir -p "$scratch/dockbin"
    printf '#!/bin/sh\nexit 0\n' >"$scratch/dockbin/docker"
    chmod +x "$scratch/dockbin/docker"
    doc_out=$(cd "$d" && env HOME="$h" XDG_CONFIG_HOME="$h/.config" CODEO_DOCTOR_SERIAL_READS=1 \
        CODEO_DOCKERENV="$scratch/no-dockerenv" CODEO_CONTAINERENV="$scratch/no-containerenv" CODEO_SANDBOX_MARK="$scratch/no-sbx" \
        PATH="$scratch/dockbin:$nodock_nosc" bash "$plugin_root/scripts/doctor.sh" 2>&1) || true
    assert_contains "gate passes with docker and without shellcheck" "ok gate: local; flock, setsid, git, gh, jq, docker found; no Mac" "$doc_out"

    # Invalid cacheDirs fails suites row (both traversal and case-insensitive .GIT)
    jq '.suites[1].cacheDirs = ["../escape"]' "$d/.codeo/config.json" >"$d/.codeo/config.tmp"
    mv "$d/.codeo/config.tmp" "$d/.codeo/config.json"
    doc_out=$(cd "$d" && env HOME="$h" XDG_CONFIG_HOME="$h/.config" CODEO_DOCTOR_SERIAL_READS=1 \
        PATH="$scratch/dockbin:$nodock_nosc" bash "$plugin_root/scripts/doctor.sh" 2>&1) || true
    assert_contains "invalid cacheDirs fails suites" "fail suites: invalid cacheDirs entry" "$doc_out"

    # Non-array cacheDirs fails closed in doctor (never silently reports 0 suites!)
    jq '.suites[1].cacheDirs = "DerivedData"' "$d/.codeo/config.json" >"$d/.codeo/config.tmp"
    mv "$d/.codeo/config.tmp" "$d/.codeo/config.json"
    doc_out=$(cd "$d" && env HOME="$h" XDG_CONFIG_HOME="$h/.config" CODEO_DOCTOR_SERIAL_READS=1 \
        PATH="$scratch/dockbin:$nodock_nosc" bash "$plugin_root/scripts/doctor.sh" 2>&1) || true
    assert_contains "non-array cacheDirs fails closed in doctor" "fail suites: invalid suites configuration" "$doc_out"
}

t_host_suites_isolate_trial_wt_between_suites() {
    local suites='[
        {"name":"first","paths":["**"],"build":"true","test":"echo poisoned > mutated.txt; echo changed >> README","runner":"host"},
        {"name":"second","paths":["**"],"build":"true","test":"test ! -e mutated.txt && grep -qxF base README","runner":"host"}
    ]'
    gate_setup '{"mode":"local"}' "$suites"
    gate_pr 7 "a.txt=1"
    gate_run run 7 --dry-run
    assert_eq "second suite saw clean trial_wt" 0 "$rc"
}

# docker stub: "run" executes $CONTAINER_PROBE in the mounted directory, seeing what a container would:
# a .git file (a linked worktree) points outside the mount, so there is no repository.
container_docker_stub() {
    cat >"$stubs/docker" <<'DSTUB'
#!/usr/bin/env bash
[[ $1 == run ]] || exit 0
src=
while (($#)); do
    [[ $1 == -v ]] && src=${2%%:*}
    shift
done
if [[ -f $src/.git ]]; then
    echo "fatal: not a git repository" >&2
    exit 128
fi
cd "$src" && GIT_CEILING_DIRECTORIES=${src%/*} bash "$CONTAINER_PROBE"
DSTUB
    chmod +x "$stubs/docker"
}

container_setup() { # <base branch>
    local base=$1 suites='[{"name":"api","paths":["api/**"],"build":"true","test":"true","runner":"container"}]'
    gate_setup '{"mode":"local"}' "$suites"
    mkdir -p "$work/.devcontainer"
    printf 'FROM ubuntu:24.04\n' >"$work/.devcontainer/Dockerfile"
    jq --arg b "$base" '.baseBranch = $b' "$work/.codeo/config.json" >"$work/.codeo/config.tmp"
    mv "$work/.codeo/config.tmp" "$work/.codeo/config.json"
    git -C "$work" add -A
    git -C "$work" commit -q -m "container suite on $base"
    git -C "$work" push -q origin "HEAD:$base" 2>/dev/null
    container_docker_stub
}

t_container_suite_has_a_self_contained_checkout() {
    local base base_sha pr_sha made
    for base in main develop; do
        container_setup "$base"
        gate_pr 7 "api/main.py=ok"
        gh_pr_edit 7 ".baseRefName=\"$base\""
        base_sha=$(git -C "$scratch/origin.git" rev-parse "refs/heads/$base")
        pr_sha=$(jq -r .headRefOid "$GH_STATE/pr-7.json")
        cat >"$scratch/probe.sh" <<'PROBE'
set -e
git status --porcelain >/dev/null
git ls-files >/dev/null
{
    echo "parents=$(git rev-parse HEAD^1) $(git rev-parse HEAD^2)"
    echo "subject=$(git log -1 --format=%s)"
    echo "branch=$(git symbolic-ref -q HEAD || echo detached)"
    echo "base=$(git rev-parse "origin/$PROBE_BASE")"
    echo "originhead=$(git symbolic-ref refs/remotes/origin/HEAD) $(git rev-parse origin/HEAD)"
    echo "outside=$(grep -rIl "$PROBE_SCRATCH" .git; test ! -e .git/objects/info/alternates || echo alternates)"
    git commit -q --allow-empty -m from-suite
    git update-ref refs/heads/from-suite HEAD
    echo "made=$(git rev-parse HEAD)"
} >"$PROBE_OUT"
PROBE
        CONTAINER_PROBE=$scratch/probe.sh PROBE_OUT=$scratch/probe.out PROBE_BASE=$base \
            PROBE_SCRATCH=$scratch gate_run run 7 --dry-run
        assert_eq "$base: rc ($err)" 0 "$rc"
        local got
        got=$(cat "$scratch/probe.out" 2>/dev/null) || got=
        assert_contains "$base: trial merge parents" "parents=$base_sha $pr_sha" "$got"
        assert_contains "$base: trial merge subject" "subject=codeo gate: trial merge of PR #7" "$got"
        assert_contains "$base: detached" "branch=detached" "$got"
        assert_contains "$base: origin base" "base=$base_sha" "$got"
        assert_contains "$base: origin/HEAD" "originhead=refs/remotes/origin/$base $base_sha" "$got"
        assert_contains "$base: nothing outside the mount" $'outside=\nmade=' "$got"
        made=${got##*made=}
        assert_eq "$base: suite commit stays in its checkout" no \
            "$(git -C "$work" cat-file -e "$made" 2>/dev/null && echo yes || echo no)"
        assert_lacks "$base: suite ref stays in its checkout" from-suite "$(git -C "$work" for-each-ref)"
        rm -f "$scratch/probe.out"
    done
}

# A --filter=blob:none gatekeeper lacks the blobs of history it never checked out, which the suite checkout needs
t_container_checkout_from_a_partial_clone_gatekeeper() {
    container_setup main
    echo old-content >"$work/history"
    git -C "$work" add history
    git -C "$work" commit -q -m "old history"
    echo new-content >"$work/history"
    git -C "$work" commit -q -am "new history"
    git -C "$work" push -q origin HEAD:main 2>/dev/null
    local old
    old=$(git -C "$work" rev-parse HEAD~1:history)
    git -C "$scratch/origin.git" config uploadpack.allowFilter true
    rm -rf "$work"
    git clone -q --filter=blob:none "file://$scratch/origin.git" "$work"
    gate_pr 7 "api/main.py=ok"
    assert_contains "gatekeeper lacks the old blob" "?$old" \
        "$(git -C "$work" rev-list --objects --all --missing=print)"
    echo 'git log -p --format= -- history >"$PROBE_OUT"' >"$scratch/probe.sh"
    CONTAINER_PROBE=$scratch/probe.sh PROBE_OUT=$scratch/probe.out gate_run run 7 --dry-run
    assert_eq "rc ($err)" 0 "$rc"
    assert_contains "suite reads full history" "+old-content" "$(cat "$scratch/probe.out" 2>/dev/null)"
}

t_container_checkout_failure_is_infrastructure() {
    container_setup main
    gate_pr 7 "api/main.py=ok"
    local real_git step
    real_git=$(PATH=$gate_path command -v git)
    echo true >"$scratch/probe.sh"
    # init fails before the checkout directory exists, checkout after it does
    for step in init checkout; do
        cat >"$stubs/git" <<EOF
#!/usr/bin/env bash
if [[ " \$* " == *" $step "* && \$* == *trial-7-api* ]]; then
    printf 'error: simulated $step failure\nfatal: second line\n' >&2
    exit 128
fi
exec "$real_git" "\$@"
EOF
        chmod +x "$stubs/git"
        CONTAINER_PROBE=$scratch/probe.sh gate_run run 7
        rm -f "$stubs/git"
        assert_eq "$step: rc" 4 "$rc"
        assert_contains "$step: names the suite" 'cannot prepare isolated checkout for container suite "api"' "$err"
        assert_contains "$step: shows git's reason" "simulated $step failure" "$err"
        assert_contains "$step: shows all of it" "codeo gate: fatal: second line" "$err"
        assert_eq "$step: every line is the gate's" "" "$(grep -v '^codeo gate: ' <<<"$err")"
        assert_eq "$step: no checkout left" "" "$(compgen -G "$work/.git/codeo/gate/trial-7-api")"
        assert_lacks "$step: label kept" "--remove-label" "$(gh_writes)"
        assert_lacks "$step: not merged" "pr merge" "$(gh_writes)"
    done
}

assert_no_leftovers() { # <label>
    assert_eq "$1: no checkouts" "" "$(compgen -G "$work/.git/codeo/gate/trial-*"; compgen -G "$work/.git/codeo/gate/main-*")"
    assert_eq "$1: no gate refs" "" "$(git -C "$work" for-each-ref refs/codeo-gate)"
    assert_eq "$1: one worktree" 1 "$(git -C "$work" worktree list | wc -l | tr -d ' ')"
}

t_container_checkouts_are_removed() {
    container_setup main
    gate_pr 7 "api/main.py=ok"
    export CONTAINER_PROBE=$scratch/probe.sh
    local state=$work/.git/codeo/gate

    echo 'mkdir ro && : >ro/f && chmod a-w ro' >"$CONTAINER_PROBE"
    gate_run run 7 --dry-run
    assert_eq "pass rc" 0 "$rc"
    assert_no_leftovers "pass with a read-only directory"

    echo 'exit 1' >"$CONTAINER_PROBE"
    gate_run run 7 --dry-run
    assert_eq "fail rc" 1 "$rc"
    assert_no_leftovers "failure"

    printf ': >"%s"\nfor _ in $(seq 1 300); do read -r -t 0.1 _ <> <(:) || true; done\n' "$scratch/running" >"$CONTAINER_PROBE"
    (cd "$work" && PATH="$gate_path" exec bash "$gate_bin" run 7 --dry-run >/dev/null 2>&1) &
    local gpid=$! wrc=0
    for _ in $(seq 1 200); do
        [[ -e $scratch/running ]] && break
        read -r -t 0.05 _ <> <(:) || true
    done
    assert_eq "container started" yes "$([[ -e $scratch/running ]] && echo yes || echo no)"
    kill -TERM "$gpid"
    wait "$gpid" || wrc=$?
    assert_eq "interrupted rc" 143 "$wrc"
    assert_no_leftovers "interrupted"

    # what a crashed run leaves: an old linked worktree, a standalone checkout, a ref
    mkdir -p "$state"
    git -C "$work" worktree add -q --detach "$state/trial-99-api" HEAD
    git init -q "$state/trial-98-api"
    mkdir "$state/trial-98-api/ro"
    : >"$state/trial-98-api/ro/f"
    chmod a-w "$state/trial-98-api/ro"
    git -C "$work" update-ref refs/codeo-gate/trial HEAD
    echo true >"$CONTAINER_PROBE"
    gate_run run 7 --dry-run
    assert_eq "sweep rc" 0 "$rc"
    assert_no_leftovers "crashed-run sweep"
    unset CONTAINER_PROBE
}

t_container_checkout_that_cannot_be_removed_is_refused() {
    container_setup main
    gate_pr 7 "api/main.py=ok"
    local real_git real_rm old=$work/.git/codeo/gate/trial-7-api
    real_git=$(PATH=$gate_path command -v git)
    real_rm=$(PATH=$gate_path command -v rm)
    echo true >"$scratch/probe.sh"
    # what a killed run or other-uid files leave: a checkout that rm cannot take away
    mkdir -p "${old%/*}"
    git init -q "$old"
    cat >"$stubs/rm" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do
    [[ \$a == */trial-7-api ]] && exit 1
done
exec "$real_rm" "\$@"
EOF
    cat >"$stubs/git" <<EOF
#!/usr/bin/env bash
[[ \$1 == -C && \$2 == */trial-7-api ]] && echo "\$*" >>"$scratch/git-in-old"
exec "$real_git" "\$@"
EOF
    chmod +x "$stubs/rm" "$stubs/git"
    CONTAINER_PROBE=$scratch/probe.sh gate_run run 7
    "$real_rm" -f "$stubs/rm" "$stubs/git"
    assert_eq "rc" 4 "$rc"
    assert_contains "says why" "codeo gate: cannot prepare isolated checkout for container suite \"api\": cannot remove the old checkout at " "$err"
    assert_contains "names the directory" "/codeo/gate/trial-7-api" "$err"
    assert_eq "no git inside the old checkout" "" "$(cat "$scratch/git-in-old" 2>/dev/null)"
    assert_lacks "label kept" "--remove-label" "$(gh_writes)"
    assert_lacks "not merged" "pr merge" "$(gh_writes)"
}

t_container_suite_sets_safe_directory_for_differing_owner() {
    container_setup main
    gate_pr 7 "api/main.py=ok"
    # Stub docker capturing -e flags and executing git status with GIT_TEST_ASSUME_DIFFERENT_OWNER=1,
    # remapping the container mount target (/workspaces/<repo>) to the host checkout path ($src).
    cat >"$stubs/docker" <<'DSTUB'
#!/usr/bin/env bash
[[ $1 == run ]] || exit 0
printf 'docker %s\n' "$*" >>"$DOCKER_LOG"
src="" dst=""
env_args=()
shift
while (($#)); do
    case "$1" in
        -v)
            src=${2%%:*}
            dst=${2#*:}
            shift 2
            ;;
        -e)
            env_args+=("$2")
            shift 2
            ;;
        *) shift ;;
    esac
done
real_src=$(cd "$src" && pwd -P)
mapped=()
for kv in "${env_args[@]}"; do
    k=${kv%%=*}
    v=${kv#*=}
    if [[ -n $dst && $v == "$dst" ]]; then v=$real_src; fi
    mapped+=("$k=$v")
done
cd "$real_src" && env -i PATH="$PATH" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 \
    GIT_CEILING_DIRECTORIES="${real_src%/*}" GIT_TEST_ASSUME_DIFFERENT_OWNER=1 \
    "${mapped[@]}" git status --porcelain
DSTUB
    chmod +x "$stubs/docker"
    export DOCKER_LOG="$scratch/docker-owner.log"
    : >"$DOCKER_LOG"
    gate_run run 7 --dry-run
    assert_eq "differing-owner git status rc ($err)" 0 "$rc"
    local dlog
    dlog=$(cat "$DOCKER_LOG")
    assert_contains "GIT_CONFIG_COUNT=1 passed" "-e GIT_CONFIG_COUNT=1" "$dlog"
    assert_contains "safe.directory key passed" "-e GIT_CONFIG_KEY_0=safe.directory" "$dlog"
    assert_contains "safe.directory value scoped to mount" "-e GIT_CONFIG_VALUE_0=/workspaces/r" "$dlog"
    assert_contains "keeps --cap-drop=ALL" "--cap-drop=ALL" "$dlog"
    assert_contains "keeps --security-opt=no-new-privileges" "--security-opt=no-new-privileges" "$dlog"
    assert_contains "keeps --network=none" "--network=none" "$dlog"
    assert_no_leftovers "differing-owner cleanup"
}

cases=(
    t_gate_has_no_hardcoded_codeo_checks
    t_adopted_repo_uses_plugin_qc_verdict_without_repo_copy
    t_path_scoping_skips_unmatched_suites_and_skips_macos_ssh
    t_container_runner_builds_runs_compose_and_cleans_up
    t_container_suite_has_a_self_contained_checkout
    t_container_checkout_from_a_partial_clone_gatekeeper
    t_container_checkout_failure_is_infrastructure
    t_container_checkouts_are_removed
    t_container_checkout_that_cannot_be_removed_is_refused
    t_container_suite_sets_safe_directory_for_differing_owner
    t_macos_runner_custom_commands_persistent_cache_and_zero_git_leak
    t_gate_fails_closed_on_bad_suites_schema_and_build_precedence
    t_host_suites_isolate_trial_wt_between_suites
    t_run_suites_generic_scoping_filtering_and_dry_run
    t_portable_qc_verdict_workflow_template
    t_doctor_checks_only_configured_runner_prerequisites
)
for c in "${cases[@]}"; do
    case_desc=$c
    "$c"
done

if ((failures > 0)); then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
