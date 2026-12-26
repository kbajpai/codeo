#!/usr/bin/env bash
# Every skill ends with the closing block docs/handoff.md defines, so each SKILL.md must cite it,
# and the section it cites must exist with the three labels the block is made of.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
status=0
fail() { echo "FAIL: $1" >&2; status=1; }

doc="$root/docs/handoff.md"
grep -q '^## Closing block$' "$doc" || fail "docs/handoff.md has no '## Closing block' section"
block=$(sed -n '/^## Closing block$/,/^## Spinning out subagents$/p' "$doc")
for label in '**Done:**' '**Next goal:**' '**Steps:**'; do
    grep -qF -- "$label" <<<"$block" || fail "the Closing block section lacks $label"
done

for skill in "$root"/skills/*/SKILL.md; do
    name=$(basename "$(dirname "$skill")")
    grep -qF 'docs/handoff.md → Closing block' "$skill" ||
        fail "skills/$name/SKILL.md does not cite docs/handoff.md → Closing block"
    grep -q '^- Hands off to nobody\. .*adds nothing\.$' "$root/docs/skills.md" &&
        fail "docs/skills.md still says $name adds nothing after its output"
done

for name in setup; do
    grep -qF 'Read the template with the Read tool, not with a Bash command.' "$root/skills/$name/SKILL.md" ||
        fail "skills/$name/SKILL.md does not tell the model to read the closing-block template with the Read tool"
done

# The doctor and meta skills run on a small model and write the block out themselves, so they must not send the model to read the template.
for name in doctor meta; do
    wskill="$root/skills/$name/SKILL.md"
    for label in '**Done:**' '**Next goal:**' '**Steps:**'; do
        grep -qF -- "$label" "$wskill" || fail "skills/$name/SKILL.md lacks the closing-block label $label"
    done
    ! grep -qF 'Read the template' "$wskill" || fail "skills/$name/SKILL.md still tells the model to read the template"
done

[ "$status" -eq 0 ] && echo "all cases passed"
exit "$status"
