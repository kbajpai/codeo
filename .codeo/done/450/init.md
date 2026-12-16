# Issue #450 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/450 |
| Branch | `chore/450-release-v1-2-0-once` |
| Owner | kbajpai |
| Updated | 2026-12-16 |

## Where this stands

Branch `chore/450-release-v1-2-0-once` cut off `main` at `9c30fbf5a2b9c96ca54974d2e3945af4f67bb971`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container. The issue says the release pull request is made on a `release/v1.2.0` worktree branch that carries no dossier, so `/codeo:plan` should settle how this workflow's own branch relates to it.

## Questions

None.

## Notes

- 2026-12-16 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/450 — Release v1.2.0 once #402 is closed |
| State | open · labels `priority: medium` |
| Branch | `chore/450-release-v1-2-0-once` off `main` at `9c30fbf` |
| Board | Ready → In progress |

**Problem.** Cut release `v1.2.0` from `main` now that #402 (PR #449) is merged and closed: refresh image pins with `tools/pins.sh`, open a release pull request on `release/v1.2.0` made by `tools/release.sh prepare v1.2.0`, then run `tools/release.sh publish v1.2.0` after merge for the tag and GitHub Release. Check the README and `docs/` against what is released. The release pull request also moves this project's codeo pin (`plugin.ref`) to `v1.2.0`. The latest release is `v1.1.1` (2026-12-11); the release contains everything merged to `main` when it starts, and anything merged later ships in a later version.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] #402 (PR #449) is merged and closed before the release pull request opens.
- [ ] `bash tools/pins.sh check` passes (after `refresh` if any pin moved).
- [ ] The `release/v1.2.0` pull request is merged to `main`: `.claude-plugin/plugin.json` says `1.2.0`, `.codeo/config.json` `plugin.ref` is `v1.2.0` (with stale `plugin.sha` cleared), `CODEO_VERSION` and `codeo.1` `.TH` are `1.2.0`, `CHANGELOG.md` has a `## v1.2.0 — <date>` section built from `changelog.d/`, the fragments are removed, and `SHA256SUMS` matches all covered files.
- [ ] `README.md` and `docs/` match what `v1.2.0` does.
- [ ] `bash tools/release.sh publish v1.2.0` (run by the engineer) completes: the clean-clone test suite passes and `SHA256SUMS` checks pass.
- [ ] `git ls-remote --tags origin` lists `v1.2.0` pointing at the release commit.
- [ ] `gh release view v1.2.0` shows the release built from the changelog section, with `SHA256SUMS` attached.
- [ ] After updating/rebuilding, the installed `codeo` command and plugin report `1.2.0`.

**Out of scope.** Waiting for `#403`, `#404`, `#406`, `#407`, or any issue other than `#402`. Changing `docs/release-checklist.md` or `tools/release.sh`. Post-release housekeeping (`docs/release-checklist.md` step 9: `/codeo:triage` and `scripts/prune.sh`), which can run separately right after `v1.2.0` publishes.

**Open at intake.** None stated by the issue. Key requirements it names: follow `docs/release-checklist.md` steps 6-8 on a `release/v1.2.0` worktree branch that carries no dossier; run `bash tools/pins.sh refresh` and `check` first and commit the three Dockerfiles as their own commit if anything changed; inspect `git diff` and the assembled `CHANGELOG.md` section after `prepare`; verify the new section's `Config schema:`, `Shared state:` and `Safe to bump mid-workflow:` lines for everything merged since `v1.1.1`. `publish` and the tag push are the engineer's own actions; an agent does not run them.

## Log

- 2026-12-16 — initialized: branch chore/450-release-v1-2-0-once off main at 9c30fbf5a2b9c96ca54974d2e3945af4f67bb971 · cost: codeo 1.1.1 · 0m · sonnet-5-5 25k in + 811k cached / 2k out · time: model 0m15s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m22s · on linux-x86_64
