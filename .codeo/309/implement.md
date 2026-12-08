# Issue #309 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/309 |
| Branch | `docs/309-tighten-wording-notes-left-over` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Round 1 done. All five tasks of `docs/plans/2026-12-08-tighten-wording-notes-309.md` are built and committed, plus one fix commit from the final review. The build passes. Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- The base was already merged in (`sync-main.sh`: the branch already contains `origin/main`) and `overlap.sh 309` printed nothing at the start of this round.
- Each task ran as a sonnet implementer followed by a sonnet task review (all approved); the final whole-branch review, also sonnet, returned "Ready with fixes" and one fix commit followed.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-08-tighten-wording-notes-309.md` (committed `7c7a8d0`) |
| Build | the `shell` suite's `build` is `true`: exit 0 |
| Commits | `57a253e` T1 · `fa889b5` T2 · `7890f61` T3 · `5f1122d` T4 · `eee0435` T5 · `1601a75` final-review fix |

**Built.**
- T1 `docs/troubleshooting.md:58`: the `cannot tell who you are` prefixes by script (`codeo:`, `codeo-container:`, `serve:`, `pool:`, including `rm <N>`/`shell <N>` with a non-empty `pool.conf`), and what `serve uninstall` leaves (the volume, `serve.known_hosts`, `pool.conf`, `pool.known_hosts`).
- T2 `docs/troubleshooting.md:105-106`: a second `/codeo:init` is a lost-checkout resume only for the issue's assignee; anyone else stops at step 3, naming the assignee.
- T3 `docs/setting-up.md:98`: `serve check` prints a `serve.conf login:` line only when the recorded login is missing or differs.
- T4 `docs/quickstart.md:62`, `.devcontainer/README.md:632`: the `issue` qualifier adds "and `--container` is not given"; the Docker-first note; what `serve uninstall` leaves.
- T5 man page `CODEO_OWNER` entry (template `codeo.1`, re-embedded, restamped 27 → 28, manifest and own copies refreshed), two new assertions in `tests/manpage.test.sh`, `changelog.d/309.md`.
- Fix `1601a75`: the Docker-first sentence now reads "`home` and `shell home`, and `issue` unless it starts a sandbox" in the quick start, the container README and the man page (stamp 28 → 29, one more assertion).

**Documentation pages changed:** `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/quickstart.md`, `.devcontainer/README.md`, the man page. No wiki module.

**Deviations from the plan.** One: the Docker-first wording in Tasks 4-5 was replaced by the fix commit's wording, because the plan's sentence was wrong for `issue --sandbox` and the issue's point is exact sentences. The man page task therefore restamped twice (28, then 29). `bash tests/run.sh` was run by the implementers: its one failure is the base's `manpage.test.sh` `case_renders_when_a_renderer_exists` (empty `.PP`, `codeo.1:196`), unchanged and not this issue's.

**Rulings the final review left standing** (not fixed; each reads correctly in context): `troubleshooting.md:58` lists `codeo-container:` for `home`, `issue` and `shell home` without the sandbox qualifier; "leaves the volume" is about the no-login case, where `init_names` dies before any volume step; setting-up.md's "records no login" is also true when `serve.conf` is absent, which the same sentence reports as missing.

## Log

- 2026-12-08 — implemented: 5 tasks and 1 review fix, build exit 0 · cost: codeo 1.1.0 · 74m · sonnet-5-5 577k in + 15.2M cached / 72k out
