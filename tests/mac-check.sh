#!/usr/bin/env bash
# One command for a Mac run (and the CI macos job): prints the toolchain, syntax-checks the host scripts
# with the system /bin/bash (3.2 on macOS), then runs the portability suites one after another.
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

for pattern in gnu-free inflight intake qc-verdict dossier-check release portable-time serve-portable cmd-mode host.test install.test; do
  if bash tests/run.sh "$pattern"; then
    echo "mac-check: $pattern ok"
  else
    echo "mac-check: $pattern FAILED"
    failed=1
  fi
done

exit "$failed"
