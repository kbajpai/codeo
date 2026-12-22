# Issue #554 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/554 |
| Branch | `fix/554-skip-host-only-gate-probes` |
| Updated | 2026-12-22 |

## Where this stands

Round 2 finished (fixes for qc.md round 1). Round 1 finished earlier: tasks 1-10 of `docs/plans/2026-12-22-doctor-skip-host-only-gate-probes-554.md` are done and committed; Task 11 (the whole suite) is left to `/codeo:qc`. Next: `/codeo:qc`.

## Questions

None.

## Notes

- Ruling (pre-flight): Task 3's assertion on `scripts/doctor.sh` checks only its first 70 lines (the header block), because the whole file already holds the phrase through Task 2's message and the assertion would prove nothing.
- Ruling: Task 11's `bash tests/run.sh` is not run here (this step builds only; the suites are `/codeo:qc`'s).

## Outcome

**Built.** Tasks 1-10, in commits `56fd2f5` (failing gate cases), `900f5d7` (the `elif` in the `gate` row of `scripts/doctor.sh`), `14681ea` (failing docs case), `bcfb078` (five docs pages), `f8581d0` (header comment), `a4ff3f6` (`changelog.d/554.md`). Inside a container or sandbox (`CODEO_DOCKERENV`, `CODEO_CONTAINERENV` or `CODEO_SANDBOX_MARK` present) the `gate` row validates the settings and user file, skips every host probe and is `unverified` with `local; settings valid; host-only checks skipped inside a container (codeo gate runs on the host; run /codeo:doctor there)`. The host path is unchanged.

**Documentation changed.** `docs/gate.md`, `docs/troubleshooting.md` (**gate.**), `docs/setting-up.md`, `docs/skills.md` (doctor section, pinned phrase kept), `docs/configuration.md` (`gate.mode`), the `scripts/doctor.sh` header comment, and `changelog.d/554.md` (a new directory).

**Build result.** The one suite (`shell`) has `build` = `true`: exit 0. As a smoke check beyond that, `bash tests/run.sh doctor-3` passed in 5 runs and `bash tools/shellcheck.sh` exited 0; `bash tools/changelog.sh cat` prints the `#554` bullet.

**Deviations from the plan.** The Task 3 header assertion (above) and Task 11 deferred to QC. Task review of Tasks 1-2: approved, with three minor notes (the missing-`flock` case's comment says more than it proves; the default `${HOME}/.codeo-sandbox` path is untested because every case overrides it). Tasks 3-10 were reviewed by the controller reading the diff, not a separate reviewer.

**For QC.** One `doctor-3` run failed once with the case unnamed in my output, and the Tasks 1-2 reviewer saw one transient `no fail gate row on the host` while other work ran in the checkout; neither reproduced in five later runs. Worth a rerun of the full suite.

### Round 2
2026-12-22
(send-back from qc.md round 1)

Findings checked against the code and the suite output before any change: F1, F2 (blocking) and F3, F4, F5 (non-blocking) all hold; F6 needed no change.

- **F1.** `gate_marked` added to the `helpers=( … )` array of `tests/doctor-3.test.sh` (commit `6683036`). Root cause: Task 1 defined a helper function the plan's test sketch did not declare, and the meta-test `every_function_is_a_case_or_a_declared_helper` reads the array.
- **F2.** `doctor_gate_docs_describe_the_container_skip` now reads both sources through `<(producer)` instead of a pipe into `grep -q` (same commit). Root cause: an early-exiting reader under `pipefail`, which `tests/pipefail-safe.test.sh` forbids.
- **F3.** `docs/skills.md` doctor section: the ⚠️ row list now reads `gate` (an advisory Mac that does not answer, or valid settings inside a container, where the host probes are skipped) (commit `e4e7440`).
- **F4.** `docs/troubleshooting.md` **gate.**: the row `does not make doctor fail` instead of `exits 0`.
- **F5.** `scripts/doctor.sh` header: names the files the variables point at and their defaults; the phrase stays on one line within the first 70 lines.

**Build result.** Suite `shell` `build` is `true`: exit 0. As QC asked, the two files that failed only in the whole suite were run directly: `bash tests/run.sh doctor-cases pipefail-safe doctor` printed `all cases passed`; `bash tools/shellcheck.sh` exited 0. The whole `bash tests/run.sh` is left to `/codeo:qc`.

**Deviations from the plan.** None beyond round 1's. No documentation page beyond the plan's was written.

## Log

- 2026-12-22 — implemented: tasks 1-10 · cost: codeo 1.6.0 · 14m · sonnet-5-5 206k in + 4.6M cached / 25k out · time: model 10m19s · tools 3m43s · network 0m03s · engineer 0m00s · idle 0m00s · wall 14m05s · on macos-arm64
- 2026-12-22 — round 2: fixed qc.md round 1 findings F1-F5 · cost: codeo 1.6.0 · 3m · sonnet-5-5 77k in + 1.9M cached / 7k out · time: model 1m48s · tools 1m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m54s · on macos-arm64
