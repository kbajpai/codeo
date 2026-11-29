# Issue #234 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/234 |
| Branch | `docs/234-release-v1-0-13-once` |
| Owner | kbajpai |
| Updated | 2026-11-29 |

## Where this stands

Branch `docs/234-release-v1-0-13-once` cut off `main` at `c3d483f6d4d4450becc067f793c7f16846d83595`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/234 — Release v1.0.13 once #233 closes, and pin codeo to it |
| State | open · labels `documentation`, `priority: medium` |
| Branch | `docs/234-release-v1-0-13-once` off `main` at `c3d483f` |
| Board | Ready → In progress |

**Problem.** The latest release is v1.0.12, pinned in `.codeo/config.json` (`plugin.ref`). #233 (now closed, PR #236 merged) changed the help of the `codeo` command and its scripts and added a man page and a quick-start guide, so users need a release that carries it. Cut v1.0.13 from `main`: a version-bump and changelog PR, a clean-clone test of the merged commit, the `v1.0.13` tag (pushed by the engineer, not an agent) and a GitHub Release; then a second PR moves this project's own pin to the tag.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] #233 is closed before the release PR is opened.
- [ ] `.claude-plugin/plugin.json` says `1.0.13` and `CHANGELOG.md` has a `## v1.0.13 — <date>` section in place of `## Unreleased`, merged to `main` through a pull request.
- [ ] `bash tests/run.sh` run in a clean clone of the merged commit ends `all cases passed`.
- [ ] `git ls-remote --tags origin` lists `v1.0.13` pointing at that merged commit.
- [ ] `gh release view v1.0.13` shows a release for the tag.
- [ ] `.codeo/config.json` `plugin.ref` is `v1.0.13`, merged through its own pull request.
- [ ] After a dev container rebuild or restart, the installed codeo plugin reports v1.0.13.

**Out of scope.** Any issue other than #233; changing the release checklist or adding release automation.

**Open at intake.** None in the issue. Noted at intake, for `/codeo:plan`: #198 (at qc, back to plan) also edits `README.md` and adds `changelog.d/198.md`, so which of it and the release PR merges first decides whether #198's entry lands in v1.0.13; the issue's list is fixed to #233.

## Log
- 2026-11-29 — initialized: branch docs/234-release-v1-0-13-once off main at c3d483f · cost: 1m · sonnet-5-5 21k in + 428k cached / 3k out
