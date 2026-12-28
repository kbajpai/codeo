#!/usr/bin/env bash
# Pins this repository's own .codeo/config.json: no suite runs on the host, the three Linux suites run in
# the container runner, and shellcheck declares no host preflight. Makes no network call.
#
#   repo-config.test.sh
#       Exits non-zero and names every failing case; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cfg="$plugin_root/.codeo/config.json"
failed=0
fail() { echo "FAIL $1: $2"; failed=1; }

# An absent runner means host.
jq -e 'all(.suites[]; (.runner // "host") != "host")' "$cfg" >/dev/null \
    || fail no_suite_runs_on_the_host "a suite runs on the host"
jq -e '[.suites[] | select(.name == "containers" or .name == "shellcheck" or .name == "tests") | .runner]
       == ["container", "container", "container"]' "$cfg" >/dev/null \
    || fail linux_suites_run_in_containers "containers, shellcheck and tests are not all container suites"
jq -e '.suites[] | select(.name == "shellcheck") | has("preflight") | not' "$cfg" >/dev/null \
    || fail shellcheck_has_no_host_preflight "shellcheck declares a preflight"

[[ "$failed" -eq 0 ]] || exit 1
echo "all cases passed"
