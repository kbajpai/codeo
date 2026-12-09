# Issue #290 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/290 |
| Branch | `fix/290-close-authorization-audit-gaps-left` |
| Updated | 2026-12-09 |

## Where this stands

Round 2 is built: the seven tasks of `docs/plans/2026-12-09-close-authorization-audit-gaps-290-round-2.md` are done, committed and pushed, each task and the whole round passed review, and the build (`true`) passes. QC's F1-F8 are addressed. No question is open. Next: `/codeo:qc`.

## Questions

None. The plan settled the design (Q1-Q10 in `plan.md`), no overlap question was raised at step 2a (`overlap.sh 290` prints nothing after the base merge), and no send-back came in.

## Notes

**Footprint gaps for `/codeo:qc`.** `overlap.sh --outside 290` prints six paths the plan's footprint does not list: `docs/quickstart.md` (Task 4's wording change for the not-signed-in refusal), `docs/first-workflow.md` (the final-review fix that drops the removed older-layout clauses), `skills/cleanup/SKILL.md` (Task 21's skill prose for the removed older-layout branches), `tests/live-signal.test.sh` and `tests/lock.test.sh` (Task 18's owner rows in fixtures a refused record would have broken), and `tests/manpage.test.sh` (named in Task 16 but not in the footprint line). The work needs each of them, so they are the plan's to add, not code to revert. This skill does not edit `plan.md`.

**Findings recorded against the plan's scope, not filed as issues.** Each is promised work to file with `/codeo:issue` in the checkout the role check allows:
- Pin and verify the downloads and base images (the base image by digest, the `gh` apt key's fingerprint, the Claude and Antigravity installers, with a refresh step at every release), starting from `docs/installing.md`'s section "What is downloaded and not verified". This is the C9 follow-up already promised in `plan.md`.
- `hooks/subagent-model.sh` exits non-zero when `jq` is missing; Claude Code treats that as a non-blocking error, so the hook fails open with no notice. The brief for the hook notices covered only the unreadable-config case.
- A foreign or unlabelled legacy-named `codeo-N` container is hidden from `codeo list` and from `rm`/`shell` kind detection, so those say "no container found" while `codeo issue N` refuses with the owner's name; counting every legacy-named container in `host_kinds` and letting `owner_gate` give the verdict would make the three agree.

**Accepted minors** (from the per-task and final reviews, none blocking):
- Task 1: the hosted steal-after-override test is permissive (strengthened in the fix wave).
- Task 5: no test for a non-gate project with an unreadable field list.
- Tasks 6-7: `docs/*` matches nested paths in the CODEOWNERS check, and `set +f` is unconditional.
- Tasks 9-10: `url_norm`'s `tr -d` has no `LC_ALL=C`, and the locale test checks `repo_id`, not `url_norm`.
- Task 11: `redact_stream` does not cover a `/` inside a password, a bare token with no scheme, or scp-style userinfo; the `git.exe` `fetch_sandbox` branch has no credential test.
- Task 14: `container_check` may restart the caller's own container before the volume gate on a `mount=volume` path, and `ensure_tracker` writes before a refusal.
- Task 15: the `override_owner` clause in the image reuse check is dead code.
- Task 16: wording of the same-owner other-repository refusal, and three redundant cases.
- Task 26: the re-check compares issue, login and checkout, not the nonce; the take reports `took` with a warning when the post-hook re-fetch fails.
- Task 29: the `not checking` notice prints on every tool call when `jq` is missing.

**Rulings I made** (in the order made; each with its cost if wrong):
1. Tasks 2-4 reviewed together as one Part A package, since the doc and sentence tasks have no behaviour of their own; costs one broader review if wrong.
2. Doc-only tasks 8, 17, 25, 31 (and the doc follow-ups of task 4) reviewed in the final whole-branch review only; costs one missed wording finding if wrong. The final review did find two stale statements in those pages, fixed in the fix wave.
3. Task 11: read the acceptance criterion literally, so relayed git and docker stderr counts as a message and must be redacted; fix rounds 1 and 2 (`redact_stream`); costs two extra rounds if the criterion was meant to cover only the messages the scripts print themselves.
4. Task 14: the volume gate moves before `docker rm -f`, and one existing test's regex narrows to `^docker (volume rm|rmi)`; the intent of that test (no removal after a failed `rm`) is kept; costs a test edit if wrong.
5. Task 16: a volume owned by the caller but belonging to another repository gets "not yours for this repository, so ask <owner> before removing it" with no removal hint; the owner check keys on `owner_is_mine`, not on `owned`, so an `--override` volume gets "ask <owner>"; costs rewording if wrong.
6. Tasks 19-21 fix rounds: the stale lease header comment, and the skill prose in `skills/close/SKILL.md` and `skills/cleanup/SKILL.md` that still told the agent to delete one-segment live branches, were both treated as Important because the brief named the header comments and an agent would follow the prose.
7. Task 19: a lease whose `by:` is an email loses the signal-check protection and can be taken over by `steal` once its age passes the stale window; accepted because the brief mandates removing the email match; costs a weaker defence for old leases.
8. Task 29: an enforcement regression found in review (a role.sh error in one git segment hid a deny in a later one) was fixed by recording the error, judging every segment, and printing the notice only when nothing was denied.
9. The final review's findings were fixed in one wave (the stale older-layout docs, the steal-refusal quote, the misleading `codeo go` line, the doctor CRLF false-ok, the changelog gaps, the permissive steal test); every other minor was accepted as listed above.
10. Task 33: the codeo-pool hung-host case and four home-launch hung-host cases fail only because of stray `sleep` processes on this host (a host-wide `sleep` count); the codeo-pool case fails the same way on `origin/main`. The home-launch four passed on `origin/main` in one run, so that attribution is probable, not proven; costs a failing case in `/codeo:qc` if it is in fact a regression.

## Outcome

### Round 1 — 2026-12-09

| | |
|---|---|
| Plan | `docs/plans/2026-12-08-close-authorization-audit-gaps-290.md` |
| Tasks | 33 of 33 done in five parts, then one merge commit (`e50dc15`) |
| Build | `true` (the shell suite's build) exits 0 |
| Environment | none configured; no lease taken, nothing deployed |

**Built** (one line per part; the plan's Findings ledger maps every finding to its task):
- **A, identity and lease gates (Tasks 1-4):** `lease take`, `release` and `steal` go through `own_issue_or_die` for an unverified hosted login; the four skills say the lease verbs are refused until the step-0 override is recorded; the pool login's failure names `gh auth login --insecure-storage`; the troubleshooting, handoff, quickstart and container README pages and the `codeo` help and man page follow.
- **B, doctor (Tasks 5-8):** the `board` row judges only the gate project; `ruleset-claims` blocks on `required_signatures`; `codeowners_covers` is last-match-wins.
- **C, launcher, sandbox and CLI (Tasks 9-17):** `LC_ALL=C` on the owner helpers' `tr`; `url_norm` and `redact_url` give one normal form for a repository url with no credentials, and `redact_stream` filters relayed git, docker and sbx stderr; `codeo go` guards its board move; the sandbox checks an existing clone's origin before it creates anything; `rm --force` checks a volume and its image before removing either; images carry `codeo.owner` and `codeo.repo` labels and are reused only for the owner and repository that built them; messages, help and the cleanup fallback follow; the container READMEs document the credential limits, the empty credential volumes and the image check.
- **D, legacy removals (Tasks 18-25):** `lock.sh verify` refuses a record with no owner and no assignee; a lease whose holder is an email is nobody's; `guard_draft` refuses a draft with no owner in its name; `github.sh ref delete`, `cleanup.sh` and `live.sh sweep` leave a one-segment live-signal branch alone; `owner_is_mine` accepts only the caller's login; an unlabelled container or volume is refused and `codeo list` shows it as `unowned`; `os_user` and `os_name` are removed from every copy; the cleanup overlay fallback refuses an unlabelled container.
- **E, take races, queue timing, hook notices, trust boundaries, downloads page, docs and changelog (Tasks 26-33):** the lease file gains a `take: <pid>-<RANDOM>-<epoch seconds>` line, a retry recognises its own landed push, and `took` is preceded by a re-read of origin; the queue refusal says `while the lease is held` and a release stamped in the future gives at most now plus the grace; `home-guard.sh` and `subagent-model.sh` print a `not checking` notice on an abnormal fail-open; `docs/home-checkout.md` names the role guard's overrides as trust boundaries; `docs/installing.md` has "What is downloaded and not verified"; `changelog.d/290.md` carries the `Safe to bump mid-workflow: no` and `Shared state:` headers.

**Documentation pages changed:** `docs/handoff.md`, `docs/troubleshooting.md`, `docs/home-checkout.md`, `docs/installing.md`, `docs/dossier.md`, `docs/skills.md`, `docs/release-checklist.md`, `docs/quickstart.md`, `docs/first-workflow.md`, `.devcontainer/README.md`, the `codeo` man page, `skills/{implement,plan,qc,close,cleanup}/SKILL.md` and `changelog.d/290.md`. `.sbx/README.md` is unchanged: it has no `codeo-<N>` lookup text to edit.

**Base branch merged in** (`sync-main.sh`, commit `e50dc15`): `also changed on main:` #302 (a "How to start this issue" section in issue files), #308 (the tightened test PATH guard in eight more test files) and #324 (agy's plan-mode reviews). Two conflicts, both in test files, resolved keeping both sides: `tests/host-launch.test.sh` (`hl_setup` takes main's `mirror` line and keeps the branch's `sed` link) and `tests/sandbox.test.sh` (the branch's four credential cases stay; main's `system_mirror_leaves_out_the_hidden_names` replaces the branch's same case under its old name). The merge needed no test fixes; 47 test-name patterns, covering every file the merge brought in plus every restricted-PATH file this branch touched, pass apart from the known sleep-count cases.

**Deviations from the plan:**
- Task 11 took two fix rounds, Task 14 one, Task 16 one, Task 19 one, Task 21 one, Task 25 one, Task 29 one, and one final fix wave of six commits (rulings 3-9 above).
- Task 18 and Task 23 changed fixtures that a new refusal made invalid (an `Owner` row in the lock and live-signal fixtures; owner labels and login-named container names in the launcher fixtures); no assertion was weakened.
- Task 28 deleted the `CODEO_DOCKERENV` and `CODEO_CONTAINERENV` rows from `tests/env-allow.tsv` and documented both, as planned.
- The changelog header says "a lease whose holder is an email" in place of the plan's "a lease taken by 1.0.14", because the plugin is at 1.1.0 and both 1.0.14 and 1.1.0 are tags; it also names a container of a non-github, ssh or token-url repository, whose `codeo.repo` label changes form.
- Six paths outside the footprint (see Notes).

**Checks this skill ran** (build only; the suites, criteria and invariants are `/codeo:qc`'s): `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0; `bash tests/run.sh` on the final tree before the base merge failed only in codeo-pool's `t_holder_gives_up_on_a_hung_host_with_exit_5` and four home-launch hung-host cases (a host-wide `sleep` count, ruling 10), and `review-docs` (fixed afterwards in `4d7998d`).

### Round 2 — 2026-12-09
(after plan.md round 2)

The base branch was already contained in the branch (`sync-main.sh`: nothing to merge), so there are no `also changed on` lines; `overlap.sh 290` printed nothing. QC round 1's findings F1-F8 were read against the code before any work: each held, and none was argued back.

**Built** (commits `7077f05..e6640f4`, all pushed):
- Task 1 (F1, `f616305`): `codeowners_covers` counts `/.github/` as owned only when `.github/CODEOWNERS`, `.github/codeo-probe` and `.github/workflows/codeo-probe.yml` are all owned. The three CODEOWNERS texts QC named are tests; `docs/troubleshooting.md` states the rule.
- Task 2 (F2, `40de204`): `resolve_name` in the launcher and in `codeo` leaves a legacy-named container labelled for another login alone; an unlabelled one is still chosen and refused, an unreadable label still stops. `docs/handoff.md` and `changelog.d/290.md` say so.
- Task 3 (F4, F8, `eaaa675`): the `took` header comment, `not_holder_line` for an old lease held by a login, and `check_volume`'s wording for the caller's own volume of another repository.
- Task 4 (F5, `842854c`): the home guard is silent without `jq` in a project with no `role.sh`.
- Task 5 (F6, `8019a90`): the man page and help for `codeo list` name the `unowned` kind and say no repository label is read.
- Task 6 (F7, `3edbe52`): `codeo rm` skips the volume gate when the volume is kept, and records each distinct override owner once.
- Task 7: the whole suite found three failures from this round's own commits (the Task 5 help text named `codeo-<N>` instead of the project placeholder, failing `containers` and `init`; three Task 2 test lines piped into a quiet `grep`, failing `pipefail-safe`); fixed in `e6640f4`.

**Documentation pages changed:** `docs/troubleshooting.md`, `docs/handoff.md`, `changelog.d/290.md`, the `codeo` man page and help. F3 needed no code: the plan round added the six paths to the footprint.

**Build:** the `shell` suite's build is `true`; it exits 0. `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` exit 0. Not a grade: `bash tests/run.sh` ends with only the five host-wide `sleep`-count cases failing (`codeo-pool`, `home-launch`), the same five that fail on `origin/main`.

**Deviations from the plan:**
- Task 1 changed `codeowners_pattern_regex` so a pattern ending `/*` matches direct children only (GitHub's reading). The plan said the function stayed as it was, but its own test (`.github/* @a` lacks `/.github/`) cannot pass otherwise.
- Tasks 2, 3, 4 and 6 each adapted one existing test that asserted the behaviour the plan reverses (`container_made_before_owners_is_refused_with_the_inspect_hint`, `t_go_names_the_refusal_when_the_started_container_is_not_the_callers`, `volume_refusal_names_removal_only_for_the_callers_own`, the no-`jq` home-guard case, `t_rm_refuses_a_foreign_volume_before_removing_the_container`); each task's reviewer judged the adaptation faithful.
- With the volume kept, `codeo rm` also removes the container's own image ungated, as the plan's rule says only volume removal passes the gate.

**Accepted minors** (reviewers, not fixed): the `ruleset-review` page does not say a final `/*` owns direct children only; two Task 2 tests pin existing behaviour or omit the label read; no comment says the kept-volume image removal is ungated; the `list` help says the owner label is "your GitHub login", slightly narrower than the code; `--override` no longer reaches a legacy-named container labelled for another login (documented).

**Deployed revision:** none; the project has no shared environment.


## Log

- 2026-12-09 — implemented: 33 tasks, one fix wave, base merged (`e50dc15`), Part D and E decisions as in `plan.md`; leases `skill:implement`, `skill:plan`, `skill:qc`, `skill:close` and `skill:cleanup` stay held for `/codeo:qc` · cost: codeo 1.1.0 · 18m · sonnet-5-5 66k in + 2.9M cached / 11k out
- 2026-12-09 — round 2 implemented: 7 tasks, one fix commit, final review clean, build passes · cost: codeo 1.1.0 · 78m · sonnet-5-5 899k in + 23.5M cached / 95k out
