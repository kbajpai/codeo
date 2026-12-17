# Issue #467 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/467 |
| Branch | `feat/467-release-v1-3-0-main` |
| Owner | kbajpai |
| Updated | 2026-12-17 |

## Where this stands

Part 1 of `docs/plans/2026-12-17-release-v1-3-0-467.md` (Tasks 1-8) is built and committed, and round 2 fixed `qc.md` round 1's findings F1-F6; nothing is open. Part 2 (Tasks 9-13: pins, `release/v1.3.0` PR, merge, `publish`, proofs, rebuild) starts after this branch's PR merges and is not part of this round.

## Questions

None.

## Notes

- Promised for `/codeo:triage` (plan Q2 group C, not filed, no issue number): the `codeo gate status` wording in `codeo.1` and `codeo gate --help` (it also prints the queue; a fix moves covered templates and `SHA256SUMS`); the private-repository remedy missing from `docs/skills.md`'s `plugin-pin` text; the `clock.sh log|table` extra-argument usage line missing from `docs/`.
- `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails in this container (want 15, got 127) on the branch and on the release dry run: `rm` here is a harness wrapper. `ci` on `main` is green. Not touched.

## Outcome

**Built (7 task commits + 2 follow-ups, `5fb74a6..HEAD`):**
- Task 1-2: `changelog.d/455.md`, `456.md`, `457.md`, `463.md` — `Config schema: 1 (adds the optional gate.* and clock.* keys; …)` only in `457.md`; `Shared state: unchanged` lines dropped; `457.md` carries the gate-state line. The assembled v1.3.0 section opens with that schema line, its `Shared state:` has no `unchanged`, and `Safe to bump mid-workflow:` is as before.
- Task 3: `tests/clock-skills.test.sh` reads `CHANGELOG.md` when `changelog.d/463.md` is assembled away (RED in a release scratch clone, GREEN after).
- Task 4: `docs/setting-up.md` says eight conditional doctor rows, names `gate`, and says the ruleset rows read `not checked` under `gate.mode: local`.
- Task 5: `docs/troubleshooting.md` says 29 entries (counted by command) and the **gate.** entry links `gate.md`.
- Task 6: `docs/review-engine.md` says `gate.prReview` makes `codeo gate` run the `pr` review; `no skill calls` and `the engineer's consent` kept.
- Task 7: `docs/gate.md` has the README back-link and exact doctor-row wording; `docs/configuration.md` and `docs/skills.md` link it.

**Documentation pages changed:** `docs/setting-up.md`, `docs/troubleshooting.md`, `docs/review-engine.md`, `docs/gate.md`, `docs/configuration.md`, `docs/skills.md`.

**Build result:** the suites' `build` is `true`; nothing to compile. Task 8: `bash tests/run.sh` on the branch ends with only the sandbox case above failing. Dry run (`prepare v1.3.0` on a clone of this tip, committed): `prepare` exit 0, `sha256sum -c SHA256SUMS` all `OK`, same suite result (one transient `doctor.test.sh` failure — a git config lock collision from running two suites at once — passes when run alone).

**Deviations:**
- Task 7's first commit put a link inside the phrase `and \`gate\`, printed only when` in `docs/skills.md`, which `tests/doctor.test.sh` (`doctor_gate_docs_name_the_row`) greps verbatim; the suite caught it. The link moved to the end of that clause, text unchanged (`e88fe5e`; `63a9c92` and its revert `adf861f` are the detour).
- The skill's separate whole-branch review was not run: each task's diff was checked against the plan by the controller, and `/codeo:qc` grades the whole change next.

**Not in this round:** Tasks 9-13 (after merge).

### Round 2 — 2026-12-17

(send-back from qc.md round 1)

Each finding was checked against the code before it was fixed (`gate.sh:47-63`, `676-698`, `726`; `doctor.sh:877-880`; `docs/gate.md` "The agy review"): all of F1-F6 held.

- **F1** `docs/review-engine.md` "The cue": a pull request's own `.codeo/config.json` cannot set `gate.prReview`, because the gate reads only the config of the checkout it was started in (it no longer says the project's config cannot).
- **F2** "Consent and cost": a finding is not a veto except under `gate.prReview: required`, where a validated blocking finding fails the pull request in `codeo gate`; under `advisory` it is noted and never blocks.
- **F3** `docs/configuration.md` `gate.mode` row: the doctor `gate` row prints for `local`, and as `fail` for any other value than `github` or `local`.
- **F4-F6** same paragraph and intro: the review runs on every queued pull request that passes the other checks; `manifest pr` is the step before `run pr` when you run it yourself; `pr` runs on demand or from `codeo gate` (also line 82, "separate point, run on demand or from `codeo gate`").
- Not changed, as qc recorded them non-blocking: F7 (`changelog.d/455.md` wording), F8 (`docs/skills.md:377`, pinned by `tests/doctor.test.sh:2304`), F9 (`457.md` credits `clock.*`).

**Documentation pages changed:** `docs/review-engine.md`, `docs/configuration.md`.
**Build result:** the suites' `build` is `true`: exit 0. `review-docs`, `readme`, `links` and `doctor` tests each end `all cases passed` (the implementer ran them; the full suite is `/codeo:qc`'s). Commit `976fefe`.
**Deviations:** none.

## Log

- 2026-12-17 — built Part 1 (Tasks 1-8) · cost: codeo 1.2.0 · 57m · sonnet-5-5 283k in + 10.3M cached / 37k out · time: model 17m47s · tools 23m15s · network 10m06s · engineer 5m26s · idle 0m00s · wall 56m34s · on linux-x86_64
- 2026-12-17 — round 2: fixed qc round 1 F1-F6 · cost: codeo 1.2.0 · 4m · sonnet-5-5 78k in + 2.1M cached / 7k out · time: model 4m26s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m32s · on linux-x86_64
