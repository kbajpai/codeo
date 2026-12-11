# Issue #326 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/326 |
| Branch | `feat/326-widen-agy-beyond-review-context` |
| Updated | 2026-12-09 |

## Where this stands

Round 4 is done: the finding `/codeo:qc` round 3 raised as blocking (F18) and its non-blocking companions (F19, six of the F20 items) are fixed and reviewed, the whole suite passes (`bash tests/run.sh` exit 0) and the next step is `/codeo:qc`. See `## Outcome`.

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

### Round 2 (2026-12-10)

(send-back from qc.md round 1)

**Answered:** `/codeo:qc` round 1 sent four blocking findings and several non-blocking ones. I checked each against the code and the docs before changing anything; every one held.
- F1: `docs/review-engine.md` and rule implement-12 said agy "never sees the implementation". They now say codeo hands agy no implementation file, and that agy can still read the checkout, so true blindness waits for the read-only boundary. The pinned sum for implement-12 and its bullet in `docs/skills-inventory.md` changed with the wording; no other pin line moved.
- F2: the Limits sentence "codeo asks agy only to review" now carries the exception for the two roles.
- F3: step 4a no longer tells the engineer "no repository file goes"; it says no file from the checkout is handed over, the plan goes as a copy and `conventions.md` holds file names.
- F4: the docs now describe the landing check as it is (a new, relative path outside `.git` and `.codeo`, never a git control file, under a suite's `paths` trigger glob) and say the engineer reading every path in the diff is the guard on where a test lands. `conventions.md`'s list is described as file names under the suites' `paths` globs. `scripts/spec-tests.sh` is unchanged.
- F7: step 4a handles `stage` refusing the answer (the line is printed, `agy tests not run: spec tests refused — <path>: <why>` is recorded, retry or go on).
- F8: step 10a asks about replacing an existing `## Context map` before the manifest, so nothing is sent before the engineer can keep the old one.

**Not taken this round, as `qc.md` classified them:** F5 (a test-location setting of its own, recorded under `qc.md`'s `## Notes` as later work for `/codeo:issue`), F6 (`tests/readme.test.sh` and `tests/review-wiki.test.sh` outside the footprint: round 1 recorded the first, and the second is edited only for the usage wording `review.sh` changed), F9 (`realpath` missing exits 127), F10 (landed files untracked when a shared environment's deploy check runs; this project has none) and F11 (the earlier deferred minors).

**Reviewer minors left:** `docs/review-engine.md:115` says "one of the six named causes" while step 4a now also records a refused answer; "apply to both roles unchanged" at `:113` reads awkwardly after the Limits exception.

**Documentation pages changed:** `docs/review-engine.md`, `docs/skills-inventory.md`. Skills changed: `skills/implement/SKILL.md` (step 4a, rule implement-12), `skills/init/SKILL.md` (step 10a). Tests pinned in `tests/review-docs.test.sh`, `tests/implement-skill.test.sh`, `tests/init-skill.test.sh`; `tests/fixtures/skills-inventory.rules.sha256` changed on the implement-12 line only.

**Build result:** the configured suite `shell` has build command `true`, which exits 0. The whole suite `bash tests/run.sh` exits 0 on `176b06c`. `ls ~/.gemini/antigravity-cli/brain | wc -l` prints `0`. This round is not graded here; `/codeo:qc` grades it.

**Also changed on `origin/main`:** nothing; `sync-main.sh` reported the branch already contains it, and `overlap.sh` printed nothing.

**Deviations from the plan:** none new.

### Round 3 (2026-12-10)

(send-back from qc.md round 2)

**Answered:** `/codeo:qc` round 2 sent one blocking finding and five non-blocking ones. I checked each against the code before changing anything; every one held.
- F12 (blocking): the Non-goal in `skills/implement/SKILL.md` said agy's tests cannot "see an implementation file". It now says the skill never hands agy an implementation file. A grep for other phrasings found nothing that overstates; the text that remains is about codeo's input only.
- F13: `scripts/review.sh` refuses a `mapRepos` entry that is another work tree of this repository, by comparing git common dirs, so at `/codeo:init` an absolute entry naming the main checkout no longer gets through. `docs/configuration.md` says so. A test in `tests/review.test.sh` adds a real `git worktree add` of the test repository.
- F14: `docs/skills.md` says agy answers with a map or tests and codeo writes them.
- F15: step 4a's pre-send sentence reads "nothing else from the checkout goes: the plan goes as a copy, and `conventions.md` holds file names, never contents", and `docs/review-engine.md` carries the same wording.
- F16: `lib/review/prompt-tests.txt` names all three input files, and `docs/review-engine.md` says the plan is sent whole, so any code samples it holds reach agy.
- F17: `docs/review-engine.md` lists `effort` among the settings read from the branch's committed config, and the header comment in `scripts/review.sh` names the `mapRepos` copies.

**Not taken, as `qc.md` classified them:** F5 (recorded under `qc.md`'s `## Notes` as later work for `/codeo:issue`), F6, F9, F10 and F11. F13 closes the round 1 deferred minor about a `mapRepos` entry equal to the main checkout at init.

**Re-review note:** the scoped re-review approved the fixes. It noted that an entry that is a subdirectory of this repository now gets "is another work tree of this repository" where it used to get "not the root of a git repository". It is still refused with exit 1, and no test pinned the old message.

**Documentation pages changed:** `docs/review-engine.md`, `docs/skills.md`, `docs/configuration.md`. Skill text changed: `skills/implement/SKILL.md`. Code: `scripts/review.sh`, `lib/review/prompt-tests.txt`. Tests: `tests/review.test.sh` (the worktree case) and `tests/implement-skill.test.sh` (the new and reworded pins). No inventory fixture changed.

**Build result:** the configured suite `shell` has build command `true`, which exits 0. The whole suite `bash tests/run.sh` exits 0 with `all cases passed`. One earlier run failed `home-launch.test.sh` ("1 sleep process(es) left behind"): that test counts any `sleep 1` or `sleep 59` on the machine, and it ran while the scoped review was running. It passes alone and on a clean re-run of the whole suite. This round is not graded here; `/codeo:qc` grades it.

**Also changed on `origin/main`:** nothing; `sync-main.sh` reported the branch already contains it, and `overlap.sh` printed nothing.

**Deviations from the plan:** none new. F13 is a code change beyond the plan's wording, taken because round 2's finding said the documented guarantee did not hold at init.

### Round 4 (2026-12-11)

(send-back from qc.md round 3)

**Answered:** `/codeo:qc` round 3 sent one blocking finding and two non-blocking groups. I checked F18 against the code before changing anything (`lib/identity.sh:41`, `scripts/lock.sh:72-75` and `:103-116`, `scripts/claim.sh:152`); it held.
- F18 (blocking): the context map is now written into `init.md` with every line indented four spaces, by `sed -e '$a\' <map-file> | sed 's/^/    /'`, under the `_agy wrote this on …_` line (which stays at column 0) and a blank line. The scripts that read `init.md` line by line match on column 0, so an indented line cannot change the owner, the parked state, the override record or a section boundary. A code fence would not have helped, because those scripts do not know fences. Rule init-14, `docs/dossier.md` and `docs/review-engine.md` say why. A new test, `tests/context-map-inert.test.sh`, runs the real readers over a hostile map (resume lines, a `## Notes` heading with an override line, a stash heading, an `## Outcome` heading, a `| Branch |` row, and a map with no final newline) and shows the indented form changes nothing, while the same map un-indented does.
- The scoped re-review found one reader the indent did not cover: `find_issue` in `scripts/lock.sh` matched `| Branch | \`<branch>\`` anywhere in a line, so an indented map line that quoted the header row still counted. It now reads only the column-0 row, with the branch escaped. A first version of the pattern tripped `container-stamp.test.sh` (no `\|` next to `sed`), so the pipes are written `[|]`.
- F19: the spec-test input guard in `scripts/review.sh` refuses (exit 15) on any git failure other than "not a git repository", and runs git with `LC_ALL=C` so that message is the English one. The docs sentence "fails closed when it cannot tell" is now true.
- F20, six items taken: a subdirectory entry gets "is inside this repository"; an unreadable common dir exits 1 (no test, because no reliable way to make `--git-common-dir` fail while `--show-toplevel` works); a regular file reports "is not a directory"; `valid_tests` rejects empty `content` (exit 14); `effort` is listed in `docs/skills.md` and init step 10a; `docs/review-engine.md` says the tests role always asks for the yes.

**Not taken:** the `<name>.tar` and `<name>.list` temp-name collision between `mapRepos` entries, and the likely-unreachable "no suite with paths is configured" refusal in `scripts/spec-tests.sh`. F5, F6, F9, F10 and F11 stand as `qc.md` classified them.

**Files outside the plan's footprint:** `scripts/lock.sh` (the `find_issue` fix; the work needed it) and `tests/context-map-inert.test.sh` (new). `overlap.sh --outside` also lists `tests/readme.test.sh` and `tests/review-wiki.test.sh` from rounds 1 and 2.

**Documentation pages changed:** `docs/dossier.md`, `docs/review-engine.md`, `docs/skills.md`, `docs/skills-inventory.md` (init-14). Skill text: `skills/init/SKILL.md` step 10a. Code: `scripts/review.sh`, `scripts/lock.sh`. Tests: `tests/context-map-inert.test.sh` (new), `tests/init-skill.test.sh`, `tests/review.test.sh`. `tests/fixtures/skills-inventory.rules.sha256` changed on the init-14 line only.

**Build result:** the configured suite `shell` has build command `true`, which exits 0. The whole suite `bash tests/run.sh` exits 0 with `all cases passed` on the last commit. A first whole-suite run failed `container-stamp.test.sh` on the `find_issue` pattern, and passed after the change above. `shellcheck -S warning` is clean on the changed files except SC1007 on lines in `scripts/lock.sh` that this round did not touch. This round is not graded here; `/codeo:qc` grades it.

**Also changed on `origin/main`:** nothing; `sync-main.sh` reported the branch already contains it, and `overlap.sh` printed nothing.

**Deviations from the plan:** none new. F18 is a change to how step 10a writes the section, within the plan's section shape, and `scripts/lock.sh` is touched only for the anchoring.

## Log

- 2026-12-09 — Q1 raised · cost: codeo 1.1.0
- 2026-12-09 — Q1 answered; Task 3 built and reviewed (3 fix rounds); Tasks 1, 2, 4-8 wait for #322 · cost: codeo 1.1.0 · 35m · sonnet-5-5 269k in + 9.5M cached / 70k out
- 2026-12-10 — #322 merged; Tasks 1, 2, 4-8 built and reviewed; final review and one fix wave; whole suite green; handed to /codeo:qc · cost: codeo 1.1.0 · 99m · sonnet-5-5 1.5M in + 32.6M cached / 225k out
- 2026-12-10 — round 2: qc round 1 findings F1-F4, F7, F8 fixed and reviewed; whole suite green; handed to /codeo:qc · cost: codeo 1.1.0 · 15m · sonnet-5-5 445k in + 4M cached / 21k out
- 2026-12-10 — round 3: qc round 2 findings F12-F17 fixed and reviewed; whole suite green; handed to /codeo:qc · cost: codeo 1.1.0 · 20m · sonnet-5-5 270k in + 2.8M cached / 21k out
- 2026-12-11 — round 4: qc round 3 findings F18 (blocking), F19 and six F20 items fixed and reviewed; whole suite green; handed to /codeo:qc · cost: codeo 1.1.0 · 37m · sonnet-5-5 205k in + 7.3M cached / 46k out
