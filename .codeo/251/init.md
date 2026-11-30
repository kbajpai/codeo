# Issue #251 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/251 |
| Branch | `feat/251-release-v1-0-14-main` |
| Owner | kbajpai |
| Updated | 2026-11-30 |

## Where this stands

Branch `feat/251-release-v1-0-14-main` cut off `main` at 4a5c652 and pushed. Q1 answered: the release includes #249 and #200. Next step: `/codeo:plan` in the issue's container.

## Questions

### Q1 — #249 and #200 are now on `main`: include them in v1.0.14?

**Why it matters:** the issue was filed when #249 and #200 were in flight. Its Key Requirements say the release contains "#239, #240, #243 and #246", and its Out of Scope says "Waiting for or including #249 and #200". Since then both merged to `main`: `90a6c5c` (#249, PR #252) and `4a5c652` (#200, PR #253). A release cut from `main` carries them, `changelog.d/` will hold their fragments, and the changelog section with its `Shared state` and `Safe to bump mid-workflow` lines must cover them (#200 adds a version stamp and a lock-verify refusal, which touches shared state).
**Options:** include them, since they are on `main` and the release is cut from `main` (my recommendation; the issue's list is then read as what was merged when it was filed, not a ceiling) · cut the release from `468d32b`, the commit before them, which excludes them but tags a commit that is not the tip of `main` and goes against checklist step 7.

**Answer:**
Yes, include them. Everything in `main` has to be released (the engineer, 2026-11-30).

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/251 — Release v1.0.14 from main, check the README, and pin codeo to it |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/251-release-v1-0-14-main` off `main` at 4a5c652 |
| Board | Ready → In progress |

**Problem.** The latest release is v1.0.13, pinned in `.codeo/config.json`. Six changes have merged since (#239, #240, #246, #243, and #249 and #200, which merged after the issue was filed), and users and this project's containers get none of them until a release is cut. Cut v1.0.14 from `main` by following `docs/release-checklist.md` steps 6-8 (assemble the changelog with `tools/changelog.sh`, bump the version, test a clean clone, tag, GitHub Release), check the README against what the release prints, then move this project's pin to the new tag in a second pull request.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `.claude-plugin/plugin.json` says `1.0.14` and `CHANGELOG.md` has a `## v1.0.14 — <date>` section built from the fragments, with the fragments removed, merged to `main` through a pull request.
- [ ] The README matches what `/codeo:doctor` and `/codeo:meta` print in v1.0.14.
- [ ] `bash tests/run.sh` run in a clean clone of the merged commit ends `all cases passed`.
- [ ] `git ls-remote --tags origin` lists `v1.0.14` pointing at that merged commit.
- [ ] `gh release view v1.0.14` shows a release for the tag.
- [ ] `.codeo/config.json` `plugin.ref` is `v1.0.14`, merged through its own pull request.
- [ ] After a dev container rebuild or restart, the installed codeo plugin reports v1.0.14.

**Out of scope.** Waiting for or including #249, #200 or any other issue not merged when the release starts. Changing the release checklist or adding release automation.

**Open at intake.** The issue lists #239, #240, #243 and #246 and excludes #249 and #200, which were in flight when it was filed; both merged to `main` since. Q1 settles it: the release includes everything on `main`, so #249 and #200 ship in v1.0.14 and the Out of scope line above about them no longer applies. The changelog section must cover them, including `Shared state` and `Safe to bump mid-workflow` for #200.

## Log

- 2026-11-30 — initialized: branch feat/251-release-v1-0-14-main off main at 4a5c652 · cost: 3m · sonnet-5-5 238k in + 1.1M cached / 3k out
