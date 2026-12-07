#!/usr/bin/env bash
# The container image installs agy, the optional second reviewer, after Claude Code, and the rendered
# .devcontainer/Dockerfile is the template's. Run: bash tests/run.sh agy-image
set -euo pipefail
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
template="$repo/templates/containers/.devcontainer/Dockerfile"
rendered="$repo/.devcontainer/Dockerfile"
failures=0
fail() { echo "FAIL ${current:-}: $*"; failures=$((failures + 1)); }

# Dockerfile text with each RUN's continuation lines joined, comments dropped: one line per instruction.
instructions() { sed -e '/^[[:space:]]*#/d' -e ':a' -e '/\\$/{N;s/\\\n[[:space:]]*/ /;ba' -e '}' "$1"; }

installer_url='curl -fsSL https://antigravity.google/cli/install.sh | bash'

template_installs_agy_with_a_version_check_in_one_run() {
    local line
    line=$(instructions "$template" | grep -F "$installer_url" || true)
    [[ $line == RUN\ * ]] || { fail "no RUN holds the agy installer line"; return 0; }
    [[ $line == *"$installer_url && agy --version"* ]] || fail "the same RUN lacks '&& agy --version': $line"
}

template_installs_agy_after_claude() {
    local c a
    c=$(grep -n 'claude.ai/install.sh' "$template" | head -n1 | cut -d: -f1 || true)
    a=$(grep -n 'antigravity.google/cli/install.sh' "$template" | head -n1 | cut -d: -f1 || true)
    [[ -n $c && -n $a ]] || { fail "missing the Claude install ($c) or the agy install ($a)"; return 0; }
    ((a > c)) || fail "agy is installed on line $a, not after the Claude install on line $c"
}

template_says_agy_is_optional() {
    grep -qi 'agy.*optional\|optional.*agy' "$template" || fail "no comment says agy is optional"
}

# The rendered file keeps this repo's own project toolchain section, so it is not byte-equal to the template; what the template
# says about agy, the rendered file says too (containers.sh --check holds the rest of the match).
rendered_dockerfile_installs_agy_as_the_template_does() {
    local t r c a
    t=$(instructions "$template" | grep -F "$installer_url" || true)
    r=$(instructions "$rendered" | grep -F "$installer_url" || true)
    [[ -n $t && $t == "$r" ]] || { fail "the rendered install is '$r', the template's is '$t': run bash scripts/containers.sh --force"; return 0; }
    c=$(grep -n 'claude.ai/install.sh' "$rendered" | head -n1 | cut -d: -f1 || true)
    a=$(grep -n 'antigravity.google/cli/install.sh' "$rendered" | head -n1 | cut -d: -f1 || true)
    ((a > c)) || fail "rendered: agy on line $a is not after Claude on line $c"
}

for current in template_installs_agy_with_a_version_check_in_one_run template_installs_agy_after_claude \
    template_says_agy_is_optional rendered_dockerfile_installs_agy_as_the_template_does; do
    "$current"
done
((failures == 0)) || exit 1
echo "all cases passed"
