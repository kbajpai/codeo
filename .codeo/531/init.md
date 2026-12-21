# Issue #531 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/531 |
| Branch | `feat/531-release-v1-5-1-main` |
| Owner | kbajpai |
| Updated | 2026-12-21 |

## Where this stands

Initialized. Branch `feat/531-release-v1-5-1-main` cut off `main` at `e4779b4a`; claim pushed. Next: `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-21 — approved in advance by the command that started this run
- 2026-12-21 — the issue itself says the release runs on a `release/v1.5.1` worktree branch with no dossier; this branch carries only the init dossier and plan should say how the two relate.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/531 — Release v1.5.1 from main, check the README, and pin codeo to it |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/531-release-v1-5-1-main` off `main` at `e4779b4a8832e4581b0fbc998665d625a62e89c4` |
| Board | Ready → In progress |

**Problem.** `v1.5.0` (2026-12-20) is the latest release and `main` has since gained four commits
(#475, #476, #519, #529) that are fixes and hardening only. Cut `v1.5.1` from current `main`: refresh
pins, open the `release/v1.5.1` pull request through `tools/release.sh prepare`, and after merge the
engineer runs `tools/release.sh publish` for the tag and GitHub Release. The release PR also moves
`plugin.ref` to `v1.5.1`, and README and `docs/` are checked against what is released.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] The version (`v1.5.1`) is confirmed against the merged `changelog.d/` fragments on `main` when the release starts.
- [ ] A `changelog.d/` fragment for #529 exists, and the `v1.5.1` section covers #475, #476, #519 and #529.
- [ ] `bash tools/pins.sh check` passes (after `refresh` if any pin moved).
- [ ] The `release/v1.5.1` pull request is merged to `main`: `.claude-plugin/plugin.json` says `1.5.1`, `.codeo/config.json` `plugin.ref` is `v1.5.1` (with stale `plugin.sha` cleared), `CODEO_VERSION` and `codeo.1` `.TH` are `1.5.1`, `CHANGELOG.md` has a `## v1.5.1 — <date>` section built from `changelog.d/`, the fragments are removed, and `SHA256SUMS` matches all covered files.
- [ ] `README.md` and `docs/` match what `v1.5.1` does.
- [ ] `bash tools/release.sh publish v1.5.1` (run by the engineer) completes: the clean-clone test suite passes and `SHA256SUMS` checks pass.
- [ ] `git ls-remote --tags origin` lists `v1.5.1` pointing at the release commit.
- [ ] `gh release view v1.5.1` shows the release built from the changelog section, with `SHA256SUMS` attached.
- [ ] After updating/rebuilding, the installed `codeo` command and plugin report `1.5.1`.

**Out of scope.** Waiting for or folding in any open issue; changing `docs/release-checklist.md` or
`tools/release.sh`; post-release housekeeping (checklist step 9: `/codeo:triage`, `scripts/prune.sh`).

**Open at intake.** Whether `v1.5.1` (patch) still fits the merged `changelog.d/` fragments at release
start (intake Q1; the issue's first criterion confirms it).

## Log

- 2026-12-21 — initialized: branch feat/531-release-v1-5-1-main off main at e4779b4a · cost: codeo 1.5.0 · 0m · sonnet-5-5 58k in + 474k cached / 2k out · time: model 0m19s · tools 0m05s · network 0m05s · engineer 0m00s · idle 0m00s · wall 0m29s · on linux-x86_64
