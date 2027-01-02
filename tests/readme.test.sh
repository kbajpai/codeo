#!/usr/bin/env bash
# Guards README.md, docs/updating.md and docs/home-checkout.md as the complete guide:
#   commands         every /codeo:<name> is a directory under skills/
#   paths            every path-shaped word in a backticked span (.codeo/ docs/ scripts/ tests/ hooks/ lib/ skills/ .devcontainer/)
#                    resolves to a file or directory; .codeo/active and .codeo/intake are allowed by name (gitignored).
#                    .codeo/, .codeo/.gitignore, .codeo/config.json and docs/plans/, which these pages name for a
#                    user's project, resolve only because codeo uses itself, so this check cannot catch a path a
#                    new project lacks
#   links            every relative link resolves, and its #anchor is a GitHub slug of a heading in the target
#   slugs            a self-check: repeated headings get -1, -2 as GitHub does (so a link to the second one resolves)
#   config-keys      the Configuration table lists exactly the keys in known_keys below (a hand-kept list: a key the
#                    code starts reading is added there by hand), and each key's last segment (its parent, for name,
#                    paths, build and test) appears somewhere in the code, a weak check ("stacks" only in scripts/setup.sh, "read by nothing")
#   sections         the "##" headings are the five expected ones, in order; README.md has no Contents, is under 200
#                    lines and its mermaid block names each of the six steps
#   start-here       Start here links #installing, #setting-a-project-up and #your-first-workflow; its step 6 names
#                    /codeo:close and says "again"
#   walkthrough      Your first workflow has six "##" steps: issue, init, plan, implement, qc, close
#   troubleshooting  the four new entries sit beside the existing doctor entries
#   lock-entry       the stuck-lock entry, sentence by sentence: found 0 -> /codeo:init #<N>; found more than one -> more than one
#                    init.md names the branch (archived too); reconcile by hand -> the branch HEAD is on and origin/<branch> have diverged
#   setup-steps      Setting a project up has ### 1. 2. 3., Running on the host, then Adopting codeo with containers; no prose line starts with a space or tab or lazily continues a list item
#   adopting-paths   Setting a project up has an "Adopting codeo with containers" section naming scripts/codeo-init.sh and
#                    /codeo:setup --containers and linking docs/container-templates.md
#   troubleshooting-groups
#                    Troubleshooting has three ### groups in order; the doctor group's bold leads are the thirty
#                    check names; the Installing and the pin group opens with its two entries; the intro says three groups
#   adopting-guard   docs/home-checkout.md has "Adopting the guard in your project" (role-guard, .codeo/overlays/,
#                    /codeo:doctor); the README role-guard entry and docs/extension-points.md link to it
#   adopting-guard-ships  the Adopting the guard section no longer says role.sh "is not shipped" and says
#                    `/codeo:setup --containers` writes it
#   doctor-skips     each check scripts/doctor.sh reports as "skipped: config is unusable" is named in the sentence that
#                    says the config is unusable, in Setting a project up and in the `config.` troubleshooting entry
#   updating         docs/updating.md's Updating superpowers section says restart
#   skill-count      docs/handoff.md has a line starting "Six pipeline skills" (and none "Seven"), docs/skills.md one starting "Six skills form the pipeline"
#   home-checkout    docs/home-checkout.md says what a missing jq and an existing container do
#   host-command     Installing points at the codeo command's section of .devcontainer/README.md; home-checkout.md and
#                    .devcontainer/README.md carry the macOS notes (flock, the keychain over SSH)
#   quick-start      README.md links docs/quickstart.md twice and docs/setting-up.md counts 28 written, 1 kept in the adoption transcript
#   pipefail-safe    no code line in this file ends a pipeline in an early-exit consumer (`grep -q`, `grep -m`, `head`),
#                    including across a line break
# Headings and backticked tokens inside a ``` fence do not count; commands inside a fence do.
#
#   bash tests/readme.test.sh
#
# Exits 0 and prints "all cases passed" when every check passes; prints one "FAIL <check>: <detail>"
# line per problem and exits 1 otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo"

export LC_ALL=C

readme=README.md
expected_sections=("How it works" "Quick start" Documentation "The skills" Contributing)
known_keys="schema repo.owner repo.name baseBranch codename plugin.repo plugin.ref plugin.allow plugin.sha tools suites[].name suites[].paths
suites[].build suites[].test suites[].filter suites[].parallel suites[].runner suites[].preflight suites[].cacheDirs skipGlobs docsDir plansDir invariants modules
labelTypes stacks board.owner board.gateProject board.projects board.statuses.backlog board.statuses.ready
board.statuses.inProgress board.statuses.inReview board.statuses.done issue.priority triage.parkedDays prune.keep
resources[].name resources[].paths resources[].parameterised environment.resource environment.hooks.start
environment.hooks.preflight gate.mode gate.macHost gate.macMode gate.linuxHost gate.linuxMode gate.prReview gate.queueLabel gate.gatekeeper gate.appId gate.requireApproval gate.allowHostRunner environment.hooks.activate environment.hooks.revoke environment.hooks.deploy
environment.hooks.deployed hooks.onLeaseChange models.subagent models.reviewer models.agy.subagent models.agy.reviewer review.backend review.allowPaths review.crossEngine review.agy.command review.agy.model review.agy.effort review.agy.points.<point>.model review.agy.points.<point>.effort review.agy.timeout review.agy.repoContext review.agy.mapRepos review.claude.command review.claude.model review.claude.effort review.claude.points.<point>.model review.claude.points.<point>.effort review.claude.timeout review.claude.repoContext review.claude.mapRepos ci.requiredChecks qc.requireDossier qc.exemptActors qc.exemptGlobs wiki.publish clock.chat clock.comment clock.stepTokens container.memory container.cpus container.shmSize container.ports container.envFile container.cacheVolumes[].name container.cacheVolumes[].target container.dockerSocket container.devices container.mounts[].source container.mounts[].target container.mounts[].readonly container.composeFile cloud.gcp.allowedProjects workspace.runtime workspace.capabilities team.org team.roles.<role>.team team.roles.<role>.users team.guards.readyApprovers team.guards.releaseApprovers team.guards.qaSignoffRoles team.guards.envLeases"

failed=0
fail() { printf 'FAIL %s: %s\n' "$1" "$2"; failed=1; }

# prose <file>: the file without fenced code blocks, CRLF removed.
prose() { tr -d '\r' <"$1" | awk '/^```/ { f = !f; next } !f'; }

# headings <file> <hashes>: headings of exactly that level outside fences, text only.
headings() { prose "$1" | sed -n "s/^$2 \\(.*\\)\$/\\1/p"; }

# section <file> <title> [level]: the body of the section titled <title> whose heading has <level> hashes
# (default 2), outside fences, up to the next heading of that level (a moved page's section is level 1).
section() {
    local h
    h=$(printf '%*s' "${3:-2}" '' | tr ' ' '#')
    prose "$1" | awk -v h="$h" -v t="$2" 'index($0, h " ") == 1 { on = ($0 == h " " t); next } on'
}

# slugs <file>: GitHub slugs of every heading of the file outside fences.
slugs() {
    prose "$1" | sed -n 's/^#\{1,6\} \(.*\)$/\1/p' |
        tr 'A-Z' 'a-z' | sed 's/[^a-z0-9 _-]//g; s/ /-/g' |
        awk '{ n = seen[$0]++; print (n ? $0 "-" n : $0) }'
}

# slugs self-check: a repeated heading gets -1, then -2, as on GitHub.
slug_tmp=$(mktemp -d)
printf '# x\n\n## x\n\n## x\n\n## y\n' >"$slug_tmp/h.md"
slug_got=$(slugs "$slug_tmp/h.md" | tr '\n' ' ')
rm -rf "$slug_tmp"
[[ "$slug_got" == "x x-1 x-2 y " ]] || fail slugs "repeated headings give \"$slug_got\", want \"x x-1 x-2 y \""

pages=("$readme" docs/updating.md docs/home-checkout.md docs/container-templates.md docs/quickstart.md docs/configuration.md docs/setting-up.md docs/installing.md docs/uninstalling.md docs/first-workflow.md docs/troubleshooting.md docs/gate.md)
for p in "${pages[@]:1}"; do [[ -f $p ]] || fail pages "$p is missing"; done
pages=("$readme")
for p in docs/updating.md docs/home-checkout.md docs/container-templates.md docs/quickstart.md docs/configuration.md docs/setting-up.md docs/installing.md docs/uninstalling.md docs/first-workflow.md docs/troubleshooting.md docs/gate.md; do [[ -f $p ]] && pages+=("$p"); done

# commands: every /codeo:<name> on every page, fences included.
while IFS= read -r name; do
    [[ -d "skills/$name" ]] || fail commands "/codeo:$name has no skills/$name/"
done < <(grep -ho '/codeo:[a-z][a-z-]*' "${pages[@]}" | sed 's|/codeo:||' | sort -u)

# paths: every path-shaped word inside a backticked span resolves, so `bash scripts/x.sh arg` is checked
# as well as a bare path. Two paths the README names for a user's project are not in this repository:
# .codeo/active is the per-checkout lock and .codeo/intake is the intake branch's worktree; both are
# gitignored (.codeo/.gitignore), so they are allowed by name rather than looked up.
runtime_paths=".codeo/active .codeo/intake"
for page in "${pages[@]}"; do
    while IFS= read -r word; do
        word=${word%[.,;:)]}
        [[ "$word" == *'<'* || "$word" == *'*'* || "$word" == *'{'* ]] && continue
        grep -qxF -- "${word%/}" < <(printf '%s\n' $runtime_paths) && continue
        [[ -e "${word%/}" ]] || fail paths "$page: \`$word\` does not exist"
    done < <(prose "$page" | grep -o '`[^`]*`' | tr -d '`' | tr ' ' '\n' |
        grep -E '^(\.codeo/|docs/|scripts/|tests/|hooks/|lib/|skills/|\.devcontainer/)' | sort -u || true)
done

# links: relative links resolve and their anchors match a heading.
for page in "${pages[@]}"; do
    dir=$(dirname "$page")
    while IFS= read -r link; do
        target=${link%%#*}
        anchor=""
        [[ "$link" == *'#'* ]] && anchor=${link#*#}
        case "$link" in http*|mailto:*) continue ;; esac
        if [[ -z "$target" ]]; then
            file=$page
        else
            file="$dir/$target"
            [[ "$dir" == . ]] && file=$target
            if [[ ! -e "$file" ]]; then
                fail links "$page: $link points at a missing file"
                continue
            fi
        fi
        if [[ -n "$anchor" && -f "$file" && "$file" == *.md ]]; then
            grep -qxF -- "$anchor" <(slugs "$file") || fail links "$page: $link has no heading $anchor in $file"
        fi
    done < <(prose "$page" | grep -o ']([^)]*)' | sed 's/^](//; s/)$//' | sort -u || true)
done

# config-keys: the Configuration table against known_keys and against the code.
config=docs/configuration.md
table_keys=$(section "$config" Configuration 1 | grep '^| `' |
    awk -F'|' '{ k = $2; gsub(/[ `]/, "", k); print k }' || true)
if [[ -z "$table_keys" ]]; then
    fail config-keys "$config has no Configuration table (or is missing)"
else
    for key in $table_keys; do
        grep -qxF -- "$key" < <(printf '%s\n' $known_keys) || fail config-keys "table key $key is not a key the plugin reads"
    done
    for key in $known_keys; do
        grep -qxF -- "$key" <<<"$table_keys" || fail config-keys "key $key is missing from the table"
    done
    code_dirs=()
    for d in scripts lib hooks skills .devcontainer; do [[ -d $d ]] && code_dirs+=("$d"); done
    for key in $known_keys; do
        if [[ "$key" == stacks ]]; then
            grep -qF stacks scripts/setup.sh || fail config-keys "stacks is not written by scripts/setup.sh"
            grep -qF 'read by nothing' <(section "$config" Configuration 1 | grep '^| *`stacks`') ||
                fail config-keys "the stacks row is not labelled \"read by nothing\""
            continue
        fi
        # Last dotted segment without "[]"; a generic one stands for its parent key.
        seg=${key##*.}
        seg=${seg//\[\]/}
        if [[ "$seg" == name || "$seg" == paths || "$seg" == build || "$seg" == test ]]; then
            parent=${key%.*}
            seg=${parent##*.}
            seg=${seg//\[\]/}
        fi
        grep -rqF -- "$seg" "${code_dirs[@]}" || fail config-keys "$key: \"$seg\" appears nowhere in the code"
    done
fi

# sections: the "##" headings, in order, no Contents, under 200 lines, the six steps in the diagram.
actual=$(headings "$readme" '##')
want=$(printf '%s\n' "${expected_sections[@]}")
if [[ "$actual" != "$want" ]]; then
    fail sections "## headings are: $(tr '\n' ',' <<<"$actual"); want: $(tr '\n' ',' <<<"$want")"
fi
grep -qxF '## Contents' "$readme" && fail sections "README.md has a ## Contents"
readme_lines=$(wc -l <"$readme" | tr -d ' ')
[[ $readme_lines -lt 200 ]] || fail sections "README.md has $readme_lines lines, want under 200"
mermaid=$(awk '/^```mermaid/ { f = 1; next } /^```/ { f = 0 } f' "$readme")
for w in /codeo:issue init plan implement qc close; do
    grep -qF -- "$w" <<<"$mermaid" || fail sections "README.md's mermaid block does not name $w"
done

# start-here
start=$(section docs/first-workflow.md "Start here" 2)
for a in installing.md setting-up.md "#your-first-workflow"; do
    grep -qF "]($a" <<<"$start" || fail start-here "Start here does not link $a"
done
step6=$(grep '^6\. ' <<<"$start" || true)
[[ "$step6" == *'/codeo:close'* ]] || fail start-here "step 6 does not name /codeo:close"
[[ "$step6" == *again* ]] || fail start-here "step 6 does not say \"again\""
[[ "$step6" == *'send-back'* ]] || fail start-here "step 6 does not mention send-back"
[[ "$step6" == *'background watch'* ]] || fail start-here "step 6 does not mention background watch"
[[ "$step6" == *'`host` is `web`'* ]] || fail start-here "step 6 does not say the background watch is not offered when the lock's host is web"

# walkthrough: six ## steps, in order.
steps=$(prose docs/first-workflow.md | sed -n 's/^## \([1-6]\. .*\)$/\1/p')
n=$(grep -c . <<<"$steps" || true)
if [[ "$n" -ne 6 ]]; then
    fail walkthrough "Your first workflow has $n ## headings, want 6"
else
    i=0
    for cmd in issue init plan implement qc close; do
        i=$((i + 1))
        line=$(sed -n "${i}p" <<<"$steps")
        [[ "$line" == *"/codeo:$cmd"* ]] || fail walkthrough "step $i is \"$line\", want one naming /codeo:$cmd"
    done
fi

# troubleshooting: new and existing entries by bold lead words.
trouble=$(section docs/troubleshooting.md Troubleshooting 1)
for lead in "A role-guard refusal" "A lock that is stuck or not yours" "A step that was interrupted" \
    "A card that is not Ready" config. schema. codename. gh-auth. gh-scopes. \
    board. priority-labels. ruleset. suites. deps. overlays. superpowers. containers.; do
    grep -qF -- "**$lead" <<<"$trouble" || fail troubleshooting "no entry starting **$lead"
done

# entry <text> <lead> [level]: the entry of a section that starts with **<lead>, up to the next bold-led line or
# heading of the subsection level (default 3; 2 on a moved page).
entry() {
    local h
    h=$(printf '%*s' "${3:-3}" '' | tr ' ' '#')
    awk -v l="**$2" -v h="$h" 'index($0, l) == 1 { on = 1; print; next } /^\*\*/ || index($0, h " ") == 1 { on = 0 } on' <<<"$1"
}

# sentences <text>: the text on one line, split after each ". ", one sentence per line (awk, so BSD and GNU agree).
sentences() { tr '\n' ' ' <<<"$1" | awk '{ gsub(/\. /, ".\n"); print }'; }
# sentence_with <text> <needle>: the sentences of <text> containing <needle>; always exits 0.
sentence_with() { sentences "$1" | grep -F -- "$2" || true; }

# lock-entry: the stuck-lock entry names both groups.
lock=$(entry "$trouble" "A lock that is stuck or not yours" 2)
if [[ -z "$lock" ]]; then
    fail lock-entry "Troubleshooting has no entry **A lock that is stuck or not yours"
else
    grep -qF 'reconcile by hand' <<<"$lock" || fail lock-entry "the lock entry does not contain reconcile by hand"
    s=$(sentence_with "$lock" 'reconcile by hand')
    grep -qF 'the branch `HEAD` is on and `origin/<branch>` have diverged' <<<"$s" ||
        fail lock-entry "the reconcile by hand sentence does not say the branch HEAD is on and origin/<branch> have diverged"
    s=$(sentence_with "$lock" 'found more than one')
    grep -qF 'more than one `init.md` names the branch' <<<"$s" ||
        fail lock-entry "the found more than one sentence does not say more than one init.md names the branch"
    grep -qF archived <<<"$s" || fail lock-entry "the found more than one sentence does not mention archived dossiers"
    s=$(sentence_with "$lock" 'found 0')
    grep -qF '/codeo:init #<N>' <<<"$s" || fail lock-entry "the found 0 sentence does not contain /codeo:init #<N>"
fi

# lock-override: the stuck-lock entry says how a refused owner is overridden.
grep -qF -- '--override' <<<"$lock" || fail lock-override "the lock entry does not mention --override"

# subsection <text> <title> [level]: the body of a subsection (default level 3; 2 on a moved page), up to the next one.
subsection() {
    local h
    h=$(printf '%*s' "${3:-3}" '' | tr ' ' '#')
    awk -v h="$h" -v t="$2" 'index($0, h " ") == 1 { on = ($0 == h " " t); next } on' <<<"$1"
}

# setup-steps: three numbered ### steps, then Running on the host and Adopting codeo with containers; no prose line starts with a space or tab or lazily continues a list item.
setup=$(section docs/setting-up.md "Setting a project up" 1)
setup_heads=$(sed -n 's/^###\? \(.*\)$/\1/p' <<<"$setup")
for i in 1 2 3; do
    [[ "$(sed -n "${i}p" <<<"$setup_heads")" == "$i. "* ]] ||
        fail setup-steps "Setting a project up: ### heading $i does not start \"$i. \""
done
[[ "$(sed -n 4p <<<"$setup_heads")" == "Running on the host" ]] ||
    fail setup-steps "Setting a project up: the ### heading after step 3 is not \"Running on the host\""
[[ "$(sed -n 5p <<<"$setup_heads")" == "Adopting codeo with containers" ]] ||
    fail setup-steps "Setting a project up: the ### heading after Running on the host is not \"Adopting codeo with containers\""
# setup_layout_problems <text>: one line per prose line a strict renderer reads differently; nothing when clean.
setup_layout_problems() {
    # item: the previous line was a list item, so a bare text line now is a lazy continuation.
    awk '
        /^[ \t]/ { print; item = 0; next }
        /^([-*+]|[0-9]+\.) / { item = 1; next }
        /^#/ || /^$/ { item = 0; next }
        item { print }
        { item = 0 }
    ' <<<"$1"
}

# setup-steps self-check: each synthetic text gives the number of offending lines it should.
setup_cases=(
    '|clean|- a\n\n- b\n\ntext\n|0'
    '|space-indented| indented\n|1'
    '|tab-indented|\ttabbed\n|1'
    '|lazy-continuation|- item\ncontinues here\n|1'
    '|list-then-heading|- item\n### H\n|0'
)
for setup_case in "${setup_cases[@]}"; do
    IFS='|' read -r _ case_name case_text case_want <<<"$setup_case"
    case_got=$(setup_layout_problems "$(printf -- "$case_text")" | grep -c . || true)
    [[ "$case_got" -eq "$case_want" ]] || fail setup-steps-self "$case_name gives $case_got lines, want $case_want"
done

setup_problems=$(setup_layout_problems "$setup")
[[ -z $setup_problems ]] ||
    fail setup-steps "Setting a project up has prose lines a strict renderer reads differently: $(head -n 1 <<<"$setup_problems")"

# adopting-paths: the section names both ways to adopt the containers and links the reference page.
adopting=$(subsection "$setup" "Adopting codeo with containers" 2)
if [[ -z $adopting ]]; then
    fail adopting-paths "Setting a project up has no ### Adopting codeo with containers"
else
    grep -qF 'scripts/codeo-init.sh' <<<"$adopting" || fail adopting-paths "the Adopting section does not name scripts/codeo-init.sh"
    grep -qF '/codeo:setup --containers' <<<"$adopting" || fail adopting-paths "the Adopting section does not name /codeo:setup --containers"
    grep -qF '](container-templates.md' <<<"$adopting" || fail adopting-paths "the Adopting section does not link docs/container-templates.md"
    grep -qiF "is public" <<<"$adopting" || fail adopting-paths "the Adopting section does not say the repository must be public"
    grep -qF "<codename>-home" <<<"$adopting" || fail adopting-paths "the Adopting section does not name the <codename>-home folder"
    grep -qF "CODEO_HOME" <<<"$adopting" || fail adopting-paths "the Adopting section does not name CODEO_HOME"
    grep -qiF 'one `codeo` command can manage multiple projects' <<<"$adopting" || fail adopting-paths "the Adopting section does not state multi-project codeo usage"
    grep -qF "](../.devcontainer/README.md#using-this-in-another-project)" <<<"$adopting" || fail adopting-paths "the Adopting section does not link the project install line in .devcontainer/README.md"
    ! grep -qF "bash scripts/containers.sh" <<<"$adopting" || fail adopting-paths "the Adopting section shows bash scripts/containers.sh, which a project does not have"
fi

# troubleshooting-groups: three ### groups, the doctor group's leads, the pin group's first entries.
t_heads=$(sed -n 's/^## \(.*\)$/\1/p' <<<"$trouble")
[[ "$t_heads" == "During a workflow
Checks from /codeo:doctor
Installing and the pin" ]] ||
    fail troubleshooting-groups "Troubleshooting ## headings are: $(tr '\n' ',' <<<"$t_heads"); want During a workflow, Checks from /codeo:doctor, Installing and the pin"
if ! grep -qxF '## Checks from /codeo:doctor' <<<"$trouble"; then
    fail troubleshooting-groups "Troubleshooting has no ## Checks from /codeo:doctor"
else
    doctor_checks="config schema plugin-pin plugin-allow codename config-keys gh-auth gh-scopes board priority-labels ruleset ruleset-base ruleset-review ruleset-bypass ruleset-branches ruleset-tags ruleset-claims commit-signing secret-scanning actions-policy gate suites tools deps git-identity overlays superpowers agy wiki containers codeo-cli host-service image container-config cloud-gcp workspace qc-config team-config team-org-2fa team-members team-codeowners team-token-scopes"
    while IFS= read -r line; do
        lead=$(sed -n 's/^\*\*\([^*]*\)\*\*.*$/\1/p' <<<"$line")
        lead=${lead%.}
        grep -qxF -- "$lead" < <(printf '%s\n' $doctor_checks) ||
            fail troubleshooting-groups "an entry under Checks from /codeo:doctor starts \"${line:0:60}\", not one of the thirty checks"
    done < <(subsection "$trouble" "Checks from /codeo:doctor" 2 | grep '^\*\*' || true)
    doctor_leads=$(subsection "$trouble" "Checks from /codeo:doctor" 2 | grep '^\*\*' | sed -n 's/^\*\*\([^*]*\)\*\*.*$/\1/p' | sed 's/\.$//' || true)
    for check in $doctor_checks; do
        grep -qxF -- "$check" <<<"$doctor_leads" ||
            fail troubleshooting-groups "the doctor group has no entry $check."
    done
fi
if ! grep -qxF '## Installing and the pin' <<<"$trouble"; then
    fail troubleshooting-groups "Troubleshooting has no ## Installing and the pin"
else
    pin_leads=$(subsection "$trouble" "Installing and the pin" 2 | grep '^\*\*' || true)
    [[ "$(sed -n 1p <<<"$pin_leads")" == "**\`its source doesn't match its extraKnownMarketplaces entry\`.**"* ]] ||
        fail troubleshooting-groups "Installing and the pin does not open with **\`its source doesn't match its extraKnownMarketplaces entry\`.**"
    [[ "$(sed -n 2p <<<"$pin_leads")" == '**A hand-edited `ref` does not take effect.**'* ]] ||
        fail troubleshooting-groups "Installing and the pin's second entry is not **A hand-edited \`ref\` does not take effect.**"
fi
grep -qi 'three groups' <(sed '/^## /,$d' <<<"$trouble") ||
    fail troubleshooting-groups "the Troubleshooting intro does not say three groups"

# adopting-guard: the home-checkout section and the two links to it.
anchor='home-checkout.md#adopting-the-guard-in-your-project)'
grep -qxF '## Adopting the guard in your project' <(prose docs/home-checkout.md) ||
    fail adopting-guard "docs/home-checkout.md has no line \"## Adopting the guard in your project\""
adopt=$(section docs/home-checkout.md "Adopting the guard in your project")
for w in role-guard .codeo/overlays/ /codeo:doctor; do
    grep -qF -- "$w" <<<"$adopt" || fail adopting-guard "the Adopting the guard section does not mention $w"
done
grep -qF "]($anchor" <(entry "$trouble" "A role-guard refusal" 2) ||
    fail adopting-guard "docs/troubleshooting.md role-guard entry does not link ]($anchor"
grep -qF "]($anchor" <(prose docs/extension-points.md 2>/dev/null) ||
    fail adopting-guard "docs/extension-points.md does not link ]($anchor"

# adopting-guard-ships: the section says the containers setup writes role.sh, not that it is withheld.
! grep -qF 'is not shipped' <<<"$adopt" ||
    fail adopting-guard-ships "the Adopting the guard section still says role.sh is not shipped"
grep -qF '`/codeo:setup --containers` writes `.devcontainer/scripts/role.sh`' <<<"$adopt" ||
    fail adopting-guard-ships "the Adopting the guard section does not say /codeo:setup --containers writes role.sh"

# updating: the superpowers update says to restart.
grep -qF restart <(section docs/updating.md "Updating superpowers") ||
    fail updating "docs/updating.md's Updating superpowers section does not say restart"
sup=$(section docs/updating.md Updating | grep -F 'superpowers is left alone' || true)
[[ $sup == *restart* ]] ||
    fail updating "docs/updating.md's Updating superpowers sentence does not say restart"

# skill-count: the page ledes say six.
grep -q '^Six pipeline skills' docs/handoff.md ||
    fail skill-count "docs/handoff.md has no line starting \"Six pipeline skills\""
! grep -q '^Seven pipeline skills' docs/handoff.md ||
    fail skill-count "docs/handoff.md still says Seven pipeline skills"
grep -q '^Six skills form the pipeline' docs/skills.md ||
    fail skill-count "docs/skills.md has no line starting \"Six skills form the pipeline\""

# host-command: the codeo command's install pointer and the macOS notes. Each assertion fails on its own.
grep -qF '](../.devcontainer/README.md#installing-the-codeo-command)' <(section docs/installing.md Installing 1) ||
    fail host-command "docs/installing.md does not link ../.devcontainer/README.md#installing-the-codeo-command"
home=$(prose docs/home-checkout.md)
grep -qF 'brew install flock' <<<"$home" ||
    fail host-command "docs/home-checkout.md does not mention brew install flock"
grep -qF '](../.devcontainer/README.md#the-keychain-over-ssh-on-macos)' <<<"$home" ||
    fail host-command "docs/home-checkout.md does not link ../.devcontainer/README.md#the-keychain-over-ssh-on-macos"
grep -qF 'deps: missing: jq' <<<"$home" ||
    fail home-checkout "docs/home-checkout.md does not say /codeo:doctor reaches deps: missing: jq"
grep -qF 'live.sh` publishes a signal only when a login is cached' <<<"$home" ||
    fail home-checkout "docs/home-checkout.md does not say live.sh publishes only when a login is cached"
grep -qF 'asks about it even with no active row' <<<"$home" ||
    fail home-checkout "docs/home-checkout.md does not say the tracker asks about an existing container even with no active row"
grep -qF 'on any exit other than 0 and 1' <<<"$home" ||
    fail home-checkout "docs/home-checkout.md does not say on any exit other than 0 and 1"
dc=.devcontainer/README.md
grep -qxF '### The keychain over SSH on macOS' "$dc" ||
    fail host-command "$dc has no line \"### The keychain over SSH on macOS\""
grep -qF 'brew install flock' "$dc" ||
    fail host-command "$dc does not mention brew install flock"
grep -qF 'security -v unlock-keychain ~/Library/Keychains/login.keychain-db' "$dc" ||
    fail host-command "$dc does not mention security -v unlock-keychain ~/Library/Keychains/login.keychain-db"
grep -qF 'keychain cannot be accessed because the current session does not allow user interaction' "$dc" ||
    fail host-command "$dc does not quote the keychain-cannot-be-accessed error"

# host-command-go-done: both pages name codeo go, codeo done and --version; the release checklist names CODEO_VERSION;
# the keychain section keeps its unlock pin and names the check go and done run.
for f in .devcontainer/README.md docs/setting-up.md; do
    for w in 'codeo go' 'codeo done' '--version'; do
        grep -qF -- "$w" "$f" || fail host-command-go-done "$f does not name $w"
    done
done
grep -qF 'CODEO_VERSION' docs/release-checklist.md ||
    fail host-command-go-done "docs/release-checklist.md does not name CODEO_VERSION"
grep -qF 'security -v unlock-keychain ~/Library/Keychains/login.keychain-db' .devcontainer/README.md ||
    fail host-command-go-done ".devcontainer/README.md lost the unlock-keychain pin"
grep -qF 'show-keychain-info' .devcontainer/README.md ||
    fail host-command-go-done ".devcontainer/README.md does not name show-keychain-info"

# containers-transcript: the adoption section shows the wizard's init lines inside a code fence.
awk -v t="## Adopting codeo with containers" '/^## / { on = ($0 == t); next } on && /^```/ { f = !f; next } on && f && /^init: ok containers:/ { found = 1 } END { exit !found }' docs/setting-up.md ||
    fail containers-transcript "Adopting codeo with containers has no code-fenced line starting init: ok containers:"

# adopting-install-line: the adoption section shows the project's own codeo install line inside a code fence.
awk -v t="## Adopting codeo with containers" '/^## / { on = ($0 == t); next } on && /^```/ { f = !f; next } on && f && /curl -fsSL -o ~\/.local\/bin\/codeo https:\/\/raw.githubusercontent.com\/<owner>\/<repo>\/<base>\/.devcontainer\/codeo && chmod \+x ~\/.local\/bin\/codeo && curl -fsSL -o ~\/.local\/share\/man\/man1\/codeo.1 https:\/\/raw.githubusercontent.com\/<owner>\/<repo>\/<base>\/.devcontainer\/codeo.1/ { found = 1 } END { exit !found }' docs/setting-up.md ||
    fail adopting-install-line "Adopting codeo with containers has no code-fenced project install line for the codeo command"

# adopting-notes: the adoption section names the wizard's `init: note:` lines (the kept-seed and home-checkout notes, and the private-repository note).
sec=$(awk -v t="## Adopting codeo with containers" '/^## / { on = ($0 == t); next } on' docs/setting-up.md)
for w in '`init: note:`' 'init: note: kept files are yours' 'init: note: the home checkout is a clone whose folder is named' 'init: note: rename or re-clone it as' 'is private;'; do
    [[ $sec == *"$w"* ]] || fail adopting-notes "Adopting codeo with containers does not mention $w"
done

# setup-containers-over-config: docs/skills.md's setup section says --containers works over an existing config.
setup_sec=$(sed -n '/^## setup$/,/^## doctor$/p' docs/skills.md)
[[ $setup_sec == *'`--containers` alone, or with `--codename <name>`, works over an existing config'* ]] ||
    fail setup-containers-over-config "docs/skills.md setup section does not say --containers works over an existing config"

# identity-docs: init's README entry names no Claim line (init stops when the login is unresolved); the lock entry
# names all three refusal forms; the handoff flowchart does not give verify a branch check it does not make.
grep -qF 'Claim line' README.md docs/installing.md docs/setting-up.md docs/first-workflow.md docs/configuration.md docs/troubleshooting.md docs/uninstalling.md docs/updating.md && fail identity-docs "README.md or a moved page still mentions a Claim line"
if [[ -n ${lock:-} ]]; then
    grep -qF 'is assigned to' <<<"$lock" || fail identity-docs "the lock entry does not name the 'is assigned to' refusal"
    grep -qF 'locked by' <<<"$lock" || fail identity-docs "the lock entry does not name the 'locked by' refusal"
    grep -qF 'assignee-add' <<<"$lock" || fail identity-docs "the lock entry does not name the assignee-add line"
fi
grep -qF 'when it has any' docs/troubleshooting.md || fail identity-docs "docs/troubleshooting.md does not say the assignee check applies only when the issue has assignees"
grep -qF 'branch matches' docs/handoff.md && fail identity-docs "docs/handoff.md's verify flowchart still says branch matches"
grep -qF 'is assigned to' docs/handoff.md || fail identity-docs "docs/handoff.md does not name the 'is assigned to' refusal"
grep -qF 'locked by' docs/handoff.md || fail identity-docs "docs/handoff.md does not name the 'locked by' refusal"

# doctor-skips: every check doctor.sh skips on an unusable config is named where the README says so.
skips=$(sed -n 's/.*report fail \([a-z-]*\) "skipped: config is unusable".*/\1/p' scripts/doctor.sh)
if [[ -z "$skips" ]]; then
    fail doctor-skips "no check name read from scripts/doctor.sh (the pattern stopped matching)"
else
    setup_s=$(sentence_with "$(section docs/setting-up.md "Setting a project up" 1)" 'config is unusable')
    config_s=$(sentence_with "$(entry "$trouble" "config." 2)" 'config is unusable')
    for name in $skips; do
        [[ "$setup_s" == *"\`$name\`"* ]] || fail doctor-skips "Setting a project up: the config is unusable sentence does not name \`$name\`"
        [[ "$config_s" == *"\`$name\`"* ]] || fail doctor-skips "the config. entry: the config is unusable sentence does not name \`$name\`"
    done
fi

# quick-start: README.md links the quick start from Quick start and from Documentation, and its adoption
# transcript counts the 28 files written beside the one kept (the Dockerfile is the kept one).
qs_links=$({ grep -oF '](docs/quickstart.md)' "$readme" || true; } | wc -l | tr -d ' ')
[[ $qs_links -eq 2 ]] || fail quick-start "README.md links ](docs/quickstart.md) $qs_links times, want 2"
grep -qF '30 written, 1 kept' docs/setting-up.md || fail quick-start "docs/setting-up.md does not say 30 written, 1 kept"
grep -qF '23 written' "$readme" docs/setting-up.md && fail quick-start "README.md or docs/setting-up.md still says 23 written"

# A pipeline whose consumer is grep -q: grep exits at its first match, a producer still writing is killed
# by SIGPIPE (141), and pipefail fails the whole pipeline although the line was found. The race is lost
# on a slow runner and won on a fast machine, so this reads the source instead of waiting for it to flake.
# hits.awk joins a line ending in a single | with the next, blanks quoted strings and comments.
# Limits: `|&`, `| command grep -q`, `| sudo grep -q` and `xargs`/`egrep`/`fgrep` consumers are missed;
# `grep -e -q x` is flagged although -q is the pattern; lines inside a multi-line quoted string or a heredoc
# body are read as code, so they can be flagged; an unmatched quote hides a later consumer, and an awk or sed program that spans several lines is not read.
# `awk -f`/`sed -f` programs are not read; a quoted string with the text `exit` anywhere outside a one-level `END {
# … }` block flags an `awk` consumer, as a word, in an identifier or in a `/regex/` (`awk '{ n_exit++ }'` and `awk '/exited/'` are flagged) (`BEGIN { exit }` and `-v x=exit` included); `sed` with a delimiter other than
# `/` in `s` or `y` is read as code; the text of a sed `a`, `i` or `c` command is left out of the `q` test; a `}` nested inside an `END` block can leave an `exit` visible.
# Awk string literals are blanked before `exit` and `END` are looked for; sed `s` and `y` are read only at a command start (after `;`, `{`, `}`, `!`, an address or the start), then `/…/` addresses are removed; a `)` after `3q` closes a command substitution.
# A double-quoted `$(…)` is read as a statement of its own up to its matching `)`, so a pipe inside it is checked; backtick substitutions and `$((…))` are not read.
pipefail_hits() {
    awk -f tests/fixtures/pipefail-safe/hits.awk "$1"
}
for pair in flagged.sh:19 clean.sh:0; do
    f=tests/fixtures/pipefail-safe/${pair%%:*}
    got=$(pipefail_hits "$f" | wc -l | tr -d ' ')
    [[ $got -eq ${pair##*:} ]] || fail pipefail-safe-self "$f gives $got hits, want ${pair##*:}"
done
while IFS=: read -r n _; do
    fail pipefail-safe "${BASH_SOURCE[0]##*/}:$n: a producer still writing when grep -q exits dies of SIGPIPE and pipefail reports a false failure; use grep -q... <(producer) instead"
done < <(pipefail_hits "${BASH_SOURCE[0]}")

# Wording pins (#197): the tracker's wording says what the code does, and the claim pages say what the scripts do.
for f in docs/home-checkout.md .devcontainer/README.md; do
    ! grep -qF 'both survive' "$repo/$f" || fail tracker-overclaim "$f still says two simultaneous adds both survive"
    grep -qF 'no compare-and-swap, so the check cannot rule out a row erased by another writer' "$repo/$f" || fail tracker-gap "$f does not say the check cannot rule out a row erased by a later write"
    grep -qF 'kept changing' "$repo/$f" || fail tracker-kept "$f does not name the kept changing line"
done
grep -qF 'claim.sh --resume` creates the claim ref when the workflow'"'"'s branch has none' "$repo/docs/handoff.md" || fail handoff-resume "docs/handoff.md does not say --resume creates the claim ref when the branch has none"
grep -qF 'narrows the window between reading the card and writing it without closing it' "$repo/docs/handoff.md" || fail handoff-from "docs/handoff.md does not say --from narrows the window without closing it"
grep -qF 'codeo-claim #<N> [skip ci]' "$repo/docs/handoff.md" || fail handoff-skip-ci "docs/handoff.md does not name the claim commit subject"
grep -qF 'excluding `codeo-claim/**`' "$repo/docs/handoff.md" || fail handoff-claim-filter "docs/handoff.md does not name the codeo-claim/** filter"
grep -qF 'is left in place' "$repo/docs/handoff.md" || fail handoff-release-branch "docs/handoff.md does not say --release leaves another branch's claim in place"
grep -qF 'The assignees are re-read before the claim push and the engineer is added to them after it.' "$repo/docs/skills.md" || fail skills-order "docs/skills.md init does not state the assignee order"
grep -qF '`codeo-claim/<N>` branch, which it deletes without asking' "$repo/docs/skills.md" || fail skills-claim-exception "docs/skills.md close does not cover the claim branch in its exception"
grep -qF 'leftover `codeo-claim/<N>` and `codeo-live/<N>/<login>/<machine>` branches' "$repo/docs/skills.md" || fail skills-cleanup-claim "docs/skills.md cleanup does not name the claim branch in the leftover command"
grep -qF 'The assignees are re-read before the claim push and you are added to them after it.' "$repo/docs/first-workflow.md" || fail readme-order "docs/first-workflow.md does not state the assignee order"

grep -qF 'releases the issue'"'"'s `codeo-claim/<N>` branch with `claim.sh --release` on a merge and an abandon, never on a stash' "$repo/docs/first-workflow.md" || fail readme-close-claim "docs/first-workflow.md close walk-through does not name the claim branch release"

# home-container: the one-command section of .devcontainer/README.md says go and done run in the home container, Ready only.
one_cmd=$(awk '/^### Starting and finishing an issue with one command$/ {on=1; next} /^##+ / {on=0} on' .devcontainer/README.md)
for w in 'codeo-<owner>-home' 'CODEO_LAUNCH' 'host:' 'leases' 'not <Ready>; nothing started' 'CODEO_HOME_CLONE'; do
    grep -qF -- "$w" <<<"$one_cmd" || fail home-container "the one-command section of .devcontainer/README.md does not name $w"
done
for page in .devcontainer/README.md docs/first-workflow.md docs/home-checkout.md lib/issue-start.md; do
    if grep -qF 'needs only the' "$page"; then fail home-needs "$page still says 'needs only the'"; fi
    grep -qF 'no host clone' "$page" || fail home-needs "$page does not say go needs no host clone"
    grep -qF 'no host `claude`' "$page" || fail home-needs "$page does not say go needs no host claude"
done
grep -qF '(../docs/quickstart.md#1-prerequisites)' <<<"$one_cmd" || fail home-container "the one-command section does not link the quick start's prerequisites"
grep -qF 'container: codeo-<owner>-<N>' .devcontainer/README.md || fail home-container "the README's container: example is not codeo-<owner>-<N>"
if grep -qF 'container: codeo-<N>' .devcontainer/README.md; then fail home-container "the README still shows container: codeo-<N>"; fi
! grep -qF 'moved to Ready' <<<"$one_cmd" || fail home-container "the one-command section of .devcontainer/README.md still says a card is moved to Ready"
grep -qF 'not Ready; nothing started' docs/troubleshooting.md || fail home-container "docs/troubleshooting.md does not say not Ready; nothing started"
! grep -qF 'not Ready or Backlog' docs/troubleshooting.md || fail home-container "docs/troubleshooting.md still says not Ready or Backlog"
grep -qF 'no home container and no home checkout' docs/troubleshooting.md || fail home-container "docs/troubleshooting.md has no entry for no home container and no home checkout"
! grep -qF 'run from the home clone' docs/setting-up.md || fail home-container "docs/setting-up.md still says go and done run from the home clone"
! grep -qF 'go <N>` starts issue N from the home clone' docs/setting-up.md || fail home-container "docs/setting-up.md still starts issue N from the home clone"
! grep -qF 'unrestricted `Bash` on the host' docs/setting-up.md || fail home-container "docs/setting-up.md still puts the headless run's reach on the host"

# round 2: the home order, the pool-down fallback, what host: is, and the jq line
grep -qF 'Both use `CODEO_HOME_CLONE` when it is set, else the home container, else the current directory when its role is `home`' docs/setting-up.md || fail home-order "docs/setting-up.md does not state the home order CODEO_HOME_CLONE, container, current directory"
! grep -qF 'Both use the home container, else a home clone' docs/setting-up.md || fail home-order "docs/setting-up.md still puts the container before CODEO_HOME_CLONE"
! grep -qF 'Both need `docker` and `jq` on the host' docs/setting-up.md || fail home-order "docs/setting-up.md still lists the host's tools instead of the quick start's prerequisites"
for page in .devcontainer/README.md docs/quickstart.md; do
    if [[ $page == docs/quickstart.md ]]; then
        host_sentence=$(sentence_with "$(prose "$page")" 'the pool host')
    else
        host_sentence=$(sentence_with "$one_cmd" 'the pool host')
    fi
    for word in 'service' 'pool host' 'local'; do
        grep -qF -- "$word" <<<"$host_sentence" || fail host-meaning "$page: the sentence on host: lacks '$word'"
    done
    page_text=$(prose "$page")
    grep -qF 'a pool host did not answer' <<<"$page_text" || fail pool-down "$page does not say a pool host did not answer"
    grep -qF 'codeo serve remove' <<<"$page_text" || fail pool-down "$page does not name codeo serve remove"
done
pool_down=$(entry "$(prose docs/troubleshooting.md)" 'A `codeo go` whose container step')
grep -qF 'a pool host did not answer' <<<"$pool_down" || fail pool-down "docs/troubleshooting.md has no entry for a pool host that did not answer"
grep -qF 'codeo serve remove <name>' <<<"$pool_down" || fail pool-down "the pool-down entry does not name codeo serve remove <name>"
grep -qF 'codeo issue <N> <branch>' <<<"$pool_down" || fail pool-down "the pool-down entry does not name codeo issue <N> <branch>"
jq_cause=$(sentence_with "$(prose docs/troubleshooting.md)" 'a host without `jq` rarely reaches that line')
grep -qF 'only when the home is a clone' <<<"$jq_cause" || fail jq-clone "the jq parenthetical does not say it holds only when the home is a clone"

# agy_native_use_is_documented: the pages that say how codeo is installed and run under agy alone
grep -qF -- '--engine agy' docs/installing.md || fail agy_native_use_is_documented "docs/installing.md does not name --engine agy"
grep -qF 'codeo engine' docs/quickstart.md || fail agy_native_use_is_documented "docs/quickstart.md does not name codeo engine"
grep -qF 'codeo engine' .devcontainer/README.md || fail agy_native_use_is_documented ".devcontainer/README.md does not name codeo engine"
grep -qF 'review.crossEngine' docs/review-engine.md || fail agy_native_use_is_documented "docs/review-engine.md does not name review.crossEngine"

# sandbox-rm-hint (#629): README quotes of the codeo rm sandbox refusal hint match the code
grep -qF 'codeo rm <N> --force removes it anyway; commits on its branches are kept in <CODEO_HOME>/codeo-<N>; uncommitted work, stashes and commits only on a detached HEAD are not' .devcontainer/README.md ||
    fail sandbox-rm-hint ".devcontainer/README.md does not quote the updated sandbox rm --force hint"
grep -qF 'codeo rm <N> --force removes it anyway; commits on its branches are kept in ~/codeo/codeo-<N>; uncommitted work, stashes and commits only on a detached HEAD are not' .sbx/README.md ||
    fail sandbox-rm-hint ".sbx/README.md does not quote the updated sandbox rm --force hint"
for f in .devcontainer/README.md .sbx/README.md; do
    ! grep -qF 'its unpushed commits are kept' "$f" || fail sandbox-rm-hint "$f still quotes the stale sandbox rm --force hint"
done

if [[ $failed -ne 0 ]]; then
    exit 1
fi
echo "all cases passed"
