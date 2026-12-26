#!/usr/bin/env bash
# Checks that skills/plan/SKILL.md carries the wording the dossier checker depends on: the round a
# send-back from /codeo:qc adds to plan.md, its date line, the send-back parenthesis naming the qc
# round it answers, and the single footprint block it keeps.
#
#   plan-skill.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# PLAN_SKILL points the checks at another copy (an older revision, to see a case fail).
skill=${PLAN_SKILL:-"$plugin_root/skills/plan/SKILL.md"}

failures=0
fail() {
    echo "FAIL: $1"
    failures=$((failures + 1))
}

# $1 case, $2 fixed string the skill must contain.
must_contain() { grep -qF -- "$2" "$skill" || fail "$1 — no [$2]"; }

# $1 case, $2 fixed string the skill must not contain.
must_lack() { ! grep -qF -- "$2" "$skill" || fail "$1 — still has [$2]"; }

# $1 case, $2 and $3 fixed strings: $3 must first occur after $2's first occurrence (byte offsets).
must_order() {
    local a b
    a=$(grep -boF -- "$2" "$skill" | head -n1 | cut -d: -f1 || true)
    b=$(grep -boF -- "$3" "$skill" | head -n1 | cut -d: -f1 || true)
    [[ -n $a && -n $b ]] || { fail "$1 — missing [$2] or [$3]"; return; }
    ((b > a)) || fail "$1 — [$3] does not come after [$2]"
}

# Step 10: the dossier forms docs/dossier.md documents and the dossier checker reads.
must_contain 'a second pass'\''s Outcome is not pending' 'On a pass after a send-back, `## Outcome` is not pending: it holds the earlier rounds, which'
must_contain 'pending means no new round yet' '"pending" in sub-steps 1-3 means no new round is written yet'
must_lack 'step 10 does not repeat that the draft goes under Notes' 'footprint goes under `## Notes` again all the same'
must_contain 'step 8 keeps the no-known-language case' 'Where none is known, the script cannot be neutral'
must_contain 'a qc send-back keeps the earlier rounds' 'After a send-back from `/codeo:qc`, the earlier rounds stay as they were written: this'
must_contain 'the round names the qc round on the next line' 'with the date as its first line and, on the next line, `(send-back from qc.md round <k>)`'
must_contain 'the new footprint replaces the old' 'naming the `qc.md` round it answers. The new `### Footprint` replaces the earlier round'\''s:'
must_contain 'a send-back pass removes the earlier block first' 'On a pass after a send-back, sub-step 1 removes the earlier round'\''s `### Footprint` block and puts the draft under `## Notes`'
must_contain 'the one sanctioned edit of an answered round' 'That removal is the one edit an answered round ever takes'
must_contain 'a block written after a send-back covers the branch' 'A block written after a send-back covers the branch, not only this round'
must_contain 'the outside check adds every path to files' 'run `overlap.sh --outside <N>` and add every path it prints to `files:` before committing it'
must_order 'the outside check runs before the pair check' 'run `overlap.sh --outside <N>` and add every path it prints to `files:` before committing it' 'Only now run'
must_contain 'the send-back paragraph has its heading' '**After a send-back, make the draft cover the branch.**'
must_lack 'sub-step 4 no longer removes the block' 'moving it out of `## Notes` to end the new round removes the old block'
must_lack 'the outside check no longer waits on the removal' 'once the earlier block is gone'
# Nothing in the send-back paragraph may need `## Outcome` to be written and pending at once.
paragraph=$(awk '/\*\*After a send-back, make the draft cover the branch\.\*\*/ {on=1} on && /^[[:space:]]*$/ {exit} on' "$skill")
[[ -n $paragraph ]] || fail 'the send-back paragraph is empty or missing'
[[ $paragraph != *'`## Outcome` still pending'* ]] || fail 'the send-back paragraph still says `## Outcome` still pending'
grep -qF -- 'stop, `## Outcome` still pending. Re-invoked' "$skill" || fail 'sub-step 2 lost its pending `## Outcome`'
must_lack 'the stale re-run is gone from sub-step 4' 'run `overlap.sh <N>` again if you added any'
must_contain 'the host-run rule has its heading' '**Mark the tasks the engineer runs on their own host.**'
must_contain 'a host-run task opens with the Runs on line' "Runs on: the engineer's host"
must_contain 'a host-run command is neutral' 'no shell variable or substitution'
must_contain 'a command that cannot be neutral is labelled with its shell' '`Shell: <name>`'
must_contain 'the shell is asked as a numbered question' 'a numbered question in plan.md'
must_contain 'a local lock needs no shell question except on Windows' 'any platform but Windows'
must_contain 'local on Windows is a host task' 'is `local` on Windows'
must_lack 'the host rule is not tied to the checkout' 'runs outside this'
must_contain 'a neutral command excludes single-quoted arguments' 'single-quoted arguments'
must_contain 'a neutral command has no glob' 'no glob'
must_contain 'a neutral command has no tilde' 'no `~`'
must_contain 'a neutral command has no relative script path' 'no `./script`'
must_order 'the shell is asked before the command is labelled' 'asks which shell they use' 'labels the command `Shell: <name>`'
must_lack 'the label is not applied where no shell is known' 'the task is labelled `Shell: <name>` and asked like'
must_contain 'a host task is marked with a Runs on line' 'is marked with a line'
must_contain 'a lease task carries a Needs lease line' 'carries a line `Needs lease:'
must_contain 'a script is in a language the host is known to have' "in a language the engineer's host is known to have"
must_contain 'a host task on the environment carries both markers' 'carries both markers, each on its own line'
must_contain 'step 8 lists sequenced as the fourth key, none when no overlap question was raised' 'is the fourth key and reads `none` when no overlap question was raised'
must_contain 'step 8 says a footprint without the key fails' 'fails a footprint that lacks any of the four'
must_contain 'step 10 keeps sequenced none only when no overlap question was raised' 'stays `none` only when no overlap question was raised'

dossier="$plugin_root/docs/dossier.md"
grep -qF -- 'only when an overlap question was answered that way' "$dossier" &&
    fail 'docs/dossier.md still says sequenced is written only when something was sequenced'
grep -qF -- '`sequenced` — one clause per answered overlap question' "$dossier" &&
    grep -qF -- '`none` only when no overlap question was raised' "$dossier" ||
    fail 'docs/dossier.md does not say sequenced holds one clause per answered question, none only when none was raised'

# The home-only guard refuses /codeo:issue in an issue container: the caller records the finding instead.
must_contain 'a refused call is recorded in the dossier' "record the finding in this skill's own dossier"
must_contain 'the refused finding is a Notes line' 'as a line under `## Notes`'
must_contain 'the Notes line carries no issue number' 'carries no issue number'
must_contain 'a refused call is filed where the role check allows' 'in the checkout the project'\''s role check allows'
must_lack 'no home-container claim in generic text' 'in the home container'
must_lack 'no issue-container claim in generic text' 'issue container'
! grep -qF -- 'issue container' "$plugin_root/docs/handoff.md" || fail 'handoff.md — still has [issue container]'

# Step 0 verifies ownership (plan-10).
must_contain 'plan step 0 runs verify' 'lock.sh" verify'
must_contain 'plan verify carries its rule marker' '<!-- rule: plan-10 -->'
must_contain 'plan a refused verify prints its line and stops' 'print its one line and stop — nothing else is'
must_contain 'plan the override is named' '--override "<the engineer'\''s exact words>"'
must_contain 'plan the override is never inferred' 'never inferred'
must_contain 'plan verify exit 3 asks about the live session' 'On exit 3 print its line and ask the engineer whether to carry on alongside that live session'
must_contain 'plan confirm-live only on the engineer'\''s words' '--confirm-live "<the engineer'\''s exact words>"'

# The skill lease suffix and the recorded overlap decision (plan-11).
must_contain 'plan derives the suffix from the first wildcard' 'the path segment the first wildcard'
must_contain 'plan gives the skill suffix example' '`skills/close/SKILL.md` under `skills/**`'
must_contain 'plan gives the test suffix example' '`tests/close-skill.test.sh` under `tests/*-skill.test.sh`'
must_contain 'plan lists a file matching several globs once per glob' 'a file matching several globs gives several entries'
must_contain 'plan lists a resource under exclusive, not left to judgment' 'listed under `exclusive:`, never left to judgment'
must_contain 'plan-11 carries its rule marker' '<!-- rule: plan-11 -->'
must_contain 'plan writes sequence-after to sequenced' '`after #M — <why> (Q<k>)`'
must_contain 'plan writes proceed-and-coordinate to sequenced' '`beside #M — <what overlaps> (Q<k>)`'
must_contain 'plan writes re-scope to sequenced' '`rescoped — <what was dropped> because of #M (Q<k>)`'
must_contain 'plan writes a lock to sequenced' '`locked — <resource> behind #M (Q<k>)`'
for clause in 'rescoped — <what was dropped> because of #M (Q<k>)' 'locked — <resource> behind #M (Q<k>)' 'after #M — <why> (Q<k>)' 'beside #M — <what overlaps> (Q<k>)'; do
    grep -qF -- "$clause" "$dossier" || fail "docs/dossier.md sequenced bullet lacks [$clause]"
done
must_contain 'plan writes none when nothing was raised' '`none` when no overlap was raised'
must_contain 'plan records the answer before the commit' 'written to the footprint'\''s `sequenced:` line before the footprint is committed'
must_order 'the sequenced rule sits before the footprint commit' '<!-- rule: plan-11 -->' 'Commit it alone, staged by name'
must_contain 'plan step 10 takes the lease' 'lease take <resource> <N>'
must_contain 'plan a lease refusal names the holder' 'refusal names the holder'
must_contain 'plan records the wait' 'lease wait <resource> <N>'
must_contain 'locked is written for any exclusive overlap question, lease free or waited for' 'for any exclusive'
must_contain 'locked is written with the answer, before the commit' 'whether the lease is taken at once or waited for'

# Round 3: several sequenced clauses, and a suffix that names no lease.
grep -qF -- 'separated by `; `' "$skill" || fail 'plan skill does not separate several sequenced clauses by "; "'
grep -qF -- 'separated by `; `' "$dossier" || fail 'docs/dossier.md does not separate several sequenced clauses by "; "'
must_contain 'a path with no wildcard segment names no lease' 'names no lease and is not listed under `exclusive:`'

# The agy review (rule plan-12).
must_contain 'plan-12 marker' '<!-- rule: plan-12 -->'
must_contain 'Claude drafts as before' 'Claude drafts as before'
must_contain 'the agy review is advisory' 'advisory'
must_contain 'agy never files or approves' 'never edits a draft, files an issue or approves anything'
must_contain 'the helper copy carries no dossier header' '# Issue #<N> — <step>'
must_contain 'a failed agy asks to sign in and retry' 'sign in now and retry'
must_contain 'every retry runs manifest again' 'Every *retry*, whatever the cause, starts over: run `manifest` again'
must_contain 'sign-in is from a terminal' 'run `agy` once in a terminal'
must_lack 'no session sign-in route' '! agy'
must_contain 'a failed agy can be gone without' 'go on without agy'
must_contain 'the dossier records the cause' 'agy not run: <cause>'
must_contain 'exit 2 and exit 1 offer no retry' 'a retry cannot fix a bad setting'
must_contain 'an ambiguous cue is asked about' 'ask which'
must_contain 'and claude means the same as agy here' 'mean the same here'
must_contain 'plan findings sit beside the draft at the gate' 'shown beside the draft at the approval gate'
must_contain 'plan findings are recorded under Notes' '### agy review — <date>'
must_contain 'plan runs agy only through the helper' 'scripts/review.sh" run plan'
must_contain 'plan runs the manifest first' 'scripts/review.sh" manifest plan'
must_contain 'the manifest never calls agy' 'never calls agy'
must_contain 'a repository copy needs an explicit yes' 'wait for an explicit yes'
must_contain 'the run goes to the background' 'run it in the background (Bash `run_in_background`)'
must_contain 'a run without a status is timed out' 'is treated as `timed out`: the same choices as exit 12'
must_contain 'a run waits for the completion notice' 'wait for the completion notice (never poll or sleep)'
must_contain 'without repoContext the run follows the telling' 'otherwise tell the engineer what is sent and run'
must_contain 'a retry runs manifest again' 'tell the engineer which files and how many bytes are sent, ask for the explicit yes again'
must_contain 'a declined send goes on without agy' 'declines the send, *go on without agy*: nothing is sent'
must_contain 'plan-12 names which draft is sent' 'the `<slug>-draft.md` reference document when the output is one'
must_contain 'the declined send is recorded' 'records `agy declined by the engineer`'

must_contain 'plan findings go to plan.md Notes' "\`plan.md\`'s \`## Notes\`"
must_contain 'criteria come from the issue body, never issue.md' 'from the GitHub issue body, never from `issue.md`'
must_contain 'the fetch command is named' 'gh api repos/<owner>/<name>/issues/<N> --jq .body'

must_contain 'plan skill names where a hosted session records the override its lease verbs need' 'In a hosted web session the lease verbs are refused until the override recorded at step 0 (lock.sh verify --override) is in init.md.'

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
