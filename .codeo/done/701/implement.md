# Issue #701 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/701 |
| Branch | `chore/701-chore-gate-run-linux-suites` |
| Updated | 2026-12-28 |

## Where this stands

All six plan tasks are done. Ready for `/codeo:qc`.

## Questions

### Q1 — On each machine that runs `codeo gate`, what version of `codeo` does `claude plugin list` show?

**Why it matters:** plan Task 1 step 3. The gate runs the installed codeo, so a machine still on
`v1.13.1` would fail all three suites once the container config reaches `main`.
**Expected:** `1.13.2` or newer on `linux` and on any other machine that runs the gate
(`spark.lan`, `ubuntu.lan`).

**Answer:**
On `linux`, `claude plugin list` shows `codeo@codeo` version `1.13.2`, enabled. `codeo serve hosts` shows
1.13.2 on `local`, `spark`, `studio` and `ubuntu`.

### Q2 — Do plan Task 5's container runs and doctor pass on `spark.lan` and on `linux`?

**Why it matters:** it is the only proof that the three suites pass under the gate's container flags
(`--network=none`, dropped capabilities) on both architectures.
**Expected:** Steps 3-5 exit 0 on each host; `/codeo:doctor --run-probes` shows `gate` ✅ with no
`gate.appId` + `runner "host"` warning, and `commit-signing` ✅.

**Answer:**
Engineer's run on `spark` (aarch64) and `linux` (x86_64): `containers` passes; `shellcheck` printed
no findings (exit code not shown); `tests/run.sh` fails in `container-runtime`, `meta`,
`pool-scheduling`, `ui` and `worktree-pool`. The doctor step was not run.

### Q3 — With #708 merged, do the suites and the doctor check pass on `spark.lan` and `linux`?

**Why it matters:** plan Task 5, still unproven for `tests`; the doctor step has not been run.
**Expected:** on each host, `bash tests/gate-container-real.sh` in a fresh clone of this branch
prints `PASS containers`, `PASS shellcheck`, `PASS tests`; `/codeo:doctor --run-probes` shows
`gate` ✅ with no `gate.appId` + `runner "host"` warning, and `commit-signing` ✅.

**Answer:**
On `spark` and on `linux`, in a fresh clone of the branch, `bash tests/gate-container-real.sh`
printed `PASS containers`, `PASS shellcheck`, `PASS tests`. `/codeo:doctor --run-probes` (run once,
pasted by the engineer): `gate` ✅ (`linuxMode required`, no `runner "host"` warning),
`commit-signing` ✅.

## Notes

- Task 5, second run: `tests/gate-container-real.sh` (added by #708) replaces the plan's Steps 2-5.
  It runs the gate itself, so it covers the gate's checkout and `docker run` flags.

- Task 5 failure, reproduced in the issue container: with downloads blocked, `container-runtime`,
  `pool-scheduling`, `ui` and `worktree-pool` fail (they download `codeo` helper scripts);
  `meta.test.sh` fails with an empty `CLAUDE_CONFIG_DIR`. All five pass with a network and a
  signed-in config. Both causes are #708, found during #704. No release is needed for #708: the
  gate runs the tests from the tree under test.

- Plan gap: `CONTRIBUTING.md` line 77 still says the `gate` doctor row for `kbajpai/codeo` fails
  without the pinned `shellcheck` on `PATH`. That is false now, and it omits `docker`. No plan task
  names that page, so it is not edited.
- `docs/gate.md`: a third stale sentence ("First run", the host `shellcheck` version) was removed
  in addition to the two the plan named.
- Follow-up to file with `/codeo:issue` from `codeo-home`: the dev container image installs
  `shellcheck` unpinned from apt, so with the host preflight gone the gate no longer enforces the
  version `tools/shellcheck.sh` pins.

## Outcome

**Built**
- `containers`, `shellcheck` and `tests` run with `"runner": "container"`; the `shellcheck` host
  preflight is gone; `tests/repo-config.test.sh` pins both.
- `.github/rulesets/default-branch.json` has the two `pull_request` parameters of the live ruleset.
- `changelog.d/701.md`.

**Documentation:** `docs/gate.md` (the preflight prerequisite, the exit code 4 row, "First run").

**Build:** every suite's `build` is `true`; nothing to build.

**Proof:** `tests/run.sh` and `tools/rulesets.sh check` passed on `cc36ec48`. After #708 was merged,
`tests/gate-container-real.sh` passed all three suites on `spark` (aarch64) and `linux` (x86_64),
and doctor passed `gate` and `commit-signing` (Q3).

**Deviations from the plan**
- The plan expected no other change to be needed: `tests` first failed under the gate's container
  flags, fixed by #708 in its own pull request and merged in here.
- `tests/gate-container-real.sh` replaced Task 5's clone-and-`docker run` steps.
- Doctor was run once rather than on each host.
- A third stale sentence in `docs/gate.md` was removed.

**Plan gap:** `CONTRIBUTING.md` line 77 still names the pinned `shellcheck` in the `gate` doctor
row's requirements (see `## Notes`).

### Round 2

2026-12-28
(after plan.md round 2)

**Built:** plan Task 6, commit `1baa25dc`.

**Documentation:** `CONTRIBUTING.md` (the `shellcheck` pin paragraph and the paragraph under
`## The local merge queue here`).

**Build:** every suite's `build` is `true`; nothing to build.

**Proof:** the implementer's `bash tests/run.sh` exited 0 (`all cases passed`); Task 6's two text
checks printed `0` and `3`. Task review: spec compliant, approved, two minor findings.

**Deviations from the plan:** none.

**Left as the plan words it** (task review, minor):
- "nothing in the gate compares that version with the pin": `tests/shellcheck.test.sh` does compare
  it in the `tests` suite, and skips rather than fails on a mismatch.
- The `gate` row sentence gives `tar` as needed when `macMode` is not `off`; `scripts/doctor.sh` also
  needs it when `gate.linuxMode` is not `off`, and the row also fails when a required Linux worker is
  unavailable.

## Log

- 2026-12-28 — Q1 raised · cost: codeo 1.13.2 · 0m · sonnet-5-6 195k in + 654k cached / 3k out ·  · time: model 0m23s · tools 0m03s · network 0m03s · engineer 0m00s · idle 0m00s · wall 0m29s · on linux-x86_64
- 2026-12-28 — Tasks 1-4 done, Q2 raised (Task 5) · cost: codeo 1.13.2 · 12m · sonnet-5-6 385k in + 5.4M cached / 24k out ·  · time: model 8m35s · tools 0m19s · network 0m09s · engineer 3m02s · idle 0m00s · wall 12m05s · on linux-x86_64
- 2026-12-28 — Task 5 failed on tests, waiting for #708 · cost: codeo 1.13.2 · 50m · sonnet-5-6 421k in + 7.8M cached / 33k out ·  · time: model 9m41s · tools 1m06s · network 1m02s · engineer 38m12s · idle 0m00s · wall 50m01s · on linux-x86_64
- 2026-12-28 — merged main with #708, Q3 raised (Task 5 again) · cost: codeo 1.13.2 · 0m · sonnet-5-6 20k in + 597k cached / 2k out ·  · time: model 0m06s · tools 0m16s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m22s · on linux-x86_64
- 2026-12-28 — Task 5 passed, implementation complete · cost: codeo 1.13.2 · 33m · sonnet-5-6 27k in + 1.8M cached / 6k out ·  · time: model 0m41s · tools 0m09s · network 0m07s · engineer 32m04s · idle 0m00s · wall 33m01s · on linux-x86_64
- 2026-12-28 — round 2: Task 6 done · cost: codeo 1.13.2 · 7m · sonnet-5-6 217k in + 2.9M cached / 14k out ·  · time: model 6m50s · tools 0m06s · network 0m06s · engineer 0m00s · idle 0m00s · wall 7m02s · on linux-x86_64
