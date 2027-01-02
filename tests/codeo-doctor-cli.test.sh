#!/usr/bin/env bash
# Exercises `codeo doctor` on the host CLI (.devcontainer/codeo): direct execution inside a checkout,
# `-p`/`--project <codename>` from outside a checkout, flag & exit-status passthrough, exit 4 when
# the plugin is missing, and help/completion wiring.
#
#   bash tests/codeo-doctor-cli.test.sh
#
# Exits 0 and prints "all cases passed"; prints FAIL lines and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
codeo_bin="$repo/.devcontainer/codeo"
# shellcheck source=fixtures/system-mirror.sh
source "$repo/tests/fixtures/system-mirror.sh"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

mirror="$work/mirror"
system_mirror "$mirror"
stub_bin="$work/bin"
mkdir -p "$stub_bin"
test_path="$stub_bin:$mirror"

failures=0
fail() {
    echo "FAIL: $1" >&2
    failures=$((failures + 1))
}

# Build a minimal plugin root with a stub scripts/doctor.sh that records argv, cwd, and exits with STUB_DOCTOR_RC.
fake_plugin="$work/fake-plugin"
mkdir -p "$fake_plugin/scripts"
: > "$fake_plugin/scripts/lock.sh"
cat > "$fake_plugin/scripts/doctor.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
printf 'cwd=%s\n' "$(pwd -P)"
printf 'args=%s\n' "$*"
printf 'host_mode=%s\n' "${CODEO_HOST_MODE:-}"
exit "${STUB_DOCTOR_RC:-0}"
EOF
chmod +x "$fake_plugin/scripts/doctor.sh"

# Build a minimal git checkout with .codeo/config.json.
proj="$work/myproj"
mkdir -p "$proj/.codeo"
cat > "$proj/.codeo/config.json" <<'EOF'
{"schema":1,"codename":"myproj","repo":{"owner":"acme","name":"myproj"},"baseBranch":"main"}
EOF
git -C "$proj" init -q -b main

home_dir="$work/home"
codeo_home="$work/codeo-home"
outside="$work/outside"
mkdir -p "$home_dir" "$codeo_home" "$outside"

# Register `myproj` using `codeo project add`.
env -i HOME="$home_dir" PATH="$test_path" CODEO_HOME="$codeo_home" \
    bash "$codeo_bin" project add "$proj" >/dev/null

# 1. Running `codeo doctor` inside a checkout passes flags and exit 0 through to scripts/doctor.sh.
rc=0
out=$(cd "$proj" && env -i HOME="$home_dir" PATH="$test_path" CODEO_HOME="$codeo_home" CODEO_ROOT="$fake_plugin" \
    bash "$codeo_bin" doctor --markdown --run-probes --team 2>&1) || rc=$?
[[ $rc -eq 0 ]] || fail "case 1: expected exit 0, got $rc: $out"
grep -qxF "cwd=$(cd "$proj" && pwd -P)" <<<"$out" || fail "case 1: wrong cwd: $out"
grep -qxF 'args=--markdown --run-probes --team' <<<"$out" || fail "case 1: wrong args: $out"

# 2. Non-zero exit status from doctor.sh is passed through verbatim.
rc=0
out=$(cd "$proj" && env -i HOME="$home_dir" PATH="$test_path" CODEO_HOME="$codeo_home" CODEO_ROOT="$fake_plugin" STUB_DOCTOR_RC=1 \
    bash "$codeo_bin" doctor --markdown 2>&1) || rc=$?
[[ $rc -eq 1 ]] || fail "case 2: expected exit 1, got $rc: $out"

# 3. `-p <codename>` and `--project <codename>` work from outside any checkout (both before and after `doctor`).
for form in "-p myproj doctor --markdown" "doctor -p myproj --markdown" "doctor --project myproj --markdown"; do
    rc=0
    # shellcheck disable=SC2086
    out=$(cd "$outside" && env -i HOME="$home_dir" PATH="$test_path" CODEO_HOME="$codeo_home" CODEO_ROOT="$fake_plugin" \
        bash "$codeo_bin" $form 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "case 3 ($form): expected exit 0, got $rc: $out"
    grep -qxF "cwd=$(cd "$proj" && pwd -P)" <<<"$out" || fail "case 3 ($form): wrong cwd: $out"
    grep -qxF 'args=--markdown' <<<"$out" || fail "case 3 ($form): wrong args: $out"
done

# 4. Missing plugin exits 4 with actionable install guidance.
rc=0
out=$(cd "$proj" && env -i HOME="$home_dir" PATH="$test_path" CODEO_HOME="$codeo_home" CODEO_ROOT="$work/no-such-plugin" \
    bash "$codeo_bin" doctor 2>&1) || rc=$?
[[ $rc -eq 4 ]] || fail "case 4: expected exit 4, got $rc: $out"
grep -qF 'cannot find the codeo plugin' <<<"$out" || fail "case 4: missing message: $out"

# 5. Help and completion output name `doctor` and `-p`.
for c in "help doctor" "doctor --help" "completion bash" "completion zsh"; do
    rc=0
    # shellcheck disable=SC2086
    out=$(env -i HOME="$home_dir" PATH="$test_path" CODEO_HOME="$codeo_home" bash "$codeo_bin" $c 2>&1) || rc=$?
    [[ $rc -eq 0 ]] || fail "case 5 ($c): expected exit 0, got $rc: $out"
    grep -qF 'doctor' <<<"$out" || fail "case 5 ($c): missing doctor: $out"
done

# 6. Relative CODEO_ROOT resolves against the invocation directory even when -p switches to another checkout.
ln -s "$fake_plugin" "$outside/rel-plugin"
rc=0
out=$(cd "$outside" && env -i HOME="$home_dir" PATH="$test_path" CODEO_HOME="$codeo_home" CODEO_ROOT="./rel-plugin" \
    bash "$codeo_bin" -p myproj doctor --markdown 2>&1) || rc=$?
[[ $rc -eq 0 ]] || fail "case 6 (relative CODEO_ROOT): expected exit 0, got $rc: $out"
grep -qxF "cwd=$(cd "$proj" && pwd -P)" <<<"$out" || fail "case 6 (relative CODEO_ROOT): wrong cwd: $out"
grep -qxF 'args=--markdown' <<<"$out" || fail "case 6 (relative CODEO_ROOT): wrong args: $out"

if ((failures > 0)); then
    echo "$failures failure(s)" >&2
    exit 1
fi
echo "all cases passed"
