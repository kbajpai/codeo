# Issue #607 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/607 |
| Branch | `docs/607-remove-wiki-refresh-codeo-close` |
| Updated | 2026-12-25 |

## Where this stands

All seven plan tasks are committed and the tree builds. Next: `/codeo:qc`.

## Questions

None.

## Notes

- Follow-up to file with `/codeo:issue` from a home checkout: `tests/script-progress.test.sh`
  (`t_wiki_progress`) fails when `GIT_CONFIG_GLOBAL` is set in the environment, as it is in this
  issue's container, because the test relies on its scratch `$HOME/.gitconfig`. It fails the same
  way on the base branch.
- Before this repository pins a release carrying `/codeo:docs`: the installed v1.9.0 `/codeo:wiki`
  and close step 13a read `.codeo/overlays/wiki.md`, which this branch removes, so they would fall
  back to the four default pages. Do not run them against this repository; decline the wiki offer
  when closing #607.

## Outcome

**Built**
- `scripts/docs-branch.sh`: `open`, `manpages`, `diff`, `publish`, `remove`.
- `hooks/home-guard.sh`: file tools are allowed in a marked `docs/refresh-*` worktree.
- `/codeo:docs` replaces `/codeo:wiki` (skill, overlay, extension points, `role.sh` template 4,
  `wiki.sh`); `doctor` and `wiki.sh` refuse a leftover `wiki.md`.
- `/codeo:close` has no wiki refresh.
- `changelog.d/607.md`.

**Documentation changed:** `docs/wiki.md`, `home-checkout.md`, `handoff.md`, `troubleshooting.md`,
`configuration.md`, `review-engine.md`, `setting-up.md`, `container-templates.md`,
`extension-points.md`, `skills.md`, `skills-inventory.md`, `README.md`, `.devcontainer/README.md`,
`CONTRIBUTING.md`.

**Build:** every configured suite's `build` is `true`. During the plan's tasks,
`containers.sh --check`, `shellcheck.sh`, `mac-check.sh` (on Linux) and `run.sh` exited 0, the last
two with `GIT_CONFIG_GLOBAL` unset; grading them is `/codeo:qc`'s.

**Deviations from the plan**
- `publish` is stricter than planned: it pushes only one commit with the confirmed tree, refuses
  when the branch moved on origin, and the diff shows binary files. Review found that unseen
  commits or contents could otherwise be pushed.
- `/codeo:docs` also stops on a leftover `wiki.md`, and on an old `role.sh` that does not know
  `docs`; without both, surfaces ran with no role check. The rename messages also say to refresh
  the container files.
- The guard exemption also refuses `..`, `.git` and symlinked paths.
- Task 3 carried reference-only doc renames from Task 6, since generic tests reject a skill name
  with no directory.
- `tests/clock-skills.test.sh` changed (rule renumbering) and is not in the plan's footprint.
- `wiki.sh touched` has no caller now; it stays.
- The final whole-branch review ran on the configured subagent model.

## Log
- 2026-12-25 — implemented the plan, seven tasks · cost: codeo 1.9.0 · 84m · sonnet-5-6 1.6M in + 37.3M cached / 214k out · time: model 82m43s · tools 1m45s · network 0m00s · engineer 0m00s · idle 0m00s · wall 84m28s · on macos-arm64
