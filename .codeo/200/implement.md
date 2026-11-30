# Issue #200 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/200 |
| Branch | `feat/200-detect-report-codeo-version-skew` |
| Updated | 2026-11-30 |

## Where this stands

Round 1 is built and waits for `/codeo:qc`. All eight tasks are done and each passed its own review; the whole-branch review found two false-refusal bugs, fixed in one wave and re-reviewed. The whole suite passes (`bash tests/run.sh`, exit 0) and the shell suite's build (`true`) passes.

## Questions

None.

## Outcome

**Plan.** `docs/plans/2026-11-30-version-skew-200.md`, Tasks 1-8, run through `superpowers:subagent-driven-development` (every dispatch on `sonnet`). No shared environment is configured, so no lease was taken and nothing was deployed. `skill:doctor` stayed leased to #200 from `/codeo:plan`.

**What was built.**
- Task 1, `lib/version.sh` (b34f324): `codeo_version`, `codeo_version_cmp`, `codeo_stamps_of`; `tests/version.test.sh`.
- Task 2, `scripts/usage.sh` (fdfa2ae): its output opens with `codeo <version> · `, so every skill's Log line carries the writer's version.
- Task 3, `scripts/lock.sh` (0b4d0d1): `take` writes the lock's `codeo:` line; `verify` refuses a newer or unreadable stamp after the ownership checks, one line, exit 1, not lifted by `--override`.
- Task 4, `scripts/inflight.sh` and `scripts/overlap.sh` (65c9555): one non-fatal stderr line per other workflow written by a newer codeo.
- Task 5, documentation (d195fe5, 12da21e, 4b15a01): `docs/dossier.md`, `docs/handoff.md`, `docs/updating.md`, `README.md` troubleshooting, `changelog.d/200.md`.
- Task 6, `doctor`'s `plugin-pin` check (2410994).
- Task 7, `doctor`'s `config-keys` check and `lib/config-keys.tsv` (e0223bc).
- Task 8, documentation of both checks (1283f76, 997bd18, 4aca8ab): `docs/skills.md`, `README.md`, `skills/doctor/SKILL.md`.
- Final-review fix wave (f4135dc): the stamp reader strips carriage returns and ignores prose that mentions the format, so a CRLF dossier or a bullet quoting the format cannot refuse a healthy workflow.

**Documentation pages changed.** `docs/dossier.md`, `docs/handoff.md`, `docs/updating.md`, `docs/skills.md`, `README.md`, `skills/doctor/SKILL.md`, `changelog.d/200.md`.

**Build result.** The shell suite's build is `true`: exit 0. Full suite: `bash tests/run.sh` exits 0, run after the last commit.

**Deviations from the plan, and why.**
- Two existing tests were edited that the plan's File Structure does not name: `tests/readme.test.sh` (its hard-coded list of doctor checks and count) and `tests/init.test.sh` (it expects one failing doctor line, but its stand-in release v9.9.9 is not the running plugin, so `plugin-pin` fails as well; it now expects exactly those two). The new checks move both, so the change was needed (6a30116). **The footprint in `plan.md` does not list these two files; `/codeo:qc` or a `/codeo:plan` round has to add them to `files:` or `qc-verdict` will name them.**
- A shared helper `codeo_skew_warn` was added to `lib/version.sh` for Task 4 (both scripts use it); the plan named the two scripts only.
- The stamp reader accepts `v?[0-9][0-9A-Za-z._-]*` followed by a delimiter, so a mangled stamp such as `1.0` is reported but a word such as `yes` is ignored (the review's suggested character class also matched words).
- The plan's `doctor` count language said "thirteen"; with `plugin-pin` and `config-keys` the always-printed checks are thirteen and the optional ones two, as the docs now say.
- `examples/` holds no `.codeo/config.json`, so the config-keys test covers the repository's own config and the one `setup.sh` writes.

**Base branch.** Step 2a merged `origin/main` into the branch before any task (it carried #243, merged during planning); the two `doctor` tasks were built on that tree.

**Rulings I made.** None needed a human: the pre-flight scan was clean; the two out-of-plan test edits above are the one ruling (cost if wrong: the footprint gap named above). Parked Minors, none blocking: the reviewers' cosmetic notes (long lines in `docs/dossier.md` and `docs/handoff.md`, "the plugin pin" named twice in `docs/skills.md`, a Log stamp followed by trailing whitespace is ignored and fails open, dotted key names mis-split in the `did you mean` hint, a non-string `plugin.ref` reads as not pinned).

## Log

- 2026-11-30 — implemented round 1: Tasks 1-8, final-review fix wave, build and full suite pass · cost: 51m · sonnet-5-5 1.1M in + 33.7M cached / 175k out
