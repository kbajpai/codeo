#!/usr/bin/env bash
# One command for a Mac run (and the CI macos job): prints the toolchain, syntax-checks the host scripts
# with the system /bin/bash (3.2 on macOS), then runs the portability suites in one parallel call.
#   bash tests/mac-check.sh
set -u

cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

uname -sm
bash --version | head -1
/bin/bash --version | head -1
jq --version

failed=0
for file in .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/scripts/home-launch.sh .devcontainer/codeo-container.sh; do
  if /bin/bash -n "$file"; then
    echo "mac-check: bash -n $file ok"
  else
    echo "mac-check: bash -n $file FAILED"
    failed=1
  fi
done

# A pattern that selects no test file makes the runner exit 1 and name it. To take an entry out of the
# list, write the reason beside it here and file an issue for the case; never drop it silently.
# gnu-free.test selects only the static scan: the gnu-free-<suite> wrappers rerun each suite under Linux-side
# BSD stubs, which the real BSD tools on a Mac make redundant; they still run in the CI shards on Linux.
patterns=(gnu-free.test inflight intake qc-verdict dossier-check release portable-time serve-portable cmd-mode host.test install.test)

if CODEO_TEST_TIMES=1 bash tests/run.sh "${patterns[@]}"; then
  echo "mac-check: suites ok (${SECONDS}s)"
else
  echo "mac-check: suites FAILED (${SECONDS}s)"
  failed=1
fi

exit "$failed"
