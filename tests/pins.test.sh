#!/usr/bin/env bash
# Exercises tools/pins.sh check on scratch copies of the three real Dockerfiles.
#
#   pins.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
pins="$plugin_root/tools/pins.sh"
template=templates/containers/.devcontainer/Dockerfile
dockerfiles=("$template" .devcontainer/Dockerfile examples/csharp-angular/.devcontainer/Dockerfile)
pin_names=(UBUNTU_DIGEST GH_KEY_FINGERPRINTS CLAUDE_VERSION CLAUDE_SHA256_AMD64 CLAUDE_SHA256_ARM64
    AGY_URL_AMD64 AGY_SHA512_AMD64 AGY_URL_ARM64 AGY_SHA512_ARM64)

scratch_base=$(mktemp -d)
cleanup() { rm -rf "$scratch_base"; }
trap cleanup EXIT

failures=0
case_desc=
fail() { echo "FAIL: $case_desc — $*"; failures=$((failures + 1)); }
assert_eq() {
    local label=$1 want=$2 got=$3
    [[ $want == "$got" ]] || fail "$label: want [$want] got [$got]"
}
assert_not_contains() {
    local label=$1 needle=$2 haystack=$3
    [[ $haystack != *"$needle"* ]] || fail "$label: unwanted substring [$needle] in [$haystack]"
}
assert_contains() {
    local label=$1 needle=$2 haystack=$3
    [[ $haystack == *"$needle"* ]] || fail "$label: want substring [$needle] in [$haystack]"
}

assert_line() {
    local label=$1 a=$2 b=$3 haystack=$4 l
    while IFS= read -r l; do [[ $l == *"$a"* && $l == *"$b"* ]] && return 0; done <<<"$haystack"
    fail "$label: no one line holds [$a] and [$b] in [$haystack]"
}

counter=0
# A scratch PINS_ROOT holding the three real Dockerfiles at their relative paths; prints its path.
scratch_root() {
    local dir f
    counter=$((counter + 1))
    dir="$scratch_base/root$counter"
    for f in "${dockerfiles[@]}"; do
        mkdir -p "$dir/$(dirname "$f")"
        cp "$plugin_root/$f" "$dir/$f"
    done
    echo "$dir"
}

# run_check <root> [args...]: sets status, out (stdout), err (stderr).
status=0 out="" err=""
run_check() {
    local root=$1; shift
    status=0
    out=$(PINS_ROOT="$root" bash "$pins" "$@" 2>"$scratch_base/err") || status=$?
    err=$(<"$scratch_base/err")
}
# Insert the given line before the toolchain section's start marker, or after it when $3 is "inside".
add_line() {
    local file=$1 line=$2 where=${3:-above} marker='^# ---- Project toolchain'
    if [[ $where == inside ]]; then
        sed -i "/$marker/a $line" "$file"
    else
        sed -i "/$marker/i $line" "$file"
    fi
}

case_desc=check_passes_on_this_repository
status=0
out=$(cd "$plugin_root" && bash tools/pins.sh check 2>&1) || status=$?
assert_eq "status" 0 "$status"
assert_eq "output" "" "$out"

case_desc=check_names_each_missing_pin
for name in "${pin_names[@]}"; do
    root=$(scratch_root)
    sed -i "/^ARG $name=/d" "$root/$template"
    run_check "$root" check
    assert_eq "$name status" 1 "$status"
    assert_line "$name path and name" "$template" "$name" "$out"
done

case_desc=check_names_a_malformed_pin
for name in UBUNTU_DIGEST GH_KEY_FINGERPRINTS AGY_URL_AMD64; do
    root=$(scratch_root)
    sed -i "s|^ARG $name=.*|ARG $name=x|" "$root/$template"
    run_check "$root" check
    assert_eq "$name status" 1 "$status"
    assert_line "$name path and name" "$template" "$name" "$out"
done
fp_a=2C6106201985B60E6C7AC87323F3D4EA75716059
fp_b=7F38BBB59D064DBCB3D84D725612B36462313325
for list in "$fp_b,$fp_a" "$fp_a,$fp_a"; do
    root=$(scratch_root)
    for f in "${dockerfiles[@]}"; do sed -i "s|^ARG GH_KEY_FINGERPRINTS=.*|ARG GH_KEY_FINGERPRINTS=$list|" "$root/$f"; done
    run_check "$root" check
    assert_eq "[$list] status" 1 "$status"
    assert_line "[$list] path and name" "$template" GH_KEY_FINGERPRINTS "$out"
done

case_desc=check_names_a_pin_that_differs_between_files
root=$(scratch_root)
sed -i 's|^ARG CLAUDE_VERSION=.*|ARG CLAUDE_VERSION=9.9.9|' "$root/examples/csharp-angular/.devcontainer/Dockerfile"
run_check "$root" check
assert_eq "status" 1 "$status"
assert_contains "name" CLAUDE_VERSION "$out"
assert_contains "template path" "$template" "$out"
assert_contains "example path" examples/csharp-angular/.devcontainer/Dockerfile "$out"

case_desc=check_refuses_an_installer_piped_into_a_shell
root=$(scratch_root)
add_line "$root/$template" 'RUN curl -fsSL https://example.test/i.sh | bash'
run_check "$root" check
assert_eq "status" 1 "$status"
assert_contains "path" "$template" "$out"
assert_contains "message" "pipes curl or wget into a shell" "$out"

case_desc=check_refuses_a_download_with_no_check
root=$(scratch_root)
add_line "$root/$template" 'RUN curl -fsSL https://example.test/x -o /tmp/x'
run_check "$root" check
assert_eq "status" 1 "$status"
assert_contains "path" "$template" "$out"
assert_contains "message" "is not checked" "$out"
assert_not_contains "message" "pipes curl" "$out"

case_desc=check_finds_curl_and_wget_in_any_command_position
shapes=(
    'RUN if true; then curl -fsSL https://e.test/x -o /tmp/x; fi'
    'RUN echo a | xargs curl -O'
    'RUN FOO=1 curl -O https://e.test/x'
    'RUN sh -c "curl -O https://e.test/x"'
    'RUN env curl -O https://e.test/x'
    'RUN time wget https://e.test/x'
    "RUN bash -c 'curl -O https://e.test/x'"
    'RUN if false; then true; else curl -O https://e.test/x; fi'
)
for shape in "${shapes[@]}"; do
    root=$(scratch_root)
    add_line "$root/$template" "$shape"
    run_check "$root" check
    assert_eq "[$shape] status" 1 "$status"
    assert_line "[$shape] path and message" "$template" "is not checked" "$out"
done
root=$(scratch_root)
add_line "$root/$template" 'RUN if true; then curl -fsSL https://e.test/x | bash; fi'
run_check "$root" check
assert_eq "pipe in an if: status" 1 "$status"
assert_contains "pipe in an if: message" "pipes curl or wget into a shell" "$out"

case_desc=check_accepts_curl_as_an_apt_package_name
root=$(scratch_root)
add_line "$root/$template" 'RUN apt-get install -y --no-install-recommends ca-certificates curl git \
    && rm -rf /var/lib/apt/lists/*'
run_check "$root" check
assert_eq "status" 0 "$status"
assert_eq "output" "" "$out"

case_desc=refresh_is_not_written_yet
root=$(scratch_root)
run_check "$root" refresh
assert_eq "status" 2 "$status"
assert_eq "output" "pins: refresh is not written yet" "$out"

case_desc=check_ignores_the_toolchain_section
root=$(scratch_root)
add_line "$root/$template" 'RUN curl -fsSL https://example.test/i.sh | bash' inside
add_line "$root/$template" 'RUN curl -fsSL https://example.test/x -o /tmp/x' inside
run_check "$root" check
assert_eq "status" 0 "$status"
assert_eq "output" "" "$out"

case_desc=check_wants_the_from_line_to_use_the_digest_arg
root=$(scratch_root)
sed -i 's|^FROM .*|FROM ubuntu:26.04|' "$root/$template"
run_check "$root" check
assert_eq "status" 1 "$status"
assert_contains "path" "$template" "$out"

case_desc=the_fingerprint_pipeline_is_the_same_text_in_the_dockerfile_and_the_tool
# shellcheck disable=SC2016 # the awk program is literal text
awk_program='awk -F: '\''$1=="pub"{n=1} $1=="fpr"&&n{print $10;n=0}'\'
grep -qF -- "$awk_program" "$pins" || fail "awk program missing from tools/pins.sh"
grep -qF -- "$awk_program" "$plugin_root/$template" || fail "awk program missing from the template Dockerfile"

case_desc=bad_calls_exit_2
root=$(scratch_root)
for args in "" "frob" "check extra"; do
    # shellcheck disable=SC2086 # the words of $args are the arguments
    run_check "$root" $args
    assert_eq "[$args] status" 2 "$status"
    [[ $err == *"usage: pins.sh"* ]] || fail "[$args] no usage line on stderr: [$err]"
done

case_desc=pins_sh_is_shellcheck_clean
status=0
sc_out=$(shellcheck "$pins" 2>&1) || status=$?
assert_eq "status ($sc_out)" 0 "$status"

if [[ $failures -gt 0 ]]; then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
