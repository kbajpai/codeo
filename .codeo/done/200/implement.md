# Issue #200 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/200 |
| Branch | `feat/200-detect-report-codeo-version-skew` |
| Updated | 2026-11-30 |

## Where this stands

Round 4 is built and waits for `/codeo:qc`: it answers the two blocking findings of qc.md round 3 (the stamp reader scoped and fenced its input wrongly across dossier files) and two cheap non-blocking ones. The build passes and the focused suites pass; QC runs the whole suite.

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

### Round 2 — 2026-11-30
(send-back from qc.md round 1)

**What was answered.** QC round 1 found two blocking defects and nine non-blocking ones. Each was checked against the code before work started: F1 by reading `scripts/doctor.sh` and `lock.sh`'s skew check, F2 by reproducing it in a scratch repo, F3, F6, F7 and F10 by reading the code and pages.

**Built (commits 586adc2 and 9e6de4e).**
- F1: when the running plugin is newer than `plugin.ref`, `plugin-pin` says the pin is behind and to move `plugin.ref` (in `.codeo/config.json`) and `ref` (in `.claude/settings.json`) forward, with no install command; when it is older, the install advice stays. Failing on any difference is unchanged.
- F2: a flat top-level key with a dot in its name, such as `plugin.ref` or `models.subagent`, fails `config-keys` with a hint to nest it; the free maps still accept dotted keys.
- F3: `codeo_stamps_of` skips fenced code blocks, so a dossier that quotes the lock example or a Log-shaped line in a fence is not read as a stamp. An unclosed fence hides the rest of its input and fails open; the header comment says so.
- F6: the README, `docs/updating.md` and `docs/handoff.md` say the fix for a stamp that is not X.Y.Z is to correct the stamp in `.codeo/active` or in the `## Log` line, since no update lifts it.
- F7: the install command in the `plugin-pin` failure uses `plugin.repo` when it is set.
- F10: the comment in `lib/version.sh` and the changelog line about the stamp are corrected; `changelog.d/200.md` gains a bullet for this round.
- Tests: new cases in `tests/doctor.test.sh`, `tests/version.test.sh` and `tests/lock-verify.test.sh`; each failed before its fix.

**Documentation pages changed.** `README.md`, `docs/updating.md`, `docs/handoff.md`, `docs/skills.md`, `changelog.d/200.md`.

**Build result.** The shell suite's build is `true`: exit 0. The focused suites for the touched files (`doctor`, `version`, `lock`, `readme`, `skills`, `changelog`, `setup`, `init`) pass; the whole suite is `/codeo:qc`'s to run.

**Base branch.** Step 2a reported the branch already contains `origin/main`; nothing to merge or re-check.

**Not taken in this round.** F4 (`/codeo:init`'s resume has no skew check), F5 (the footprint in `plan.md` omits `lib/env.sh`, `tests/init.test.sh` and `tests/readme.test.sh`), F8 (`plugin.json` can lag a tag), F9 (which pin `doctor` reads) and F11 (the skills do not mention the new stderr warning) belong to a plan round or follow-up issues; none is blocking. F5 needs `/codeo:plan` to add the three files to `files:` before `qc-verdict` runs on the pull request.

**Deviations from the plan.** None beyond round 1's. Reviewer Minors left as they are: the `docs/skills.md` sentence "It also fails a flat dotted key" follows the `plugin-pin` sentence and reads as if it were that check; `~~~` and indented fences are not skipped by the stamp reader; the "nest it as" hint is no help for a flat key whose nested form is not a known key.

### Round 3 — 2026-11-30
(send-back from qc.md round 2)

**What was answered.** QC round 2 found one blocking defect (F12) and six non-blocking ones. Each was checked against the code before work started: F12 by reading `version_skew` in `scripts/lock.sh` and `skills/close/SKILL.md`, F13, F14, F16 and F18 by reading `scripts/usage.sh`, `lib/version.sh`, `scripts/doctor.sh` and `docs/skills.md`.

**Built (commits 6cdefa7, fea6ea1, f202656, c9da29e).**
- F12: the skew check in `lock.sh verify` also reads the dossier archived under `.codeo/done/<N>/`, which is where `/codeo:close` runs `verify` against while its pull request waits. Three new cases in `tests/lock-verify.test.sh`: a newer stamp found only in `done/<N>/` refuses with one line, an equal or older one passes, and neither directory present passes. `docs/handoff.md` check 5 names the archive.
- F13: an own version that is not exactly X.Y.Z (a development build) writes no stamp (`usage.sh`, `lock.sh take`) and skips the check; a helper `codeo_version_stampable` in `lib/version.sh` serves the three places.
- F14: the fence skip also covers `~~~` fences and fences indented by up to three spaces.
- F16: the config-keys hint for a flat dotted key uses the key's full nested path and appears only when that path is a known key.
- F18: `docs/skills.md` no longer names the plugin pin twice, and the flat-dotted-key sentence follows the `config-keys` sentence.
- `changelog.d/200.md` gains a bullet for the round.

**Documentation pages changed.** `docs/handoff.md`, `docs/skills.md`, `changelog.d/200.md`.

**Build result.** The shell suite's build is `true`: exit 0. The focused suites for the touched files (`lock`, `version`, `usage`, `doctor`, `inflight`, `overlap`, `readme`, `skills`, `changelog`, `setup`, `init`) pass; the whole suite is `/codeo:qc`'s to run.

**Base branch.** Step 2a reported the branch already contains `origin/main`; nothing to merge or re-check.

**Not taken in this round.** F15 (the Log pattern also matches a bullet outside `## Log`) is left as it is: fixing it would split `codeo_stamps_of` into a lock reader and a Log reader, a new interface and test churn, for a false positive that needs a Notes bullet quoting a Log line; it stays non-blocking. F4 (`/codeo:init`'s resume has no skew check), F5 (the footprint in `plan.md` omits `lib/env.sh`, `tests/init.test.sh` and `tests/readme.test.sh`; it needs `/codeo:plan` before `qc-verdict` runs on the pull request), F8, F9, F11 and F17 belong to a plan round or follow-up issues.

**Deviations from the plan.** None beyond rounds 1 and 2. Reviewer Minors left as they are: a fence of one type is closed by the other type; a redundant clause in one `tests/doctor.test.sh` assertion; `docs/handoff.md` and `docs/updating.md` do not say that a development version skips the check (the changelog and the code comments do).

### Round 4 — 2026-11-30
(send-back from qc.md round 3)

**What was answered.** QC round 3 found two blocking defects and three non-blocking ones. Each was checked against the code before work started: F19, F20 and F21 had been reproduced by hand in QC with scratch inputs, and F22 was confirmed by reading the `plugin-pin` branch in `scripts/doctor.sh`, where a `?` comparison falls into the "older" branch.

**Built (commits ac5ad64 and 23b48a3).**
- F19 and F20, one redesign of the stamp reader in `lib/version.sh`: `codeo_stamps_of` reads the text of one dossier file and prints only the stamps of the bullets under its `## Log` heading, with fence state local to the call (a fence opens with three or more backticks or tildes after at most three spaces and closes only with the same character at least as long, so a `~~~` block containing a backtick line, or a four-backtick block closed by three, stays open, and an unclosed fence hides the rest of its own file only); `codeo_lock_stamp_of` is new and reads only the lock's `codeo:` line; `codeo_skew_warn` now takes stamp lines on stdin. `version_skew` in `scripts/lock.sh` reads the lock and then each file of `.codeo/<N>/` and `.codeo/done/<N>/` on its own, and `scripts/inflight.sh` and `scripts/overlap.sh` loop per file. A column-0 `codeo:` line in issue text or notes, a stamp-shaped bullet outside `## Log`, and an unclosed fence in an earlier file no longer change what is read.
- F21: `codeo_skew_warn` is silent for a development plugin version, so `inflight.sh` and `overlap.sh` no longer warn about every stamped workflow.
- F22: `plugin-pin` reports `ok … cannot verify, this plugin's version (<ver>) is not a release version` for a version that is not exactly X.Y.Z.
- Tests: new and updated cases in `tests/version.test.sh`, `tests/lock-verify.test.sh`, `tests/inflight.test.sh`, `tests/overlap.test.sh` and `tests/doctor.test.sh`; each finding's tests failed before its fix.
- Fix round 1 (23b48a3): the first commit changed `scripts/lock.sh` from mode 100755 to 100644 by accident; the mode is restored and `git diff --summary` over the round shows no mode change.

**Documentation pages changed.** `docs/handoff.md`, `docs/updating.md`, `docs/skills.md`, `README.md`, `changelog.d/200.md`; the header comment of `lib/version.sh` describes what is read.

**Build result.** The shell suite's build is `true`: exit 0. The focused suites for the touched files (`version`, `lock`, `inflight`, `overlap`, `doctor`, `usage`, `readme`, `skills`, `changelog`, `setup`, `init`) pass; the whole suite is `/codeo:qc`'s to run.

**Base branch.** Step 2a reported the branch already contains `origin/main`; nothing to merge or re-check.

**Not taken in this round.** F23 (one stray newer stamp leaves teammates between the pin and the refusal) is for a plan round; F4 (`/codeo:init`'s resume has no skew check), F5 (the footprint in `plan.md` omits `lib/env.sh`, `tests/init.test.sh` and `tests/readme.test.sh`; it needs `/codeo:plan` before `qc-verdict` runs on the pull request), F8, F9, F11 and F17 stay as classified. F15 is closed by F19's change.

**Deviations from the plan.** `lib/version.sh`'s three reader functions changed interface (they have no callers outside the three scripts and the tests). No new deviation otherwise.

## Log

- 2026-11-30 — implemented round 1: Tasks 1-8, final-review fix wave, build and full suite pass · cost: 51m · sonnet-5-5 1.1M in + 33.7M cached / 175k out
- 2026-11-30 — implemented round 2 (send-back from qc.md round 1): F1, F2 blocking and F3, F6, F7, F10 fixed · cost: 6m · sonnet-5-5 174k in + 6.2M cached / 32k out
- 2026-11-30 — implemented round 3 (send-back from qc.md round 2): F12 blocking and F13, F14, F16, F18 fixed · cost: 9m · sonnet-5-5 169k in + 7.3M cached / 32k out
- 2026-11-30 — implemented round 4 (send-back from qc.md round 3): F19, F20 blocking and F21, F22 fixed · cost: 14m · sonnet-5-5 215k in + 11.6M cached / 44k out
