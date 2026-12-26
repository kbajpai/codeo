#!/usr/bin/env bash
# The container image installs agy, the optional second reviewer, after Claude Code, and the rendered
# .devcontainer/Dockerfile is the template's. Run: bash tests/run.sh agy-image
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
template="$repo/templates/containers/.devcontainer/Dockerfile"
rendered="$repo/.devcontainer/Dockerfile"
failures=0
fail() { echo "FAIL ${current:-}: $*"; failures=$((failures + 1)); }

# Dockerfile text with each RUN's continuation lines joined, comments dropped: one line per instruction.
instructions() { sed -e '/^[[:space:]]*#/d' -e ':a' -e '/\\$/{N;s/\\\n[[:space:]]*/ /;ba' -e '}' "$1"; }

# The joined RUN that checks the agy download's SHA512.
agy_run() { instructions "$1" | grep -F 'sha512sum -c -' || true; }

template_installs_agy_after_checking_its_sha512_in_one_run() {
    local line
    line=$(agy_run "$template")
    [[ $line == RUN\ * ]] || { fail "no RUN checks the agy download with sha512sum -c -"; return 0; }
    [[ $line == *'tar -xzf /tmp/agy.tar.gz -C /tmp antigravity'* ]] || fail "the same RUN does not unpack the checked archive: $line"
    [[ $line == *'install -D -m 0755 /tmp/antigravity'* ]] || fail "the same RUN does not install the unpacked binary: $line"
    [[ $line == *'&& agy --version' ]] || fail "the same RUN does not end '&& agy --version': $line"
}

template_runs_no_installer_script() {
    local code
    code=$(instructions "$template")
    ! grep -qF 'antigravity.google/cli/install.sh' <<<"$code" || fail "an instruction still runs the agy installer script"
    ! grep -qF 'claude.ai/install.sh' <<<"$code" || fail "an instruction still runs the Claude Code installer script"
    ! grep -qE 'curl[^|]*\|[[:space:]]*(ba)?sh([[:space:]]|$)' <<<"$code" || fail "an instruction pipes curl into a shell"
}

template_installs_agy_after_claude() {
    local c a
    c=$(grep -n '&& claude --version$' "$template" | head -n1 | cut -d: -f1 || true)
    a=$(grep -n '&& agy --version$' "$template" | head -n1 | cut -d: -f1 || true)
    [[ -n $c && -n $a ]] || { fail "missing the Claude install ($c) or the agy install ($a)"; return 0; }
    ((a > c)) || fail "agy is installed on line $a, not after the Claude install on line $c"
}

template_has_four_agy_pins() {
    local n
    for n in AMD64 ARM64; do
        grep -qE "^ARG AGY_URL_$n=https://storage\.googleapis\.com/antigravity-public/[^ ]+\$" "$template" || fail "no ARG AGY_URL_$n of an antigravity-public URL"
        grep -qE "^ARG AGY_SHA512_$n=[0-9a-f]{128}\$" "$template" || fail "no ARG AGY_SHA512_$n of 128 lowercase hex"
    done
}

template_says_agy_is_optional() {
    grep -qi 'agy.*optional\|optional.*agy' "$template" || fail "no comment says agy is optional"
}

# The rendered file keeps this repo's own project toolchain section, so it is not byte-equal to the template; what the template
# says about agy, the rendered file says too (containers.sh --check holds the rest of the match).
rendered_dockerfile_installs_agy_as_the_template_does() {
    local t r
    t=$(agy_run "$template")
    r=$(agy_run "$rendered")
    [[ -n $t && $t == "$r" ]] || fail "the rendered install is '$r', the template's is '$t': run bash scripts/containers.sh --force"
}

for current in template_installs_agy_after_checking_its_sha512_in_one_run template_runs_no_installer_script \
    template_installs_agy_after_claude template_has_four_agy_pins \
    template_says_agy_is_optional rendered_dockerfile_installs_agy_as_the_template_does; do
    "$current"
done
((failures == 0)) || exit 1
echo "all cases passed"
