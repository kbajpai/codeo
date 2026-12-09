# Issue #290 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/290 |
| Branch | `fix/290-close-authorization-audit-gaps-left` |
| Updated | 2026-12-09 |

## Where this stands

Round 1 is graded: the build and the shell suite run, the criteria are mapped, and the independent review is in. Two findings need `/codeo:plan` (one blocking, one for the plan to settle while it is open). Verdict: back to `/codeo:plan`. Nothing is open for the engineer to answer first.

## Questions

None.

## Notes

- `plan.md` carries no `### Round 2` yet, so the six paths outside the footprint are non-blocking (F3). After a second plan round they would block.
- The five failing cases of the whole-suite run fail identically on `origin/main` (a worktree at `39d5bf6`, run this pass): they are the host-wide `sleep` count, not this change (see Suites).
- Out-of-scope follow-ups promised in `implement.md`'s Notes (pinning downloads and base images; `hooks/subagent-model.sh` exiting non-zero without `jq`) are not findings against this change; they are for `/codeo:issue`.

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

## Log

- 2026-12-09 — round 1: build and suite run (five host-wide `sleep`-count cases fail identically on `origin/main`), criteria mapped, opus review in; F1 blocking (the plan's), F2-F8 non-blocking; routed back to `/codeo:plan` · cost: codeo 1.1.0 · 8m · opus-5-5 496k in + 8.2M cached / 33k out · sonnet-5-5 331k in + 2.4M cached / 5k out
