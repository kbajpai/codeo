# Issue #194 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/194 |
| Branch | `feat/194-make-codeo-safe-several-engineers` |
| Updated | 2026-12-05 |

## Where this stands

Round 2, after the send-back from `qc.md` round 1 (F1-F3 blocking). Q11-Q14 are answered and the round-2 plan is written (`docs/plans/2026-12-05-multi-engineer-safety-round-2-194.md`). Next: `/codeo:implement`.

## Questions

### Q1 — Which ownership gaps does this workflow close, and which does it only record?

**Why it matters:** criterion 2 says a second engineer cannot release, take over, close, stash,
abandon, delete or overwrite another engineer's workflow, lease, signal, branch or container
"without an explicit, recorded override". The audit found paths where they can, with nothing
recorded. Each fix is a code change with tests, so the choice sets the plan's size.

Traced in code, confirmed by reading (not run):
- **G1** `CODEO_OWNER=alice codeo rm 12` (also `shell`, `issue --rebuild`) acts on alice's labelled
  container and volume; the refusal text itself tells the user to set it (`.devcontainer/codeo:1052`,
  `codeo-container.sh:266`). Nothing is recorded.
- **G7** `intake.sh release-all <N>` deletes `waiting/*-N.md` for any login (`intake.sh:1243-1255`).
- **G8** `claim.sh --release <N> <repo>` without a branch deletes any claim ref, no owner check
  (`claim.sh:348-400`). The skill always passes the branch, but the branch comes from the lock.
- **G9** `github.sh ref put|delete` accepts another login's `refs/codeo/live/<N>/<login>/...`
  (`github.sh:259-285`). `live.sh` itself only uses the caller's own login; signals are informational.
- **G10** `cleanup.sh:199` prints `git push origin --delete` for other logins' live-signal branches,
  which close step 15 says never to do. It only prints, and only for proven-finished issues.

**Options:** fix G1, G7, G8, G9 and G10 with tests, each refusal naming the override that lifts it
and recording it (my recommendation: they are the cells of the criterion's own verb x object matrix)
· fix G1 and G8 only (the destructive ones) and file G7, G9, G10 · fix none, document them as
accepted · you name another set.

**Answer:**
Fix G1, G7, G8, G9 and G10 with tests; each refusal names the override that lifts it and records it. (Engineer, 2026-12-05: "Go with your picks & the /codeo:plan", the recommended option; recorded by the skill.)

### Q2 — What should `CODEO_OWNER` mean for containers?

**Why it matters:** it is today both the owner identity and the only way past the owner gate, so any
engineer can act as any other and nothing is written down. It is also not the GitHub login (it
defaults to `id -un`). The fix for G1 depends on what the variable is for.
*Identity only*: the gate compares the GitHub login (`gh api user`) with the label, and the variable
is dropped as a bypass; a refusal names `--override "<words>"`, which appends a line to the
issue's tracking comment (`codeo-track.sh`) so the override is recorded.
*Keep as the documented bypass*, but record its use in the tracking comment. Smaller, but the
variable stays a way to impersonate.
*Leave it*: documented as a trust boundary on a shared Docker daemon, where anyone who can run
`docker` can already `docker rm` anything.
**Options:** identity from the GitHub login, `--override` with a recorded line (my recommendation,
it matches how `lock.sh verify --override` works) · keep the variable, record its use · leave it
and document the trust boundary.

**Answer:**
Container identity comes from the GitHub login; `CODEO_OWNER` stops being a bypass; `--override "<words>"` lifts a refusal and appends a recorded line to the issue's tracking comment. (Engineer, 2026-12-05: "Go with your picks & the /codeo:plan", the recommended option; recorded by the skill.)

### Q3 — Web-session identity: may an unverified `CODEO_GITHUB_LOGIN` satisfy an ownership check?

**Why it matters:** #195 required that the variable never satisfy an ownership check. As merged,
`codeo_whoami` trusts `$CODEO_GITHUB_LOGIN` when `CLAUDE_CODE_REMOTE=true` and `gh api user` fails
(`lib/identity.sh:15, 30-31`), and `lock.sh` compares it like a verified login, adding only a note
(`lock.sh:133, 178, 190`). The same unverified login becomes a lease `by:` and a signal user. This is
a documented exception (`docs/handoff.md` about hosted sessions), because a hosted session has no
`gh` login to verify. On a machine with git credentials but no `gh` login, setting both variables
passes `verify` as another user.
**Options:** an unverified login may identify the actor for display but never satisfies `verify`;
the hosted session passes with `--override "<words>"` and a recorded line (my recommendation; matches
#195's text and costs a hosted-session engineer one phrase per step) · keep as is and say in
`docs/handoff.md` that hosted sessions are outside the guarantee for criterion 2 · restrict the
fallback to a token the session proves (not available to this script, so I do not see a way).

**Answer:**
An unverified login may identify the actor for display but never satisfies `verify`; a hosted session passes with `--override "<words>"` and a recorded line. (Engineer, 2026-12-05: "Go with your picks & the /codeo:plan", the recommended option; recorded by the skill.)

### Q4 — The legacy fallbacks: close them now, or accept and document?

**Why it matters:** four places treat old or missing records as "yours" or "nobody's", each so
workflows begun before #195-#199 keep working:
- **G4** `lock.sh verify` passes when no owner is recorded and the issue has no assignee (`lock.sh:175-199`).
- **G2** an unlabelled `codeo-<N>` container or volume counts as the caller's (`codeo:1047-1049`,
  `codeo-container.sh:261-263`); the credential volumes are unlabelled and ungated, and image removal is not owner-gated.
- **G6** a lease whose `by:` is an email (codeo 1.0.14 and earlier) is matched on `git config user.email` (`intake.sh:765-767`).
- **G11** a draft with no dot in its name (before #198) is treated as the caller's (`intake.sh:228-241`).
Closing them breaks any project mid-workflow on an older codeo, and the version-skew check (#200)
only warns for some of them.
**Options:** accept all four, document each in `docs/handoff.md` as a legacy fallback with the
release that may remove it, and file one issue to remove them after v1.1.0 (my recommendation:
criterion 2 is about live workflows, and v1.1.0 is the clean cut) · close G4 and G6 now, accept G2
and G11 · close all four now.

**Answer:**
Accept all four legacy fallbacks, document each in `docs/handoff.md` with the release that may remove it, and file one issue to remove them after v1.1.0. (Engineer, 2026-12-05: "Go with your picks & the /codeo:plan", the recommended option; recorded by the skill.)

### Q5 — Which fail-open findings are fixed here?

**Why it matters:** criterion 3. The audit found these (each traced in code):
- **F1** `inflight.sh:97-103` and `overlap.sh:219-229` fetch only the clone's configured refspec. In a
  single-branch clone they print "no other workflow in flight" / nothing, exit 0, so a second engineer
  sees no overlap. `init` works around it with a full fetch; `cleanup.sh:77` refuses such a clone.
- **F2** a lease file with a missing or mangled `issue:` line reads as "not held" (`intake.sh:743-748`), so another issue's `take` overwrites it. Needs a record codeo's writers do not produce.
- **F3** `claim.sh` accepts an empty login and records `Claimant: unknown` (`claim.sh:~253`); only the skill prose stops it.
- **F4** `qc-verdict.sh:55, 60-62` hides `git ls-tree`/`git diff` failures with `|| true` (hard to trigger: `merge-base` already forced both refs to resolve).
- **F5** the default repo `kbajpai/codeo` remains in `codeo-track.sh`, `codeo-container.sh` and the sandbox script, though #199's text listed removing it (C11).
**Options:** fix F1, F2 and F3 with tests, make F4 refuse, and file F5 as its own issue because it
touches the generated container scripts (my recommendation) · fix F1-F5 · fix F1 only and file the rest.

**Answer:**
Fix F1, F2 and F3 with tests, make F4 refuse, file F5 as its own issue. (Engineer, 2026-12-05: "Go with your picks & the /codeo:plan", the recommended option; recorded by the skill.)

### Q6 — The live repository does not have the #201 rulesets. How is that handled?

**Why it matters:** criterion 4 says the settings the guards rely on are checked by `codeo doctor`.
Running `scripts/doctor.sh` and `tools/rulesets.sh check` against `kbajpai/codeo` today gives three
failures: the live `default branch` ruleset has 0 required approvals, no code-owner review and an
`always` admin bypass (the file has 1, code-owner on, `pull_request` mode); and the
`issue branches: no force-push, no delete` ruleset does not exist live. #201's plan Task 9
("apply after merge") was never run. So today a second collaborator could force-push or delete an
issue branch, and the release checklist step 4 has not been carried out. Applying rulesets changes
the repository's settings, which is the engineer's action and not an agent's.
**Options:** the plan ends with an engineer task, `bash tools/rulesets.sh apply` then
`bash tools/rulesets.sh check` and `bash scripts/doctor.sh`, each required to exit 0, before the
tracker closes (my recommendation) · you apply them before the plan is executed and I only add the
verification task · leave the live repository as is and say in the tracker that criterion 4 holds
for the files only (I would not, as the criterion is about what the guards rely on).

**Answer:**
The plan ends with an engineer task: `bash tools/rulesets.sh apply`, then `bash tools/rulesets.sh check` and `bash scripts/doctor.sh`, each required to exit 0, before the tracker closes. (Engineer, 2026-12-05: "Go with your picks & the /codeo:plan", the recommended option; recorded by the skill.)

### Q7 — Which of the documentation, doctor and checklist gaps in criterion 4 are filled?

**Why it matters:** the audit's settings table found these reliance points missing at least one of
documented / checked by doctor / listed in the release checklist:
- token scope `project` (documented and checked, not in the checklist);
- project board `Status` options Ready, In progress, In review, Done, Backlog (`board.sh:150-152`; doctor only runs `gh project view`);
- the claim ref `codeo-claim/<N>` is create-only and `codeo-live/*` is writable: the guards assume no ruleset blocks them, and nothing checks it; `issue-branches.json` deliberately excludes both;
- `issue/**` is in `issue-branches.json` and the checklist, but `doctor`'s `ruleset-branches` derives its prefixes from `labelTypes` plus `chore`, so a ruleset without `issue/**` passes;
- CODEOWNERS path coverage is checked by `tools/rulesets.sh`, not by doctor (doctor checks the file exists);
- `qc-verdict` from the base branch's `pull_request_target` workflow: doctor checks the integration id, not the source;
- merge methods and `delete_branch_on_merge`: nothing relies on them (`close` handles squash, merge and rebase), so I read them as not guard settings.
**Options:** add a doctor row or tighten an existing one for the Status options, `issue/**`, CODEOWNERS
paths and the claim/live-ref assumption; add the token scope and these checks to the release checklist
and `docs/troubleshooting.md`; leave the `qc-verdict` source and merge methods undocumented as not
relied on (my recommendation) · the same, plus a documented stance on merge methods · documentation
and checklist lines only, no new doctor rows · you name another set.

**Answer:**
Add or tighten doctor rows for the Status options, `issue/**`, CODEOWNERS paths and the claim/live-ref assumption; add the token scope and these checks to the release checklist and `docs/troubleshooting.md`; leave the `qc-verdict` source and merge methods undocumented as not relied on. (Engineer, 2026-12-05: "Go with your picks & the /codeo:plan", the recommended option; recorded by the skill.)

### Q8 — Container identity: the GitHub login, as Q2 said, or the OS user?

**Why it matters:** Q2's pick read "identity from the GitHub login". Drafting Task 10 showed the cost:
the launcher, the host CLI and the sandbox script are downloaded on their own and run on hosts that may
have no GitHub login; every container, volume, image and label is named from the OS user (`id -un`), so
labelling by the GitHub login renames every existing container (and orphans each, since the legacy
lookup knows one old name); and `codeo serve` passes the owner from `serve.conf` because `sshd` runs it
without your environment. The OS user cannot be set by an environment variable, so it closes G1 as
well as the login would; the override line still records the GitHub login when `gh` can say it.
**Options:** OS user (`id -un`) is the acting identity, `CODEO_OWNER` only accepted when it equals it,
`--override "<words>"` for anything else, recorded in the tracking comment (my recommendation; it is
what the draft's Task 10 does) · GitHub login as Q2 said, with a migration step for existing containers
and `gh` required on every host that runs a codeo command.

**Answer:**
GitHub login. (Engineer, 2026-12-05: "GitHub login", the second option; recorded by the skill.)

### Q9 — #268 plans to change the same container scripts. How do the two workflows share them?

**Why it matters:** `overlap.sh 194` found 23 overlaps with #268 (branch `feat/268-run-issue-containers-pool-macos`,
assignee kbajpai, step `plan`, plan `docs/plans/2026-12-05-host-pool-268.md`, container `codeo-268` live
2m ago). The ones that matter: `templates/containers/**` and `templates/containers.manifest`; the
rendered `.devcontainer/codeo`, `codeo-serve.sh`, `codeo-track.sh`, `codeo.1`, `README.md`;
`docs/troubleshooting.md`; and the tests `serve.test.sh`, `codeo-command.test.sh`, `completion.test.sh`,
`host-launch.test.sh`, `containers.test.sh`. Both change `codeo-track.sh` (mine adds the `override` verb),
`codeo` and `codeo-serve.sh` (mine moves the owner to the GitHub login). Both restamp the templates, so the
manifest and the revision numbers will conflict whichever merges second, and #268's pool picks a host
by owner, so the owner rule underneath it is the thing I change. Nothing here is an exclusive resource.
**Options:** sequence after #268: my container tasks (9-11, the tracker verb, the owner gate and the
re-render) wait until #268 merges, and tasks 1-8 and 12-16 go ahead now, since they touch none of its
files (my recommendation: the restamp and `codeo-serve.sh` conflicts are mechanical but the owner
rule changes what #268's pool code compares, which is better read after it lands) · proceed and
coordinate: both go ahead and whichever merges second rebases and restamps · re-scope: drop tasks 9-11 from this
plan and file the container owner gate as its own issue, leaving criterion 2 open for G1.

**Answer:**
Sequence after #268: tasks 9-11 wait until it merges; the rest go ahead now. (Engineer, 2026-12-05: "Go with your picks", the recommended option; recorded by the skill.)

### Q10 — #268 overlap, tokens as `overlap.sh` prints them (same decision as Q9)

**Why it matters:** `overlap.sh` drops an overlap as already raised only when one question quotes #268
and the printed token verbatim. Q9 named the paths without the `glob:` form, so this question lists
every token it still prints for #268 (branch `feat/268-run-issue-containers-pool-macos`, assignee
kbajpai, step `plan`), and nothing else is being decided:

- `glob:.devcontainer/README.md`
- `glob:.devcontainer/codeo`
- `glob:.devcontainer/codeo-pool.sh`
- `glob:.devcontainer/codeo-serve.sh`
- `glob:.devcontainer/codeo-track.sh`
- `glob:.devcontainer/codeo.1`
- `glob:.devcontainer/scripts/home-launch.sh`
- `glob:docs/troubleshooting.md`
- `glob:templates/containers.manifest`
- `glob:templates/containers/**`
- `glob:tests/codeo-command.test.sh`
- `glob:tests/codeo-help.test.sh`
- `glob:tests/codeo-pool.test.sh`
- `glob:tests/completion.test.sh`
- `glob:tests/containers.test.sh`
- `glob:tests/home-launch.test.sh`
- `glob:tests/host-launch.test.sh`
- `glob:tests/init-overlay.test.sh`
- `glob:tests/release.test.sh`
- `glob:tests/serve-live.sh`
- `glob:tests/serve-portable.test.sh`
- `glob:tests/serve.test.sh`
- `glob:tests/track-holder.test.sh`

**Options:** proceed and coordinate · sequence after #268 · re-scope (as Q9; its answer applies to every
token above).

**Answer:**
Sequence after #268, as Q9 decided: tasks 9-11 wait until it merges. (Engineer, 2026-12-05: "Go with your picks" at Q9, the recommended option; applied here by the skill, not asked again.)

### Q11 — How does a hosted web session pass `lease release-all` and `lease wait`? (qc F1)

**Why it matters:** in a hosted session `lock.sh verify` refuses the unverified login unless it is
given `--override "<words>"`, and an override counts once. `release-all` and `wait` call
`verify --no-live` with no override (`scripts/intake.sh:773-779`), so both always refuse there, even
when the issue holds no lease. `/codeo:close` then keeps the lock and misreports why. Round 1's
Task 5 assumed the earlier override would carry over; it does not.

**Options:**
- **A — a recorded override carries, for the same login (recommended).** `verify --override`
  already writes `- <date> — override: <login> over unverified: "<words>"` under `## Notes` of the
  issue's `init.md`. `release-all` and `wait` accept an unverified login when that file carries
  such a line for the same login. The override stays explicit and recorded (criterion 2), the
  engineer gives the words once per workflow, at the step that already asks for them, and no skill
  text changes. Cost: one recorded override covers every later `release-all` and `wait` of that
  workflow by that login.
- **B — `release-all` and `wait` take `--override "<words>"` themselves.** Strictest, but the
  close, plan and implement skills must pass the words, so this plan would take the `skill:close`,
  `skill:plan` and `skill:implement` leases and change three skills.
- **C — check ownership only when the issue holds or waits on something.** Fixes the no-lease
  close, but a hosted session that does hold a lease still cannot release it.

**Answer:** A — a recorded override carries for the same login ("go with your picks").

### Q12 — Should `doctor` require an `issue/**` ruleset? (qc F2)

**Why it matters:** round 1's Task 12 added `issue/**` to the prefixes `ruleset-branches` requires.
codeo never cuts that prefix (`scripts/branch-name.sh` makes `<labelTypes value>/` or `chore/`), so
every project using codeo would fail the check, and two doc pages say codeo cuts it.

**Options:**
- **A — drop it from `doctor` (recommended).** `ruleset-branches` requires `chore/**` and one
  prefix per `labelTypes` value, as before. This repository's own `issue-branches.json` keeps
  `issue/**`, and `tools/rulesets.sh check` keeps checking it here. The two doc lines are corrected.
- **B — keep it, as a requirement only when the project's `labelTypes` maps a label to `issue`.**
  That is what option A already does through `labelTypes`, so it adds nothing.

**Answer:** A — drop it from `doctor`; this repository's own ruleset keeps `issue/**` ("go with your picks").

### Q13 — Where does `codeo serve` get the caller's login when a request arrives over SSH? (qc F3)

**Why it matters:** round 1 made the service read the login with `gh api user` on every request.
The request runs inside sshd's forced command. On macOS `gh` keeps its token in the login
keychain, which this repository's docs say is locked in an SSH session, so every pool request to a
Mac host would most likely fail with `cannot tell who you are`. It was not run on a real Mac; the
tests stub `gh`.

**Options:**
- **A — the login `codeo serve install` recorded (recommended).** `install` already requires
  `gh api user` to answer and writes the login to `serve.conf`. Request mode (`start`, `status`,
  `holds`) reads that recorded login; `install` and `check` read `gh` again and `check` fails when
  the two differ. `CODEO_OWNER` stays ignored. `serve.conf` belongs to the host's own user, the
  same user the forced command runs as, so it names nobody else. `codeo-pool.sh` follows the same
  rule. Cost: a login changed on the host needs `codeo serve install` again.
- **B — try `gh` first, fall back to the recorded login.** Works on both, but a request then has
  two identities to explain when they differ.
- **C — keep `gh` at request time and document unlocking the keychain.** Leaves Mac pool hosts
  broken until someone unlocks the keychain in each SSH session, which a forced command cannot do.
- **D — you test on a Mac pool host first.** Settles the "most likely"; costs a round trip.

**Answer:** A — request mode reads the login `codeo serve install` recorded; `install` and `check` read `gh` and `check` fails on a difference ("go with your picks").

### Q14 — Which non-blocking findings does this round fix?

**Why it matters:** each is small, but each widens the round. qc's F4-F10, plus the four doc notes
the final branch review left.

**Recommended:**
- **Fix:** F4 (`cleanup.sh` stops on bash 4.3 when no other login has a branch); F5 (`doctor`
  accepts a CODEOWNERS file whose `*`, `.github/` or `/.github/**` line already covers the paths);
  F7 (the `codeo-container.sh` header says it needs only Docker); F8 (three rows missing from
  `Legacy fallbacks`); F9 (the plan's File Structure row says the OS user); F10 (add
  `lib/identity.sh` and `docs/skills.md` to the footprint); the doc notes (`codeo home` missing
  from the no-login lists; the changelog's legacy line; `Safe to bump mid-workflow` for hosted
  sessions; a hint to run `codeo update` when the tracker has no `override` verb).
- **Leave for the follow-up issue:** F6 (`ruleset-claims` misses glob forms, `exclude` and two rule
  kinds). A ruleset it misses still fails the claim push loudly, and a full matcher is its own
  piece of work.

**Options:** *as recommended* · *fix F6 too* · *only F4 and the blocking three*.

**Answer:** As recommended: fix F4, F5, F7-F10 and the doc notes; F6 goes to the follow-up issue ("go with your picks").

## Notes

Findings carried to the plan, recorded here so the questions above can stay short:

- Criterion 1 holds: #195-#201 are all closed (closed 2026-11-27 to 2026-12-04).
- Held to the audit's own limits: the ownership and fail-closed audits read code and ran nothing;
  the settings audit ran `doctor.sh`, `tools/rulesets.sh check` and read-only `gh api` calls.
  Not read: `hooks/*.sh` beyond a grep, and `codeo-track.sh`.
- Findings I leave out of the questions because the archived dossiers deliberately deferred them or
  they are not ownership or fail-closed cells: #196's F22, F25, F27, F28, F31,
  F33, F35, F37, F38), #198 F2-F6 and #199 F4, F8-F13, C9, C10 and C14, the tracker-comment write
  race (#197 F2, no compare-and-swap in the comment API), and `board.sh set` without `--from`
  (a status guard, not an owner guard). The plan lists them in one `/codeo:issue` follow-up unless
  you say otherwise; an explicit choice here, not a default.
- The other workflow in flight, #268, is at `init` with no footprint and no changed files, so there
  is no overlap to raise yet. The footprint is compared once the plan's files are known.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-05-verify-multi-engineer-safety-194.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `docs/plans/`, 16 tasks; no reference doc (no architectural choice outlives the work) |

**What it does.** Criterion 1 of #194 already holds (#195-#201 closed). Three read-only audits of `main` found the gaps in criteria 2-4; the plan closes them test-first and ends with the engineer's own step.

**Decisions** (Q1-Q10; "Go with your picks" throughout, Q8 chosen by the engineer):
- Fix G1, G7, G8, G9, G10 (ownership), F1, F2, F3 and F4 (fail-open); F5 is filed as its own issue.
- Container owner is the GitHub login (Q8), `CODEO_OWNER` no longer a bypass, `--override "<words>"` recorded in the tracking comment; containers made before this change are still found by their OS-user names.
- An unverified web login never satisfies `lock.sh verify`; a hosted session passes with `--override`.
- Legacy fallbacks (G2, G4, G6, G11) are accepted, documented, and removed by a follow-up issue after v1.1.0.
- `doctor` gains rows for `issue/**`, CODEOWNERS paths, the claim/live-ref assumption and the board `Status` options; the token scope and the new rows go in the release checklist and troubleshooting.
- The live rulesets are applied by the engineer (Task 15) after the pull request merges.
- Sequenced after #268: Tasks 9-11 (the container scripts) wait for it to merge; the other tasks go ahead (Q9, Q10).

**Rejected:** OS user as the container identity (Q8); closing the legacy fallbacks now; fixing F5 here; proceeding beside #268.

**Documentation the plan changes:** `docs/handoff.md`, `docs/troubleshooting.md`, `docs/release-checklist.md`, `.devcontainer/README.md`, `.devcontainer/codeo.1`, `.sbx/README.md`, and `changelog.d/194.md`. No wiki module.

**Intake questions resolved:** `init.md` Q1 stays as recorded there (verify the criteria, fix gaps, then close the tracker); nothing else was open.

### Round 2 — 2026-12-05

(send-back from qc.md round 1)

| | |
|---|---|
| Plan | `docs/plans/2026-12-05-multi-engineer-safety-round-2-194.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `docs/plans/`, 6 tasks; no reference doc |

**What it does.** Clears qc.md round 1's blocking findings F1-F3 and the non-blocking F4, F5, F7, F8 and the doc notes, so criterion 4 is met and a hosted session and a macOS pool host keep working.

**Decisions** (Q11-Q14, "go with your picks"):
- F1 (Q11): `lock.sh verify --recorded-override` passes an unverified login when `init.md`'s Notes already hold an override by the same login over `unverified`; `own_issue_or_die` uses it. It lifts nothing else and writes nothing.
- F2 (Q12): `doctor` drops `issue/**`; this repository's own ruleset keeps it.
- F3 (Q13): `codeo serve` requests use the login `install` recorded in `serve.conf`; `install` and `check` read `gh`, and `check` fails when they differ.
- Q14: F4, F5, F7, F8 and the doc notes are tasks. F9 is corrected in the round-1 plan's File Structure row by this round. F10 is the footprint below. F6 joins the follow-up issues.

**Rejected:** an override flag on `release-all`/`wait` (changes three skills); checking ownership only when something is held (a held lease stays stuck); `gh` with a fallback for serve (two identities); unlocking the keychain (a forced command cannot).

**Documentation the plan changes:** `docs/handoff.md`, `docs/troubleshooting.md`, `docs/skills.md`, `.devcontainer/README.md`, `changelog.d/194.md`. No wiki module.

### Footprint

```
files:      scripts/qc-verdict.sh, scripts/inflight.sh, scripts/overlap.sh, scripts/intake.sh, scripts/claim.sh, scripts/github.sh, scripts/cleanup.sh, scripts/lock.sh, scripts/doctor.sh, lib/identity.sh, templates/containers/**, templates/containers.manifest, .devcontainer/**, .sbx/**, tests/**, docs/handoff.md, docs/troubleshooting.md, docs/release-checklist.md, docs/skills.md, changelog.d/194.md, docs/plans/2026-12-05-verify-multi-engineer-safety-194.md, docs/plans/2026-12-05-multi-engineer-safety-round-2-194.md
wiki:       none
exclusive:  none
sequenced:  after #268 — round 1's tasks 9-11 (the container scripts) waited for it to merge; it changed the same scripts and restamped the same templates (Q9, Q10)
```

## Log

- 2026-12-05 — Q1-Q7 raised · cost: codeo 1.0.14 · 6m · fable-5-2 73k in + 679k cached / 7k out · sonnet-5-5 535k in + 10.6M cached / 54k out
- 2026-12-05 — Q1-Q7 answered ("Go with your picks"), plan drafted, Q8 raised · cost: codeo 1.0.14 · codeo 1.0.14 · 3m · sonnet-5-5 148k in + 1.2M cached / 27k out
- 2026-12-05 — Q8 answered (GitHub login), draft reworked for it · cost: codeo 1.0.14 · 6m · sonnet-5-5 166k in + 2M cached / 33k out
- 2026-12-05 — plan approved and written; overlap with #268 raised as Q9 · cost: codeo 1.0.14 · 7m · sonnet-5-5 172k in + 2.5M cached / 35k out
- 2026-12-05 — planned: docs/plans/2026-12-05-verify-multi-engineer-safety-194.md · cost: codeo 1.0.14 · 10m · sonnet-5-5 176k in + 3.3M cached / 40k out
- 2026-12-05 — round 2 (send-back from qc.md round 1): Q11-Q14 raised and answered; planned: docs/plans/2026-12-05-multi-engineer-safety-round-2-194.md · cost: codeo 1.0.14 · 27m · fable-5-2 325k in + 707k cached / 5k out · opus-5-5 118k in + 2.2M cached / 15k out
