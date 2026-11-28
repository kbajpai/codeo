#!/usr/bin/env bash
# Pins /codeo:meta: the skill names its script and the closing block, carries no guard, point or rule
# marker; docs/skills.md has its section and docs/handoff.md its default-next-goal row.
#
#   bash tests/meta-skill.test.sh
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
skill="$repo/skills/meta/SKILL.md"
fail=0
check_fail() { printf 'FAIL %s\n' "$1"; fail=1; }

[[ -f $skill ]] || { printf 'FAIL skills/meta/SKILL.md does not exist\n'; exit 1; }
grep -qxF 'name: meta' "$skill" || check_fail "frontmatter name is not meta"
grep -qxF 'model: sonnet' "$skill" || check_fail "frontmatter model is not sonnet"
grep -qE '^description: .*which machine is this.*host info.*meta.*where is this container running' "$skill" || check_fail "the description lacks the triggers"
body=$(awk 'n>=2{print} /^---$/{n++}' "$skill" | awk 'NF' | head -1)
[[ $body == 'Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.' ]] ||
    check_fail "the first body line is not the precedence line: $body"
grep -qF 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/meta.sh"' "$skill" || check_fail "the skill does not run scripts/meta.sh"
grep -qF '${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block' "$skill" || check_fail "the skill does not cite the closing block"
grep -qF 'Read tool' "$skill" || check_fail "the skill does not say to read the template with the Read tool"
for bad in role-guard 'point:' 'rule:'; do
    ! grep -qF -- "$bad" "$skill" || check_fail "the skill contains: $bad"
done
grep -qxF '## meta' "$repo/docs/skills.md" || check_fail "docs/skills.md has no ## meta section"
grep -qF '| `meta` |' "$repo/docs/handoff.md" || check_fail "docs/handoff.md has no meta row"

# Documentation: the pages that describe the host record and the host scripts.
grep -qF '/codeo:meta' "$repo/README.md" || check_fail "README.md does not name /codeo:meta"
grep -qF 'codeo-host.sh' "$repo/README.md" || check_fail "README.md does not name codeo-host.sh"
for page in .devcontainer/README.md .sbx/README.md; do
    grep -qF '.codeo-host' "$repo/$page" || check_fail "$page does not name .codeo-host"
done
grep -qF 'codeo-host.sh' "$repo/docs/container-templates.md" || check_fail "docs/container-templates.md does not name codeo-host.sh"
frag="$repo/changelog.d/223.md"
if [[ -f $frag ]]; then
    bullets=$(grep -c '^- ' "$frag" || true)
    [[ $bullets -ge 4 ]] || check_fail "changelog.d/223.md has fewer than four bullets"
    bad=$(grep '^- ' "$frag" | grep -vE '\(#223\)\.?$' || true)
    [[ -z $bad ]] || check_fail "a changelog.d/223.md bullet does not end (#223): $bad"
else
    check_fail "changelog.d/223.md does not exist"
fi
! grep -qF "or the sbx script" "$repo/README.md" || check_fail "README.md says the sbx script writes late for every command"
for page in README.md .devcontainer/README.md .sbx/README.md; do
    ! grep -qiE 'three scripts' "$repo/$page" || check_fail "$page still says three scripts"
done

# The late-record commands of a container are `codeo home` and `codeo shell`: `codeo issue` stops at an existing container.
for page in README.md .devcontainer/README.md changelog.d/223.md; do
    for bad in '`codeo home`, `codeo issue` or `codeo shell`' '`codeo home`, `codeo issue` and `codeo shell`' \
        '`codeo home`, `codeo issue`, `codeo shell`' 'codeo home, codeo issue or codeo shell'; do
        ! grep -qF -- "$bad" "$repo/$page" || check_fail "$page lists codeo issue as a late-record command: $bad"
    done
done

# has_does_not_depend_on_pipe_timing: under pipefail, a pipe into an early-exit grep can report 141 (SIGPIPE) when
# grep quits at its first match, so a present line looks missing (and a negation can wrongly pass).
# These tests read from a here-string or a file instead.
for t in host meta meta-skill host-launch; do
    ! grep -nE '\| *grep +-[A-Za-z]*q' "$repo/tests/$t.test.sh" ||
        check_fail "has_does_not_depend_on_pipe_timing: tests/$t.test.sh pipes into an early-exit grep -q"
done

if [[ $fail -eq 0 ]]; then echo "all cases passed"; else exit 1; fi
