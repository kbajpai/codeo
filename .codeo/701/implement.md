# Issue #701 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/701 |
| Branch | `chore/701-chore-gate-run-linux-suites` |
| Updated | 2026-12-28 |

## Where this stands

Tasks 1-4 done and reviewed (`0aa71c3c`, `4fff5374`, `cc36ec48`, `ed70262a`); `tests/run.sh` and
`tools/rulesets.sh check` passed on `cc36ec48` (the later commit is one sentence of
`docs/gate.md`). Every suite's `build` is `true`. Task 5 is the engineer's (Q2).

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

## Notes

- Plan gap: `CONTRIBUTING.md` line 77 still says the `gate` doctor row for `kbajpai/codeo` fails
  without the pinned `shellcheck` on `PATH`. That is false now, and it omits `docker`. No plan task
  names that page, so it is not edited.
- `docs/gate.md`: a third stale sentence ("First run", the host `shellcheck` version) was removed
  in addition to the two the plan named.
- Follow-up to file with `/codeo:issue` from `codeo-home`: the dev container image installs
  `shellcheck` unpinned from apt, so with the host preflight gone the gate no longer enforces the
  version `tools/shellcheck.sh` pins.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-28 — Q1 raised · cost: codeo 1.13.2 · 0m · sonnet-5-6 195k in + 654k cached / 3k out ·  · time: model 0m23s · tools 0m03s · network 0m03s · engineer 0m00s · idle 0m00s · wall 0m29s · on linux-x86_64
- 2026-12-28 — Tasks 1-4 done, Q2 raised (Task 5) · cost: codeo 1.13.2 · 12m · sonnet-5-6 385k in + 5.4M cached / 24k out ·  · time: model 8m35s · tools 0m19s · network 0m09s · engineer 3m02s · idle 0m00s · wall 12m05s · on linux-x86_64
