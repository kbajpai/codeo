#!/usr/bin/env bash
# Checks that the two new agy roles, the context map and blind spec tests, run only when the engineer
# asks: no script, hook or lib runs one, only /codeo:init names the map and only /codeo:implement names
# the tests, no config key turns one on, a manifest never calls agy, and a run is exactly one call.
# Calls no real agy: the stub in tests/fixtures/agy answers.
#
#   agy-roles.test.sh
#       Exits non-zero and reports how many cases failed; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
# The machine's git configuration (a signing key, a template directory) must not change a result.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 XDG_CONFIG_HOME="$scratch/xdg"
export HOME="$scratch/home"
# The exit-14 runs keep a diagnostic log in TMPDIR: keep them out of the machine's own.
export TMPDIR="$scratch/tmp"
mkdir -p "$HOME" "$TMPDIR"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$plugin_root/scripts/review.sh"
fixtures="$plugin_root/tests/fixtures/agy"
mkdir -p "$scratch/stubbin"
printf '#!/usr/bin/env bash\nexec "%s" "$@"\n' "$fixtures/stub-agy.sh" > "$scratch/stubbin/stub-agy"
chmod +x "$scratch/stubbin/stub-agy"
PATH="$scratch/stubbin:$PATH"
export PATH
stub="stub-agy"
# $roots: where the scans look; a test may point it elsewhere to prove a case can fail.
roots=${AGY_ROLES_ROOT:-$plugin_root}

failures=0
case_desc=
assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ $want != "$got" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}

# new_repo: a scratch repository with one commit whose review.agy.command is the stub; sets repo, work
# (a directory outside every work tree that holds the input) and log (the stub's log, empty).
new_repo() {
    repo=$(mktemp -d -p "$scratch")
    git -C "$repo" -c init.defaultBranch=main init -q
    mkdir "$repo/.codeo"
    jq -n --arg c "$stub" '{schema: 1, repo: {owner: "o", name: "n"}, baseBranch: "main", review: {agy: {command: $c}}}' > "$repo/.codeo/config.json"
    echo tracked > "$repo/README.md"
    git -C "$repo" add README.md
    git -C "$repo" commit -q -m c
    work=$(mktemp -d -p "$scratch")
    echo criteria > "$work/criteria.md"
    log="$work/log"
    : > "$log"
}

no_script_hook_or_lib_runs_a_role() {
    local found
    found=$(cd "$roots" && grep -rn 'review.sh" run \(map\|tests\)\|review.sh run \(map\|tests\)' scripts hooks lib || true)
    assert_eq found "" "$found"
}

only_init_and_implement_call_the_roles() {
    local file name role
    for file in "$roots"/skills/*/SKILL.md; do
        name=$(basename "$(dirname "$file")")
        for role in map tests; do
            if grep -qE "run (--boundary [ab] )?(--require-boundary )?$role" "$file"; then
                case "$role:$name" in
                    map:init | tests:implement) ;;
                    *) assert_eq "$name runs $role" no yes ;;
                esac
            else
                case "$role:$name" in
                    map:init | tests:implement) assert_eq "$name runs $role" yes no ;;
                esac
            fi
        done
    done
}

each_role_names_its_cue_words() {
    local init_has implement_has
    init_has=no
    implement_has=no
    ! grep -qF -e 'agy map' "$roots/skills/init/SKILL.md" || init_has=yes
    ! grep -qF -e 'agy tests' "$roots/skills/implement/SKILL.md" || implement_has=yes
    assert_eq init-cue yes "$init_has"
    assert_eq implement-cue yes "$implement_has"
}

no_config_key_turns_a_role_on() {
    local keys
    keys=$(grep '^review' "$roots/lib/config-keys.tsv" | cut -f1 | sort | tr '\n' ' ')
    assert_eq keys 'review review.agy review.agy.command review.agy.effort review.agy.mapRepos review.agy.model review.agy.points review.agy.points.issue review.agy.points.issue.effort review.agy.points.issue.model review.agy.points.map review.agy.points.map.effort review.agy.points.map.model review.agy.points.plan review.agy.points.plan.effort review.agy.points.plan.model review.agy.points.pr review.agy.points.pr.effort review.agy.points.pr.model review.agy.points.qc review.agy.points.qc.effort review.agy.points.qc.model review.agy.points.tests review.agy.points.tests.effort review.agy.points.tests.model review.agy.points.triage review.agy.points.triage.effort review.agy.points.triage.model review.agy.points.wiki review.agy.points.wiki.effort review.agy.points.wiki.model review.agy.repoContext review.agy.timeout review.allowPaths review.allowPaths.[] review.backend review.claude review.claude.command review.claude.effort review.claude.mapRepos review.claude.model review.claude.points review.claude.points.issue review.claude.points.issue.effort review.claude.points.issue.model review.claude.points.map review.claude.points.map.effort review.claude.points.map.model review.claude.points.plan review.claude.points.plan.effort review.claude.points.plan.model review.claude.points.pr review.claude.points.pr.effort review.claude.points.pr.model review.claude.points.qc review.claude.points.qc.effort review.claude.points.qc.model review.claude.points.tests review.claude.points.tests.effort review.claude.points.tests.model review.claude.points.triage review.claude.points.triage.effort review.claude.points.triage.model review.claude.points.wiki review.claude.points.wiki.effort review.claude.points.wiki.model review.claude.repoContext review.claude.timeout review.crossEngine ' "$keys"
}

manifests_never_call_agy() {
    local repo work log point rc
    new_repo
    for point in map tests; do
        rc=0
        (cd "$repo" && CODEO_CROSS_ENGINE=1 AGY_STUB_MODE=ok AGY_STUB_LOG=$log bash "$script" manifest "$point" "$work/criteria.md" > /dev/null 2>&1) || rc=$?
        assert_eq "$point manifest exit" 0 "$rc"
        assert_eq "$point manifest log" "" "$(cat "$log")"
    done
}

# print_calls <log>: how many print runs the stub saw (a print run carries --mode; the usage probe does not).
print_calls() {
    grep -c '^--mode$' "$1" || true
}

a_run_is_the_only_call() {
    local repo work log point rc reply
    for point in map tests; do
        new_repo
        reply=$fixtures/$point-sample.json
        assert_eq "$point before" 0 "$(print_calls "$log")"
        rc=0
        (cd "$repo" && CODEO_CROSS_ENGINE=1 AGY_STUB_MODE=reply AGY_STUB_REPLY=$reply AGY_STUB_LOG=$log bash "$script" run "$point" "$work/criteria.md" > /dev/null 2>&1) || rc=$?
        assert_eq "$point exit" 0 "$rc"
        assert_eq "$point print calls" 1 "$(print_calls "$log")"
        assert_eq "$point mode" plan "$(grep -A1 '^--mode$' "$log" | sed -n 2p)"
    done
}

for c in no_script_hook_or_lib_runs_a_role only_init_and_implement_call_the_roles each_role_names_its_cue_words no_config_key_turns_a_role_on manifests_never_call_agy a_run_is_the_only_call; do
    case_desc=$c
    "$c"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
