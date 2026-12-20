# Issue #516 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/516 |
| Branch | `feat/516-release-v1-5-0-main` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Initialized: branch `feat/516-release-v1-5-0-main` off `main` at `31a7a72c`. Nothing is open; `/codeo:plan` runs next.
Note for the plan: the issue says the release pull request is made on a `release/v1.5.0` worktree branch that carries no dossier, and that `publish` and the tag push are the engineer's own actions.

## Questions

None.

## Notes

- 2026-12-20 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/516 — Release v1.5.0 from main, check the README, and pin codeo to it |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/516-release-v1-5-0-main` off `main` at `31a7a72c9543f8c7d657e31d50d5d2df9b648d06` |
| Board | Ready → In progress |

**Problem.** Cut release `v1.5.0` from `main` now, with no gate on any other issue. Refresh image pins with `tools/pins.sh`, open a release pull request on `release/v1.5.0` (no dossier) made by `tools/release.sh prepare v1.5.0`, and after merge the engineer runs `tools/release.sh publish v1.5.0` for the tag and GitHub Release. README and `docs/` are checked against what is released, and the release pull request also moves this project's codeo pin (`plugin.ref`) to `v1.5.0`. The latest release is `v1.4.0` (2026-12-18); eleven commits have landed on `main` since, with fragments queued in `changelog.d/`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] The version (`v1.5.0`) is confirmed against the merged `changelog.d/` fragments on `main` when the release starts.
- [ ] `bash tools/pins.sh check` passes (after `refresh` if any pin moved).
- [ ] The `release/v1.5.0` pull request is merged to `main`: `.claude-plugin/plugin.json` says `1.5.0`, `.codeo/config.json` `plugin.ref` is `v1.5.0` (with stale `plugin.sha` cleared), `CODEO_VERSION` and `codeo.1` `.TH` are `1.5.0`, `CHANGELOG.md` has a `## v1.5.0 — <date>` section built from `changelog.d/`, the fragments are removed, and `SHA256SUMS` matches all covered files.
- [ ] `README.md` and `docs/` match what `v1.5.0` does.
- [ ] `bash tools/release.sh publish v1.5.0` (run by the engineer) completes: the clean-clone test suite passes and `SHA256SUMS` checks pass.
- [ ] `git ls-remote --tags origin` lists `v1.5.0` pointing at the release commit.
- [ ] `gh release view v1.5.0` shows the release built from the changelog section, with `SHA256SUMS` attached.
- [ ] After updating/rebuilding, the installed `codeo` command and plugin report `1.5.0`.

**Out of scope.** Waiting for, or folding in, any open issue. Changing `docs/release-checklist.md` or `tools/release.sh`. Post-release housekeeping (`docs/release-checklist.md` step 9: `/codeo:triage` and `scripts/prune.sh`).

**Open at intake.** Q1 (cut now or wait on an open issue) and Q2 were closed by the issue's approval: cut now, no gate. See `.codeo/516/issue.md`.

## Log

- 2026-12-20 — initialized: branch feat/516-release-v1-5-0-main off main at 31a7a72c · cost: codeo 1.4.0 · 1m · sonnet-5-5 58k in + 467k cached / 4k out ·  · time: model 0m27s · tools 0m01s · network 0m04s · engineer 0m00s · idle 0m00s · wall 0m32s · on linux-x86_64
