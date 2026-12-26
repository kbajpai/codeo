#!/usr/bin/env bash
# tests/intake-lease-steal.test.sh under BSD-style tools (a date and a sed that refuse the GNU flags, no sha256sum): issue #365's
# check, one file per suite so tests/run.sh schedules and shards it (issue #408). See tests/gnu-free-run.sh.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"
# shellcheck source=tests/gnu-free-run.sh
source "$(dirname "${BASH_SOURCE[0]}")/gnu-free-run.sh"
gnu_free_run intake-lease-steal
