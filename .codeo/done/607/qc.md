# Issue #607 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/607 |
| Branch | `docs/607-remove-wiki-refresh-codeo-close` |
| Updated | 2026-12-25 |

## Where this stands

Round 2: clear, no blocking finding. Next: `/codeo:close`.

## Questions

None.

## Notes

- Follow-up to file with `/codeo:issue` from a home checkout: `tests/script-progress.test.sh`
  (`t_wiki_progress`) fails when `GIT_CONFIG_GLOBAL` is set, because it relies on its scratch
  `$HOME/.gitconfig`.

## Outcome

### Round 1 — 2026-12-25

Graded base: 087a6b95e18ea2adb146c98cd0a64ee361e8d67f

Graded head: `99a9a83`. `sync-main: the branch already contains origin/main`. No overlaps. No engine
cue: Claude review alone. No shared environment, no invariants file, no documentation overlay.

#### Commands

`scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`,
`suite.tests=true`, `suite.mac=true`. Every suite's `build` is `true` (exit 0). This ran on Linux;
the `mac` suite's runner is `macos`, so nothing here was run on macOS.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash tests/run.sh` (as this container sets the environment) | exit 1, `failed: script-progress.test.sh` |
| `bash tests/mac-check.sh` (same) | exit 1, `mac-check: suites FAILED (81s)`, same file |
| `env -u GIT_CONFIG_GLOBAL bash tests/run.sh` | exit 0, `all cases passed` |
| `env -u GIT_CONFIG_GLOBAL bash tests/mac-check.sh` | exit 0, `mac-check: suites ok (75s)` |

Root cause of the two failures (investigation only): this container sets
`GIT_CONFIG_GLOBAL=/home/dev/.config/git/config`, which overrides the scratch `$HOME/.gitconfig`
the test relies on. At the base commit `087a6b9`, with the variable set, the same test fails with
the same `t_wiki_progress` lines; unset, it prints `all 6 cases passed`. The branch does not touch
the test.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| close no longer mentions, offers or runs wiki refreshes; `close-skill.test.sh` passes | met | `grep -ci wiki skills/close/SKILL.md` = 0; step 13a and its rule removed; suite run with the variable unset |
| `skills/docs/SKILL.md` refreshes docs, man pages when present, and the wiki with diff and confirmation | not met | F1: real man pages are reported as absent. Docs (R2) and wiki (steps 0-9) are present |
| repo changes respect branch protection and role guards; wiki keeps confirmation and fingerprint | met | `scripts/docs-branch.sh` pushes only `HEAD:refs/heads/docs/refresh-*`; `tests/docs-branch.test.sh`; `role.sh` makes `docs` home-only; wiki steps keep `publish --confirmed --tree` and `fingerprint-check` |
| active docs, overlays, `role.sh`, `doctor.sh` and inventories name `/codeo:docs` | met | the leftover grep finds only the rename refusal messages, their tests and the troubleshooting entry. F2 and F3 are stale wording that does not use the old name |
| the four commands pass | met | with `GIT_CONFIG_GLOBAL` unset, on Linux (table above); see F4 |

#### Documentation check

The pages in the diff match the code. Three pages still describe close or `wiki` running the wiki
(F2, F3). No diagram is out of step with the flow.

#### Review

The independent reviewer (opus) got the criteria and the diff, not the plan or the dossiers. Its
verdict was "with fixes": no Critical, one Important (F1), six minor.

#### Findings

- **F1 — blocking · `/codeo:plan`'s.** `scripts/docs-branch.sh` `manpages` looks for `.TH` or `.Dd`
  only in the first 20 lines. Reproduced here: a page with 28 comment lines before `.Dd`, and a
  `pod2man` page (`.TH` on line 58), both list nothing, exit 0. The skill then says
  `codeo: no man pages; skipped`, which is false. The code does what plan Task 2 says;
  `tests/docs-branch.test.sh` pins the cut-off (`late.1`). This repository's own two pages are found.
- **F2 — blocking · `/codeo:plan`'s.** `docs/first-workflow.md:99` still says `/codeo:close` asks
  "Refresh the wiki?" after a merge that changed docs. The plan's page table and grep missed it.
- **F3 — non-blocking · `/codeo:plan`'s.** `docs/clock.md:280` and `docs/review-engine.md:318` say the
  wiki pages run under `close` or `wiki`.
- **F4 — non-blocking · `/codeo:plan`'s.** The `script-progress.test.sh` failure above. It predates
  this branch.
- **F5 — non-blocking · `/codeo:plan`'s.** `overlap.sh --outside` prints `tests/clock-skills.test.sh`:
  the close rule renumbering needs it and the footprint omits it. It becomes blocking once the plan
  has a second round, so that round must list it, and the pages of F2 and F3.
- **F6 — non-blocking · `/codeo:implement`'s.** `docs-branch.sh remove`, run with the shell inside the
  worktree (R3 runs commands there), deletes it, then prints `docs: kept … (cannot reach origin to
  check it)` and leaves the branch. Reviewer reproduced; no work lost.
- **F7 — non-blocking · `/codeo:implement`'s.** A new file matched by an ignore rule is skipped by
  `git add -A` unreported; if it is the only change, `diff` says `docs: no change` and R6 deletes
  it. Reviewer reproduced.
- **F8 — non-blocking · `/codeo:implement`'s.** In a single-branch clone, a revised publish after exit
  22 is rejected as non-fast-forward, because `refs/remotes/origin/<branch>` never exists.
  Reviewer reproduced.
- **F9 — non-blocking · `/codeo:implement`'s.** `skills/docs/SKILL.md` cleans `<work>` only in R6, and a
  kept worktree is named without the command that removes it.
- **F10 — non-blocking · `/codeo:plan`'s.** A renamed `docs.md` whose role check still says
  `--check wiki` gets exit 2 and, per the overlay text, runs unguarded. The rename messages say to
  change it; the skill stops only for `unknown skill 'docs'`.
- **F11 — non-blocking · `/codeo:plan`'s.** `wiki.sh touched` has no caller left; the plan kept it.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-25

Graded base: 08abfd8396627898cfddc80a59ba39d6b3cc0d70
Behind: merged 1 commit(s) from origin/main before grading

Graded head: `34cada3` (the merge). `sync-main: also changed on main: templates/containers.manifest`;
re-checked: the manifest keeps this branch's `role.sh` template 4 line and `containers.sh --check`
passes. No overlaps; `overlap.sh --outside 607` printed nothing. No engine cue: Claude review alone.
No shared environment, no invariants file, no documentation overlay.

#### Commands

`scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`,
`suite.tests=true`, `suite.mac=true`. Every suite's `build` is `true` (exit 0). This ran on Linux;
nothing here was run on macOS or bash 3.2, and `/codeo:docs` has not been run live by an agent.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash tests/run.sh` (as this container sets the environment) | exit 1, `failed: script-progress.test.sh` |
| `env -u GIT_CONFIG_GLOBAL bash tests/run.sh` | exit 0, `all cases passed` |
| `env -u GIT_CONFIG_GLOBAL bash tests/mac-check.sh` | exit 0, `mac-check: suites ok (78s)` |

The one failure is F4 below. At the graded base `08abfd8`, in a temporary worktree, the same file
fails with the variable set and prints `all cases passed` with it unset.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| close no longer mentions, offers or runs wiki refreshes; `close-skill.test.sh` passes | met | `grep -ci wiki skills/close/SKILL.md` = 0; `tests/run.sh` with the variable unset |
| `skills/docs/SKILL.md` refreshes docs, man pages when present, and the wiki with diff and confirmation | met | `skills/wiki` gone; steps R2, R3 and 0-9; `manpages` reads whole files (`tests/docs-branch.test.sh`) and lists this repository's two pages. See F12 |
| repo changes respect branch protection and role guards; wiki keeps confirmation and fingerprint | met | `docs-branch.sh` pushes only `HEAD:refs/heads/docs/refresh-*`; `tests/docs-branch.test.sh`, `tests/home-guard.test.sh`; wiki steps keep `publish --confirmed --tree` and `fingerprint-check`; the reviewer found no way to push unseen content or write the base branch |
| active docs, overlays, `role.sh`, `doctor.sh` and inventories name `/codeo:docs` | met | the leftover grep finds only the rename messages, their troubleshooting entry, tests and the changelog |
| the four commands pass | met | with `GIT_CONFIG_GLOBAL` unset, on Linux (table above); see F4 |

#### Documentation check

The three pages of F2 and F3 are corrected, and the pages in the diff match the code except
`docs/wiki.md:57-58` (F12). No page in the diff talks about the issue instead of the system. No
diagram is out of step with the flow.

#### Earlier findings

- F1 (blocking in round 1) — fixed by `0337778`.
- F2 (blocking in round 1) — fixed by `336b1c0`.
- F3 fixed by `336b1c0`; F5 by the round 2 footprint; F6, F7 and F8 by `0337778`, `3d43206` and
  `52ce667`; F9 and F10 by `4888819`; F11 by `681561e`.

#### Review

The independent reviewer (opus) got the criteria and the diff, not the plan or the dossiers. Its
verdict was "with fixes": no Critical, one Important (F12), three minor (F13-F15). It would fix F12
before merge.

#### Findings

- **F4 — non-blocking · `/codeo:plan`'s.** `tests/script-progress.test.sh` fails when
  `GIT_CONFIG_GLOBAL` is set. It predates this branch, which does not touch it.
- **F12 — non-blocking · `/codeo:plan`'s.** After a docs pull request, `skills/docs/SKILL.md:143-146`
  skips wiki steps 0-9, so `wiki.publish` is never read: a project that publishes no wiki is told
  `wiki not published — … run /codeo:docs wiki after it merges`, and the closing block (`:274-279`)
  names that command too, also for a run that named only `docs` or `man`. Running it prints only how
  to turn publishing on; nothing is lost. `docs/wiki.md:57-58` says both behaviours. The code does
  what the plan says. Non-blocking because the advice is wrong but harmless.
- **F13 — non-blocking · `/codeo:implement`'s.** `docs-branch.sh open`: when `git worktree add` fails
  on a `post-checkout` hook, the worktree and the `docs/refresh-*` branch are left behind, `remove`
  refuses them (no marker), and the line ends `cannot add the docs worktree: ` with no cause.
  Reproduced here with a hook of `exit 1`.
- **F14 — non-blocking · `/codeo:implement`'s.** Edits reverted after exit 22 give `docs: no change`;
  the worktree and local branch are removed silently while the pushed branch stays on origin with no
  pull request. Reviewer reproduced.
- **F15 — non-blocking · `/codeo:implement`'s.** `skills/docs/SKILL.md:116-119`: "a commit hook's
  refusal included" reads as covering a `pre-commit` hook that refuses, which exits 1 and falls under
  "Any other failure"; exit 2 is a hook that changed the commit. Reviewer reproduced the exit code.
- **F16 — non-blocking · `/codeo:implement`'s.** Small leftovers: `clean <work>` is stated twice on
  the R6 path; "One refusal" introduces two stops; the R6 `remove` assertion in
  `tests/docs-skill.test.sh` is also satisfied by the next paragraph; `docs/clock.md:280` has a comma
  splice.

**Verdict: clear — forward to `/codeo:close`.**

## Log
- 2026-12-25 — round 1: back to plan, F1 and F2 blocking · cost: codeo 1.9.0 · 11m · opus-5-6 405k in + 2.9M cached / 25k out · sonnet-5-6 253k in + 1.6M cached / 9k out · time: model 6m31s · tools 4m58s · network 0m00s · engineer 0m00s · idle 0m00s · wall 11m29s · on macos-arm64
- 2026-12-25 — round 2: clear, no blocking finding · cost: codeo 1.9.0 · 10m · opus-5-6 493k in + 2.1M cached / 26k out · sonnet-5-6 66k in + 1.4M cached / 6k out · time: model 9m59s · tools 0m24s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m23s · on macos-arm64
