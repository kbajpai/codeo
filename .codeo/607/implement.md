# Issue #607 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/607 |
| Branch | `docs/607-remove-wiki-refresh-codeo-close` |
| Updated | 2026-12-25 |

## Where this stands

Round 2's four plan tasks are committed and the tree builds. Next: `/codeo:qc`.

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
- Follow-up to file with `/codeo:issue` from a home checkout: `scripts/github.sh pr files` has no
  production caller left; only its own tests use it.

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

### Round 2
2026-12-25
(after plan.md round 2)

**Built** (the round 2 plan, `docs/plans/2026-12-25-codeo-docs-skill-607-round-2.md`)
- `scripts/docs-branch.sh`: `manpages` reads each file whole; `diff` names ignored files; `remove` works
  from the worktree; `publish` asks origin before choosing the parent commit (QC F1, F6, F7, F8).
- `skills/docs/SKILL.md`: stops on a role check that does not know `docs`, relays ignored files, and
  says what to remove when a worktree is kept (F9, F10).
- `wiki.sh touched`, its tests and nothing else removed; changelog bullet added (F11).
- Beyond the plan, from the reviews: a relative origin URL works in `publish` and `remove`; an ignored
  path with control characters prints on one line.

**Documentation changed:** `docs/first-workflow.md` (F2), `docs/clock.md`, `docs/review-engine.md`,
`docs/skills.md`.

**Build:** every configured suite's `build` is `true` (each exited 0). The last subagent run of
`containers.sh --check`, `shellcheck.sh`, `mac-check.sh` (on Linux) and `run.sh` passed, the last two
with `GIT_CONFIG_GLOBAL` unset; `mac-check.sh` ran before a one-line indent change in
`tests/docs-skill.test.sh`. Grading them is `/codeo:qc`'s. Nothing ran on real macOS or bash 3.2, and
`/codeo:docs` has not run live.

**Deviations from the plan**
- `remove` runs from the main checkout's top, not the common git dir as the plan words it, so that a
  relative origin URL resolves.
- `publish` rewrites a relative origin URL with `--config-env` (git 2.31 or later, only for such a URL).
  A `pre-push` hook then receives the absolute URL and inherits the rewrite.
- The brief counted seven `touched_*` test cases; there were eight, all removed.
- The final review read this round's diff, not the whole branch.
- `overlap.sh --outside 607` printed nothing.

**Left as they are** (reviewed, not blocking)
- `clean <work>` is stated twice on the R6 path; a second run exits 2.
- `SKILL.md` says "One refusal" before two stops.
- A declined discard names the kept path in R4, not in the closing block.
- The R6 `remove` assertion in `tests/docs-skill.test.sh` is also satisfied by the next paragraph.
- A relative `url` that is a prefix of another origin URL would be rewritten into both (contrived).
- `docs/clock.md` has a comma splice; `docs/skills.md` defines a man page slightly more loosely than
  `manpages()`.
- `wiki-fingerprint.test.sh` failed once in a filtered run before Task 3's change; not reproduced.

## Log
- 2026-12-25 — implemented the plan, seven tasks · cost: codeo 1.9.0 · 84m · sonnet-5-6 1.6M in + 37.3M cached / 214k out · time: model 82m43s · tools 1m45s · network 0m00s · engineer 0m00s · idle 0m00s · wall 84m28s · on macos-arm64
- 2026-12-25 — implemented the round 2 plan, four tasks · cost: codeo 1.9.0 · 59m · sonnet-5-6 1.1M in + 19.4M cached / 116k out · time: model 56m08s · tools 0m04s · network 0m03s · engineer 3m15s · idle 0m00s · wall 59m30s · on macos-arm64
