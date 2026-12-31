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
if ! command -v flock >/dev/null; then
  echo "mac-check: flock not found (brew install flock)"
  failed=1
fi
for file in .devcontainer/codeo-serve.sh .devcontainer/codeo-pool.sh .devcontainer/scripts/home-launch.sh .devcontainer/codeo-container.sh .devcontainer/codeo-track.sh .devcontainer/codeo-host.sh .devcontainer/codeo-worktree.sh; do
  if /bin/bash -n "$file"; then
    echo "mac-check: bash -n $file ok"
  else
    echo "mac-check: bash -n $file FAILED"
    failed=1
  fi
done

# A pattern that selects no test file makes the runner exit 1 and name it.
# A leading ^ anchors the name, so ^inflight selects inflight.test.sh and not gnu-free-inflight.test.sh. The
# gnu-free-<suite> wrappers are left out on purpose: each reruns a whole suite under Linux-side BSD stubs,
# which the real BSD tools on a Mac make redundant, and they still run in the CI shards on Linux.
# Unanchored entries would select them again. To take an entry out of the list, write the reason beside it
# here and file an issue for the case; never drop it silently.
patterns=(^gnu-free.test ^git-env.test ^inflight ^intake ^offboard ^qc-verdict ^dossier-check ^release ^portable-time ^serve-portable ^serve-hosts ^cmd-mode ^host.test ^install.test ^review-redact ^codeo-command ^worktree-pool ^ui.test ^spinner-stops ^script-progress.test)

suite_start=$SECONDS
# The merge gate starts this script with INT and QUIT ignored, which bash cannot undo and every child inherits,
# so perl restores the defaults for the suites that send those signals.
if CODEO_TEST_TIMES=1 CODEO_TEST_PROGRESS=1 perl -e '$SIG{INT} = $SIG{QUIT} = "DEFAULT"; exec @ARGV or die "mac-check: exec: $!\n"' bash tests/run.sh "${patterns[@]}"; then
  echo "mac-check: suites ok ($((SECONDS - suite_start))s)"
else
  echo "mac-check: suites FAILED ($((SECONDS - suite_start))s)"
  failed=1
fi

exit "$failed"
