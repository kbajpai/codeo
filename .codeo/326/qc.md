# Issue #326 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/326 |
| Branch | `feat/326-widen-agy-beyond-review-context` |
| Plan | `docs/plans/2026-12-09-agy-context-map-spec-tests-326.md` |
| Updated | 2026-12-10 |

## Where this stands

Round 1 is written below: back to `/codeo:implement`. The build and the whole suite pass, and every acceptance criterion that code settles is met. Four blocking findings remain, all wording about what the spec-test role guarantees and what the engineer is told before a send (F1-F4).

## Questions

None.

## Notes

- 2026-12-10 — checks: role check exit 0, `lock.sh verify` exit 0 (`lock: verified #326 as kbajpai`). No shared environment, no invariants file, no wiki module.
- Later work, for `/codeo:issue`: a dedicated test-location setting for landed spec tests (for example `suites[].testPaths`), so `spec-tests.sh` stops accepting any path under a suite's trigger globs (F5).

## Outcome

### Round 1 — 2026-12-10

Under review: `implement.md`'s round 1, at `5eb7a32`. Base `origin/main` (merge base `fcae634`).

Graded base: fcae6342ad379903634d0fd168da1131f5cd2196

#### Commands and output

- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0).
- `overlap.sh 326` → nothing printed (exit 0).
- `overlap.sh --outside 326` → `tests/readme.test.sh`, `tests/review-wiki.test.sh` (exit 0). See F6.
- `scope.sh origin/main HEAD` →
  ```
  scope: suite shell needed for unclassified paths:
    .codeo/326/implement.md
    .codeo/326/init.md
    .codeo/326/issue.md
    .codeo/326/plan.md
    changelog.d/326.md
  suite.shell=true
  ```
- `git diff origin/main...HEAD --stat` → `39 files changed, 2436 insertions(+), 54 deletions(-)`.
- Build (`shell`: `true`) → exit 0.
- Test (`shell`: `bash tests/run.sh`, 107 test files) → `all cases passed`, `rc=0`.
- Overlays `qc invariants-extra` and `qc wiki-rules` → exit 3 (none).
- `gh api repos/kbajpai/codeo/issues/326/comments` → a comment of 2026-12-09T21:34:18Z: "Planning decision (/codeo:plan): the release-note role is dropped from this issue. …".
- `config.sh get '.suites[]? | .paths[]?'` → `scripts/** lib/** hooks/** skills/** docs/** tests/** .devcontainer/** .codeo/overlays/** .sbx/**`.
- Independent review (`QC review:`, opus) on `fcae634..5eb7a32`, given the criteria only. Its verdict was "With fixes": 0 critical, 2 important, 6 minor. It ran spec-tests, agy-roles, review-docs, inventory, init-skill, implement-skill, agy-cue, dossier-check, review-wiki, agy-fixtures and readme, and all passed.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| Each role runs only on its name; a test shows no agy call without the request | met | `tests/agy-roles.test.sh`: `no_script_hook_or_lib_runs_a_role`, `only_init_and_implement_call_the_roles`, `no_config_key_turns_a_role_on`, `manifests_never_call_agy`, `a_run_is_the_only_call`; `tests/agy-cue.test.sh` (the cue paragraphs) |
| Each role's `review.sh manifest` lists what would be sent, before any call | met | `review.test.sh`: `map_manifest_always_lists_a_repository_copy`, `map_manifest_lists_each_extra_repository`, `tests_never_sends_a_repository_copy`; `agy-roles` `manifests_never_call_agy`; manifest before run in init step 10a and implement step 4a, pinned in `init-skill`/`implement-skill`. The words told to the engineer for `tests` are inaccurate (F3). |
| The context map lands in `init.md` as an editable section marked as agy's; a named second repository gets its map | met | `skills/init/SKILL.md` step 10a (`## Context map`, first line `_agy wrote this on … edit it freely._`), pinned in `init-skill.test.sh`; `dossier_check_accepts_a_context_map_section`; `review.agy.mapRepos` exported to `repos/<name>/` (`map_manifest_lists_each_extra_repository`, `map_extra_repository_has_no_dossiers_or_symlinks`) |
| Blind spec tests: a test shows the agy input holds no implementation file; the tests reach the repository only after the engineer approves the diff; the boundary the role relies on is named in the docs | not met | the input and landing halves are met: `tests_refuses_an_input_inside_the_repository`, `tests_refuses_an_input_inside_another_repository`, `tests_refuses_when_the_repository_cannot_be_determined`, `spec-tests.test.sh`'s stage-leaves-repo-untouched and land cases. The docs half fails, because `docs/review-engine.md:111` and rule implement-12 claim a blindness nothing enforces (F1). |
| Release notes: a draft for a closed issue, never writing `CHANGELOG.md`; if dropped, the decision is recorded in the issue | met | dropped at plan Q5; issue comment 2026-12-09T21:34:18Z; `changelog.d/326.md` and `docs/review-engine.md` Deferred work |
| Each agy failure cause produces its named message without failing the calling skill, tested with agy stubbed | met | `review.test.sh` `new_points_name_the_six_failures` (exits 10-15 for `map` and `tests`); "Init goes on to step 11" and step 4a's go-on paths, pinned in `init-skill`/`implement-skill` |
| `docs/skills.md`, `docs/review-engine.md` and `docs/skills-inventory.md` describe the roles; the documentation and inventory tests pass | met | `review-docs.test.sh` `roles`, `skills-doc`, `inventory` within the suite run above (all cases passed). The untrue sentences are F1 and F2. |

#### Documentation

The plan names `docs/review-engine.md`, `docs/skills.md`, `docs/dossier.md`, `docs/configuration.md`, `docs/skills-inventory.md` and `changelog.d/326.md`. All of them are touched, and they describe the two roles, the setting and the dossier section. The diagram in "Roles beyond review" matches the skills' order (manifest, yes, run, stage, approve, land). Four statements are untrue: `review-engine.md:111` (F1), `review-engine.md:214` (F2), `review-engine.md:76`/`:111` calling `conventions.md`'s list "the names of existing test files" (F4), and `:113` presenting `spec-tests.sh` as enforcing "the repository's rules for a landed file" (F4).

#### Findings

- **F1 — blocking — `/codeo:implement`'s.** The docs and a rule claim blindness that only the input has.
  - Where: `docs/review-engine.md:111` says "agy never sees the implementation". Rule implement-12 (`skills/implement/SKILL.md` step 4a, `docs/skills-inventory.md`) says "agy sees … never an implementation file".
  - Contradiction: the same page's Limits (`:214`) record that agy runs as the same user and can read whatever that user can. On a send-back round of `/codeo:implement` the implementation is in the checkout.
  - Required change: say that codeo hands agy no implementation file. In "What the roles rely on" (`:113`), add that agy can still read the checkout, and that true blindness waits for the read-only boundary (#342).
  - Cause: the plan's Global Constraint reads "Blind means mechanical … refuse any input inside the repository". The code meets it. The wording overstates it.
- **F2 — blocking — `/codeo:implement`'s.** `docs/review-engine.md:214` says "codeo asks agy only to review", which `agy map` and `agy tests` contradict. Line `:133` already carries the exception for the two roles, and `:214` needs it too.
- **F3 — blocking — `/codeo:implement`'s.** Before the send, step 4a tells the engineer "no repository file goes" (`skills/implement/SKILL.md:170`). In fact `approved-plan.md` is a copy of a committed file, and `conventions.md` lists repository file names. A consent statement about what leaves the machine must be accurate. Required change: say that no file from the checkout is handed over, that the plan is sent as a copy, and that `conventions.md` holds file names.
- **F4 — blocking — `/codeo:implement`'s.** The docs call the landing paths test locations, but they are the suites' trigger globs.
  - The guard: `spec-tests.sh` accepts any new path matched by a suite's `paths`. Here those include `scripts/**`, `skills/**`, `hooks/**` and `docs/**` (config above). An agy answer could therefore stage, and with a yes land, a new `skills/x/SKILL.md` or a hook. `conventions.md` lists every tracked file under those globs.
  - Untrue statements: the docs call `conventions.md`'s list "the names of existing test files" (`docs/review-engine.md:76`, `:111`) and present `spec-tests.sh` as enforcing "the repository's rules for a landed file" (`:113`).
  - Required change: say what the check is (new, relative, outside `.git`/`.codeo`, and under a suite's trigger globs). Say that the engineer's reading of every path in the diff is the guard on where a test lands, and describe `conventions.md`'s list as it is.
  - Cause: the plan chose "matched by a configured suite's `paths`". The code does what the plan says, and only the descriptions are wrong. The design question is F5.
- **F5 — non-blocking — `/codeo:plan`'s.** Landed spec tests have no location setting of their own. `suites[].paths` means "files that make this suite run", not "where tests live", so the location guard in `spec-tests.sh` is weak in any project whose suites watch source directories. A separate key would close it. That is new configuration beyond this plan. It is recorded under `## Notes` as later work for `/codeo:issue`, and does not block, because nothing lands without the engineer's yes to the diff.
- **F6 — non-blocking — `/codeo:plan`'s.** The branch changed two files outside its footprint: `tests/readme.test.sh` (its `known_keys` list needs `review.agy.mapRepos`) and `tests/review-wiki.test.sh` (it pins the usage and unknown-point wording `review.sh` changed). The work needs both files, and the plan's footprint left them out. `implement.md`'s outcome records the first one. This is round 1, so it is not blocking.
- **F7 — non-blocking — `/codeo:implement`'s.** Step 4a handles a refusal from `land` but not one from `stage`. `stage` refuses the whole answer on the first bad path, which is likely when agy picks a path no glob matches. The step records no Notes line and offers no retry (`skills/implement/SKILL.md` step 4a).
- **F8 — non-blocking — `/codeo:implement`'s.** On a resume, init asks whether to replace an existing `## Context map` only after agy has run, so the whole tree is sent before the engineer can keep the old map (`skills/init/SKILL.md` step 10a). Asking at the manifest avoids the send.
- **F9 — non-blocking — `/codeo:implement`'s.** In `scripts/review.sh` `run()`, the spec-test guard runs `real=$(realpath -- "$f")` under `set -e`. Without `realpath` it exits 127 with no `codeo:` line, outside the documented exits.
- **F10 — non-blocking — `/codeo:implement`'s.** Landed spec tests are still untracked when step 5's deploy-hook clean-tree check runs. That check applies only with `$ENV_RESOURCE` set and landed agy tests. This project has none. `implement.md`'s outcome records it as parked.
- **F11 — non-blocking — `/codeo:implement`'s.** Minors that `implement.md`'s outcome deferred and this pass did not re-open:
  - the signal window after `ln` in `land`;
  - umask 002 is untested;
  - no direct test hands a hostile `paths.txt` to `land`;
  - the `jq IN(<paths>)` quoting in step 4a;
  - `valid_tests` does not check path shape;
  - `GIT_DIR` in the environment;
  - a `mapRepos` entry equal to the main checkout at init;
  - the `sed -n 34p` pin.

The review set aside, with reasons:
- sending `approved-plan.md` at all, since the issue asks for tests "from `issue.md` and `plan.md`";
- the glob `*` crossing `/`, which is documented;
- the manifest showing counts rather than names for repository copies, which is the established design;
- a bad `mapRepos` failing every point, which matches a bad `repoContext`;
- hard links and SIGKILL temp files, which fail safely;
- a git-ignored landed path;
- a `mapRepos` entry that is another worktree;
- the dropped release notes;
- the out-of-scope items.

The review graded prose criteria by text, which is this repository's convention, and so does this pass.

No issue was filed this pass. F5 is recorded under `## Notes`.

F1-F4 are wording in pages and skill text that the plan named, and the code does what the plan says. Each fix is a sentence or two in `docs/review-engine.md`, `skills/implement/SKILL.md` and `docs/skills-inventory.md`, with the matching pins in `tests/review-docs.test.sh` and the inventory sums. F7 and F8 are cheap to take in the same round.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-10 — round 1: build and suite pass; 4 blocking wording findings (F1-F4); back to /codeo:implement · cost: codeo 1.1.0 · 8m · opus-5-5 421k in + 4.9M cached / 27k out
