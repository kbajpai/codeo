# Issue #483 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/483 |
| Branch | `feat/483-release-v1-4-0-enable` |
| Owner | kbajpai |
| Updated | 2026-12-18 |

## Where this stands

Branch `feat/483-release-v1-4-0-enable` cut off `main` at `dd60da47801d57d0aa945a14652f79032968d9e9`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-18 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/483 — Release v1.4.0 and enable local codeo gate with Mac Studio testing |
| State | open · labels `enhancement`, `priority: high` |
| Branch | `feat/483-release-v1-4-0-enable` off `main` at `dd60da4` |
| Board | Ready → In progress |

**Problem.** `v1.3.0` shipped `codeo gate` (#457) and authenticated private-repo support (#456). The first live Linux + Mac Studio dry-run found four real-hardware defects, now fixed on `main` (#473, PR #481), together with #403, #421, #433, #451 and #452. The issue asks to cut and publish `v1.4.0` from `main` and to configure `kbajpai/codeo` for local `codeo gate` on the Linux gatekeeper with the Mac Studio (`studio.lan`) as the macOS test worker, proving the path on real hardware while `.github/workflows/` stays as it is.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] The version (`v1.4.0`) is confirmed against the merged `changelog.d/` fragments on `main` when the release starts.
- [ ] `.codeo/config.json` sets `gate.mode` to `"local"` with the Mac Studio worker configured (`gate.macHost` and `gate.macMode`), and both `bash scripts/doctor.sh` and `codeo gate status` pass on the Linux gatekeeper.
- [ ] `bash tools/pins.sh check` passes (after `refresh` if any pin moved).
- [ ] The `release/v1.4.0` pull request is merged to `main`: `.claude-plugin/plugin.json` says `1.4.0`, `.codeo/config.json` `plugin.ref` is `v1.4.0` (with stale `plugin.sha` cleared), `CODEO_VERSION` and `codeo.1` `.TH` are `1.4.0`, `CHANGELOG.md` has a `## v1.4.0 — <date>` section built from `changelog.d/`, the fragments are removed, and `SHA256SUMS` matches all covered files.
- [ ] `README.md` and `docs/` (including `docs/gate.md`) match what `v1.4.0` does and reflect local Mac testing setup.
- [ ] `bash tools/release.sh publish v1.4.0` (run by the engineer) completes: the clean-clone test suite passes, `SHA256SUMS` checks pass, `git ls-remote --tags origin` lists `v1.4.0` pointing at the release commit, and `gh release view v1.4.0` shows the release built from the changelog section with `SHA256SUMS` attached.
- [ ] After updating/rebuilding, the installed `codeo` command and plugin report `1.4.0`.
- [ ] A live validation run on the Linux gatekeeper + Mac Studio worker (`codeo gate run <PR#> --dry-run` and `--no-merge` on a real PR) exits `0` with `tests/mac-check.sh` passing on macOS.
- [ ] `.github/workflows/ci.yml` and `.github/workflows/qc-verdict.yml` remain intact.

**Out of scope.** Waiting for #476 or #482 before cutting `v1.4.0`; disabling or removing `.github/workflows/ci.yml` (including its `macos` job) or `.github/workflows/qc-verdict.yml`; flipping `kbajpai/codeo` from public to private; changing `docs/release-checklist.md` or `tools/release.sh`.

**Open at intake.** The issue leaves the `gate.prReview` and `gate.queueLabel` choices to `/codeo:plan`, and says to confirm the version against the merged `changelog.d/` fragments when the release starts.

## Log

- 2026-12-18 — initialized: branch feat/483-release-v1-4-0-enable off main at dd60da47801d57d0aa945a14652f79032968d9e9 · cost: codeo 1.3.0 · 1m · sonnet-5-5 31k in + 955k cached / 5k out · time: model 0m32s · tools 0m00s · network 0m06s · engineer 0m00s · idle 0m00s · wall 0m38s · on linux-x86_64
