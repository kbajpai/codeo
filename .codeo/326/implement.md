# Issue #326 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/326 |
| Branch | `feat/326-widen-agy-beyond-review-context` |
| Updated | 2026-12-09 |

## Where this stands

Round 1 is done: all eight tasks of the plan are built, reviewed and pushed, the whole suite passes (`bash tests/run.sh` exit 0) and the next step is `/codeo:qc`. See `## Outcome`.

## Questions

### Q1 — Start now, or wait for #322 to merge, as the plan's Q7 decided?

**Why it matters:** `plan.md` Q7 (answered 2026-12-09) sequenced this plan after #322, and the plan's Global Constraints say Task 1 reuses #322's `pages` mechanism in `scripts/review.sh` (a per-point schema and prompt, a stub reply mode) instead of adding a second one. #322 (`docs/322-add-user-facing-github-wiki`, kbajpai) is still at `plan`: it has pushed only `docs/plans/2026-12-09-user-facing-wiki-322.md` and `docs/wiki.md`, no `scripts/review.sh` change and no pull request, so there is nothing yet to reuse. You said to run `/codeo:implement` after the plan was committed; I read that as possibly not meaning "override Q7", because the message came before I had told you #322 was unmerged. The three ways forward change what Task 1 builds and the footprint's `sequenced:` line:

- **Wait for #322.** Nothing is built now; `plan.md`'s Q7 stands. Re-run `/codeo:implement` after #322 merges.
- **Start with what does not touch `review.sh`'s points, then wait.** Task 3 (`scripts/spec-tests.sh`) and its tests depend on neither #322 nor Task 1's code, only on the answer shape. I build Task 3 now, record it done, and stop before Task 1.
- **Start everything now and make #322 rebase over it.** Task 1 builds its own per-point schema and prompt selection as written in the plan. This reverses Q7, so it needs a send-back to `/codeo:plan` to change the footprint's `sequenced:` to `before #322` and re-raise the overlap on `scripts/review.sh` with #322's owner (the same person), and I would not start until that is done.

**Options:** wait for #322 · build Task 3 now, then wait (recommended: it uses the waiting time and breaks nothing) · reverse Q7 (send-back to `/codeo:plan`).

**Answer:**
Go with your picks (engineer, 2026-12-09, in the session): build Task 3 now, then wait for #322.

## Notes

- 2026-12-09 — checks: role check exit 0, `lock.sh verify` exit 0, `sync-main.sh` "already contains origin/main", `overlap.sh` empty. No lease on a shared environment is configured.
- 2026-12-10 — checks: role check exit 0, `lock.sh verify` exit 0, `sync-main.sh` merged `origin/main` (3 commits), `overlap.sh` empty. No lease on a shared environment is configured; `skill:init` and `skill:implement` are still held.

## Outcome

### Round 1 (2026-12-10)

**Built:** all eight tasks of `docs/plans/2026-12-09-agy-context-map-spec-tests-326.md`, through `superpowers:subagent-driven-development` with every dispatch on `sonnet`. Each task passed a task review (spec and quality); Tasks 1, 2, 4 and 7 took fix rounds, and a whole-branch review and one fix wave closed the work.
- Task 1: review points `map` and `tests` in `scripts/review.sh`, reusing #322's `point_parts`/`valid_fn` mechanism (`valid_map`, `valid_tests`, `lib/review/map.schema.json`, `tests.schema.json`, `prompt-map.txt`, `prompt-tests.txt`); the stub's `reply` mode; `tests/fixtures/agy/shapes.sh` and its recorded result `shapes-result.txt` (real agy 1.5.28: `map-shape: ok`, `tests-shape: ok`). `tests` refuses any input inside any git work tree and fails closed.
- Task 2: `review.agy.mapRepos` (entries must be repository roots with a commit, not the repository itself).
- Task 3: `scripts/spec-tests.sh` (`stage`, `land`) — done in the earlier round.
- Task 4: step 10a of `skills/init/SKILL.md`, rules init-13 and init-14; the map runs from a scratch worktree of the new branch and, at init, `mapRepos` entries must be absolute.
- Task 5: step 4a of `skills/implement/SKILL.md`, rules implement-12 and implement-13.
- Task 6: `tests/agy-roles.test.sh`.
- Task 7: `docs/review-engine.md`, `docs/skills.md`, `docs/dossier.md`, `docs/configuration.md`, `changelog.d/326.md`.
- Task 8: the whole suite, shellcheck and the brain-directory check (below).
- Final fix wave: landed spec tests are committed by the first task's commit or a final check; nested `.gitignore`/`.gitattributes`/`.gitmodules` refused at any depth; tests for the "ask before replacing" step and a non-string map; one docs sentence.

**Documentation pages changed:** `docs/review-engine.md` (a "Roles beyond review" section, Settings, Privacy, Deferred work), `docs/skills.md` (init, implement; the no-review-point count is 5), `docs/dossier.md` (the optional `## Context map` of `init.md`), `docs/configuration.md` (the `review.agy.mapRepos` row, the glob pointer), `docs/skills-inventory.md` (init-13, init-14, implement-12, implement-13), `changelog.d/326.md`.

**Build result:** the configured suite `shell` has build command `true`, which exits 0. The whole suite `bash tests/run.sh` exits 0 (after the final fix wave); `shellcheck -S warning` on every changed shell file exits 0 (plain `shellcheck` prints only SC1091/SC2016 info notes, as the existing files do); `ls ~/.gemini/antigravity-cli/brain | wc -l` prints `0`. This round is not graded here; `/codeo:qc` grades it.

**Also changed on `origin/main` (step 2a merge `00b8b52`):** #322 (`fcae634`, the wiki and its review point), #325 (`af7cb55`, the read-only boundary), #294 (`2ca53ba`). The merge was clean; `overlap.sh` printed nothing. Task 1 reused #322's mechanism as the plan's Order constraint says.

**Deviations from the plan:**
- `tests/readme.test.sh` was edited (its `known_keys` list needed `review.agy.mapRepos`); it is not in the plan's footprint.
- Task 1 step 5 (the real-agy `shapes.sh` run) was done by the controller, not the implementer; it sent two invented prompts to Google, nothing from this repository.
- The map at init runs `review.sh` from a scratch worktree of the new branch (so it maps `origin/<branch>`, not the checkout's current HEAD), which made relative `mapRepos` entries unusable there: init takes absolute entries only. `docs/configuration.md` says so.
- "Approve some files" at `agy tests` restages only the approved files into a second stage directory and asks again, because `spec-tests.sh land` lands a whole stage directory.

**Open for the engineer / `/codeo:qc`:**
- Parked: landed spec tests are still untracked when the `$ENV_RESOURCE` deploy-hook clean-tree check in step 5 runs, so a project with a shared environment AND landed agy tests would stop there. This project has no environment resource. The fix is to exempt the landed paths in that check or commit them before the first deploy.
- Deferred minors: a signal after a successful `ln` in `spec-tests.sh land` can orphan one landed file; the mode test covers umask 022/077 not 002; glob `*` crosses `/` (documented); no direct test hands a hostile `paths.txt` to `land`; `jq IN(<paths>)` quoting for a path containing `"` in step 4a (`stage` re-validates); `valid_tests` does not check path shape (`stage` does); `GIT_DIR` is not unset for review.sh's git calls; a `mapRepos` entry equal to the main checkout is accepted at init (duplicates the copy); the review-docs test pins `configuration.md` line 34 by number.
- Leases: this workflow still holds `skill:init` and `skill:implement`; `/codeo:close` releases them.

## Log

- 2026-12-09 — Q1 raised · cost: codeo 1.1.0
- 2026-12-09 — Q1 answered; Task 3 built and reviewed (3 fix rounds); Tasks 1, 2, 4-8 wait for #322 · cost: codeo 1.1.0 · 35m · sonnet-5-5 269k in + 9.5M cached / 70k out
- 2026-12-10 — #322 merged; Tasks 1, 2, 4-8 built and reviewed; final review and one fix wave; whole suite green; handed to /codeo:qc · cost: codeo 1.1.0 · 99m · sonnet-5-5 1.5M in + 32.6M cached / 225k out
