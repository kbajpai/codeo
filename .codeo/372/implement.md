# Issue #372 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/372 |
| Branch | `fix/372-review-sh-tell-agy-staged` |
| Updated | 2026-12-13 |

## Where this stands

All five tasks of `docs/plans/2026-12-13-agy-staged-paths-372.md` are done and pushed. Build (`true`) passes; the full suite passed once before the final fix wave, and `bash tests/run.sh review` and `review-docs` pass after it. Next: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-13 — no shared environment configured: no lease taken, nothing deployed. `agy tests` was not asked for.
- 2026-12-13 — executed with `superpowers:subagent-driven-development`, every implementer, reviewer and fix dispatch on `sonnet`; each task passed a spec-and-quality review, then a whole-branch review and one scoped re-review of its fix wave.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-agy-staged-paths-372.md` |
| Build | `true` (the `shell` suite's build) — passes |

**Built.** Task 1 (ebcde99): the six `lib/review/prompt-*.txt` tell agy to read with its file-reading tool and run no shell command; `repo-files.txt` is allowed where a copy can exist. Task 2 (1e06c04): `compose_prompt` in `scripts/review.sh` ends the prompt with `input/<name>` per input, in argument order. Task 3 (9d7a554): `write_listing` writes `repo-files.txt` (the copy's `repo/…` and `repos/<name>/…` paths, sorted, one per line, control-character names left out, fail-closed) when a copy is sent, and the prompt names it; stub `AGY_STUB_LIST`. Task 4 (b832fa7): `tests/fixtures/agy/paths.sh` and its recorded result `paths-result.txt` — a real agy 1.5.30 reviewed at plan, with repoContext and at map, each exit 0, structured output, 0 denied actions. Task 5 (409b07c): `docs/review-engine.md`, `docs/troubleshooting.md`, the pins in `tests/review-docs.test.sh`, `changelog.d/372.md`. Fix wave (44de152): the listing's temp files are made inside the scratch directory so a signal cannot leave them in `TMPDIR`; docs wording "lists the input paths, then names repo-files.txt".

**Documentation changed.** `docs/review-engine.md` (What agy receives, the scratch directory, the manifest, the flow diagram), `docs/troubleshooting.md` (unusable output), `tests/fixtures/agy/README.md`.

**Deviations.** None from the plan's tasks. The plan's "`shellcheck` prints nothing" proof does not hold as written: info-level SC1091 and SC2016 notes pre-exist on lines the change did not touch; `shellcheck -S warning` on the touched files exits 0. The fix wave adds one test (`run_listing_leaves_no_temp_file_in_tmpdir`) that the plan does not list.

**Left open (parked minors).** An input whose base name holds a line break would inject a prompt line (`guard_path` refuses only spaces); no test for `write_listing`'s fail-closed and empty-repo branches; a redirect failure in `write_listing` exits 1 without a `codeo:` line; if the first `mktemp` in `write_listing` fails the `codeo:` line may be lost to an unbound variable (still exits non-zero).

## Log

- 2026-12-13 — implemented: 5 tasks + 1 fix wave, build passes · cost: codeo 1.1.1 · 61m · sonnet-5-5 715k in + 17.7M cached / 85k out · time: model 55m10s · tools 5m38s · network 0m00s · engineer 0m00s · idle 0m00s · wall 60m48s · on linux-x86_64
