# Issue #482 — issue

## Where this stands

Draft ready at the review gate. One question open: approval.

## Draft

**Title:** Close the test-fixture, docs and test-hygiene leftovers from #473
**Type:** none (no Issue Types in this repository)
**Labels:** `priority: low` (rubric: a follow-up nobody is waiting on)

### Description

Close the small test-fixture, documentation and test-hygiene leftovers that #473 (merged in #481) recorded but did not fix. None changes `codeo gate`'s behaviour; they make the tests and one doc line say exactly what the code does.

### Motivation / Context

Found by `/codeo:qc` (round 1, F1 and F5) and recorded as deferred minors in #473's `implement.md`, then collected by `/codeo:triage`.

- `changelog.d/473.md:7` says the two test fixtures "stop reading" the host's `CODEO_*` variables. `tests/fixtures/doctor-lib.sh` unsets only `CODEO_GATE_MAC_HOST` and overrides `CODEO_DOCKERENV`, `CODEO_CONTAINERENV` and `CODEO_SANDBOX_MARK`, while `scripts/doctor.sh` also reads `CODEO_POOL_TIMEOUT`, `CODEO_PLUGINS_FILE` and `CODEO_DOCTOR_SERIAL_READS`. Run through `tests/run.sh` the runner drops them; a doctor test file run directly on a host that sets one can pass or fail for the wrong reason.
- `docs/gate.md:58` says a `shellcheck` whose version differs from the pin is infrastructure (exit 4), and that a tree without `tools/shellcheck.sh`, or one that prints no pin, is not checked, but it does not say that a pin that is not a version is not checked either. The code does so.
- #473's `implement.md` lists test gaps it left: no set-but-unexported `TZ` case; `CODEO_TEST_TIMES` surviving the runner's `CODEO_*` drop, and `GH_TOKEN_EXTRA` not reaching agy, are not asserted; `STUB_OSUSER` and `CM_CDPATH` are not unset in the fixture; the 10 s shellcheck-pin probe timeout is untested; the first doctor case can leak a stub `tools/` directory if `gate_run` fails; there is no doctor test for a pin newer than the installed `shellcheck` or for an empty pin.

### Key Requirements

- The doctor fixtures isolate every `CODEO_*` variable `scripts/doctor.sh` reads, or the changelog line is narrowed to what they do isolate.
- `docs/gate.md` states the non-version-pin case alongside the missing and no-pin ones.
- The test gaps above are closed, or each is recorded as intentionally left.
- A failing doctor case leaves no stub `tools/` directory behind.

### Acceptance Criteria

- [ ] With `CODEO_POOL_TIMEOUT`, `CODEO_PLUGINS_FILE` and `CODEO_DOCTOR_SERIAL_READS` set to junk in the environment, the doctor test files run directly give the same result as through `tests/run.sh`; or `changelog.d/473.md:7` no longer claims more than the fixtures do.
- [ ] `docs/gate.md` says a pin that is not a version is not checked, in the same bullet as the missing-script and no-pin cases.
- [ ] A test asserts `CODEO_TEST_TIMES` survives the runner's `CODEO_*` drop, and one asserts `GH_TOKEN_EXTRA` does not reach agy.
- [ ] A doctor test covers a pin newer than the installed `shellcheck` and one covers a script that prints no pin.
- [ ] When `gate_run` fails in the first doctor case, no stub `tools/` directory remains.
- [ ] Any minor from the list above that is not done is named in the pull request as left on purpose.

### Out of Scope

- The `elif` order in `scripts/doctor.sh:918-920` (F2) and the up-to-10 s lint cost in `doctor.sh:100-109` (F3), both dismissed in triage.
- The `review.test.sh` rm-guard case that fails in this container (F6): a container-only harness artefact.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- #473, PR #481: `.codeo/done/473/qc.md` (F1, F5) and `.codeo/done/473/implement.md` ("Known limits and deferred minors").
- Triage run `.codeo/intake/triage/2026-12-18.kbajpai.3.md`, Q1.
- Related: #476 (#457 leftovers touching `doctor.sh` and `docs/gate.md`) and #478 (#421 test-guard leftovers).

## Questions

### Q1 — Approve the draft?

**Answer:**
approved

## Notes

- Called from triage run 2026-12-18.kbajpai.3 Q1; scope and priority were the engineer's. F1's list corrected against origin/main: the fixture already overrides CODEO_DOCKERENV, CODEO_CONTAINERENV and CODEO_SANDBOX_MARK.
- Duplicate search: only #478 (different leftovers) and #473 itself.

## Outcome

Filed as #482 (priority: low, Backlog), approved at the review gate.
