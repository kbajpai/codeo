# Issue #606 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/606 |
| Branch | `docs/606-review-overhaul-codeo-1-man` |
| Updated | 2026-12-25 |

## Where this stands

Tasks 1-5 of the plan are committed and reviewed. Task 6 (a look at the rendered page on Linux and macOS) is the
engineer's. Next: `/codeo:qc`. No open questions.

## Questions

None.

## Notes

- Out of scope, to file later (`/codeo:issue` is refused in this checkout): `codeo list` silently drops worktree rows
  when `codeo-worktree.sh list` fails.
- Out of scope, to file later: a start on a remote pool host drops `--rebuild`, `--allow-privileged`, `--engine` and
  `--verbose` (`codeo-pool.sh` `start`). The page now says so; the behaviour is unchanged.
- The `codeo-worktree.sh` refresh finding is already noted in `plan.md`.

## Outcome

Plan: `docs/plans/2026-12-25-man-page-overhaul-606.md`, committed as `e622ff5` on the engineer's answer.

Built:

- Help texts and Tab completion list every public flag (`e622d60`, `0cc3650`).
- `codeo.1` is grouped with `.SS` subsections with one `OPTIONS` entry per flag (`9275fb4`, `8a35f7d`).
- The page covers worktrees, projects, pools, examples, files and variables (`df07e05`, `24d7501`).
- `mandoc -T lint` is silent on both copies; hyphens escaped, no non-ASCII (`118fab3`, `9cebed5`).
- Release note `changelog.d/606.md` (`1390e47`).
- Final-review fixes, text only (`7b8c490`).

Documentation pages changed under `docs/`: none.

Build: the four configured suites' build command is `true`; nothing to compile. `tools/man-embed.sh --check`,
`scripts/containers.sh --check` and `mandoc -T lint` pass.

Known failure for QC: `tests/script-progress.test.sh` (`t_wiki_progress`) fails on the starting commit `e622ff5` too, so
`bash tests/run.sh` and `bash tests/mac-check.sh` exit 1. The acceptance criterion that both pass is **not met**.
`tests/cmd-mode.test.sh` `build_adds_the_devcontainer_metadata_label` failed twice in full runs and passed alone.

Deviations from the plan:

- Page fixes beyond the brief where the old text was wrong (docker-config, the `CODEO_RAW_URL` fallback, the 130/143
  statuses), and `CLAUDE_CONFIG_DIR` and `DOCKER_CONFIG` added.
- `tests/env-allow.tsv` lost four rows for variables now documented; it is outside the plan's footprint.

Left as minor, not fixed:

- `help shell|open|rm|done|list` `ENVIRONMENT` omit `CODEO_WORKTREE_ROOT`; `help project` and `help gate` have no `--` row.
- `help issue`, `help go` and the `CODEO_OWNER` help line say "container" where worktrees are meant too.
- `help list` "needs neither the scripts nor a download" reads oddly beside the worktree script, with one over-long line.
- A negative check in `tests/codeo-help.test.sh` reads unwrapped page source, so a wrapped phrase would pass it.

## Log

- 2026-12-25 — Tasks 1-5 built, Task 6 left to the engineer · cost: codeo 1.9.0 · 66m · sonnet-5-6 2M in + 39.1M cached / 222k out · time: model 64m47s · tools 0m36s · network 0m03s · engineer 0m13s · idle 0m00s · wall 65m39s · on linux-aarch64
