# Issue #303 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/303 |
| Branch | `feat/303-make-tools-release-sh-check` |
| Updated | 2026-12-07 |

## Where this stands

Round 1 is done: Tasks 1-4 of `docs/plans/2026-12-07-release-check-stamp-and-keys-303.md` are committed and pushed. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Outcome

**Built.**
- Task 1 (`69d53e2`): `containers_supports_stamp` in `tools/release.sh` matches a `case` arm naming `--stamp` (alternatives allowed); `prepare` calls it instead of the loose `grep`. `tests/release.test.sh`: `stub_containers` takes an optional arm; `prepare_runs_stamp_only_when_supported` now covers a real arm, a comment-and-usage-only stub (not stamped) and `-s | --stamp)`.
- Task 2 (`ee5ebb6`): `check_single_key` and `set_key` in `tools/release.sh`; `move_versions` counts `version` in `plugin.json` and `ref` in `config.json` at any depth, requires exactly one at `.version` / `.plugin.ref` in both files before the first write, then writes with `jq`. New case `refuses_a_second_version_or_ref_key`.
- Task 3 (`24c8d34`): `changelog.d/303.md`.
- Task 4 (no commit): in two scratch clones of `main`'s tree (`472c62d`) plus the test fixture's changelog fragment, `prepare v99.0.0 --date 2026-12-07` with `main`'s `release.sh` and with the branch's gave exit 0 in both and identical `git status --porcelain` (11 lines), identical `git diff HEAD` (178 lines), identical stdout and stderr and an identical `SHA256SUMS`. Without the fragment both refuse alike ("cannot read Config schema").

**Documentation pages changed.** None, as the plan says; `changelog.d/303.md` only.

**Build.** The `shell` suite's `build` is `true`: passes.

**Proofs run.** `CODEO_RELEASE_TEST_NESTED=1 bash tests/release.test.sh` after each of Tasks 1-2 (implementers' reports); `bash tests/changelog.test.sh` for Task 3; `bash tests/release.test.sh` whole file, including the nested run: `all cases passed`, exit 0. `bash tests/run.sh`: every file passes except `init.test.sh`, which fails the same way at `472c62d` in a clean clone (the `image` and `ruleset-*` rows of `codeo doctor`, which depend on this container's image and the GitHub rulesets), so it is not caused by this change.

**Deviations from the plan.** None in behaviour. The helper is `check_single_key` plus `set_key` rather than the one `set_single_key` the plan named; the plan's own text allowed the split. Task 3 was reviewed by the controller reading its three-line diff, not a reviewer subagent. Minor review notes left as they are: `set_key` leaves `<file>.new` behind if `jq` itself fails; the "names count" assertion matches any `2`; the third repo in the new case repeats the second's assertions.

### Round 2

2026-12-07
(send-back from qc.md round 1)

The branch already contained `origin/main`; no overlap.

**Findings checked against the code.** F1 holds (reproduced: jq keeps the last of two same-named keys in one object, so the parsed count was 1). F2-F5 hold. F6 is left as is: nothing in `scripts/containers.sh` has an indented `--stamp)` line outside the `case`.

**Built.**
- F1: `check_single_key` in `tools/release.sh` also counts the key in the file's raw text (`grep -o` of `"<key>"` followed by a colon) and refuses unless the larger of the two counts is 1; a new case `refuses_the_same_key_written_twice_in_one_object` in `tests/release.test.sh` writes a literal duplicate into `plugin.json` and `config.json` (red against the old code, green now).
- F4: a single key at the wrong path or not a string now refuses with its own message (`has "<key>" but not as a string at <path>`).
- F5: `set_key` removes `<file>.new` when `jq` fails.
- F2: the second-key case asserts `has 2 "<key>" keys`.
- F3: the redundant third repo is gone.

**Documentation pages changed.** None.

**Build.** The `shell` suite's `build` is `true`, passes; `bash -n tools/release.sh` clean. Proof run: `CODEO_RELEASE_TEST_NESTED=1 bash tests/release.test.sh` passes (all cases). The full suite is `/codeo:qc`'s.

**Deviations from the plan.** The round's work was done inline, not through `superpowers:subagent-driven-development`: the plan has no task for a send-back fix, and the change is one function plus one test case.

## Log

- 2026-12-07 — implemented: Tasks 1-4, build passes, release.test.sh passes, run.sh fails only init.test.sh (same at base) · cost: codeo 1.1.0 · 25m · sonnet-5-5 203k in + 5.7M cached / 32k out
- 2026-12-07 — round 2: F1 fixed (raw-text key count, duplicate-key test), F2-F5 folded in, release.test.sh passes · cost: codeo 1.1.0 · 8m · sonnet-5-5 96k in + 2M cached / 6k out
