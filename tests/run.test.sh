#!/usr/bin/env bash
# Exercises tests/run.sh against a scratch tests/ directory holding one passing and one failing
# stub, so the runner's filter, exit status and success line are checked without running the
# real suite (which would recurse into this file).
#
#   run.test.sh
#       Exits non-zero and names the first failing case; prints "all cases passed" otherwise.
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# run.sh finds the tests next to itself, so the scratch copy sees only the stubs.
mkdir -p "$scratch/tests"
cp "$repo_root/tests/run.sh" "$scratch/tests/run.sh"
printf '#!/usr/bin/env bash\necho "stub ok"\n' > "$scratch/tests/alpha.test.sh"
printf '#!/usr/bin/env bash\necho "stub boom"\nexit 1\n' > "$scratch/tests/beta.test.sh"
runner="$scratch/tests/run.sh"

fail() { echo "FAIL: $1" >&2; exit 1; }

out=$(bash "$runner" alpha 2>&1) || fail "passing filter should exit 0"
[[ "$out" == *"all cases passed"* ]] || fail "success should print 'all cases passed'"

rc=0
out=$(bash "$runner" beta 2>&1) || rc=$?
[[ "$rc" -ne 0 ]] || fail "failing filter should exit non-zero"
[[ "$out" == *"stub boom"* ]] || fail "a failing file's output should be printed"
[[ "$out" != *"all cases passed"* ]] || fail "failure must not print 'all cases passed'"

rc=0
out=$(bash "$runner" 2>&1) || rc=$?
[[ "$rc" -ne 0 ]] || fail "no filter runs every file, so the failing one should fail the run"

# The suite is hermetic: a CODEO_GOLDEN_DIR in the caller's environment never reaches a test, so
# the replay runs its synthetic directory rather than a project's golden data.
printf '#!/usr/bin/env bash\n[[ -z ${CODEO_GOLDEN_DIR+set} ]] || { echo "golden dir leaked"; exit 1; }\n' > "$scratch/tests/gamma.test.sh"
out=$(CODEO_GOLDEN_DIR=/nowhere bash "$runner" gamma 2>&1) || fail "CODEO_GOLDEN_DIR must be unset for the tests: $out"

# Worker count: nproc, else sysctl -n hw.ncpu (macOS has no nproc), else 2. The mirror holds every
# command on PATH except nproc and sysctl; a stub xargs records the number after -P.
# shellcheck disable=SC1091  # the fixture is not followed without -x
source "$repo_root/tests/fixtures/path-without.sh"
mirror=$(path_without "$scratch/mirror" nproc sysctl)
stubs="$scratch/stubs"
mkdir -p "$stubs"
cat > "$stubs/xargs" <<STUB
#!/usr/bin/env bash
args=("\$@")
while [[ \$# -gt 0 ]]; do
  [[ "\$1" == -P ]] && printf '%s\\n' "\$2" > "$scratch/jobs"
  shift
done
exec "$mirror/xargs" "\${args[@]}"
STUB
chmod +x "$stubs/xargs"

# stub_nproc / stub_sysctl <n>: a stub in $stubs printing <n> (sysctl exits 1 for an empty <n>).
stub_nproc() { printf '#!/usr/bin/env bash\necho %s\n' "$1" > "$stubs/nproc"; chmod +x "$stubs/nproc"; }
stub_sysctl() {
    printf '#!/usr/bin/env bash\n[[ "$*" == "-n hw.ncpu" ]] || exit 1\n' > "$stubs/sysctl"
    if [[ -n "$1" ]]; then printf 'echo %s\n' "$1" >> "$stubs/sysctl"; else printf 'exit 1\n' >> "$stubs/sysctl"; fi
    chmod +x "$stubs/sysctl"
}
jobs_for() {
    rm -f "$scratch/jobs" "$stubs/nproc" "$stubs/sysctl"
    [[ -z "$1" ]] || stub_nproc "$1"
    [[ -z "$2" ]] || stub_sysctl "$2"
    shift 2
    env "$@" PATH="$stubs:$mirror" bash "$runner" alpha >/dev/null 2>&1 || return 1
    cat "$scratch/jobs"
}

got=$(jobs_for '' 6 -u CODEO_TEST_JOBS) || fail "no nproc: the run should pass"
[[ "$got" == 6 ]] || fail "no nproc, sysctl 6 should use 6 workers, got '$got'"
got=$(jobs_for '' '' -u CODEO_TEST_JOBS) || fail "no nproc, no sysctl: the run should pass"
[[ "$got" == 2 ]] || fail "no nproc and no sysctl should use 2 workers, got '$got'"
got=$(jobs_for 3 6 -u CODEO_TEST_JOBS) || fail "nproc 3: the run should pass"
[[ "$got" == 3 ]] || fail "nproc should win over sysctl, got '$got'"
got=$(jobs_for 3 6 CODEO_TEST_JOBS=5) || fail "CODEO_TEST_JOBS=5: the run should pass"
[[ "$got" == 5 ]] || fail "CODEO_TEST_JOBS should win over nproc, got '$got'"
got=$(jobs_for 0 '' -u CODEO_TEST_JOBS) || fail "nproc 0: the run should pass"
[[ "$got" == 2 ]] || fail "nproc 0 with sysctl failing should use 2 workers, got '$got'"

echo "all cases passed"
