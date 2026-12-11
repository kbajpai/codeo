# Issue #338 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/338 |
| Branch | `fix/338-tests-home-launch-test-sh` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Round 1 is written: back to `/codeo:implement` for F1. Q1 is answered (keep `home-guard.test.sh` out; file it on its own), so criterion 1 is recorded `not met`, with the reason, until that issue lands.

## Questions

### Q1 — Does #338 include the `home-guard.test.sh` failure, or stay as filed?

**Why it matters:** the issue's one criterion is `bash tests/run.sh` exits 0. This change removes the failure the issue names, yet the suite exits 1 in about 2 full runs in 5 on `home-guard.test.sh` (findings F2). Plan Q3 put that out of scope when it had been seen once; with two sightings in five runs the criterion cannot hold reliably, so the verdict turns on this. *Include it:* the round goes back to `/codeo:plan`, since the plan has no task that fixes the file, with the cause below as its start. *Out of scope:* the verdict follows F1 alone (back to `/codeo:implement`), criterion 1 is recorded `not met` with the reason, and the cause goes to a separate issue.
**Options:** include the fix of `tests/home-guard.test.sh` in #338 (back to `/codeo:plan`) · keep it out and file it as its own issue (recommended: the issue's *Out of Scope* says "Other tests", the cause is a different bug in a different file, and a loaded run of the three touched files was green 60 of 60) · no preference, you pick.

**Answer:**
Keep it out and file it as its own issue (the engineer, in the conversation, 2026-12-11).

## Notes

Base: `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. `overlap.sh 338`: nothing. `overlap.sh --outside 338`: nothing, so the diff stays inside the footprint. Graded tree: `5898b75`; merge base `b575258`.

`scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossier files, `CONTRIBUTING.md`, `changelog.d/338.md`). No `deploy=` line: no environment is configured.

Build: `shell` suite `build` is `true`: exit 0.

Suite: `bash tests/run.sh` → exit 1 after 614 s: `=== FAIL: home-guard.test.sh` with an empty body, `failed: home-guard.test.sh`. Nothing else failed, so `home-launch.test.sh`, `codeo-pool.test.sh`, `sleep-ledger.test.sh`, `pipefail-safe.test.sh`, `system-path.test.sh`, `readme.test.sh` and `changelog.test.sh` all passed in it.

Independent review (Claude, opus): `No Critical`; one Important (F1) and two Minor (F3, F4); it ran the five touched test files and the two guard tests one at a time and they passed.

**Findings, classified.**
- **F1 — blocking, `/codeo:implement`'s.** `tests/home-launch.test.sh:650` and `tests/codeo-pool.test.sh:660`: `[[ -s "$scratch/sleeps" ]]`, which the plan says proves "this case's run used the stub", cannot fail. The ledger is file-wide and earlier hung-host cases already filled it (verified: the decoy case runs after `t_a_hung_docker_host…`, `t_every_host_hung…` and the trap case in `home-launch`; after `t_holder_gives_up_on_a_hung_host_with_exit_5` in `codeo-pool`). If the decoy case's own sleeps skipped the stub, the guard and `no_stragglers` would both still pass, which is the vacuous pass the plan's Review Focus names. Fix as the reviewer says: empty the ledger at the start of each decoy case (`: >"$scratch/sleeps"`), or assert it grew.
- **F2 — non-blocking as to this diff; neither skill's; depends on Q1.** `tests/home-guard.test.sh` fails intermittently, in the suite and alone under load. Phase 1 of the debugging (stopped there, no fix): 5 full runs on this branch's tree and base, 2 failed on `home-guard.test.sh` alone, both with an empty log (exit 1). A traced repeat (`bash -x`, 96 runs, 8 at a time pinned to 2 CPUs, which is far heavier than the suite) failed 7 times: six exits of 141 (SIGPIPE) and one `FAIL: home_guard_says_it_is_not_checking_without_jq — no jq status: want [0] got [141]`. The traces end in the case `home_guard_says_it_is_not_checking_without_jq` (`tests/home-guard.test.sh:418-435`, clone `nj1`): `file_json … | ( … "$BASH" "$hook")` with `jq` hidden from the hook's `PATH`. The hook, without `jq`, exits without reading its stdin, so the producer's write races a closed pipe and the pipeline reports 141 under `set -o pipefail`. `nj2` (line 440) and `nj3` (line 448) are the same shape. This is the SIGPIPE class #220 fixed elsewhere. Not pinned down: why the one silent exit escapes the `|| rc=$?` on that statement. The file and `hooks/home-guard.sh` are untouched by this diff, and the failure was seen on the unmodified tree (the first of three runs, and #294's two sightings).
- **F3 — non-blocking, `/codeo:implement`'s.** `tests/home-launch.test.sh:642-653` and `tests/codeo-pool.test.sh:652-665`: the decoy `sleep 59` is killed only at the end of its case; if the file exits earlier it keeps running up to 59 s. Track it in the file's EXIT trap, as `tests/sleep-ledger.test.sh` does.
- **F4 — non-blocking, `/codeo:implement`'s.** `tests/fixtures/sleep-ledger.sh:33-38`: a sleep between writing its pid and `exec` reads as bash and is not counted; the window is microseconds and the old check had the same blind spot. Say so in the fixture's header.

Documentation: `CONTRIBUTING.md` (Tests) describes `sleep_ledger_install`, `sleep_ledger_left` and the PATH placement as the code does; `changelog.d/338.md` is in the format of CONTRIBUTING.md's changelog section; the plan moved no `docs/` page, and none needed to move. The wiki module is not configured.

Further rules (`overlay.sh qc invariants-extra`): none. No invariants file. No agy review was asked for.

## Outcome

### Round 1 — 2026-12-11

Graded base: b575258f2d26c7b917a772490edf713eea5436e9

Graded head: `5898b75` (the dossier commit `a24bed8` since changes nothing under test). Commands and their output are under `## Notes`: `sync-main.sh` (already contained `origin/main`), `overlap.sh 338` and `--outside 338` (nothing), `scope.sh` (`suite.shell=true`), build `true` (exit 0), `bash tests/run.sh` (exit 1 after 614 s, `failed: home-guard.test.sh` only), and the Phase 1 trace of `home-guard.test.sh` (7 failures in 96 loaded runs, SIGPIPE in its no-jq cases).

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `bash tests/run.sh` exits 0 in the dev container with other containers running. | `bash tests/run.sh` this pass: exit 1, `failed: home-guard.test.sh` | not met — the only failing file is `home-guard.test.sh` (F2), which this diff does not touch and Q1 keeps out of #338; `home-launch.test.sh` and `codeo-pool.test.sh` passed in the same run |

Documentation: `CONTRIBUTING.md` (Tests) and `changelog.d/338.md` say what the code does; no `docs/` page moves, as the plan said. No invariants file, no further rules, no wiki module.

Review: one independent review (Claude, opus), unlabelled; its findings are F1, F3 and F4 below. Its own assessment, quoted plainly: ready to merge with fixes.

Findings:
- **F1 — blocking, `/codeo:implement`'s.** `tests/home-launch.test.sh:650`, `tests/codeo-pool.test.sh:660`: the "sleeps went through the stub" guard `[[ -s "$scratch/sleeps" ]]` cannot fail, because the ledger is file-wide and earlier hung-host cases filled it. Empty the ledger at the start of each decoy case (`: >"$scratch/sleeps"`), or assert it grew.
- **F2 — non-blocking for this change, neither skill's (Q1).** `tests/home-guard.test.sh:418-448`: a SIGPIPE race in the no-jq cases (the hook exits without reading stdin; `pipefail` reports 141); fails about 2 full runs in 5 here. Out of #338 by Q1; to be filed as its own issue with `/codeo:issue`.
- **F3 — non-blocking, `/codeo:implement`'s.** The decoy `sleep 59` in each decoy case is not in the file's EXIT trap, so an early exit leaves it running up to 59 s.
- **F4 — non-blocking, `/codeo:implement`'s.** `tests/fixtures/sleep-ledger.sh` header could say a sleep between writing its pid and `exec` is not counted (a microsecond window).

Routing: `/codeo:implement` fixes F1 (and may take F3 and F4); the next `/codeo:qc` runs the whole pass again. Filing F2 is owed: a `/codeo:issue` for the `home-guard.test.sh` no-jq SIGPIPE race, with the trace evidence under `## Notes`.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-11 — Q1 raised · cost: codeo 1.1.1 · 21m · opus-5-5 320k in + 1.9M cached / 12k out · sonnet-5-5 49k in + 2.8M cached / 11k out · time: model 14m36s · tools 6m52s · network 0m00s · engineer 0m00s · idle 0m00s · wall 21m28s · on linux-x86_64
- 2026-12-11 — round 1: back to /codeo:implement (F1); Q1 answered · cost: codeo 1.1.1 · 1m · opus-5-5 301k in + 672k cached / 3k out · time: model 0m29s · tools 0m02s · network 0m00s · engineer 0m26s · idle 0m00s · wall 0m57s · on linux-x86_64
