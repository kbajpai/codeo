#!/usr/bin/env bash
# Exercises tools/pins.sh check and refresh (no network: a stub curl) on scratch copies of the three real Dockerfiles.
#
#   pins.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
pins="$plugin_root/tools/pins.sh"
template=templates/containers/.devcontainer/Dockerfile
dockerfiles=("$template" .devcontainer/Dockerfile examples/csharp-angular/.devcontainer/Dockerfile)
pin_names=(UBUNTU_DIGEST GH_APT_FINGERPRINTS CLAUDE_VERSION CLAUDE_SHA256_AMD64 CLAUDE_SHA256_ARM64
    AGY_URL_AMD64 AGY_SHA512_AMD64 AGY_URL_ARM64 AGY_SHA512_ARM64)
example=examples/csharp-angular/.devcontainer/Dockerfile
example_pin_names=(DOTNET_SDK_VERSION DOTNET_SHA512_AMD64 DOTNET_SHA512_ARM64 NODESOURCE_APT_FINGERPRINTS
    DOCKER_APT_FINGERPRINTS KUBECTL_VERSION KUBECTL_SHA256_AMD64 KUBECTL_SHA256_ARM64 PLAYWRIGHT_VERSION)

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

# Insert the given line, verbatim (backslashes and all), before the toolchain section's start marker.
add_raw() {
    local file=$1 tmp="$scratch_base/raw"
    LINE=$2 awk '/^# ---- Project toolchain/ && !done { print ENVIRON["LINE"]; done = 1 } { print }' "$file" > "$tmp"
    cat "$tmp" > "$file"
}

case_desc=check_passes_on_this_repository
status=0
out=$(cd "$plugin_root" && bash tools/pins.sh check 2>&1) || status=$?
assert_eq "status" 0 "$status"
assert_eq "output" "" "$out"

case_desc=check_is_steady_on_this_repository
# A used pin must never be reported as unused: a pipeline into grep -q dies of SIGPIPE under pipefail now and then.
for i in $(seq 20); do
    run_check "$plugin_root" check
    assert_eq "run $i output" "" "$out"
done

case_desc=check_names_each_missing_pin
for name in "${pin_names[@]}"; do
    root=$(scratch_root)
    sed -i "/^ARG $name=/d" "$root/$template"
    run_check "$root" check
    assert_eq "$name status" 1 "$status"
    assert_line "$name path and name" "$template" "$name" "$out"
done

case_desc=check_names_a_malformed_pin
for name in UBUNTU_DIGEST GH_APT_FINGERPRINTS AGY_URL_AMD64; do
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
    for f in "${dockerfiles[@]}"; do sed -i "s|^ARG GH_APT_FINGERPRINTS=.*|ARG GH_APT_FINGERPRINTS=$list|" "$root/$f"; done
    run_check "$root" check
    assert_eq "[$list] status" 1 "$status"
    assert_line "[$list] path and name" "$template" GH_APT_FINGERPRINTS "$out"
done

case_desc=check_names_each_missing_example_pin
for name in "${example_pin_names[@]}"; do
    root=$(scratch_root)
    sed -i "/^ARG $name=/d" "$root/$example"
    run_check "$root" check
    assert_eq "$name status" 1 "$status"
    assert_line "$name path and name" "$example" "$name: want exactly one ARG $name= line" "$out"
done

case_desc=check_names_a_malformed_example_pin
for name in "${example_pin_names[@]}"; do
    root=$(scratch_root)
    sed -i "s|^ARG $name=.*|ARG $name=x|" "$root/$example"
    run_check "$root" check
    assert_eq "$name status" 1 "$status"
    assert_line "$name path and name" "$example" "$name: malformed value [x]" "$out"
done

case_desc=check_refuses_an_example_pin_that_is_never_used
root=$(scratch_root)
# shellcheck disable=SC2016 # literal ${NAME} text
sed -i 's|\${DOTNET_SDK_VERSION}|10.0.405|g' "$root/$example"
run_check "$root" check
assert_eq "status" 1 "$status"
# shellcheck disable=SC2016 # literal ${NAME} text
assert_line "path and name" "$example" 'DOTNET_SDK_VERSION is never used (no ${DOTNET_SDK_VERSION})' "$out"

case_desc=check_refuses_an_unpinned_npx
root=$(scratch_root)
for f in "${dockerfiles[@]}"; do add_line "$root/$f" 'RUN npx --yes playwright install chromium' inside; done
run_check "$root" check
assert_eq "status" 1 "$status"
for f in "${dockerfiles[@]}"; do assert_line "$f" "$f" "npx runs playwright with no pinned version" "$out"; done
root=$(scratch_root)
# shellcheck disable=SC2016 # literal ${NAME} text
for f in "${dockerfiles[@]}"; do add_line "$root/$f" 'RUN npx -y playwright@1.2.3 install && /usr/bin/npx --yes tsc@${TSC_VERSION} -v && (npx --yes pkg@1.2.3) && v=$(npx --yes pkg@1.2.3)' inside; done
run_check "$root" check
assert_eq "pinned status" 0 "$status"
assert_eq "pinned output" "" "$out"
root=$(scratch_root)
add_line "$root/$template" 'RUN (npx --yes pkg)' inside
run_check "$root" check
assert_eq "unpinned paren npx status" 1 "$status"
assert_line "unpinned paren npx" "$template" "npx runs pkg with no pinned version" "$out"

case_desc=check_requires_the_playwright_run_to_use_the_pin
root=$(scratch_root)
# shellcheck disable=SC2016 # literal ${NAME} text
sed -i 's|playwright@\${PLAYWRIGHT_VERSION}|playwright@1.2.3|' "$root/$example"
run_check "$root" check
assert_eq "status" 1 "$status"
assert_line "path and name" "$example" "PLAYWRIGHT_VERSION is never used" "$out"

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

case_desc=check_accepts_a_redirection_after_an_apt_install
for tail in '' ' && tar -xzf /x'; do
    root=$(scratch_root)
    add_line "$root/$template" 'RUN curl -fsSL https://e.test/a.deb -o /a.deb && echo "s  /a.deb" | sha256sum -c - && apt-get install -y /a.deb >/dev/null 2>&1'"$tail"
    run_check "$root" check
    assert_eq "status$tail" 0 "$status"
    assert_eq "output$tail" "" "$out"
done

case_desc=check_accepts_an_input_redirection_after_an_apt_install
root=$(scratch_root)
add_line "$root/$template" 'RUN curl -fsSL https://e.test/a.deb -o /a.deb && echo "s  /a.deb" | sha256sum -c - && apt-get install -y /a.deb 0<&- && sh /a'
run_check "$root" check
assert_eq "status" 0 "$status"
assert_eq "output" "" "$out"

case_desc=check_refuses_a_closer_eaten_by_the_apt_and_url_strip
# shellcheck disable=SC2016 # the $( is fixture text, not to expand
for run in 'RUN curl -fsSL https://e.test/a.deb -o /a.deb && echo "s  /a.deb" | sha256sum -c - && (apt-get install -y /a.deb) || true' \
    'RUN curl -fsSL https://e.test/a.deb -o /a.deb && echo "s  /a.deb" | sha256sum -c - && (apt-get install -y /a.deb); sh /a' \
    'RUN curl -fsSL https://e.test/a.deb -o /a.deb && echo "s  /a.deb" | sha256sum -c - && (echo https://e.test/ok) || true' \
    'RUN curl -fsSL https://e.test/a.deb -o /a.deb && echo "s  /a.deb" | sha256sum -c - && v=$(apt-get install -y /a.deb) || true'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 1 "$status"
    assert_line "$run: message" "$template" "cannot fail the build" "$out"
done

case_desc=check_accepts_an_apt_install_in_a_group_or_substitution_before_a_real_and
# shellcheck disable=SC2016 # the $( is fixture text, not to expand
for run in 'RUN curl -fsSL https://e.test/a.deb -o /a.deb && echo "s  /a.deb" | sha256sum -c - && (apt-get install -y /a.deb) && tar xf /a' \
    'RUN curl -fsSL https://e.test/a.deb -o /a.deb && echo "s  /a.deb" | sha256sum -c - && v=$(apt-get install -y /a.deb) && sh /a'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 0 "$status"
    assert_eq "$run: output" "" "$out"
done

case_desc=check_still_cuts_a_real_ampersand_after_apt_install
root=$(scratch_root)
add_line "$root/$template" 'RUN curl -fsSL https://e.test/a.deb -o /a.deb && echo "s  /a.deb" | sha256sum -c - && apt-get install -y /a.deb & echo done'
run_check "$root" check
assert_eq "status" 1 "$status"
assert_contains "message" "followed later by &" "$out"

case_desc=check_refuses_a_closer_glued_to_a_redirection
# shellcheck disable=SC2016 # the $ is fixture text, not to expand
for line in 'while read l; do echo $l; done</list || true' \
    'if [ -f /k ]; then rm /k; fi>/dev/null || true' \
    '{ rm /k; }>/dev/null || true' \
    'for f in a; do rm $f; done>/dev/null; sh /a'; do
    root=$(scratch_root)
    add_line "$root/$template" "RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && $line"
    run_check "$root" check
    assert_eq "$line: status" 1 "$status"
    assert_line "$line: message" "$template" "cannot fail the build" "$out"
done

case_desc=check_accepts_a_group_glued_to_a_redirection_before_a_real_and
for line in '{ rm /k; }>/dev/null && sh /a' 'if [ -f /k ]; then rm /k; fi>/dev/null && sh /a'; do
    root=$(scratch_root)
    add_line "$root/$template" "RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && $line"
    run_check "$root" check
    assert_eq "$line: status" 0 "$status"
    assert_eq "$line: output" "" "$out"
done

case_desc=check_treats_ampersand_greater_than_as_a_lone_ampersand
root=$(scratch_root)
add_line "$root/$template" 'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && apt-get install -y x &>/dev/null'
run_check "$root" check
assert_eq "status" 1 "$status"
assert_contains "message" "followed later by &" "$out"

case_desc=check_refuses_a_path_qualified_curl_or_wget
for run in 'RUN /usr/bin/curl -fsSL https://e.test/x -o /tmp/x' 'RUN /usr/bin/wget https://e.test/x' \
    'RUN env /usr/bin/curl -O https://e.test/x'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 1 "$status"
    assert_line "$run: message" "$template" "is not checked" "$out"
done

case_desc=check_does_not_take_a_url_path_for_a_command
root=$(scratch_root)
add_line "$root/$template" 'RUN echo https://e.test/curl/x'
run_check "$root" check
assert_eq "status" 0 "$status"
assert_eq "output" "" "$out"

case_desc=check_refuses_two_downloads_with_one_check
root=$(scratch_root)
add_line "$root/$template" 'RUN curl -fsSL https://e.test/a -o /tmp/a && curl -fsSL https://e.test/b -o /tmp/b && echo "x  /tmp/b" | sha256sum -c -'
run_check "$root" check
assert_eq "status" 1 "$status"
assert_contains "message" "before the first is checked" "$out"

case_desc=check_accepts_each_download_with_its_own_check
root=$(scratch_root)
add_line "$root/$template" 'RUN curl -fsSL https://e.test/a -o /tmp/a && echo "x  /tmp/a" | sha256sum -c - && curl -fsSL https://e.test/b -o /tmp/b && echo "y  /tmp/b" | sha512sum -c -'
add_line "$root/$template" 'RUN if true; then curl -O https://e.test/x; sha256sum -c x.sum; fi'
run_check "$root" check
assert_eq "status" 0 "$status"
assert_eq "output" "" "$out"

case_desc=check_refuses_a_check_that_is_only_text
for run in 'RUN curl -fsSL https://e.test/x -o /tmp/x && echo "sha256sum -c"' \
    'RUN curl -fsSL https://e.test/x -o /tmp/x && true sha256sum -c -' \
    'RUN curl -fsSL https://e.test/x -o /tmp/x && sh /tmp/x && true sha256sum -c'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 1 "$status"
    assert_line "$run: message" "$template" "is not checked" "$out"
done

case_desc=check_refuses_a_download_piped_through_a_chain
for run in 'RUN curl -fsSL https://e.test/i.sh | tee /tmp/i.sh | bash' 'RUN curl -fsSL https://e.test/i.sh | env bash' \
    'RUN curl -fsSL https://e.test/i.sh | /bin/bash -' 'RUN wget -qO- https://e.test/i.sh | sudo sh'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 1 "$status"
    assert_contains "$run: message" "pipes curl or wget into a shell" "$out"
done

case_desc=check_refuses_a_download_used_before_its_check
# The first command after a download must be its check (or an echo or printf piped straight into one): a real check that comes
# after the file is run, unpacked or installed does not count.
for run in 'RUN curl -fsSL https://e.test/x -o /tmp/x && sh /tmp/x && echo "s  /tmp/x" | sha256sum -c -' \
    'RUN curl -fsSL https://e.test/x -o /tmp/x && chmod +x /tmp/x && /tmp/x && echo "s  /tmp/x" | sha256sum -c -' \
    'RUN wget -q https://e.test/x -O /tmp/x && tar -xzf /tmp/x -C /opt && sha256sum -c /tmp/x.sum'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 1 "$status"
    assert_line "$run: message" "$template" "uses the download before it is checked" "$out"
done

case_desc=check_accepts_a_paren_glued_to_the_checks_echo
run='RUN curl -fsSL https://e.test/x -o /a && (echo "s  /a" | sha256sum -c -) && tar -xzf /a'
root=$(scratch_root)
add_line "$root/$template" "$run"
run_check "$root" check
assert_eq "$run: status" 0 "$status"
assert_eq "$run: output" "" "$out"

case_desc=check_refuses_a_use_inside_a_paren_before_the_check
run='RUN curl -fsSL https://e.test/x -o /a && (tar -xzf /a) && echo "s  /a" | sha256sum -c -'
root=$(scratch_root)
add_line "$root/$template" "$run"
run_check "$root" check
assert_eq "$run: status" 1 "$status"
assert_line "$run: message" "$template" "uses the download before it is checked" "$out"

case_desc=check_accepts_a_download_whose_next_command_is_its_check
for run in 'RUN curl -fsSL https://e.test/x -o /tmp/x && echo "s  /tmp/x" | sha256sum -c - && chmod +x /tmp/x' \
    'RUN curl -fsSL https://e.test/x -o /tmp/x && printf "%s  %s" s /tmp/x | sha512sum -c - && sh /tmp/x' \
    'RUN curl -fsSL https://e.test/x -o /tmp/x && sha256sum -c /tmp/x.sum && sh /tmp/x'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 0 "$status"
    assert_eq "$run: output" "" "$out"
done

case_desc=check_refuses_a_check_that_cannot_fail
for run in 'RUN curl -fsSL https://e.test/x -o /tmp/x && echo "s  /tmp/x" | sha256sum -c - || true' \
    'RUN curl -fsSL https://e.test/x -o /tmp/x && echo "s  /tmp/x" | sha256sum -c - || echo warn' \
    'RUN curl -fsSL https://e.test/x -o /tmp/x && { echo "s  /tmp/x" | sha512sum -c - || :; } && sh /tmp/x' \
    'RUN curl -fsSL https://e.test/x -o /tmp/x && ( echo "s  /tmp/x" | sha256sum -c - || true ) && sh /tmp/x'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 1 "$status"
    assert_line "$run: message" "$template" "cannot fail the build" "$out"
done

case_desc=check_refuses_a_check_whose_status_is_thrown_away
# A RUN is "sh -c" with no -e and no pipefail: a check piped on, backgrounded, followed by ; or negated by ! cannot fail the build.
for run in 'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - | tee /log && chmod +x /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - | cat && chmod +x /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c -; chmod +x /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - & chmod +x /a' \
    'RUN curl -fsSL https://e.test/x -o /a && ! sha256sum -c /a.sha && chmod +x /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha512sum -c - ; true' \
    'RUN curl -fsSL https://e.test/x -o /a && ! echo "s  /a" | sha256sum -c - && chmod +x /a' \
    'RUN curl -fsSL https://e.test/x -o /a && { ! sha256sum -c /a.sha; } && chmod +x /a' \
    'RUN curl -fsSL https://e.test/x -o /a && { echo "s  /a" | sha256sum -c -; } || true' \
    'RUN curl -fsSL https://e.test/x -o /a && ( echo "s  /a" | sha256sum -c - ; ) | cat && chmod +x /a' \
    'RUN curl -fsSL https://e.test/x -o /a && { echo "s  /a" | sha256sum -c -; } ; chmod +x /a' \
    'RUN curl -fsSL https://e.test/x -o /a && for u in a b; do echo "s  /a" | sha256sum -c -; done' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && chmod +x /a || true' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && tar -xzf /a -C /opt || echo optional' \
    'RUN ( curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && sh /a ) || true' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && sh /a &' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && sh /a || true && test -x /usr/bin/agy' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && sh /a && { agy install || true; } && x || true && test -x /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && sh /a & test -x /a && y' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && chmod +x /a; true' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha; tar -xzf /a' \
    'RUN curl -fsSL https://e.test/x -o /a && { sha256sum -c /a.sha; } ; tar -xzf /a' \
    'RUN curl -fsSL https://e.test/x -o /a && ( echo "s  /a" | sha256sum -c - ) && y || true && w' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha ) && x || true && y' \
    'RUN curl -fsSL https://e.test/x -o /a && { if x; then sha256sum -c /a.sha; fi; } ; tar -xzf /a' \
    'RUN curl -fsSL https://e.test/x -o /a && if c; then sha256sum -c /a.sha; else y; fi && x || true && w'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 1 "$status"
    assert_line "$run: message" "$template" "cannot fail the build" "$out"
done

case_desc=check_refuses_a_check_in_a_condition_and_words_that_look_like_openers
# A check in an if, while or until condition only skips the branch; plain words or quoted tokens after a check open no group.
# shellcheck disable=SC2016 # literal $( is fixture text, not to expand
for run in 'RUN if curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && chmod +x /a; then /a; fi' \
    'RUN while curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && chmod +x /a; do ( break ) done' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && echo "waiting for it" || true' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && echo done for now; sh /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && echo if || true' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && echo while & sh /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && printf "(%s" x || true' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && echo "(" ; sh /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && echo { ; sh /a' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo '\''$('\'' || true' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo $'\''$('\'' || true' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "a | if b" || true' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "a && if b" || true' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "a || if b" || true' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo '\''a; else b'\'' || true'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 1 "$status"
    assert_line "$run: message" "$template" "cannot fail the build" "$out"
done
# Backslash-escaped \$( and "\$(" must not open a phantom group either (use add_raw so backslashes survive literally).
# shellcheck disable=SC2016 # literal \$( is fixture text
for run in 'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo \$( || true' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "\$(" || true'; do
    root=$(scratch_root)
    add_raw "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 1 "$status"
    assert_line "$run: message" "$template" "cannot fail the build" "$out"
done

case_desc=check_does_not_glob_stage_words_in_group_depth
glob_dir="$scratch_base/globdir"
mkdir -p "$glob_dir"
: > "$glob_dir/if"
: > "$glob_dir/for"
root=$(scratch_root)
add_line "$root/$template" 'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo * || true'
status=0
out=$(cd "$glob_dir" && PINS_ROOT="$root" bash "$pins" check 2>"$scratch_base/err") || status=$?
assert_eq "globbed echo *: status" 1 "$status"
assert_line "globbed echo *: message" "$template" "cannot fail the build" "$out"

case_desc=check_accepts_real_groups_after_a_check_and_a_closer_glued_to_fi
# shellcheck disable=SC2016 # the "$u" is fixture text, not to expand
for run in 'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && if [ -d /x ]; then rm -rf /x; fi && tar -xzf /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && for u in a b; do echo "$u"; done && sh /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && while [ -f /l ]; do rm /l; done && sh /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && echo "waiting for it" && sh /a' \
    'RUN (if [ -f /k ]; then curl -o /a https://e.test/1 && sha256sum -c /a.sha; fi) && tar -xzf /a' \
    'RUN { if [ -f /k ]; then curl -o /a https://e.test/1 && sha256sum -c /a.sha; fi; } && tar -xzf /a'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 0 "$status"
    assert_eq "$run: output" "" "$out"
done

case_desc=check_refuses_a_quoted_else_or_elif_outside_any_if
# A quoted "; else" or "; elif" is literal text (never ends a then-branch, whether inside or outside an open group),
# and an unquoted else/elif inside a non-if group ({, (, for) does not end an if branch either.
for run in 'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "ok; else fail" || true' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "ok; elif fail" && x || true && y' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "ok; else fail"; sh /a' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "x;  else y" || true' \
    'RUN { curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "a; else b" || true; } && sh /a' \
    'RUN ( curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "ok; else fail" || true )' \
    'RUN for u in a b; do curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "ok; else fail"; done' \
    'RUN if [ -f /k ]; then curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "x; else y" || true; fi' \
    'RUN { curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && true; else echo x || true; } && sh /a'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 1 "$status"
    assert_line "$run: message" "$template" "cannot fail the build" "$out"
done

case_desc=check_accepts_quoted_semicolons_and_query_urls
for run in 'RUN curl -fsSL https://e.test/x -o /a && sha256sum -c /a.sha && echo "done; ok"' \
    'RUN curl -fsSL "https://e.test/x?a=1&b=2" -o /a && sha256sum -c /a.sha && sh /a'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 0 "$status"
    assert_eq "$run: output" "" "$out"
done

case_desc=check_refuses_gpg_show_keys_without_a_failing_fingerprint_compare
# Replacing any apt key's fingerprint comparison with an echo of the pin variable, or with || true, must fail check.
root=$(scratch_root)
sed -i 's#\[ "\$fp" = "\${GH_APT_FINGERPRINTS}" \] || { echo .* exit 1; };#echo "${GH_APT_FINGERPRINTS}";#' "$root/$template"
run_check "$root" check
assert_eq "gh echo status" 1 "$status"
assert_line "gh echo message" "$template" "fingerprint comparison" "$out"
root=$(scratch_root)
sed -i 's#\[ "\$fp" = "\${DOCKER_APT_FINGERPRINTS}" \] || { echo .* exit 1; };#echo "${DOCKER_APT_FINGERPRINTS}";#' "$root/$example"
run_check "$root" check
assert_eq "docker echo status" 1 "$status"
assert_line "docker echo message" "$example" "fingerprint comparison" "$out"
root=$(scratch_root)
sed -i 's#\[ "\$fp" = "\${NODESOURCE_APT_FINGERPRINTS}" \] || { echo .* exit 1; };#echo "${NODESOURCE_APT_FINGERPRINTS}";#' "$root/$example"
run_check "$root" check
assert_eq "nodesource echo status" 1 "$status"
assert_line "nodesource echo message" "$example" "fingerprint comparison" "$out"
root=$(scratch_root)
sed -i 's#{ echo "gh keyring:.*exit 1; }#true#' "$root/$template"
run_check "$root" check
assert_eq "gh or-true status" 1 "$status"
assert_line "gh or-true message" "$template" "fingerprint comparison" "$out"

case_desc=check_accepts_a_redirection_glued_after_the_fi_that_ends_a_check
# fi>/dev/null after a then-branch's check hands over like } and ) followed by a redirection.
for run in 'RUN if [ -f /k ]; then curl -o /a https://e.test/1 && sha256sum -c /a.sha; fi>/dev/null && tar -xzf /a' \
    'RUN if [ -f /k ]; then curl -o /a https://e.test/1 && sha256sum -c /a.sha; fi</dev/null && tar -xzf /a'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 0 "$status"
    assert_eq "$run: output" "" "$out"
done

case_desc=check_accepts_a_later_or_that_a_final_and_still_guards
# The shipped agy RUN keeps "|| true" inside a group mid-chain; a && after it makes the last command the RUN's status. A || inside
# $( ) or ( ) opened after the check is inside a group and is not the check's status.
# shellcheck disable=SC2016 # the $( ) is fixture text, not to expand
for run in 'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && tar -xzf /a -C /opt && { agy install || true; } && test -x /usr/bin/agy' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && v="$(cat /v || echo 0)" && sh /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && ( agy install || true ) && test -x /a'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 0 "$status"
    assert_eq "$run: output" "" "$out"
done

case_desc=check_accepts_a_semicolon_inside_a_later_group
# A ; inside a group, if or loop opened after the check is that group's own, not the check's status; a check that ends a then or else
# branch hands over to what follows the if; a ; after elif's condition belongs to the elif.
for run in 'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && if [ -d /x ]; then rm -rf /x; fi && tar -xzf /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && { tar -xzf /a; rm -f /a; } && true' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && ( cd /x; tar -xzf /a ) && true' \
    'RUN if [ -f /k ]; then curl -o /a https://e.test/1 && sha256sum -c /a.sha; else curl -o /a https://e.test/2 && sha256sum -c /a.sha; fi && tar -xzf /a' \
    'RUN if [ -f /k ]; then curl -o /a https://e.test/1 && sha256sum -c /a.sha; elif [ -f /j ]; then true; else y || true; fi && tar -xzf /a' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && for u in a b; do tar -xzf /a; done && true' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && { if x; then y; fi; } && true' \
    'RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && ( for a in b; do c; done ) && true' \
    'RUN curl -fsSL https://e.test/x -o /a && ( echo "s  /a" | sha256sum -c - ) && ( y || true ) && w'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 0 "$status"
    assert_eq "$run: output" "" "$out"
done

case_desc=check_refuses_a_toolchain_section_that_is_not_closed
root=$(scratch_root)
for f in "${dockerfiles[@]}"; do sed -i '/^# ---- End project toolchain/d' "$root/$f"; done
run_check "$root" check
assert_eq "status" 1 "$status"
assert_contains "message" "End project toolchain" "$out"

case_desc=check_accepts_a_check_that_ends_a_group_or_is_spelled_check
for run in 'RUN curl -fsSL https://e.test/x -o /a && { echo "s  /a" | sha256sum -c -; } && chmod +x /a' \
    'RUN curl -fsSL https://e.test/x -o /a && ( echo "s  /a" | sha256sum -c - ; ) && chmod +x /a' \
    'RUN curl -fsSL https://e.test/x -o /a && sha256sum --check /a.sha && chmod +x /a' \
    'RUN curl -fsSL https://e.test/x -o /a 2>&1 && echo "s  /a" | sha256sum -c - >/dev/null 2>&1 && chmod +x /a'; do
    root=$(scratch_root)
    add_line "$root/$template" "$run"
    run_check "$root" check
    assert_eq "$run: status" 0 "$status"
    assert_eq "$run: output" "" "$out"
done

case_desc=check_refuses_an_add_whose_source_is_a_variable
root=$(scratch_root)
add_line "$root/$template" "ADD \${AGY_URL_AMD64} /tmp/agy.tar.gz"
run_check "$root" check
assert_eq "ADD variable: status" 1 "$status"
assert_contains "ADD variable: message" "from a variable" "$out"
root=$(scratch_root)
add_line "$root/$template" "ADD --checksum=sha256:$(printf 'a%.0s' {1..64}) \${URL} /tmp/x"
add_line "$root/$template" "ADD x.tar.gz \${DEST}"
run_check "$root" check
assert_eq "ADD variable with a checksum or as the destination: status" 0 "$status"
assert_eq "ADD variable with a checksum or as the destination: output" "" "$out"

case_desc=check_reads_a_continuation_with_trailing_blanks_or_a_blank_line
for shape in "trailing space:RUN apt-get update \\ " "trailing tab:RUN apt-get update \\"$'\t' "blank line:RUN apt-get update \\"$'\n'; do
    label=${shape%%:*}; first=${shape#*:}
    root=$(scratch_root)
    add_raw "$root/$template" "$first
    && curl -fsSL https://e.test/i.sh | sh"
    run_check "$root" check
    assert_eq "continuation ($label): status" 1 "$status"
    assert_contains "continuation ($label): message" "pipes curl or wget into a shell" "$out"
done
root=$(scratch_root)
add_raw "$root/$template" "RUN apt-get update \\ 

    # a comment inside the instruction
    && apt-get install -y --no-install-recommends ca-certificates"
run_check "$root" check
assert_eq "continuation with trailing blank, blank line and comment, nothing downloaded: status" 0 "$status"
assert_eq "continuation with trailing blank, blank line and comment, nothing downloaded: output" "" "$out"

case_desc=check_refuses_a_backslash_curl_and_a_git_add
root=$(scratch_root)
add_raw "$root/$template" 'RUN \curl -fsSL https://e.test/x -o /a'
run_check "$root" check
assert_eq "backslash curl: status" 1 "$status"
assert_contains "backslash curl: message" "is not checked" "$out"
for src in 'git@github.com:x/y.git' 'git://e.test/y.git' 'ssh://git@e.test/y.git'; do
    root=$(scratch_root)
    add_line "$root/$template" "ADD $src /y"
    run_check "$root" check
    assert_eq "ADD $src: status" 1 "$status"
    assert_contains "ADD $src: message" "ADD $src" "$out"
done

case_desc=check_prints_one_line_for_a_download_used_before_its_check
root=$(scratch_root)
add_line "$root/$template" 'RUN curl -fsSL https://e.test/x -o /a && chmod +x /a && sh /a && echo "s  /a" | sha256sum -c -'
run_check "$root" check
assert_eq "status" 1 "$status"
assert_eq "one used-before line" 1 "$(grep -c 'uses the download before it is checked' <<<"$out")"

case_desc=check_still_catches_a_download_after_an_apt_install
root=$(scratch_root)
add_line "$root/$template" 'RUN apt-get install -y curl && curl -fsSL https://e.test/x -o /tmp/x'
run_check "$root" check
assert_eq "status" 1 "$status"
assert_contains "message" "is not checked" "$out"

case_desc=check_refuses_the_claude_and_agy_runs_without_their_checksum
# pins.sh check wants some check after the download; the order against chmod and install is image-verify's job, so drop both checks.
# shellcheck disable=SC2016,SC1003 # the Dockerfile lines are literal text ending in a backslash
claude_checks=('    && echo "${sum}  /tmp/claude" | sha256sum -c - \' '    && echo "${sum}  $(readlink -f "$(command -v claude)")" | sha256sum -c - \')
# shellcheck disable=SC2016,SC1003
agy_checks=('    && echo "${sum}  /tmp/agy.tar.gz" | sha512sum -c - \' '    && echo "${bin_sum}  $(readlink -f "$(command -v agy)")" | sha512sum -c - \')
for dropped in "${claude_checks[0]}" "${agy_checks[0]}"; do
    root=$(scratch_root)
    if [[ $dropped == "${agy_checks[0]}" ]]; then
        grep -vxF -e "${agy_checks[0]}" -e "${agy_checks[1]}" "$plugin_root/$template" > "$root/$template"
    else
        grep -vxF -e "${claude_checks[0]}" -e "${claude_checks[1]}" "$plugin_root/$template" > "$root/$template"
    fi
    run_check "$root" check
    assert_eq "$dropped: status" 1 "$status"
    assert_line "$dropped: message" "$template" "is not checked" "$out"
done

case_desc=check_judges_the_toolchain_section
hex64=$(printf 'b%.0s' {1..64})
for df in "${dockerfiles[@]}"; do
    root=$(scratch_root)
    add_line "$root/$df" 'RUN curl -fsSL https://example.test/x -o /tmp/x' inside
    run_check "$root" check
    assert_eq "$df unchecked download: status" 1 "$status"
    assert_line "$df unchecked download: message" "$df" "line " "$out"
    add_line "$root/$df" 'RUN curl -fsSL https://example.test/i.sh | bash' inside
    run_check "$root" check
    assert_eq "$df piped to a shell: status" 1 "$status"
    assert_contains "$df piped to a shell: message" "pipes curl or wget into a shell" "$out"
    root=$(scratch_root)
    add_line "$root/$df" "RUN curl -fsSL https://example.test/x -o /tmp/x && echo \"$hex64  /tmp/x\" | sha256sum -c -" inside
    run_check "$root" check
    assert_eq "$df checked download: status" 0 "$status"
    assert_eq "$df checked download: output" "" "$out"
done

case_desc=check_reads_onbuild_run_and_add
hex64=$(printf 'b%.0s' {1..64})
for pre in ONBUILD onbuild; do
    run=RUN add=ADD
    [[ $pre == onbuild ]] && { run=run add=add; }
    root=$(scratch_root)
    add_line "$root/$template" "$pre $run curl -fsSL https://e.test/x -o /a"
    run_check "$root" check
    assert_eq "$pre RUN: status" 1 "$status"
    assert_contains "$pre RUN: message" "is not checked" "$out"
    root=$(scratch_root)
    add_line "$root/$template" "$pre $add https://e.test/x /x"
    run_check "$root" check
    assert_eq "$pre ADD: status" 1 "$status"
    assert_contains "$pre ADD: message" "ADD https://e.test/x" "$out"
done
root=$(scratch_root)
add_line "$root/$template" "ONBUILD RUN curl -fsSL https://e.test/x -o /a && echo \"$hex64  /a\" | sha256sum -c -"
add_line "$root/$template" 'ONBUILD COPY x /x'
add_line "$root/$template" 'ONBUILD ENV A=1'
run_check "$root" check
assert_eq "ONBUILD checked, COPY, ENV: status" 0 "$status"
assert_eq "ONBUILD checked, COPY, ENV: output" "" "$out"

case_desc=check_refuses_a_quoted_add_source
for add in 'ADD "https://e.test/x" /tmp/x' "ADD 'https://e.test/x' /tmp/x"; do
    root=$(scratch_root)
    add_line "$root/$template" "$add"
    run_check "$root" check
    assert_eq "$add: status" 1 "$status"
    assert_contains "$add: message" "https://e.test/x" "$out"
done
root=$(scratch_root)
sum64=$(printf 'a%.0s' {1..64})
add_line "$root/$template" "ADD --checksum=sha256:$sum64 \"https://e.test/x\" /tmp/x"
add_line "$root/$template" "ADD --checksum=\"sha256:$sum64\" https://e.test/y /tmp/y"
add_line "$root/$template" "ADD --checksum='sha256:$sum64' https://e.test/z /tmp/z"
run_check "$root" check
assert_eq "quoted with a checksum: status" 0 "$status"
assert_eq "quoted with a checksum: output" "" "$out"
root=$(scratch_root)
add_line "$root/$template" 'ADD --checksum="sha256:abc" https://e.test/y /tmp/y'
run_check "$root" check
assert_eq "quoted short checksum: status" 1 "$status"
assert_line "quoted short checksum: message" "$template" "ADD" "$out"

case_desc=check_refuses_a_download_inside_the_checks_own_stage
root=$(scratch_root)
add_line "$root/$template" 'RUN sha256sum -c <(curl -fsSL https://e.test/x.sha) && sh /a'
run_check "$root" check
assert_eq "status" 1 "$status"
assert_contains "message" "a check reads a download" "$out"

case_desc=check_judges_a_remote_add_inside_the_toolchain_section
for df in "${dockerfiles[@]}"; do
    root=$(scratch_root)
    add_line "$root/$df" 'ADD https://e.test/x /x' inside
    run_check "$root" check
    assert_eq "$df remote ADD: status" 1 "$status"
    assert_contains "$df remote ADD: message" "ADD https://e.test/x" "$out"
done

case_desc=check_wants_the_from_line_to_use_the_digest_arg
root=$(scratch_root)
sed -i 's|^FROM .*|FROM ubuntu:26.04|' "$root/$template"
run_check "$root" check
assert_eq "status" 1 "$status"
assert_contains "path" "$template" "$out"

case_desc=check_refuses_a_remote_add
for add in 'ADD https://e.test/x.tar.gz /tmp/' 'ADD --chown=dev:dev http://e.test/x /tmp/x'; do
    root=$(scratch_root)
    add_line "$root/$template" "$add"
    run_check "$root" check
    assert_eq "$add: status" 1 "$status"
    assert_line "$add: message" "$template" "ADD" "$out"
done

case_desc=check_accepts_a_remote_add_with_a_checksum_and_local_adds
sum64=$(printf 'a%.0s' {1..64})
root=$(scratch_root)
add_line "$root/$template" "ADD --checksum=sha256:$sum64 https://e.test/x /tmp/x"
add_line "$root/$template" 'ADD x.tar.gz /tmp/'
add_line "$root/$template" 'COPY x /tmp/x'
run_check "$root" check
assert_eq "status" 0 "$status"
assert_eq "output" "" "$out"
root=$(scratch_root)
add_line "$root/$template" 'ADD --checksum=sha256:abc https://e.test/x /tmp/x'
run_check "$root" check
assert_eq "short checksum status" 1 "$status"
assert_line "short checksum message" "$template" "ADD" "$out"

case_desc=check_refuses_a_second_from_without_a_digest
for from in 'FROM alpine:3.20' 'FROM alpine:3.20 AS build' 'FROM --platform=linux/amd64 alpine'; do
    for where in above inside; do
        root=$(scratch_root)
        add_line "$root/$template" "$from" "$where"
        run_check "$root" check
        assert_eq "[$from] $where status" 1 "$status"
        assert_contains "[$from] $where message" "has no digest" "$out"
    done
done

case_desc=check_accepts_a_second_from_with_a_digest_a_scratch_or_a_stage
sum64b=$(printf 'b%.0s' {1..64})
root=$(scratch_root)
add_line "$root/$template" "FROM alpine:3.20@sha256:$sum64b"
# shellcheck disable=SC2016 # the ${UBUNTU_DIGEST} is literal Dockerfile text
add_line "$root/$template" 'FROM ubuntu:26.04@${UBUNTU_DIGEST} AS two'
add_line "$root/$template" 'FROM scratch'
run_check "$root" check
assert_eq "status ($out)" 0 "$status"
assert_eq "output" "" "$out"
root=$(scratch_root)
add_line "$root/$template" "FROM alpine:3.20@sha256:$sum64b AS build"
add_line "$root/$template" 'FROM build'
run_check "$root" check
assert_eq "stage status ($out)" 0 "$status"
assert_eq "stage output" "" "$out"

case_desc=check_wants_the_same_ubuntu_tag_in_all_three_files
root=$(scratch_root)
sed -i 's|^FROM ubuntu:[^@]*@|FROM ubuntu:24.04@|' "$root/examples/csharp-angular/.devcontainer/Dockerfile"
run_check "$root" check
assert_eq "status" 1 "$status"
assert_line "path and tag" examples/csharp-angular/.devcontainer/Dockerfile tag "$out"

case_desc=the_fingerprint_pipeline_is_the_same_text_in_the_dockerfile_and_the_tool
# shellcheck disable=SC2016 # the awk program is literal text
awk_program='awk -F: '\''$1=="pub"{n=1} $1=="fpr"&&n{print $10;n=0}'\'
grep -qF -- "$awk_program" "$pins" || fail "awk program missing from tools/pins.sh"
grep -qF -- "$awk_program" "$plugin_root/$template" || fail "awk program missing from the template Dockerfile"
sort_text='LC_ALL=C sort -u | paste -sd,'
grep -qF -- "$sort_text" "$pins" || fail "[$sort_text] missing from tools/pins.sh"
grep -qF -- "$sort_text" "$plugin_root/$template" || fail "[$sort_text] missing from the template Dockerfile"

case_desc=bad_calls_exit_2
root=$(scratch_root)
for args in "" "frob" "check extra"; do
    # shellcheck disable=SC2086 # the words of $args are the arguments
    run_check "$root" $args
    assert_eq "[$args] status" 2 "$status"
    [[ $err == *"usage: pins.sh"* ]] || fail "[$args] no usage line on stderr: [$err]"
done

case_desc=refresh_fixtures_are_built_offline
# A stub curl first on PATH: it reads $PINS_FIXTURES/<last argument with every non-alphanumeric character as _>.
stub_bin="$scratch_base/bin"
mkdir -p "$stub_bin"
cat > "$stub_bin/curl" <<'STUB'
#!/usr/bin/env bash
out="" url=""
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
    [[ ${args[i]} == -o ]] && out=${args[i + 1]}
    url=${args[i]}
done
echo "$url" >> "$PINS_LOG"
echo "$*" >> "$PINS_LOG.args"
fixture="$PINS_FIXTURES/${url//[^[:alnum:]]/_}"
[[ -f $fixture ]] || exit 22
if [[ -n $out ]]; then cat "$fixture" > "$out"; else cat "$fixture"; fi
STUB
chmod +x "$stub_bin/curl"

keygnupg="$scratch_base/gnupg-fixture"
mkdir -m 700 "$keygnupg"
key_a="$scratch_base/key-a.gpg"
GNUPGHOME=$keygnupg gpg --batch --quiet --pinentry-mode loopback --passphrase '' \
    --quick-gen-key 'pins-test <t@example.test>' ed25519 sign never 2>/dev/null
GNUPGHOME=$keygnupg gpg --batch --export > "$key_a"
fixture_fp=$(GNUPGHOME=$keygnupg gpg --batch --with-colons --fingerprint | awk -F: '$1=="fpr" && !f { print $10; f = 1 }')
assert_eq "fixture fingerprint length" 40 "${#fixture_fp}"
# Two more keys for the example's apt repositories, both ASCII-armored like the vendors' files.
make_key() {
    local home="$scratch_base/gnupg-$1"
    mkdir -m 700 "$home"
    GNUPGHOME=$home gpg --batch --quiet --pinentry-mode loopback --passphrase '' --quick-gen-key "pins-test-$1 <$1@example.test>" ed25519 sign never 2>/dev/null
    GNUPGHOME=$home gpg --batch --armor --export > "$scratch_base/key-$1.asc"
    GNUPGHOME=$home gpg --batch --with-colons --fingerprint | awk -F: '$1=="fpr" && !f { print $10; f = 1 }'
}
node_fp=$(make_key node); docker_fp=$(make_key docker)
key_node="$scratch_base/key-node.asc" key_docker="$scratch_base/key-docker.asc"
assert_eq "node fingerprint length" 40 "${#node_fp}"
assert_eq "docker fingerprint length" 40 "${#docker_fp}"

claude_amd=$(printf 'a%.0s' {1..64})
claude_arm=$(printf 'b%.0s' {1..64})
agy_amd=$(printf 'c%.0s' {1..128})
agy_arm=$(printf 'd%.0s' {1..128})
agy_url_amd=https://storage.googleapis.com/antigravity-public/antigravity-cli/7.7.7-1/linux-x64/cli_linux_x64.tar.gz
agy_url_arm=https://storage.googleapis.com/antigravity-public/antigravity-cli/7.7.7-1/linux-arm/cli_linux_arm64.tar.gz
dn_ver=10.0.499
dn_amd=$(printf '1%.0s' {1..128})
dn_arm=$(printf '2%.0s' {1..128})
kube_ver=v1.99.0
kube_amd=$(printf '3%.0s' {1..64})
kube_arm=$(printf '4%.0s' {1..64})
pw_ver=1.99.1
dn_base=https://builds.dotnet.microsoft.com/dotnet

# fixture_name <url>: the fixture file name for a url.
fixture_name() { local u=$1; echo "${u//[^[:alnum:]]/_}"; }
# make_fixtures <dir>: a complete, consistent set of vendor answers.
make_fixtures() {
    local d=$1 tag=${2:-24.04} base=https://downloads.claude.ai/claude-code-releases
    local m=https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests
    mkdir -p "$d"
    echo '{"token":"tok"}' > "$d/$(fixture_name 'https://auth.docker.io/token?service=registry.docker.io&scope=repository:library/ubuntu:pull')"
    echo '{"schemaVersion":2,"manifests":[{"platform":{"architecture":"amd64"}},{"platform":{"architecture":"arm64"}}]}' \
        > "$d/$(fixture_name "https://registry-1.docker.io/v2/library/ubuntu/manifests/$tag")"
    echo 9.9.9 > "$d/$(fixture_name "$base/latest")"
    printf '{"platforms":{"linux-x64":{"checksum":"%s"},"linux-arm64":{"checksum":"%s"}}}\n' "$claude_amd" "$claude_arm" \
        > "$d/$(fixture_name "$base/9.9.9/manifest.json")"
    printf '{"version":"7.7.7","url":"%s","sha512":"%s"}\n' "$agy_url_amd" "$agy_amd" > "$d/$(fixture_name "$m/linux_amd64.json")"
    printf '{"version":"7.7.7","url":"%s","sha512":"%s"}\n' "$agy_url_arm" "$agy_arm" > "$d/$(fixture_name "$m/linux_arm64.json")"
    cp "$key_a" "$d/$(fixture_name https://cli.github.com/packages/githubcli-archive-keyring.gpg)"
    cp "$key_node" "$d/$(fixture_name https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key)"
    cp "$key_docker" "$d/$(fixture_name https://download.docker.com/linux/ubuntu/gpg)"
    # .NET: an older release first, then the latest, whose SDK is listed under .sdks[] (the shape some releases have).
    printf '{"latest-sdk":"%s","releases":[{"sdk":{"version":"10.0.100","files":[{"name":"dotnet-sdk-linux-x64.tar.gz","rid":"linux-x64","url":"%s/Sdk/10.0.100/dotnet-sdk-10.0.100-linux-x64.tar.gz","hash":"%s"}]}},
        {"sdk":{"version":"10.0.1","files":[]},"sdks":[{"version":"%s","files":[
        {"name":"dotnet-sdk-win-x64.zip","rid":"win-x64","url":"%s/Sdk/%s/dotnet-sdk-%s-win-x64.zip","hash":"%s"},
        {"name":"dotnet-sdk-linux-x64.tar.gz","rid":"linux-x64","url":"%s/Sdk/%s/dotnet-sdk-%s-linux-x64.tar.gz","hash":"%s"},
        {"name":"dotnet-sdk-linux-arm64.tar.gz","rid":"linux-arm64","url":"%s/Sdk/%s/dotnet-sdk-%s-linux-arm64.tar.gz","hash":"%s"}]}]}]}\n' \
        "$dn_ver" "$dn_base" "$dn_arm" "$dn_ver" "$dn_base" "$dn_ver" "$dn_ver" "$dn_arm" \
        "$dn_base" "$dn_ver" "$dn_ver" "$dn_amd" "$dn_base" "$dn_ver" "$dn_ver" "$dn_arm" \
        > "$d/$(fixture_name "$dn_base/release-metadata/10.0/releases.json")"
    printf '%s' "$kube_ver" > "$d/$(fixture_name https://dl.k8s.io/release/stable.txt)"
    printf '%s\n' "$kube_amd" > "$d/$(fixture_name "https://dl.k8s.io/release/$kube_ver/bin/linux/amd64/kubectl.sha256")"
    printf '%s' "$kube_arm" > "$d/$(fixture_name "https://dl.k8s.io/release/$kube_ver/bin/linux/arm64/kubectl.sha256")"
    printf '{"name":"playwright","version":"%s"}\n' "$pw_ver" > "$d/$(fixture_name https://registry.npmjs.org/playwright/latest)"
}
fx_registry=$(fixture_name 'https://registry-1.docker.io/v2/library/ubuntu/manifests/24.04')
fx_claude=$(fixture_name https://downloads.claude.ai/claude-code-releases/9.9.9/manifest.json)
fx_agy_amd=$(fixture_name https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests/linux_amd64.json)
fx_agy_arm=$(fixture_name https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests/linux_arm64.json)
fx_dotnet=$(fixture_name https://builds.dotnet.microsoft.com/dotnet/release-metadata/10.0/releases.json)
fx_kube_stable=$(fixture_name https://dl.k8s.io/release/stable.txt)
fx_kube_amd=$(fixture_name https://dl.k8s.io/release/v1.99.0/bin/linux/amd64/kubectl.sha256)
fx_playwright=$(fixture_name https://registry.npmjs.org/playwright/latest)

# run_refresh <root> <fixtures> [args...]: refresh with the stub curl first on PATH; sets status, out, err, urls (what was fetched).
urls="" curl_args=""
run_refresh() {
    local root=$1 fx=$2; shift 2
    : > "$scratch_base/urls"; : > "$scratch_base/urls.args"
    status=0
    out=$(PATH="$stub_bin:$PATH" PINS_FIXTURES=$fx PINS_LOG="$scratch_base/urls" PINS_ROOT="$root" \
        bash "$pins" refresh "$@" 2>"$scratch_base/err") || status=$?
    err=$(<"$scratch_base/err")
    urls=$(<"$scratch_base/urls") curl_args=$(<"$scratch_base/urls.args")
}
# tree_sum <root>: one checksum over the three files.
tree_sum() { (cd "$1" && sha256sum "${dockerfiles[@]}" | sha256sum); }
# set_tag <root>: the tag in all three files becomes 24.04, since the fixtures answer for that tag.
set_tag() { local f; for f in "${dockerfiles[@]}"; do sed -i "s|^FROM ubuntu:[^@]*@|FROM ubuntu:${2:-24.04}@|" "$1/$f"; done; }

case_desc=refresh_rewrites_every_pin_in_all_three_files
root=$(scratch_root); fx="$scratch_base/fx1"; make_fixtures "$fx"; set_tag "$root"
run_refresh "$root" "$fx" --accept-key
assert_eq "status ($err)" 0 "$status"
registry_digest="sha256:$(sha256sum "$fx/$fx_registry" | cut -d' ' -f1)"
want=("$registry_digest" "$fixture_fp" 9.9.9 "$claude_amd" "$claude_arm" "$agy_url_amd" "$agy_amd" "$agy_url_arm" "$agy_arm")
for f in "${dockerfiles[@]}"; do
    for i in "${!pin_names[@]}"; do
        got=$(grep "^ARG ${pin_names[i]}=" "$root/$f" || true)
        assert_eq "$f ${pin_names[i]}" "ARG ${pin_names[i]}=${want[i]}" "$got"
    done
done
for name in "${pin_names[@]}"; do assert_line "$name printed" "$name" "->" "$out"; done
status=0
chk=$(PINS_ROOT="$root" bash "$pins" check 2>&1) || status=$?
assert_eq "check status ($chk)" 0 "$status"

case_desc=refresh_moves_the_example_version_and_checksum_pins
# All nine pins the fixtures answer for change in the example only.
ex_want=("$dn_ver" "$dn_amd" "$dn_arm" "$node_fp" "$docker_fp" "$kube_ver" "$kube_amd" "$kube_arm" "$pw_ver")
for i in "${!example_pin_names[@]}"; do
    name=${example_pin_names[i]}
    got=$(grep "^ARG $name=" "$root/$example" || true)
    assert_eq "$name" "ARG $name=${ex_want[i]}" "$got"
    assert_line "$name printed" "pins: $name " "->" "$out"
done
for f in "$template" .devcontainer/Dockerfile; do
    for name in "${example_pin_names[@]}"; do
        assert_eq "$f has no $name" "" "$(grep "^ARG $name=" "$root/$f" || true)"
    done
    assert_eq "$f otherwise as before" "" "$(diff <(grep -vE '^(ARG [A-Z0-9_]*=|FROM ubuntu:)' "$plugin_root/$f") <(grep -vE '^(ARG [A-Z0-9_]*=|FROM ubuntu:)' "$root/$f") || true)"
done
printed=$(grep -o '^pins: [A-Z0-9_]*' <<<"$out" | cut -d' ' -f2 | paste -sd' ')
assert_eq "printed order" "${pin_names[*]} ${example_pin_names[*]}" "$printed"

case_desc=refresh_twice_reports_unchanged
before=$(tree_sum "$root")
run_refresh "$root" "$fx"
assert_eq "status ($out $err)" 0 "$status"
assert_eq "unchanged lines" 18 "$(grep -c ' unchanged$' <<<"$out")"
assert_eq "files" "$before" "$(tree_sum "$root")"

case_desc=refresh_stops_on_a_changed_key_set_without_accept_key
root=$(scratch_root); set_tag "$root"; before=$(tree_sum "$root")
run_refresh "$root" "$fx"
assert_eq "status" 1 "$status"
assert_eq "files" "$before" "$(tree_sum "$root")"
assert_contains "new set" "$fixture_fp" "$out"
assert_contains "old set" "$fp_a,$fp_b" "$out"
assert_contains "flag" "--accept-key" "$out"

# set_pin <root> <NAME> <value>: every file that declares the pin gets the value (to make one key the only one that differs).
set_pin() { local f; for f in "${dockerfiles[@]}"; do sed -i "s|^ARG $2=.*|ARG $2=$3|" "$1/$f"; done; }
# key_root <NAME>: a scratch root where NAME is the only key pin that differs from the fixtures.
key_root() {
    root=$(scratch_root); set_tag "$root"
    [[ $1 == GH_APT_FINGERPRINTS ]] || set_pin "$root" GH_APT_FINGERPRINTS "$fixture_fp"
    [[ $1 == NODESOURCE_APT_FINGERPRINTS ]] || set_pin "$root" NODESOURCE_APT_FINGERPRINTS "$node_fp"
    [[ $1 == DOCKER_APT_FINGERPRINTS ]] || set_pin "$root" DOCKER_APT_FINGERPRINTS "$docker_fp"
}

case_desc=refresh_stops_on_a_changed_docker_or_nodesource_key_set_without_accept_key
fxk="$scratch_base/fxk"; make_fixtures "$fxk"
for keyname in NODESOURCE_APT_FINGERPRINTS DOCKER_APT_FINGERPRINTS; do
    key_root "$keyname"; before=$(tree_sum "$root")
    run_refresh "$root" "$fxk"
    assert_eq "$keyname status ($out)" 1 "$status"
    assert_eq "$keyname files" "$before" "$(tree_sum "$root")"
    assert_contains "$keyname message" "pins: the $keyname changed; read it, then run refresh --accept-key" "$out"
    assert_contains "$keyname new line" "pins: $keyname " "$out"
    assert_eq "$keyname is the only key named" 1 "$(grep -c 'changed; read it' <<<"$out")"
done

case_desc=refresh_writes_a_changed_docker_and_nodesource_key_set_with_accept_key
for keyname in NODESOURCE_APT_FINGERPRINTS DOCKER_APT_FINGERPRINTS; do
    key_root "$keyname"
    run_refresh "$root" "$fxk" --accept-key
    assert_eq "$keyname status ($out)" 0 "$status"
    want_fp=$node_fp; [[ $keyname == DOCKER_APT_FINGERPRINTS ]] && want_fp=$docker_fp
    assert_eq "$keyname written" "ARG $keyname=$want_fp" "$(grep "^ARG $keyname=" "$root/$example")"
    assert_line "$keyname printed" "$keyname" "->" "$out"
    assert_eq "$keyname absent from the template" "" "$(grep "^ARG $keyname=" "$root/$template" || true)"
done

case_desc=refresh_reports_a_second_key_change_even_when_gh_is_unchanged
root=$(scratch_root); set_tag "$root"; set_pin "$root" GH_APT_FINGERPRINTS "$fixture_fp"
before=$(tree_sum "$root")
run_refresh "$root" "$fxk"
assert_eq "status ($out)" 1 "$status"
assert_eq "files" "$before" "$(tree_sum "$root")"
assert_not_contains "gh not named" "the gh apt key changed" "$out"
assert_contains "nodesource named" "the NODESOURCE_APT_FINGERPRINTS changed" "$out"
assert_contains "docker named" "the DOCKER_APT_FINGERPRINTS changed" "$out"

case_desc=the_dockerfile_and_refresh_fetch_each_key_from_the_same_url
for url in https://download.docker.com/linux/ubuntu/gpg https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key; do
    assert_contains "Dockerfile has $url" "$url" "$(<"$plugin_root/$example")"
    assert_contains "pins.sh has $url" "$url" "$(<"$pins")"
done

case_desc=refresh_writes_nothing_when_any_fetch_fails
root=$(scratch_root); set_tag "$root"; before=$(tree_sum "$root")
fx2="$scratch_base/fx2"; make_fixtures "$fx2"; rm -f "${fx2:?}/${fx_agy_arm:?}"
run_refresh "$root" "$fx2" --accept-key
assert_eq "status" 1 "$status"
assert_eq "files" "$before" "$(tree_sum "$root")"
assert_not_contains "no change lines" "->" "$out"
assert_contains "names the fault" "pins:" "$out"

case_desc=refresh_asks_the_registry_for_both_manifest_list_types
root=$(scratch_root); set_tag "$root"; fx6="$scratch_base/fx6"; make_fixtures "$fx6"
run_refresh "$root" "$fx6" --accept-key
assert_eq "status ($out)" 0 "$status"
assert_contains "oci index" "application/vnd.oci.image.index.v1+json" "$curl_args"
assert_contains "docker list" "application/vnd.docker.distribution.manifest.list.v2+json" "$curl_args"

case_desc=refresh_keeps_a_missing_final_newline
root=$(scratch_root); set_tag "$root"; fx7="$scratch_base/fx7"; make_fixtures "$fx7"
ex="$root/examples/csharp-angular/.devcontainer/Dockerfile"
printf '%s' "$(<"$ex")" > "$ex"; cp "$ex" "$scratch_base/ex.before"
run_refresh "$root" "$fx7" --accept-key
assert_eq "status ($out)" 0 "$status"
last=$(tail -c1 "$ex"; echo x); last=${last%x}
assert_eq "example still ends without a newline" "no" "$([[ $last == $'\n' ]] && echo yes || echo no)"
last=$(tail -c1 "$root/$template"; echo x); last=${last%x}
assert_eq "template still ends with a newline" "yes" "$([[ $last == $'\n' ]] && echo yes || echo no)"
d=$(diff "$scratch_base/ex.before" "$ex" | grep '^[<>]' | grep -vcE '^[<>] ARG [A-Z0-9_]+=' || true)
assert_eq "only pin lines differ" 0 "${d:-0}"

case_desc=refresh_notes_a_checksum_that_moved_under_an_unmoved_version_in_any_file
root=$(scratch_root); set_tag "$root"; fx8="$scratch_base/fx8"; make_fixtures "$fx8"
sed -i 's|^ARG CLAUDE_VERSION=.*|ARG CLAUDE_VERSION=9.9.9|' "$root/examples/csharp-angular/.devcontainer/Dockerfile"
run_refresh "$root" "$fx8" --accept-key
assert_eq "status ($out)" 0 "$status"
assert_line "flagged" "CLAUDE_SHA256_AMD64" "CHANGED under the same version" "$out"

case_desc=refresh_trap_survives_an_empty_staged_list
# shellcheck disable=SC2016 # the expansion is literal text of pins.sh
grep -qF '${STAGED[@]+"${STAGED[@]}"}' "$pins" || fail "the EXIT trap expands STAGED unsafely under set -u"

case_desc=check_survives_a_from_and_an_add_with_nothing_after_them
for line in 'FROM ' 'ADD '; do
    root=$(scratch_root)
    add_line "$root/$template" "$line"
    run_check "$root" check
    [[ $status -eq 0 || $status -eq 1 ]] || fail "[$line] status $status"
    assert_not_contains "[$line] unbound" "unbound variable" "$out$err"
    assert_not_contains "[$line] bash error" "line " "$err"
done

case_desc=pins_sh_header_states_its_floor_and_its_rules
header=$(awk '/^#/ {print; next} NR > 1 {exit}' "$pins")
for word in 'bash 4.3' 'ADD' 'FROM' 'second download' 'heredoc' 'cannot fail' 'verifies nothing' 'COPY --from' 'loop body' 'a variable' 'if, while or until condition' 'End project toolchain' 'toolchain' 'group depth' 'esac' 'fingerprint comparison' 'ONBUILD'; do assert_contains "header" "$word" "$header"; done
assert_contains "floor covers check" 'bash 4.3' "${header%%pins.sh check*}"

# refuse_case <mutation function, called with the fixture dir> <text the output must hold>
refuse_case() {
    local fxr="$scratch_base/fxr"
    rm -rf "${fxr:?}"; make_fixtures "$fxr"
    root=$(scratch_root); set_tag "$root"; before=$(tree_sum "$root")
    "$1" "$fxr"
    run_refresh "$root" "$fxr" --accept-key
    assert_eq "status" 1 "$status"
    assert_eq "files" "$before" "$(tree_sum "$root")"
    assert_eq "one pins: line" 1 "$(grep -c '^pins:' <<<"$out")"
    assert_not_contains "no change lines" "->" "$out"
    assert_contains "message" "$2" "$out"
}
mut_agy_url() { sed -i 's|storage.googleapis.com|evil.example.test|' "$1/$fx_agy_amd"; }
mut_claude_sum() { sed -i 's|"checksum":"a*"|"checksum":"xyz"|' "$1/$fx_claude"; }
mut_single_arch() { echo '{"schemaVersion":2,"config":{},"layers":[]}' > "$1/$fx_registry"; }
mut_agy_version() { sed -i 's|"version":"7.7.7"|"version":"8.8.8"|' "$1/$fx_agy_arm"; }
case_desc=refresh_refuses_an_agy_url_outside_google_storage;          refuse_case mut_agy_url "storage.googleapis.com"
case_desc=refresh_refuses_a_claude_checksum_that_is_not_64_hex;       refuse_case mut_claude_sum "64-hex checksum"
case_desc=refresh_refuses_a_single_architecture_registry_manifest;    refuse_case mut_single_arch "multi-architecture"
case_desc=refresh_refuses_agy_manifests_that_disagree_on_the_version; refuse_case mut_agy_version "disagree"

case_desc=refresh_flags_a_new_checksum_under_the_same_version
root=$(scratch_root); set_tag "$root"
fx3="$scratch_base/fx3"; make_fixtures "$fx3"
run_refresh "$root" "$fx3" --accept-key
assert_eq "first status" 0 "$status"
changed_sum=$(printf 'e%.0s' {1..64})
sed -i "s|\"linux-x64\":{\"checksum\":\"[0-9a-f]*\"|\"linux-x64\":{\"checksum\":\"$changed_sum\"|" "$fx3/$fx_claude"
run_refresh "$root" "$fx3"
assert_eq "status ($out)" 0 "$status"
assert_line "flagged" "CLAUDE_SHA256_AMD64 $claude_amd -> $changed_sum" "CHANGED under the same version" "$out"
assert_eq "other pins unchanged" 17 "$(grep -c ' unchanged$' <<<"$out")"

case_desc=refresh_keeps_the_ubuntu_tag_and_sends_the_registry_headers
root=$(scratch_root); set_tag "$root" 25.10; fx4="$scratch_base/fx4"; make_fixtures "$fx4" 25.10
run_refresh "$root" "$fx4" --accept-key
assert_eq "status ($out)" 0 "$status"
assert_contains "registry url" "https://registry-1.docker.io/v2/library/ubuntu/manifests/25.10" "$urls"
assert_contains "bearer token" "Authorization: Bearer tok" "$curl_args"
assert_contains "accept header" "Accept: application/vnd.oci.image.index.v1+json" "$curl_args"
assert_contains "tag kept in the file" "FROM ubuntu:25.10@" "$(grep '^FROM' "$root/$template")"

case_desc=refresh_flags_a_new_agy_checksum_under_the_same_version
root=$(scratch_root); set_tag "$root"
fx5="$scratch_base/fx5"; make_fixtures "$fx5"
run_refresh "$root" "$fx5" --accept-key
assert_eq "first status" 0 "$status"
changed_agy=$(printf 'f%.0s' {1..128})
sed -i "s|\"sha512\":\"[0-9a-f]*\"|\"sha512\":\"$changed_agy\"|" "$fx5/$fx_agy_amd"
run_refresh "$root" "$fx5"
assert_eq "status ($out)" 0 "$status"
assert_line "flagged" "AGY_SHA512_AMD64 $agy_amd -> $changed_agy" "CHANGED under the same version" "$out"
assert_eq "other pins unchanged" 17 "$(grep -c ' unchanged$' <<<"$out")"

# fetch_fails_case <fixture file name to remove> <text naming what could not be fetched>
fetch_fails_case() {
    local fxf="$scratch_base/fxf"
    rm -rf "${fxf:?}"; make_fixtures "$fxf"; rm -f "${fxf:?}/${1:?}"
    root=$(scratch_root); set_tag "$root"; before=$(tree_sum "$root")
    run_refresh "$root" "$fxf" --accept-key
    assert_eq "status" 1 "$status"
    assert_eq "files" "$before" "$(tree_sum "$root")"
    assert_eq "exactly one pins: line, nothing else ($out)" 1 "$(grep -c '' <<<"$out")"
    assert_contains "names the fetch" "pins: cannot fetch" "$out"
    assert_contains "names what" "$2" "$out"
}
case_desc=refresh_names_a_failed_latest_fetch
fetch_fails_case "$(fixture_name https://downloads.claude.ai/claude-code-releases/latest)" "claude-code-releases/latest"
case_desc=refresh_names_a_failed_registry_token_fetch
fetch_fails_case "$(fixture_name 'https://auth.docker.io/token?service=registry.docker.io&scope=repository:library/ubuntu:pull')" "auth.docker.io"

case_desc=refresh_notes_a_new_dotnet_or_kubectl_checksum_under_the_same_version
root=$(scratch_root); set_tag "$root"; fxe="$scratch_base/fxe"; make_fixtures "$fxe"
run_refresh "$root" "$fxe" --accept-key
assert_eq "first status ($out)" 0 "$status"
new_dn=$(printf '9%.0s' {1..128}); new_kube=$(printf '8%.0s' {1..64})
sed -i "s|\"hash\":\"$dn_amd\"|\"hash\":\"$new_dn\"|" "$fxe/$fx_dotnet"
printf '%s\n' "$new_kube" > "$fxe/$fx_kube_amd"
run_refresh "$root" "$fxe"
assert_eq "status ($out)" 0 "$status"
assert_line "dotnet flagged" "DOTNET_SHA512_AMD64 $dn_amd -> $new_dn" "CHANGED under the same version" "$out"
assert_line "kubectl flagged" "KUBECTL_SHA256_AMD64 $kube_amd -> $new_kube" "CHANGED under the same version" "$out"
assert_not_contains "versions not flagged" "KUBECTL_VERSION $kube_ver" "$out"
assert_eq "others unchanged" 16 "$(grep -c ' unchanged$' <<<"$out")"

mut_dotnet_url() { sed -i 's|builds.dotnet.microsoft.com/dotnet/Sdk/10.0.499/dotnet-sdk-10.0.499-linux-x64|evil.example.test/dotnet-sdk-linux-x64|' "$1/$fx_dotnet"; }
mut_kube_sum() { echo not-a-checksum > "$1/$fx_kube_amd"; }
mut_kube_stable() { echo latest > "$1/$fx_kube_stable"; }
mut_dotnet_hash() { sed -i "s|\"hash\":\"$dn_amd\"|\"hash\":\"abc\"|" "$1/$fx_dotnet"; }
mut_playwright() { echo '{"name":"playwright"}' > "$1/$fx_playwright"; }
case_desc=refresh_refuses_a_dotnet_url_the_dockerfile_does_not_build;  refuse_case mut_dotnet_url "the Dockerfile builds"
case_desc=refresh_refuses_a_dotnet_hash_that_is_not_128_hex;           refuse_case mut_dotnet_hash "128 hex"
case_desc=refresh_refuses_a_kubectl_checksum_that_is_not_64_hex;       refuse_case mut_kube_sum "64-hex checksum"
case_desc=refresh_refuses_a_kubectl_stable_version_that_is_not_vNNN;   refuse_case mut_kube_stable "vN.N.N"
case_desc=refresh_refuses_a_playwright_answer_with_no_version;         refuse_case mut_playwright "playwright version"

case_desc=refresh_writes_nothing_when_a_new_vendor_fetch_fails
for gone in "$fx_dotnet" "$fx_kube_stable" "$fx_kube_amd" "$fx_playwright"; do
    fetch_fails_case "$gone" "pins: cannot fetch"
done

case_desc=refresh_repairs_a_file_that_disagrees_with_the_vendor_and_the_template
root=$(scratch_root); set_tag "$root"
fx6="$scratch_base/fx6"; make_fixtures "$fx6"
run_refresh "$root" "$fx6" --accept-key
assert_eq "first status" 0 "$status"
example=examples/csharp-angular/.devcontainer/Dockerfile
sed -i 's|^ARG CLAUDE_VERSION=.*|ARG CLAUDE_VERSION=1.0.0|' "$root/$example"
status=0; chk=$(PINS_ROOT="$root" bash "$pins" check 2>&1) || status=$?
assert_eq "check sees the disagreement" 1 "$status"
run_refresh "$root" "$fx6"
assert_eq "status ($out)" 0 "$status"
assert_line "repair line" "CLAUDE_VERSION 1.0.0 -> 9.9.9" "" "$out"
assert_eq "the others stay unchanged" 17 "$(grep -c ' unchanged$' <<<"$out")"
status=0; chk=$(PINS_ROOT="$root" bash "$pins" check 2>&1) || status=$?
assert_eq "check after repair ($chk)" 0 "$status"

case_desc=refresh_refuses_when_a_non_template_file_lacks_an_arg_line
root=$(scratch_root); set_tag "$root"
sed -i '/^ARG AGY_URL_ARM64=/d' "$root/$example"
before=$(tree_sum "$root")
run_refresh "$root" "$fx6" --accept-key
assert_eq "status" 1 "$status"
assert_eq "files" "$before" "$(tree_sum "$root")"
assert_line "names file and pin" "$example" "AGY_URL_ARM64" "$out"
assert_not_contains "no change lines" "->" "$out"

case_desc=refresh_reports_a_failed_write_and_leaves_no_temp_files
# Three renames cannot be one atomic step: the guarantee is that every file is complete (never half-rewritten), that a
# failed move is reported loudly, and that no temp file is left behind. This mv fails on its second call.
root=$(scratch_root); set_tag "$root"
mvfail="$scratch_base/mvfail"; mkdir -p "$mvfail"; real_mv=$(command -v mv)
cat > "$mvfail/mv" <<STUB
#!/usr/bin/env bash
n=\$(cat "$scratch_base/mvcount" 2>/dev/null || echo 0)
echo \$((n + 1)) > "$scratch_base/mvcount"
[[ \$n -ge 1 ]] && exit 1
exec "$real_mv" "\$@"
STUB
chmod +x "$mvfail/mv"
: > "$scratch_base/mvcount"
fx7="$scratch_base/fx7"; make_fixtures "$fx7"
status=0
out=$(PATH="$mvfail:$stub_bin:$PATH" PINS_FIXTURES=$fx7 PINS_LOG="$scratch_base/urls" PINS_ROOT="$root" \
    bash "$pins" refresh --accept-key 2>&1) || status=$?
assert_eq "status" 1 "$status"
assert_contains "loud" "pins: " "$out"
assert_not_contains "no change lines printed" "->" "$out"
assert_eq "only the three files remain" 3 "$(find "$root" -type f | wc -l)"
for f in "${dockerfiles[@]}"; do
    for name in "${pin_names[@]}"; do
        pin_line=$(grep -c "^ARG $name=" "$root/$f" || true)
        assert_eq "$f $name complete" 1 "$pin_line"
    done
done


case_desc=refresh_needs_its_tools
root=$(scratch_root); set_tag "$root"; before=$(tree_sum "$root")
nojq="$scratch_base/nojq"; mkdir -p "$nojq"
for t in bash cat cp cut dirname grep gpg head mktemp mv paste rm sort sha256sum awk; do ln -sf "$(command -v "$t")" "$nojq/$t"; done
ln -sf "$stub_bin/curl" "$nojq/curl"
status=0
out=$(PATH="$nojq" PINS_ROOT="$root" "$(command -v bash)" "$pins" refresh 2>&1) || status=$?
assert_eq "status" 1 "$status"
assert_contains "message" "pins: needs jq" "$out"
assert_eq "files" "$before" "$(tree_sum "$root")"

case_desc=refresh_works_with_only_shasum_on_path
root=$(scratch_root); set_tag "$root"
fx_shasum="$scratch_base/fx_shasum"; make_fixtures "$fx_shasum"
onlyshasum="$scratch_base/onlyshasum"; mkdir -p "$onlyshasum"
for t in bash cat chmod cp cut dirname env grep gpg head mkdir mktemp mv paste rm sed sort tail tr awk; do
    if command -v "$t" >/dev/null 2>&1; then ln -sf "$(command -v "$t")" "$onlyshasum/$t"; fi
done
if command -v shasum >/dev/null 2>&1; then
    ln -sf "$(command -v shasum)" "$onlyshasum/shasum"
else
    real_sha=$(command -v sha256sum)
    printf '#!/usr/bin/env bash\nshift 2\nexec "%s" "$@"\n' "$real_sha" >"$onlyshasum/shasum"
    chmod +x "$onlyshasum/shasum"
fi
ln -sf "$(command -v jq)" "$onlyshasum/jq"
ln -sf "$stub_bin/curl" "$onlyshasum/curl"
status=0
out=$(PATH="$onlyshasum" PINS_FIXTURES=$fx_shasum PINS_LOG="$scratch_base/urls" PINS_ROOT="$root" \
    "$(command -v bash)" "$pins" refresh --accept-key 2>&1) || status=$?
assert_eq "shasum-only status ($out)" 0 "$status"

case_desc=refresh_bad_calls_exit_2
root=$(scratch_root)
for args in "--frob" "extra" "--accept-key extra"; do
    # shellcheck disable=SC2086 # the words of $args are the arguments
    run_check "$root" refresh $args
    assert_eq "[$args] status" 2 "$status"
    [[ $err == *"usage: pins.sh"* ]] || fail "[$args] no usage line on stderr: [$err]"
done

# section <file> <heading line prefix>: prints the lines from the heading to the next "## " heading.
doc_section() { awk -v h="$2" 'index($0, h) == 1 {on=1; print; next} on && /^## / {exit} on' "$plugin_root/$1"; }

case_desc=installing_md_lists_only_what_is_still_unverified
sec=$(doc_section docs/installing.md "## What is downloaded and not verified")
rows=$(grep '^|' <<<"$sec" || true)
for s in 'FROM ubuntu:26.04' 'claude.ai/install.sh' 'antigravity.google/cli/install.sh' 'apt key'; do
    assert_not_contains "rows" "$s" "$rows"
done
for s in 'update themselves' 'apt' 'SHA256SUMS'; do
    assert_contains "rows" "$s" "$rows"
done
assert_not_contains "section" "Pinning the rest is a separate piece of work" "$sec"

case_desc=installing_md_says_what_is_pinned
sec=$(awk 'index($0, "What is pinned") == 1 {on=1} on && /^## / {exit} on' "$plugin_root/docs/installing.md")
for s in UBUNTU_DIGEST GH_APT_FINGERPRINTS CLAUDE_VERSION 'tools/pins.sh refresh' '```mermaid'; do
    assert_contains "pinned section" "$s" "$sec"
done

case_desc=installing_md_says_what_the_install_steps_fetch
sec=$(doc_section docs/installing.md "## What is downloaded and not verified")
rows=$(grep '^|' <<<"$sec" || true)
# shellcheck disable=SC2016 # the backticks are literal text in the docs row
for s in 'claude install' 'agy install' 'image build' 'before `agy install` runs'; do
    assert_contains "rows" "$s" "$rows"
done
assert_not_contains "rows" "may fetch files itself" "$rows"

case_desc=installing_md_names_every_pin
doc=$(cat "$plugin_root/docs/installing.md")
for name in "${pin_names[@]}" "${example_pin_names[@]}"; do
    assert_contains "installing.md" "$name" "$doc"
done
chromium_rows=$(grep '^|' <<<"$doc" | grep 'Chromium' || true)
assert_contains "Chromium row" "not" "$chromium_rows"
assert_contains "Chromium row" "checksum" "$chromium_rows"

case_desc=installing_md_says_how_a_seed_dockerfile_gets_a_new_key
sec=$(awk 'index($0, "What is pinned") == 1 {on=1} on && /^## / {exit} on' "$plugin_root/docs/installing.md")
for s in GH_APT_FINGERPRINTS seed 'by hand'; do
    assert_contains "pinned section" "$s" "$sec"
done
diagram=$(awk '/^```mermaid/ {on=1; next} /^```/ {on=0} on' <<<"$sec")
assert_contains "diagram" "installed binary" "$diagram"

case_desc=release_checklist_has_the_refresh_step_before_prepare
rc="$plugin_root/docs/release-checklist.md"
refresh_line=$(grep -n 'bash tools/pins.sh refresh' "$rc" | head -1 | cut -d: -f1 || true)
prepare_line=$(grep -n 'bash tools/release.sh prepare' "$rc" | head -1 | cut -d: -f1 || true)
grep -q 'bash tools/pins.sh check' "$rc" || fail "no pins.sh check in the checklist"
if [[ -z $refresh_line || -z $prepare_line ]]; then
    fail "refresh line [$refresh_line] or prepare line [$prepare_line] missing"
else
    [[ $refresh_line -lt $prepare_line ]] || fail "refresh (line $refresh_line) is not before prepare (line $prepare_line)"
fi

case_desc=container_templates_md_says_the_pins_are_a_seed_file
ct=$(doc_section docs/container-templates.md "## Managed and seed files")
grep -qF "tools/pins.sh" <<<"$ct" || fail "page lacks tools/pins.sh"
grep -qF "seed" <<<"$ct" || fail "page lacks seed"

case_desc=check_enforces_workflow_sha_pins_and_superpowers_agreement
full_root() {
    local d f
    d=$(scratch_root)
    for f in .github/workflows/ci.yml .github/workflows/qc-verdict.yml templates/workflows/ci.yml templates/workflows/qc-verdict.yml \
        install.sh .devcontainer/scripts/plugins.sh; do
        mkdir -p "$d/$(dirname "$f")"
        cp "$plugin_root/$f" "$d/$f"
    done
    echo "$d"
}
root=$(full_root)
run_check "$root" check
assert_eq "full scratch root ok" 0 "$status"
assert_eq "full scratch root empty output" "" "$out"

root=$(full_root)
sed -i 's|actions/checkout@[0-9a-f]\{40\}|actions/checkout@v7|' "$root/.github/workflows/qc-verdict.yml"
run_check "$root" check
assert_eq "unpinned workflow fails" 1 "$status"
assert_line "unpinned workflow message" ".github/workflows/qc-verdict.yml" "not pinned to a 40-char commit SHA" "$out"

root=$(full_root)
sed -i 's|actions/checkout@[0-9a-f]\{40\}|actions/checkout@aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa|' "$root/templates/workflows/qc-verdict.yml"
run_check "$root" check
assert_eq "mismatched action sha fails" 1 "$status"
assert_line "mismatched action sha message" "templates/workflows/qc-verdict.yml" "actions/checkout is pinned to aaaa" "$out"

root=$(full_root)
sed -i 's|^SUPERPOWERS_SHA=.*|SUPERPOWERS_SHA=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa|' "$root/.devcontainer/scripts/plugins.sh"
run_check "$root" check
assert_eq "mismatched superpowers sha fails" 1 "$status"
assert_line "mismatched superpowers sha message" ".devcontainer/scripts/plugins.sh" "SUPERPOWERS_SHA" "$out"

root=$(full_root)
sed -i 's|^SUPERPOWERS_TAG=.*|SUPERPOWERS_TAG=main|' "$root/install.sh"
run_check "$root" check
assert_eq "malformed superpowers tag fails" 1 "$status"
assert_line "malformed superpowers tag message" "install.sh" "SUPERPOWERS_TAG: malformed value" "$out"

case_desc=pins_sh_is_shellcheck_clean
status=0
sc_out=$(shellcheck "$pins" 2>&1) || status=$?
assert_eq "status ($sc_out)" 0 "$status"

if [[ $failures -gt 0 ]]; then
    echo "$failures failure(s)"
    exit 1
fi
echo "all cases passed"
