#!/usr/bin/env bash
# Structural checks on .github/workflows/ci.yml (issue #408), read as text: the required check `tests` is an
# aggregator behind a `containers` job and a matrix of N shards of tests/run.sh. Each case is a function
# named in the final cases=( ... ) array.
#
#   bash tests/ci-workflow.test.sh
#
# Exits 0 and prints "all cases passed" when every case holds; prints one "FAIL <case>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
ci="$repo/.github/workflows/ci.yml"
ruleset="$repo/.github/rulesets/main-checks.json"

b=""
failures=0
current=""

# fail <message>: record one failure against the running case.
fail() {
    printf 'FAIL %s: %s\n' "$current" "$1"
    failures=$((failures + 1))
}

# job_block <job>: the lines of one job (its key sits at two spaces), comment lines dropped.
job_block() {
    awk -v job="$1" '$0 == "  " job ":" { on = 1; next } on && /^  [A-Za-z_-]+:/ { exit } on && $0 !~ /^[[:space:]]*#/ { print }' "$ci"
}

# need_job <job>: sets $b to the block of <job>; records a failure and returns 1 when the job is absent.
# (Not run in a subshell, so the failure count survives.)
need_job() {
    b=$(job_block "$1")
    if [[ -z $b ]]; then
        fail "ci.yml has no job named $1"
        return 1
    fi
}

tests_job_is_an_aggregator_that_always_runs() {
    need_job tests || return 0
    grep -Eq '^    needs: \[containers, shard, shellcheck\]$' <<<"$b" || fail "tests does not have needs: [containers, shard, shellcheck]"
    grep -Eq '^    if: always\(\)$' <<<"$b" || fail "tests does not have if: always()"
    ! grep -q 'continue-on-error' <<<"$b" || fail "tests sets continue-on-error"
}

tests_job_requires_every_result_to_be_success() {
    need_job tests || return 0
    grep -Fq 'needs.containers.result' <<<"$b" || fail "tests does not read needs.containers.result"
    grep -Fq 'needs.shard.result' <<<"$b" || fail "tests does not read needs.shard.result"
    grep -Eq '"\$CONTAINERS" == success' <<<"$b" || fail "tests does not compare \$CONTAINERS to success"
    grep -Eq '"\$SHARDS" == success' <<<"$b" || fail "tests does not compare \$SHARDS to success"
    grep -Fq 'needs.shellcheck.result' <<<"$b" || fail "tests does not read needs.shellcheck.result"
    grep -Eq '"\$SHELLCHECK" == success' <<<"$b" || fail "tests does not compare \$SHELLCHECK to success"
}

containers_job_checks_the_rendered_files() {
    need_job containers || return 0
    grep -Eq 'run: bash scripts/containers\.sh --check$' <<<"$b" || fail "containers does not run bash scripts/containers.sh --check"
}

shard_job_is_a_six_way_matrix_of_run_sh() {
    local list n runn
    need_job shard || return 0
    grep -Eq '^      fail-fast: false$' <<<"$b" || fail "shard does not set fail-fast: false"
    list=$(sed -n 's/^        shard: \[\(.*\)\]$/\1/p' <<<"$b")
    [[ -n $list ]] || { fail "shard has no matrix shard: [...] list"; return 0; }
    n=$(tr ',' '\n' <<<"$list" | grep -c '[0-9]') || n=0
    [[ $n -eq 6 ]] || fail "the matrix lists $n shards, expected 6"
    runn=$(sed -n 's|^ *run: bash tests/run\.sh --shard \${{ matrix\.shard }}/\([0-9][0-9]*\)$|\1|p' <<<"$b")
    [[ -n $runn ]] || { fail "shard has no run: bash tests/run.sh --shard \${{ matrix.shard }}/N line"; return 0; }
    [[ $runn == "$n" ]] || fail "the run line says /$runn but the matrix lists $n shards"
    [[ $runn == 6 ]] || fail "the shard count is $runn, expected 6"
}

shard_job_installs_mandoc() {
    local n_install n_run
    need_job shard || return 0
    grep -Fq 'apt-get install' <<<"$b" && grep -Eq '(^|[[:space:]])mandoc([[:space:]]|$)' <<<"$b" || {
        fail "shard does not install mandoc"
        return 0
    }
    n_install=$(grep -nE '(^|[[:space:]])mandoc([[:space:]]|$)' <<<"$b" | head -1 | cut -d: -f1)
    n_run=$(grep -n 'bash tests/run\.sh --shard' <<<"$b" | head -1 | cut -d: -f1)
    [[ -n $n_install && -n $n_run && $n_install -lt $n_run ]] || fail "mandoc is not installed before tests/run.sh --shard"
}

every_shard_number_is_listed_once() {
    local list n k count
    need_job shard || return 0
    list=$(sed -n 's/^        shard: \[\(.*\)\]$/\1/p' <<<"$b")
    [[ -n $list ]] || { fail "shard has no matrix shard: [...] list"; return 0; }
    n=$(tr ',' '\n' <<<"$list" | grep -c '[0-9]') || n=0
    for ((k = 1; k <= n; k++)); do
        count=$(tr ',' '\n' <<<"$list" | tr -d ' ' | grep -cx "$k") || count=0
        [[ $count -eq 1 ]] || fail "shard $k is listed $count times"
    done
    [[ -z $(tr ',' '\n' <<<"$list" | tr -d ' ' | grep -vx '[0-9][0-9]*' || true) ]] || fail "the matrix holds a non-number"
}

main_checks_ruleset_still_requires_tests() {
    [[ -f $ruleset ]] || { fail "$ruleset is missing"; return 0; }
    jq -e '[.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks[].context] | index("tests") != null' "$ruleset" >/dev/null \
        || fail "main-checks.json does not require the context tests"
}

shellcheck_job_runs_the_pinned_release_with_a_checksum() {
    local ver pin sha
    need_job shellcheck || return 0
    grep -Eq '^    runs-on: ubuntu-latest$' <<<"$b" || fail "shellcheck does not run on ubuntu-latest"
    ver=$(sed -n 's/^ *SHELLCHECK_VERSION: *//p' <<<"$b")
    pin=$(bash "$repo/tools/shellcheck.sh" --pin) || pin=""
    [[ -n $ver && $ver == "$pin" ]] || fail "SHELLCHECK_VERSION '$ver' is not the tools/shellcheck.sh --pin '$pin'"
    sha=$(sed -n 's/^ *SHELLCHECK_SHA256: *//p' <<<"$b")
    [[ $sha =~ ^[0-9a-f]{64}$ ]] || fail "SHELLCHECK_SHA256 is not 64 hex digits"
    grep -Fq 'sha256sum -c' <<<"$b" || fail "shellcheck has no sha256sum -c line"
    grep -Eq 'run: bash tools/shellcheck\.sh$' <<<"$b" || fail "shellcheck does not run bash tools/shellcheck.sh"
    ! grep -q 'continue-on-error' <<<"$b" || fail "shellcheck sets continue-on-error"
}

ruleset_requires_no_new_check() {
    [[ -f $ruleset ]] || { fail "$ruleset is missing"; return 0; }
    jq -e '[.rules[] | select(.type == "required_status_checks") | .parameters.required_status_checks[].context] | sort == ["qc-verdict", "tests"]' "$ruleset" >/dev/null \
        || fail "main-checks.json does not require exactly tests and qc-verdict"
}

macos_job_is_outside_the_aggregator() {
    local needs
    need_job macos || return 0
    grep -Eq '^    runs-on: macos-latest$' <<<"$b" || fail "macos does not run on macos-latest"
    grep -Eq '^    timeout-minutes: [0-9]+$' <<<"$b" || fail "macos has no timeout-minutes"
    ! grep -q 'continue-on-error' <<<"$b" || fail "macos sets continue-on-error"
    grep -Fq 'brew install bash' <<<"$b" || fail "macos does not brew install bash"
    grep -Fq '$(brew --prefix)/bin' <<<"$b" || fail "macos does not put the brew prefix bin on the path"
    grep -Fq 'GITHUB_PATH' <<<"$b" || fail "macos does not append to GITHUB_PATH"
    grep -Fq 'BASH_VERSINFO' <<<"$b" || fail "macos has no bash 4.3 version check"
    grep -Eq 'run: bash tests/mac-check\.sh$' <<<"$b" || fail "macos does not run bash tests/mac-check.sh"
    need_job tests || return 0
    needs=$(grep -E '^    needs:' <<<"$b" || true)
    ! grep -Fq 'macos' <<<"$needs" || fail "the tests job needs macos"
}

mac_check_patterns_each_select_a_test_file() {
    local line pattern out
    line=$(grep -E '^patterns=\(' "$repo/tests/mac-check.sh" || true)
    [[ -n $line ]] || { fail "tests/mac-check.sh has no patterns=( line"; return 0; }
    line=${line#patterns=(}
    line=${line%%)*}
    for pattern in $line; do
        out=$(cd "$repo" && bash tests/run.sh --list "$pattern" 2>/dev/null || true)
        [[ -n $out ]] || fail "mac-check pattern '$pattern' selects no test file"
    done
}

mac_check_runs_every_pattern_in_one_call() {
    local n call
    n=$(grep -c 'tests/run\.sh' "$repo/tests/mac-check.sh" || true)
    [[ $n -eq 1 ]] || fail "tests/mac-check.sh has $n lines naming tests/run.sh, want exactly 1"
    call=$(grep 'tests/run\.sh' "$repo/tests/mac-check.sh" || true)
    grep -Fq '"${patterns[@]}"' <<<"$call" || fail 'the tests/run.sh call does not pass "${patterns[@]}"'
}

mac_check_checks_host_scripts_with_bin_bash_first() {
    local f n_call n_file
    n_call=$(grep -n 'tests/run\.sh' "$repo/tests/mac-check.sh" | head -1 | cut -d: -f1)
    for f in .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/scripts/home-launch.sh .devcontainer/codeo-container.sh .devcontainer/codeo-track.sh .devcontainer/codeo-host.sh .devcontainer/codeo-worktree.sh; do
        grep -Fq "$f" "$repo/tests/mac-check.sh" || { fail "mac-check.sh does not check $f"; continue; }
        n_file=$(grep -nF "$f" "$repo/tests/mac-check.sh" | head -1 | cut -d: -f1)
        [[ -n $n_call && $n_file -lt $n_call ]] || fail "$f is not checked before the suites call"
    done
    grep -Fq '/bin/bash -n' "$repo/tests/mac-check.sh" || fail "mac-check.sh does not run /bin/bash -n"
}

mac_check_runs_every_codeo_command_suite() {
    local line selected f
    line=$(grep -E '^patterns=\(' "$repo/tests/mac-check.sh" || true)
    line=${line#patterns=(}
    line=${line%%)*}
    # shellcheck disable=SC2086  # the patterns are separate words
    selected=$(cd "$repo" && bash tests/run.sh --list $line 2>/dev/null || true)
    for f in "$repo"/tests/codeo-command*.test.sh; do
        [[ "$selected" == *"${f##*/}"* ]] || fail "mac-check does not run ${f##*/}"
    done
}

mac_check_suites_get_default_int_and_quit() {
    local d f out rc=0
    d=$(mktemp -d)
    mkdir -p "$d/tests" "$d/.devcontainer/scripts"
    cp "$repo/tests/mac-check.sh" "$d/tests/"
    for f in codeo-serve.sh codeo-pool.sh scripts/home-launch.sh codeo-container.sh codeo-track.sh codeo-host.sh codeo-worktree.sh; do
        : >"$d/.devcontainer/$f"
    done
    # A signal ignored on entry cannot be trapped, so the handlers only run when it is at its default.
    cat >"$d/tests/run.sh" <<'STUB'
trap 'echo stub: INT delivered' INT
trap 'echo stub: QUIT delivered' QUIT
kill -INT $$
kill -QUIT $$
exit 0
STUB
    out=$(trap '' INT QUIT; bash "$d/tests/mac-check.sh" 2>&1) || rc=$?
    grep -Fxq 'stub: INT delivered' <<<"$out" || fail "the suites run with SIGINT ignored"
    grep -Fxq 'stub: QUIT delivered' <<<"$out" || fail "the suites run with SIGQUIT ignored"
    [[ $rc -eq 0 ]] || fail "mac-check exited $rc with a passing stub: $out"
    echo 'exit 1' >"$d/tests/run.sh"
    rc=0
    out=$(trap '' INT QUIT; bash "$d/tests/mac-check.sh" 2>&1) || rc=$?
    [[ $rc -ne 0 ]] || fail "mac-check exited 0 although the suites failed"
    rm -rf "$d"
}

every_workflow_action_is_sha_pinned() {
    local wf line ref
    for wf in "$repo/.github/workflows/ci.yml" "$repo/.github/workflows/qc-verdict.yml" \
        "$repo/templates/workflows/ci.yml" "$repo/templates/workflows/qc-verdict.yml"; do
        [[ -f $wf ]] || { fail "missing workflow $wf"; continue; }
        while IFS= read -r line; do
            [[ $line =~ ^[[:space:]]*# ]] && continue
            if [[ $line =~ ^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*(.+)$ ]]; then
                ref=${BASH_REMATCH[2]}
                ref=${ref%%#*}
                ref=${ref#"${ref%%[![:space:]]*}"}
                ref=${ref%"${ref##*[![:space:]]}"}
                [[ $ref == ./* ]] && continue
                [[ $ref =~ ^[^@[:space:]]+@[0-9a-f]{40}$ ]] || fail "$wf has unpinned uses: $ref"
            fi
        done <"$wf"
    done
}

cases=(tests_job_is_an_aggregator_that_always_runs tests_job_requires_every_result_to_be_success
    containers_job_checks_the_rendered_files shard_job_is_a_six_way_matrix_of_run_sh
    shard_job_installs_mandoc
    every_shard_number_is_listed_once main_checks_ruleset_still_requires_tests
    shellcheck_job_runs_the_pinned_release_with_a_checksum ruleset_requires_no_new_check
    macos_job_is_outside_the_aggregator mac_check_patterns_each_select_a_test_file
    mac_check_runs_every_pattern_in_one_call mac_check_checks_host_scripts_with_bin_bash_first
    mac_check_runs_every_codeo_command_suite mac_check_suites_get_default_int_and_quit
    every_workflow_action_is_sha_pinned)
for c in "${cases[@]}"; do
    current=$c
    "$c"
done

if [[ $failures -ne 0 ]]; then
    exit 1
fi
echo "all cases passed"
