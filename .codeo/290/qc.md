# Issue #290 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/290 |
| Branch | `fix/290-close-authorization-audit-gaps-left` |
| Updated | 2026-12-09 |

## Where this stands

Round 2 is graded: the build and the shell suite run, the criteria are mapped, and the independent review is in. Two findings are the plan's and six are `/codeo:implement`'s or noted; none is blocking, and round 1's blocking finding is fixed. Verdict: clear, forward to `/codeo:close`. Nothing is open for the engineer to answer first.

## Questions

None.

## Notes

- `plan.md` has a `### Round 2`, so a path outside the footprint blocks from here on; `overlap.sh --outside 290` prints nothing this round.
- The five failing cases of the whole-suite run fail identically on `origin/main` (checked in round 1 in a worktree at `39d5bf6`): the host-wide `sleep` count, not this change.
- Out-of-scope follow-ups promised in `implement.md`'s Notes (pinning downloads and base images; `hooks/subagent-model.sh` exiting non-zero without `jq`; a foreign or unlabelled legacy-named `codeo-N` hidden from `list` and `rm` detection) are not findings against this change; they are for `/codeo:issue` in a checkout the role check allows.

## Outcome

### Round 1 — 2026-12-09

Graded base: 39d5bf6051cf091c2a45a0f6695020ae8fa92cbb

The branch already contained `origin/main` (`sync-main: the branch already contains origin/main`), so there is no `Behind:` line. The graded tree is `23eb358` (the implement dossier commit, on `e50dc15`'s merge of `main`). `overlap.sh 290` printed nothing (exit 0).

**Scope** (`scope.sh origin/main HEAD`, exit 0):

```
scope: suite shell needed for unclassified paths:
  .codeo/290/implement.md  .codeo/290/init.md  .codeo/290/issue.md  .codeo/290/plan.md
  changelog.d/290.md  templates/containers.manifest  templates/containers/.codeo/overlays/cleanup.md
  templates/containers/.devcontainer/{codeo,codeo-container.sh,codeo-pool.sh,codeo-serve.sh,codeo.1}
  templates/containers/.sbx/codeo-sandbox.sh
suite.shell=true
```

No environment is configured (`.environment.resource` is absent): step 9 does not apply and this round says nothing about one.

**Build.** The `shell` suite's build is `true`; it exits 0.

**Suites.** `bash tests/run.sh` on the graded tree ends `failed: codeo-pool.test.sh home-launch.test.sh`, exit 1, with exactly these five cases failing:

```
FAIL t_holder_gives_up_on_a_hung_host_with_exit_5: 2 sleep process(es) left behind   (codeo-pool)
FAIL t_a_hung_docker_host_is_abandoned_and_the_next_host_starts: 2 sleep process(es) left behind
FAIL t_every_host_hung_exits_3: 2 sleep process(es) left behind
FAIL t_a_hung_host_in_ping_is_listed_not_waited_for: 2 sleep process(es) left behind
FAIL t_bounded_never_runs_the_callers_exit_trap: 2 sleep process(es) left behind   (home-launch)
```

Root cause (Phase 1): each case counts host-wide `sleep` processes before and after, and `pgrep -a sleep` on this host shows stray `sleep 15`, `sleep 5`, `sleep 1` processes that are not the test's own. To attribute them, `bash tests/run.sh codeo-pool` and `bash tests/run.sh home-launch` were run in a fresh worktree of `origin/main` (`39d5bf6`) this pass and fail with the same five cases and the same message. They are not this change's. Every other file in the suite prints `all cases passed`.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Each requirement is implemented with a test, or closed in the plan with a reason recorded | The plan's `## Findings ledger` maps every finding to a task or a reason; tests per task (for example `tests/doctor.test.sh` `doctor_codeowners_*`, `tests/owner.test.sh` `cases=(...)`, `tests/intake-lease.test.sh` hosted and `take:` cases); `plan.md` Q6-Q7 record the closed findings | met — every requirement has a test or a recorded reason; one implemented requirement is defective (F1, `codeowners_covers`), which is why the round routes back |
| 2 | A hosted `lease take` or `steal` with an unverified login is refused | `scripts/intake.sh:1011-1012` gates `take`, `release` and `steal` through `own_issue_or_die`; `tests/intake-lease.test.sh` `hosted_take_with_another_logins_override_refuses` and the hosted `take`/`release`/`steal` cases; the whole file passes in the suite run | met |
| 3 | A `CODEO_REPO_URL` carrying credentials produces no label or message containing them | `tests/owner.test.sh` `credentials_in_the_repo_url_never_reach_a_label_or_a_message`, `redact_url_drops_userinfo`, `repo_id_gives_one_label_for_equivalent_spellings`; `tests/sandbox.test.sh` `issue_clone_failure_shows_no_credentials`, `issue_fetch_failure_shows_no_credentials`, `issue_create_failure_shows_no_credentials`, `end_fetch_failures_show_no_credentials`; serve and codeo-command credential cases; all pass in the suite run | met — the reviewer found no leak in labels, messages or relayed stderr (the limits below are recorded in `implement.md`) |
| 4 | After the legacy fallbacks are removed, an unlabelled container or volume is refused or reported, and the docs say so | `tests/owner.test.sh` `unlabeled_container_is_refused`, `unlabeled_volume_is_refused_even_when_rebuilding`, `a_label_naming_the_os_user_is_not_mine`; `tests/codeo-command.test.sh` `t_list_rows` (shows `unowned`); `docs/handoff.md` Legacy fallbacks table, `docs/troubleshooting.md`, `.devcontainer/README.md` | met |
| 5 | #194's deferred child findings each have a recorded decision | `plan.md` Q7 and the plan's `## Findings ledger` (each #194 child finding: fixed with a task, accepted and documented, or closed with a reason) | met |
| 6 | The suite passes | `bash tests/run.sh` on the graded tree: every file passes except the five host-wide `sleep`-count cases above, which fail identically on `origin/main` in a worktree run this pass | met — for this change; the suite exits 1 on this host from those five pre-existing, environmental cases alone |

**Footprint.** `overlap.sh --outside 290` prints six paths: `docs/first-workflow.md`, `docs/quickstart.md`, `skills/cleanup/SKILL.md`, `tests/live-signal.test.sh`, `tests/lock.test.sh`, `tests/manpage.test.sh`. See F3.

**Documentation.** Pages touched or moved: `docs/handoff.md`, `docs/troubleshooting.md`, `docs/home-checkout.md`, `docs/installing.md`, `docs/dossier.md`, `docs/skills.md`, `docs/release-checklist.md`, `docs/quickstart.md`, `docs/first-workflow.md`, `.devcontainer/README.md`, the `codeo` man page and help, five skills, and `changelog.d/290.md`. A scan of every added doc line for issue numbers and for "now", "no longer", "yet" and "still" found only present-tense uses ("still prints what the other program shows", "never later than now", "no branch still carries its dossier"); none states history. Findings F5 and F6 below are statements the code does not match. No diagram changed, and the project has no wiki module or wiki rules (`overlay.sh qc wiki-rules` exits 3).

**Independent review** (opus, `QC review:`, the issue's criteria only, range `39d5bf6..HEAD`): no Critical findings; assessment "With fixes", for two Important findings and six Minor ones, classified below. Strengths it named: the hosted lease gate at one choke point that fails closed; the `take:` nonce and the pre-`took` re-check; redaction on every relayed-stderr surface with `pipefail` preserving exit statuses; bash 3.2 safe constructs; `rm_volume_gate` on every removal path.

**Findings**

- **F1 — blocking — `/codeo:plan`'s.** `scripts/doctor.sh:194-216` `codeowners_covers` tests `/.github/` only through the single file `.github/CODEOWNERS`, so it reports `ruleset-review` ok for a CODEOWNERS that leaves `.github/` unowned: `/.github/CODEOWNERS @a`, `CODEOWNERS @a`, and `/.github/ @a` followed by an ownerless `/.github/workflows/` each return covered (the reviewer ran the function on all three; the code was read this pass and bears it out). The base version rejected all three. The code does what the plan's Task 7 says (the representative-file rule is the plan's Interfaces text), so the plan was wrong: a security check now passes where it should fail, in the area the issue names ("doctor's ... `codeowners_covers` gaps"). Fix: `/.github/` is owned only when a deeper file (for example `.github/workflows/x.yml`) is owned as well; add the three CODEOWNERS texts above as tests.
- **F2 — non-blocking — `/codeo:plan`'s, to settle in the same round.** `templates/containers/.devcontainer/codeo-container.sh:327-342` `resolve_name` falls to the legacy-named container whoever owns it, so Bob's `codeo-12` (labelled `bob`) stops Alice's `codeo issue 12`, and Bob's `codeo-home` stops Alice's `codeo home`, where `--override` does not exist; `host_kinds`, `local_has` and serve's `legacy_is_mine` ignore it, so those three report "missing" and then the container script refuses. The code does what Task 23 says and `implement.md`, the changelog and the handoff table state it, but the base deliberately did not pick up another owner's labelled container (`labelled_legacy_of_another_owner_is_not_picked_up`, flipped here). Not blocking because the refusal is safe and documented, and the engineer may accept it; it is the plan's because Task 23 prescribed it. Fix: fall through to the login-named container when the legacy one is labelled for another owner, and keep refusing an unlabelled one.
- **F3 — non-blocking — `/codeo:plan`'s.** The six paths above are outside the footprint. Each was needed (Task 4 wording, Task 21 skill prose, Task 18 fixtures, a final-fix-wave doc, and a Task 16 test the plan named but the footprint omitted); only a plan round can add them. Blocking from a second round on.
- **F4 — non-blocking — `/codeo:implement`'s.** `scripts/intake.sh:69-70` header says `took` prints only after a re-read finds the lease still the caller's; when the re-read fetch fails, `took_lease` warns and prints `took` anyway. Fix the comment (add "when origin can be reached") or fail closed.
- **F5 — non-blocking — `/codeo:implement`'s.** `hooks/home-guard.sh:257-260`: the missing-`jq` notice fires before the project and `role.sh` lookup, so it prints in every project, while `docs/installing.md` ("A guard that fails open says so") says a project with no `role.sh` stays silent. Make the code or the page agree.
- **F6 — non-blocking — `/codeo:implement`'s.** `templates/containers/.devcontainer/codeo.1:63` and the `codeo list` help say it lists "the caller's containers and sandboxes only: those of your GitHub login and this repository"; the code also lists `unowned` rows and does not check `codeo.repo`; the man page and help omit the `unowned` kind (the container README has it).
- **F7 — non-blocking — `/codeo:implement`'s.** `cmd_rm` runs `rm_volume_gate` even when `keep_volume=1`, so an unlabelled same-named volume blocks removing an owned, bind-mounted container, and a second override owner found at the volume is not recorded because `commit_override` already set `override_recorded=1`.
- **F8 — non-blocking — `/codeo:implement`'s.** `scripts/intake.sh:808-815` `not_holder_line` says "no login holds it ... take it over with steal" for any old lease without `checkout:`, including one whose `by:` is another login (that login still holds it); condition it on `by` containing `@`. Also `codeo-container.sh` `check_volume` words the caller's own volume of another repository as "ask <you>".

Declined to judge by the reviewer, recorded here: the trust model of a verified `lease take` for an issue the lock does not name (pre-existing); `CODEO_OWNER` as authentication, shared 24-character slugs and sandbox owners (out of scope in the issue); C9 pinning (closed with a recorded reason); VS Code containers with no label (recorded "no code; documented"); git progress output hidden once piped through `redact_stream`; `redact_stream` over-redaction; a token containing `/`; `url_norm` turning a port into a path segment; legacy-builder progress on stdout; the changed `codeo.repo` label form, documented in the changelog.

No issue was filed by this pass.

**Routing.** F1 is blocking and is the plan's: the code matches Task 7, and the task's rule leaves a security check passing for an unowned `.github/`. The change does not merge as it stands, so it goes back to `/codeo:plan` to correct Task 7 (and to decide F2 and F3 in the same round); F4-F8 are `/codeo:implement`'s once the plan round is done, or can ride the same round. No environment is configured, so there is no lease to release, and the five `skill:` leases stay held.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-09

Graded base: 39d5bf6051cf091c2a45a0f6695020ae8fa92cbb

The branch already contained `origin/main` (`sync-main: the branch already contains origin/main`), so there is no `Behind:` line. The graded tree is `f0250d9` (the round-2 implement dossier commit). `overlap.sh 290` printed nothing (exit 0).

**Scope** (`scope.sh origin/main HEAD`, exit 0):

```
scope: suite shell needed for unclassified paths:
  .codeo/290/implement.md  .codeo/290/init.md  .codeo/290/issue.md  .codeo/290/plan.md  .codeo/290/qc.md
  changelog.d/290.md  templates/containers.manifest  templates/containers/.codeo/overlays/cleanup.md
  templates/containers/.devcontainer/{codeo,codeo-container.sh,codeo-pool.sh,codeo-serve.sh,codeo.1}
  templates/containers/.sbx/codeo-sandbox.sh
suite.shell=true
```

No environment is configured (`.environment.resource` is absent): step 9 does not apply and this round says nothing about one.

**Build.** The `shell` suite's build is `true`; it exits 0.

**Suites.** `bash tests/run.sh` on the graded tree ends `failed: codeo-pool.test.sh home-launch.test.sh`, exit 1, with exactly these five cases failing:

```
FAIL t_holder_gives_up_on_a_hung_host_with_exit_5: 2 sleep process(es) left behind   (codeo-pool)
FAIL t_a_hung_docker_host_is_abandoned_and_the_next_host_starts: 2 sleep process(es) left behind
FAIL t_every_host_hung_exits_3: 2 sleep process(es) left behind
FAIL t_a_hung_host_in_ping_is_listed_not_waited_for: 2 sleep process(es) left behind
FAIL t_bounded_never_runs_the_callers_exit_trap: 2 sleep process(es) left behind   (home-launch)
```

These are the same five cases, with the same message, that round 1 ran in a fresh worktree of `origin/main` (`39d5bf6`) and found failing there too: each counts host-wide `sleep` processes before and after, and stray ones from other sessions on this host are not the test's own. Every other file in the suite passes (the first run of this round's suite, before `e6640f4`, also failed `containers`, `init` and `pipefail-safe`; `/codeo:implement` fixed those and this run is the one graded). Not re-run here: the worktree attribution, since the five cases and their message are unchanged from round 1.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | Each requirement is implemented with a test, or closed in the plan with a reason recorded | The first plan's `## Findings ledger`; per-task tests (for example `tests/doctor.test.sh` `doctor_codeowners_github_needs_the_whole_directory`, `tests/owner.test.sh`, `tests/intake-lease.test.sh`, `tests/codeo-command.test.sh`); `plan.md` Q6-Q7 record the closed findings; the plan's round 2 and `implement.md` round 2 | met — F1 of round 1, the one defective requirement, is fixed (below) |
| 2 | A hosted `lease take` or `steal` with an unverified login is refused | `scripts/intake.sh` gates `take`, `release` and `steal` through `own_issue_or_die`; `tests/intake-lease.test.sh` hosted cases; the file passes in the suite run | met |
| 3 | A `CODEO_REPO_URL` carrying credentials produces no label or message containing them | `tests/owner.test.sh` `credentials_in_the_repo_url_never_reach_a_label_or_a_message`, `redact_url_drops_userinfo`; `tests/sandbox.test.sh` clone/fetch/create failure cases; serve and codeo-command credential cases; all pass in the suite run; the reviewer checked every relayed-stderr surface | met |
| 4 | An unlabelled container or volume is refused or reported, and the docs say so | `tests/owner.test.sh` `unlabeled_container_is_refused`, `unlabeled_volume_is_refused_even_when_rebuilding`; `tests/codeo-command.test.sh` `t_list_rows` (`unowned`); `docs/handoff.md` Legacy fallbacks, `docs/troubleshooting.md`, `.devcontainer/README.md` | met |
| 5 | #194's deferred child findings each have a recorded decision | `plan.md` Q7 and the plan's `## Findings ledger` | met |
| 6 | The suite passes | `bash tests/run.sh` on the graded tree: every file passes except the five host-wide `sleep`-count cases above, which fail identically on `origin/main` (round 1) | met — for this change; the suite exits 1 on this host from those five environmental cases alone |

**Round 1's findings.** F1 (blocking in round 1) — fixed by `f616305`: `/.github/` is owned only when `.github/CODEOWNERS`, a file directly in `.github/` and a file under `.github/workflows/` are all owned; this pass ran `codeowners_covers /.github/` on `/.github/CODEOWNERS @a`, `CODEOWNERS @a`, `/.github/ @a` then ownerless `/.github/workflows/`, and `* @a` then ownerless `/.github/workflows/*.yml`: all four read as lacking; `/.github/ @a`, `.github/** @a`, `**/.github/ @a` and `.github @a` read as covered. F2 — fixed by `40de204` (a legacy-named container labelled for another login is left alone; the reviewer checked `resolve_name` against `host_kinds`, serve's `legacy_is_mine`, pool's `local_has` and `cmd_list`). F3 — the footprint now covers the six paths (`overlap.sh --outside 290` prints nothing). F4 and F8 — fixed by `eaaa675`; F5 — `842854c`; F6 — `8019a90`; F7 — `3edbe52`.

**Footprint.** `overlap.sh --outside 290` prints nothing (exit 0).

**Documentation.** Pages touched or moved: `docs/troubleshooting.md` (`ruleset-review`), `docs/handoff.md` (Legacy fallbacks), `changelog.d/290.md`, the `codeo` man page and help, plus round 1's pages. A scan of every line this round added under `docs/` and the changelog for issue numbers and for "now", "no longer", "yet" and "still" found only the changelog fragment's closing `(#290)` and its "no longer accepts", which is its history by nature; none states history in a page. No diagram changed; the project has no wiki module or wiki rules (`overlay.sh qc wiki-rules` exits 3). Findings F3 and F4 below are statements a page or template does not match.

**Independent review** (opus, `QC review:`, the issue's criteria only, range `39d5bf6..f0250d9`): no Critical findings; assessment "With fixes", for two Important findings and six Minor ones, classified below. Strengths it named: the hosted lease gate at one choke point; consistent legacy-owner handling across `codeo`, the launcher, serve and pool; credential redaction on every relayed surface with `pipefail` preserving exit statuses; image labels with owner and repository; `commit_override` recording each distinct owner.

**Findings**

- **F1 — non-blocking — `/codeo:plan`'s.** `templates/containers/.devcontainer/codeo:1963` and `:2020`: `cmd_rm` runs `container_check`, which restarts a running container or starts a stopped one, before `rm_volume_gate` reads the volume, so a refusal over a volume with no owner label, or another owner's, ends a shell or agent session first and the message still says `nothing was touched`. The code does what the first plan's Task 14 says (the gate before the `docker volume rm` lines); the plan did not order the gate against the check, so the plan was wrong. Not blocking: nothing is removed, no data is lost, the refusal tells the caller how to remove the volume by hand, and it needs the caller's own container on an unlabelled or foreign volume. Fix: when `/workspaces` is mounted from the volume of the container's name, call `rm_volume_gate` before `container_check`, with a call-order test (no `start` or `restart` before the refusal).
- **F2 — non-blocking — `/codeo:plan`'s.** `scripts/doctor.sh:197-222`: `/.github/` is judged through three sample files, so an ownerless line for a real file the samples do not match leaves `/.github/` read as owned: `/.github/ @a` then ownerless `/.github/dependabot.yml`, `/.github/ @a` then ownerless `*.md`, `* @a` then ownerless `/.github/workflows/*.yaml`; the reverse also holds (an ownerless `*.yml` makes `/.github/` read as lacking an owner when the repository has no `.yml` file there). The code does what Task 1 specifies. Not blocking: the base version accepted all of these too (it modelled no precedence at all), so the check is stricter than before; the plan's sample-file rule is the limit. Fix: test the real files under `.github` on the base branch as well as the samples, and word the failure as "is not owned" rather than "lacks an entry".
- **F3 — non-blocking — `/codeo:implement`'s.** `.devcontainer/README.md:748` (and its template) says a volume of another owner, repository or branch is refused with `…; not reused: docker volume rm <name> once nothing in it is needed`; `check_volume` now ends the message three ways (`it is yours, for another repository, so docker volume rm …`, `it is yours, so docker volume rm …`, `it is not yours for this repository, so ask <owner> before removing it`).
- **F4 — non-blocking — `/codeo:implement`'s.** `templates/containers/.devcontainer/codeo.1:63` and the `codeo list` help at `templates/containers/.devcontainer/codeo:3010` write `\fBcodeo\-\fIN\fR` where the rest of the page uses `\fB@CODENAME@\-\fIN\fR`, so a project with another codename reads a wrong name; `tests/containers.test.sh`'s name scan does not see the escaped form.

Not findings: `serve`'s `label_is_mine` and pool's `local_has` lowercase with a locale-dependent `tr` (lines this change did not touch; the issue's locale item is `owner_slug`, which both fix); the new `repo_id` label form for non-GitHub and `ssh://` URLs (the changelog fragment states it); the missing-`jq` notice printing on every guarded call in a project with `role.sh` (the page says it does); `git` and `sbx` progress output hidden once piped through `redact_stream` (a recorded trade-off). Declined to judge by the reviewer, recorded here: a hosted session taking a lease after its own recorded `verify --override` (the plan's Q4); two logins sharing a 24-character slug, and sandboxes carrying no owner (out of scope in the issue); VS Code-opened containers refused until removed by hand, and a user's own unlabelled volume removable only by hand (the acceptance criterion asks for exactly this, and the docs say so).

No issue was filed by this pass.

**Routing.** No finding is blocking: F1 and F2 are the plan's and F3 and F4 are `/codeo:implement`'s, all four small and none changing whether the change meets the criteria; round 1's blocking finding is fixed and tested. There is no environment, so there is no lease to release; the five `skill:` leases are released by `/codeo:close`. The change goes forward; F1-F4 go to `/codeo:triage` as loose ends, or to `/codeo:implement` first if the engineer wants them in this pull request.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-09 — round 1: build and suite run (five host-wide `sleep`-count cases fail identically on `origin/main`), criteria mapped, opus review in; F1 blocking (the plan's), F2-F8 non-blocking; routed back to `/codeo:plan` · cost: codeo 1.1.0 · 8m · opus-5-5 496k in + 8.2M cached / 33k out · sonnet-5-5 331k in + 2.4M cached / 5k out
- 2026-12-09 — round 2: build and suite run (five host-wide `sleep`-count cases fail identically on `origin/main`), criteria mapped, opus review in; round 1's F1 fixed, F1-F4 non-blocking (two the plan's, two `/codeo:implement`'s); verdict clear, forward to `/codeo:close` · cost: codeo 1.1.0 · 9m · opus-5-5 416k in + 6.1M cached / 29k out · sonnet-5-5 42k in + 2.3M cached / 10k out
