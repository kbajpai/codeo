# Issue #677 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/677 |
| Branch | `fix/677-gate-cannot-merge-solo-repository` |
| Updated | 2026-12-26 |

## Where this stands

Round 2 is graded: no blocking finding. Verdict clear; next is `/codeo:close`, then the host merge run.

## Questions

## Notes

- Later work, not filed: `authz.test.sh`, `manpage.test.sh` and `worktree-pool.test.sh` fail on `main` at `a624fb84`. A title search of 60 open issues found none about them.
- Later work, not filed: after the gate's bypass check, re-read `origin/main` and the head before an admin merge (F10, F14), in gate and release.
- Later work, not filed: judge a required check by its newest run per name and app, and decide on `skipped` and `neutral` (F11).
- Later work, not filed: document or refuse classic protection that includes administrators (F12), and treat an unreadable read in the bypass check as infrastructure, not as a refusal (F13).

## Outcome

### Round 1 — 2026-12-26

Graded base: a624fb84d01cf99a61970b5455cde831dc79bdc4

#### Scope and sync

`sync-main.sh --abort-on-conflict` exit 0: `sync-main: the branch already contains origin/main`. `overlap.sh 677` and `overlap.sh --outside 677` printed nothing, exit 0. Graded head: `2b6b7678`.

`scope.sh origin/main HEAD` exit 0, no `deploy=` line:

    suite.containers=true
    suite.shellcheck=true
    suite.tests=true
    suite.mac=true

Each was "needed for unclassified paths": `.codeo/677/implement.md`, `init.md`, `issue.md`, `plan.md`, `.github/CODEOWNERS`, `changelog.d/677.md`.

#### Build and suites

Every suite's `build` is `true`: rc 0.

| Suite | Command | Result |
|---|---|---|
| containers | `bash scripts/containers.sh --check` | rc 0, 22 `ok` lines, the last `containers: ok .sbx/codeo-sandbox.sh` |
| shellcheck | `bash tools/shellcheck.sh` | rc 0, no output |
| tests | `bash tests/run.sh` | rc 1: `failed: authz.test.sh manpage.test.sh worktree-pool.test.sh` (178 test files) |
| mac | `bash tests/mac-check.sh` | rc 1 **on Linux aarch64, not macOS**: `failed: worktree-pool.test.sh`; every `bash -n` line `ok` |

The three failing files fail the same way on a detached checkout of the base, `a624fb84`, run in this pass (`bash tests/run.sh authz manpage worktree-pool`):

- `FAIL release_approvers_gate: sde denied release: want [1], got [0]`
- `FAIL case_mandoc_lint_is_silent: …/codeo.1: exit 1, 3 message(s)` (a `.TH` page line over 80 bytes)
- `FAIL (t_worktree_lifecycle_and_isolation): role.sh returned 'stray', want 'issue:42'`

They are pre-existing, not from this diff. The mac suite has not run on macOS: `ssh studio.lan` failed with `Host key verification failed`.

#### Acceptance criteria

The tests use stubbed `gh`. The live merge proof of the first criterion is the host merge run at `/codeo:close` (plan.md Q2).

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Solo repo requiring 1 approval: `gate run` merges and the proof comment records the bypass | met (on stubs) | `gate-solo`: `t_solo_run_merges_with_admin_and_records_it`. See F2 for a setup that is refused |
| 2 | Not used with a second push user on any page, a failed or 403 read, `team`, or `requireApproval` | met | `gate-bypass`: `t_second_pusher_on_page_two`, `t_collaborators_403`, `t_team_configured`, `t_require_approval`; `gate-solo`: `t_trusted_base_config_with_team_stops_after_pending` |
| 3 | Unresolved thread, `CHANGES_REQUESTED`, another required check failing or pending, or a gate bypass actor stops the merge | not met | F1: an app-pinned classic-protection check can be pending and the bypass still granted. The other cases hold: `t_unresolved_thread_on_page_two`, `t_changes_requested`, `t_required_check_*`, `t_gate_ruleset_has_bypass_actor` |
| 4 | Refused before any suite, no `pending`, label kept, `next` continues | met | `gate-solo`: `t_blocked_run_refused_before_suites`, `t_next_skips_blocked_and_runs_the_next`, `t_next_skips_on_*` |
| 5 | `--no-merge` and `--dry-run` validate an unapproved pull request | met | `gate-solo`: `t_no_merge_and_dry_run_validate_unapproved` |
| 6 | Tests cover these cases, and `docs/gate.md` describes the behaviour | not met | Listed cases are tested (gaps: F5, F6). `docs/gate.md` states something untrue about pinned checks (F1), also F3, F4, F7 |

#### Documentation check

`docs/gate.md`, `docs/configuration.md` and `changelog.d/677.md` changed. Untrue or overstated sentences are in F1, F2, F3, F4 and F7. A search of the other `docs/` pages and `README.md` for release merge and admin bypass text (`docs/handoff.md`, `docs/release-checklist.md`) found nothing this change makes wrong. No `wiki` module.

#### Review

One independent Claude reviewer (opus), given the criteria, base and head. It found no Critical issue, no merge without a fresh check, no new queue stall and no regression without a review rule. It reports that removing each of the five check sites in `gate.sh` in turn made `gate-solo` fail.

#### Findings

**F1 — blocking, `/codeo:plan`. The app pin of a classic-protection check is ignored.** `lib/gate-bypass.sh` step 6 reads `.protection.required_status_checks.contexts` and gives each entry `app: null`, so any commit status of that name satisfies it; `.checks[].app_id` is not read. The reviewer reproduced it: a classic check `sec` pinned to app 15368 with only a commit status `sec=success` returns 0 with `GATE_BYPASS=1`. Where classic protection does not enforce admins, `--admin` (or the REST merge in release) then skips the unmet check. `docs/gate.md` says "A check pinned to an app must be reported by a check run of that app". Root cause: the plan's condition 6 names `.contexts` only, and the code follows it.

**F2 — non-blocking, `/codeo:plan`. A `pull_request` rule that demands no review counts as the review rule.** `lib/gate-bypass.sh`, the `reviews` definition, ignores the rule's parameters. `.github/rulesets/main-checks.json` and its template are active in the file, have 0 approvals and no bypass actor, so a solo repo with that ruleset enforced is refused with "no admin bypass of the required review". The reviewer reproduced it on the all-green fixture. It errs on the safe side, and it does not arise here while `main-checks` is disabled live (reviewer's read of GitHub). It also makes "Re-run the same command once CI has finished" (`docs/gate.md`) untrue for such a repo. The plan defines a review ruleset this way.

**F3 — non-blocking, `/codeo:plan`. Bypassable rules are allow-listed by type, not parameters.** `strict_required_status_checks_policy: true` in a bypassable ruleset is skipped unchecked (reviewer reproduced `GATE_BYPASS=1`), which overstates the `docs/gate.md` row "The bypass skips nothing unchecked". The plan's condition lists types only.

**F4 — non-blocking, `/codeo:implement`. An approval withdrawn during a `requireApproval` run leaves `pending`.** `recheck_moved` calls `gate_refuse` before `pr_bypass_check` is reached. The behaviour predates this change; the new sentence "after it, `codeo/gate` becomes `error` with the reason" is broader than the code.

**F5 — non-blocking, `/codeo:implement`. Some guards have no test.** The reviewer's edits to `lib/gate-bypass.sh` left `gate-bypass` green: `any` to `all` for a second review ruleset and for a second `codeo/gate` ruleset with a bypass actor, removing the head-moved-during-check-read refusal, removing the GraphQL `errors` check on threads, and accepting `exempt`.

**F6 — non-blocking, `/codeo:implement`. The `github`-mode relaxation in release has no test.** Deleting `[[ $mode != github ]] || require_gate=false` leaves `release-runner` green (reviewer).

**F7 — non-blocking, `/codeo:plan`. The `github`-mode release the docs describe cannot complete with the shipped gate.** Release step 5 runs `gate.sh run <PR> --no-merge`, and `cmd_run` requires mode `local` for anything but `--dry-run`. "no status when it is `github`" is reachable only through `CODEO_RELEASE_GATE_CMD`.

**F8 — non-blocking, `/codeo:plan`. The proof comment says "only account with push access".** The guard ignores pushers whose type is not `User`, so the sentence can be untrue. The plan dictates the string.

**F9 — non-blocking, `/codeo:implement`. Release uses a gate mode read before the long gate run** for the `success` or `error` status after approval; a mode switched meanwhile is not seen.

#### Routing

F1 is blocking and the plan's: it must say that classic-protection checks are read with their app ids (`.checks[]`) and that a pinned one needs a check run of that app, with a test. F2 edits the same function and is worth settling in the same plan round, with F3, F7 and F8.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-26

Graded base: a624fb84d01cf99a61970b5455cde831dc79bdc4

#### Scope and sync

`sync-main.sh --abort-on-conflict` exit 0: `sync-main: the branch already contains origin/main`. `overlap.sh 677` and `overlap.sh --outside 677` printed nothing, exit 0. Graded head: `7b6ee247`.

`scope.sh origin/main HEAD` exit 0, no `deploy=` line: `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`, each "needed for unclassified paths" (the `.codeo/677/` files, `.github/CODEOWNERS`, `changelog.d/677.md`).

#### Build and suites

Every suite's `build` is `true`; there is nothing else to build.

| Suite | Command | Result |
|---|---|---|
| containers | `bash scripts/containers.sh --check` | rc 0, 22 `ok` lines |
| shellcheck | `bash tools/shellcheck.sh` | rc 0, no output |
| tests | `bash tests/run.sh` | rc 1: `failed: authz.test.sh manpage.test.sh worktree-pool.test.sh` (178 test files) |
| mac | `bash tests/mac-check.sh` | rc 1 **on Linux aarch64, not macOS**: `failed: worktree-pool.test.sh` |

The three failing files fail with the same messages on a clone of the base checked out at `a624fb84` in this pass (`bash tests/run.sh authz manpage worktree-pool`, rc 1). They are not from this diff. The mac suite has not run on macOS.

#### Acceptance criteria

The tests use stubbed `gh`. The live merge proof of the first criterion is the host merge run at `/codeo:close` (plan.md Q2). A read-only run of the library against the open PR #678 returned `bypass=1`, so it parses this repository's live answers.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Solo repo requiring 1 approval: `gate run` merges and the proof comment records the bypass | met (on stubs) | `gate-solo`: `t_solo_run_merges_with_admin_and_records_it`. F11 names passing PRs that are still refused |
| 2 | Not used with a second push user on any page, a failed or 403 read, `team`, or `requireApproval` | met | `gate-bypass`: `t_second_pusher_on_page_two`, `t_collaborators_403`, `t_team_configured`, `t_require_approval`; `gate-solo`: `t_trusted_base_config_with_team_stops_after_pending` |
| 3 | Unresolved thread, `CHANGES_REQUESTED`, another required check failing or pending, or a gate bypass actor stops the merge | met | `gate-bypass`: `t_unresolved_thread_on_page_two`, `t_changes_requested`, `t_required_check_failing`, `t_required_check_pending`, `t_classic_check_pinned_to_app`, `t_gate_ruleset_has_bypass_actor` |
| 4 | Refused before any suite, no `pending`, label kept, `next` continues | met | `gate-solo`: `t_blocked_run_refused_before_suites`, `t_next_skips_blocked_and_runs_the_next`, `t_next_skips_on_*`. F12 is a setup where this does not hold |
| 5 | `--no-merge` and `--dry-run` validate an unapproved pull request | met | `gate-solo`: `t_no_merge_and_dry_run_validate_unapproved` |
| 6 | Tests cover these cases, and `docs/gate.md` describes the behaviour | met | The three files above passed in the full run. One `docs/gate.md` sentence is too broad (F12) |

#### Documentation check

`docs/gate.md`, `docs/configuration.md` and `changelog.d/677.md` changed. A search of `docs/release-checklist.md`, `docs/troubleshooting.md` and `docs/handoff.md` for review and bypass text found nothing this change makes wrong. No `wiki` module. The one overstated sentence is in F12.

#### Round 1 findings

- F1 (blocking in round 1), fixed by `65fe4e6f`: classic checks are read with `app_id` (`t_classic_check_pinned_to_app`).
- F2, F3, F5: fixed by `65fe4e6f`. F4: sentence corrected, `38dc5fb9`. F6, F9: `d777e35f`, `0566f10f`. F7: documented, `0e525800`, `38dc5fb9`. F8: `6377ca5c`.

#### Review

One independent Claude reviewer (opus), given the criteria, base and head. No Critical issue; 2 it rated Important, 5 Minor; verdict "With fixes". It reports that `gate-bypass`, `gate-solo` and `release-runner` pass and that 13 mutations of the guards were all caught. It found no way to skip a review, thread or required check the guard should have caught.

#### Findings

**F10 — non-blocking, `/codeo:plan`. The base is not re-read after the bypass check.** `run_pr` runs `recheck_moved`, then `pr_bypass_check` (several GitHub reads, 3.6 s measured live by the reviewer), then posts `success` and merges; `merge_pr`'s retry and `release.sh` have the same order. The `codeo/gate` ruleset is not strict, so a commit that lands on `main` in that window is merged over unvalidated. The reviewer reproduced it with a stub. A shorter window of the same kind predates this change, and it needs a concurrent merge to a solo repository, which is why it does not block. The plan dictates the order.

**F11 — non-blocking, `/codeo:plan`. A passing PR can be refused over a superseded or skipped check run.** Every result of a required check's name must be `success`. An older `cancelled` or `failure` run from another check suite beside a newer `success`, or a lone `skipped`, refuses (reviewer reproduced both). GitHub does return one entry per suite: this pass read two `qc-verdict` entries on `af93ac73`. It errs on the safe side, `docs/gate.md` says "any result other than success", and this repository's only required check is `codeo/gate`.

**F12 — non-blocking, `/codeo:plan`. Classic protection that includes administrators is not detected.** `--admin` cannot skip it. If it also requires a review beside a bypassable review ruleset, the guard passes, the suites run and the merge is refused (exit 4, the label kept, so `next` picks the PR again). The reviewer reproduced it with a stubbed refusal. The `docs/gate.md` limit "an admin merge skips them" is untrue for that setting.

**F13 — non-blocking, `/codeo:plan`. A failed read counts as a review refusal.** `pr_bypass_check` returns a refusal when a read fails. On an `APPROVED` PR, which was merged without that read before, one failure after all suites gives exit 2, `codeo/gate` `error` and "needs a review the gate cannot bypass". In `queued_pr` it skips the PR, so `next` can exit 0 or take a newer PR first. The plan says an unreadable answer refuses.

**F14 — non-blocking, `/codeo:plan`. A head that moves between `recheck_moved` and the bypass check gives exit 2 and `error`,** where every other moved head gives exit 3, `pending` and the re-validation comment. Same order as F10.

**F15 — non-blocking, `/codeo:implement`. `queued_base_check` leaves its temporary directory and ref behind when `gate_settings_load` dies** on an invalid base setting, until the next call (reviewer, read only).

#### Routing

No finding is blocking. All six criteria are met. F10 and F11 are the two worth a follow-up issue.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — round 1: back to /codeo:plan (F1) · cost: codeo 1.12.0 · 9m · opus-5-6 667k in + 2M cached / 21k out · sonnet-5-6 172k in + 1.5M cached / 12k out · time: model 8m25s · tools 0m15s · network 0m02s · engineer 0m06s · idle 0m00s · wall 8m48s · on linux-aarch64
- 2026-12-26 — round 2: clear, forward to /codeo:close · cost: codeo 1.12.0 · 9m · opus-5-6 357k in + 1.9M cached / 28k out · sonnet-5-6 210k in + 1.1M cached / 9k out · time: model 8m29s · tools 0m06s · network 0m31s · engineer 0m00s · idle 0m00s · wall 9m06s · on linux-aarch64
