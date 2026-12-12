# Issue #334 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/334 |
| Branch | `fix/334-tests-serve-live-sh-readme` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Round 1 done: no blocking finding. The verdict is clear; the next step is `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-12 — a later issue is still promised and unfiled (`plan.md` Q3): without `--pool` on a host that has a pool, `tests/serve-live.sh`'s real start can land on another host, so its local `docker ps`/`docker inspect` checks report a false FAIL and the container is never removed. `/codeo:issue` is refused in this checkout by the role check; file it in the home checkout.

## Outcome

### Round 1 — 2026-12-12

Graded base: 193c57a9b96ec44790e202cda76213f83556b5cb

Sync: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 334` printed nothing (exit 0); `overlap.sh --outside 334` printed nothing (exit 0): no file outside the footprint.

Scope (`scope.sh origin/main HEAD`, exit 0): `suite.shell=true` (it printed `scope: suite shell needed for unclassified paths:` for `.codeo/334/*.md` and `changelog.d/334.md`). No `deploy=` line: no environment is configured.

Diff (`git diff origin/main...HEAD --stat`): 9 files, 435 insertions, 9 deletions: `.devcontainer/README.md`, `changelog.d/334.md`, `docs/plans/2026-12-12-serve-live-pool-wording-334.md`, `tests/fixtures/serve-live-answers.sh`, `tests/host-launch.test.sh`, `tests/serve-live.sh`, and the three dossiers.

**Build.** Suite `shell`, build `true`: exit 0.

**Tests.** Suite `shell`, `bash tests/run.sh` (whole suite, not a filtered run): `all cases passed`, exit 0, 13m 04s wall.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `bash tests/serve-live.sh --issue <N> --branch <branch>` on a host with a pool reports no FAIL for these two checks | met — by replay, not by a live run: `ping_setup` accepts `local: serve: ok` and `second_start_ok pool` accepts `home-launch: refused: #332 is already on local (codeo-kbajpai-332 running)`, the two lines the issue quotes, and both are wired into the script (`tests/serve-live.sh:370-378`, `:509-516`); the script was not run on a pool host, which the plan's Q4 answered as not wanted | `t_serve_live_ping_setup`, `t_serve_live_second_start_is_judged_by_setup`, `t_serve_live_header_names_both_setups` in `tests/host-launch.test.sh` (inside `bash tests/run.sh`) |
| 2 | The README states one answer for a second start of an issue that already has a container | met — `.devcontainer/README.md` line 404 gives one answer per setup (the service's `serve: failed: <reason>` without a pool, the client's `home-launch: refused: #<N> is already on <name> (<container> <state>)` with one) and line 475 points back at it; the two no longer disagree | `t_readme_gives_one_answer_per_setup`; line 404 and line 475 read directly |

**Documentation.** `.devcontainer/README.md` is the one page the plan named and the diff changed; it was checked against `home-launch.sh` (`:274`, the pool refusal) and `codeo-container.sh` (`already exists`). The protocol table (line 394) is the service's own answer and stays true. The pages are present tense with no issue number. No diagram moves. `changelog.d/334.md` follows the `371.md` format.

**Invariants and further rules.** None configured; the overlay has no `invariants-extra` and no `wiki-rules` (exit 3).

Review (Claude, opus, `QC review:`): no Critical or Important finding; `bash tests/host-launch.test.sh` `all cases passed`; `bash -n` clean; verdict "ready to merge". It traced the ping and refusal wording against `home-launch.sh` and `codeo-pool.sh` and found them right.

**Findings.**

- F1 — non-blocking, `/codeo:implement`'s, `tests/serve-live.sh:509-510`: when the ping check fails, `setup` stays empty and the second start is judged as `single`, so on a pool host whose ping failed a correct `home-launch: refused:` answer adds a second, misleading FAIL labelled `(serve: failed:)`. It only follows an earlier FAIL, so neither criterion is touched. Cause (read from the diff): `${setup:-single}` is the default.
- F2 — non-blocking, `/codeo:implement`'s, `tests/host-launch.test.sh:632-673`: five new `source "$f"` lines raise shellcheck SC1090; the test files are not gated on shellcheck.
- F3 — non-blocking, `/codeo:implement`'s, from `implement.md`: `case_` not `local` and `c` reused as an exit code in the Task 1 cases; `second_wording` a global; README line 404 says "asks every host" where line 475 says the check covers hosts that answer.

Issues filed by this pass: none (the role check refuses `/codeo:issue` here; see Notes for the promised one). Nothing is routed back: none of F1-F3 is blocking, and on their own they never send the change back.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-12 — graded round 1: clear · cost: codeo 1.1.1 · 14m · opus-5-5 280k in + 1.8M cached / 9k out · sonnet-5-5 32k in + 933k cached / 4k out · time: model 13m33s · tools 0m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 13m43s · on linux-x86_64
