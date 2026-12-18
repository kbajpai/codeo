# Issue #483 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/483 |
| Branch | `feat/483-release-v1-4-0-enable` |
| Updated | 2026-12-18 |

## Where this stands

Round 2 (`docs/plans/2026-12-18-release-v1-4-0-local-gate-483-round-2.md`, Tasks 1-4) is built, reviewed and pushed, answering `qc.md` round 1. Round 1 built Part 1 of `docs/plans/2026-12-18-release-v1-4-0-local-gate-483.md` (Tasks 1-11); the build command (`true`, suite `shell`) exits 0. Part 2 (Tasks 12-19: pins, the `release/v1.4.0` PR, `publish`, the rebuild, the throwaway pull request and the gatekeeper runs) starts after this branch's PR merges and is mostly the engineer's own actions. Nothing is open. Next is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-18 — **Promises for `/codeo:triage`** (Q8 option A left these out of the plan; none is filed now): the two undocumented `install.sh` messages in `docs/installing.md` (the replaced-launcher line after `--replace-command`, and the part-way failure line); the missing pointer in `docs/setting-up.md` and `.devcontainer/README.md` that the `triage`, `cleanup` and `issue` overlays need the home-sync sentence copied by hand; the undocumented `usage.sh: the agy runs could not be read` line; the `clock.sh` header comment that still says `ISO-8601 UTC`; and `docs/release-checklist.md` step 5, which names `/codeo:doctor` for the ruleset check although under `gate.mode` `local` the seven `ruleset` rows read `not checked`, so `bash tools/rulesets.sh check` is the only ruleset check.
- 2026-12-18 — **Minor, parked:** `docs/clock.md` names only the `±HH:MM` offset although `lib/epoch.jq` also accepts `±HHMM`; it matches the documented contract in `usage.sh`, so it was left.
- 2026-12-18 — **Task 3 was a GitHub write**, approved through Q4: the label `ready-to-merge` (description "Queued for codeo gate", colour `0E8A16`) now exists on `kbajpai/codeo`.
- 2026-12-18 — **Known sandbox failure**, as in the plan: `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (want exit 15, got 127; `rm` here is a harness wrapper). It was the only failure on the branch and on the rehearsed release commit.

## Outcome

### Built

- **Task 1.** `changelog.d/451.md`, `452.md` and `473.md` say `Shared state: none`; the assembled section reads `Config schema: unchanged` and `Shared state: none`.
- **Task 2.** `.codeo/config.json` has `gate`: `mode` `local`, `macHost` `studio.lan`, `macMode` `advisory`, `prReview` `off`, `queueLabel` `ready-to-merge`. `bash scripts/gate.sh settings` prints exactly those five lines. `bash scripts/doctor.sh` exits 0 before and after; the seven `ruleset` rows now read `not checked, gate.mode is local`, and the new `gate` row is `ok` with `studio.lan does not answer ssh (macMode advisory)` (this container cannot reach the Mac, an unverified note, not a failure).
- **Task 3.** The label above (count 0 → 1).
- **Tasks 4-9, documentation.** `docs/setting-up.md` (entering the home container fast-forwards the clone when it holds `home-sync.sh`), `docs/container-templates.md` (`home-sync.sh` listed), `docs/home-checkout.md` and `.devcontainer/README.md` (the tracker's redaction list names the `Cookie`, key-name and URL-parameter forms), `docs/skills.md` (the `gate` row also fails on a shellcheck/pin mismatch), `docs/review-engine.md` (hyphen spellings), `docs/clock.md` (`--since <ISO-8601>`). Each sentence was checked against the script it describes.
- **Task 10, documentation.** `docs/gate.md`: "First run" says what has run on real hardware and what has not (a pull request merged through the gate, `watch`, the Mac host read from config); a new "Setting up the Mac" list; `jq` added to the Mac's requirements, which `tests/mac-check.sh` needs. `CONTRIBUTING.md`: a new "The local merge queue here" section. No host name and no issue number in a product page.
- **Task 11, proof.** `bash tests/run.sh` on the branch: the one known failure above, nothing else. Rehearsal in a scratch clone of the branch tip on `release/v1.4.0`: `tools/release.sh prepare v1.4.0` exits 0, `sha256sum -c SHA256SUMS` is all `OK`, `.gate.mode` is still `local` and `.plugin.sha` is cleared, `changelog.d/` is empty, the section opens `Config schema: unchanged` / `Shared state: none`, and the suite on that commit has the same single known failure.

### Documentation pages changed

`docs/setting-up.md`, `docs/container-templates.md`, `docs/home-checkout.md`, `.devcontainer/README.md`, `docs/skills.md`, `docs/review-engine.md`, `docs/clock.md`, `docs/gate.md`, `CONTRIBUTING.md`. No wiki module.

### Deviations from the plan

- Tasks 1-3, 4-9 were each dispatched as one batch (one commit per task), a ruling recorded in the ledger. Task 10 needed one fix commit (`70182aa`) after review: `jq` added to `docs/gate.md`'s Requirements sentence, the Mac `PATH` wording made exact, and "sends no pull request to Google" in `CONTRIBUTING.md`.
- Task 7's failing check (`grep -c pin` on that line) printed `1`, not `0`, because the line already contains `plugin-pin`; the implementer used `grep -c 'shellcheck.sh --pin'` (0 → 1). Task 5's proof command needed `sort -u` on the manifest side.
- Task 2's expected `gate.sh settings` output in the plan is `key=value` lines without a `codeo gate:` prefix, as the code prints them.

### Round 2 — 2026-12-18
(after plan.md round 2, which answers qc.md round 1)

`docs/plans/2026-12-18-release-v1-4-0-local-gate-483-round-2.md`, Tasks 1-4, built, reviewed and pushed; the build command (`true`) exits 0.

- **Task 1 (F1).** `changelog.d/421.md`, `451.md`, `452.md` and `473.md` say `Config schema: 1 (unchanged)` (commit `36f2e47`); `403.md` and `433.md` have no such line and are untouched. The assembled section opens `Config schema: 1 (unchanged)` / `Shared state: none`.
- **Task 2 (F2, F6).** `CONTRIBUTING.md` "The local merge queue here" says the workflows run on every pull request, that the required checks `tests` and `qc-verdict` decide a merge, and that the `macos` job runs but is not required, so with the Mac worker in `advisory` mode no Mac result blocks a merge. It also says what `/codeo:doctor`'s `gate` row does in every checkout and that `tools/rulesets.sh check` does not do `ruleset-claims` (commit `2339784`). Every clause was checked against `ci.yml`, `main-checks.json`, `scripts/doctor.sh` and `tools/rulesets.sh`; none was dropped.
- **Task 3 (F3-F5).** `docs/gate.md` "First run" lists four things not yet run (`--no-merge` and its proof comment added), "Setting up the Mac" has a Remote Login bullet, and the `jq` sentence says the suites `tests/mac-check.sh` runs use `jq` (commit `f3e11cd`).
- **Task 4, proof.** `bash tests/run.sh` on the branch: the one known sandbox failure and nothing else. Rehearsal in a scratch clone on `release/v1.4.0`: `prepare v1.4.0` exit 0, `sha256sum -c SHA256SUMS` all `OK`, `.gate.mode` `local`, section opens `Config schema: 1 (unchanged)` / `Shared state: none`; then `assemble v1.5.0` on a one-bullet fragment with no header exits 0 and its section opens `Config schema: 1 (unchanged)`, so the next release can read the schema line.
- **Documentation pages changed:** `CONTRIBUTING.md`, `docs/gate.md`.
- **Deviations:** none from round 2's plan. Round 1's plan was amended in two places by `/codeo:plan` (Task 12 Step 5 and Task 15 Step 1 expect `Config schema: 1 (unchanged)`). Parked, minor: `CONTRIBUTING.md` says `doctor` probes the Mac host over `ssh` without adding that it does so only when `macMode` is not `off`, which holds for this repository.

## Log

- 2026-12-18 — implemented: Part 1 (Tasks 1-11) of docs/plans/2026-12-18-release-v1-4-0-local-gate-483.md · cost: codeo 1.3.0 · 25m · sonnet-5-5 347k in + 10.2M cached / 40k out · time: model 16m59s · tools 0m20s · network 0m10s · engineer 7m55s · idle 0m00s · wall 25m24s · on linux-x86_64
- 2026-12-18 — implemented round 2: docs/plans/2026-12-18-release-v1-4-0-local-gate-483-round-2.md (Tasks 1-4) · cost: codeo 1.3.0 · 16m · sonnet-5-5 140k in + 5.1M cached / 16k out · time: model 12m32s · tools 0m04s · network 0m03s · engineer 3m31s · idle 0m00s · wall 16m10s · on linux-x86_64
