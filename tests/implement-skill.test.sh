#!/usr/bin/env bash
# Checks that skills/implement/SKILL.md carries the wording later steps and the plugin's own rules
# depend on: the Outcome line /codeo:qc reads, the subagent model read, the deploy hook and its
# plan-gap stops, no escalation off the subagent model, and no release of the lease.
#
#   implement-skill.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# IMPLEMENT_SKILL points the checks at another copy (an older revision, to see a case fail).
skill=${IMPLEMENT_SKILL:-"$plugin_root/skills/implement/SKILL.md"}

failures=0
fail() {
    echo "FAIL: $1"
    failures=$((failures + 1))
}

# $1 case, $2 fixed string the skill must contain.
must_contain() { grep -qF -- "$2" "$skill" || fail "$1 — no [$2]"; }

# $1 case, $2 and $3 fixed strings: the skill, its whitespace collapsed to single spaces, must
# contain $2 at a lower offset than $3.
must_precede() {
    awk -v a="$2" -v b="$3" '
        { gsub(/^[ \t]+|[ \t]+$/, ""); t = t (NR > 1 ? " " : "") $0 }
        END { i = index(t, a); j = index(t, b); exit !(i && j && i < j) }' "$skill" ||
        fail "$1 — [$2] does not come before [$3]"
}

# $1 case, $2 fixed string the skill must lack.
must_lack() { ! grep -qF -- "$2" "$skill" || fail "$1 — still has [$2]"; }

# Step 8: the dossier forms docs/dossier.md documents and the dossier checker reads.
must_contain 'every later round'\''s date is its first line' 'Every later round'\''s date is its first line,'
must_contain 'the link goes on the next line' 'beneath the heading, and the next line names what the round answers:'
must_contain 'a qc or close send-back round names its source' '`(send-back from qc.md round <k>)` or `(send-back from close.md round <k>)` for the round'
must_contain 'a round after a re-plan names the plan round' 'step 3 read, or `(after plan.md round <k>)` when it follows a re-plan'

# Step 4a (#326): blind spec tests, only on `agy tests`, between step 4 (ambiguity) and step 5 (sub-skill).
spec_step=$(awk '/^4a\. \*\*/ { f = 1 } f && /^5\. \*\*/ { exit } f { print }' "$skill" | tr '\n' ' ' | tr -s ' ')
l4=$(grep -n '^4\. \*\*Put any real ambiguity' "$skill" | cut -d: -f1)
l4a=$(grep -n '^4a\. \*\*' "$skill" | cut -d: -f1)
l5=$(grep -n '^5\. \*\*Invoke the plan' "$skill" | cut -d: -f1)
if [[ -z $l4 || -z $l4a || -z $l5 ]] || ! ((l4 < l4a && l4a < l5)); then
    fail "step 4a does not sit between step 4 and step 5"
fi
for s in 'criteria.md' 'approved-plan.md' 'conventions.md' 'GitHub issue body' 'names, never the contents' \
    'not a dossier file' 'is not an input' 'the branch' 'if it exists' 'staged by name' 'stay unstaged' \
    'first task'\''s commit' 'implement-13' 'agy spec tests landed:' 'agy tests declined by the engineer' 'agy tests not run:' \
    'nothing else from the checkout goes' 'holds file names, never contents' 'files under the suites'\'' `paths` globs' 'triggers, not test locations' 'guard on where a test lands' 'agy tests not run: spec tests refused' 'stage` refuses the whole answer' 'approve it as it is' 'approve some files' 'reject it' 'lands nothing' 'only after the engineer says yes to the diff'; do
    grep -qF -- "$s" <<<"$spec_step" || fail "step 4a has no [$s]"
done
# Landed spec tests are committed (step 5's first task, then a check before step 6).
for s in 'the first task'\''s commit stages the landed paths by name' 'Read them from the `agy spec tests landed:` line' \
    'git status --porcelain -- <path>' 'test: agy spec tests for #<N>' 'engineer approved exactly those files'; do
    must_contain "landed spec tests are committed" "$s"
done
must_precede 'the leftover-landed-path check sits before the build step' 'git status --porcelain -- <path>' '6. **Confirm it builds'
must_precede 'the first-task rule sits in step 5' '5. **Invoke the plan'\''s own required sub-skill' 'the first task'\''s commit stages the landed paths by name'
spos() { awk -v h="$1" 'BEGIN{print index(ENVIRON["T"], h)}'; }
export T="$spec_step"
q_dir=$(spos 'mktemp -d'); q_man=$(spos 'review.sh" manifest --boundary b --require-boundary tests'); q_run=$(spos 'review.sh" run --boundary b --require-boundary tests')
q_stage=$(spos 'spec-tests.sh" stage'); q_show=$(spos 'in the conversation'); q_yes=$(spos 'only after the engineer says yes to the diff')
q_land=$(spos 'spec-tests.sh" land')
if ! ((q_dir > 0 && q_man > q_dir && q_run > q_man && q_stage > q_run && q_show > q_stage && q_yes > q_show && q_land > q_yes)); then
    fail "step 4a order is not mktemp, manifest, run, stage, diff shown, yes, land ($q_dir $q_man $q_run $q_stage $q_show $q_yes $q_land)"
fi
for f in init.md issue.md plan.md close.md qc.md; do
    grep -qF -- "$f" <<<"$spec_step" || fail "step 4a does not rule out $f"
done
must_contain 'the Non-goal says what codeo controls, agy'\''s input' 'and never hands agy an implementation file:'
must_lack 'the Non-goal does not claim agy cannot see an implementation file' 'or see an implementation file'
grep -qF -- '<!-- rule: implement-12 -->' "$skill" || fail "marker implement-12 is missing"
grep -qF -- '<!-- rule: implement-13 -->' "$skill" || fail "marker implement-13 is missing"

# Step 3: a `— base moved` round from /codeo:close.
must_contain 'step 3 names a base-moved round' '`— base moved`'
must_contain 'the base changed files QC graded' 'the base changed files QC graded'
must_contain 'step 2a brought the base in' 'step 2a merged it'
must_contain 'each named file is re-checked against the plan' 're-check each named file against the plan'
must_contain 'the check is recorded in the round outcome' 'record the check in this round'\''s outcome'
must_contain '(no code change may be needed)' 'no code change may be needed'
must_precede 'the re-check comes before the hand-off to qc' 're-check each named file against the plan' 'then `/codeo:qc`'
must_contain 'the Reads line names the base-moved round' 'the latest review round in `close.md` — which may be `— base moved`'

must_contain "the Outcome line qc reads" 'Deployed revision:'
must_contain "the revision is a bare line" 'Write `Deployed revision: <x>` as a bare line under'
must_contain "the subagent model read" "config.sh\" get '.models.subagent // \"sonnet\"'"
# Word-bounded: environment.hooks.deployed is qc's hook, not this one.
grep -qE 'hooks\.deploy([^A-Za-z]|$)' "$skill" || fail "the deploy hook — no [hooks.deploy] (hooks.deployed does not count)"
must_contain "the lease marker" 'Needs lease:'

# Escalation is only ever named to be ruled out.
while IFS= read -r line; do
    grep -qiE 'never escalat|no escalat|never an escalation' <<<"$line" ||
        fail "escalation named without a negation — [$line]"
done < <(grep -i 'escalat' "$skill" || true)

must_contain "a queued take records a wait" 'lease wait'
must_contain "a turn refusal is watched by its time" 'until <time>'
must_contain "the redeploy check reads deploy=true" 'deploy=true'
must_contain "the redeploy check reads deploy=false" 'deploy=false'
must_contain "the scope script never overrules the diff" 'never overrules the diff'
must_contain "no suites means no build command" 'there is no build command'
must_contain "no environment means none of it applies" 'nothing in the rest of this part'
must_contain "the redeploy check runs in every round" 'the first included'
must_contain "the deploy precedes the lease task" 'before dispatching the task that needed it'
must_contain "other take refusals stop without a wait" '**Anything else**'
must_contain "no suites means no deploy= line" 'no `deploy=` line at all'
must_contain "a failing scope.sh is retried after a fetch" 'A non-zero exit from the script'
must_contain "the deployed revision is committed at once" 'deployed <revision as printed, or its short SHA>'
must_contain "the redeploy check prefers the newer Where-this-stands line" 'the one under `## Where this stands` when there is one'
must_contain "the pipeline status is read in the same command" 'echo "deploy-exit=${PIPESTATUS[0]}"'
must_contain "its own dossier commits do not re-trigger the check" "other than this skill's own dossier"

must_contain "an empty revision is HEAD after the hook" 'after the hook and the clean-tree check'
must_contain "a missing deploy hook stops before the take" 'with nothing taken'
must_contain "an unresolvable revision is a take and deploy" 'the lease and deploy as above'
must_contain "the redeploy check is the last thing before step 8" 'the last thing before step 8'
must_contain "the build comes before the redeploy check" 'redeploy check comes after this build'
if grep -qF 'before the hook ran' "$skill"; then
    fail "an empty revision still reads the HEAD from before the hook"
fi

# $1 case, $2 fixed string, $3 fixed string that must follow within three lines.
must_follow() {
    grep -F -A3 -- "$2" "$skill" | grep -F -- "$3" >/dev/null || fail "$1 — no [$3] within three lines of [$2]"
}
must_follow "a hook refusal records no wait" 'hook exited' 'no wait'
must_contain "a first take's hook refusal removes the lease again and runs revoke" 'the lease was published, then removed again, and `revoke` ran'
must_contain "a holder's re-take hook failure leaves the lease unchanged" '#<N> still holds <resource> — the lease is unchanged'
must_contain "a holder's re-take hook failure releases and steals nothing" 'nothing is released or stolen'
must_contain "the other-checkout refusal tail is reported, not run" 'Its recorded owner can take it over with: intake.sh lease steal <resource> <N> "<reason>"'
must_lack "a hook refusal no longer says nothing was published" 'nothing was published'
must_contain "a take refused for another checkout's holder is reported and stops" 'held by another checkout'
must_contain "a steal is run only on the engineer's words, which become the reason" 'only when the engineer says so in so many words, with their words as the reason'
must_follow "a dirty tree after the deploy is never committed" 'git status --porcelain' 'never commit'

# The comparison revision is this skill's own; no other skill's dossier format is assumed.
if grep -qF 'environment block' "$skill"; then
    fail "the skill reads another skill's environment block — $(grep -nF 'environment block' "$skill" | head -1)"
fi

# The lease is /codeo:qc's to release, never this skill's.
if grep -qF 'lease release' "$skill"; then
    fail "the skill releases a lease — $(grep -nF 'lease release' "$skill" | head -1)"
fi

# A missing lease marker and a missing deploy hook are both plan gaps.
count=$(grep -o 'plan gap' "$skill" | wc -l || true)
((count >= 2)) || fail "'plan gap' appears $count time(s), want at least 2"

# Task 2's placeholder for these steps is gone.
if grep -qF 'added by the next task' "$skill"; then
    fail "the steps 5-9 placeholder is still in the skill"
fi

# The home-only guard refuses /codeo:issue in an issue container: the caller records the finding instead.
must_contain 'a refused call is recorded in the dossier' "record the finding in this skill's own dossier"
must_contain 'the refused finding is a Notes line' 'as a line under `## Notes`'
must_contain 'the Notes line carries no issue number' 'carries no issue number'
must_contain 'a refused call is filed where the role check allows' 'in the checkout the project'\''s role check allows'
must_lack 'no home-container claim in generic text' 'in the home container'
must_lack 'no issue-container claim in generic text' 'issue container'

# The overlap step stops until it is answered before it says what a non-zero exit means, as in qc.
must_precede 'the overlap stop sentence comes first' 'The step stops until it is answered' 'A non-zero exit, with or without an'
must_precede 'the overlap skipping sentence comes after the stop sentence' 'The step stops until it is answered' 'An `overlap: skipping #<M>'\''s changed paths` warning'

# Step 0 verifies ownership (implement-11).
must_contain 'implement step 0 runs verify' 'lock.sh" verify'
must_contain 'implement verify carries its rule marker' '<!-- rule: implement-11 -->'
must_contain 'implement a refused verify prints its line and stops' 'print its one line and stop — nothing else is'
must_contain 'implement the override is named' '--override "<the engineer'\''s exact words>"'
must_contain 'implement the override is never inferred' 'never inferred'
must_contain 'implement verify exit 3 asks about the live session' 'On exit 3 print its line and ask the engineer whether to carry on alongside that live session'
must_contain 'implement confirm-live only on the engineer'\''s words' '--confirm-live "<the engineer'\''s exact words>"'

must_contain 'implement skill names where a hosted session records the override its lease verbs need' 'In a hosted web session the lease verbs are refused until the override recorded at step 0 (lock.sh verify --override) is in init.md.'

# Step 6a (#750): fast mechanical pre-flight before step 8, preserving implement-09.
must_contain 'implement step 6a runs dossier-check.sh' 'scripts/dossier-check.sh" ".codeo/<N>"'
must_contain 'implement step 6a runs overlap.sh --outside' 'scripts/overlap.sh" --outside <N>'
must_contain 'implement step 6a checks container templates conditionally' 'scripts/containers.sh" --check'
must_contain 'implement step 6a preserves implement-09' 'implement-09` still holds'
must_precede 'implement step 6a sits after build and before step 8' '6. **Confirm it builds' '6a. **Run the fast mechanical pre-flight'
must_precede 'implement step 6a sits before step 8 Outcome' '6a. **Run the fast mechanical pre-flight' '8. **Write `implement.md`'

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
