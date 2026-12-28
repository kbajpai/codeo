# Issue #704 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/704 |
| Branch | `fix/704-fix-gate-give-local-container` |
| Updated | 2026-12-27 |

## Where this stands

Planned and approved; no question is open. Next step: `/codeo:implement`, once the plan file is committed.

## Questions

### Q1 — How is the real-Docker criterion proved, given that neither this container nor CI has Docker?

**Why it matters:** the criterion reads "With the gate's `docker run` flags, `tools/shellcheck.sh`,
`scripts/containers.sh --check` and `tests/run.sh` pass in a checkout prepared by the gate." The
test suite stubs `docker`, and this issue container has no `docker` at all, so no configured suite
can prove it. It is also the one thing intake left unverified (`--network=none`, dropped
capabilities). A gate dry-run of this pull request on a gatekeeper does not prove it either: the
suites' `runner` is read from `main`, where it is still `host`. So the proof has to be something you
run on a gatekeeper (spark.lan, linux or ubuntu.lan), and the answer decides whether the plan
carries a script and a `Runs on: the engineer's host` task.

**Options:**
- **(a) a committed opt-in script, run once on a gatekeeper** — recommended. For example
  `tests/gate-container-real.sh` (not a `*.test.sh`, so `tests/run.sh` never runs it). It builds a
  throwaway repository from this checkout with the three Linux suites set to `"runner": "container"`,
  runs this branch's `scripts/gate.sh run <PR> --dry-run` against it with the real `docker` and the
  test fixtures' stub `gh`, and prints one pass/fail line per suite. The plan's last task is
  `bash tests/gate-container-real.sh` on the gatekeeper, and its output goes into the dossier. It
  stays in the repository, so #701 and later gate changes can rerun it.
- **(b) the same check done by hand, nothing committed** — the plan lists the commands, you run them
  and paste the output. No new file, but nothing to rerun, and the commands are too long to be
  shell-neutral.
- **(c) defer the criterion to #701's first real run** — this issue ships with the criterion proved
  only against the stub, and the release it blocks on is the first real test.

Under (a) or (b): if a suite fails in the container for a reason other than the checkout (a test
that needs the network, a tool missing from the image), I would file that as its own issue with
`/codeo:issue` and not widen this fix. Say so if you want those fixed here.

**Answer:**
(a) — commit tests/gate-container-real.sh (non-*.test.sh so tests/run.sh skips it) and run it once on the gatekeeper as the final verification task. Agree on filing any unrelated container-only suite failure (e.g., network assumption or missing image tool) as its own issue rather than widening #704.

### Q2 — #701 also changes `docs/gate.md`. Proceed and coordinate, sequence after #701, or re-scope?

**Why it matters:** #701 (branch `chore/701-chore-gate-run-linux-suites`, assignee kbajpai, step
plan, waiting on `/codeo:implement`) lists `docs/gate.md` in its footprint, and this issue's last
criterion changes `docs/gate.md` too (the "What runs from where" paragraph, where it says container
suites run against "a dedicated per-suite worktree"). #701's dossier says its implementation is
blocked until this fix is released, so this change merges first and #701 rebases onto it.

**Options:** *proceed and coordinate* (recommended: #701 already waits on this issue, and it picks
up the new paragraph when it rebases) · *sequence after #701* (not workable: #701 cannot land before
this fix) · *re-scope* (drop the `docs/gate.md` change here, which leaves a criterion unmet).

**Answer:**
Proceed and coordinate — #704 lands first and #701 rebases onto it.

### Q3 — Overlap with #701 on `glob:changelog.d/701.md`: proceed and coordinate, sequence after #701, or re-scope?

**Why it matters:** #701 (branch `chore/701-chore-gate-run-linux-suites`, assignee kbajpai, step plan,
waiting on `/codeo:implement`) lists `changelog.d/701.md`. This footprint lists `changelog.d/**`, as
`CONTRIBUTING.md` says a plan's changelog task does, and that glob matches #701's file. This plan
only creates `changelog.d/704.md`, so the two never edit the same file.
**Options:** *proceed and coordinate* (recommended: no file is shared) · *sequence after #701* ·
*re-scope*.

**Answer:**
False-positive glob match (changelog.d/**); #704 only creates changelog.d/704.md.

### Q4 — Overlap with #701 on `glob:docs/gate.md`: does your Q2 answer stand?

**Why it matters:** this is the overlap Q2 already settled ("Proceed and coordinate — #704 lands
first and #701 rebases onto it"). `overlap.sh` counts it as raised only when a question quotes its
token as printed, which Q2 does not. #701 is on `chore/701-chore-gate-run-linux-suites`, assignee
kbajpai, step plan.
**Options:** *proceed and coordinate* (recommended, as in Q2) · *sequence after #701* · *re-scope*.

**Answer:**
Same decision as Q2 (#704 lands first and #701 rebases onto it).

## Notes

Calls made without asking; say so in an answer if any is wrong.

- **One pull request**, `scripts/gate.sh` + tests + `docs/gate.md` + `changelog.d/704.md`. No
  `scripts/gate-linux.sh` change and no shared library: the worker script is shipped alone over SSH,
  so the few lines are repeated in `gate.sh`.
- **The checkout is built by `git init` plus `git fetch` from the gatekeeper's own repository**, not
  from a bundle and not with `git clone --local`: a fetch copies the objects, so the suite's `.git`
  holds no hardlink, no `alternates` file and no `gitdir:` pointer outside the mounted directory.
  `origin/<base branch>` is set to the run's `BASE_SHA`, `origin/HEAD` points at it, and `HEAD` is
  `TRIAL_SHA` detached, as `gate-linux.sh` lines 482-488 do.
- **Full history, not a shallow copy**, so a suite sees what it sees on the remote worker. The cost
  is one object copy per container suite per run.
- **The directory keeps its name**, `<git-common-dir>/codeo/gate/trial-<PR>-<suite>`, so the existing
  sweep of a crashed run's leftovers (`wt_cleanup`) still finds it.
- **The failing-first test** changes the stub `docker run` to act on the mounted directory as a
  container would see it: a `.git` that points outside the mount is treated as absent, then
  `git status`, `git ls-files` and the three ref checks run there. Today's `gate.sh` fails it on
  `fatal: not a git repository`.
- Engineer, 2026-12-27: the five calls above (one PR, `git init` + `git fetch`, full history, the
  `trial-<PR>-<suite>` path, the mount-boundary test) are accepted, with one addition for the plan:
  "since trial-<PR>-<suite> will now be a standalone repo instead of a linked worktree, make sure
  teardown and crashed-run wt_cleanup remove it cleanly with rm -rf (rather than assuming git
  worktree remove succeeds) while still cleaning up any legacy linked worktrees and
  refs/codeo-gate/* refs."
- Not looked at: gatekeepers whose UID is not 1000, and repositories that use SHA-256 objects
  beyond passing the gatekeeper's object format to `git init`.

## Outcome

Plan: `docs/plans/2026-12-27-gate-container-checkout-704.md`, approved by the engineer on 2026-12-27.
Shape: a scoped implementation plan of five tasks; no reference document.

**Decided**

- A local container suite gets a repository of its own (`git init` plus a fetch from the gatekeeper's
  git directory), shaped as `scripts/gate-linux.sh` builds one, with full history.
- `.git/logs` and `FETCH_HEAD` are removed: they would name the gatekeeper's path.
- One removal helper uses `rm -rf` for checkouts and still removes legacy linked worktrees; the gate
  never runs `git` inside a suite's checkout once a container has had it.
- The real-Docker criterion is proved by `tests/gate-container-real.sh`, run once on a gatekeeper (Q1).
  An unrelated container-only suite failure is filed as its own issue.
- Accepted limit: a repository that uses Git LFS stops with exit 4; `docs/gate.md` says LFS content is
  not available.

**Rejected:** a bundle or `git clone --local`; a shallow copy; running the Docker check by hand or
deferring it to #701; a per-repository `build` step that makes a repository inside the container.

**Documentation:** `docs/gate.md` ("What runs from where" and the exit-4 row); `changelog.d/704.md`.


### Footprint

```
files:      scripts/gate.sh, tests/gate-suites.test.sh, tests/gate-container-real.sh, docs/gate.md, changelog.d/**, docs/plans/2026-12-27-gate-container-checkout-704.md
wiki:       none
exclusive:  none
sequenced:  beside #701 — docs/gate.md (Q2); beside #701 — changelog.d/** matches changelog.d/701.md by pattern only (Q3); beside #701 — docs/gate.md, #704 lands first (Q4)
```

## Log

- 2026-12-27 — Q1-Q2 raised · cost: codeo 1.13.1 · 2m · fable-5-2 100k in + 705k cached / 13k out · time: model 2m09s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m17s · on linux-aarch64
- 2026-12-27 — Q1-Q2 answered; draft presented for approval · cost: codeo 1.13.1 · 10m · fable-5-2 104k in + 824k cached / 13k out · sonnet-5-6 133k in + 407k cached / 25k out · time: model 4m56s · tools 1m09s · network 0m02s · engineer 3m45s · idle 0m00s · wall 9m52s · on linux-aarch64
- 2026-12-27 — plan approved and saved; Q3-Q4 raised · cost: codeo 1.13.1 · 61m · fable-5-2 104k in + 824k cached / 13k out · sonnet-5-6 154k in + 1.4M cached / 31k out · time: model 5m23s · tools 1m11s · network 0m09s · engineer 54m32s · idle 0m00s · wall 61m15s · on linux-aarch64
- 2026-12-27 — planned: docs/plans/2026-12-27-gate-container-checkout-704.md · cost: codeo 1.13.1 · 67m · fable-5-2 104k in + 824k cached / 13k out · sonnet-5-6 157k in + 1.8M cached / 33k out · time: model 5m40s · tools 1m11s · network 0m17s · engineer 60m02s · idle 0m00s · wall 67m10s · on linux-aarch64
