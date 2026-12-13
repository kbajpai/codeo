#!/usr/bin/env bash
# One command for a Mac run: prints the toolchain, then runs the suites
# that cover the GNU-free change (#365) one after another.
#   bash tests/mac-check.sh
set -u

cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

uname -sm
bash --version | head -1
jq --version

failed=0
for pattern in gnu-free inflight intake qc-verdict dossier-check release portable-time; do
  if bash tests/run.sh "$pattern"; then
    echo "mac-check: $pattern ok"
  else
    echo "mac-check: $pattern FAILED"
    failed=1
  fi
done

exit "$failed"
