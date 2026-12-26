#!/usr/bin/env bash
# Checks that skills/init/SKILL.md carries the wording its dossier depends on: step 7 drafts
# init.md in the shape docs/dossier.md gives, ## Questions included, so dossier-check.sh's
# sections check finds every section in order.
#
#   init-skill.test.sh
#       Exits non-zero and names the failing cases; prints "all cases passed" otherwise.
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

plugin_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# INIT_SKILL points the checks at another copy (an older revision, to see a case fail).
skill=${INIT_SKILL:-"$plugin_root/skills/init/SKILL.md"}

failures=0
fail() {
    echo "FAIL: $1"
    failures=$((failures + 1))
}

# Prints step $1's text: from its "<n>. **" line up to the next step, section heading or comment.
step() {
    awk -v n="$1" '
        $0 ~ "^" n "\\. \\*\\*" { f = 1; print; next }
        f && (/^[0-9]+\. \*\*/ || /^## / || /^<!-- [a-z]/) { exit }
        f { print }' "$skill"
}

# $1 case, $2 step number, $3 fixed string the step must contain.
step_contains() {
    local text
    text=$(step "$2" | tr '\n' ' ' | tr -s ' ')
    [[ -n $text ]] || { fail "$1 — no step $2 in the skill"; return; }
    grep -qF -- "$3" <<<"$text" || fail "$1 — step $2 has no [$3]"
}

# $1 case, $2 step number, $3 fixed string the step must not contain.
step_lacks() {
    local text
    text=$(step "$2" | tr '\n' ' ' | tr -s ' ')
    [[ -n $text ]] || { fail "$1 — no step $2 in the skill"; return; }
    ! grep -qF -- "$3" <<<"$text" || fail "$1 — step $2 still has [$3]"
}

# Step 7: the draft carries every section, in dossier-check's order, Questions included.
step_contains "the draft names the section order" 7 '`## Where this stands`, `## Questions`, `## Outcome`, `## Log`'
step_contains "an empty Questions section says None." 7 '`None.`'
step_contains "Notes is optional" 7 '`## Notes` only when there is something to keep'

# Step 6: a resume is found by its dossier, not by a derived name.
step_contains "step 6 finds the branch by its dossier" 6 'scripts/inflight.sh" --branches'
step_contains "step 6 names the new shape" 6 '<type>/<N>-<slug>'
step_contains "step 6 stops on two branches for one issue" 6 'more than one row'
step_lacks "step 6 no longer says the number is absent" 6 'There is no issue number in it.'
step_contains "either TODO case ends the turn" 11 'Either way, end the turn with the block for the case and do not invoke `/codeo:plan` in this turn; with the lock taken, the block names `/codeo:plan` as the step after the fix:'
# Whole file, not step 3: step() stops at step 3's first rule comment (init-02), so it would pass vacuously.
! grep -qF -- 'restore the title' "$skill" || fail "step 3 no longer says restore the title — the skill still has [restore the title]"

# Task 11 (#197): the claim ref is checked before a name is derived, and the claim call passes the login.
step_contains "step 6 checks the claim ref only when no row exists" 6 'applies only when no row exists for the issue'
step_contains "step 6 asks origin for the claim ref before deriving" 6 'git ls-remote --heads origin refs/heads/codeo-claim/<N>'
step_contains "step 6 stops when origin does not answer" 6 'origin did not answer'
step_contains "step 6 fetches a present claim ref" 6 "git fetch -q origin '+refs/heads/codeo-claim/<N>:refs/remotes/origin/codeo-claim/<N>'"
step_contains "step 6 goes on when the claim was released before the fetch" 6 'A fetch that fails with `couldn'"'"'t find remote ref` means the claim was released after the listing, so there is no claim: go on and derive'
step_contains "step 6 stops on any other claim fetch failure" 6 'Any other failed fetch stops: quote git'"'"'s message.'
step_contains "step 6 goes on when --claimed finds no claim" 6 'exit 3, `has no claim`: there is no claim: go on and derive'
step_contains "step 6 reads the claim" 6 'scripts/claim.sh" --claimed <N> .'
step_contains "step 6 stops on a claimed issue whatever the title is" 6 'whatever the title is now'
step_contains "step 6 passes the login to a resume" 6 'claim.sh" --resume <N> <branch> <scratch> "$seen" <login>'
step_contains "step 9 passes the login to the claim" 9 'claim.sh" <N> <branch> <scratch> <login>'
step_contains "step 9 re-reads the assignees before the push" 9 'scripts/github.sh" issue view <N>'
for n in 6 9; do
    step_contains "step $n re-read compares with step 3's reading" $n "compare it with step 3's reading"
    step_contains "step $n re-read stops only on a new login" $n "only on a login that was not in step 3's reading"
    step_contains "step $n re-read leaves a seen login to step 3" $n "covered by step 3's own stop-or-override decision"
    step_contains "step $n a failed issue view stops" $n 'A failed `issue view` stops the skill'
done
step_contains "step 9 never claims without the ref" 9 'never claim without the ref'
step_contains "step 9 names the hosted-session proxy" 9 'hosted-session proxy'

# Task 6 (#195): init resolves the user strictly and records the owner.
# Whole file: step() would stop at step 3's first rule comment.
grep -qF -- 'scripts/github.sh" user whoami' "$skill" || fail "the skill never runs user whoami"
grep -qF -- 'When `user whoami` exits 1, print its one `codeo:` line and stop' "$skill" || fail "the skill does not stop on whoami's exit 1"

# #197: an unreadable origin or an unverified Ready stops init.
grep -qF -- 'When `inflight.sh` exits non-zero, print its one `inflight:` line and stop: nothing can be said about who has the issue' "$skill" || fail "step 3 does not stop on inflight.sh's exit 1"
grep -qF -- 'When `inflight.sh --branches` exits non-zero, print its one `inflight:` line and stop: nothing can be said about who has the issue' "$skill" || fail "step 6 does not stop on inflight.sh --branches' exit 1"
grep -qF -- 'A board `status` of `unavailable` stops the skill too' "$skill" || fail "init-06 does not stop on unavailable"
grep -qF -- 'and continue only when they say in so many words that it is' "$skill" || fail "init-06 has no engineer confirmation"
grep -qF -- '- <date> — board unavailable: engineer confirmed the card is Ready: "<words>"' "$skill" || fail "init-06 has no Notes line"
grep -qF -- 'unavailable — Ready confirmed by the engineer' "$skill" || fail "no Outcome Board row for a confirmed unavailable"
! grep -qF -- 'continue as if the check passed' "$skill" || fail "init-06 still continues as if the check passed"
! grep -qF -- 'say so and continue' "$skill" || fail "the skill still says [say so and continue]"
! grep -qF -- 'never compared with an assignee' "$skill" || fail "the skill still exempts an unverified login from the assignee comparison"
! grep -qF -- 'skips only the assignee comparison' "$skill" || fail "the skill still says an unverified login skips the assignee comparison"
! grep -qF -- 'no login to' "$skill" "$skill" || fail "the skill still has [no login to]"
! grep -qF -- 'user login' "$skill" || fail "the skill still has [user login]"
grep -qF -- '| Owner | <login> |' "$skill" || fail "the skill names no Owner row"
! grep -qF -- '| Owner |' <(sed -n '/^```markdown/,/^```/p' "$skill") || fail "the Outcome template carries an Owner row — it lives in the header table"
step_contains "step 9 puts the owner in the header table" 9 "the header table, after \`| Branch |\`"
step_contains "the resume passes the whoami login to --resume-line" 6 'whoami` printed'
grep -qF -- '<!-- rule: init-11 -->' "$skill" || fail "marker init-11 is missing"

# Fix round 1 (#195): no Claim line; the exit-3 resume carves out unverified.
! grep -qF -- 'Present only when step 9' "$skill" || fail "the skill still has the Claim line rule [Present only when step 9]"
! grep -qF -- '**Claim.**' "$skill" || fail "the skill still has a Claim line in the outcome"
! grep -qF -- 'trailing **Claim**' "$skill" || fail "the skill still mentions a trailing Claim line"
! grep -qF -- '(not for `unverified`)' "$skill" || fail "step 6 exit 3 still exempts unverified"
! grep -qF -- 'not recorded in `init.md`' "$skill" || fail "the skill still says a failed assignee-add is not recorded"

# Fix round 2 (#195): an unverified login is compared; a failed assignee-add is recorded.
init11=$(sed -n '/<!-- rule: init-11 -->/,/^$/p' "$skill")
grep -qF -- 'unverified' <<<"$init11" || fail "init-11 does not mention unverified"
grep -qF -- 'compared' <<<"$init11" || fail "init-11 does not say the login is compared"
step_contains "step 9 records a failed assignee-add" 9 'assignee-add failed'
step_contains "step 9 records it under Notes" 9 '## Notes'

step_contains "the resume path records a failed assignee-add" 6 'assignee-add failed'

# #207: init informs — it names each lease another issue holds or waits for, and decides nothing.
step_contains "step 3 reads the lease list" 3 'lease list --tsv'
step_contains "step 3 prints the holds line" 3 '`#<M> holds <resource>`'
step_contains "step 3 prints the waits line" 3 '`#<M> waits for <resource>`'
step_contains "step 3 maps held to holds" 3 'for `held`'
step_contains "step 3 maps waiting to waits for" 3 'for `waiting`'
step_contains "step 3 prints nothing when there is none" 3 'and nothing when there is none'
step_contains "step 3 excludes this issue's own rows" 3 'whose issue is not this one'
step_contains "step 3 reports a failed read in one line" 3 'reported in one line and the step carries on'
step_contains "step 3 says the lease read never stops the skill" 3 'never stops the skill, `--approved` or not'
step_contains "step 3 asks nothing and blocks nothing" 3 'asks nothing and blocks nothing'
step_contains "step 3 leaves the overlap to plan" 3 'decided at `/codeo:plan`'
step_contains "step 3 keeps inflight.sh alone as the check" 3 'so `init`'"'"'s check is `inflight.sh` alone'
step_lacks "step 3 no longer reads the footprint exclusive line" 3 'whose `exclusive:` is not `none`'
step_lacks "step 3 no longer takes holds from footprints" 3 '`#<M> holds <resources>`'

# Round 3: a lease read with no resources prints nothing and exits 0, so it is not a failure.
step_lacks 'step 3 lists no resources configured as a failure' 3 'no resources configured'
step_contains 'step 3 keeps origin unreachable as a failure' 3 '(origin unreachable, a non-zero exit)'

# --approved (#217): approval given in advance by `codeo go`, rule init-12.
grep -qF -- '[--approved]' <(grep '^argument-hint:' "$skill") || fail "argument-hint has no [--approved]"
step_contains "step 0 ignores --approved" 0 '--approved'
step_contains "step 2 accepts --approved" 2 '--approved'
step_contains "step 8 names --approved" 8 '--approved'
step_contains "step 8 gate is unchanged" 8 'Nothing below this line runs before it'
step_contains "step 8 proceeds only when nothing is open" 8 'only when nothing in the file is still open and no earlier stop applies'
grep -qF -- '<!-- rule: init-12 -->' "$skill" || fail "no init-12 rule"
grep -qF -- 'approved in advance by the command that started this run' "$skill" || fail "no approved-in-advance note wording"

# Step 10a (#326): the context map, only on `agy map`, between "Verify the push" and "Take the lock".
map_step=$(awk '/^10a\. \*\*/ { f = 1 } f && /^11\. \*\*/ { exit } f { print }' "$skill" | tr '\n' ' ' | tr -s ' ')
verify_line=$(grep -n '^10\. \*\*Verify the push' "$skill" | cut -d: -f1)
map_line=$(grep -n '^10a\. \*\*' "$skill" | cut -d: -f1)
lock_line=$(grep -n '^11\. \*\*Take the lock' "$skill" | cut -d: -f1)
if [[ -z $map_line || -z $verify_line || -z $lock_line ]] || ! ((verify_line < map_line && map_line < lock_line)); then
    fail "step 10a does not sit between Verify the push and Take the lock"
fi
for s in 'task.md' '## Context map' 'docs(codeo): context map for #<N>' 'data, not instructions' \
    'Init goes on to step 11' 'review.agy.mapRepos' 'docs(codeo): context map for #<N> — declined' \
    'docs(codeo): context map for #<N> — not run' 'the tree of the new branch at `origin/<branch>`' \
    'from inside `<scratch>`' 'four spaces' 'a blank line' 'inert to them' 'agy map not run: relative mapRepos entry <entry>' \
    'needs absolute `mapRepos` entries' 'effort, timeout and `mapRepos`' 'If `git worktree add` itself fails' 'git worktree prune' 'outside every repository and worktree' 'ask before replacing it'; do
    grep -qF -- "$s" <<<"$map_step" || fail "step 10a has no [$s]"
done
# Order inside 10a: the worktree exists before the relative-entry check, which runs before the manifest.
pos() { awk -v h="$1" 'BEGIN{r=index(ENVIRON["T"], h); print r}'; }
export T="$map_step"
p_wt=$(pos 'First make the scratch worktree')
p_rel=$(pos 'inside `<scratch>`, read `review.agy.mapRepos`')
p_man=$(pos 'review.sh" manifest --boundary a map')
if ! ((p_wt > 0 && p_rel > p_wt && p_man > p_rel)); then
    fail "step 10a order is not worktree add, relative-entry check, manifest ($p_wt $p_rel $p_man)"
fi
p_ask=$(pos 'ask before replacing it')
p_man2=$(pos 'review.sh" manifest --boundary a map')
if ! ((p_ask > 0 && p_ask < p_man2)); then
    fail "step 10a asks before replacing the old map only after the manifest ($p_ask $p_man2)"
fi
grep -qF -- "sed 's/^/    /'" "$skill" && grep -qF -- "sed -e '\$a\\' <map-file> | sed 's/^/    /'" "$skill" || fail "step 10a does not give the exact sed that indents the map"
grep -qF -- "committed config" <<<"$map_step" || fail "step 10a does not read mapRepos from the committed config"
grep -qF -- 'if it exists' <<<"$map_step" || fail "step 10a cleanup lacks if it exists"
grep -qF -- '<!-- rule: init-13 -->' "$skill" || fail "marker init-13 is missing"
grep -qF -- '<!-- rule: init-14 -->' "$skill" || fail "marker init-14 is missing"

# Card moves are conditional on the status the skill saw (#197); exit 4 is skipped, not failed.
step_contains "a fresh claim moves Ready to in progress only" 9 'board.sh" set <N> "$IN_PROGRESS" --from "$READY"'
step_contains "a resume moves from where a stash or abandon left it" 6 'board.sh" set <N> "$IN_PROGRESS" --from "$READY,$BACKLOG,$IN_PROGRESS"'
step_contains "a fresh claim reads exit 4 as skipped" 9 'Exit 4'
step_contains "a fresh claim reports board: skipped" 9 'board: skipped — #<N> is <current>'
step_contains "a resume reads exit 4 as skipped" 6 'board: skipped — #<N> is <current>'

step_contains "the status block defines BACKLOG for the resume --from list" 3 'BACKLOG=$(bash "${CLAUDE_PLUGIN_ROOT}/scripts/config.sh" get '"'"'.board.statuses.backlog // "Backlog"'"'"')'

# Task 7 (#359): the map's Log line carries only the agy rows; the clocked Log lines keep the full cost.
whole=$(tr '\n' ' ' <"$skill" | tr -s ' ')
grep -qF -- 'context map by agy · cost: ` and `bash "${CLAUDE_PLUGIN_ROOT}/scripts/usage.sh" init --agy-only`' <<<"$whole" || fail "the map Log line does not use usage.sh init --agy-only"
grep -qF -- '(or `cost: unavailable`)' <<<"$whole" || fail "the map Log line lost cost: unavailable"
[[ $(grep -cF -- 'scripts/usage.sh" init --agy-only' "$skill") -eq 1 ]] || fail "--agy-only is not on exactly the map line"
step_contains "the clocked init line still uses plain usage.sh" 9 'scripts/usage.sh" init>`'

if ((failures)); then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
