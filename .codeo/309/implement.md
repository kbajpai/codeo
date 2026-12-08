# Issue #309 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/309 |
| Branch | `docs/309-tighten-wording-notes-left-over` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Round 2 done (the send-back from `qc.md` round 1). `origin/main` is merged in (`f1d4e1d`); the five conflicted managed files are resolved, the man page restamped to 29, and the build passes. Nothing is open. Next: `/codeo:qc`.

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

### Round 2 — 2026-12-08
(send-back from qc.md round 1)

`qc.md` round 1 stopped at its sync: `origin/main` gained #314 (`16e5836`, the empty `.PP` removed from the man page and the managed files stamped 28) and #310 (`6207949`, rulesets), and merging conflicted in five managed files. Both of its findings (F1) hold; the plan's Global Constraints foresaw it ("whichever pull request merges second rebases, re-runs the three commands and takes the higher stamp").

**Merge.** `sync-main.sh` exit 2, conflicts in `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`; committed as `f1d4e1d`. Resolution, in the order the plan's constraints give: took `origin/main`'s side of all five (`git checkout --theirs`); re-applied this branch's one-line edit of the `CODEO_OWNER` entry to `templates/containers/.devcontainer/codeo.1` (the entry's line is the same on both sides apart from this branch's edit; confirmed with `git diff origin/main` on that file: that line only, plus the stamp); then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` (template `codeo.1` stamp 29, `.devcontainer/codeo` 57) and `bash scripts/containers.sh --force`. Nothing generated was hand-edited. `tests/manpage.test.sh` merged without a conflict and holds #314's new case beside this branch's three assertions (`git diff origin/main -- tests/manpage.test.sh` is the three added `grep -qF` lines).

**Also changed on `origin/main`, re-checked against this branch's work** (from `git diff 0cded90 origin/main --stat`): `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `tests/manpage.test.sh` and `changelog.d/314.md` (#314: handled above, no overlap in text with this branch's sentences); the #310 and #314 plans and dossiers under `docs/plans/` and `.codeo/done/` and the ruleset files #310 changed (nothing this branch's documentation touches).

**Build and checks.** The `shell` suite's `build` is `true`: exit 0. `bash tools/man-embed.sh --check` exit 0; `bash scripts/containers.sh --check` exit 0; `overlap.sh 309` printed nothing. One run of `bash tests/run.sh` on the merged tree: exit 0, `all cases passed` (the base failure #314 fixed is gone). Grading it is `/codeo:qc`'s.

No code or page text changed apart from the merge resolution.

## Log

- 2026-12-08 — implemented: 5 tasks and 1 review fix, build exit 0 · cost: codeo 1.1.0 · 74m · sonnet-5-5 577k in + 15.2M cached / 72k out
- 2026-12-08 — round 2: merged origin/main (5 managed-file conflicts resolved, man page stamp 29), build exit 0 · cost: codeo 1.1.0 · 8m · sonnet-5-5 273k in + 1.5M cached / 3k out
