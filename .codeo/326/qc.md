# Issue #326 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/326 |
| Branch | `feat/326-widen-agy-beyond-review-context` |
| Plan | `docs/plans/2026-12-09-agy-context-map-spec-tests-326.md` |
| Updated | 2026-12-10 |

## Where this stands

Round 4 is written below: clear, forward to `/codeo:close`. The build and the whole suite pass, every acceptance criterion is met, round 3's blocking finding (F18) is fixed, and nothing this round found is blocking.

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

### Round 2 — 2026-12-10

Under review: `implement.md`'s round 2, at `21e9cb5`. Base `origin/main` (merge base `fcae634`).

Graded base: fcae6342ad379903634d0fd168da1131f5cd2196

#### Commands and output

- Role check exit 0. `lock.sh verify` → `lock: verified #326 as kbajpai`.
- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0).
- `overlap.sh 326` → nothing printed (exit 0).
- `overlap.sh --outside 326` → `tests/readme.test.sh`, `tests/review-wiki.test.sh` (exit 0). These are the same two files as round 1's F6.
- `scope.sh origin/main HEAD` →
  ```
  scope: suite shell needed for unclassified paths:
    .codeo/326/implement.md
    .codeo/326/init.md
    .codeo/326/issue.md
    .codeo/326/plan.md
    .codeo/326/qc.md
    changelog.d/326.md
  suite.shell=true
  ```
- `git diff origin/main...HEAD --stat` → `40 files changed, 2607 insertions(+), 55 deletions(-)`.
- Build (`shell`: `true`) → exit 0.
- Test (`shell`: `bash tests/run.sh`) → `all cases passed`, `rc=0`.
- Overlays `qc invariants-extra` and `qc wiki-rules` → exit 3 (none).
- Round 1's wording checked by grep over `docs/` and `skills/`: "never sees the implementation", "no repository file goes", "names of existing test files", "rules for a landed file" and a bare "asks agy only to review" no longer appear outside the plan file.
  - `docs/review-engine.md:111` reads "codeo hands agy no implementation file".
  - `:113` reads "The blindness is the input's only: agy can still read the checkout …".
  - `:214` carries "Except for the two roles under [Roles beyond review] …".
  - Step 4a handles a `stage` refusal at `skills/implement/SKILL.md:200-204`.
  - Init step 10a asks before replacing a map at `skills/init/SKILL.md:423`, ahead of the manifest at `:430`.
- Independent review (`QC review:`, opus) on `fcae634..21e9cb5`, given the criteria only. Its verdict was "With fixes": 0 critical, 1 important, 7 minor.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| Each role runs only on its name; a test shows no agy call without the request | met | `tests/agy-roles.test.sh` (`no_script_hook_or_lib_runs_a_role`, `only_init_and_implement_call_the_roles`, `no_config_key_turns_a_role_on`, `manifests_never_call_agy`, `a_run_is_the_only_call`); `tests/agy-cue.test.sh`; whole suite above |
| Each role's `review.sh manifest` lists what would be sent, before any call | met | `review.test.sh` `map_manifest_always_lists_a_repository_copy`, `map_manifest_lists_each_extra_repository`, `tests_never_sends_a_repository_copy`; manifest before run in init step 10a and implement step 4a, pinned in `init-skill`/`implement-skill` |
| The context map lands in `init.md` as an editable section marked as agy's; a named second repository gets its map | met | `skills/init/SKILL.md` step 10a, pinned in `init-skill.test.sh`; `dossier_check_accepts_a_context_map_section`; `map_manifest_lists_each_extra_repository`, `map_extra_repository_has_no_dossiers_or_symlinks` |
| Blind spec tests: no implementation file in the input; tests reach the repository only after the engineer approves; the boundary is named in the docs | not met | the input and landing halves are met (`tests_refuses_an_input_inside_the_repository`, `tests_refuses_an_input_inside_another_repository`, `tests_refuses_when_the_repository_cannot_be_determined`, `spec-tests.test.sh` stage/land). `docs/review-engine.md:113` names the boundary correctly. But the skill's own Non-goal (`skills/implement/SKILL.md:471`) still claims agy's tests cannot "see an implementation file" (F12). |
| Release notes: a draft, never writing `CHANGELOG.md`; if dropped, the decision is recorded in the issue | met | dropped at plan Q5; issue comment 2026-12-09T21:34:18Z (round 1) |
| Each agy failure cause produces its named message without failing the calling skill, tested with agy stubbed | met | `review.test.sh` `new_points_name_the_six_failures`; go-on paths in init step 10a and implement step 4a, pinned |
| `docs/skills.md`, `docs/review-engine.md`, `docs/skills-inventory.md` describe the roles; documentation and inventory tests pass | met | `review-docs.test.sh` `roles`, `skills-doc`, `inventory` within the whole suite above (all cases passed). The loose wording is F14 and F17. |

#### Documentation

The pages round 1 flagged now say what the code does: `docs/review-engine.md:76`, `:111`, `:113`, `:214`, and the implement-12 bullet in `docs/skills-inventory.md:128`, which matches the skill text. Some untrue or loose statements remain:
- the Non-goal in `skills/implement/SKILL.md` (F12);
- `docs/configuration.md`'s "this repository itself" guarantee at init (F13);
- "agy writes" in `docs/skills.md:73` and `:148` (F14);
- the `effort` setting left out at `docs/review-engine.md:109` (F17).

#### Findings

Round 1's findings:
- F1 (blocking in round 1) — fixed by 176b06c.
- F2 (blocking in round 1) — fixed by 176b06c.
- F3 (blocking in round 1) — fixed by 176b06c. The new sentence reads awkwardly; see F15.
- F4 (blocking in round 1) — fixed by 176b06c.
- F7 and F8 — fixed by 176b06c and 1dafc87.
- F5 stays later work. It is under `## Notes`.
- F6, F9, F10 and F11 stand as round 1 recorded them, and are non-blocking.

New this round:

- **F12 — blocking — `/codeo:implement`'s.** `skills/implement/SKILL.md:471-472`, a Non-goal added in 31b40d1, reads "Doesn't let agy's tests reach the repository unseen, or see an implementation file". This is the same overstatement as F1. codeo controls only agy's input, agy runs as the same user and can read the checkout, and `docs/review-engine.md:113` says so. The skill text is what the model follows, so it should match the docs. Required change: say that the skill never hands agy an implementation file. Round 1's grep missed this line because it is worded differently.
- **F13 — non-blocking — `/codeo:implement`'s.** `docs/configuration.md:100` says a `mapRepos` entry that is "this repository itself" exits 1. At `/codeo:init`, `review.sh` runs from a scratch worktree, so `repo_top` is that worktree. An absolute entry naming the main checkout is a different work tree and passes, and its `HEAD` tree is sent under `repos/<name>`. This is round 1's F11 "a `mapRepos` entry equal to the main checkout at init". The page's guarantee does not hold there: either the check compares git common dirs, or the page says so.
- **F14 — non-blocking — `/codeo:implement`'s.** `docs/skills.md:73` ("agy writes a context map") and `:148` ("agy writes blind tests from the spec") say agy writes. In fact codeo writes agy's answer, and the bullets that follow say so. Read "agy drafts" or "agy answers with".
- **F15 — non-blocking — `/codeo:implement`'s.** `skills/implement/SKILL.md:171` tells the engineer that "no file from the checkout goes", then says in parentheses that the plan goes as a copy. The copy is disclosed, so the consent is informed, but the sentence contradicts itself. Something like "nothing else from the checkout goes" would read true.
- **F16 — non-blocking — `/codeo:implement`'s.** `lib/review/prompt-tests.txt:1`, new in this change, tells agy that input/ holds "the acceptance criteria and conventions.md" and does not mention `approved-plan.md`, which is the third file sent. Its "the implementation does not exist yet or must not be consulted" is accurate. Relatedly, `docs/review-engine.md:111` reasons that no implementation file means the tests express the spec. A plan from `superpowers:writing-plans` can carry code, so the page could say the plan's text reaches agy whole.
- **F17 — non-blocking — `/codeo:implement`'s.** Two descriptions leave something out:
  - `docs/review-engine.md:109` lists the branch-config settings the map reads (`command`, `model`, `timeout`, `mapRepos`) and leaves out `effort`, which is read the same way;
  - the `run` usage comment at the head of `scripts/review.sh` does not mention the `mapRepos` copies the map point sends.

The review set aside, with reasons:
- the cue criterion, proved by static greps plus stubbed manifest and run calls, because the cue is skill prose;
- the skill's go-on behaviour, which is prose and cannot be run;
- the dropped release notes, which are recorded on the issue;
- exotic `spec-tests.sh` inputs (another repository's `.git` given as the input, `GIT_DIR` set in the environment);
- `git worktree add -B` failing at init when the branch is checked out, which is documented as a map failure;
- `realpath` portability, which predates this change.

No issue was filed this pass.

F12 is a two-line wording fix. F14-F17 are wording too and cheap to take in the same round. F13 is either a one-line check change or a sentence in the docs.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-11

Under review: `implement.md`'s round 3, at `db6743a`. Base `origin/main` (merge base `fcae634`).

Graded base: fcae6342ad379903634d0fd168da1131f5cd2196

#### Commands and output

- Role check exit 0. `lock.sh verify` → `lock: verified #326 as kbajpai`.
- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0).
- `overlap.sh 326` → nothing printed (exit 0).
- `overlap.sh --outside 326` → `tests/readme.test.sh`, `tests/review-wiki.test.sh` (exit 0). These are the same two files as round 1's F6.
- `scope.sh origin/main HEAD` →
  ```
  scope: suite shell needed for unclassified paths:
    .codeo/326/implement.md
    .codeo/326/init.md
    .codeo/326/issue.md
    .codeo/326/plan.md
    .codeo/326/qc.md
    changelog.d/326.md
  suite.shell=true
  ```
- `git diff origin/main...HEAD --stat` → `40 files changed, 2762 insertions(+), 58 deletions(-)`.
- Build (`shell`: `true`) → exit 0.
- Test (`shell`: `bash tests/run.sh`) → `all cases passed`. Nothing else ran alongside it: the reviewer was told to run no tests, because `home-launch.test.sh` counts `sleep` processes machine-wide.
- Overlays `qc invariants-extra` and `qc wiki-rules` → exit 3 (none).
- Independent review (`QC review:`, opus) on `fcae634..db6743a`, given the criteria only. Its verdict was "With fixes": 0 critical, 2 important, 8 minor.
- Checked by reading the code for F18:
  - `lib/identity.sh:41`: `codeo_owner_of_init` takes the owner from the last `^- YYYY-MM-DD — resumed: by <login> after` line anywhere in `init.md`.
  - `scripts/lock.sh:72-75`: `is_parked` counts `resume_re` lines over the whole `init.md`.
  - `scripts/lock.sh:103-116`: `recorded_override` accepts an override line under any `## Notes` heading.
  - `skills/init/SKILL.md:445-454`: step 10a adds the section "followed by the map", with no fence and no escaping.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| Each role runs only on its name; a test shows no agy call without the request | met | `tests/agy-roles.test.sh` (`no_script_hook_or_lib_runs_a_role`, `only_init_and_implement_call_the_roles`, `no_config_key_turns_a_role_on`, `manifests_never_call_agy`, `a_run_is_the_only_call`); `tests/agy-cue.test.sh`; whole suite above |
| Each role's `review.sh manifest` lists what would be sent, before any call | met | `review.test.sh` `map_manifest_always_lists_a_repository_copy`, `map_manifest_lists_each_extra_repository`, `tests_never_sends_a_repository_copy`; manifest before run in init step 10a and implement step 4a, pinned in `init-skill`/`implement-skill` |
| The context map lands in `init.md` as an editable section marked as agy's; a named second repository gets its map | met | `skills/init/SKILL.md` step 10a, pinned in `init-skill.test.sh`; `dossier_check_accepts_a_context_map_section`; `map_manifest_lists_each_extra_repository`. How the map lands is unsafe (F18). |
| Blind spec tests: no implementation file in the input; tests reach the repository only after the engineer approves; the boundary is named in the docs | met | `tests_refuses_an_input_inside_the_repository`, `tests_refuses_an_input_inside_another_repository`, `tests_refuses_when_the_repository_cannot_be_determined`; `spec-tests.test.sh` stage/land; `docs/review-engine.md:113` names the boundary, and the Non-goal (`skills/implement/SKILL.md:471`) says the skill never hands agy an implementation file. The guard's "fails closed" wording overstates (F19). |
| Release notes: a draft, never writing `CHANGELOG.md`; if dropped, the decision is recorded in the issue | met | dropped at plan Q5; issue comment 2026-12-09T21:34:18Z (round 1); the reviewer confirmed nothing writes `CHANGELOG.md` |
| Each agy failure cause produces its named message without failing the calling skill, tested with agy stubbed | met | `review.test.sh` `new_points_name_the_six_failures`; go-on paths in init step 10a and implement step 4a, pinned |
| `docs/skills.md`, `docs/review-engine.md`, `docs/skills-inventory.md` describe the roles; documentation and inventory tests pass | met | `review-docs.test.sh` `roles`, `skills-doc`, `inventory` within the whole suite above (all cases passed). The remaining loose statements are F19 and F20. |

#### Documentation

The pages round 2 flagged now say what the code does:
- `docs/skills.md:73` and `:148` say agy answers and codeo writes.
- `docs/review-engine.md:111` says the plan is sent whole.
- `docs/review-engine.md:109` lists `effort`.
- `docs/configuration.md` describes the work-tree check.

Remaining untrue statements:
- `docs/review-engine.md`, `docs/dossier.md:227` and rule init-14 call the map "data, not instructions". The lock and owner scripts can act on its lines (F18).
- "fails closed when it cannot tell" claims more than the tests guard does (F19).
- `docs/skills.md:246` and init step 10a's settings paragraph leave out `effort` (F20).

#### Findings

Earlier rounds:
- F12 (blocking in round 2) — fixed by dfa5ab5.
- F13-F17 — fixed by 3b72705, fb6c4c1, 3704bec, 21f752d and 77e4aef.
- F1-F4 (blocking in round 1) stay fixed.
- F5 stays later work (`## Notes`).
- F6, F9, F10 and F11 stand as round 1 recorded them, and are non-blocking.

New this round:

- **F18 — blocking — `/codeo:implement`'s.** The context map is written into `init.md` verbatim, and scripts read `init.md` line by line without regard to sections.
  - What it touches:
    - `codeo_owner_of_init` (`lib/identity.sh:41`) takes the workflow's owner from the last `- <date> — resumed: by <login> after …` line anywhere in the file.
    - `is_parked` (`scripts/lock.sh:72-75`) and `scripts/claim.sh:152` count resume lines over the whole file.
    - `recorded_override` (`scripts/lock.sh:103-116`) accepts an override line under any `## Notes` heading, so a `## Notes` heading inside the map counts.
  - How it happens: up to 30000 characters of model text land there (`skills/init/SKILL.md` step 10a, "followed by the map"). Ordinary map text can quote such a line. `docs/dossier.md` documents the resume line, so a map of this repository may reproduce it, and so can prompt-injected text in a `mapRepos` repository. Step 11 then takes the lock from that pushed `init.md`. Map text could change who owns the workflow, whether it reads as parked, or whether an override counts as recorded.
  - Why it blocks: rule init-14 and the docs say the map is data and never acted on, and the code does not make that true.
  - Required change: land the map so no line of it can match a dossier pattern. For example, put it in a fenced block whose lines cannot start a heading or a `- <date> —` line, or neutralise headings and such lines before writing, or keep it in a file of its own. Add a test that writes a map holding a resume line, a `## Notes` heading and an override line, and shows `codeo_owner_of_init`, `is_parked` and `recorded_override` are unaffected.
  - Whose it is: the plan's Task 4 says only "followed by the map", and its constraints say the map is data. Fencing it stays within the plan's section shape, so this is the implementation's to make true. No re-plan is needed.
- **F19 — non-blocking — `/codeo:implement`'s.** The tests guard fails open on git errors.
  - `scripts/review.sh:457` refuses a spec-test input only when `git -C <dir> rev-parse --show-toplevel` succeeds. Any other failure counts as "outside every work tree": a `safe.directory` refusal, a path inside another repository's `.git` directory, or `GIT_CEILING_DIRECTORIES`.
  - The check against this repository's own root (`:451-453`) still holds, so an input inside this checkout is refused either way.
  - `docs/review-engine.md` says the helper "fails closed when it cannot tell", which holds only for an unknown repository root.
  - Fix: distinguish "not a git repository" from other errors, or narrow the sentence.
- **F20 — non-blocking — `/codeo:implement`'s.** Reviewer minors:
  - `scripts/review.sh:510-512`: a `mapRepos` entry that is a subdirectory of this repository is refused, but the message says "is another work tree of this repository". The re-review saw this too.
  - `:499`: if `--git-common-dir` fails while `repo_top` is set, the work-tree check is skipped (fails open).
  - An entry that is a regular file reports "no such directory".
  - The `<name>.tar` and `<name>.list` temp names sit beside the per-repo directories, so entries named `a` and `a.list` collide.
  - `valid_tests` accepts an empty `content` that `stage` then refuses for the whole answer.
  - `spec-tests.sh`'s "no suite with paths is configured" refusal is likely unreachable, because an empty config read succeeds.
  - `docs/review-engine.md`'s manifest section names only `repoContext` as the trigger for the yes, though the tests role always asks.
  - `docs/skills.md:246` and init step 10a's settings paragraph leave out `effort`.

The review set aside, with reasons:
- whether the tests pass, since it was told to run none (the suite run above settles it);
- a real agy's plan mode and how it follows the prompts;
- how the skill prose behaves when run;
- `GIT_DIR` or `GIT_WORK_TREE` exported in the caller's environment;
- the inventory sums (settled by the inventory test in the suite run above).

No issue was filed this pass.

F18 is the one thing between this change and a pull request. It is a fence or escape in step 10a plus a test of the three readers. F19 and F20 are cheap to take in the same round.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-11

Under review: `implement.md`'s round 4, at `76f069c`. Base `origin/main` (merge base `fcae634`).

Graded base: fcae6342ad379903634d0fd168da1131f5cd2196

#### Commands and output

- Role check exit 0. `lock.sh verify` → `lock: verified #326 as kbajpai`.
- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0).
- `overlap.sh 326` → nothing printed (exit 0).
- `overlap.sh --outside 326` → `scripts/lock.sh`, `tests/context-map-inert.test.sh`, `tests/readme.test.sh`, `tests/review-wiki.test.sh` (exit 0). See F21.
- `grep '^### Round' .codeo/326/plan.md` → nothing: the plan has one round, so a file outside the footprint is not blocking by rule.
- `scope.sh origin/main HEAD` →
  ```
  scope: suite shell needed for unclassified paths:
    .codeo/326/implement.md
    .codeo/326/init.md
    .codeo/326/issue.md
    .codeo/326/plan.md
    .codeo/326/qc.md
    changelog.d/326.md
  suite.shell=true
  ```
- `git diff origin/main...HEAD --stat` → `42 files changed, 3097 insertions(+), 63 deletions(-)`.
- Build (`shell`: `true`) → exit 0.
- Test (`shell`: `bash tests/run.sh`) → `all cases passed`. Nothing else ran alongside it: the reviewer was told to run no tests.
- Overlays `qc invariants-extra` and `qc wiki-rules` → exit 3 (none).
- Independent review (`QC review:`, opus) on `fcae634..76f069c`, given the criteria only. Its verdict was "With fixes": 0 critical, 0 important, 4 minor. It checked every reader of `init.md` in `scripts/`, `lib/`, `hooks/` and `.devcontainer/scripts/`, and found that each anchors at column 0 or reads only a section the map is not in, so an indented map cannot be read as a resume line, park heading, override, header row, fence or heading.

#### Criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| Each role runs only on its name; a test shows no agy call without the request | met | `tests/agy-roles.test.sh` (`no_script_hook_or_lib_runs_a_role`, `only_init_and_implement_call_the_roles`, `no_config_key_turns_a_role_on`, `manifests_never_call_agy`, `a_run_is_the_only_call`); `tests/agy-cue.test.sh`; whole suite above |
| Each role's `review.sh manifest` lists what would be sent, before any call | met | `review.test.sh` `map_manifest_always_lists_a_repository_copy`, `map_manifest_lists_each_extra_repository`, `tests_never_sends_a_repository_copy`; manifest before run in init step 10a and implement step 4a, pinned in `init-skill`/`implement-skill` |
| The context map lands in `init.md` as an editable section marked as agy's; a named second repository gets its map | met | `skills/init/SKILL.md` step 10a (first line `_agy wrote this on …_`, then the map indented four spaces), pinned in `init-skill.test.sh`; `tests/context-map-inert.test.sh` (a hostile map, indented, leaves owner, park, override, `find_issue` and `dossier-check` unchanged; un-indented, it does not); `dossier_check_accepts_a_context_map_section`; `map_manifest_lists_each_extra_repository` |
| Blind spec tests: no implementation file in the input; tests reach the repository only after the engineer approves; the boundary is named in the docs | met | `tests_refuses_an_input_inside_the_repository`, `tests_refuses_an_input_inside_another_repository`, `tests_refuses_when_the_repository_cannot_be_determined`, `tests_refuses_an_input_git_cannot_place`; `spec-tests.test.sh` stage/land; `docs/review-engine.md:113` names the boundary |
| Release notes: a draft, never writing `CHANGELOG.md`; if dropped, the decision is recorded in the issue | met | dropped at plan Q5; issue comment 2026-12-09T21:34:18Z (round 1); nothing in the diff writes `CHANGELOG.md` |
| Each agy failure cause produces its named message without failing the calling skill, tested with agy stubbed | met | `review.test.sh` `new_points_name_the_six_failures`; go-on paths in init step 10a and implement step 4a, pinned |
| `docs/skills.md`, `docs/review-engine.md`, `docs/skills-inventory.md` describe the roles; documentation and inventory tests pass | met | `review-docs.test.sh` `roles`, `skills-doc`, `inventory` within the whole suite above (all cases passed) |

#### Documentation

The pages the plan named say what the code does, including round 3's points:
- `docs/dossier.md` and `docs/review-engine.md` say the map is indented and why;
- rule init-14 in `docs/skills-inventory.md` matches the skill text;
- `docs/review-engine.md` says the tests guard fails closed, and the code now does;
- `effort` is listed in `docs/skills.md`.

The remaining loose statements are minor: `scripts/spec-tests.sh`'s header comment and the wording for a relative `mapRepos` entry (F22). No page talks about the issue instead of the system.

#### Findings

Earlier rounds:
- F18 (blocking in round 3) — fixed by 7abafa4, b553ca3, b959ee0 and the follow-up to `find_issue`'s pattern.
- F19 and F20 — fixed by 853fff9, f22a527 and 2e48722, except the two F20 items round 4 of `implement.md` did not take: the temp-name collision and the unreachable "no suite with paths" refusal.
- F12 (blocking in round 2) and F1-F4 (blocking in round 1) stay fixed.
- F5 stays later work (`## Notes`).
- F6, F9, F10 and F11 stand as round 1 recorded them, and are non-blocking.

New this round:

- **F21 — non-blocking — `/codeo:plan`'s.** Two more files are outside the plan's footprint: `scripts/lock.sh` (`find_issue` anchored to the column-0 Branch row, which F18 needed) and `tests/context-map-inert.test.sh` (new, F18's test). Together with round 1's F6 that makes four. The work needed each one, and the footprint, which is what other workflows were told this one would touch, left them out. The plan has one round, so this is not blocking by rule, but `/codeo:close` should say so in the pull request. `overlap.sh 326` reports no other workflow touching them.
- **F22 — non-blocking — `/codeo:implement`'s.** Reviewer minors:
  - `scripts/spec-tests.sh:16`'s header says no part may start with `-`; the code refuses only a leading `-` on the whole path. It also says "does not begin with .git/ or .codeo/" where the code refuses such a part at any depth. The comment is wrong both ways; the code is safe, since every use passes `--` or an absolute path.
  - `docs/configuration.md` (the `review.agy.mapRepos` row) and `docs/review-engine.md` ("The map.") read as if only a relative entry is dropped. In fact the whole map is not run.
  - `skills/init/SKILL.md` step 10a does not say what to do when the push of its dossier commit fails, which would leave step 11 to take the lock over an unpushed commit.
  - `scripts/lock.sh` `find_issue` escapes `/`, which GNU grep 3.8 and later warns about on a stderr the script discards.

The review set aside, with reasons:
- whether the suites pass, since it was told to run none (the suite run above settles it);
- how the skill prose behaves when run;
- the release-note decision on GitHub, which round 1 read from the issue;
- real agy's behaviour;
- unrealistic `mapRepos` entries (`/`, `@`).

No issue was filed this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-10 — round 1: build and suite pass; 4 blocking wording findings (F1-F4); back to /codeo:implement · cost: codeo 1.1.0 · 8m · opus-5-5 421k in + 4.9M cached / 27k out
- 2026-12-10 — round 2: build and suite pass; round 1 blockers fixed; 1 new blocking finding (F12, Non-goal overstates blindness); back to /codeo:implement · cost: codeo 1.1.0 · 7m · opus-5-5 227k in + 2.7M cached / 15k out
- 2026-12-11 — round 3: build and suite pass; round 2 findings fixed; 1 new blocking finding (F18, unfenced context map can change owner/park/override state); back to /codeo:implement · cost: codeo 1.1.0 · 13m · opus-5-5 308k in + 2.7M cached / 27k out
- 2026-12-11 — round 4: build and suite pass; all criteria met; round 3 blocker fixed; no blocking findings; clear, forward to /codeo:close · cost: codeo 1.1.0 · 8m · opus-5-5 416k in + 4M cached / 30k out
