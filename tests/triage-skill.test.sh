#!/usr/bin/env bash
# Checks that skills/triage/SKILL.md carries the wording that matches /codeo:issue filing each new
# issue into the board's Backlog: triage does not treat Backlog as a decision and does not move a
# card that is already there.
#
#   triage-skill.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# TRIAGE_SKILL points the checks at another copy (an older revision, to see a case fail).
skill=${TRIAGE_SKILL:-"$plugin_root/skills/triage/SKILL.md"}

failures=0
fail() {
    echo "FAIL: $1"
    failures=$((failures + 1))
}

# $1 case, $2 fixed string the skill must contain.
must_contain() { grep -qF -- "$2" "$skill" || fail "$1 — no [$2]"; }

# $1 case, $2 fixed string the skill must lack.
must_lack() { ! grep -qF -- "$2" "$skill" || fail "$1 — still has [$2]"; }

must_contain "says who writes Backlog" 'a new issue is already in the Backlog when it reaches this skill'
must_contain "Backlog is not a decision" 'Being in the Backlog is not a decision'
must_contain "a no after filing is a backlog decision" 'a no is a *leave in the backlog*'
must_contain "a card already in Backlog is not moved" 'make no `board.sh set` call'
must_contain "the read decides" 'when it prints the Backlog status'
must_contain "the hand-off bounds the write" 'only when the card is not already in the Backlog'
must_contain "no board, no call" 'no card move, no `board.sh` call'
must_contain "one fingerprint whichever source finds it" 'has one fingerprint, `issue:<N>`, whichever source finds it'
must_contain "the pull-request state is read by step 1's branch bullet" 'the state step 1'\''s branch bullet read with `pr list-for-branch`'
must_lack "no step 2 pull-request lookup" 'the state step 2 read'
must_contain "intake fingerprints are for drafts" 'is only for a `new-<slug>.<login>/` draft'
must_contain "the intake dossier is not a second item" 'the same item the next bullet finds'
must_contain "a backlog decision is dropped at step 2" 'left-in-the-backlog items are not shown again'
must_contain "leave in the backlog records, and moves only when needed" 'records the decision, and moves the card only for an issue that is not there yet'
must_contain "no move quotes the status line" 'the `status` line when no move was made'
must_contain "the question says when the card moves" 'the card moves to Backlog when it is not already there'
must_contain "reads the threshold" '.triage.parkedDays // 7'
must_contain "more than the threshold is parked" 'more than the threshold'
must_contain "quotes the date and the threshold" 'quote its `touched:` line and the threshold'
must_contain "parked fingerprint" '`parked:<N>:<touched date>`'
must_contain "board fingerprint" '`board:<N>:<Status found>`'
must_contain "working dossier expects In progress" '| dossier at `.codeo/<N>/`, no live stash or abandon | In progress (`board.statuses.inProgress`) |'
must_contain "stash read from waits" 'a `waits:` value that starts `resume — `'
must_contain "within the threshold and assigned" 'within the threshold and assigned'
must_contain "resume moves the card only for a stash" 'only for a workflow whose `waits:` starts `resume — `'
must_contain "unassigned fingerprint is listed" '`unassigned:<N>`, `board:<N>:<Status found>`'
must_contain "unassigned fingerprint carries no date" 'is `unassigned:<N>`, which carries no date'
must_contain "an unassigned dismissal holds across pushes" 'a dismissal of it holds across pushes'
must_contain "both reasons, one question" 'carries both fingerprints in its one question'
must_contain "a live abandon expects Backlog or Ready" '| dossier at `.codeo/<N>/`, abandon live | Backlog (`board.statuses.backlog`), or Ready (`board.statuses.ready`) |'
must_contain "ready is not a mismatch for a live abandon" 'Ready is not a mismatch for a live abandon'
must_contain "quiet resume names what waits shows" 'names what its `waits:` line shows'
must_contain "resume for an engineer wait" '`engineer — …` names the dossier files and question numbers to answer'
must_contain "resume for an archived dossier says what the state is" '`review — dossier archived` means the dossier is archived and its archive is not on the base branch yet'
must_contain "resume with a pull request names it" 'names that pull request to review'
must_contain "resume with none names close" 'with none, or one closed unmerged, it'
if grep -qF -- 'names the pull request awaiting review' "$skill"; then
    fail "resume must not claim a pull request is always awaiting review"
fi
must_contain "resume on an unassigned workflow stops nothing" 'Answering *resume* names the step and stops nothing'
grep -qF -- 'Answering *resume* names the step and stops nothing' "$plugin_root/docs/skills.md" ||
    fail "docs/skills.md does not say resume on an unassigned workflow stops nothing"
must_contain "resume for nothing known" '`nothing known` names the checkout and quotes the `step:` line'
must_contain "each fingerprint records the answer" 'recorded against every fingerprint the question carries'
must_contain "a failed board read is not a mismatch" 'a failed `board.sh status` read is never a mismatch'
must_contain "mismatch names, never runs" 'a board mismatch: *fix it* (the `board.sh set <N> <status>` command, named, never run'
must_contain "unavailable is not a mismatch" '`unavailable` is never a mismatch'
must_contain "an unreadable origin is reported once and skipped" 'When `inflight.sh` exits non-zero, report its one `inflight:` line once under the run'"'"'s `## Notes`, skip the in-flight classification and carry on'
must_contain "signal branches are not parked work" 'codeo-live/'
must_contain "claim branches are not parked work" 'codeo-claim/'

must_contain "step 0 asks run-file for the caller's run" 'intake.sh" run-file triage'
must_contain "run files carry the login" '<YYYY-MM-DD>.<login>.md'
must_contain "step 0 resumes only the caller's own run" "resumes only the caller's own"
must_lack "no same-day -2 sentence" 'adds `-2`'
must_contain "the commit pushes only the caller's run files and the ledger" "pushes only the caller's own run files and the ledger"
must_contain "a weak decision never replaces a firm one" 'a weak decision (`deferred`, `fix named`) never replaces a firm one'
must_contain "a run is open while it has a question and no written outcome" 'has a question and no written outcome'
must_contain "an answered run resumes from any day" 'An answered run resumes, from any day'
must_contain "the fingerprint names a draft with its owner" 'is only for a `new-<slug>.<login>/` draft.'
must_contain "the intake branch draft is named with its owner" 'On `codeo/intake`: a `new-<slug>.<login>/` directory is a draft never filed'
must_lack "no bare new-<slug>/ draft in the collect step" 'a `new-<slug>/` directory is a draft never filed'
must_lack "no bare new-<slug>/ draft in the fingerprint rule" 'is only for a `new-<slug>/` draft'

must_contain "step 4 creates the run file with a pending outcome" 'its `## Outcome` set to `_Pending — written at the hand-off._`'
must_contain "interim notes go under Notes" 'Every note taken before step 6 goes under the run'"'"'s `## Notes`'
must_contain "step 6 writes the real outcome" 'write the run'"'"'s `## Outcome`, replacing the placeholder'
must_contain "within the threshold is noted under Notes" 'listed under the run'"'"'s `## Notes` with its `touched:` and `waits:` lines and not asked about'
must_lack "no board-comparison note in Outcome" 'in the run'"'"'s `## Outcome` that the board comparison was unavailable'
must_lack "no interim quote in Outcome" 'quoting in the run'"'"'s `## Outcome` the line the script printed'
must_lack "no live-unknown note in Outcome" 'say so in the run'"'"'s `## Outcome`'
must_lack "no skipped-review note in Outcome" 'from a local checkout for this source" in its `## Outcome`'
must_lack "no still-resumes wording" 'An answered run still resumes'

must_contain "mark Ready is conditional on the classified status" 'board.sh" set <N> ready --from "<status>"'
must_contain "leave in backlog is conditional on the classified status" 'board.sh" set <N> backlog --from "<status>"'
must_contain "resume is conditional on the classified status" 'set <N> ready --from "<status>"` — the stash already set it'
must_lack "no unquoted --from <status>" '--from <status>'
must_contain "one shared re-check before a card move" 'Before any card move, re-check that the issue is not started'
must_contain "the re-check reads inflight.sh --tsv" 'scripts/inflight.sh" --tsv'
must_contain "the re-check reads the issue's assignees" 'scripts/github.sh" issue view <N>'
must_contain "a started issue's move is skipped" 'board: skipped — #<N> is started'
must_contain "an unreadable origin does not move the card" 'do not move the card'
must_contain "the mark Ready item refers to the re-check" '**Mark Ready** → after the re-check above'
must_lack "the mark Ready item has no Resume exception" "**Mark Ready** → after the re-check above (its *Resume*"
must_contain "the backlog item refers to the re-check" 'run the re-check above, then `bash'
must_contain "the resume item refers to the re-check's Resume exception" 'after the re-check above (its *Resume* exception: the in-flight row is the item itself), `bash'
must_contain "the re-check exempts the Resume move from the in-flight skip" 'for the *Resume* move the in-flight row is the item itself and is not a reason to skip'
must_contain "resume checks that inflight.sh exits 0" 'Resume checks instead that `inflight.sh --tsv` exits 0'
must_contain "resume checks that the issue has no assignee" 'shows no assignee'
must_contain "a refused move names exit 4" 'exits 4'
must_contain "a refused move is skipped, not failed" 'board: skipped — #<N> is <current>'

# The agy review (rule triage-11).
must_contain 'triage-11 marker' '<!-- rule: triage-11 -->'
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
must_contain 'triage findings are a line under each affected question' 'a line `agy: …` under each affected question'
must_contain 'triage runs agy only through the helper' 'scripts/review.sh" run triage'

# The review-threads query keeps its full closing sequence.
must_contain 'the review-threads query is closed' 'comments(first:1){nodes{databaseId url path body}}}}}}}}'"'"
# What triage sends to agy.
must_contain 'items carry only a one-line title and a short neutral quote' 'ONLY its one-line title and a short neutral quote'
must_contain 'no implement.md prose goes to agy' 'never paste implement.md prose'
must_contain 'no Outcome or Notes text goes to agy' "a dossier's \`## Outcome\` or \`## Notes\` text"
must_contain 'no logins, branch names or lease lines go to agy' 'assignee logins, branch names of other workflows or lease lines'
must_contain 'an item that cannot be quoted neutrally is left out' 'is left out of the file'
must_contain 'the quotes are from the dossiers and never a whole dossier file' 'a quote taken from the dossiers and never a whole dossier file'
must_contain 'the open issues titles are inside items.md' '`items.md` ends with a `## Open issues` list, one title per line and titles only'
must_lack 'the titles are not a separate thing to write' 'write `items.md`, and the titles of the open issues'
must_contain 'the engineer is told and may object' 'bytes will be sent and, if they object, skip agy (*go on without agy*)'
must_lack 'the pause before the call is not overstated' 'before the call and can answer *go on without agy*'
must_contain 'the failure is recorded under the run Notes' "under the run's \`## Notes\`"
must_contain 'step 4 writes the agy lines into the run file' 'Step 4 writes the `agy:` lines into the run file'
must_lack 'the redundant not-written-until clause is gone' 'are not written until step 4'
must_contain 'triage runs the manifest first' 'scripts/review.sh" manifest triage'
must_contain 'the manifest never calls agy' 'never calls agy'
must_contain 'a repository copy needs an explicit yes' 'wait for an explicit yes'
must_contain 'the run goes to the background' 'run it in the background (Bash `run_in_background`)'
must_contain 'a run without a status is timed out' 'is treated as `timed out`: the same choices as exit 12'
must_contain 'a run waits for the completion notice' 'wait for the completion notice (never poll or sleep)'
must_contain 'without repoContext the run follows the telling' 'otherwise tell the engineer what is sent and run'
must_contain 'a retry runs manifest again' 'tell the engineer which files and how many bytes are sent, ask for the explicit yes again'
must_contain 'a declined send goes on without agy' 'declines the send, *go on without agy*: nothing is sent'
must_contain 'the engine cue points at step 3' 'The mechanics are in step 3.'
must_lack 'the engine cue no longer points at step 4' 'The mechanics are in step 4.'
must_contain 'the declined send is recorded' 'records `agy declined by the engineer`'

# Token consumption (#377): only dossiers not yet scanned are read; issue listings are compact.
must_contain 'step 1.1 lists the unscanned dossiers' 'scripts/triage-scan.sh" list'
must_contain 'only the listed dossiers are read' 'read only those'
must_contain 'nothing new reads no dossier and says so in Notes' 'no dossier is read and `## Notes` says so'
must_contain 'the scan rows merge like any other row' 'merged into the ledger like any other row'
must_contain 'the scan fingerprint is named' '`scan:<N>`'
must_contain 'open issues come from the compact list' 'scripts/github.sh" issue list`'
must_contain 'the list is filtered locally to open' 'filtered to `state == "open"`'
must_contain 'the list is fetched once and reused at step 3' 'fetch it once; step 3 reuses it'
must_contain 'the duplicate check reads titles first' 'against the titles from the one `issue list` call'
must_contain 'candidates are searched' 'issue search "<key words>"'
must_contain 'candidates are viewed' 'issue view <N>'
must_contain 'only inspected candidates are read in full' 'only the candidates inspected are read in full'
must_lack 'the old full listing call is gone' 'issue list''-all'
must_contain 'step 6 settles named dossiers' 'scripts/triage-scan.sh" settle <N>'
must_lack 'the old rows call is gone' 'triage-scan.sh" rows <N>'
must_contain 'the scan row needs every item decided' 'once every item from it has a firm decision'
must_contain 'a deferred dossier is read again' 'a dossier with a deferred or fix-named item has none and is read again next run'
must_contain 'step 1.1 notes the dossiers read' '`Dossiers read: <N> (<fingerprint>, <fingerprint>) …`'
must_contain 'a dossier without items is written empty' 'a dossier with no items is written `<N> ()`'
must_contain 'step 6 works from the noted line' 'never from a second `list`'
must_contain 'an empty run still reaches step 6' 'goes straight to step 6 to record the dossiers it read'
must_lack 'the empty run no longer writes only its log' 'writes only its `## Log` line'
must_contain 'step 6 withholds an undecided dossier' 'prints no row for a dossier that still has a deferred or fix-named item'
must_contain 'settle gets only fully decided dossiers' 'whose every item has a recorded firm decision in the ledger'
must_contain 'an unrecorded item keeps its dossier out' 'left unrecorded at step 5 (a board failure, an exit 4) or deferred stays out of the call'
must_contain 'dossier items carry qc or implement fingerprints' '`qc:<N>:<slug>` (an item from `qc.md`)'
must_contain 'promise lines use the implement fingerprint' '`implement:<N>:<slug>` (an item from `implement.md`, `plan.md` or any other dossier file)'
must_contain 'step 6 checks every listed fingerprint' 'every fingerprint listed beside the number has a firm row in the ledger'
must_contain 'a fingerprint with no row keeps the dossier out' 'A dossier with a fingerprint that has no row at all stays out of the call.'
must_contain 'rows are written before settle' 'Write this run'"'"'s decision rows to the local ledger copy before calling `settle`'
must_contain 'an early settle sees items as open' 'treats every item decided this run as still open'
must_contain 'list wording covers open items' 'with no scan row or with an undecided item'
must_contain 'a nothing-new run lists empty dossiers' 'each listed as `<N> ()`'
must_contain 'an empty read skips settle' 'When the `Dossiers read:` line names no dossier, make no `settle` call'
must_contain 'a cell holds no pipe' 'Write no `|` in an Item or a Decision'
must_contain 'an abandoned run leaves nothing scanned' 'A run abandoned before this step writes no `scan:<N>` row, so the next run reads those dossiers again'

# #620: no-git read/advisory mode for stakeholder / triage users without git push permission.
must_contain 'triage checks git-push permission via authz.sh' 'authz.sh" check git-push'
must_contain 'triage documents no-git read/advisory mode' '**no-git read/advisory mode**'
must_contain 'triage no-git mode skips intake.sh commit' 'never fails on'
must_contain 'triage no-git mode skips ledger write' 'skip writing `.codeo/intake/triage/ledger.md` and `intake.sh commit triage`'

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
