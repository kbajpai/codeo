# Issue #734 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/734 |
| Branch | `fix/734-fix-doctor-plugin-allow-lookup` |
| Updated | 2026-12-30 |

## Where this stands

Round 1 graded on the tree merged with #735: clear. Next: `/codeo:close`.

## Questions

### Q1 — How should this work sit beside #735, which also claims `changelog.d/734.md`?

**Why it matters:** decides whether this pass runs now or waits. #735 is on `docs/735-docs-complete-doctor-warning-rows`, assignee `kbajpai`, step `qc (PR open)`.
`overlap.sh` printed `735	changelog.d/734.md`, matched by #735's `changelog.d/**`; #735 itself adds only `changelog.d/735.md`.
A trial merge of the two branches (`git merge-tree`) conflicts in `docs/troubleshooting.md`: both rewrite the one-line **plugin-allow** paragraph.
**Options:** proceed and coordinate · sequence after #735 (recommended) · re-scope.

**Answer:**
Sequence after #735
(given in the conversation, 2026-12-30)

## Notes

- 2026-12-30 — seen before the stop: the branch contains `origin/main` at 8443b60dcc5d6e584153c216af8453a624e1eb38; `overlap.sh --outside 734` printed nothing; `scope.sh` printed `true` for all four suites (containers, shellcheck, tests, mac).
- 2026-12-30 — later work: `tests/git-env.test.sh` fails in a checkout whose `.git/config` sets `user.name`, because its control case does not isolate the repository's local config. Pre-existing; not part of #734.
- 2026-12-30 — later work: `tests/release-runner.test.sh` (`resumes_open_release_pr_and_ignores_fork_or_wrong_base`) failed once under `tests/mac-check.sh`; it passed in the full `tests` run, alone, and in a clean clone's mac check. It rejects the substring `901` in output that holds commit hashes, a likely but unconfirmed cause. Pre-existing; not part of #734.

## Outcome

### Round 1 — 2026-12-30

Graded base: b8e72b6588da46b2101644fb3980f8c63d542873

Graded `HEAD` 0224ce94. `sync-main`: the branch already contains `origin/main`. `overlap.sh` and `overlap.sh --outside` printed nothing. `scope.sh`: `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`. No shared environment.

#### Build and suites

Every suite's `build` command is `true`.

| Command | Where | Result |
|---|---|---|
| `bash scripts/containers.sh --check` | this checkout | exit 0 |
| `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | this checkout | exit 0 |
| `bash tests/run.sh` | this checkout | exit 1: `failed: git-env.test.sh` (`hostile GIT_CONFIG_GLOBAL did not take effect (got 'Kunal Bajpai')`) |
| `bash tests/run.sh` | a copy of this checkout with only the local `user.name` removed | exit 0, `all cases passed` |
| `bash tests/mac-check.sh` | this checkout | exit 1: `failed: git-env.test.sh release-runner.test.sh` |
| `bash tests/mac-check.sh` | clean clone of 0224ce94 | exit 0, `mac-check: suites ok` |

The `mac` suite ran on Linux aarch64, not on a Mac. Both failures are outside this diff (see Notes). A `tests` run in a clean clone with no `origin/main` failed six overlay-reading files and is not counted: the clone was set up wrongly.

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| With `core.sshCommand` set and neither variable set, `doctor.sh` runs the configured command; a test covers this and fails on today's script | met | `doctor_plugin_allow_lookup_runs_core_sshcommand`, part 1; the reviewer ran it against the base `doctor.sh` and it failed with `core.sshCommand was not run for the lookup` |
| With an SSH command that reads from the terminal, `doctor.sh` finishes within its limit and reports the lookup as not verified | met | parts 3 and 4 of the same case, with and without `timeout`/`gtimeout`; the reviewer's 8 pty runs all ended in 2–3 s with the timed-out ⚠️ row |
| The existing test suites pass | met | the table above: all four suites exit 0 once the checkout's local `user.name` is out of the way |

#### Documentation

`docs/troubleshooting.md` (**plugin-allow**) says what `scripts/doctor.sh` does, except in the case of F1. `changelog.d/734.md` matches the change. No other page describes this lookup's SSH command. No wiki module.

#### Review

The independent reviewer (opus) found no critical or important issue and assessed the change ready to merge, subject to the suites.

- F1 — **non-blocking**, `/codeo:plan`'s (the code does what the plan says). With `GIT_SSH_COMMAND` exported but empty and `core.sshCommand` set, `scripts/doctor.sh` adds nothing, git tries to run the empty command, and the row reads that origin did not answer. Plain git fails the same way in this setup.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-30 — Q1 raised and answered: sequence after #735; stopped before grading · cost: codeo 1.14.0 · 1m · opus-5-6 210k in + 703k cached / 3k out · time: model 0m29s · tools 0m08s · network 0m02s · engineer 0m18s · idle 0m00s · wall 0m57s · on linux-aarch64
- 2026-12-30 — round 1: clear, F1 non-blocking · cost: codeo 1.14.0 · 21m · opus-5-6 153k in + 1.8M cached / 15k out · sonnet-5-6 49k in + 2.8M cached / 6k out · time: model 20m05s · tools 0m14s · network 0m47s · engineer 0m00s · idle 0m00s · wall 21m06s · on linux-aarch64
