# Issue #239 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/239 |
| Branch | `docs/239-close-low-priority-qc-leftovers` |
| Updated | 2026-11-29 |

## Where this stands

Round 5, after a send-back from `/codeo:qc` round 4: I1-I5 are fixed, the build passes, and the outcome is written. Next: `/codeo:qc`.

## Questions

None.

## Notes

- The subagent model was `sonnet` for every dispatch, the final whole-branch review included (`models.subagent`, never escalated).
- The whole-suite run after Task 11 caught one defect no task review had: the Command Line Tools guard in `templates/containers/.sbx/codeo-sandbox.sh` hardcoded `codeo-$1` instead of `@CODENAME@-$1` (`tests/containers.test.sh` leak scan). Fixed in cd5ca31 and the suite re-run is clean.

## Outcome

**Built, in order (one commit per task unless noted):**

| Task | Commit | What |
|---|---|---|
| 1 | 2d42d65 | `scripts/cleanup.sh` refuses a placeholder with `-` or `.` inside the braces (`{issue-number}`, `{a.b}`, `{1..3}`); `{a,b}` and `{{.Names}}` still pass; `record ""` and `record 0` tests |
| 2 | 2a1b375 | the real reason a rebuilt intake push is safe (`commit` only adds and updates, and deletes only what `--drop` names) in `scripts/intake.sh` and `docs/dossier.md`; the hand-verified two-step removal-record delete in `docs/skills.md`; two tests pin both |
| 3 | 4cd214d | `scripts/inflight.sh`'s `waits:` reads `done/<N>/close.md`: `/codeo:close` until a `— pull request opened` round with a `#<N> <url>` line exists, then `review — dossier archived`; the `(PR open)` label and `pr-open` token are unchanged |
| 4 | 3c6d60b | `scripts/lock.sh` keeps the first line of the fetch's stderr in the refusal (`could not update refs/codeo/verify/<branch>: …`); the verify flowchart in `docs/handoff.md` gains the no-owner and could-not-check edges; tests for a stale parent and child ref, the web `take` with an unverified login, the live signal with a failing `/user`, and the weak `assert_contains "local" "local"` tightened |
| 5 | 6b72ca0 | `session-title.sh`'s `seq_file` needs no `--path-format` (git 2.31); header and README say the next fresh number follows the last given out; `<id8>` defined; `/clear` with an inherited title pinned |
| 6 | 445c119 | one identical `Limits:` sentence in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh` |
| 7 | dfb7cbe | `README.md` read against the code: doctor skips and `priority-labels`/`schema`, the missing `baseBranch`, step 6's watch and `web`, the `codeo-root:` first symptom, stash/abandon removes the recorded owner, the `mismatch` example, the refused git writes and exemptions, NAT-mode WSL; two doctor pins |
| 8 | d120db9 | `.devcontainer/README.md`, `docs/container-templates.md`, `.sbx/README.md` read against the code (home-directory command list, a container's `open`, the `rm --force` stop-failure sentence, NAT-mode WSL, `## On every host`, the curl line under `## The host record`); two `codeo-command` tests |
| 9 | eb922d8 | `/codeo:meta`'s no-record advice says `from the clone's root`; shared footer suffix factored; uid-0 skip note; `*` in `sbx version` text |
| 10 | b12dcbd, cd5ca31 | macOS Command Line Tools hint before the clone (both sandbox copies); the `uname` and no-`code` tests; the hook's comments and a pinning test; T14, `flock`, release-checklist step 6 |
| 11 | bd614fa, fb4f9f0, 4801c8e | `changelog.d/239.md` |
| 12 | — | whole suite, run by this skill |

**Documentation pages changed:** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/dossier.md`, `docs/skills.md`, `docs/handoff.md`, `docs/container-templates.md`, `docs/home-checkout.md`, `docs/release-checklist.md`, `docs/dev-environment-sbx-evaluation.md`. `docs/extension-points.md` needed no edit (it does not list the allowed placeholder characters).

**Build:** the `shell` suite's `build` is `true` and exits 0.

**Deviations from the plan, and why:**
- Task 1: `record ""` and `record 0` print `cleanup: not an issue number: <arg>; nothing recorded`, so the tests pin that text, not the plan's shorter form. `README.md:512` and `docs/extension-points.md:593` say only `{word}`, so they were not edited.
- Task 2: the new tests pin behaviour the code already had, as the plan allowed.
- Task 5: a `/clear` with an inherited numbered title gets a fresh number each time (`01`, then `02`), not `01` for both; the test pins that. No linked-worktree test for `seq_file` was added (accepted gap: the plan's Review Focus asked for the `../../.git` relative form and the stub-git test covers the relative case in a normal clone only).
- Task 7: there is no separate cleanup entry in the README, so the `/codeo:cleanup` placeholder sentence moved into the `codeo done` entry.
- Task 9: the plan said four `has` lines carry the old advice; there were three.
- Task 11: the #181, #176 and #224 corrections were reworded after review (an addition rather than a correction for #176; macOS-only for the `xcode-select` condition).
- The plan's Task 12 step 3 (the pull-request ledger text) is not written here: the findings ledger is in the plan, and `/codeo:close` pastes it into the pull request description (ruling below).

**Left, as the plan said:** the two `skills/close/SKILL.md` "the assignee" wording edits (`:759`, `:815`) and the pin in `tests/close-skill.test.sh`, to #240; F13, F18 and R2-F5 are dismissed with reasons in the plan's ledger.

**Deferred minors from the task reviews, all accepted by the final review:** `docs/dossier.md`'s `commit` bullet does not mention `--drop` deleting a removal record (documented in `docs/skills.md`); no negative-path inflight fixtures; a network drop between `ls-remote` and `fetch` now reads `could not update …` (still fails closed; the changelog bullet says so); `tests/pipefail-safe.test.sh` lost its "those of hits.awk" attribution; `README.md:553` is a long sentence; `.sbx/README.md:171` repeats "read inside"; the `v0.54.1 *` case in `tests/host-launch.test.sh` passes with or without `set -f` (only `sbx version *` is load-bearing); `tests/sandbox.test.sh` symlinks `/usr/bin` per run for `SB_PATH`.

**Rulings made:**
1. Task 12 step 3 not done here: the ledger lives in the plan and `/codeo:close` writes the pull request body from it (costs nothing if wrong).
2. Tests run per file as the plan says, the whole suite once at Task 12 (cost: the one defect the per-file runs missed was caught there and fixed).


### Round 2

2026-11-29
(after plan.md round 2)

Answers `qc.md` round 1 (send-back, `/codeo:qc` → `/codeo:plan` round 2 → here). Plan: `docs/plans/2026-11-29-close-low-qc-leftovers-239-round-2.md`; all 6 tasks done, each reviewed. `sync-main.sh` reported that the branch already contained `origin/main`; `overlap.sh 239` printed nothing.

| Task | Commit | QC finding | What |
|---|---|---|---|
| 1 | ca91eb1 | F1 (blocking), F9 | `scripts/lock.sh` `check_owner`: a new `verify_conflict` finds a stale ref in the way of the private ref (a path-prefix of it, or one below it) and the refusal names it with `git update-ref -d <ref>`; another fetch failure reads `the fetch of origin's <branch> failed: <git's text on one line>`; `cannot reach origin` stays for an unreachable origin and a silent failure; `lock.sh` deletes nothing. `docs/handoff.md`'s could-not-check list names the new refusals. Tests with real git on 2.53 for a parent ref, a child ref, a deeper branch, an unrelated stale ref, and that the named command clears the refusal. |
| 2 | 2213c74 | F7 | the macOS Command Line Tools guard runs before the tracker prompt, in both sandbox copies (the template says `@CODENAME@`); the test asserts the tracker is not called |
| 3 | 357ac0e | F8 | `t_two_superpowers_entries_first_disabled_enables_the_first` pins `install.sh`'s first-match rule; a mutation of `installed_entry` makes it fail |
| 4 | b4aab19, 5d57796 | F5 | the `sbx login` over SSH bullet is a macOS note again, in the order T14 recorded (code and URL first, the Keychain failure after the web sign-in) |
| 5 | 92dc2d4 | F2 | `changelog.d/239.md`: `Safe to bump mid-workflow: yes`, `Shared state:` names only the new `inflight.sh` read of `close.md`, a bullet corrects v1.0.11's header with its #195 caveats, the lock and sandbox bullets match Tasks 1-2 |
| 6 | — | — | whole suite |

**Documentation pages changed:** `docs/handoff.md`, `.sbx/README.md`, `changelog.d/239.md`.

**Build:** the `shell` suite's `build` is `true` and exits 0. The whole suite, run by this skill, ends `all cases passed`; `bash scripts/containers.sh --check` prints only `containers: ok` lines.

**Deviations from the plan, and why:**
- Task 1: the existing case `fetch fails while a stale private ref exists` stubs a failure with the target ref itself present, which is not a conflict, so it now expects `cannot reach origin` (the silent-failure form).
- Task 3: the stub logs `plugin enable superpowers@a --scope user`, so the test asserts that line, not the bare form the plan quoted; `seed_superpowers` gained an optional second argument.
- Task 4 needed one fix round: the first bullet put the Keychain failure before the one-time code; T14 records the code first.
- Task 5 wrote no report file; its hand-back and the review stand in for it.

**Accepted, recorded for the pull request (plan Q11, Q12):** F3 (`fact_lan` records `(WSL2 VM, <distro>)` in either networking mode), F4 (`tests/live-signal.test.sh`'s stale `rc`), F6 (the `(PR open)` label is kept on purpose). Deferred minors from the task reviews, accepted by the final review: `scripts/lock.sh:77`'s `${1,,}` is older than this change; a stale-looking comment on `seed_superpowers` and the placement of the new case in `tests/install.test.sh`; the long SSH sign-in bullet and its "locked keychain" inference; the v1.0.11 legacy-stash caveat is not repeated in the correction bullet.

**Rulings made:**
1. Task 5's missing report file was not chased: the review read the diff and the hand-back (costs nothing if wrong).
2. The whole suite ran once, at Task 6, plus the per-task test files (the round 1 suite run caught a template leak the per-file runs missed; this round's per-task reviews named the template check explicitly).

### Round 3

2026-11-29
(send-back from qc.md round 2)

Built from `docs/plans/2026-11-29-close-low-qc-leftovers-239-round-3.md`, one commit per task, run in this session through `superpowers:executing-plans` (inline, not subagent-driven; the tasks are six small edits and one function):

| Task | Commit | What |
|---|---|---|
| 1 | c177294 | G1: `docs/handoff.md`'s `waits:` paragraph says `/codeo:close` until `close.md` records the pull-request round, then `review — dossier archived`; read from the branch, no GitHub lookup |
| 2 | dad98a9 | G2: `verify_conflict` returns every stale child ref; one keeps the singular message, several get the plural one with the `git for-each-ref … \| git update-ref --stdin` command; two new cases in `tests/lock-verify.test.sh`; `docs/handoff.md` and `changelog.d/239.md` say so |
| 3 | da7bd46 | G3: `docs/skills.md` drops the removal record on the branch first, then every clone deletes its copy |
| 4 | c6f316e | G4: the `sbx setup ssh` pre-trust warning moved to `.sbx/README.md`'s `## On macOS`, with WSL2 and Linux noted |
| 5 | da82c05 | G6: the T14 sentence says which `rm` the pasted `removed` row belongs to; G7: the "do not move" lead-in covers asked-for stubs, found or not |
| 6 | e0c14f3 | G8: the changelog fragment names both disagreements |

**Documentation pages changed:** `docs/handoff.md`, `docs/skills.md`, `.sbx/README.md`, `docs/dev-environment-sbx-evaluation.md`, `docs/release-checklist.md`, `changelog.d/239.md`.

**Build:** the `shell` suite's `build` is `true`; exit 0. Per-task proofs each ended `all cases passed` (`lock-verify`, `lock`, `skills-doc`, `inflight`, `cleanup`, `readme`, `sandbox`, `install`, `changelog`); `bash tests/run.sh` also ended `all cases passed`, and `scripts/containers.sh --check` printed only `containers: ok` lines.

**Deviations from the plan:** none in substance. Task 1's first wording split the phrase `the archive is not on the base branch yet`, which `tests/inflight.test.sh` pins; the line break moved and the test passed. Task 3's scratch-clone run was replaced by reading `intake.sh`'s `restore`, which writes only files the branch has. No ledger deviation, no `/codeo:issue` filed. Step 2a: the branch already contains `origin/main`; `overlap.sh 239` printed nothing. No shared environment is configured. No final subagent review was run here; `/codeo:qc` is the independent review.

**Merge of `origin/main` after #240 (PR #245), run before QC:** `sync-main.sh` conflicted in `README.md` (two hunks) and `docs/dossier.md` (one). README, the `/codeo:close` "It writes" bullet: took main's wording (it carries #240's `waiting phase` and moved-path text and nothing of this branch's was lost; the two sides differed only by #240's edits). README, the `codeo go` troubleshooting entry: main's Symptom, Cause and Fix (`jq` or `claude`, the `home` step), with this branch's note that a host without `jq` rarely reaches that line kept in the Cause. `docs/dossier.md`, the run-file paragraph: main's text on stale copies of an open run, plus this branch's sentence that `commit` only adds and updates files. `bash tests/run.sh` ends `all cases passed` after the merge.

### Round 4

2026-11-29
(send-back from qc.md round 3)

QC round 3 sent back H1 and H2 (blocking) and H3-H5 (non-blocking); each was checked against the code before it was taken, and all five held. No plan change: the plan's tasks stand, and the fixes correct wording the earlier round wrote. Run in this session through `superpowers:executing-plans`, inline.

| Finding | Commit | What |
|---|---|---|
| H1 | 3ef8a6a | `docs/skills.md`: the engineer who runs `--drop` deletes their own local copy first (with it in place `build` adds the file straight back and nothing changes), then every other engineer deletes theirs before their next `commit cleanup`. This is the order `tests/cleanup.test.sh:651-657` runs. |
| H2 | f777a7a | `docs/release-checklist.md` step 6: the "do not move" lead-in names stubs that only order tags, are asked for and not found, are refused, or name a fixed old release the test asks for by number; `v1.0.5` is listed as the one `t_restore_line_is_not_a_replace` asks for, with no claim that it orders tags. |
| H3, H4, H5 | 75eef95 | `.sbx/README.md`: the "On every host" lead-in says what was tried and that WSL2 runs `sbx.exe`, and the git-identity bullet covers `GIT_AUTHOR_NAME` and `GIT_AUTHOR_EMAIL`; `docs/dossier.md` and `scripts/intake.sh`: a rebuilt retry takes this clone's copy of each file it commits, so each file has one writer; `changelog.d/239.md`: the placeholder rule says a word starting with a letter, digit or `_`. |

**Documentation pages changed:** `docs/skills.md`, `docs/release-checklist.md`, `.sbx/README.md`, `docs/dossier.md`, `changelog.d/239.md`; `scripts/intake.sh` (a header comment only).

**Build:** the `shell` suite's `build` is `true`; exit 0. `bash tests/run.sh` ends `all cases passed`; the tests that pin the edited pages (`skills-doc`, `cleanup`, `intake`, `install`, `readme`, `sandbox`, `changelog`) each ended `all cases passed`.

**Deviations from the plan:** none. H1 was not re-run in a scratch clone: the order is the one `tests/cleanup.test.sh:651-657` already runs and passes. Step 2a: the branch already contains `origin/main`; `overlap.sh 239` printed nothing. No shared environment is configured.

### Round 5

2026-11-29
(send-back from qc.md round 4)

QC round 4 sent back I1 and I2 (blocking) and I3-I5 (non-blocking); each was checked against the code before it was taken, and all five held. No plan change: the fixes correct wording the earlier rounds wrote. Run in this session through `superpowers:executing-plans`, inline.

| Finding | Commit | What |
|---|---|---|
| I1 | d76d6eb | `.devcontainer/scripts/session-title.sh` header: when the ledger cannot be read or written, a session whose own title already carries a number keeps it, and any other session gets the title with no number (the `|| nn=$own_nn` line) |
| I2 | 42aa185 | `docs/dossier.md` and the `scripts/intake.sh` header: a retry commits what the first attempt would have, on origin's new tip, deleting only what `--drop` names; like any commit it puts this clone's copy of every file in the directory on the branch, so a clone holding an older copy of a changed file puts the older copy back. The "each file has one writer" claim is gone. |
| I3, I4, I5 | ae1c77e | `README.md`: the edit-guard list is "among them" with a pointer to the full list, and `git commit` is exempt only without `--amend`, `--only`, `--include` or `--`; `.sbx/README.md`: the Command Line Tools bullet says the one-line stop is `codeo-sandbox.sh issue` run directly and that `codeo issue <N> --sandbox` without a branch can still open the installer, and the "On every host" lead-in says the bullets were observed on macOS only; `changelog.d/239.md`: the same direct-run qualification |

**Documentation pages changed:** `README.md`, `.sbx/README.md`, `docs/dossier.md`, `changelog.d/239.md`; `.devcontainer/scripts/session-title.sh` and `scripts/intake.sh` (header comments only).

**Build:** the `shell` suite's `build` is `true`; exit 0. `bash tests/run.sh` ends `all cases passed`; `scripts/containers.sh --check` printed only `containers: ok` lines; the tests that pin the edited pages (`readme`, `skills-doc`, `intake`, `sandbox`, `changelog`, `devcontainer`, `home-guard`, `cleanup`) each ended `all cases passed`.

**Deviations from the plan:** none. Step 2a: the branch already contains `origin/main`; `overlap.sh 239` printed nothing. No shared environment is configured.

## Log

- 2026-11-29 — implemented: 12 tasks, 14 commits (2d42d65..4801c8e), whole suite clean · cost: 96m · sonnet-5-5 1.3M in + 47.5M cached / 201k out
- 2026-11-29 — implemented round 2: 6 tasks, 6 commits (ca91eb1..92dc2d4), whole suite clean · cost: 14m · sonnet-5-5 478k in + 29.1M cached / 69k out
- 2026-11-29 — round 3 implemented: 6 tasks of docs/plans/2026-11-29-close-low-qc-leftovers-239-round-3.md, build ok · cost: 4m · sonnet-5-5 37k in + 3.6M cached / 10k out
- 2026-11-29 — round 4 implemented: H1-H5 of qc.md round 3, build ok · cost: 2m · sonnet-5-5 17k in + 1.1M cached / 4k out
- 2026-11-29 — round 5 implemented: I1-I5 of qc.md round 4, build ok · cost: 3m · sonnet-5-5 16k in + 1.1M cached / 4k out
