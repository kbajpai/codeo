#!/usr/bin/env bash
# Guards the pages that document agy, the optional second reviewer:
#   headings         docs/review-engine.md has its banner, Contents and each section the page promises
#   links            README.md, docs/skills.md and docs/quickstart.md name agy and link review-engine.md
#   troubleshooting  docs/troubleshooting.md has an entry for each of the six failure causes
#   manifest         docs/review-engine.md describes the manifest step, and its Limits section holds the same-user limit
#   handoff          docs/handoff.md says the agy review is not a subagent
#   roles            the map and spec-test roles are documented in review-engine.md, skills.md and dossier.md
#   pr               the pr review point is documented in review-engine.md (section, Contents row, commands, inputs, consent) and in the repoContext row of configuration.md
#   paths            review-engine.md says the prompt names the input paths and repo-files.txt lists the copy; troubleshooting.md names the denied shell command
#   diagnostics      review-engine.md and troubleshooting.md document the exit-14 line, its log and the auto-denied tool
#   boundary         review-engine.md documents the opt-in boundary (section, Contents row, fallback, network, untested items) and no longer says none is built
#
#   bash tests/review-docs.test.sh
#
# Exits 0 and prints "all cases passed"; prints one "FAIL <case>: <detail>" line per problem and exits 1.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo"

failed=0
fail() { printf 'FAIL %s: %s\n' "$1" "$2"; failed=1; }

page=docs/review-engine.md

headings() {
    [[ -f $page ]] || { fail headings "$page does not exist"; return; }
    local h
    for h in "## Contents" "## The cue" "## What agy receives" "## The scratch directory and repoContext" \
        "## The manifest" "## When agy does not run" "## Privacy" "## Settings" "## Limits" \
        "## Deferred work" "## The flow"; do
        grep -qxF -- "$h" "$page" || fail headings "$page has no heading '$h'"
    done
    [[ "$(sed -n 1p "$page")" == "# The second reviewer" ]] || fail headings "$page does not start with '# The second reviewer'"
    grep -q '^> \*\*Status' "$page" || fail headings "$page has no status banner"
    grep -q 'sequenceDiagram' "$page" || fail headings "$page has no sequence diagram"
}

links() {
    local f
    for f in README.md docs/skills.md docs/quickstart.md; do
        grep -q 'agy' "$f" || fail links "$f does not name agy"
        grep -q 'review-engine\.md' "$f" || fail links "$f does not link review-engine.md"
    done
}

troubleshooting() {
    local cause
    for cause in "not installed" "not signed in" "timed out" "agy error" "unusable output" "refused input"; do
        grep -q "^\*\*.*agy.*$cause" docs/troubleshooting.md || fail troubleshooting "no entry for '$cause'"
    done
}

limits() {
    local section
    section=$(awk '/^## Limits/{f=1;next}/^## /{f=0}f' "$page")
    [[ -n $section ]] || { fail limits "$page has no Limits section"; return; }
    grep -qF 'runs as the same user' <<< "$section" || fail limits "the Limits section does not state the same-user limit"
    grep -qF 'convenience, not a boundary' <<< "$section" || fail limits "the Limits section does not say the working directory is not a boundary"
    if grep -q 'nothing else visible' "$page"; then fail limits "$page still says nothing else is visible to agy"; fi
    grep -q 'persisted on a Docker volume' "$page" || fail limits "$page does not say ~/.gemini is persisted on a Docker volume"
    # shellcheck disable=SC2016
    grep -qF '`timeout`, or `gtimeout` when `timeout` is absent' "$page" || fail limits "$page does not name the timeout binaries in order"
    # shellcheck disable=SC2016
    grep -qF 'pure-bash 20-second bound when neither is on the `PATH`' "$page" || fail limits "$page does not say status falls back to a pure-bash bound without a timeout binary"
    # shellcheck disable=SC2016
    if grep -qF 'where `timeout` is not installed' "$page"; then fail limits "$page still describes the bound by timeout alone"; fi
}

manifest() {
    local section
    section=$(awk '/^## The manifest/{f=1;next}/^## /{f=0}f' "$page")
    grep -qF 'review.sh manifest' <<< "$section" || fail manifest "the manifest section does not describe review.sh manifest"
    grep -qF 'never calls agy' <<< "$section" || fail manifest "the manifest section does not say manifest never calls agy"
    grep -qF "an agy that is not installed 10" <<< "$section" || fail manifest "the manifest section does not say manifest exits 10 when agy is not installed"
    grep -qF 'the skill waits for an explicit yes' <<< "$section" || fail manifest "the manifest section does not say the skill waits for an explicit yes"
    grep -qF 'run_in_background' <<< "$section" || fail manifest "the manifest section does not say run goes to the background"
    grep -qF 'treated as `timed out`' <<< "$section" || fail manifest "the manifest section does not say a call without a status is timed out"
    grep -qF 'tells the engineer' <<< "$section" || fail manifest "the manifest section does not say the skill tells the engineer before run"
}

entries() {
    grep -q '^\*\*agy did not run: refused input' docs/troubleshooting.md || fail entries "no entry for refused input"
    local want got
    want=$(awk '/^## During a workflow/{f=1;next}/^## Checks from/{f=0}f&&/^\*\*/' docs/troubleshooting.md | wc -l | tr -d ' ')
    got=$(sed -n 's/^<summary>During a workflow (\([0-9]*\) entries)<\/summary>$/\1/p' docs/troubleshooting.md)
    [[ "$want" == "$got" ]] || fail entries "During a workflow says $got entries, has $want"
}

handoff() {
    grep -q 'not a subagent' docs/handoff.md || fail handoff "docs/handoff.md does not say the agy review is not a subagent"
}

privacy() {
    local section want
    section=$(awk '/^## Privacy/{f=1;next}/^## /{f=0}f' "$page")
    if grep -qF 'never dossier prose' <<< "$section"; then fail privacy "the Privacy section still says triage never sends dossier prose"; fi
    grep -qF 'taken from the findings and deviations in the dossiers' <<< "$section" || fail privacy "the Privacy section does not say triage's quotes come from the dossiers"
    grep -qF 'never a whole dossier file' <<< "$section" || fail privacy "the Privacy section does not state the bound on triage's quotes"
    if grep -qF 'never dossier prose' docs/skills.md; then fail privacy "docs/skills.md still says never dossier prose"; fi
    if grep -qF 'The only `.codeo`-derived content' <<< "$section"; then fail privacy "the Privacy section still claims an only .codeo-derived content"; fi
    for want in '`$INVARIANTS` file' 'issue draft (`draft.md`)' "triage's short quotes and open-issue titles" 'No dossier file and no whole dossier section is passed' 'refuses any file with a dossier header'; do
        grep -qF -- "$want" <<< "$section" || fail privacy "the Privacy section does not list [$want]"
    done
    [[ $(grep -c 'Has no review point, so it never runs on agy' docs/skills.md) -eq 6 ]] || fail skills "docs/skills.md does not carry the no-review-point bullet for exactly the six skills with no agy role"
    if grep -qF 'inherits the session' "$page"; then fail limits "$page still says agy inherits the session's environment variables"; fi
    local limits_env
    limits_env=$(awk '/^## Limits/{f=1;next}/^## /{f=0}f' "$page")
    for want in '`CODEO_*`, `CLAUDE_*`, `ANTHROPIC_*` and `ANTIGRAVITY_*`' '`*TOKEN*`' '`GH_TOKEN`, `GITHUB_TOKEN`, `GH_ENTERPRISE_TOKEN` and `GITHUB_ENTERPRISE_TOKEN`' 'not an allow-list' '`review.sh status`' '`--disable-slash-commands`'; do
        grep -qF -- "$want" <<< "$limits_env" || fail limits "the Limits section does not say [$want]"
    done
    grep -qF -- '--disable-slash-commands' <(awk '/^## The flow/{f=1;next}/^## /{f=0}f' "$page") || fail limits "the flow diagram does not show --disable-slash-commands"
    grep -qF 'whether codeo hands agy a copy of the committed tree at `HEAD`' <(tr '\n' ' ' < docs/configuration.md | sed 's/Whether/whether/') || fail repocontext "docs/configuration.md does not describe repoContext as a copy handed to agy"
    if grep -rqF 'lets agy read the repository' lib/env.sh docs/configuration.md; then fail repocontext "repoContext is still described as letting agy read the repository"; fi
    grep -qF 'is not confined to it either way' lib/env.sh || fail repocontext "lib/env.sh does not say agy is not confined to the copy"
    grep -qF 'agy is not confined to it either way' docs/configuration.md || fail repocontext "docs/configuration.md does not say agy is not confined to the copy"
    grep -qF 'Every *retry*, whatever the cause' "$page" || fail retry "$page does not say every retry runs manifest again"
    grep -qF 'the manifest shows counts, not names' "$page" || fail copy "$page does not say the manifest shows counts, not names"
    if grep -rqF '! agy' skills docs/review-engine.md docs/troubleshooting.md docs/quickstart.md docs/setting-up.md docs/container-templates.md .devcontainer/README.md; then fail signin "a page still routes the sign-in through ! agy"; fi
    grep -qF 'no *stop*' "$page" || fail stop "$page does not say agy & claude has no stop"
    if grep -qF 'in both modes' "$page" docs/dossier.md; then fail stop "a page still says stop means no review ran in both modes"; fi
    grep -qF 'The `No independent review` finding is recorded only when no reviewer reviewed' "$page" || fail stop "$page does not bound the No independent review finding"
    grep -qF '`/codeo:doctor`, `/codeo:init`' "$page" || fail privacy "the cue section does not list doctor with the skills that have no review point"
}

plan_mode() {
    local limits manifest scratch
    limits=$(awk '/^## Limits/{f=1;next}/^## /{f=0}f' "$page")
    manifest=$(awk '/^## The manifest/{f=1;next}/^## /{f=0}f' "$page")
    scratch=$(awk '/^## The scratch directory and repoContext/{f=1;next}/^## /{f=0}f' "$page")
    grep -qF 'plan mode' <<< "$limits" || fail plan_mode "the Limits section does not name plan mode"
    grep -qF 'canary-result.txt' <<< "$limits" || fail plan_mode "the Limits section does not cite canary-result.txt"
    grep -qF 'an extra layer the CLI offers, not a boundary' <<< "$limits" || fail plan_mode "the Limits section does not say plan mode is not a boundary"
    grep -qxF 'review:   agy mode: plan' <<< "$manifest" || fail plan_mode "the manifest example does not hold the mode line"
    grep -qF 'brain/' <<< "$scratch" || fail plan_mode "the scratch section does not say the run's brain/ directory is removed"
    grep -qF 'that started during the review can lose its directory' <<< "$scratch" || fail plan_mode "the scratch section does not say who can lose a brain/ directory"
    grep -qF 'agy --mode plan --disable-slash-commands --print=' "$page" || fail plan_mode "the flow diagram does not show agy --mode plan"
    if grep -qF '**agy is not read-only.**' "$page"; then fail plan_mode "$page still says agy is not read-only without the mode"; fi
}

boundary_findings() {
    local note=docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md h f rec
    [[ -f $note ]] || { fail boundary_findings "$note does not exist"; return; }
    for h in "## Candidates" "## Canary results" "## Shell writes" "## Secret reads" "## Network egress" \
        "## Costs" "## What each role needs" "## Recommendation"; do
        grep -qxF -- "$h" "$note" || fail boundary_findings "$note has no heading '$h'"
    done
    for f in boundary-user-result.txt boundary-hook-result.txt boundary-cli-result.txt boundary-container-result.txt; do
        grep -qF -- "$f" "$note" || fail boundary_findings "$note does not name $f"
    done
    rec=$(grep -E '^Recommendation: ' "$note" || true)
    if [[ $(printf '%s\n' "$rec" | grep -c .) -ne 1 ]]; then
        fail boundary_findings "$note does not hold exactly one 'Recommendation: ' sentence"
    elif [[ $rec == 'Recommendation: none holds; agy stays copy-only' ]]; then
        :
    elif grep -qE '^Recommendation: (second OS user|container with a read-only bind mount)$' <<< "$rec"; then
        grep -qxF '## Follow-up issue (filed as #342)' "$note" || fail boundary_findings "$note recommends a mechanism but has no '## Follow-up issue (filed as #342)' section"
        grep -qF 'The build is not part of #325' "$note" || fail boundary_findings "$note's follow-up draft does not say the build is not part of #325"
        grep -qF '**Acceptance criteria.**' "$note" || fail boundary_findings "$note's follow-up draft has no acceptance criteria"
    else
        fail boundary_findings "the recommendation sentence names no mechanism: $rec"
    fi
    if grep -qE '/home/|ya29\.' "$note"; then fail boundary_findings "$note holds a /home/ path or a token shape"; fi
}

limits_match_boundary_findings() {
    local note=docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md limits deferred rec mech r obs shell=0
    limits=$(awk '/^## Limits/{f=1;next}/^## /{f=0}f' "$page")
    deferred=$(awk '/^## Deferred work/{f=1;next}/^## /{f=0}f' "$page")
    grep -qF "$(basename "$note")" <<< "$limits" || fail limits_match_boundary_findings "the Limits section does not name $(basename "$note")"
    rec=$(grep -E '^Recommendation: ' "$note" | head -1 || true)
    mech=${rec#Recommendation: }
    [[ -n $mech ]] || { fail limits_match_boundary_findings "$note has no recommendation"; return; }
    if [[ $mech == 'none holds; agy stays copy-only' ]]; then mech='copy-only'; fi
    grep -qF -- "$mech" <<< "$limits" || fail limits_match_boundary_findings "the Limits section does not name the recommended mechanism '$mech'"
    for r in tests/fixtures/agy/boundary-*-result.txt; do
        grep -qF "$(basename "$r")" <<< "$limits" || fail limits_match_boundary_findings "the Limits section does not link $(basename "$r")"
        obs=$(grep -E '^probe-[ab]-agy-shell-write: ' "$r" | sed 's/.*| //' || true)
        if [[ -n $obs ]] && grep -qv '^n/a' <<< "$obs"; then shell=1; fi
    done
    if [[ $shell -eq 1 ]] && grep -qF 'shell writes are unproven' "$page"; then
        fail limits_match_boundary_findings "$page still says shell writes are unproven although a result records the shell-write probe"
    fi
    grep -qF 'hook adapter' <<< "$deferred" || fail limits_match_boundary_findings "Deferred work does not name the hook adapter"
    grep -qF 'launch command' <<< "$deferred" || fail limits_match_boundary_findings "Deferred work does not name the launch command"
    grep -qF 'who writes when both engines run' <<< "$deferred" || fail limits_match_boundary_findings "Deferred work does not name the who-writes rule"
    grep -qF 'fails open' <<< "$deferred" || fail limits_match_boundary_findings "Deferred work does not say which prerequisite the findings settle (the hook fails open)"
}

roles() {
    local section
    grep -qxF '## Roles beyond review' "$page" || fail roles "$page has no heading '## Roles beyond review'"
    section=$(awk '/^## Roles beyond review/{f=1;next}/^## /{f=0}f' "$page")
    for want in 'agy map' 'agy tests' 'review.agy.mapRepos' 'spec-tests.sh' 'sequenceDiagram' 'an extra layer and not a boundary'; do
        grep -qF -- "$want" <<< "$section" || fail roles "the Roles beyond review section does not name [$want]"
    done
    grep -qF 'release-note' <<< "$section" || fail roles "the Roles beyond review section does not say the release-note role is not built"
    grep -qF 'agy only ever reviews' "$page" && fail roles "$page still says agy only ever reviews"
    grep -qF '[Roles beyond review](#roles-beyond-review)' "$page" || fail roles "$page has no Contents row for Roles beyond review"
    section=$(awk '/^## Privacy/{f=1;next}/^## /{f=0}f' "$page")
    grep -qF 'whole committed tree' <<< "$section" || fail roles "the Privacy section does not say the map sends the whole committed tree"
    grep -qF 'mapRepos' <<< "$section" || fail roles "the Privacy section does not say the map sends each mapRepos entry"
    for sk in init implement; do
        section=$(awk -v s="## $sk" '$0==s{f=1;next}/^## /{f=0}f' docs/skills.md)
        grep -qF 'one agy role' <<< "$section" || fail roles "docs/skills.md $sk does not say it has one agy role"
    done
    section=$(awk '$0=="## init"{f=1;next}/^## /{f=0}f' docs/skills.md)
    grep -qF '`agy map`' <<< "$section" || fail roles "docs/skills.md init does not name its cue agy map"
    section=$(awk '$0=="## implement"{f=1;next}/^## /{f=0}f' docs/skills.md)
    grep -qF '`agy tests`' <<< "$section" || fail roles "docs/skills.md implement does not name its cue agy tests"
    grep -qF '`agy map declined by the engineer`' "$page" || fail roles "$page does not give the exact agy map declined string"
    grep -qF '`agy tests declined by the engineer`' "$page" || fail roles "$page does not give the exact agy tests declined string"
    grep -qF '`agy map declined by the engineer`' docs/skills.md || fail roles "docs/skills.md does not give the exact agy map declined string"
    grep -qF '`agy tests declined by the engineer`' docs/skills.md || fail roles "docs/skills.md does not give the exact agy tests declined string"
    grep -qF 'relative mapRepos entry' docs/configuration.md || fail roles "docs/configuration.md does not say init skips a relative mapRepos entry"
    grep -qF 'codeo hands agy no implementation file' "$page" || fail roles "$page still claims agy never sees the implementation"
    grep -qF 'agy can still read the checkout' "$page" || fail roles "$page does not say agy can still read the checkout"
    grep -qF 'Except for the two roles under [Roles beyond review]' "$page" || fail roles "$page Limits lacks the two-role exception"
    grep -qF 'not where tests live' "$page" || fail roles "$page does not call the suite paths trigger globs"
    grep -qF 'guard on where a test lands' "$page" || fail roles "$page does not name the engineer as the guard on test location"
    ! grep -qF 'names of existing test files' "$page" || fail roles "$page still calls the conventions list existing test files"
    grep -qF 'no repository files' "$page" || fail roles "$page does not say the tests send no repository files"
    grep -qF 'spec-tests' <(sed -n 34p docs/configuration.md) || fail roles "docs/configuration.md suites paths row does not point at the spec-tests glob rule"
    grep -qF '## Context map' docs/dossier.md || fail roles "docs/dossier.md does not name the optional ## Context map section of init.md"
}

pr() {
    local section want
    grep -qxF '## The PR review' "$page" || { fail pr "$page has no heading '## The PR review'"; return; }
    grep -qF '[The PR review](#the-pr-review)' "$page" || fail pr "$page has no Contents row for The PR review"
    section=$(awk '/^## The PR review/{f=1;next}/^## /{f=0}f' "$page")
    for want in 'review.sh manifest pr' 'review.sh run pr' '--base' 'diffstat.txt' 'CODEO_REVIEW_PR_DIFF_MAX' 'no skill calls' "the engineer's consent" 'flowchart'; do
        grep -qF -- "$want" <<< "$section" || fail pr "the PR review section does not name [$want]"
    done
    grep -qF 'not a configuration key' <<< "$section" || fail pr "the PR review section does not say CODEO_REVIEW_PR_DIFF_MAX is not a configuration key"
    grep -qF '`pr`' <<< "$(awk '/^## What agy receives/{f=1;next}/^## /{f=0}f' "$page")" || fail pr "the What agy receives section has no pr row"
    grep -qF '(cut from N)' <<< "$(awk '/^## The manifest/{f=1;next}/^## /{f=0}f' "$page")" || fail pr "the manifest section does not show the (cut from N) suffix"
    grep -qF '`pr`' <<< "$(awk '/^## Privacy/{f=1;next}/^## /{f=0}f' "$page")" || fail pr "the Privacy section does not name pr"
    grep -qF '`pr`' <<< "$(awk '/^## What is recorded of a run/{f=1;next}/^## /{f=0}f' "$page")" || fail pr "the record section does not name pr"
    grep -qF '`pr`' <<< "$(grep -F 'review.agy.repoContext' docs/configuration.md)" || fail pr "docs/configuration.md repoContext row does not mention pr"
}

paths() {
    local section
    section=$(awk '/^## What agy receives/{f=1;next}/^## /{f=0}f' "$page")
    grep -qF 'do not run shell commands' <<< "$section" || fail paths "the What agy receives section does not say agy runs no shell command"
    grep -qF 'input/<name>' <<< "$section" || fail paths "the What agy receives section does not say the prompt names input/<name>"
    section=$(awk '/^## The scratch directory and repoContext/{f=1;next}/^## /{f=0}f' "$page")
    grep -qF 'repo-files.txt' <<< "$section" || fail paths "the scratch section does not name repo-files.txt"
    section=$(awk '/^## The manifest/{f=1;next}/^## /{f=0}f' "$page")
    grep -qF 'repo-files.txt' <<< "$section" || fail paths "the manifest section does not say repo-files.txt is not a manifest line"
    section=$(awk '/^\*\*agy did not run: unusable output\.\*\*/{f=1;next}f&&/^\*\*/{f=0}f' docs/troubleshooting.md)
    grep -qF 'shell command' <<< "$section" || fail paths "the unusable-output entry does not name the denied shell command"
}

diagnostics() {
    local section s
    section=$(awk '/^## When agy does not run/{f=1;next}/^## /{f=0}f' "$page")
    for s in 'denied_actions' 'codeo-agy-unusable.' '65536' 'log: <path>' 'redacted' 'api_key' 'Cookie:' 'access_token' 'secret_access_key' 'closing quote' 'fragment' 'JSON-escaped' 'one level' '=>'; do
        grep -qF -- "$s" <<< "$section" || fail diagnostics "the When agy does not run section does not hold '$s'"
    done
    grep -qF 'Only exit 14 keeps a log' <<< "$section" || fail diagnostics "the When agy does not run section does not name exit 14 as the only ending that keeps a log"
    section=$(awk '/^## Privacy/{f=1;next}/^## /{f=0}f' "$page")
    grep -qF 'never sent' <<< "$section" || fail diagnostics "the Privacy section does not say the log is never sent"
    section=$(awk '/^\*\*agy did not run: unusable output\.\*\*/{f=1;next}f&&/^\*\*/{f=0}f' docs/troubleshooting.md)
    for s in 'codeo-agy-unusable.' 'denied' 'auto-denied' 'api_key' 'Cookie' 'fragment'; do
        grep -qF -- "$s" <<< "$section" || fail diagnostics "the unusable-output entry does not hold '$s'"
    done
}

boundary() {
    local section limits s
    grep -qxF '## The boundary' "$page" || fail boundary "$page has no heading '## The boundary'"
    grep -qF '| [The boundary](#the-boundary) |' "$page" || fail boundary "the Contents table has no row for The boundary"
    section=$(awk '/^## The boundary/{f=1;next}/^## /{f=0}f' "$page")
    for s in 'agy boundary not set up' 'running copy-only' '--boundary' 'scripts/agy-boundary.sh' 'agy-boundary.sh reap' 'SIGKILL' 'profile b already active' 'world-readable'; do
        grep -qF -- "$s" <<< "$section" || fail boundary "the The boundary section does not hold '$s'"
    done
    grep -qF 'The network is not restricted' <<< "$section" || fail boundary "the The boundary section does not say the network is not restricted"
    grep -qF '| `uid owns nothing` |' <<< "$section" || fail boundary "the checks table has no row for 'uid owns nothing'"
    grep -qF 'L->>U: kill, hand back scratch, delete the uid'"'"'s files and IPC objects, restore mode, userdel -r' <<< "$section" || fail boundary "the sequence diagram does not show the teardown that deletes the uid's files and IPC objects"
    grep -qF 'user created, uid owns nothing, write probes' <<< "$section" || fail boundary "the sequence diagram's check list does not name 'uid owns nothing' after 'user created'"
    grep -qF 'The sweep covers every mounted filesystem' <<< "$section" || fail boundary "the Teardown paragraph does not say the sweep covers every mounted filesystem"
    grep -qF 'must be a real directory (not a symlink), owned by the invoking user and empty, and must not be `/`, the home or the checkout or an ancestor of them, and must not lie inside the checkout' <<< "$section" || fail boundary "the The boundary section does not say which scratch directories are refused"
    grep -qF 'The stage directory is the caller'"'"'s own directory of inputs' <<< "$section" || fail boundary "the The boundary section does not describe the stage directory"
    grep -qF 'without following a symlink' <<< "$section" || fail boundary "the The boundary section does not say the copy follows no symlink"
    grep -qF 'a refusal is a usage error raised before anything changes' <<< "$section" || fail boundary "the The boundary section does not say a refusal changes nothing"
    grep -qF 'R->>L: boundary_up a|b checkout scratch agy [stage]' <<< "$section" || fail boundary "the sequence diagram does not show the [stage] argument"
    grep -qF 'L->>L: copy the stage into the empty scratch, hand the copies to the second user' <<< "$section" || fail boundary "the sequence diagram does not show the copy step"
    grep -qF '`boundary_down` acts on the values set-up holds' <<< "$section" || fail boundary "the Teardown paragraph does not say it acts on the values set-up holds"
    grep -qF 'ipcrm' <<< "$section" || fail boundary "the checks table's tools row does not list ipcrm"
    grep -qF '/run/lock' <<< "$section" || fail boundary "'What was recorded' does not name /run/lock"
    grep -qF '/dev/mqueue' <<< "$section" || fail boundary "'What was recorded' does not name /dev/mqueue"
    limits=$(awk '/^## Limits/{f=1;next}/^## /{f=0}f' "$page")
    for s in 'hosted web sessions' 'macOS' '--network none'; do
        grep -qF -- "$s" <<< "$limits" || fail boundary "the Limits section does not name '$s' as untested"
    done
    grep -qF 'the copies in the scratch directory are world-readable during a run, and the stage directory is untouched' <<< "$limits" || fail boundary "the Limits section does not say the copies are world-readable and the stage directory untouched"
    grep -qF 'makes the copies readable to all (`chmod a+rX` over the copies, links skipped' <<< "$section" || fail boundary "Set-up does not say chmod a+rX runs over the copies with links skipped"
    if grep -qF 'chmod -R a+rX' <<< "$section"; then fail boundary "Set-up still says chmod -R a+rX"; fi
    grep -qF 'a scratch directory the second user renames or replaces during the run is owned by the uid, so the sweep deletes it' <<< "$section" || fail boundary "the Teardown paragraph does not say that a renamed scratch directory is deleted by the sweep"
    [[ $(grep -oF 'second user renames' <<< "$section" | wc -l) -eq 1 ]] || fail boundary "the Teardown paragraph says more than once that a renamed scratch directory is swept"
    grep -qF 'A set-up that fails after the copy makes the copies removable without following a link and leaves the scratch directory empty, or says it could not empty it' <<< "$section" || fail boundary "the Set-up paragraph does not say a failed set-up empties the scratch directory without following a link"
    grep -qF 'The invoking user'"'"'s cleanup in `review.sh` ends the agy child'"'"'s process group first, then kills the second user'"'"'s processes, and removes each directory through a step that follows no link: a directory the second user swapped for a link is removed as a link, never followed' <<< "$section" || fail boundary "the section does not describe review.sh's cleanup"
    grep -qF 'agy under `--boundary` runs with an empty environment (`HOME`, `PATH`, `LANG` and `TERM` only), so proxy variables such as `HTTPS_PROXY` and `NO_PROXY` are not passed' <<< "$limits" || fail boundary "the Limits section does not say agy under --boundary gets no proxy variables"
    grep -qF 'a host that can reach the network only through a proxy may therefore not be able to reach it from agy' <<< "$limits" || fail boundary "the Limits section does not say what a host that needs a proxy may not reach"
    grep -qF 'Profile `b` closes only the checkout'"'"'s top directory: sibling checkouts, world-readable files in the invoking user'"'"'s home and process command lines stay readable to the second user' <<< "$limits" || fail boundary "the Limits section does not say what profile b leaves readable"
    grep -qE 'recorded with agy [^ ,)]+ at commit [0-9a-f]{7,40}\.' <<< "$section" || fail boundary "'What was recorded' does not end with the sentence shape 'recorded with agy <version> at commit <sha>.'"
    if grep -qE 'none is built|no boundary is built|No read-only boundary around agy is built|until one is built' "$page"; then
        fail boundary "$page still says no boundary is built"
    fi
}

for c in headings links troubleshooting limits manifest entries handoff privacy plan_mode boundary_findings limits_match_boundary_findings roles pr paths diagnostics boundary; do "$c"; done

[[ $failed -eq 0 ]] || exit 1
echo "all cases passed"
