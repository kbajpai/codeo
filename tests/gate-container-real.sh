#!/usr/bin/env bash
# Opt-in, not run by tests/run.sh: proves that codeo's Linux suites pass in the checkout the gate prepares,
# under the gate's real docker run flags. Run on a gatekeeper: bash tests/gate-container-real.sh
# The content under test is this checkout's committed HEAD; the gate's own scripts/ and lib/ come from the
# working tree. GitHub is a stub and nothing is pushed. The base branch of a throwaway origin carries a
# .codeo/config.json with the one suite under test set to runner "container" (the gate trusts the base branch's
# settings), and the PR puts HEAD's file back, so the trial merge the suite runs on has exactly HEAD's tree.
# Everything is written in a temp directory that is removed on exit, except the logs of failed suites, which are
# left in a second one whose path is printed (the image the gate builds, codeo-gate-<owner>-<repo>:<hash>, stays
# in Docker and is shared with real runs).
# shellcheck disable=SC2154  # stubs, work, rc and err are set by fixtures/gate-lib.sh
set -uo pipefail
plugin_root=$(cd "$(dirname "$0")/.." && pwd)
docker info >/dev/null 2>&1 || { echo "gate-container-real: docker is required and must be reachable" >&2; exit 2; }
docker_bin=$(command -v docker)
head_config=$(git -C "$plugin_root" show HEAD:.codeo/config.json) || exit 2
head_tree=$(git -C "$plugin_root" rev-parse 'HEAD^{tree}') || exit 2
scratch=$(mktemp -d) || exit 2
trap 'rm -rf "$scratch"' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
kept=
# shellcheck source=fixtures/gate-lib.sh
source "$plugin_root/tests/fixtures/gate-lib.sh"
result=0
for suite in containers shellcheck tests; do
    gate_setup '{"mode":"local","macMode":"off"}'
    ln -s "$docker_bin" "$stubs/docker"
    rm -rf "$work" "$scratch/origin.git"
    git init -q --bare -b main "$scratch/origin.git"
    git -C "$plugin_root" push -q "$scratch/origin.git" HEAD:refs/heads/main || exit 2
    git clone -q "$scratch/origin.git" "$work" || exit 2
    jq --arg s "$suite" '.gate = {mode: "local", macMode: "off"}
        | .suites = [.suites[] | select(.name == $s) | .runner = "container" | .paths = ["**"]]' \
        "$work/.codeo/config.json" >"$scratch/config.json" && cp "$scratch/config.json" "$work/.codeo/config.json"
    git -C "$work" commit -qam "run $suite in a container" && git -C "$work" push -q origin main 2>/dev/null || exit 2
    gate_pr 1 ".codeo/config.json=$head_config" # the paths above select the suite
    # the PR is one commit on main, so the trial merge has the PR head's tree
    pr_tree=$(git -C "$work" rev-parse "$(jq -r .headRefOid "$GH_STATE/pr-1.json")^{tree}") || exit 2
    [[ $pr_tree == "$head_tree" ]] ||
        { echo "gate-container-real: the tree under test is not HEAD's ($pr_tree, not $head_tree)" >&2; exit 2; }
    gate_run run 1 --dry-run
    log=$work/.git/codeo/gate/logs/1/$suite.log
    if ((rc == 0)) && [[ -f $log ]]; then
        echo "PASS $suite"
    else
        result=1
        echo "FAIL $suite (gate exit $rc)"
        printf '%s\n' "$err"
        if [[ -z $kept ]]; then
            kept=$(mktemp -d "${TMPDIR:-/tmp}/codeo-gate-container-real.XXXXXX") || exit 2
        fi
        printf '%s\n' "$err" >"$kept/$suite.gate-stderr.log"
        echo "gate output: $kept/$suite.gate-stderr.log"
        if [[ -f $log ]]; then
            cp "$log" "$kept/$suite.log" || exit 2
            echo "full log: $kept/$suite.log"
            echo "--- failures named in the log"
            grep -E '^(FAIL|=== FAIL|failed:)' "$kept/$suite.log"
            echo "--- last 60 lines"
            tail -n 60 "$kept/$suite.log"
        fi
    fi
done
exit "$result"
