# Issue #240 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/240 |
| Branch | `fix/240-close-medium-priority-qc-leftovers` |
| Updated | 2026-11-29 |

## Where this stands

Round 1 finished: all 10 tasks of `docs/plans/2026-11-29-close-medium-qc-leftovers-240.md` are built, reviewed (one task review each plus a whole-branch review) and committed; the build step and `bash tests/run.sh` pass. Ready for `/codeo:qc`.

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

## Log

- 2026-11-29 — implemented: 10 tasks, 17 commits c32367f..411b210 · cost: 80m · sonnet-5-5 1.3M in + 40.9M cached / 231k out
