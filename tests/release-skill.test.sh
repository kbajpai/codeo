#!/usr/bin/env bash
# Guards the /codeo:release skill (skills/release/SKILL.md), its role-guard overlay, and the removal
# of the legacy repo-local .claude/skills/release/SKILL.md.
#
#   bash tests/release-skill.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
skill="$repo/skills/release/SKILL.md"
overlay="$repo/.codeo/overlays/release.md"
seed="$repo/templates/containers/.codeo/overlays/release.md"

failures=0
fail() {
    printf 'FAIL %s: %s\n' "$1" "$2"
    failures=$((failures + 1))
}

# 1. Plugin skill exists; legacy repo-local skill is gone.
[[ -f $skill ]] || fail "exists" "missing skills/release/SKILL.md"
[[ ! -e "$repo/.claude/skills/release/SKILL.md" ]] || fail "legacy-removed" "legacy .claude/skills/release/SKILL.md still present"

# 2. Frontmatter, rules, role-guard point, and agy compatibility cues.
grep -q '^name: release$' "$skill" || fail "frontmatter" "missing name: release"
grep -q '^model: sonnet$' "$skill" || fail "frontmatter" "missing model: sonnet"
grep -qF '<!-- point: release/role-guard -->' "$skill" || fail "role-guard" "missing release/role-guard point"
for id in release-01 release-02 release-03 release-04 release-05; do
    grep -qF "<!-- rule: $id -->" "$skill" || fail "rules" "missing rule $id"
done
grep -qF 'Host runtime & plugin root.' "$skill" || fail "dual-engine" "missing Host runtime & plugin root paragraph"
grep -qF 'Single-engine isolation' "$skill" || fail "dual-engine" "missing Single-engine isolation guidance"

# 3. Home-only overlay + template seed match and run role.sh --check release + home-sync.sh.
[[ -f $overlay ]] || fail "overlay" "missing .codeo/overlays/release.md"
[[ -f $seed ]] || fail "seed" "missing templates/containers/.codeo/overlays/release.md"
cmp -s "$overlay" "$seed" || fail "overlay-sync" "overlay differs from template seed"
grep -qF 'role.sh --check release' "$overlay" || fail "overlay-check" "overlay missing role.sh --check release"
grep -qF 'home-sync.sh' "$overlay" || fail "overlay-sync" "overlay missing home-sync.sh"

# 4. Key workflow contracts: container preview, /codeo:docs integration, --skip-docs, no issue ceremony, single approval gate.
for needle in \
    'bash "${CLAUDE_PLUGIN_ROOT}/scripts/release.sh"' \
    '--preview' \
    '--dry-run' \
    '--prepare-only' \
    '--skip-docs' \
    '/codeo:docs' \
    'tools/release.sh prepare' \
    'tools/release.sh publish --verified-tree' \
    'codeo gate' \
    'CODEO_PROGRESS=1' \
    'explicit engineer approval' \
    'Never set `CODEO_RELEASE_CONFIRM`' \
    'without requiring a GitHub release issue'; do
    grep -qF -- "$needle" "$skill" || fail "contract" "skills/release/SKILL.md missing [$needle]"
done

# 5. No bare scripts/*.sh references outside the allowed CLAUDE_PLUGIN_ROOT call form.
stripped=$(sed -E 's#bash "\$\{CLAUDE_PLUGIN_ROOT\}/scripts/[A-Za-z0-9_.-]+\.sh"##g' "$skill")
if grep -qE 'scripts/[A-Za-z0-9_.-]+\.sh' <<<"$stripped"; then
    fail "script-form" "bare scripts/*.sh reference found outside CLAUDE_PLUGIN_ROOT call form"
fi

if ((failures > 0)); then
    exit 1
fi
echo "all cases passed"
