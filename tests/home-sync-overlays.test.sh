#!/usr/bin/env bash
# Pins that the home overlays sync the home checkout: each home skill's role-guard section runs
# home-sync.sh once, after the role check; the seeds carry the same section; the skills that run
# in issue checkouts do not.
#
#   bash tests/home-sync-overlays.test.sh
#
# Prints one "FAIL <detail>" line per problem and exits 1; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo"

home_skills=(init triage docs cleanup issue release)
seeded=(init triage cleanup issue release)
issue_skills=(plan implement qc close)
sentence='Then, when the check exited 0, run `bash .devcontainer/scripts/home-sync.sh` from the project root and relay the one line it prints (it prints nothing when the checkout is current). It never stops the skill: go on whatever it printed or exited, and when the file is missing say so in one line and go on.'
fails=0
fail() { printf 'FAIL %s\n' "$1"; fails=1; }

# section <file>: the body of the "## role-guard" section (up to the next "## " heading).
section() { awk '/^## role-guard[[:space:]]*$/{p=1;next} /^## /{p=0} p' "$1"; }

for s in "${home_skills[@]}"; do
    rc=0
    text=$(bash scripts/overlay.sh "$s" role-guard 2>&1) || rc=$?
    if [[ "$rc" -ne 0 ]]; then fail "$s: overlay.sh $s role-guard exited $rc"; continue; fi
    n=$(grep -oF home-sync.sh <<<"$text" | wc -l || true)
    [[ "$n" -eq 1 ]] || fail "$s: home-sync.sh appears $n times in the role-guard text, expected once"
    [[ "$text" == *"$sentence"* ]] || fail "$s: role-guard text lacks the home-sync sentence verbatim"
    pre=${text%%home-sync.sh*}
    [[ "$pre" == *"role.sh --check $s"* ]] || fail "$s: home-sync.sh does not come after role.sh --check $s"
done

for s in "${seeded[@]}"; do
    seed="templates/containers/.codeo/overlays/$s.md"
    n=$(section "$seed" | grep -oF home-sync.sh | wc -l || true)
    [[ "$n" -eq 1 ]] || fail "$s seed: home-sync.sh appears $n times in role-guard, expected once"
    [[ "$(section "$seed")" == *"$sentence"* ]] || fail "$s seed: role-guard lacks the home-sync sentence verbatim"
    [[ "$(section "$seed")" == "$(section ".codeo/overlays/$s.md")" ]] ||
        fail "$s seed: role-guard section differs from .codeo/overlays/$s.md"
done

for s in "${issue_skills[@]}"; do
    ! grep -qF 'home-sync.sh' ".codeo/overlays/$s.md" || fail "$s: overlay mentions home-sync.sh"
done

[[ "$fails" -eq 0 ]] || exit 1
echo "all cases passed"
