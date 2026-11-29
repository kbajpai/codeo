# Issue #240 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/240 |
| Branch | `fix/240-close-medium-priority-qc-leftovers` |
| Updated | 2026-11-29 |

## Where this stands

Round 4 finished, answering qc.md round 3: F1-F5, F7 and F8 are fixed and reviewed (one fix corrected after review), the build and `bash tests/run.sh` pass. Ready for `/codeo:qc`.

## Questions

None.

## Notes

- Step 2a: `sync-main.sh` reported the branch already contains `origin/main`; `overlap.sh 240` printed nothing.
- No shared environment is configured, so no lease on an environment resource was taken or released and nothing was deployed. The `skill:close`, `skill:init` and `skill:triage` leases taken by `/codeo:plan` are still held.
- Every subagent (implementers and reviewers) ran on `sonnet`, per `models.subagent`; none escalated.
- Parked minors from the task reviews, none blocking: the schema-refusal message could name the accepted format (`tools/changelog.sh`); the orphan-text check assumes the title is on line 1; the no-`cmp` update test does not assert `cmp` is absent from its PATH; `open --help` EXIT STATUS lists only the `detect_kind` and `ensure_home` failures that matter most; the fresh-config path in `setup.sh` does not validate owner/name from the origin URL before writing (as before).

## Outcome

**Built, in plan order** (each task one commit, test first):

1. Home-checkout guard (`hooks/home-guard.sh`): `--am`, a quoted `-C`/`cd` target with a space, a rename's source in the staged set, `stage`/`update-index`/`update-ref`/`notes`/`sparse-checkout` and an attached `-C<dir>` refused; one `jq` run and an early return for a project with no `role.sh`; the page lists what stays allowed or unseen.
2. Intake (`scripts/intake.sh`): a finished triage run on origin is never replaced by a stale local `_Pending` copy (blob ancestry; an edited local copy stops with one `intake:` line); login compare is case-insensitive; the F9 naming tests take names from `run-file`/`draft-dir`; archive/refusal sentences in `skills/close/SKILL.md`, docs and the intake header.
3. Changelog tool (`tools/changelog.sh`) and release docs: orphan text before the first heading refused, yes-notes kept beside a caution, `none` does not lead real changes, a newest `Config schema` that is not a number is refused, stripped-caution punctuation, case-insensitive `yes` dedupe, date range, `docs/release-checklist.md` step 6 and `CONTRIBUTING.md` corrected, the inventory-pin fixture-conflict case pinned.
4. Close/init wording: init step 3 says a failed lease read never stops the skill; close step 9 names the merge base; README and docs name the waiting phase, shared-path counting, the accepted F21 gap and the accepted `Graded base:` forms.
5. `codeo` host command: `update` compares files with `cmp` and says whether they differ or are identical when the version is the same; `go` checks `jq` and `claude` in its `home` step before the board; F15-F20 wording; the board-set failure and keychain tests; both copies and `codeo.1` in parity.
6. Help and usage: a usage error names the command's own help, the overview EXIT STATUS and ENVIRONMENT and `open --help` state what the code does; README statements corrected.
7. Wizard and templates: a rerun keeps the kept codename (kept > config `repo.name` > origin); shared validators refuse a bad codename, a non-object `repo` and a `TODO-set-me` base before any write; `--force` replaces a symlink; `perl` replaced by `sed`; docs for the re-seed and the temporary-path hint.
8. Tests: real-git isolation in `live`, `sync-main`, `devcontainer`; poll-count and `< 9` bounds; scope/inflight/skills/age fixes; the 20-of-20 recipe in `CONTRIBUTING.md`.
9. Read-through of the moved-base, pin and lease statements against the code (one `CONTRIBUTING.md` line changed).
10. `changelog.d/240.md` (new directory).

**Documentation pages changed:** `docs/home-checkout.md`, `docs/dossier.md`, `docs/skills.md`, `docs/release-checklist.md`, `docs/container-templates.md`, `README.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`, `changelog.d/240.md`.

**Build result:** the `shell` suite's build command is `true` and exited 0. For information (QC grades it): `bash tests/run.sh` ends `all cases passed` (72 s); `bash scripts/containers.sh --check` prints only `containers: ok` lines; `overlap.sh --outside 240` prints nothing. The touched test files (`live`, `sync-main`, `devcontainer`, `scope`, `inflight`, `skills`) each passed 20 of 20 runs of `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh <pattern>` on the Task 8 tree; Tasks 9 and 10 changed only prose and the fragment afterwards.

**Deviations from the plan:**
- Task 3: the existing assertion `config_schema_follows_the_newest_section` (`2 (adds x)`) now expects a refusal, as the answered Q7 requires.
- Task 5 and 6: `tests/codeo-command.test.sh`'s `expect_short_usage` follows the new per-command Try line.
- Task 7: one assertion in `a_rerun_keeps_the_config` pins that the old "derived codename is ignored" line is absent; `perl` is not listed as a requirement because `containers.sh` no longer needs it (tests still use it).
- Task 8: `tests/live.test.sh` has no `stat` stub, so the poll count is taken from a tick log the hung `user login` stub writes (1 ≤ ticks < 20; a 1 s timeout gives about 5, an 8 s default about 40).
- Task 9 changed one line only; Task 10 chose `Safe to bump mid-workflow: yes, with one step`.
- The final reviewer found the changelog bullet for `codeo update` misstated the printed line; fixed before this outcome.

### Round 2

2026-11-29
(send-back from qc.md round 1)

Every finding was checked against the code first; all of F1-F9 held and were fixed in one commit (`3ccc684`), plus one sentence the re-review found untrue (`aab7f60`). F10 is recorded as accepted, F11 is fixed (the unresolvable-target test is now discriminating) and its second half (`tests/scope.test.sh` margin) is left as a load margin.

- **F1:** an unresolvable `git -C` target stays allowed (the decided behaviour) and is now listed under "What it does not see" in `docs/home-checkout.md`; the page says only an unresolvable `-C` target makes the command unseen, while an unresolvable `cd` target leaves the directory as it was and the command is judged where it ran. `bash_unresolvable_targets_are_listed_not_refused` now allows `git -C "$HV" push`, `-C ~/x`, `-C $VAR/x` and a nonexistent `-C` while `git push` and `git -C . push` stay denied.
- **F2:** `CONTRIBUTING.md` says the three variables make git read no system, global or XDG config (verified with a scratch `HOME`).
- **F3:** `codeo update` also compares the man page (`codeo.1`) with the installed one; a man-page-only change, or one not installed, reads `differ`; with the man page not downloaded or `HOME` unset the line is the no-claim `version: X (same version)`. Both copies of `codeo` stay in parity; `.devcontainer/README.md` says so.
- **F4:** `docs/dossier.md` and `skills/triage/SKILL.md` say to replace the `_Pending` line under `## Outcome`; two `tests/intake.test.sh` cases prove replacing closes the run and appending beneath does not.
- **F5:** the attached `-C<dir>` branch, its tests and its mentions are removed (git rejects `-C/path`); the page says there is nothing to guard. This deviates from the plan's Q2 list, which named an attached `-C<dir>`.
- **F6-F9:** `changelog.d/240.md` states the `jq`/`rev-parse` cost truthfully; `setup.sh --containers` with no `origin/HEAD` names `git remote set-head origin -a` or plain `setup.sh` first; `docs/dossier.md` states that a bold `**Graded base:**` is ignored and an earlier round's recognised line is then used; README and `docs/skills.md` say `init` prints the `holds`/`waits for` lines, writes them nowhere, and a successful `codeo go` prints only `container:` and `branch:`.

**Accepted:** F10 (with `--env none` the wizard takes no containers refusal and still writes a missing codename; the criterion covers the containers path and nothing is written for containers). Minor, parked: no test for `codeo update` with `HOME` unset.

**Build and checks:** the `shell` build (`true`) exited 0; `bash tests/run.sh` ends `all cases passed`; `bash scripts/containers.sh --check` prints only `ok` lines; `overlap.sh --outside 240` prints nothing. Q1 (overlap with #239) was answered "proceed and coordinate" in `qc.md`.

### Round 3

2026-11-29
(send-back from qc.md round 2)

Every finding was checked against the code first; F1-F5 held and were fixed in one docs commit (`10ef1b9`). F6 (the `tests/scope.test.sh` 30 s margin) and F7 (the date check accepts `2026-02-31`) are recorded by QC as no action.

- **F1:** the `codename` row in `README.md` names the seeds that carry the codename (`.devcontainer/devcontainer.json`, `.codeo/overlays/init.md`, `cleanup.md`, `close.md`) and says the other overlays hold no codename and are left alone; `docs/container-templates.md` and `.devcontainer/README.md` already said so.
- **F2:** `.devcontainer/README.md` says `codeo update` makes no claim whenever `cmp` is not installed, and also when the man page was not downloaded or `HOME` is not set and every compared script is identical; if any compared script differs the line says the files differ.
- **F3:** `CONTRIBUTING.md` says a leading `no` is dropped with an em dash, hyphen, colon, comma, full stop or semicolon, and that an en dash is kept.
- **F4:** `docs/home-checkout.md` lists `cd -- <dir>` and `cd -P <dir>` among the unresolvable `cd` targets; the F4 example in the QC round (from an issue checkout) was the wrong direction, so the test lines run from home: `cd '<issue>' && git push` is allowed, `cd -- '<issue>' && git push` and `cd -P '<issue>' && git push` are refused because the target is not resolved and the command is judged in home. Three lines added to `bash_unresolvable_targets_are_listed_not_refused`.
- **F5:** `changelog.d/240.md` says "yes, with steps:" and still assembles with the steps kept.

**Build and checks:** the `shell` build (`true`) exited 0; `bash tests/run.sh` ends `all cases passed`; `bash scripts/containers.sh --check` prints only `ok` lines; `overlap.sh --outside 240` prints nothing.

### Round 4

2026-11-29
(send-back from qc.md round 3)

Every finding was checked against the code first; F1-F5, F7 and F8 held and were fixed in `77913b1`, which a scoped review then showed to be wrong in one respect, corrected by `88728b2`. F6 and F9 are recorded by QC as no action.

- **F1:** `reconcile_run` stops only a local run file that is still open beside a run origin finished (a stale open copy is refreshed from origin; any other open copy stops the verb with one `intake:` line and writes nothing). The first fix (`77913b1`) also stopped a locally finished copy that diverged from origin's finished run, but that blocked editing and recommitting a run this clone had already pushed, and its "merge" remedy could never succeed, so it was narrowed: a finished local copy is the engineer's deliberate edit and wins, as before. The message names remedies that work: delete the local file (the finished run stands and `run-file` starts a new one) or save the text under another run file name.
- **F2:** `run-file` visits the names in (day, numeric counter) order and reconciles every name, so an older edited run finished on origin stops it whatever the open run beside it is; the test fails when `reconcile_run` is restricted to the chosen run (shown with a scratch mutation), and a test pins that `alice.10` outranks `alice.2`.
- **F3-F5, F7, F8:** the give-up-a-run instruction (`skills/triage/SKILL.md`, `docs/dossier.md`) says to `restore triage` first when the run exists only on origin and to replace the `_Pending` line or write an `## Outcome`; `CONTRIBUTING.md` states the leading-`no` rule as the tool applies it (only the first punctuation run is dropped, a bare `no` stays `no`, an en dash is kept); `changelog.d/240.md` says "at most one" `jq` and `git rev-parse`; `README.md` and `docs/container-templates.md` say the home clone's folder must be renamed to `<newname>-home` and existing `<old>-N` containers keep the old name; `.devcontainer/README.md` says `--version` and `help` with extra words print `Try 'codeo --help'`.

**Build and checks:** the `shell` build (`true`) exited 0; `bash tests/run.sh` ends `all cases passed`; `bash scripts/containers.sh --check` prints only `ok` lines; `overlap.sh --outside 240` prints nothing.

### Round 5

2026-11-29
(send-back from qc.md round 4)

Every finding was checked against the code first; F1-F4 and F6 held and were fixed in `45723fd`. F5, F7 and F8 are recorded by QC as no action. No subagents were dispatched: the fixes are one-line wording and documentation edits.

- **F1:** `changelog.d/240.md` says the guard refuses "a rename into `.codeo/` from a file outside it".
- **F2:** the `reconcile_run` stop message and `docs/dossier.md` say to "move it to another run file name".
- **F3:** the `run-file:` header of `scripts/intake.sh` says run-file rewrites a stale local copy from origin and that run-file and commit stop on an open edited copy.
- **F4:** `docs/home-checkout.md` says the allowed list is not exhaustive (naming the other writers) and lists the early return for a `git -C` target whose checkout has no `role.sh`.
- **F6:** `docs/release-checklist.md` step 6 loses the doubled "first"; `README.md` and `docs/skills.md` say `codeo go` prints only `container:` and `branch:` on stdout and that `codeo issue`'s output goes to stderr.

**Build and checks:** the `shell` build (`true`) exited 0; `tests/readme`, `intake`, `home-guard`, `changelog` and `script-help` tests end `all cases passed`; `bash scripts/containers.sh --check` prints only `ok` lines. The full suite is `/codeo:qc`'s.

## Log

- 2026-11-29 — implemented: 10 tasks, 15 commits c32367f..411b210 · cost: 80m · sonnet-5-5 1.3M in + 40.9M cached / 231k out
- 2026-11-29 — round 2 after qc.md round 1: F1-F9 and F11 fixed, F10 accepted; 2 commits 3ccc684, aab7f60 · cost: 9m · sonnet-5-5 499k in + 6.4M cached / 29k out
- 2026-11-29 — round 3 after qc.md round 2: F1-F5 fixed; 1 commit 10ef1b9 · cost: 3m · sonnet-5-5 82k in + 4.1M cached / 10k out
- 2026-11-29 — round 4 after qc.md round 3: F1-F5 F7 F8 fixed; 2 commits 77913b1, 88728b2 · cost: 11m · sonnet-5-5 213k in + 9.3M cached / 46k out
- 2026-11-29 — round 5 after qc.md round 4: F1-F4 F6 fixed; 1 commit 45723fd · cost: 5m · sonnet-5-5 est. small
