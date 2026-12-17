# Issue #467 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/467 |
| Branch | `feat/467-release-v1-3-0-main` |
| Owner | kbajpai |
| Updated | 2026-12-17 |

## Where this stands

Branch `feat/467-release-v1-3-0-main` cut off `main` at `fd34853748cde56f09db0263c87445808bd427c0`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`. The release itself is cut on a separate `release/v1.3.0` worktree branch with no dossier (docs/release-checklist.md step 6); this branch carries only this dossier.

## Questions

None.

## Notes

- 2026-12-17 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/467 — Release v1.3.0 from main once #456 closes, and check the README |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/467-release-v1-3-0-main` off `main` at `fd34853` |
| Board | Ready → In progress |

**Problem.** Cut `v1.3.0` from `main`. The gate, #456, is merged (PR #468) and closed. Refresh the image pins, open a `release/v1.3.0` PR made by `tools/release.sh prepare v1.3.0` (no dossier), and after the merge the engineer runs `tools/release.sh publish v1.3.0` for the tag and GitHub Release. The release PR also moves `plugin.ref` to `v1.3.0`. The contents are whatever is on `main` at the start (since v1.2.0: #455, #457, #463, #456 and the #460 test fix); the version is confirmed against the merged `changelog.d/` fragments, and the README and `docs/` are checked against what ships.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] #456 is merged and closed before the release pull request opens.
- [ ] The version was confirmed against the merged `changelog.d/` fragments when the release started.
- [ ] `bash tools/pins.sh check` passes (after `refresh` if any pin moved).
- [ ] The `release/v1.3.0` pull request is merged to `main`: `.claude-plugin/plugin.json` says `1.3.0`, `.codeo/config.json` `plugin.ref` is `v1.3.0` (with stale `plugin.sha` cleared), `CODEO_VERSION` and `codeo.1` `.TH` are `1.3.0`, `CHANGELOG.md` has a `## v1.3.0 — <date>` section built from `changelog.d/`, the fragments are removed, and `SHA256SUMS` matches all covered files.
- [ ] `README.md` and `docs/` match what `v1.3.0` does.
- [ ] `bash tools/release.sh publish v1.3.0` (run by the engineer) completes: the clean-clone test suite passes and `SHA256SUMS` checks pass.
- [ ] `git ls-remote --tags origin` lists `v1.3.0` pointing at the release commit.
- [ ] `gh release view v1.3.0` shows the release built from the changelog section, with `SHA256SUMS` attached.
- [ ] After updating/rebuilding, the installed `codeo` command and plugin report `1.3.0`.

**Out of scope.** Waiting for any issue other than #456; changing `docs/release-checklist.md` or `tools/release.sh`; step 9 housekeeping (`/codeo:triage`, `scripts/prune.sh`).

**Open at intake.** None; the issue's own questions (version v1.3.0, gate #456 only, priority medium) were answered before filing.

## Log

- 2026-12-17 — initialized: branch feat/467-release-v1-3-0-main off main at fd34853 · cost: codeo 1.2.0 · 0m · sonnet-5-5 23k in + 475k cached / 3k out · time: model 0m18s · tools 0m01s · network 0m09s · engineer 0m00s · idle 0m00s · wall 0m28s · on linux-x86_64
- 2026-12-17 — resumed: by kbajpai after a lost container · cost: codeo 1.2.0 · 1m · sonnet-5-5 57k in + 397k cached / 2k out · time: model 0m19s · tools 0m01s · network 0m08s · engineer 0m00s · idle 0m00s · wall 0m28s · on linux-x86_64 
