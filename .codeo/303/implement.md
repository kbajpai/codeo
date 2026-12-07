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

## Log

- 2026-12-07 — implemented: Tasks 1-4, build passes, release.test.sh passes, run.sh fails only init.test.sh (same at base) · cost: codeo 1.1.0 · 25m · sonnet-5-5 203k in + 5.7M cached / 32k out
