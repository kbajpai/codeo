# Issue #606 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/606 |
| Branch | `docs/606-review-overhaul-codeo-1-man` |
| Updated | 2026-12-25 |

## Where this stands

Round 4, after the send-back from `/codeo:qc` round 3: F19-F24 are fixed in `e3e587c` and `03661f9` and reviewed.
Task 6 (a look at the rendered page on Linux and macOS) is still the engineer's. Next: `/codeo:qc`. No open questions.

## Questions

None.

## Notes

- Out of scope, to file later (`/codeo:issue` is refused in this checkout): `codeo list` silently drops worktree rows
  when `codeo-worktree.sh list` fails.
- Out of scope, to file later: a start on a remote pool host drops `--rebuild`, `--allow-privileged`, `--engine` and
  `--verbose` (`codeo-pool.sh` `start`). The page now says so; the behaviour is unchanged.
- The `codeo-worktree.sh` refresh finding is already noted in `plan.md`.
- Out of scope, to file later: the hint `codeo rm` prints for a refused sandbox says "its unpushed commits are kept",
  but only commits on its branches are; stashes and commits only on a detached HEAD are not.
- Out of scope, to file later: on a pool host, `codeo rm <N> --container` removes a held worktree, with `--force`
  unsaved work too (`pool_run`). The page and help now say what happens; the behaviour is unchanged.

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

### Round 2

2026-12-25
(send-back from qc.md round 1)

Fixed F1-F9 (`8073bb8`), each claim checked against the code first; a review of the fix found nothing above minor.
`sync-main.sh`: the branch already contained `origin/main`.

Documentation pages changed under `docs/`: none.

Build: the four suites' build command is `true`. `tools/man-embed.sh --check`, `scripts/containers.sh --check` and
`mandoc -T lint` pass.

Not fixed:

- F10 (`t_wiki_progress` under `GIT_CONFIG_GLOBAL`) is out of scope; F11 (`tests/env-allow.tsv` outside the footprint)
  is the plan's; F12 (CI installs no `mandoc`) needs a workflow file outside the footprint.
- Minor, from the fix review: the completion description omits `gate`'s values; `help rm` says less than the page about
  `--force --container`; with both `gh` and Docker down, `issue` on a pooled controller reports `gh`, not Docker; the
  `sync` paragraph omits that the built-in project's sync refreshes other projects' serve volumes.
- `help gate` does not list `CODEO_GATE_HEARTBEAT` or `CODEO_TEST_JOBS`.
- `.devcontainer/README.md` and `docs/troubleshooting.md` list the controller-only verbs without `sync`.

### Round 3

2026-12-25
(send-back from qc.md round 2)

Fixed F13-F18 (`a2e298d`), text only. A review of that commit found one Important problem, a new sentence saying
`rm --force` keeps all of a sandbox's unpushed commits (only those on branches are kept), and three minor ones; all four
are fixed in `11d0e30` and re-reviewed. `sync-main.sh`: the branch already contained `origin/main`.

Documentation pages changed under `docs/`: none.

Build: the four suites' build command is `true`. `tools/man-embed.sh --check`, `scripts/containers.sh --check` and
`mandoc -T lint` on both pages pass.

Beyond the findings: `tests/codeo-help.test.sh` expects the two variables `help gate` now lists, and
`tests/manpage.test.sh` checks that `FILES` names `privileged.json`.

Not fixed: F10 and F11 are the plan's or out of scope; F12 (CI installs no `mandoc`) needs a workflow file outside the
footprint; the `codeo rm` hint in Notes is program output.

### Round 4

2026-12-25
(send-back from qc.md round 3)

Fixed F19-F24 (`e3e587c`), text only, then read the whole page against the code and corrected further sentences.
`manpage.test.sh` now fails on a rendered line over 80 columns. A review of that commit found one Important problem
(the new pool-host wording said `open` acts on a container there; it opens only a worktree) and five small ones; all
six are fixed in `03661f9` and re-reviewed. `sync-main.sh`: the branch already contained `origin/main`.

Documentation pages changed under `docs/`: none.

Build: the four suites' build command is `true`. `tools/man-embed.sh --check`, `scripts/containers.sh --check` and
`mandoc -T lint` pass, and no line of either page renders over 80 columns.

Beyond the findings: two phrases `tests/codeo-help.test.sh` pins were changed because the old text was wrong or
incomplete.

Not fixed: the F23 item on "run only on the controller" stays in the serve text, where it is scoped to a pool; the
`home`, `go` and `done` entries now say so. F10 and F11 are the plan's or out of scope; F12 (CI installs no `mandoc`)
needs a workflow file outside the footprint; the two code behaviours in Notes are not this issue's to change.

## Log

- 2026-12-25 — Tasks 1-5 built, Task 6 left to the engineer · cost: codeo 1.9.0 · 66m · sonnet-5-6 2M in + 39.1M cached / 222k out · time: model 64m47s · tools 0m36s · network 0m03s · engineer 0m13s · idle 0m00s · wall 65m39s · on linux-aarch64
- 2026-12-25 — round 2: QC findings F1-F9 fixed · cost: codeo 1.9.0 · 16m · sonnet-5-6 463k in + 9.6M cached / 56k out · time: model 16m31s · tools 0m03s · network 0m01s · engineer 0m00s · idle 0m00s · wall 16m35s · on linux-aarch64
- 2026-12-25 — round 3: fixed qc round 2 F13-F18 · cost: codeo 1.9.0 · 30m · sonnet-5-6 614k in + 13.2M cached / 73k out · time: model 29m39s · tools 0m04s · network 0m01s · engineer 0m00s · idle 0m00s · wall 29m44s · on linux-aarch64
- 2026-12-25 — round 4: fixed qc round 3 F19-F24 · cost: codeo 1.9.0 · 40m · sonnet-5-6 908k in + 14.8M cached / 70k out · time: model 40m21s · tools 0m04s · network 0m01s · engineer 0m00s · idle 0m00s · wall 40m26s · on linux-aarch64
