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

if [[ $fail -eq 0 ]]; then echo "all cases passed"; else exit 1; fi
