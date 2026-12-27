#!/usr/bin/env bash
# Opt-in, not run by tests/run.sh: proves that codeo's Linux suites pass in the checkout the gate prepares,
# under the gate's real docker run flags. Run on a gatekeeper: bash tests/gate-container-real.sh
# Uses this checkout's committed HEAD; GitHub is a stub, nothing is pushed or written outside a temp directory
# (the image the gate builds, codeo-gate-<owner>-<repo>:<hash>, stays in Docker and is shared with real runs).
# .repo stays the committed one: scripts/containers.sh --check renders the templates from it.
# shellcheck disable=SC2154  # stubs, work, rc and err are set by fixtures/gate-lib.sh
set -uo pipefail
plugin_root=$(cd "$(dirname "$0")/.." && pwd)
docker info >/dev/null 2>&1 || { echo "gate-container-real: docker is required and must be reachable" >&2; exit 2; }
docker_bin=$(command -v docker)
scratch=$(mktemp -d) || exit 2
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
    gate_pr 1 # one new text file; the paths above select the suite
    gate_run run 1 --dry-run
    log=$work/.git/codeo/gate/logs/1/$suite.log
    if ((rc == 0)) && [[ -f $log ]]; then
        echo "PASS $suite"
    else
        result=1
        echo "FAIL $suite (gate exit $rc)"
        printf '%s\n' "$err"
        [[ ! -f $log ]] || tail -n 60 "$log"
    fi
done
rm -rf "$scratch"
exit "$result"
