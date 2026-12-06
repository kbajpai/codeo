# Issue #286 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/286 |
| Branch | `chore/286-release-v1-1-0-once` |
| Owner | kbajpai |
| Updated | 2026-12-05 |

## Where this stands

Draft, awaiting approval. Branch `chore/286-release-v1-1-0-once` to be cut off `main` at 8dfaa96. The gate is clear: #194, #267 and #268 are all closed.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/286 — Release v1.1.0 once #194, #267 and #268 are closed |
| State | open · labels `priority: medium` |
| Branch | `chore/286-release-v1-1-0-once` off `main` at 8dfaa96 |
| Board | Ready → In progress |

**Problem.** The latest release is v1.0.14. Since then #194 (multi-engineer safety, children #195-#201), #267 and #268 (host service and host pool) and other changes with fragments in `changelog.d/` have merged. Cut v1.1.0, a minor bump, from `main`: a release pull request made by `tools/release.sh prepare` (which also moves `plugin.ref` to the new tag), then `tools/release.sh publish v1.1.0` for the tag and GitHub Release, both run by the engineer. Check the README and `docs/` against what the release does, in particular multi-engineer use and the host pool.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] #194, #267 and #268 are closed before the release pull request opens.
- [ ] The release pull request is merged to `main`: `.claude-plugin/plugin.json` says `1.1.0`, `.codeo/config.json` `plugin.ref` is `v1.1.0`, `CHANGELOG.md` has a `## v1.1.0 — <date>` section built from the fragments, and the fragments are removed.
- [ ] The README and `docs/` match what v1.1.0 does.
- [ ] `bash tools/release.sh publish v1.1.0` completes: the clean-clone suite passes and the `SHA256SUMS` checks pass.
- [ ] `git ls-remote --tags origin` lists `v1.1.0` pointing at the release commit.
- [ ] `gh release view v1.1.0` shows a release built from the changelog section, with `SHA256SUMS` attached.
- [ ] After a dev container rebuild or restart, the installed codeo plugin reports v1.1.0.

**Out of scope.** Waiting for any issue other than #194, #267 and #268. Changing the release checklist or `tools/release.sh`.

**Open at intake.** None. The release contains everything on `main` when it starts; anything merged later ships in a later version. `publish` and the tag push are the engineer's own actions; an agent does not run them.

## Log

- 2026-12-06 — initialized: branch chore/286-release-v1-1-0-once off main at 8dfaa96 · cost: codeo 1.0.14 · 20m · sonnet-5-5 21k in + 891k cached / 4k out
