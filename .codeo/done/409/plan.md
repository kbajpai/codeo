# Issue #409 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/409 |
| Branch | `feat/409-speed-up-split-slowest-monolithic` |
| Updated | 2026-12-13 |

## Where this stands

Planned: `docs/plans/2026-12-13-speed-up-slow-test-files-409.md`, approved and unstaged. Nothing is open; the next step is `/codeo:implement`.

## Questions

### Q1 — How much of `tests/release.test.sh` should the nested run still execute?

**Why it matters:** `release_tests_survive_a_release` took 237s of the file's ~300s: it prepares
a release in a scratch repository, copies `tests/` into it and runs the whole of
`release.test.sh` again (`CODEO_RELEASE_TEST_NESTED=1` only skips the nested case itself). The
other 62 cases total about 65s, and `new_release_repo` is not the cost. Template repositories
alone cannot reach the 2x target; the nested run has to shrink. Its purpose is that the file
still passes in the state a release pull request's CI sees (versions moved, changelog assembled,
`SHA256SUMS` written), and `tests/gnu-free.test.sh` also runs this file, so the answer shortens
that file's run too.

**Options:**

- **(a) The nested run skips the `# ---- publish` section** (recommended). Everything before it
  (usage, prepare, stamp, changelog, sums, covered paths) runs at the prepared repository, which
  is where a version-moved checkout can break; the publish cases build their own `v99.0.0`
  repositories and never read the state of the checkout they run in, so a second run of them
  proves nothing the first did not. Expected: the nested run drops to about a third, the file to
  about 110s from 303s.
- **(b) The nested run keeps every case, run faster** by template repositories only: roughly 2x
  on the nested run too, so the file lands near 150s. Keeps coverage exactly as today.
- **(c) The nested run runs a named smoke list** (a handful of cases): the fastest, and the
  weakest guarantee that a release pull request's tests pass.

**Answer:**
1(a): the nested run skips the publish section. (The engineer's words, "go with all three of the planner's picks — 1(a), 2(a), 3(a)"; recorded here by the skill.)

### Q2 — Are `tests/doctor.test.sh` (219s) and `tests/intake-lease.test.sh` (187s) in this change?

**Why it matters:** the issue lists them as optional follow-ups. Including them adds two more
profile-and-fix tasks and widens the footprint (`tests/doctor.test.sh` is also covered by other
in-flight work more often than the three named files); leaving them out keeps this change to the
three files the acceptance criteria name.

**Options:**

- **(a) Out of scope; file them as their own issue with `/codeo:issue`** (recommended).
- **(b) In scope, as a last task, once the three named files meet their targets.**

**Answer:**
2(a): out of scope; file them as their own issue with `/codeo:issue`. The engineer notes #410 edits `tests/doctor.test.sh`. (Recorded by the skill.)

### Q3 — How should `tests/codeo-command.test.sh` be split?

**Why it matters:** the 364 cases total about 410s here (376s solo), spread thin: 1.1s a case, and
the heaviest single case is 16s. By command: `update` 117s (73 cases), `rm` 88s (93), `check` 66s
(15), `serve` 22s, `go` 20s, `home`/`issue`/`shell`/`done`/`list` and the rest about 90s together.
A shared `sys/` mirror removes only the redundant link forks (a few seconds a case at most), so
the split is what meets the 90s-a-file bound.

**Options:**

- **(a) Six files, split by command** (recommended): `codeo-command.test.sh` (usage, help, home,
  issue, shell, list, serve, lookup, the rest), `codeo-command-rm`, `codeo-command-check`,
  `codeo-command-go-done`, `codeo-command-update` and `codeo-command-update-2` (update cases
  split by the order they stand in the file). Each is about 60-85s before the mirror saving. The
  helpers (`cm_setup`, `cm_run`, the stubs, the `fail` counter) move to
  `tests/fixtures/codeo-command-lib.sh`, which `run.sh` does not run (it is not `*.test.sh`).
  `bash tests/run.sh codeo-command` still runs all six.
- **(b) Three files**, as the issue's example (core, `update`, `go`/`done`): `update` stays at
  about 117s and `rm` at 88s in the core file, so the 90s bound is missed unless the mirror
  saving alone is larger than the profile says it is.

**Answer:**
3(a): six files, `update` in two halves, helpers in `tests/fixtures/codeo-command-lib.sh`. The engineer adds: the plan checks for any test or doc naming `tests/codeo-command.test.sh` by exact filename, and checks the lib under `tests/pipefail-safe.test.sh` and shellcheck. (Recorded by the skill.)

## Notes

Profile, 2026-12-13 (all three files at once on 8 CPUs, `EPOCHREALTIME` around each case):

- `codeo-command`: 364 cases, 410s total. Largest: `t_update_colour` 16s, `t_check_changes_nothing`
  15s, `t_serve_pool_bad_arguments_are_usage_errors` 14s, `t_check_stale_completion_is_a_change` 11s.
- `wiki`: 128 cases, 242s total. `fingerprint_check_names_what_agy_changed` alone is 77s: it loops
  about 35 times, each time building `new_repo` + `new_wiki` and copying the whole plugin root with
  `tar`. `fingerprint_bounds_the_walk_of_ignored_ignore_files` 24s, `fingerprint_follows_worktrees...`
  12s, `fingerprint_check_refuses_a_baseline_it_cannot_read` 11s. The 2x target is reached by
  building the plugin copy once and `cp -a`ing it per iteration, in addition to the `new_repo`
  template; `new_repo` alone is not enough.
- `release`: see Q1.

Two cases write into a case's own `sys/` (`rm -f "$cm_dir/sys/cmp"` and kin, 8 sites). A shared
mirror must not be written through; those cases take a private copy first (my call, no question).

The timing figures are standalone runs on an idle machine for the acceptance criteria's "locally";
under `tests/run.sh`'s parallelism every file is slower (my assumption).

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-speed-up-slow-test-files-409.md` (unstaged, approved by the engineer) |
| Shape | an executable plan under `docs/plans`; no reference doc, nothing here outlives the change |

**Decisions.** The profile, not the issue's guess, set the fixes: `release`'s 237s is its nested rerun, so the nested run stops before `# ---- publish` (Q1a) and `new_release_repo` copies a template (the two `seed_hook` cases keep the slow path); `wiki`'s cost is one 77s case that `tar`-copies the plugin root about 35 times, so a pristine copy plus a `new_repo` template; `codeo-command` is spread at about 1.1s a case, so the shared mirror is a per-case `cp -a` of one mirror (private copy, so the eight `rm -f sys/<tool>` sites stay safe) and the file splits into six by command, `update` in two halves, helpers in `tests/fixtures/codeo-command-lib.sh` (Q3a). `doctor` and `intake-lease` are out of scope and go to their own issue (Q2a).

**Rejected.** Nested run keeping every case, or a smoke list (Q1b, c); three-file split (Q3b); symlinking one `sys/` for all cases (a case that removes a tool would delete from everyone's mirror).

**Documentation the plan changes.** `CONTRIBUTING.md` (tests section), plus `changelog.d/409.md`. No page under `docs/` and no wiki page moves.

**Intake questions resolved.** The issue left the split and the nested cut-down to `/codeo:plan`: both settled above. No `/codeo:issue` filed yet; the `doctor`/`intake-lease` follow-up is still to be filed by the engineer.

### Footprint

```
files:      tests/release.test.sh, tests/wiki.test.sh, tests/fixtures/codeo-command-lib.sh, tests/codeo-command.test.sh, tests/codeo-command-rm.test.sh, tests/codeo-command-check.test.sh, tests/codeo-command-go-done-serve.test.sh, tests/codeo-command-update.test.sh, tests/codeo-command-update-2.test.sh, tests/codeo-command-cases.test.sh, CONTRIBUTING.md, changelog.d/409.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-13 — Q1-Q3 raised · cost: codeo 1.1.1 · 17m · fable-5-2 97k in + 1.6M cached / 9k out · sonnet-5-5 107k in + 848k cached / 7k out · time: model 2m28s · tools 8m31s · network 0m00s · engineer 6m01s · idle 0m00s · wall 17m00s · on linux-x86_64
- 2026-12-13 — planned: docs/plans/2026-12-13-speed-up-slow-test-files-409.md · cost: codeo 1.1.1 · 34m · fable-5-2 97k in + 1.6M cached / 9k out · sonnet-5-5 147k in + 3.3M cached / 36k out · time: model 5m49s · tools 10m25s · network 0m00s · engineer 17m22s · idle 0m00s · wall 33m36s · on linux-x86_64
