#!/usr/bin/env bash
# tests/release.test.sh under BSD-style tools (a date and a sed that refuse the GNU flags, no sha256sum): issue #365's
# check, one file per suite so tests/run.sh schedules and shards it (issue #408). See tests/gnu-free-run.sh.
# CODEO_RELEASE_TEST_NESTED=1 skips the nested self-run (release_tests_survive_a_release, about a minute):
# tests/release.test.sh runs it once, on the real tools, and repeating it under stubs adds nothing the plain
# pass does not cover.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"
# shellcheck source=tests/gnu-free-run.sh
source "$(dirname "${BASH_SOURCE[0]}")/gnu-free-run.sh"
gnu_free_run release CODEO_RELEASE_TEST_NESTED=1
