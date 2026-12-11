# Issue #340 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/340 |
| Branch | `chore/340-release-v1-1-1-main` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Initialized: branch `chore/340-release-v1-1-1-main` cut off `origin/main` at `7a909fac2e51b13ee9a230ac1d237411c88d1879` and pushed. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-12-11 — approved by the engineer at the review gate

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/340 — Release v1.1.1 from main, check the README, and pin codeo to it |
| State | open · labels `priority: medium` |
| Branch | `chore/340-release-v1-1-1-main` off `main` at `7a909fa` |
| Board | Ready → In progress |

**Problem.** The latest release is v1.1.0. Since then `main` has gained the changes recorded in `changelog.d/` (#289–#314), and none reaches an installed codeo until it is released. Cut v1.1.1 (a patch bump, no config schema change) from `main` as it stands when the release starts, following `docs/release-checklist.md`; `tools/release.sh prepare` makes the release pull request, which also moves `plugin.ref` to `v1.1.1`. `publish` and the tag push are the engineer's own actions. The README and `docs/` are checked against what is released.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] The release pull request is merged to `main`: `.claude-plugin/plugin.json` says `1.1.1`, `.codeo/config.json` `plugin.ref` is `v1.1.1`, `CHANGELOG.md` has a `## v1.1.1 — <date>` section built from the fragments, and the fragments are removed.
- [ ] The changelog section's `Safe to bump mid-workflow` line names the `containers.sh --force` step.
- [ ] The README and `docs/` match what v1.1.1 does.
- [ ] `bash tools/release.sh publish v1.1.1` completes: the clean-clone suite passes and the `SHA256SUMS` checks pass.
- [ ] `git ls-remote --tags origin` lists `v1.1.1` pointing at the release commit.
- [ ] `gh release view v1.1.1` shows a release built from the changelog section, with `SHA256SUMS` attached.
- [ ] After a dev container rebuild or restart, the installed codeo plugin reports v1.1.1.

**Out of scope.** Waiting for #294, #322, #325, #326 or any other issue. Changing the release checklist or `tools/release.sh`. Fixing #338; if it makes the clean-clone suite fail at `publish`, that is reported on #338.

**Open at intake.** None recorded by the issue.

## Log

- 2026-12-11 — initialized: branch chore/340-release-v1-1-1-main off main at 7a909fa · cost: codeo 1.1.0 · 1m · sonnet-5-5 24k in + 682k cached / 3k out
