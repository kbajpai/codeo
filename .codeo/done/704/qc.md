# Issue #704 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/704 |
| Branch | `fix/704-fix-gate-give-local-container` |
| Updated | 2026-12-28 |

## Where this stands

Round 1 is complete: clear, with no blocking finding. Next step: `/codeo:close`.

## Questions

### Q1 — Will you run `bash tests/gate-container-real.sh` on spark and paste its `PASS`/`FAIL` lines?

**Why it matters:** criterion 8 (`containers` and `shellcheck` under the gate's `docker run` flags)
cannot be run here; this container has no Docker. The run at `546c9b31` printed `PASS containers` and
`PASS shellcheck`; `scripts/` is unchanged since, `tests/gate-container-real.sh` is not.
**Options:** run it at the branch head and paste the lines · accept the `546c9b31` run as the evidence.

**Answer:**
Ran it on spark at `59898dfa`: `PASS containers`, `PASS shellcheck`, `FAIL tests (gate exit 1)`;
`failed: container-runtime.test.sh meta.test.sh pool-scheduling.test.sh ui.test.sh worktree-pool.test.sh`.

## Notes

None.

## Outcome

### Round 1 — 2026-12-28

Graded base: 88e55c492f7dfc0461bd8212786ac07bbc4f31ae

`scope.sh origin/main HEAD`: `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`,
`suite.mac=true` (unclassified paths: the dossiers and `changelog.d/704.md`).
`overlap.sh 704` and `overlap.sh --outside 704` printed nothing, exit 0.

| Suite | Build | Test | Result |
|---|---|---|---|
| containers | `true`, exit 0 | `bash scripts/containers.sh --check`, exit 0 | ends `containers: ok .sbx/codeo-sandbox.sh` |
| shellcheck | `true`, exit 0 | `bash tools/shellcheck.sh`, exit 0 | no output |
| tests | `true`, exit 0 | `bash tests/run.sh`, exit 0 | ends `all cases passed` |
| mac | `true`, exit 0 | `bash tests/mac-check.sh`, exit 0 | `run.sh: files 31, workers 20, total file seconds 2308`; `mac-check: suites ok (211s)` |

The issue's criterion 8 was edited after init (engineer's decision): `tests/run.sh` under the flags is
#708. It is graded as the issue now reads, not as `init.md` quotes it.

| Criterion | Verdict | Settled by |
|---|---|---|
| 1 `git status`, `ls-files`, `HEAD` is the trial merge | met | `t_container_suite_has_a_self_contained_checkout` (stub docker, same user) |
| 2 `origin/<base>`, `origin/HEAD`, non-`main` | met | same case, `main` and `develop` |
| 3 `.git` names nothing outside | met | same case, `outside=`; see F4 |
| 4 suite commits stay out | met | same case, `made=` |
| 5 exit 4, label kept, suite named | met | `t_container_checkout_failure_is_infrastructure`, `t_container_checkout_that_cannot_be_removed_is_refused` |
| 6 nothing left behind | met | `t_container_checkouts_are_removed` |
| 7 test fails on the old `gate.sh` | met | reviewer ran the new cases against the base `gate.sh`: they fail |
| 8 `shellcheck`, `containers` under the flags | met | the engineer's run on spark at `59898dfa` (Q1): `PASS containers`, `PASS shellcheck` |
| 9 `docs/gate.md` | met | the paragraph on a container suite's checkout |

Documentation: `docs/gate.md` and `changelog.d/704.md` match the behaviour, apart from F1 and F2.

Findings (independent review by Claude, plus the implement round's deferred minors):

- F1, non-blocking, plan: a container user whose ID differs from the checkout's owner (an image running
  as root, a gatekeeper not uid 1000) still gets `dubious ownership`; `docs/gate.md` says `git` works
  without that condition. The issue puts differing user IDs out of scope. Simulated with
  `GIT_TEST_ASSUME_DIFFERENT_OWNER`, not in Docker.
- F2, non-blocking, implement: `changelog.d/704.md` omits that Git LFS repositories now stop with exit 4
  and that `.git/config`-only filters no longer apply. Both are accepted in the plan and in `docs/gate.md`.
- F3, non-blocking, implement: `SIGTERM` is deferred until the fetch and checkout finish.
- F4, non-blocking, implement: with a global `init.defaultRefFormat=reftable` the reflog survives the
  `rm` and names the gatekeeper's `.git` path.
- F5, non-blocking, plan: the docs do not say each container suite copies the full history.
- F6, non-blocking, plan: the `codeo` help and man text on exit 4 does not list the new cause.
- F7, non-blocking, implement: deferred minors in `implement.md`'s outcome (raw `rm:` lines; no test with
  hostile checkout content; the dangling-symlink check untested; the real-Docker script's shared image
  name and leftover directory; two over-broad sentences in `docs/gate.md`).

The same run's `tests` failures are the five files #708 lists; none is caused by the checkout
(`codeo-command`, `devcontainer` and `sandbox`, which the first run also failed, pass).

The independent review rated F1 and F2 important. Both are graded non-blocking here: F1's cause is out
of the issue's scope, and F2 is a changelog omission of a limit the plan accepted. The engineer was
told and offered a send-back.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-28 — Q1 raised · cost: codeo 1.13.1 · 11m · opus-5-6 123k in + 485k cached / 14k out · sonnet-5-6 217k in + 2.3M cached / 11k out · time: model 10m42s · tools 0m12s · network 0m06s · engineer 0m00s · idle 0m00s · wall 11m00s · on linux-aarch64
- 2026-12-28 — round 1: clear · cost: codeo 1.13.1 · 12m · opus-5-6 123k in + 485k cached / 14k out · sonnet-5-6 229k in + 2.7M cached / 13k out · time: model 10m57s · tools 0m12s · network 0m16s · engineer 0m56s · idle 0m00s · wall 12m21s · on linux-aarch64
