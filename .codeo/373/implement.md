# Issue #373 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/373 |
| Branch | `feat/373-review-sh-surface-cause-exit` |
| Updated | 2026-12-14 |

## Where this stands

All three plan tasks are done and reviewed; a final whole-branch review and its one fix wave are done. The build and the full suite pass on `20a4109`. Nothing is open. Next: `/codeo:qc`. One thing for the engineer: three test files the plan's footprint does not list were changed (see Outcome, Deviations).

## Questions

### Q1 — Overlap with #381 on `glob:docs/troubleshooting.md`: proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh` prints `381 docs/troubleshooting.md` and `381 glob:docs/troubleshooting.md`. #381 (`fix/381-preserve-docker-desktop-cli-plugins`, assignee kbajpai, step `qc`, sent back to `/codeo:plan`) changes the same file: it edits the `serve` owner entry, adds one entry (`serve check says docker, docker buildx or gh token failed`) and raises the `<summary>During a workflow (43 entries)</summary>` count to 44, which `tests/review-docs.test.sh` checks. Task 3 of this plan edits only the existing `agy did not run: unusable output.` entry and adds no entry, so the count is not ours to change; the two edits are in different entries and should merge without a textual conflict. #381's own dossier already records `beside #373 — docs/troubleshooting.md, entry count (Q9)`: whoever merges second recounts. #381 is not on `main` yet.
**Options:** proceed and coordinate (recommended: this plan leaves the count alone; if #381 merges first this branch picks its count up through step 2a, and if this one merges first #381 recounts) · sequence after #381 · re-scope.

**Answer:**
Proceed and coordinate. This plan leaves the `(N entries)` count alone; whoever merges second recounts and checks `tests/review-docs.test.sh`.

## Notes

- 2026-12-14 — step 2a: `sync-main.sh` reported the branch already contains `origin/main`; no `also changed on` lines.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-review-exit14-diagnostics-373.md` (committed) |
| Branch | `feat/373-review-sh-surface-cause-exit`, head `20a4109`, `origin/main` merged at `a970720` (#387 and #367 are in) |
| Build | `shell` suite `build` is `true`: exit 0. Not graded here: the full suite (`bash tests/run.sh`) printed `all cases passed` on `20a4109`, which is `/codeo:qc`'s to repeat |

**Built.**
- Task 1 (`eb09e1c`, fix `0199bf0`): `scripts/review.sh` gains `redact_credentials` (a verbatim copy of `.devcontainer/codeo-track.sh`'s function as #387 left it), `redact_text` (that, then the Google `ya29.`, `1//`, `AIza` and OAuth query-string rules, then `$HOME` as `~`) and `unusable_detail`; the exit-14 line now names agy's denied actions (at most 5, then `and N more`) and, when the response is empty, the first stderr line, redacted then cut at 300 characters. The stub gains `AGY_STUB_STDERR`. A parity test compares the function body with both `codeo-track.sh` copies.
- Task 2 (`9a9ce41`, fix `60675ac`): `write_unusable_log` and `log_stream` write a mode-600 log in `${TMPDIR:-/tmp}/codeo-agy-unusable.XXXXXX` on exit 14 only (each stream redacted, then cut at 65536 bytes); `run` appends `; log: <path>` or `; log: not kept (<why>)`. `cleanup` is unchanged.
- Task 3 (`791a867`): `docs/review-engine.md`, `docs/troubleshooting.md`, `changelog.d/373.md`, and the `diagnostics` pin in `tests/review-docs.test.sh`.
- Final review fix wave (`20a4109`): the wiki and agy-roles suites get a scratch `TMPDIR`, shellcheck disables for two test lines, exit-code assertions per stub mode, and two doc wording changes (the `== stdout ==` wording; one best-effort-redaction sentence).

**Documentation pages changed.** `docs/review-engine.md` (a paragraph under When agy does not run, one Privacy sentence), `docs/troubleshooting.md` (the unusable-output entry; the `(N entries)` count untouched, per Q1), `changelog.d/373.md`.

**Deviations from the plan.**
- Task 1 copies the whole function `redact_credentials` rather than rule lines: #387 moved the rules out of `gh_cause` (the plan's Q4 sequencing anticipated a change of form). The plan file was updated for this before implementation.
- Task 2's unwritable-log test puts a fake `mktemp` first on `PATH` instead of `chmod 555 "$TMPDIR"`, which would also stop the run's own scratch cleanup; a second test (a fake `head` failing only for `-c 65536`) covers the write-failure branch.
- **Three files outside the plan's footprint were changed**: `tests/agy-roles.test.sh`, `tests/fixtures/wiki-lib.sh` (sourced by the wiki suites) and `tests/review-wiki.test.sh`. Each now exports a scratch `TMPDIR`, so a suite that reaches exit 14 leaves no log in the real `/tmp` (the final review found 300 such files). `overlap.sh --outside 373` prints exactly these three; `qc-verdict` fails a pull request whose `plan.md` footprint lacks them. They need adding to `files:` in `plan.md`'s footprint, which is `/codeo:plan`'s to write, not this step's.
- A flaky timing case, `wiki-fingerprint.test.sh` `fingerprint_bounds_the_walk_of_ignored_ignore_files` (an 8-second wall-clock bound), failed in two full runs made while other test runs were going and passed alone and in the quiet run on `20a4109`; it does not involve `review.sh`.

**Subagents.** All on sonnet (`models.subagent`). Per-task reviews and one scoped re-review per fix round; one whole-branch review and one fix wave with its re-review. Deferred minors (not fixed): `head -n 1` truncating a denied list when a `display_name` holds a newline; `HOME=//` and a missing leading boundary on the home rule; the `[1,null,"x"]` test asserts one line only; the fake-mktemp helper's unquoted `exec $real`; `head -c` may cut a multibyte character; a dense paragraph in `review-engine.md`, which says "delete it when you are done" twice; the redaction copy does not catch a JSON-escaped `token\": \"<value>`, a localhost OAuth `?code=`, or a bare JWT (documented as best effort).

## Log

- 2026-12-14 — Q1 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 22k in + 972k cached / 3k out · time: model 0m22s · tools 0m29s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m51s · on linux-x86_64
- 2026-12-14 — implemented: Tasks 1-3, final review and fix wave; build exit 0, full suite passed on 20a4109 · cost: codeo 1.1.1 · 200m · sonnet-5-5 1.5M in + 39.2M cached / 149k out · time: model 87m22s · tools 4m06s · network 0m00s · engineer 109m01s · idle 0m00s · wall 200m29s · on linux-x86_64
