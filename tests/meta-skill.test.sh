#!/usr/bin/env bash
# Pins /codeo:meta: the skill names its script and the closing block, carries no guard, point or rule
# marker; docs/skills.md has its section and docs/handoff.md its default-next-goal row.
#
#   bash tests/meta-skill.test.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
skill="$repo/skills/meta/SKILL.md"
fail=0
# The changelog text as a release leaves it: CHANGELOG.md, then every fragment still in changelog.d.
cl=$(mktemp)
trap 'rm -f "$cl"' EXIT
(cd "$repo" && bash tools/changelog.sh cat) > "$cl" || { printf 'FAIL tools/changelog.sh cat failed\n'; exit 1; }
# page_path: a page of the repo, or the changelog text for the name "changelog".
page_path() { if [[ $1 == changelog ]]; then printf '%s' "$cl"; else printf '%s' "$repo/$1"; fi; }
check_fail() { printf 'FAIL %s\n' "$1"; fail=1; }

[[ -f $skill ]] || { printf 'FAIL skills/meta/SKILL.md does not exist\n'; exit 1; }
grep -qxF 'name: meta' "$skill" || check_fail "frontmatter name is not meta"
grep -qxF 'model: haiku' "$skill" || check_fail "frontmatter model is not haiku"
grep -qE '^description: .*which machine is this.*host info.*meta.*where is this container running' "$skill" || check_fail "the description lacks the triggers"
body=$(awk 'n>=2{print} /^---$/{n++}' "$skill" | awk 'NF' | head -1)
[[ $body == 'Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.' ]] ||
    check_fail "the first body line is not the precedence line: $body"
grep -qF 'bash "${CLAUDE_PLUGIN_ROOT}/scripts/meta.sh"' "$skill" || check_fail "the skill does not run scripts/meta.sh"
grep -qF -- '--verbose' "$skill" || check_fail "the skill does not mention --verbose"
grep -qF -- '--full' "$skill" || check_fail "the skill does not mention --full"
grep -qF '${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block' "$skill" || check_fail "the skill does not cite the closing block"
for label in '**Done:**' '**Next goal:**' '**Steps:**'; do
    grep -qF -- "$label" "$skill" || check_fail "the skill lacks the closing-block label $label"
done
! grep -qF 'Read the template' "$skill" || check_fail "the skill still tells the model to read the template"
! grep -qF 'Read tool' "$skill" || check_fail "the skill still mentions the Read tool"
for bad in role-guard 'point:' 'rule:'; do
    ! grep -qF -- "$bad" "$skill" || check_fail "the skill contains: $bad"
done
grep -qxF '## meta' "$repo/docs/skills.md" || check_fail "docs/skills.md has no ## meta section"
grep -qF '| `meta` |' "$repo/docs/handoff.md" || check_fail "docs/handoff.md has no meta row"

# Documentation: the pages that describe the host record and the host scripts.
grep -qF '/codeo:meta' "$repo/docs/setting-up.md" || check_fail "docs/setting-up.md does not name /codeo:meta"
grep -qF 'codeo-host.sh' "$repo/docs/setting-up.md" || check_fail "docs/setting-up.md does not name codeo-host.sh"
for page in .devcontainer/README.md .sbx/README.md; do
    grep -qF '.codeo-host' "$repo/$page" || check_fail "$page does not name .codeo-host"
done
grep -qF 'codeo-host.sh' "$repo/docs/container-templates.md" || check_fail "docs/container-templates.md does not name codeo-host.sh"
bullets=$(grep -cE '^- .*\(#223\)\.$' "$cl" || true)
[[ $bullets -ge 4 ]] || check_fail "the changelog text has fewer than four (#223). bullets"
bad=$(grep '^- ' "$cl" | grep -F '#223' | grep -vE '\(#223\)\.?$' || true)
[[ -z $bad ]] || check_fail "a changelog bullet naming #223 does not end (#223): $bad"
for page in README.md docs/installing.md docs/setting-up.md docs/first-workflow.md docs/configuration.md docs/troubleshooting.md docs/uninstalling.md docs/updating.md; do
    ! grep -qF "or the sbx script" "$repo/$page" || check_fail "$page says the sbx script writes late for every command"
done
for page in README.md docs/installing.md docs/setting-up.md docs/first-workflow.md docs/configuration.md docs/troubleshooting.md docs/uninstalling.md docs/updating.md .devcontainer/README.md .sbx/README.md; do
    ! grep -qiE 'three scripts' "$repo/$page" || check_fail "$page still says three scripts"
done

# The late-record commands of a container are `codeo home` and `codeo shell`: `codeo issue` stops at an existing container.
for page in README.md docs/setting-up.md .devcontainer/README.md changelog; do
    for bad in '`codeo home`, `codeo issue` or `codeo shell`' '`codeo home`, `codeo issue` and `codeo shell`' \
        '`codeo home`, `codeo issue`, `codeo shell`' 'codeo home, codeo issue or codeo shell'; do
        ! grep -qF -- "$bad" "$(page_path "$page")" || check_fail "$page lists codeo issue as a late-record command: $bad"
    done
done

# Round 2 documentation: the private-address rule, the cmd-mode record, the unguarded skills.
! grep -qF 'records that address' "$repo/README.md" || check_fail "README.md still says a public interface records that address"
for page in docs/setting-up.md .devcontainer/README.md; do
    ! grep -qF 'records that address' "$repo/$page" || check_fail "$page still says a public interface records that address"
    grep -qF "unknown: the host's address is public, so it is not recorded" "$repo/$page" ||
        check_fail "$page does not give the public-address reason"
    grep -qF 'WSL2' "$repo/$page" || check_fail "$page does not give the WSL2 caveat"
done
grep -qF '`/codeo:doctor`, `/codeo:meta` and `/codeo:setup` are outside the guard' "$repo/.devcontainer/README.md" ||
    check_fail ".devcontainer/README.md does not name meta among the skills outside the guard"
grep -qF 'doctor, meta and setup are not guarded' "$repo/.devcontainer/scripts/role.sh" ||
    check_fail "role.sh does not name meta among the unguarded skills"
grep -qF 'codeo issue <N> --sandbox' "$repo/.sbx/README.md" || check_fail ".sbx/README.md does not name codeo issue <N> --sandbox"
grep -qF 'says so' "$repo/.sbx/README.md" || check_fail ".sbx/README.md does not say /codeo:meta names the route"
grep -qF 'only when a launcher did not start the container (`CODEO_CMD_MODE` unset)' "$repo/.devcontainer/README.md" ||
    check_fail ".devcontainer/README.md does not state the cmd-mode rule"
grep -qF 'works in the home container, an issue container and a sandbox' "$repo/.devcontainer/README.md" ||
    check_fail ".devcontainer/README.md does not say where /codeo:meta works"
grep -qF 'private' "$cl" || check_fail "the changelog lacks the private-address rule"
grep -qF 'CODEO_CMD_MODE' "$cl" || check_fail "the changelog lacks the cmd-mode rule"
while IFS= read -r line; do
    [[ $line == '- '* && $line == *'#223'* ]] || continue
    [[ $line == *' (#223).' ]] || check_fail "the changelog bullet naming #223 does not end (#223).: ${line:0:60}"
done < "$cl"

# Round 3 documentation: the placeholder, default-route and sandbox-late rules.
! grep -qF "first private address of the host's own network interface" "$repo/README.md" || check_fail "README.md still says the first private address of the host's own network interface"
for page in docs/setting-up.md .devcontainer/README.md; do
    ! grep -qF "first private address of the host's own network interface" "$repo/$page" ||
        check_fail "$page still says the first private address of the host's own network interface"
    grep -qF 'the interface the default route uses' "$repo/$page" || check_fail "$page does not say the LAN address comes from the default route"
done
grep -qF 'sandbox marker `~/.codeo-sandbox`' "$repo/.devcontainer/README.md" ||
    check_fail ".devcontainer/README.md does not name the sandbox marker in the VS Code rule"
grep -qF 'a `Recorded by` row' "$repo/.devcontainer/README.md" || check_fail ".devcontainer/README.md does not name a Recorded by row"
meta_sec=$(sed -n '/^## meta$/,$p' "$repo/docs/skills.md")
doctor_sec=$(sed -n '/^## doctor$/,/^## meta$/p' "$repo/docs/skills.md")
[[ $meta_sec == *'Fact | Value'* ]] || check_fail "docs/skills.md meta section does not give the Fact | Value table"
[[ $doctor_sec == *'Check | Status | Detail'* ]] || check_fail "docs/skills.md doctor section does not give the Check | Status | Detail table"
[[ $doctor_sec == *'--markdown'* ]] || check_fail "docs/skills.md doctor section does not name --markdown"
grep -qF -- '--markdown' "$cl" || check_fail "the changelog lacks doctor.sh --markdown"
sk=$(sed -n '/^## meta$/,$p' "$repo/docs/skills.md")
[[ $sk == *'.codeo-sandbox'* ]] || check_fail "docs/skills.md meta section does not name .codeo-sandbox"
for needle in 'Pool role' 'This container, now' 'This sandbox, now' 'This host, now' 'haiku' '--verbose' '--full'; do
    [[ $sk == *"$needle"* ]] || check_fail "docs/skills.md meta section does not name $needle"
done
for page in .devcontainer/README.md docs/setting-up.md; do
    grep -qF 'pool_role' "$repo/$page" || check_fail "$page does not name pool_role"
    grep -qF 'pool_name' "$repo/$page" || check_fail "$page does not name pool_name"
done
grep -qF 'pool_role' "$repo/.sbx/README.md" || check_fail ".sbx/README.md does not name pool_role"
for page in README.md docs/skills.md docs/setting-up.md .devcontainer/README.md .sbx/README.md; do
    ! grep -qF 'thirteen rows' "$repo/$page" || check_fail "$page still says thirteen rows"
done
grep -qF 'image pin is not read for an existing sandbox' "$repo/.sbx/README.md" || check_fail ".sbx/README.md lacks the late-image sentence"
grep -qF 'the interface the default route uses' "$cl" || check_fail "the changelog lacks the default-route rule"
grep -qF 'replaced by the real record' "$cl" || check_fail "the changelog lacks the placeholder-replacement rule"
for page in README.md .devcontainer/README.md changelog; do
    ! grep -qF 'never a Docker bridge address' "$(page_path "$page")" || check_fail "$page overclaims: never a Docker bridge address"
done
! grep -qF 'without a route the global' "$repo/.devcontainer/README.md" || check_fail ".devcontainer/README.md says without a route"
grep -qF 'without a usable route source' "$repo/.devcontainer/README.md" || check_fail ".devcontainer/README.md lacks the usable-route-source rule"
grep -qF 'else none, or a VS Code placeholder' "$repo/.devcontainer/README.md" || check_fail ".devcontainer/README.md diagram does not draw the placeholder case"
! grep -qF 'The first line of a record it shows' "$repo/docs/skills.md" || check_fail "docs/skills.md says first line"
! grep -qF 'bridge address is skipped when the default route gives none' "$repo/README.md" || check_fail "README.md overclaims the bridge skip"
for page in docs/setting-up.md changelog; do
    grep -qF 'hostname -I` skips only the default Docker bridge, 172.17.*' "$(page_path "$page")" || check_fail "$page lacks the per-probe bridge rule"
    ! grep -qF 'bridge address is skipped when the default route gives none' "$(page_path "$page")" || check_fail "$page overclaims the bridge skip"
done
! grep -qF 'bridge address is skipped when the default route gives none' "$repo/.devcontainer/README.md" || check_fail ".devcontainer/README.md overclaims the bridge skip"
grep -qF 'skipping `docker*`, `br-*`, `virbr*`, `veth*` and the tunnel interfaces' "$repo/.devcontainer/README.md" || check_fail ".devcontainer/README.md lacks the per-probe bridge sentence"
! grep -qF 'only where `hostname -I` is the probe' "$repo/README.md" || check_fail "README.md restricts IPv6 to hostname -I"
for page in docs/setting-up.md .devcontainer/README.md; do
    grep -qF 'and so do IPv6 fc00::/7 and fe80::/10 when a probe returns one' "$repo/$page" || check_fail "$page lacks the IPv6 rule"
    ! grep -qF 'only where `hostname -I` is the probe' "$repo/$page" || check_fail "$page restricts IPv6 to hostname -I"
done

# The meta row, the skills page and the WSL exception tell the truth about what /codeo:meta reads.
meta_row=$(grep -F '[`/codeo:meta`]' "$repo/README.md" || true)
[[ -n $meta_row ]] || check_fail "README.md has no /codeo:meta row"
! grep -qF 'reads one file' <<<"$meta_row" || check_fail "the README.md /codeo:meta row still says it reads one file"
meta_sec=$(awk '/^## meta$/{f=1;next} /^## /{f=0} f' "$repo/docs/skills.md")
grep -qF 'markers decide which answer is printed' <<<"$meta_sec" || check_fail "docs/skills.md meta does not say the markers decide the answer"
! grep -qF "to word its one-line answer" <<<"$meta_sec" || check_fail "docs/skills.md meta still words the answer from markers"
grep -qF 'Host checkout: …' <<<"$meta_sec" || check_fail "docs/skills.md meta does not name the host-checkout informational line"
grep -qF 'Host checkout:' "$skill" || check_fail "skills/meta/SKILL.md does not distinguish healthy Host checkout: from No host record:"
grep -qF 'terminal sandbox' "$skill" || check_fail "skills/meta/SKILL.md does not document restricted terminal sandbox masking"
grep -qF "serve home comes from the project's codename" <<<"$meta_sec" || check_fail "docs/skills.md meta lacks the serve home from the codename"
for page in docs/setting-up.md .devcontainer/README.md; do
    grep -qF 'on WSL it is never `none`' "$repo/$page" || check_fail "$page lacks the WSL exception for wifi=none"
    grep -qF 'but no wireless one and is not WSL' "$repo/$page" || check_fail "$page wifi=none lacks the not-WSL condition"
done

# has_does_not_depend_on_pipe_timing: under pipefail, a pipe into an early-exit grep can report 141 (SIGPIPE) when
# grep quits at its first match, so a present line looks missing (and a negation can wrongly pass).
# These tests read from a here-string or a file instead.
for t in host meta meta-skill host-launch; do
    ! grep -nE '\| *grep +-[A-Za-z]*q' "$repo/tests/$t.test.sh" ||
        check_fail "has_does_not_depend_on_pipe_timing: tests/$t.test.sh pipes into an early-exit grep -q"
done

if [[ $fail -eq 0 ]]; then echo "all cases passed"; else exit 1; fi
