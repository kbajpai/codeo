# Issue #299 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/299 |
| Branch | `fix/299-codeo-serve-authorize-refuses-pool` |
| Updated | 2026-12-07 |

## Where this stands

All six tasks of `docs/plans/2026-12-07-authorize-records-the-login-299.md` are built, reviewed and committed. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Outcome

**Built** (commits `334e844..0113147`; each task by a sonnet subagent, reviewed by a second sonnet reviewer, then one whole-branch review that found no Critical or Important finding):

1. `authorize <type> <blob> <name> [<login>]` in `codeo-serve.sh` (`2e7f09f`): records the sent login when `serve.conf` has none, accepts a match, refuses a different recorded login naming both, refuses when none is recorded and none sent, writes nothing on a refusal, rejects a login word that does not match `^[A-Za-z0-9][A-Za-z0-9._-]{0,38}$`.
2. `codeo serve add` in `codeo-pool.sh` (`4fdc535`): reads the caller's login with `owner_raw`, validates it before any ssh call, sends it as the fifth word.
3. The `codeo` dispatcher and `codeo help serve` (`af055e1`): accept the fifth word (`serve_valid_login`), list `[<login>]`, carry the shared sentence.
4. `.devcontainer/README.md` (`d9ded7d`): *What `add` needs* and the two *Other things to know* bullets.
5. `docs/setting-up.md`, `docs/quickstart.md`, `changelog.d/299.md` (`75d564e`).
6. The man page, the stamp and the shared-sentence test `case_serve_login_sentence_is_the_same_everywhere` in `tests/codeo-help.test.sh` (`0113147`): `man-embed`, `containers.sh --stamp`, `--force` run in that order; revisions `codeo` 47 to 48, `codeo-pool.sh` 10 to 11, `codeo-serve.sh` 26 to 27, `codeo.1` 23 to 24.

**Documentation changed.** `.devcontainer/README.md`, `docs/setting-up.md`, `docs/quickstart.md`, the man page, the `codeo help serve` text, `changelog.d/299.md`.

**Build result.** The configured suite `shell` has `build` = `true`; it exits 0. `bash scripts/containers.sh --check` exits 0. The whole suite (`bash tests/run.sh`) exits 1 with one failing file, `tests/init.test.sh`, on doctor rows that depend on this machine (`plugin-pin`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags`, `image`); the same file fails with the same `fail` lines on a clean checkout of `origin/main`, so it is not caused by this change. Every other file passes. QC grades the suites.

**Deviations from the plan.**
- `docs/quickstart.md:168` carries one extra aside, "(`add` sends your GitHub login for the host to record)", beyond the single clause the task text named; the task dispatch allowed it where it reads naturally and it is true to the code.
- The shared-sentence test is named `case_…` rather than `t_…`, following the file's own convention.
- Tasks 1-5 ran their own test files only and the stamp was taken once in Task 6, as the plan's Global Constraints say.

**Not acted on (Minor, from reviews).** A login compare that is case-sensitive (both sides come from `gh`'s canonical case); no test for an unusable recorded login together with a sent one; `tests/codeo-pool.test.sh` compares two absent `pool.conf` files in one assertion (the ssh-calls-empty assertion covers the real risk); a dense `&& ||` arm in the dispatcher; the README repeats the refusal sentence in three places.

**Merge note.** #289, #292 and #293 also stamp `codeo`, `codeo.1` and `templates/containers.manifest` (Q3-Q5, proceed and coordinate): whichever pull request merges second rebases, takes the other's text and runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force` again.

## Log

- 2026-12-07 — implemented: plan docs/plans/2026-12-07-authorize-records-the-login-299.md, 6 tasks, build ok · cost: codeo 1.1.0 · 37m · sonnet-5-5 561k in + 14.9M cached / 74k out
