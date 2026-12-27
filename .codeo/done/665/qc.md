# Issue #665 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/665 |
| Branch | `fix/665-close-codeo-docs-docs-branch` |
| Updated | 2026-12-27 |

## Where this stands

Round 3: clear, forward to `/codeo:close`.

## Questions

### Q1 — How does #665 go on beside #676 (`docs/skills.md`, `changelog.d/**`)?

**Why it matters:** decides whether QC carries on, waits for #676, or the change is re-scoped.
#676 (`fix/676-doctor-do-not-fail-ruleset`, kbajpai, step qc) overlaps: `docs/skills.md`,
`glob:docs/skills.md`, `changelog.d/665.md`, `changelog.d/676.md`, `glob:changelog.d/**`. A test
merge has no conflict.
**Options:** proceed and coordinate · sequence after #676 · re-scope.

**Answer:**
(chosen at the question prompt, 2026-12-26) Proceed and coordinate.

### Q2 — How does #665 go on beside #677 (`changelog.d/**`)?

**Why it matters:** as Q1. #677 (`fix/677-gate-cannot-merge-solo-repository`, kbajpai, step plan)
overlaps: `changelog.d/665.md`, `glob:changelog.d/**`. A test merge has no conflict.
**Options:** proceed and coordinate · sequence after #677 · re-scope.

**Answer:**
(chosen at the question prompt, 2026-12-26) Proceed and coordinate.

### Q3 — Do the suite failures that also happen on the base branch block #665?

**Why it matters:** the last acceptance criterion requires `mac-check` and `tests/run.sh` to pass,
and they do not. `authz`, `manpage` and `worktree-pool` fail the same way on a clean clone of
`a624fb84`. If they do not block, they are filed as their own issue; if they do, the next plan
round has to fix them.
**Options:** pre-existing, not blocking #665 (recommended) · #665 must fix them before it passes.

**Answer:**
(given in chat, 2026-12-26) Pre-existing / not blocking #665 (all three pass on a624fb84 on the host
and mac-check passes 31/31 on studio.lan, so they are container-environment failures; file
separately if needed). Go ahead with the verdict and send back to /codeo:plan for F1, F2, F4 (and F3).

## Notes


Also to file the same way if wanted: `authz`, `manpage` and `worktree-pool` fail in an issue
container (Q3).

## Outcome

### Round 1 — 2026-12-26

Graded base: a624fb84d01cf99a61970b5455cde831dc79bdc4

Head graded: `4bb872e7`. No shared environment, no invariants file, no overlay rules.
`overlap.sh --outside 665` printed nothing. `scope.sh` printed `suite.containers=true`,
`suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.

**Commands**
- build, all four suites (`true`): exit 0.
- `bash scripts/containers.sh --check`: exit 0.
- `bash tools/shellcheck.sh`: exit 0.
- `bash tests/run.sh`: exit 1, `failed: authz.test.sh manpage.test.sh serve-multiproject.test.sh worktree-pool.test.sh`.
- `bash tests/mac-check.sh`: exit 1, `failed: worktree-pool.test.sh`.
- `authz`, `manpage`, `worktree-pool` on a clean clone of `a624fb84`: each fails.
- `serve-multiproject` alone: `all cases passed` here and on the base clone; it failed only in the
  full run (`t_pool_add_auto_registers_projects_and_holder_forwards_codename`), in code this branch
  does not touch.

**Criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| Wiki not advised when publishing is off or only `docs`/`man` | met | `skills/docs/SKILL.md` skip paragraph and closing block; `docs/wiki.md` agrees; `tests/docs-skill.test.sh` |
| Failing `post-checkout` hook leaves no worktree or branch, cause non-empty | not met | cleanup holds (`open_cleans_up_when_post_checkout_fails`); a spaces-only message gives an empty cause (F4) |
| Revert after exit 22 does not silently orphan the branch | met | `diff_names_a_pushed_branch_with_nothing_to_carry`; see F2 for discard |
| Exit 1 and exit 2 distinguished | met | R5 text; `publish_reports_a_refusing_commit_hook` |
| Four F16 leftovers | met | skill, test and `docs/clock.md` diff |
| shellcheck, mac-check, run.sh pass | not met | commands above; pre-existing in the container, not blocking (Q3) |

**Documentation:** the five pages match the code, apart from the path in F3.

**Findings** (independent review by Claude; F1, F2 and F4 reproduced in scratch repositories)
- F1 — blocking, `/codeo:plan`'s. `docs-branch.sh` `add_failed` runs an unscoped
  `git worktree prune`; another worktree whose directory is only temporarily missing loses its
  registration (`fatal: not a git repository`). The plan asked for the prune.
- F2 — blocking, `/codeo:plan`'s. Exit 22, then an edit and *discard*: no `left on origin` line,
  `remove` deletes the local branch silently, the pushed branch stays, and the "A failure" closing
  case says to merge the discarded change. R6 also says both to run after *discard* and never after
  exit 22.
- F3 — non-blocking, `/codeo:plan`'s. After exit 22 and a revert, the skill still prints that the
  wiki waits for a docs pull request that does not exist, then drops the wiki step.
- F4 — blocking, `/codeo:plan`'s. A hook message starting with an empty line is reported as "no
  message"; a spaces-only one gives an empty cause.
- F5 — non-blocking, `/codeo:plan`'s. With origin unreachable and no tracking ref (single-branch
  clone), the orphan is not named.
- F6 — non-blocking, `/codeo:plan`'s. A worktree the hook locked is not removed; the message says so.
- F7 — non-blocking, `/codeo:implement`'s. No test covers F1-F4.

The engineer reports that `authz`, `manpage` and `worktree-pool` pass on `a624fb84` on the host and
that `mac-check` passes 31/31 on `studio.lan` (Q3). This pass did not run either.

**To the next plan round:** F1, F2 and F4 (blocking), and F3. F7's tests go with them.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-27

Graded base: a624fb84d01cf99a61970b5455cde831dc79bdc4

Head graded: `70f275d7`. No shared environment, no invariants file, no overlay rules.
`overlap.sh 665` and `overlap.sh --outside 665` printed nothing. `scope.sh` printed
`suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.

**Commands**
- build, all four suites (`true`): exit 0.
- `bash scripts/containers.sh --check`: exit 0.
- `bash tools/shellcheck.sh`: exit 0.
- `bash tests/run.sh`: exit 1, `failed: authz.test.sh manpage.test.sh worktree-pool.test.sh`.
- `bash tests/mac-check.sh`: exit 1, `failed: worktree-pool.test.sh`, `mac-check: suites FAILED (286s)`.
- `bash tests/run.sh authz manpage worktree-pool` on a clean clone of `a624fb84`:
  `failed: authz.test.sh manpage.test.sh worktree-pool.test.sh`.

**Criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| Wiki not advised when publishing is off or only `docs`/`man` | met | `skills/docs/SKILL.md` skip paragraph and closing block; `docs/wiki.md` agrees; `tests/docs-skill.test.sh` |
| Failing `post-checkout` hook leaves no worktree or branch, cause non-empty | not met | holds for a hook that fails, locks or prints blank lines; not for one that also removes its directory (F8) |
| Revert after exit 22 does not silently orphan the branch | not met | holds in `diff_names_a_pushed_branch_with_nothing_to_carry`; lost when `remove` cannot delete the directory (F9) |
| Exit 1 and exit 2 distinguished | met | R5 text; `publish_reports_a_refusing_commit_hook` |
| Four F16 leftovers | met | skill, test and `docs/clock.md` diff |
| shellcheck, mac-check, run.sh pass | not met | commands above; the same three files fail on the base, not blocking (Q3) |

**Round 1 findings**
- F1 (blocking in round 1) — fixed by `b0f55d49`; another worktree moved away kept its
  registration in a scratch repository.
- F2 (blocking in round 1) — fixed by `b0f55d49`;
  `remove_names_a_branch_pushed_without_a_pull_request`.
- F3, F5 — fixed by `b33b514b` and `b0f55d49`. F6 and F4 (blocking in round 1) — fixed by
  `b0f55d49`; locked, leading-blank and spaces-only hooks checked in scratch repositories.
- F7 — fixed: the cases are in `tests/docs-branch.test.sh`.

**Documentation:** the pages match the code except where noted in F8, F9 and F14.

**Findings** (independent review by Claude; F8 and F9 also reproduced by this pass, F10-F13 by
the reviewer, F14 read)
- F8 — blocking, `/codeo:implement`'s. `add_failed` runs `worktree remove` only when `<dir>`
  exists, and no prune remains. A hook that runs `rm -rf "$PWD"; exit 1` leaves the `prunable`
  registration and the `docs/refresh-*` branch; the line says "could not remove" and gives no
  command. The reviewer reproduced the same with a hook that empties and recreates the directory,
  deletes its `.git` file, or moves it (the moved copy is not named). No test covers these.
  `changelog.d/665.md` line 2 is untrue for them.
- F9 — blocking, `/codeo:implement`'s. After exit 22, a file in a read-only subdirectory makes
  `remove` fail after git has dropped the worktree's admin directory and the `codeo-docs-no-pr`
  marker with it. `fail` runs before `without_pr`: no `left on origin` line, a second `remove`
  says `not a docs worktree`, and the branch stays on origin. The script header, `docs/skills.md`
  and the skill say `remove` names it. The plan asks for the line once the worktree is removed;
  no plan text has to change.
- F10 — non-blocking, `/codeo:plan`'s. With a separate `remote.origin.pushurl`, `ls-remote origin`
  asks the fetch URL, so both reports stay silent about a branch on the push URL.
- F11 — non-blocking, `/codeo:plan`'s. The marker is written after `pr create` returns; a
  `publish` killed during that call leaves a pushed branch that `remove` does not name.
- F12 — non-blocking, `/codeo:implement`'s. `open` can say "could not remove <dir> or <branch>"
  when both are gone (`<dir>` a symlink) or only one remains; a first output line holding only
  colour codes is printed as the cause.
- F13 — non-blocking, `/codeo:plan`'s. `SKILL.md` prints the "pushed a docs branch and then
  abandoned it" line on any `left on origin` line, also when the worktree is then kept.
- F14 — non-blocking, `/codeo:plan`'s. `docs/skills.md:330` still says `/codeo:docs wiki`
  is run after the merge, with no exception for an abandoned branch.

**To the implementer:** F8 (the registration and branch must go when the hook removed or broke the
directory; name what cannot be removed) and F9 (run `without_pr` when the removal fails), each with
its test. F12 is cheap to take along.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-27

Graded base: 0f80c9d3a88a540c316c44b02596e736c596dd8c
Behind: merged 2 commit(s) from origin/main before grading

Head graded: `ea0853d3`. `sync-main.sh` reported `also changed on main: docs/skills.md`; main's edit
there is the `doctor` check list, apart from this branch's `docs` section. No shared environment, no
invariants file, no overlay rules. `overlap.sh 665` and `overlap.sh --outside 665` printed nothing.
`scope.sh` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`,
`suite.mac=true`.

**Commands**
- build, all four suites (`true`): exit 0.
- `bash scripts/containers.sh --check`: exit 0.
- `bash tools/shellcheck.sh`: exit 0.
- `bash tests/run.sh`: exit 1, `failed: authz.test.sh manpage.test.sh worktree-pool.test.sh`.
- `bash tests/mac-check.sh`: exit 1, `failed: worktree-pool.test.sh`, `mac-check: suites FAILED (283s)`.
- `bash tests/run.sh authz manpage worktree-pool` on a clean clone of `0f80c9d3`: exit 1,
  `failed: authz.test.sh manpage.test.sh worktree-pool.test.sh`, with the same assertion lines.

**Criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| Wiki not advised when publishing is off or only `docs`/`man` | met | `skills/docs/SKILL.md` wiki skip paragraph and closing block; `docs/wiki.md` agrees; `tests/docs-skill.test.sh` |
| Failing `post-checkout` hook leaves no worktree or branch, cause non-empty | met | the F8 cases in `tests/docs-branch.test.sh`; eight hook variants in a scratch repository each left no worktree or branch of this run and named a cause; see F15 for hooks that also rename or move |
| Revert after exit 22 does not silently orphan the branch | met | `diff` and `remove` each printed `docs: left on origin:` in a scratch repository, also when `remove` could not delete the directory |
| Exit 1 and exit 2 distinguished | met | R5 text; `publish_reports_a_refusing_commit_hook` |
| Four F16 leftovers | met | skill, test and `docs/clock.md` diff |
| shellcheck, mac-check, run.sh pass | not met | commands above; the same three files fail on the base, not blocking (Q3) |

**Earlier findings**
- F8 (blocking in round 2) — fixed by `a7edefba` and `b12a8ad6`.
- F9 (blocking in round 2) — fixed by `a7edefba`; reproduced with a read-only subdirectory.
- F12 — fixed by `a7edefba`.
- F10, F11, F13, F14 — open, non-blocking, `/codeo:plan`'s, as round 2 states them.

**Documentation:** the pages match the code except where F14 and F15 note.

**Findings** (independent review by Claude, whose assessment was ready to merge; F15 and F16
reproduced by the reviewer in scratch repositories)
- F15 — non-blocking, `/codeo:implement`'s. A failing hook that renames the branch, alone or with a
  `git worktree move`, or detaches `HEAD` and then moves the worktree, leaves the renamed branch or
  the moved registration while `open` says `removed it and docs/refresh-*`. The script header says a
  worktree moved with git is removed or what is left is named. No `docs/refresh-*` branch is left.
- F16 — non-blocking, `/codeo:implement`'s. A hook's first line holding a terminal-title sequence
  is reported as the cause, a CRLF message keeps its `\r`, and a line such as `0 errors` wins over
  the line that says what failed. The cause is non-empty in each.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — Q3 raised · cost: codeo 1.12.0 · 36m · opus-5-6 355k in + 2.2M cached / 18k out · sonnet-5-6 276k in + 2.1M cached / 8k out · time: model 4m11s · tools 0m23s · network 0m06s · engineer 31m01s · idle 0m00s · wall 35m41s · on linux-x86_64
- 2026-12-26 — round 1: back to /codeo:plan (F1, F2, F4, F3) · cost: codeo 1.12.0 · 44m · opus-5-6 355k in + 2.2M cached / 18k out · sonnet-5-6 280k in + 2.7M cached / 10k out · time: model 4m27s · tools 0m30s · network 0m09s · engineer 39m23s · idle 0m00s · wall 44m29s · on linux-x86_64
- 2026-12-27 — round 2: back to /codeo:implement (F8, F9) · cost: codeo 1.12.0 · 22m · opus-5-6 344k in + 1.5M cached / 22k out · sonnet-5-6 64k in + 1.3M cached / 8k out · time: model 21m57s · tools 0m10s · network 0m22s · engineer 0m00s · idle 0m00s · wall 22m29s · on linux-x86_64
- 2026-12-27 — round 3: clear, forward to /codeo:close · cost: codeo 1.12.0 · 29m · opus-5-6 440k in + 2.7M cached / 18k out · sonnet-5-6 330k in + 1.1M cached / 4k out · time: model 28m15s · tools 0m17s · network 0m22s · engineer 0m00s · idle 0m00s · wall 28m54s · on linux-x86_64
