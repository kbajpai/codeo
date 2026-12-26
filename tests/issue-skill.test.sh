#!/usr/bin/env bash
# Checks that skills/issue/SKILL.md carries the wording the dossier forms depend on: the rename
# step rewrites the draft's numberless title to the one every dossier carries, so the dossier
# checker's title check holds for an issue.md the pipeline made.
#
#   issue-skill.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# ISSUE_SKILL points the checks at another copy (an older revision, to see a case fail).
skill=${ISSUE_SKILL:-"$plugin_root/skills/issue/SKILL.md"}

failures=0
fail() {
    echo "FAIL: $1"
    failures=$((failures + 1))
}

# $1 case, $2 fixed string the skill must contain.
must_contain() { grep -qF -- "$2" "$skill" || fail "$1 — no [$2]"; }
must_lack() { ! grep -qF -- "$2" "$skill" || fail "$1 — still has [$2]"; }

# $1 case, $2 file relative to the repository root, $3 fixed string the file must contain.
doc_has() { grep -qF -- "$3" "$plugin_root/$2" || fail "$1 — no [$3] in $2"; }

# $1 case, $2 fixed string, $3 fixed string that must follow within three lines.
must_follow() {
    grep -F -A3 -- "$2" "$skill" | grep -F -- "$3" >/dev/null || fail "$1 — no [$3] within three lines of [$2]"
}

# Step 8: the rename and the title travel in one commit.
must_contain "the rename rewrites the title" 'rewrite its first line to `# Issue #<N> — issue`'
must_follow "the title rewrite is in the rename's commit" 'in the same commit as the rename,' 'rewrite its first line to'

# Step 8: the new issue is filed into the board's Backlog.
must_contain "step 8 files into the Backlog" 'put the new issue in the Backlog'
must_contain "step 8 runs the move" 'board.sh" set <N> backlog'
must_contain "a failed move never fails the filing" 'A failed move never fails the filing'
must_contain "the failure is quoted with its fix" 'quoted with the fix it names'
must_contain "no board, no call" 'With no board, make no `board.sh` call at all'
must_contain "the hand-off names the write" 'its board Status, to Backlog only'
must_contain "the hand-off bounds the write" 'any board Status other than the Backlog'

doc_has "the board bullet says issue files into Backlog" docs/handoff.md 'puts every issue it files in **Backlog**'
doc_has "the transition table has the filing row" docs/handoff.md '| A new issue is filed | `issue` | `backlog` |'
doc_has "the failure sentence names issue's exception" docs/handoff.md 'and `issue`, whose dossier is committed before the card moves'
doc_has "the ownership table gives backlog to issue" docs/handoff.md '`backlog`: `/codeo:issue` at filing'
doc_has "skills.md says issue writes Backlog only" docs/skills.md "Writes the new issue's board Status, to Backlog only"
doc_has "skills.md says a failed move never fails the filing" docs/skills.md 'a failed move is reported and never fails the filing'
doc_has "skills.md says triage finds the card already in Backlog" docs/skills.md 'because `/codeo:issue` writes that Status when it files it'

# F2, F5: the scope sentences name the Backlog write and the success line is reported.
must_contain "the scope sentence names the board write" "and, with a board, puts it in the board's Backlog, and that is all it does"
must_contain "the success line is reported" 'Quote them in the report.'
must_contain 'set prints one line per project' 'one line per project'
must_contain 'the Backlog fix is named' 'board.statuses.backlog'
doc_has "skills.md's scope sentence names the board write" docs/skills.md "puts it in the board's Backlog when the project has a board, and does nothing else"

# #102: the skill proposes, shows and files a priority label when issue.priority is on.
must_contain "step 5 reads the setting" 'config.sh" get '"'"'.issue.priority == true'"'"
must_contain "only the boolean turns it on" 'Only the boolean true turns it on; the text "true" does not, and doctor reads it the same way.'
must_contain "the label pass proposes no priority label" 'With the priority on, propose no `priority:` label here: the priority pass below is the only source of one.'
must_contain "a priority outside the four is asked again" 'If the engineer names a priority other than `blocker`, `high`, `medium` or `low`, say that only those four are accepted and ask again; do not file with a priority that is not one of them.'
must_contain "step 7 files at most one priority label" 'The call carries at most one `priority:` label, the approved one.'
doc_has "skills.md says only the boolean true" docs/skills.md '(only the boolean `true`; the text "true" is off, as for `/codeo:doctor`)'
must_contain "step 5 says what on is" 'prints `true`'
for name in blocker high medium low; do
    must_contain "step 5 names the $name label" "priority: $name"
    doc_has "doctor checks the $name label" scripts/doctor.sh "priority: $name"
done
must_contain "rubric blocker" 'work already in flight cannot continue, or the base branch or a release is broken, until this is fixed'
must_contain "rubric high" 'a defect or gap that affects normal use and has no acceptable workaround, or work a committed piece of work depends on'
must_contain "rubric medium" 'worth doing; there is a workaround, or the effect is limited, and the default when neither `blocker`, `high` nor `low` fits'
must_contain "rubric low" 'polish, cleanup, or a follow-up nobody is waiting on'
must_contain "the reason names the rubric line" 'one-line reason'
must_contain "off means no priority" 'When it prints anything else, or nothing, propose no priority and add no priority label'
must_contain "a caller's priority is ignored" "A priority a calling skill passes along is ignored; the proposal is this skill's, made at the gate"
must_contain "the gate shows the priority" 'the proposed priority and its one-line reason'
must_contain "a change at the gate is honoured" "Changing it at the gate files the issue with the engineer's choice"
must_contain "no priority means asking again" 'the setting makes one required'
must_contain "the label goes in the call" "-f 'labels[]=priority: <name>'"
must_contain "a missing label never fails the filing" 'A missing priority label never fails the filing'
must_contain "the report names the create command" 'github.sh" label create '"'<label>'"
must_contain "the report says no priority label" 'has no priority label'
must_contain "issue-07 text" 'Set a Priority only when `issue.priority` is on and only with the engineer'"'"'s approval at the review gate, as a label; never set `Effort` or any custom field.'
must_contain "issue-07 keeps its comment" '<!-- rule: issue-07 -->'
doc_has "inventory has the new issue-07" docs/skills-inventory.md "Priority only under issue.priority and with the engineer's approval at the gate, as a label; never Effort."
if grep -qF 'Never set Priority or Effort.' "$plugin_root/docs/skills-inventory.md"; then fail "the old issue-07 text is still in the inventory"; fi
if grep -qF 'Do not set `Priority` or `Effort`' "$skill"; then fail "the old issue-07 text is still in the skill"; fi
doc_has "skills.md names the setting" docs/skills.md 'issue.priority'
doc_has "skills.md names a priority label" docs/skills.md 'priority: blocker'
doc_has "the changelog names the setting" CHANGELOG.md 'issue.priority'
doc_has "triage still files through issue" skills/triage/SKILL.md '/codeo:issue'

# #198: the draft directory is the caller's own, named by intake.sh draft-dir.
must_contain "step 3 asks intake.sh for the draft directory" 'intake.sh" draft-dir'
must_contain "the draft directory is owned by a login" 'new-<slug>.<login>'
must_contain "--drop removes only the caller's own draft" '`--drop` removes only the caller'"'"'s own draft'
must_contain "DRAFT is re-derived on every resume" 're-derive `DRAFT` with that command before every'
must_lack "restore takes the draft-dir name" 'restore new-<slug>`'
must_lack "--drop takes the draft-dir name" '--drop new-<slug>`'

# The agy review (rule issue-10).
must_contain 'issue-10 marker' '<!-- rule: issue-10 -->'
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
must_contain 'issue findings sit beside the draft at the gate' 'shown beside the draft at the review gate'
must_contain 'issue findings are recorded in the intake dossier' 'recorded in the intake dossier under `## Notes` as `### agy review — <date>`'
must_contain 'issue runs agy only through the helper' 'scripts/review.sh" run issue'
must_contain 'issue runs the manifest first' 'scripts/review.sh" manifest issue'
must_contain 'the manifest never calls agy' 'never calls agy'
must_contain 'a repository copy needs an explicit yes' 'wait for an explicit yes'
must_contain 'the run goes to the background' 'run it in the background (Bash `run_in_background`)'
must_contain 'a run without a status is timed out' 'is treated as `timed out`: the same choices as exit 12'
must_contain 'a run waits for the completion notice' 'wait for the completion notice (never poll or sleep)'
must_contain 'without repoContext the run follows the telling' 'otherwise tell the engineer what is sent and run'
must_contain 'a retry runs manifest again' 'tell the engineer which files and how many bytes are sent, ask for the explicit yes again'
must_contain 'a declined send goes on without agy' 'declines the send, *go on without agy*: nothing is sent'
must_contain 'the declined send is recorded' 'records `agy declined by the engineer`'

# The start section (rule issue-11).
must_contain 'the start-section point marker' '<!-- point: issue/start-section -->'
must_contain 'issue-11 marker' '<!-- rule: issue-11 -->'
must_contain 'step 6 runs add' 'scripts/issue-start.sh" add'
must_contain 'step 7 runs fill' 'scripts/issue-start.sh" fill <N>'
must_contain 'the number is filled by a PATCH' 'gh api -X PATCH'
must_contain 'a failed edit never fails the filing' 'A failed `fill` or `PATCH` never fails the filing'
must_contain 'the report names the two retry commands' 'the two commands that retry it'
must_follow 'add runs before the engineer approves' 'scripts/issue-start.sh" add' 'approves the section too'
must_follow 'fill runs after the create call' 'After the create call' 'scripts/issue-start.sh" fill <N>'
[[ $(grep -cF -- '-F body=@<body with section>' "$skill") -ge 2 ]] || fail 'both create calls (typed and no-type) file the body with the section'
must_contain 'the PATCH runs only after fill exited 0' 'PATCH runs only after `fill` exited 0'
must_contain 'a failed fill skips the PATCH' 'when `fill` fails the PATCH is not run'
must_contain 'the template comments are not copied' 'comment lines are drafting notes and are not copied into the body'
must_contain 'the report quotes the retry commands filled in' 'with `<N>` and the file paths filled in'
doc_has 'the inventory states issue-11' docs/skills-inventory.md '[issue-11] Every issue the skill files gets the start section from issue-start.sh'

# #620: no-git mode for stakeholder / triage users without git push permission.
must_contain 'checks git-push permission via authz.sh' 'authz.sh" check git-push'
must_contain 'documents no-git mode' '**no-git mode**'
must_contain 'no-git mode skips intake.sh commit' 'never call `intake.sh draft-dir`,'
must_contain 'no-git mode posts collapsed details Q&A comment' '<!-- codeo-intake-qa -->'
must_contain 'no-git mode uses github.sh issue comment' 'github.sh" issue comment <N> <qa-file>'
doc_has 'init adopts collapsed intake Q&A comment' skills/init/SKILL.md '<!-- codeo-intake-qa -->'

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
