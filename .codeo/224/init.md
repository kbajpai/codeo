# Issue #224 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/224 |
| Branch | `feat/224-release-v1-0-12-main` |
| Owner | kbajpai |
| Updated | 2026-11-28 |

## Where this stands

Branch `feat/224-release-v1-0-12-main` is to be cut off `main` at `3c30e5c` and pushed as the claim. Nothing is open; the next step is `/codeo:plan`, run in this issue's container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/224 — Release v1.0.12 from main once #223 is closed, check the README, and pin codeo to it |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/224-release-v1-0-12-main` off `main` at `3c30e5c` |
| Board | Ready → In progress |

**Problem.** The latest release is v1.0.11 and this project pins it. Since then #181, #217, #207 and #223 have merged to `main`, and none of it reaches this project's sessions or containers until it is released and pinned. v1.0.12 is cut from `main` now that #223 is closed: `README.md` is checked against the code, a version-bump and changelog pull request turns `## Unreleased` and the changelog fragments into a `## v1.0.12` section, the merged commit is tested from a clean clone, the tag and a GitHub Release follow, and a second pull request moves this project's `.codeo/config.json` pin to the tag.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] #223 is closed before the release pull request is opened.
- [ ] Every mismatch between `README.md` and the code at the release commit is fixed in the release PR, and `bash tests/readme.test.sh` passes.
- [ ] `.claude-plugin/plugin.json` says `1.0.12` and `CHANGELOG.md` has a `## v1.0.12 — <date>` section in place of `## Unreleased`, with an entry for each of #181, #207, #217 and #223, merged through a pull request.
- [ ] `bash tests/run.sh` in a clean clone of the merged commit ends `all cases passed`.
- [ ] `git ls-remote --tags origin` lists `v1.0.12` pointing at that merged commit.
- [ ] `gh release view v1.0.12` shows a release for the tag.
- [ ] `.codeo/config.json` `plugin.ref` is `v1.0.12`, merged through its own pull request.
- [ ] After a dev container rebuild or restart, the installed codeo plugin reports v1.0.12.

**Out of scope.** Waiting for any issue other than #223, and issues filed after this one; pins other than this project's `.codeo/config.json`; changing the release checklist or adding release automation. Tagging is the engineer's own action; an agent does not push the tag.

**Open at intake.** None. Issues #226 and #227 (QC leftovers) ship in a later version; F18 of #207 (`docs/release-checklist.md` step 6 on a leftover `## Unreleased`) is filed in #226 and matters to this release: `main` carries a `## Unreleased` section that must be folded into a fragment first.

## Log

- 2026-11-28 — initialized: branch feat/224-release-v1-0-12-main off main at 3c30e5c · cost: unavailable
