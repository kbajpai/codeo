#!/usr/bin/env bash
# Checks that skills/qc/SKILL.md carries the wording its steps and the plugin's own rules depend
# on: the scope and suite reads, the reviewer's model and description and what it is never given,
# the classification's Phase 1 stop, and the environment evidence — the revision it reads, the
# lease refusals, the stopped-row rule, orphans, and that qc never deploys — and the verdict, the
# release and the hand-off, including that the clear verdict line the skill tells qc to write passes
# scripts/qc-verdict.sh in a scratch repo while the form it forbids fails closed.
#
#   qc-skill.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# QC_SKILL points the checks at another copy (an older revision, to see a case fail).
skill=${QC_SKILL:-"$plugin_root/skills/qc/SKILL.md"}

failures=0
fail() {
    echo "FAIL: $1"
    failures=$((failures + 1))
}

# $1 case, $2 fixed string the skill must contain.
must_contain() { grep -qF -- "$2" "$skill" || fail "$1 — no [$2]"; }

# $1 case, $2 fixed string the skill must lack.
must_lack() { ! grep -qF -- "$2" "$skill" || fail "$1 — still has [$2]"; }

# $1 case, $2 fixed string, $3 fixed string that must follow within three lines.
must_follow() {
    grep -F -A3 -- "$2" "$skill" | grep -F -- "$3" >/dev/null || fail "$1 — no [$3] within three lines of [$2]"
}

# Steps 2-4.
must_follow "the deploy= line needs an environment and a suite" 'deploy=` line' 'at least one suite'
must_contain "only the cannot-diff line is fetched and retried" '`scope: cannot diff'
must_contain "a narrow run never replaces a full suite a criterion depends on" 'never replaces the full'
if grep -qF 'part of a suite' "$skill"; then
    fail "step 4 still allows running part of a suite"
fi

# Step 5.
must_contain "each criterion is met, not met or untestable" 'not met, or untestable'

# Step 6.
must_contain "files outside the footprint are listed" 'overlap.sh" --outside <N>'
must_contain "a footprint gap is non-blocking on a first-round plan" 'On a first-round plan it is not blocking by rule'
must_contain "a footprint gap is blocking from round 2" 'Once `plan.md`'"'"'s `## Outcome` has a `### Round 2` or later it is blocking'
flat_skill=$(tr '\n' ' ' <"$skill" | tr -s ' ')
if grep -qF 'and not blocking by rule:' <<<"$flat_skill"; then
    fail "step 6 still calls a footprint gap not blocking by rule on every plan"
fi
must_contain "a round-2 footprint gap is owned by step 8's test" 'Whose it is follows step 8'
must_contain "a second round is recognised by its heading" 'A second round shows as a `### Round <n>` heading'
if grep -qF 'a footprint can only be corrected by a new plan round' <<<"$flat_skill"; then
    fail "step 6 still sends every round-2 footprint gap to plan"
fi

# Step 7: the reviewer.
must_contain "the reviewer model read" "config.sh\" get '.models.reviewer // \"opus\"'"
must_follow "the reviewer runs on models.reviewer as QC review:" 'models.reviewer' 'QC review:'
must_contain "the reviewer dispatch passes the reviewer model" 'model: "$REVIEWER_MODEL"'
must_contain "every other dispatch passes the subagent model" 'model: "$SUBAGENT_MODEL"'
must_contain "one round reports every defect" 'every defect'
must_contain "no round for non-blocking polish" 'non-blocking polish'
# implement.md is named in step 7 only as something the reviewer is never given.
step7=$(awk '/^7\. \*\*/{f=1} /^8\. \*\*/{f=0} f' "$skill")
[[ -n "$step7" ]] || fail "no step 7 in the skill"
# Each mention must read "never `implement.md`".
while IFS= read -r line; do
    [[ $line == 'never `implement.md' ]] || fail "step 7 names implement.md other than as never given — [$line]"
done < <(grep -oE '(never `)?implement\.md' <<<"$step7" || true)

# $1 case, $2 fixed string step 7 must contain.
in_step7() { grep -qF -- "$2" <<<"$step7" || fail "$1 — step 7 has no [$2]"; }

# Step 7: the second reviewer (qc-17, qc-18, qc-19).
must_contain 'qc-17 marker' '<!-- rule: qc-17 -->'
must_contain 'qc-18 marker' '<!-- rule: qc-18 -->'
must_contain 'qc-19 marker' '<!-- rule: qc-19 -->'
in_step7 'no cue or claude runs step 7 exactly as before' 'exactly as before'
in_step7 'agy alone dispatches no Claude reviewer' 'no Claude reviewer is dispatched'
in_step7 'agy & claude is a cue' 'agy & claude'
in_step7 'both is a cue' '`both`'
in_step7 'both reviewers run in the same turn' 'in the same turn'
in_step7 'the diff leaves out the dossiers' "':(exclude).codeo'"
must_contain 'an agy finding is tagged' 'source: agy'
must_contain 'the Claude block label' '#### Review — Claude'
must_contain 'the agy block label' '#### Review — agy'
in_step7 'no independent review is a finding' 'No independent review'
must_contain 'step 12 has four outcomes' 'exactly one of four outcomes'
must_contain 'step 12 names the fourth outcome' '**Not clear — no independent review**'
must_contain 'the closing block has the fourth goal' 'no independent review → the goal is an'
must_contain 'the hand-off has four routes' 'exactly one of four routes'
must_contain 'step 11 writes the fourth verdict' 'and a round with no independent review as'
must_contain 'step 8 exempts the no-review finding from whose it is' 'which is owned by'
must_lack 'no three-route claim' 'exactly one of three routes'
must_contain 'switch to Claude gives an ordinary round' "*Switch to Claude* (\`agy\` alone) and *go on with Claude's review"
must_contain 'stop is defined by what happened' '*Stop* (`agy` alone only) ends the pass without a verdict'
must_contain 'stop with agy alone means no reviewer ran' 'no reviewer ran, so record the blocking finding'
must_contain 'stop with both keeps the Claude block' 'so there is no *stop*: the round keeps Claude'"'"'s block'
must_contain 'stop with both re-runs qc' 're-runs `/codeo:qc`'
must_lack 'stop is not the same in both modes' 'in both modes'
must_contain 'a declined send is agy not having run' 'cause `declined by the engineer`'
must_contain 'step 11 labels only when agy was asked for' 'When agy was asked for (`agy` or `agy & claude`), step 7'"'"'s review is recorded under its own'
must_contain 'a no-cue round is unlabelled' 'records the review unlabelled, with no `source:` marks'
must_contain 'the finding only when no reviewer reviewed' 'reviewer reviewed: `agy` alone and *stop*, or the Claude dispatch failed as well.'
must_lack 'no unconditional no-review sentence' 'A round whose only requested reviewer did not run has had no independent review: record'
must_contain 'the description names the re-run route' 'or back to /codeo:qc when no independent review ran'
must_contain 'no independent review is not clear' 'not clear — no independent review'
in_step7 'agy runs only through the helper' 'scripts/review.sh" run --boundary a qc'
in_step7 'qc runs the manifest first' 'scripts/review.sh" manifest --boundary a qc'
in_step7 'the manifest never calls agy' 'never calls agy'
in_step7 'a repository copy needs an explicit yes' 'wait for an explicit yes'
in_step7 'the run goes to the background' 'run it in the background (Bash `run_in_background`)'
in_step7 'a run without a status is timed out' 'is treated as `timed out`: the same choices as exit 12'
in_step7 'a run waits for the completion notice' 'wait for the completion notice (never poll or sleep)'
in_step7 'without repoContext the run follows the telling' 'otherwise tell the engineer what is sent and run'
in_step7 'a retry runs manifest again' 'tell the engineer which files and how many bytes are sent, ask for the explicit yes again'
in_step7 'criteria come from the GitHub issue body, not init.md' 'taken from the GitHub issue body, never from `init.md`'
in_step7 'the fetch command is named' 'gh api repos/<owner>/<name>/issues/<N> --jq .body'
in_step7 'the Claude reviewer keeps init.md criteria and a later edit is said' 'body was edited after init'
must_contain 'the review is not a subagent dispatch' 'hooks/subagent-model.sh'
in_step7 'exit 2 and exit 1 are named' 'Exit 2 (a usage error or an invalid'
in_step7 'a retry cannot fix a bad setting' 'a retry cannot fix a bad setting'
in_step7 'both reviewers requested offers only going on alone' "only *go on with"
in_step7 'every retry runs manifest again' 'Every *retry*, whatever the cause, starts over: run `manifest` again'
in_step7 'the sign-in route is a terminal, not a session command' 'run `agy` once in a terminal'
must_lack 'no session sign-in route' '! agy'
must_contain 'agy alone has no Claude block unless switched' 'unless the engineer switched to Claude)'
must_contain 'an ambiguous cue is asked about' 'ask which'
in_step7 'the scratch directory goes either way' 'whether or not the helper succeeded'
must_contain 'a failed agy asks to sign in and retry' 'sign in now and retry'

# Step 8.
must_follow "debugging stops at Phase 1" 'Stop at the end of' 'Phase 1'
must_contain "the blocking axis" '**Blocking or not.**'
must_contain "the whose axis" '**Whose it is.**'
# The dossier forms docs/dossier.md documents and the dossier checker reads.
must_contain 'every finding says blocking or non-blocking' 'every finding in `qc.md` says `blocking` or'
must_contain 'the non-blocking spelling' '`non-blocking`, so a reader'
must_contain 'a fixed finding is recapped, not live' 'write it `(blocking in round <k>)`'
must_contain 'the criteria table is found by its Verdict column' 'Its verdict column is headed `Verdict`'
must_contain 'the quoted revision is a bare line' 'quote it in the block as a bare line'
must_contain 'the criteria mapping is a table' 'The criterion-by-criterion result is a table with one row per acceptance criterion'
must_contain 'the four verdict values' 'begins with `met`, `not met`, `untestable` or'
must_contain 'the verdict is a prefix and any text may follow' '`not yet checkable` — a prefix, after which any text may follow in the cell, and further'
must_contain 'an environment criterion names the environment' 'A criterion step 9 settles names the environment in its settled-by column (`environment`),'
must_contain 'the environment row points at the Environment block' 'which points at this round'\''s `#### Environment` block'
must_contain 'an early stop still maps every criterion' 'still has a row for every criterion: those the pass did not reach read'
must_contain 'the unreached criteria form' '`not yet checkable — pass stopped at step <k>`.'

# Step 9: environment evidence.
must_contain "the revision is read as implement writes it" 'Deployed revision:'
if grep -qF 'Environment revision' "$skill"; then
    fail "the skill invents an Environment revision record"
fi
must_contain "the evidence block" '#### Environment'
must_contain "the deployed hook is read" 'config.sh" get .environment.hooks.deployed'
must_contain "a missing lease is not yet checkable" 'not yet checkable'
must_follow "no evidence hook means untestable" 'no evidence hook exists' 'untestable'
must_follow "an orphan is non-blocking" 'is an orphan' 'non-blocking'
must_contain "an orphan goes to triage" '/codeo:triage'
must_contain "the lease is checked first" 'lease check "$ENV_RESOURCE" <N>'
must_follow "a lease not held is not yet checkable" '**Exit 1**' 'not yet checkable'
must_follow "a lease not held is a send-back to implement" '**Exit 1**' '/codeo:implement'
must_contain "a holder's re-take drops a stale override line" 'drops a stale `override:` line'
must_contain "the evidence hook is read before the lease" 'The evidence hook comes first'
must_contain "a stale base re-runs the pass from step 2" 'Run this pass again from step 2'
# qc never takes a lease its issue does not hold, so it never queues for one either.
if grep -qF 'take it with the same command' "$skill"; then
    fail "the skill takes a lease its issue does not hold"
fi
if grep -qF 'lease wait' "$skill"; then
    fail "the skill records a lease wait — $(grep -nF 'lease wait' "$skill" | head -1)"
fi
must_follow "a hook refusal records no wait" 'hook exited' 'no wait'
must_contain "a first take's hook refusal removes the lease again and runs revoke" 'the lease was published, then removed again, and `revoke` ran'
must_contain "a holder's re-take hook failure leaves the lease unchanged" '#<N> still holds <resource> — the lease is unchanged'
must_contain "a holder's re-take hook failure releases and steals nothing" 'nothing is released or stolen'
must_contain "the other-checkout refusal tail is reported, not run" 'Its recorded owner can take it over with: intake.sh lease steal <resource> <N> "<reason>"'
must_lack "a hook refusal no longer says nothing was published" 'nothing was published'
must_contain "a take refused for another checkout's holder is reported and stops" 'held by another checkout'
must_contain "a steal is run only on the engineer's words, which become the reason" 'only when the engineer says so in so many words, with their words as the reason'
must_contain "a refusal for a stale base re-runs step 2's sync" 'does not contain origin/'
must_contain "a stopped row runs the start hook" 'config.sh" get .environment.hooks.start'
must_contain "a stopped row re-runs the deployed hook once" 're-run the `deployed` hook once'
must_contain "the ancestor check" 'git merge-base --is-ancestor'
must_contain "a later round reuses evidence only on deploy=false" 'environment evidence from round <n> stands'
must_contain "qc never deploys" 'This skill never deploys'
must_contain "a missing deploy is implement's" 'naming the missing deploy'
# --override belongs to lock.sh verify (qc-15) alone, never to a lease take.
# A wrapped command carries it on a continuation line, so the take line and the next two are checked.
override_on_lease_take() {
    printf '%s\n' "$1" | awk '
        /lease take/ { n = 3 }
        n > 0 { if (index($0, "--override")) { print; found = 1 } n-- }
        END { exit !found }'
}
if override_on_lease_take "$(cat "$skill")" >/dev/null; then
    fail "the skill takes a lease with --override — $(override_on_lease_take "$(cat "$skill")" | head -1)"
fi
if ! override_on_lease_take 'lease take 38 \
    --override "x"' >/dev/null; then
    fail "the override pin misses a wrapped lease take"
fi

# The final review wave.
must_follow "the block runs on a recorded revision too" 'It runs when `implement.md` records' 'or a criterion needs the environment'
must_follow "only neither short-circuits the block" 'stale, stopped or orphaned workload' 'neither holds'
must_follow "no evidence hook has its own phrase" 'no evidence hook exists' 'untestable here — no evidence hook'
must_follow "untestable here is not a question" 'untestable here — no evidence hook' 'not a question'
must_follow "untestable here does not stop the verdict" 'untestable here — no evidence hook' 'does not stop the verdict'
must_follow "implement owing nothing is a plan gap" 'owes nothing by its own rule' 'plan gap'
must_contain "the plan gap goes to plan" 'Route it back to `/codeo:plan`, naming the gap'
must_follow "the review skill's feedback section does not apply" 'Act on feedback' 'step 8'
must_follow "a rejected finding is recorded, not argued" 'would reject' 'recorded with the evidence'
must_follow "the re-take follows a deployed failure" 'missing in this' 're-take the lease once as its holder'
must_follow "the re-take re-runs the deployed hook once" 'drops a stale `override:` line' 'then re-run the `deployed` hook once'
must_follow "a stop keeps the pass" '**Stopping here.**' '## Where this stands'
must_contain "a failed push is not fatal" 'loud but not fatal'
must_follow "a later round with no revision runs as a first" 'recorded no revision' 'first round'
must_follow "the stale-base re-run happens once" 'Run this pass again from step 2' 'once only'
must_follow "the restarted attempt is the same round" 'second such refusal is a stop' 'same'
must_follow "an overlap question stop writes a Log line" "*sequence after #M* · *re-scope*" '## Log'
must_follow "a step 10 question stop writes a Log line" 'With a question open' '## Log'
must_follow "interim content lives in Notes until step 11" 'both its answers from step 8' '## Notes'
must_contain "a failed release is recorded as not released" 'Environment NOT released:'
must_follow "the hand-off logs per invocation" '`## Log` line per' 'invocation'
must_follow "the sync merge rides the dossier push" 'pushes its own dossier commits' 'merge commit'
if awk '/<!-- rule: qc-11 -->/{f=1;next} f&&/^$/{exit} f' "$skill" | grep -F 'opens the pull request' >/dev/null; then
    fail "the hand-off to close sits inside the failed-release paragraph"
fi

# Steps 10-12 and the hand-off.
must_contain "the Verdict span is named" '**Verdict: …**'
must_contain "the Routing span is named" '**Routing: …**'
must_contain "only the last span of the round decides" 'the last such span'
must_contain "a round is a ### Round heading" '### Round <n>'
must_contain "the Log line carries usage.sh's cost" 'usage.sh" qc'
must_contain "a clear verdict releases the lease" 'lease release "$ENV_RESOURCE" <N>'
must_contain "the release is recorded in the round" 'Environment released at the clear verdict:'
must_contain "a failed release still hands off" 'still hand off'
must_contain "a verdict that is not clear releases nothing" 'does not release'
must_contain "a send-back return re-runs the whole pass" 're-run the whole pass'
must_contain "the hand-off writes only qc.md" '**Writes** `.codeo/<N>/qc.md`'
must_contain "the reviewer dispatch is the one exception in the hand-off" '**Spins out subagents**'
must_contain "no invented criteria" "Doesn't invent acceptance criteria"
if grep -qF 'added by the next task' "$skill"; then
    fail "the placeholder for the next task is still in the skill"
fi

# The clear verdict line the skill tells qc to write must pass scripts/qc-verdict.sh, and the form
# it forbids must fail closed. The line is the one directly below the example marker.
verdict_line=$(grep -F -A1 -- '<!-- example: clear -->' "$skill" | sed -n 2p | sed -E 's/^[[:space:]]+//' || true)
if [[ -z $verdict_line ]]; then
    fail "no line below <!-- example: clear --> in the skill"
else
    scratch=$(mktemp -d)
    trap 'rm -rf "$scratch"' EXIT
    export GIT_AUTHOR_NAME="Test" GIT_AUTHOR_EMAIL="test@example.com"
    export GIT_COMMITTER_NAME="Test" GIT_COMMITTER_EMAIL="test@example.com"
    # $1 the round's decision line; prints the script's output and sets rc.
    verdict_of() {
        local dir
        dir=$(mktemp -d -p "$scratch")
        git -C "$dir" -c init.defaultBranch=main init -q
        git -C "$dir" commit -q --allow-empty -m base
        mkdir -p "$dir/.codeo/done/1"
        printf '# Issue #1 — qc\n\n## Outcome\n\n### Round 1 — 2026-09-01\n\nEvery criterion met.\n\n%s\n\n## Log\n\n- 2026-09-01 — qc · cost: unavailable\n' \
            "$1" >"$dir/.codeo/done/1/qc.md"
        git -C "$dir" add .codeo
        git -C "$dir" commit -q -m head
        out=$(cd "$dir" && bash "$plugin_root/scripts/qc-verdict.sh" HEAD~1 HEAD 2>&1) && rc=0 || rc=$?
    }
    verdict_of "$verdict_line"
    ((rc == 0)) || fail "the skill's clear verdict line [$verdict_line] fails qc-verdict.sh — $out"
    [[ $out == *"round 1 clear"* ]] || fail "qc-verdict.sh does not call [$verdict_line] clear — $out"
    verdict_of '**Verdict:** clear'
    ((rc != 0)) || fail "qc-verdict.sh passes the forbidden form **Verdict:** clear"
fi

must_contain "qc names the not-held line the implement skill reads" 'Lease not held: <the check'\''s line>'
grep -qF -- 'Lease not held:' "$plugin_root/skills/implement/SKILL.md" || fail "implement does not read the Lease not held: line"
must_contain "the verdict is not clear when the lease is held but the hook cannot answer" 'owned by neither skill'

# The home-only guard refuses /codeo:issue in an issue container: the caller records the finding instead.
must_contain 'a refused call is recorded in the dossier' "record the finding in this skill's own dossier"
must_contain 'the refused finding is a Notes line' 'as a line under `## Notes`'
must_contain 'the Notes line carries no issue number' 'carries no issue number'
must_contain 'a refused call is filed where the role check allows' 'in the checkout the project'\''s role check allows'
must_lack 'no home-container claim in generic text' 'in the home container'
must_lack 'no issue-container claim in generic text' 'issue container'

# Step 0 verifies ownership (qc-15).
must_contain 'qc step 0 runs verify' 'lock.sh" verify'
must_contain 'qc verify carries its rule marker' '<!-- rule: qc-15 -->'
must_contain 'qc a refused verify prints its line and stops' 'print its one line and stop — nothing else is'
must_contain 'qc the override is named' '--override "<the engineer'\''s exact words>"'
must_contain 'qc the override is never inferred' 'never inferred'
must_contain 'qc verify exit 3 asks about the live session' 'On exit 3 print its line and ask the engineer whether to carry on alongside that live session'
must_contain 'qc confirm-live only on the engineer'\''s words' '--confirm-live "<the engineer'\''s exact words>"'

# Each round records the base commit it graded (qc-16).
sync_line=$(grep -nF 'scripts/sync-main.sh" --abort-on-conflict' "$skill" | head -1 | cut -d: -f1 || true)
diff_line=$(grep -nF 'git diff origin/<base>...HEAD --stat' "$skill" | head -1 | cut -d: -f1 || true)
if [[ -z $sync_line || -z $diff_line ]] || ((sync_line >= diff_line)); then
    fail "qc step 2 syncs with the base before it scopes the diff — sync line [${sync_line:-none}], diff line [${diff_line:-none}]"
fi
must_contain 'qc a conflict routes to implement without grading' 'a conflict is a send-back to `/codeo:implement`'
must_contain 'qc qc-16 marker' '<!-- rule: qc-16 -->'
must_contain 'qc the round has a Graded base line' 'Graded base: <sha>'
must_contain 'qc Graded base only after a clean sync' 'After a sync that exits 0, the round records the base commit it graded'
must_contain 'qc a stopped sync records no Graded base' 'records no `Graded base:` line'
must_contain 'qc the graded base is the merge-base with origin/<base>' 'git merge-base HEAD origin/<base>'
must_contain 'qc the Graded base is a bare line' 'bare line'
must_contain 'qc the Behind line form' 'Behind: merged <n> commit(s) from origin/<base> before grading'
must_contain 'qc no Behind line when the branch already contained base' 'already contained `origin/<base>`, no `Behind:` line is written'

must_contain 'qc skill names where a hosted session records the override its lease verbs need' 'In a hosted web session the lease verbs are refused until the override recorded at step 0 (lock.sh verify --override) is in init.md.'

# Step 7 (#750): reviewer suite-contention guard.
in_step7 'qc step 7 forbids independent reviewer from running full tests/run.sh concurrently' 'not** to run the full test suite (`tests/run.sh`'
in_step7 'qc step 7 limits reviewer to diff, criteria, invariants, and targeted checks' 'targeted single-file or read-only'

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
