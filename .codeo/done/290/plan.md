# Issue #290 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/290 |
| Branch | `fix/290-close-authorization-audit-gaps-left` |
| Updated | 2026-12-09 |

## Where this stands

Planned, round 2: the plan is approved and written (`docs/plans/2026-12-09-close-authorization-audit-gaps-290-round-2.md`, unstaged); no question is open and the five `skill:` leases are held. Next: review and commit the plan, then `/codeo:implement`.

## Questions

### Q1 — One plan and one pull request, or split along the parts?

**Why it matters:** the work falls into five parts that barely touch each other: (A) identity and lease gates
(hosted `take`/`release`/`steal`, the pool login), (B) `doctor` (board row, `ruleset-claims`,
`codeowners_covers`), (C) launcher, sandbox and CLI fixes (credentials in `CODEO_REPO_URL`, sandbox origin
order, `rm --force` volume gate, `LC_ALL=C`, `codeo list`, image labels, messages and docs), (D) the legacy
removals, and (E) the child-finding decisions and C9/C10/C14. Part C and D edit the managed container
templates, so each stamps and re-renders them. One plan means one large review; splitting means the later
parts wait on new issues, and part D must follow part C (its `codeo rm` messages and Q3 depend on it).
**Options:**
- (a) one plan, one PR, tasks in the order A, B, C, D, E, each task with its own proof. Recommended: the
  issue asks for a single set of criteria, and D depends on C.
- (b) this issue carries A, C and D (the security-relevant parts) and E's decisions; B and the doc-only
  parts of E move to follow-up issues.
- (c) one plan, but the PR is opened in two steps (A-C first, D after), as two rounds.

**Answer:**
(a) one plan, one PR, tasks in the order A, B, C, D, E. ("Go with your picks", 2026-12-08: the engineer took the recommendation)

### Q2 — Which legacy fallbacks go, and what happens to an old unlabelled container or volume?

**Why it matters:** `docs/handoff.md → Legacy fallbacks` lists seven, all "may be removed after v1.1.0",
which has shipped. The issue names five: the OS-user label fallback (`owner_is_mine` accepting `id -un`),
the no-owner pass in `lock.sh verify`, an unlabelled container or volume, a lease `by:` email match
(`same_holder`, `holder_live`) and a draft name with no dot (`guard_draft`). The table also has
`github.sh ref delete` accepting the two-segment `refs/codeo/live/<N>/<machine>` and `cleanup.sh` printing a
delete for the one-segment `codeo-live/<N>/<machine>` branch. Removing those two stops cleanup and `ref
delete` from clearing old signals, but it also ends #196 F28 (`live.sh sweep` trusting the `user:` line of an
old-layout branch). Removal is not safe mid-workflow, so the changelog fragment says `Safe to bump
mid-workflow: no`. For an unlabelled container the criterion says "refused or reported".
**Options:**
- (a) remove the five the issue names and the two live-ref rows; an unlabelled container or volume is
  refused by `rm`, `shell`, `issue` and `go` with a message naming the `docker` command to inspect and remove
  it by hand, and `codeo list` shows it as an `unowned` row rather than hiding it. Recommended: it closes
  F28 and leaves no row in the table, and `list` still reports what is there.
- (b) remove the five; keep the two live-ref rows (they only delete leftovers) and say so in the table.
- (c) remove the five, and an unlabelled container is reported by `list` and `rm` only (a note, then the
  action goes ahead). Weaker: that is today's behaviour with a louder note.

**Answer:**
(a) remove the five the issue names and the two live-ref rows; an unlabelled container or volume is refused and `list` shows it as `unowned`. ("Go with your picks", 2026-12-08: the engineer took the recommendation)

### Q3 — A VS Code container has no `codeo.owner` label: what do we do once the OS-user fallback is gone?

**Why it matters:** #199's F17 suggests `--label=codeo.owner=${localEnv:USER}` in `devcontainer.json`
`runArgs`. That label is the OS user, which is exactly the fallback Q2 removes, so a labelled VS Code
container would then be refused to its own engineer. `${localEnv:...}` cannot run `gh api user`, so the label
cannot carry the GitHub login. The container is opened by VS Code, not by `codeo`, and shares the
`codeo-gh`/`codeo-git` volumes.
**Options:**
- (a) VS Code containers stay unlabelled and are refused by every `codeo rm`/`shell` (Q2 (a)); the README
  says to remove one with `docker rm` or from VS Code. Recommended: no engineer can then act on another's,
  which is what F17 asks for, and the cost is one documented manual step for a container that VS Code owns.
- (b) label with `${localEnv:CODEO_GITHUB_LOGIN}` (the engineer exports their login once; an unset value
  leaves the label empty and so refused). Works for `rm`, but a wrong or foreign value is unauthenticated,
  as `CODEO_OWNER` was, so it does not meet the criterion.
- (c) keep the OS-user fallback for containers labelled `codeo.kind=vscode` only. Adds a special case to
  `owner_is_mine` that the issue asks to remove.

**Answer:**
(a) VS Code containers stay unlabelled and are refused; the README documents the manual removal. ("Go with your picks", 2026-12-08: the engineer took the recommendation)

### Q4 — What does a hosted web session's `lease take`, `release` and `steal` do with an unverified login?

**Why it matters:** `release-all` and `wait` call `own_issue_or_die`, which runs `lock.sh verify --no-live
--recorded-override`, so they are refused until the issue's `init.md` records an override for the
unverified login. `take`, `release` and `steal` call only `lease_who`, so an unverified `CODEO_GITHUB_LOGIN`
passes (a `steal` swallows its `verify` failure and goes on as a non-owner). The skills that run them
(`implement` 179/196, `plan` 390, `qc` 431/451/570, `close` 443/682) already run `lock.sh verify` at their
first step, where a hosted session records its override. No test covers a hosted `take`, `release` or
`steal`; the stub already has `LOCK_VERIFY_HOSTED=1`.
**Options:**
- (a) all three require the same gate as `release-all`: a verified login, or an unverified one with a
  recorded override for that login. `take` and `release` gate on the lock's issue; `steal` stops swallowing
  the `verify` failure. The four skills get one sentence telling a hosted session its override is recorded at
  step 0. Recommended: one rule for every verb that writes a lease; the troubleshooting line "and the other
  lease verbs are not" is deleted.
- (b) refuse outright in a hosted session, override or not. Stops a hosted session from ever holding the
  environment lease, which `/codeo:implement` needs there.
- (c) gate `take` and `steal` only; `release` stays open because it only frees the caller's own lease.

**Answer:**
(a) all three take the same gate as `release-all`: a verified login, or a recorded override for it; `steal` stops swallowing the `verify` failure. ("Go with your picks", 2026-12-08: the engineer took the recommendation)

### Q5 — Pool `codeo rm`/`shell`/`done` on a macOS host with a locked keychain: fix the login, or the message?

**Why it matters:** the pool runs `codeo … --container` on the host over a non-interactive ssh; the remote
`need_login` asks `gh`, whose token sits in the locked login keychain, and the verb dies with `cannot tell who
you are: sign in with gh auth login`, which names the wrong fix. The launcher already reads the login that
`codeo serve install` recorded in `serve.conf` (`request_login`, `--login-from-serve`), but the host CLI
`codeo` has none of those helpers, and `helper_parity` pins the copies byte for byte. I cannot run a macOS
keychain here; the tests stub `gh`.
**Options:**
- (a) the message: when `gh` cannot answer, `owner_raw` says that `gh` could not read its token (on macOS
  from an ssh session: `gh auth login --insecure-storage`, as `.devcontainer/README.md` already says for the
  tracker), and the troubleshooting page names it. Recommended: the same setup already makes the tracker work
  on that host, and it touches one function.
- (b) the login: add `--login-from-serve` to the CLI's `rm`/`shell` on the `--container` path, with
  `conf_value`/`request_login` copied in and pinned by `helper_parity`. Fixes the symptom without the
  setting, but the recorded login then stands in for authentication on that path.
- (c) both.

**Answer:**
(a) the message: say `gh` could not read its token and name `gh auth login --insecure-storage`. ("Go with your picks", 2026-12-08: the engineer took the recommendation)

### Q6 — C9: how much of "pin and verify downloads and base images" is built here?

**Why it matters:** the Dockerfile (template, `.devcontainer/`, and `examples/csharp-angular`) has
`FROM ubuntu:26.04` (mutable tag), the `gh` apt key fetched with no fingerprint check, and the Claude and
Antigravity installers piped into `bash` with no checksum (`latest`). The sandbox image is already pinned by
digest. Pinning needs real digests, fingerprints and installer versions, which I can only get from the
network, and each pin needs a refresh step at every release, otherwise the image drifts or the build breaks.
The criterion lets a requirement be closed in the plan with a recorded reason.
**Options:**
- (a) pin the base image by digest, check the `gh` key's fingerprint, and pin the Claude installer to a
  version; add `tools/` or release-checklist steps to refresh them; record in the plan that the Antigravity
  installer verifies its own SHA512 and has no published checksum to pin. Needs network at implement time.
- (b) close C9 here with the reason ("each pin needs a recorded refresh procedure that is its own design"),
  document the current trust in `docs/` (what is fetched, from where, unverified), and promise the work under
  `## Notes` for a later `/codeo:issue`. Recommended: supply-chain pinning is a different risk class from the
  ownership gaps, and a half-pinned image that nobody refreshes breaks builds later.
- (c) do only the digest pin, which has no upstream dependence beyond one `docker buildx imagetools` lookup.

**Answer:**
(b) close C9 here with the reason recorded, document the current trust, and promise the work under `## Notes`. ("Go with your picks", 2026-12-08: the engineer took the recommendation)

### Q7 — Confirm the decision for each child finding in #194's deferred list

**Why it matters:** the criterion says each has a recorded decision. Several in #194's list are not defects
any more or carry a wrong number, so the table under `## Notes` ("Child findings: current state") gives each
a proposed decision; the plan records exactly what you answer here. The ones that change what is built:
- **#196 F33, F22, F25** (a `lease take` whose push reported failure but landed; a take that prints "took"
  after losing the lease while its hooks ran; a second take in one checkout beside a running one). Proposed:
  fix F33 (a retry that finds its own lease runs the hooks and reports success) and F22 (re-read the holder
  before printing "took"); accept F25 with its reason (one login running two takes in one checkout, a holder's
  re-take being by design) and document it.
- **#196 F35, F38, F37** (the refusal prints a time that always moves; a release stamped in the future
  delays a waiter's right of way; a lapsed waiter that renews pushes back those behind it). Proposed: fix F35
  (say "while it is held") and F38 (clamp the freed time to now), and document F37's effect in
  `docs/handoff.md`.
- **#196 F31** (two local checkouts of one issue on one machine share a label). Proposed: document
  `CODEO_MACHINE` for that case in `docs/handoff.md`; not a per-checkout hash.
- **#197 F2** (the tracking comment has no compare-and-swap): GitHub's comment API has none; closed with that
  reason, already documented in the README and `docs/home-checkout.md`.
**Options:** accept all as proposed · change the ones you name · fix F25 as well (a `mkdir` marker in the
checkout's state directory).

**Answer:**
Accept all as proposed (fix F33, F22, F35, F38; accept and document F25; document F31 and F37; #197 F2 closed with its reason). ("Go with your picks", 2026-12-08: the engineer took the recommendation)

### Q8 — Overlap with #308 in the launcher and sandbox tests

**Why it matters:** `inflight.sh --except 290` shows #308 (`feat/308-keep-host-tools-out-path`, assignee
kbajpai, step plan (working)) with `tests/sandbox.test.sh` and `tests/codeo-command.test.sh` in its
footprint, plus `tests/host-launch.test.sh`, `tests/serve.test.sh` and `tests/home-launch.test.sh`. This plan
changes `tests/sandbox.test.sh` (sandbox origin order, Part C) and `tests/codeo-command.test.sh` (`rm`, `list`,
the legacy removal) for certain, and probably `tests/host-launch.test.sh`. #308 reworks how those tests find
host tools, so whoever merges second resolves conflicts in the same test files. No `exclusive:` resource is
shared. #302 (`skill:issue`) and #324 (`scripts/review.sh`) share no path; the skills this plan edits
(`implement`, `plan`, `qc`, `close`) are not leased by anyone.
**Options:** *proceed and coordinate* (the second to merge merges the base and re-runs `bash scripts/containers.sh
--stamp`) · *sequence after #308* · *re-scope* (leave the test files #308 owns to a follow-up).
**Recommendation:** proceed and coordinate: #308 is at the plan step and changes the tests' setup, not their
cases.

**Answer:**
Proceed and coordinate. ("Go with your picks", 2026-12-08: the engineer took the recommendation)

### Q9 — Overlap with #302 on `docs/skills.md`

**Why it matters:** `overlap.sh 290` prints `302	docs/skills.md` and `302	glob:docs/skills.md`. #302 (`docs/302-make-codeo-issue-add-how`, assignee kbajpai, step plan (working)) puts `docs/skills.md` in its footprint for the new issue-start section. This plan changes the same page only to reword the `board`, `ruleset-claims` and `ruleset-review` doctor rows (Task 8), a different section; the two edits merge unless both touch the same lines. No `exclusive:` resource is shared (#302 holds `skill:issue`).
**Options:** *proceed and coordinate* (whoever merges second merges the base and re-reads `docs/skills.md`) · *sequence after #302* · *re-scope* (drop the `docs/skills.md` row rewording from Task 8).
**Recommendation:** proceed and coordinate: the edits are in different sections and #302 is still at the plan step.

**Answer:**
Proceed and coordinate. ("Go with your picks", 2026-12-08: the engineer took the recommendation)

### Q10 — Overlap with #308 on five test files, as the tokens `overlap.sh` prints them

**Why it matters:** Q8 settled *proceed and coordinate* with #308 (`feat/308-keep-host-tools-out-path`, assignee kbajpai, step plan (working)) for `tests/sandbox.test.sh`, `tests/codeo-command.test.sh`, `tests/host-launch.test.sh` and `tests/serve.test.sh`, but `overlap.sh 290` prints them as `glob:tests/codeo-command.test.sh`, `glob:tests/codeo-help.test.sh`, `glob:tests/host-launch.test.sh`, `glob:tests/sandbox.test.sh` and `glob:tests/serve.test.sh`, and `tests/codeo-help.test.sh` is new: this plan's Task 16 edits it for the per-command `CODEO_OWNER` help, and #308 reworks how it finds host tools. Same files, same reason as Q8; whoever merges second resolves them.
**Options:** *proceed and coordinate* · *sequence after #308* · *re-scope* (leave `tests/codeo-help.test.sh` to a follow-up, checking the per-command help in `tests/script-help.test.sh` instead).
**Recommendation:** proceed and coordinate, as at Q8.

**Answer:**
Proceed and coordinate. ("Go with your picks", 2026-12-08: the engineer took the recommendation)

## Notes

**Role check and lock.** `role.sh --check plan` exit 0; `lock.sh verify` verified #290 as kbajpai.

**Hosted-session notes.** None of the three subagent reports contained instructions. The harness flagged one
for a `settings.json`-shaped string it quoted from the repo's own docs; nothing in it was acted on.

**Child findings: current state** (read from the code at `5a05593`, not from the dossiers).

| Finding | State | Proposed decision |
|---|---|---|
| #196 F22, F25, F33 | present (`intake.sh` `lease take`) | Q7 |
| #196 F27 | fixed by `b524412` (round 6) | record "fixed in #196" |
| #196 F28 (`live.sh sweep` trusts `user:` of an old-layout branch) | present | closed by Q2 (a) |
| #196 F31 | present | document, Q7 |
| #196 F35, F37, F38 | present | Q7 |
| #198 F2-F6 | all fixed in #198 round 2 (the list cites the wrong numbers: the leftovers were round 2's F8-F13, fixed by #240) | record "fixed", name the commits |
| #197 F2 | inherent (no compare-and-swap in the comment API), documented | closed with that reason |
| #199 F4 (same codename, two repos) | present, undocumented | document the limit in `.devcontainer/README.md` |
| #199 F8/F24 (sandbox origin after `sbx create`) | present | fix: compare `remote.origin.url` in `ensure_host_clone` before `sbx create`; `check_name` keeps the lock check, which needs the start script |
| #199 F9/F21 (credentials in `CODEO_REPO_URL`) | present in `repo_id` (both copies), label and messages | fix, see below |
| #199 F10 (`rm --force` cannot reach a legacy `codeo-N` volume or image) | present | moot for the volume once Q2 (a) lands; gate image removal on the owner label of the volume it belongs to; decided with Q2 |
| #199 F11/F22 (`list` shows two rows or another owner's legacy container; `host_kinds` counts it) | present | fix: skip a legacy-named container that carries another owner's label; one row per issue |
| #199 F12, F13, F3, F20, F29 | fixed (`cleanup.md` and the README say it); F29's wording ("stop and remove nothing else if /workspaces is another volume") is unchanged | reword F29 per the QC finding |
| #199 F17 | present | Q3 |
| #199 F23 (`owner_slug` without `LC_ALL=C`) | present in `codeo`, `codeo-container.sh`, `codeo-sandbox.sh` (serve and pool already export it) | fix all three; `helper_parity` keeps them equal; `repo_id`, `repo_norm` and `owner_is_mine` use `tr` the same way and get it too |
| #199 F25/F30 (`rm --force` removes a volume without `volume_gate`) | present in the `other)` and unreadable-mount branches of `cmd_rm` | fix: `volume_gate` before every `docker volume rm` |
| #199 F27 (image reused with no owner or repo check) | present | fix: label the image at build, reuse only on matching labels, else rebuild (an image is a cache) |
| #199 F28 (the foreign-volume refusal invites `docker volume rm`) | present, `check_volume` | fix: name the removal only when owner and repo match; otherwise say to ask the owner; "belongs to <you>" when only the branch differs is corrected |
| #199 F31, F32, F33, F34 | present (help text of `home`/`issue`/`shell`/`list`/`rm`/`go`, the `list` and man-page wording, empty credential volumes undocumented, `codeo go` exiting 1 after the container started) | fix; the man page change needs `bash tools/man-embed.sh` first |
| #199 C9 | Dockerfiles unpinned | Q6 |
| #199 C10 | `CODEO_DOCKERENV`/`CODEO_CONTAINERENV` appear only in `tests/env-allow.tsv` and `role.sh`'s header | document all three overrides as trust boundaries in `docs/home-checkout.md` and the README; the env-allow rows are then deleted (`tests/env-docs.test.sh` requires it) |
| #199 C14 | `home-guard.sh` fails open silently (no `jq`, role.sh missing or erroring, a command over 16384 characters); `subagent-model.sh` falls back to `sonnet` silently | `home-guard.sh` prints one `codeo: home-guard: not checking — <reason>` line to stderr on each fail-open path other than the intended `CODEO_HOME_EDITS=allow`; `subagent-model.sh` prints the fallback; `live-signal.sh` and `session-title.sh` stay silent by design (a signal and a title, not guards) and the plan records that reason |
| `board.sh set` without `--from` | `--from` exists since #197; the unconditional callers are `close`'s Done (deliberate), `issue`'s Backlog and `codeo go`'s Ready after its own status check | record: `close`'s is deliberate; guard `codeo go`'s Ready move with `--from backlog`; `issue`'s Backlog move on a new card needs none |

**Decisions I am making (correct any of them in your answers).**
- **Credentials (F9/F21).** One redaction rule in the CLI and launcher: `repo_id` strips the scheme, userinfo, a leading `www.` and `.git` like the sandbox's `repo_norm`, so equivalent spellings give one label; every message that prints `$repo_url` (`codeo` 969/977/979/981, `codeo-container.sh` 701) prints the redacted form. Not covered, and recorded as a known limit: the clone's own `origin` URL, the `docker build` remote, `serve.conf`'s `repo_url=` and process arguments still carry the credential, because git needs it there. The criterion is about labels and messages.
- **Doctor.** `board`: only the gate project must have a Status field with every option; a synced project that lacks one is reported ok with the note `board.sh set skips it`. `ruleset-claims` is already fixed for `exclude` and wildcards by #293; the open part is `required_signatures` (the claim push is an unsigned API commit), added as a blocker with a test; `pull_request` stays "blocks nothing", as #293 decided. `codeowners_covers` becomes last-match-wins with glob matching of the patterns codeo needs and treats an ownerless matching line as removing ownership.
- **Skills.** Q4 (a) rewords one sentence in `skills/{implement,plan,qc,close}/SKILL.md`; each is an exclusive `skill:<name>` resource, free today.
- **Templates.** Edits go in `templates/containers/`, then `bash tools/man-embed.sh` (only if `codeo.1` changed), `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`; the changelog fragment `changelog.d/290.md` says `Safe to bump mid-workflow: no — …` (the removals change what an old container, lease or draft is read as).
- **Proofs.** The configured suite `shell` has no single-test filter, so each task's proof is `bash tests/run.sh <test file name>` with the failing test first; the last task runs the whole suite, `scripts/containers.sh --check` and `tools/man-embed.sh --check`.
- **No host tasks.** No task needs the engineer's own machine or a shared environment, so none carries `Runs on:` or `Needs lease:`. The macOS keychain behaviour (Q5) cannot be exercised here; the tests stub `gh`, and the plan says so.
- **Invariants and wiki.** No invariants document and no wiki module are configured. The pages that move: `docs/handoff.md` (Legacy fallbacks, hosted lease verbs, F31, F37), `docs/troubleshooting.md`, `docs/home-checkout.md` (C10), `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md` (doctor rows), the man page.
- 2026-12-08 — plan approved by the engineer ("Approved"); written to `docs/plans/2026-12-08-close-authorization-audit-gaps-290.md`, unstaged.



## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-08-close-authorization-audit-gaps-290.md` (unstaged, for the engineer's review) |
| Shape | a plan under `docs/plans/`; no reference doc, since no standing decision is made that outlives the work |
| Tasks | 33 in five parts: A identity and lease gates (1-4), B doctor (5-8), C launcher, sandbox and CLI (9-17), D legacy removals (18-25), E take races, queue timing, hook notices, trust boundaries, downloads page, changelog and the whole suite (26-33) |

**Decisions** (Q1-Q10, each answered "Go with your picks" as recommended):
- One plan and one PR, parts in order A-E; D follows C because both rewrite the owner functions (Q1).
- All seven legacy rows go, including the two live-ref ones; an unlabelled container or volume is refused and `codeo list` shows it as `unowned` (Q2). VS Code containers stay unlabelled and are refused (Q3).
- A hosted unverified login passes `take`, `release` and `steal` only through the `release-all`/`wait` gate, a recorded override (Q4). The pool login: the message names `gh auth login --insecure-storage`, no recorded-login path (Q5).
- C9 closed with a reason and documented on one page; the pinning is promised work (Q6). Child findings as the plan's ledger: fix #196 F22, F33, F35, F38; document F25, F31, F37; #197 F2 closed (no compare-and-swap); #198 F2-F6 and #196 F27 already fixed (Q7).
- Overlaps: proceed and coordinate with #308 on the launcher, sandbox, serve, host-launch and help test files (Q8, Q10) and with #302 on `docs/skills.md` (Q9).

**Rejected:** splitting the PR; sequencing after #308 or #302; labelling VS Code containers with the OS user or `CODEO_GITHUB_LOGIN`; refusing hosted sessions outright; reading the recorded `serve.conf` login on the pool path; pinning digests, fingerprints and installer versions now; a local marker for F25.

**Documentation pages the plan changes:** `docs/handoff.md`, `docs/troubleshooting.md`, `docs/home-checkout.md`, `docs/installing.md`, `docs/dossier.md`, `docs/skills.md`, `docs/release-checklist.md`, `.devcontainer/README.md`, `.sbx/README.md` and the `codeo` man page. The plan moves no wiki page (no `wiki` module).

**Intake questions resolved:** none; `init.md` left none open.

**Issues filed:** none. The promised follow-up, to file with `/codeo:issue` in the checkout the role check allows: pin and verify the downloads and base images (C9): the base image by digest, the `gh` apt key's fingerprint, the Claude and Antigravity installers, with a refresh step at every release, and `docs/installing.md`'s new section as the starting point.

**Leases taken:** `skill:implement`, `skill:plan`, `skill:qc`, `skill:close`, `skill:cleanup`. `overlap.sh 290` prints nothing and `overlap.sh --outside 290` prints nothing.

### Round 2
2026-12-09
(send-back from qc.md round 1)

| | |
|---|---|
| Plan | `docs/plans/2026-12-09-close-authorization-audit-gaps-290-round-2.md` (unstaged, for the engineer's review); it corrects the first plan's Task 7 rule and the `resolve_name` clause of its Task 23, everything else of the first plan stands as built |
| Shape | a plan under `docs/plans/`; no reference doc |
| Tasks | 7: (1) `/.github/` owned only when `.github/CODEOWNERS`, a direct child and a `workflows/` file are all owned, with the three CODEOWNERS texts QC named as tests (F1); (2) a legacy-named container labelled for another login is left alone, an unlabelled one still refused (F2); (3) `took` comment, old-lease and own-volume wording (F4, F8); (4) home guard silent without `jq` where there is no `role.sh` (F5); (5) `codeo list` man page and help (F6); (6) `codeo rm` skips the gate on a kept volume and records every override owner (F7); (7) the whole suite and stamp checks |

**Decisions** (approved by the engineer, "Approved"; no question was raised, each follows the fix `qc.md` names): F1 all three sample files; F2 restore the base behaviour, rejecting keeping the refusal and an override-only pick; F3 the six paths and this plan file added to the footprint, no code; F4 fix the comment, rejecting fail-closed (the lease is already published); F5 change the code, rejecting a page change; F6 change the wording, rejecting a filter on the repository label; F7 and F8 as the findings say.

**Documentation pages the plan changes:** `docs/troubleshooting.md`, `docs/handoff.md`, `changelog.d/290.md`, the `codeo` man page and help. No wiki page (no `wiki` module).

**Issues filed:** none. The promised follow-ups still wait for `/codeo:issue` in a checkout the role check allows: pinning and verifying downloads and base images; `hooks/subagent-model.sh` exiting non-zero without `jq`; a foreign or unlabelled legacy-named container hidden from `list` and `rm` detection.

**Leases held:** `skill:implement`, `skill:plan`, `skill:qc`, `skill:close`, `skill:cleanup`. `overlap.sh 290` and `overlap.sh --outside 290` print nothing.

### Footprint

```
files:      scripts/intake.sh, scripts/lock.sh, scripts/github.sh, scripts/cleanup.sh, scripts/live.sh, scripts/doctor.sh, hooks/home-guard.sh, hooks/subagent-model.sh, skills/implement/SKILL.md, skills/plan/SKILL.md, skills/qc/SKILL.md, skills/close/SKILL.md, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo-serve.sh, templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.sbx/codeo-sandbox.sh, templates/containers/.codeo/overlays/cleanup.md, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/codeo-container.sh, .devcontainer/codeo-serve.sh, .devcontainer/codeo-pool.sh, .devcontainer/README.md, .sbx/codeo-sandbox.sh, .sbx/README.md, .codeo/overlays/cleanup.md, docs/handoff.md, docs/troubleshooting.md, docs/home-checkout.md, docs/installing.md, docs/dossier.md, docs/skills.md, docs/release-checklist.md, tests/intake-lease.test.sh, tests/intake.test.sh, tests/lock-verify.test.sh, tests/identity.test.sh, tests/github.test.sh, tests/cleanup.test.sh, tests/cleanup-skill.test.sh, tests/live.test.sh, tests/doctor.test.sh, tests/home-guard.test.sh, tests/subagent-model.test.sh, tests/owner.test.sh, tests/codeo-command.test.sh, tests/codeo-pool.test.sh, tests/cmd-mode.test.sh, tests/sandbox.test.sh, tests/host-launch.test.sh, tests/serve.test.sh, tests/close-removal.test.sh, tests/script-help.test.sh, tests/codeo-help.test.sh, tests/env-allow.tsv, tests/implement-skill.test.sh, tests/plan-skill.test.sh, tests/qc-skill.test.sh, tests/close-skill.test.sh, changelog.d/290.md, docs/plans/2026-12-08-close-authorization-audit-gaps-290.md, docs/first-workflow.md, docs/quickstart.md, skills/cleanup/SKILL.md, tests/live-signal.test.sh, tests/lock.test.sh, tests/manpage.test.sh, docs/plans/2026-12-09-close-authorization-audit-gaps-290-round-2.md
wiki:       none
exclusive:  skill:implement, skill:plan, skill:qc, skill:close, skill:cleanup
sequenced:  beside #308 — tests/sandbox.test.sh, tests/codeo-command.test.sh, tests/host-launch.test.sh, tests/serve.test.sh (Q8); beside #308 — glob:tests/codeo-command.test.sh, glob:tests/codeo-help.test.sh, glob:tests/host-launch.test.sh, glob:tests/sandbox.test.sh, glob:tests/serve.test.sh (Q10); beside #302 — docs/skills.md, glob:docs/skills.md (Q9)
```

## Log

- 2026-12-08 — Q1-Q8 raised · cost: codeo 1.1.0 · 7m · fable-5-2 102k in + 632k cached / 9k out · sonnet-5-5 585k in + 12.2M cached / 92k out
- 2026-12-08 — Q1-Q8 answered; plan drafted for review (`.codeo/290/plan-draft.md`, uncommitted by design) · cost: codeo 1.1.0 · 6m · sonnet-5-5 61k in + 1.5M cached / 53k out
- 2026-12-08 — plan approved and written; footprint committed; Q9-Q10 raised (overlap with #302, #308) · cost: codeo 1.1.0 · 13m · sonnet-5-5 64k in + 2.2M cached / 56k out
- 2026-12-08 — planned: docs/plans/2026-12-08-close-authorization-audit-gaps-290.md · Q9-Q10 answered, leases taken, outcome written; `engineering:*` skills not used (not listed; the plan's Decisions table carries the options) · cost: codeo 1.1.0 · 15m · sonnet-5-5 69k in + 3.2M cached / 61k out
- 2026-12-09 — round 2 after `qc.md` round 1: draft for review at `.codeo/290/plan-draft.md` (uncommitted by design), no question raised; `engineering:*` skills not used (not listed) · cost: codeo 1.1.0 · 3m · fable-5-2 146k in + 1.3M cached / 17k out
- 2026-12-09 — planned: docs/plans/2026-12-09-close-authorization-audit-gaps-290-round-2.md · round 2 approved, footprint pushed, leases held; `engineering:*` skills not used (not listed) · cost: codeo 1.1.0 · 4m · fable-5-2 147k in + 1.6M cached / 18k out · sonnet-5-5 141k in + 349k cached / 3k out
