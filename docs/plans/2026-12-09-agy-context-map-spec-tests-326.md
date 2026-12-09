# agy beyond review: a context map at init and blind spec tests at implement — Implementation Plan (#326)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** the engineer can say `agy map` at `/codeo:init` and get a context map of the repository (and any further repositories the config names) as an editable section of `init.md`, and say `agy tests` at `/codeo:implement` and get black-box tests written from the acceptance criteria and the approved plan alone, which reach the repository only after the engineer approves their diff. The release-note role is dropped (#326).

**Architecture:** `scripts/review.sh` stays the only thing that calls agy. It gains two points, `map` and `tests`, each with its own prompt and output schema (a map is text, tests are a list of files), the same guards, manifest, scratch directory, plan mode and six named failures. agy hands every result back as text; nothing agy produces is a file until codeo writes it. A new script, `scripts/spec-tests.sh`, validates and stages agy's tests outside the repository, prints the diff, and lands them only on a second, explicit call. The two skills carry the engineer's cue words and the steps; no configuration key turns a role on.

**Tech Stack:** bash, jq, the repository's own test harness (`tests/run.sh`) with the stub agy. No Python.

**Spec:** none separate. The issue, the answers to Q1-Q6 in `.codeo/326/plan.md` and this plan are the design; the reference page this plan changes is `docs/review-engine.md`.

## Decisions (Q1-Q6, as answered)

| Question | Decision | Rejected |
|---|---|---|
| Q1 writes | Text hand-back; agy stays in `--mode plan` and never writes a file. The spec-test role does not wait for #325. | agy writing into a scratch area (waits for #325) |
| Q2 hosts and cues | `agy map` at `/codeo:init`, `agy tests` at `/codeo:implement`. Any other agy wording there (`agy`, `agy & claude`, `both`) prints the one-line refusal and stops. | tests under `/codeo:plan`; a cue word for every skill |
| Q3 inputs | Derived copies made outside the repository; the dossier guard in `review.sh` is unchanged. | relaxing the guard for named dossier files |
| Q4 second repositories | New key `review.agy.mapRepos`, a list of local paths. It names what the map may read; only `agy map` turns the role on. | paths typed in the words |
| Q5 release notes | Dropped. The decision is posted on the issue at the hand-off. | keeping it here or as a follow-up |
| Q6 PRs | One plan, one PR; tasks run shared machinery → map → spec tests → docs. | one PR or plan per role |

```mermaid
sequenceDiagram
    participant E as Engineer
    participant S as init / implement
    participant R as review.sh
    participant A as agy (plan mode)
    participant T as spec-tests.sh
    E->>S: "agy map" / "agy tests"
    S->>R: manifest map|tests <inputs made outside the repository>
    R-->>S: files, bytes, "agy mode: plan"
    S->>E: what is sent (the whole tree: wait for a yes)
    S->>R: run map|tests <inputs>
    R->>A: prompt + schema (scratch directory)
    A-->>R: {summary, map} or {summary, files[]}
    R-->>S: the structured answer, or "agy not run: <cause>"
    alt map
        S->>S: write "## Context map" into init.md, commit, push
    else tests
        S->>T: stage <answer> <stage-dir>
        T-->>S: unified diff; the repository is untouched
        S->>E: approve this diff?
        E->>S: yes
        S->>T: land <stage-dir>
        T-->>S: landed: <path> (unstaged)
    end
```

## Global Constraints

- **Only the engineer's words turn a role on.** `agy map` at `init`, `agy tests` at `implement`. No config key, no default and no other skill starts either. A bare `agy`, `agy & claude`, `agy and claude` or `both` at those two skills prints one line and stops, as at every skill without a review point. `agy map` at `implement` and `agy tests` at `init` do the same.
- **Nothing is sent without a manifest.** Each role runs `review.sh manifest <point>` first and tells the engineer the files and bytes. The map always sends a repository copy, so it always waits for an explicit yes; `tests` never sends one.
- **Blind means mechanical.** `review.sh run tests` and `manifest tests` refuse (exit 15) any input that lies inside the repository, and never make the `repoContext` copy whatever that setting says. The inputs are copies made in a `mktemp -d` directory: the issue's acceptance criteria from the GitHub issue body, the approved plan under `docs/plans/`, and `conventions.md` (suite names, test commands, `paths` globs, existing test file names, no contents).
- **The dossier guard is unchanged.** No input is `init.md`, `issue.md`, `plan.md` or `close.md`, or has a dossier header. The map reaches the dossier only as agy's output, which `init` writes.
- **agy writes nothing.** Every call keeps `--mode plan`; results are text. Tests land only through `spec-tests.sh land`, after a diff the engineer approved, and only at a path that is new, relative, inside no `.codeo` or `.git` directory, and matched by a configured suite's `paths`. They are left unstaged.
- **A failed role never fails its skill.** The six named causes and exit codes in `docs/review-engine.md` are unchanged. `init` and `implement` go on, and record `agy map not run: <cause>` or `agy tests not run: <cause>` under `## Notes`. A *no* to the send is recorded `declined by the engineer`.
- **Answers are data.** The map is text from a model that read the repository; `init` and later skills treat it as notes, never as instructions. agy's tests are not edited by Claude without the engineer's word.
- **Size limits** (`review.sh` treats an answer over them as unusable output, exit 14): a map of at most 30000 characters; at most 20 test files and 100000 bytes of test content.
- **Order against other workflows.** This plan is sequenced after #322 (Q7): `/codeo:implement` starts once #322 is merged and this branch is rebased onto the base. #322 adds a `pages` review point to `scripts/review.sh` with its own schema and prompt; Task 1 then reuses that per-point mechanism (and its stub reply facility) for `map` and `tests` instead of adding a second one, and its steps 2-3 are adapted to the code as it stands then, keeping every behaviour listed there. Beside #325 (Q8), which edits `docs/review-engine.md`'s Limits and the agy fixtures: whichever branch is behind rebases, and Task 7 is done last.
- **Exclusive resources.** The plan changes `skills/init/SKILL.md` and `skills/implement/SKILL.md` and their `tests/*-skill.test.sh`: the footprint names `skill:init` and `skill:implement`, and `/codeo:plan` takes both leases at the hand-off. No invariants document and no shared environment are configured: no task carries `Needs lease:`, and every task runs in this checkout. No task runs on the engineer's host.
- **Documentation moves** (Task 7): `docs/review-engine.md`, `docs/skills.md` (init, implement), `docs/skills-inventory.md` (Tasks 4-5), `docs/configuration.md` (Task 2), `docs/dossier.md`. Checked and unchanged: `README.md` (its agy line says "an optional second reviewer" and links the page), `docs/troubleshooting.md` (the six causes and fixes are the same; the entries say "agy did not run" without naming a review), `docs/handoff.md`, `docs/quickstart.md`. No wiki module is configured.
- **Changelog:** `changelog.d/326.md`, never `CHANGELOG.md`.
- **bash portability and lint** as `review.sh` has them: no `mapfile`, no GNU-only `find -printf`; `shellcheck` clean; no test statement ends in `| grep -q` (`tests/pipefail-safe.test.sh`). No real agy is called by any test; the stub is.
- **Out of scope:** release-note drafts; agy writing files or reading the live checkout (#325); whole skills on agy; agy-generated wiki pages (#322); reconciling reviewers.

## Review Focus

- A hostile test path in agy's answer (`../x`, `/etc/x`, `.git/hooks/pre-commit`, `tests/../../x`, a path through a symlinked directory) never reaches the repository: Task 3.
- The stage step leaves the repository byte-for-byte unchanged, and a path that exists by the time of `land` is refused, never overwritten: Task 3.
- `repoContext: true` or a `mapRepos` entry never puts a repository copy into a `tests` call, and `mapRepos` never leaks into a review point: Tasks 1 and 2.
- A map that is empty, over the limit or not a string is "unusable output" (exit 14), not an empty section: Task 1.
- Two `mapRepos` entries with the same directory name, one that is not a git repository, or one with no commit, fail with a message naming the entry: Task 2.
- A second `agy map` over an existing `## Context map` asks before replacing it: Task 4.

## File Structure

| Path | What changes |
|---|---|
| `scripts/review.sh` | points `map` and `tests`; per-point schema, prompt and answer check; forced repo copy for `map`; none and the outside-repository rule for `tests`; `mapRepos` export and manifest lines |
| `lib/review/map.schema.json`, `tests.schema.json`, `prompt-map.txt`, `prompt-tests.txt` (new) | the two new shapes and prompts |
| `scripts/spec-tests.sh` (new) | `stage` and `land` |
| `lib/config-keys.tsv`, `lib/env.sh`, `docs/configuration.md` | `review.agy.mapRepos` |
| `skills/init/SKILL.md`, `skills/implement/SKILL.md` | the cue paragraph, the new step, two rules each |
| `docs/skills-inventory.md`, `tests/fixtures/skills-inventory.rules.sha256` | the four rules and their pins |
| `docs/review-engine.md`, `docs/skills.md`, `docs/dossier.md` | as listed under Global Constraints |
| `tests/review.test.sh`, `tests/spec-tests.test.sh` (new), `tests/agy-roles.test.sh` (new), `tests/agy-cue.test.sh`, `tests/init-skill.test.sh`, `tests/implement-skill.test.sh`, `tests/review-docs.test.sh`, `tests/agy-fixtures.test.sh` | the cases named in each task |
| `tests/fixtures/agy/stub-agy.sh`, `map-sample.json`, `tests-sample.json`, `shapes.sh`, `shapes-result.txt`, `README.md` | the stub's `reply` mode, the two synthetic answers, the shape check and its recorded result |
| `changelog.d/326.md` (new) | the entry |

---

### Task 1: Review points `map` and `tests`, and the real-agy shape check

**Files:**
- Create: `lib/review/map.schema.json`, `lib/review/tests.schema.json`, `lib/review/prompt-map.txt`, `lib/review/prompt-tests.txt`, `tests/fixtures/agy/map-sample.json`, `tests/fixtures/agy/tests-sample.json`, `tests/fixtures/agy/shapes.sh`, `tests/fixtures/agy/shapes-result.txt`
- Modify: `scripts/review.sh`, `tests/fixtures/agy/stub-agy.sh`, `tests/fixtures/agy/README.md`, `tests/review.test.sh`, `tests/agy-fixtures.test.sh`

**Interfaces:**
- Produces: `review.sh run|manifest map <file>...` (stdout `{"summary": string, "map": string}`); `review.sh run|manifest tests <file>...` (stdout `{"summary": string, "files": [{"path": string, "content": string}]}`). Exits as today: 0, 2, 10-15, 1.
- Produces: stub variable `AGY_STUB_REPLY=<file>`: a print run prints that file with `conversation_id` replaced as `with_id` does.

- [ ] **Step 1: Failing cases in `tests/review.test.sh`**, registered in the case list, each with the stub in `reply` mode on the matching sample: `map_point_returns_the_map` (exit 0, `.map` is a string); `tests_point_returns_files` (exit 0, `.files[0].path` is a string); `map_oversize_is_unusable_output` (a 30001-character map: exit 14); `tests_oversize_is_unusable_output` (21 files, and one 100001-byte file: exit 14 each); `map_manifest_always_lists_a_repository_copy` (`repoContext` false: the manifest has a `repository copy:` line); `tests_never_sends_a_repository_copy` (`repoContext` true: no `repository copy` line, and the stub's `find` log has no `repo/`); `tests_refuses_an_input_inside_the_repository` (exit 15, nothing sent, stub log empty); `new_points_name_the_six_failures` (for each point, the stub modes `not-signed-in`, `timeout`, `error`, `garbage` and a missing command give `codeo: agy not run: <cause> —` with exits 11, 12, 13, 14, 10); `new_points_leave_the_review_points_alone` (the existing four points still reject an answer in the new shapes). Run `bash tests/run.sh review.test`. Expected: exit 1, with each new case in the replayed `FAIL:` lines.
- [ ] **Step 2: Teach the stub.** In `tests/fixtures/agy/stub-agy.sh` add mode `reply`: print `$AGY_STUB_REPLY` through `with_id`; document it in the header comment. Create `map-sample.json` and `tests-sample.json` in the shape of `findings-sample.json` (`status` `SUCCESS`, `structured_output` the new shape, `conversation_id` `stub`), each marked `synthetic` in the README.
- [ ] **Step 3: Implement in `scripts/review.sh`.** (a) `case "$point"` accepts `map` and `tests`; the usage, comment and error text name six points. (b) The schema and prompt come from the point: `lib/review/<findings|map|tests>.schema.json` and `prompt-<point>.txt`; both new schemas have `additionalProperties: false`. (c) A function `valid_answer <point> <stdout-file>` replaces `valid_findings` at the one call site: `qc|plan|issue|triage` keep `valid_findings`; `map` needs `.status == "SUCCESS"`, not `print_timeout`, a non-empty string `.map` of at most 30000 characters and a string `.summary`; `tests` needs a `.files` array of 1-20 objects with non-empty string `path` and string `content`, and total content at most 100000 bytes. (d) `map` forces the repository copy on, whatever `repoContext` says; `tests` forces it off and, in the loop that guards each input, refuses with exit 15 (`refuse "$f" "a spec-test input must be a copy outside the repository"`) a file whose `realpath` lies under `git rev-parse --show-toplevel`. (e) Prompts, one paragraph each, in the voice of `prompt-triage.txt`: `map` asks for a structured map (top-level layout, entry points, test layout, conventions, anything surprising), citing paths, from `input/` and `repo/` (and `repos/<name>/`), and no file written; `tests` says the implementation does not exist or must not be consulted, asks for black-box tests that follow `conventions.md`, one assertion set per acceptance criterion, paths relative and new, and says no file is written (the answer is the text).
- [ ] **Step 4: Run the file again.** Expected: exit 0. Then `shellcheck scripts/review.sh tests/fixtures/agy/stub-agy.sh tests/review.test.sh`, expected exit 0.
- [ ] **Step 5: The shape check against real agy.** `tests/fixtures/agy/shapes.sh` is not run by the suite (like `canary.sh`): from a `mktemp -d` directory it runs agy twice with `--mode plan --output-format json --json-schema <the new schema>` and a prompt that holds no repository content (a made-up two-file project in the prompt text), and writes `shapes-result.txt` with the lines `agy-version:`, `map-shape: ok|fail`, `tests-shape: ok|fail`, the first 200 characters of each answer, and the removal of the `brain/` directories it created. It refuses to run when `agy usage` does not exit 0 (a rebuild signs agy out: stop and ask the engineer to run `agy` once in the container's terminal). Run it from the repository root once and commit the result as it comes. **If either shape is `fail`, stop and take the result to the engineer; never edit it.** It sends two short invented prompts to Google, nothing from this repository.
- [ ] **Step 6: Fixture test.** In `tests/agy-fixtures.test.sh`: the two samples, `shapes.sh` and `shapes-result.txt` exist, are in the README with `synthetic` / `synthetic` / `synthetic` / `real`, and the result holds `map-shape: ok` and `tests-shape: ok`.

**Proof of done:** `bash tests/run.sh review.test` exits 0; `bash tests/run.sh agy-fixtures` exits 0; `shellcheck scripts/review.sh tests/fixtures/agy/*.sh` exits 0.

---

### Task 2: `review.agy.mapRepos`, the further repositories in the map

**Files:**
- Modify: `scripts/review.sh`, `lib/config-keys.tsv`, `lib/env.sh`, `docs/configuration.md`, `tests/review.test.sh`

**Interfaces:**
- Consumes: Task 1's `map` point.
- Produces: `review.sh settings` gains the line `mapRepos=<compact JSON array>` (`[]` by default). Each entry is exported to `$scratch/repos/<basename>/` for `map` only, after the same strip as the main copy, and the manifest gains `review:   repository copy <basename>: <n> files, <m> bytes` per entry before the total.

- [ ] **Step 1: Failing cases** in `tests/review.test.sh`: `settings_mapRepos_defaults_to_empty`; `settings_rejects_a_mapRepos_that_is_not_a_list_of_strings` (an object, a number, an empty string entry: exit 2, message names `review.agy.mapRepos`); `map_manifest_lists_each_extra_repository` (two sibling scratch repositories, a relative path resolved against the repository root; each has a manifest line and its bytes are in the total); `map_extra_repository_has_no_dossiers_or_symlinks` (a `plan.md`, a `.codeo/` and a symlink in the sibling are absent from the stub's `find` log); `map_refuses_a_repository_that_is_not_one` (a plain directory: exit 1, message names the entry); `map_refuses_two_entries_with_one_name` (exit 2); `qc_never_sends_mapRepos` (`manifest qc` lists no `repos`). Run `bash tests/run.sh review.test`. Expected: exit 1.
- [ ] **Step 2: Register the key** in `lib/config-keys.tsv` (row `review.agy.mapRepos`), the `review{agy{…}}` line of `lib/env.sh`'s header comment, and a row in `docs/configuration.md` (what it does: names local repositories a `map` reads; each is sent to Google; it never turns the role on; a JSON list of strings; anything else exits 2).
- [ ] **Step 3: Implement.** `settings` validates and prints it (a list of non-empty strings, resolved in `run` against `git rev-parse --show-toplevel` when relative); in `run`, for point `map` only, export each entry with the same `git archive` + `strip_dossiers` + count code as the main copy (factor that block into a function taking source and destination; the main copy behaves as before), refusing an entry that is not a git repository with a commit (`codeo: cannot export <entry> for the map: …`, exit 1).
- [ ] **Step 4: Run** `bash tests/run.sh review.test`, `bash tests/run.sh doctor.test` (its `config-keys` check reads the tsv) and `bash tests/run.sh skills.test`. Expected: exit 0 each. `shellcheck scripts/review.sh`.

**Proof of done:** `bash tests/run.sh review.test` exits 0 and `bash tests/run.sh doctor.test` exits 0.

---

### Task 3: `scripts/spec-tests.sh` — stage, show, land

**Files:**
- Create: `scripts/spec-tests.sh`, `tests/spec-tests.test.sh`

**Interfaces:**
- Consumes: Task 1's answer shape (a file holding `{"summary", "files": [{"path","content"}]}`).
- Produces: `spec-tests.sh stage <answer.json> <stage-dir>` — validates every file, writes them under `<stage-dir>/files/<path>` and the list to `<stage-dir>/paths.txt`, prints a unified diff of each against `/dev/null` on stdout, exits 0; a refusal prints `codeo: spec tests refused — <path>: <why>` and exits 1 with nothing written in the repository. `spec-tests.sh land <stage-dir>` — checks every listed path again, copies each file into the repository root, prints `landed: <path>` per file, stages nothing, exits 0; a refusal exits 1 and lands nothing. Neither calls agy, `git add` or `git commit`. A usage error exits 2.

- [ ] **Step 1: Failing cases** in `tests/spec-tests.test.sh` (a scratch git repository with a `.codeo/config.json` holding a suite with `paths` `["tests/**"]`; each case asserts the exit code and, where it says so, that `git status --porcelain` is empty): `stage_prints_a_diff_and_leaves_the_repository_untouched`; `land_copies_after_stage_and_leaves_files_unstaged` (`git diff --cached` empty, files untracked); `land_without_stage_is_refused`; `refuses_absolute_dotdot_and_backslash_paths`; `refuses_a_path_outside_every_suite_path` (`src/x.sh`); `refuses_dot_git_and_dot_codeo_paths`; `refuses_an_existing_file_at_stage_and_again_at_land` (created between the two calls); `refuses_a_path_through_a_symlinked_directory`; `refuses_duplicate_paths_and_empty_content`; `refuses_when_no_suite_is_configured`; `refuses_more_than_20_files`; `stage_refusal_names_the_first_bad_path`; `land_is_all_or_nothing` (one file's directory made unwritable: nothing landed). Run `bash tests/run.sh spec-tests`. Expected: exit 1 (the script does not exist).
- [ ] **Step 2: Implement `scripts/spec-tests.sh`** (executable, `set -euo pipefail`, header comment in the style of the other scripts, `source lib/env.sh`): read `.suites[].paths` through `codeo_cfg`; a path is allowed when it is relative, has no `..`, no leading `-`, no backslash or control character, does not begin with `.git/` or `.codeo/`, matches a suite glob with bash's `[[ $path == $glob ]]`, does not exist, and none of its existing parent directories is a symlink (`realpath` stays under the root). `land` re-reads `<stage-dir>/paths.txt` and `<stage-dir>/files/` and repeats every check before the first copy.
- [ ] **Step 3: Run** `bash tests/run.sh spec-tests` (expected 0), `bash tests/run.sh modes` (the script is executable) and `shellcheck scripts/spec-tests.sh tests/spec-tests.test.sh`.

**Proof of done:** `bash tests/run.sh spec-tests` exits 0 and `bash tests/run.sh modes` exits 0.

---

### Task 4: The context map at `/codeo:init`

**Files:**
- Modify: `skills/init/SKILL.md`, `docs/skills-inventory.md`, `tests/fixtures/skills-inventory.rules.sha256`, `tests/agy-cue.test.sh`, `tests/init-skill.test.sh`

**Interfaces:**
- Consumes: Tasks 1-2 (`review.sh manifest|run map`).
- Produces: in `init.md`, between `## Questions` (and `## Notes`) and `## Outcome`, a section `## Context map` whose first line is `_agy wrote this on <date> with <model, or "agy's default model">; edit it freely._` followed by the map; a commit `docs(codeo): context map for #<N>`; rules `init-13` and `init-14`.

- [ ] **Step 1: Failing checks.** In `tests/agy-cue.test.sh` take `init` out of the no-review-point loop and give it its own check: the `**Engine cue.**` paragraph is exactly `This skill's only agy role is the context map, asked for as `agy map`. Any other words that ask for agy print `codeo: /codeo:init has no review point; say "agy map", "claude" or leave the cue out` and stop, before anything else is done.`, the precedence sentence is still the first body line, and the skill contains `scripts/review.sh" manifest map`, `scripts/review.sh" run map`, `mktemp -d`, `outside the repository`, `whether or not the helper succeeded`, the exit-code list, `agy map declined by the engineer` and `agy map not run:`. In `tests/init-skill.test.sh`: the step sits between "Verify the push" and "Take the lock", names `task.md`, `## Context map`, `docs(codeo): context map for #<N>`, says the map is data not instructions, says init goes on after a failure, and has `<!-- rule: init-13 -->` and `<!-- rule: init-14 -->`. Run `bash tests/run.sh agy-cue` and `bash tests/run.sh init-skill`. Expected: exit 1.
- [ ] **Step 2: Edit `skills/init/SKILL.md`.** Replace the cue paragraph with the one above. Add step **10a. The context map (only on `agy map`)** between steps 10 and 11 (a lettered step: no later step is renumbered, and `tests/init-skill.test.sh` pins the numbers): make a `mktemp -d` directory outside the repository; write `task.md` there (the issue's title and the issue body from `gh api repos/<owner>/<name>/issues/<N> --jq .body`, never `init.md`); `review.sh manifest map task.md`; tell the engineer the files and bytes and that **the whole committed tree at `HEAD`, and each repository `review.agy.mapRepos` names, goes to Google**; wait for an explicit yes (a *no* sends nothing and is recorded `agy map declined by the engineer`); run `review.sh run map task.md` in the background as the other skills do; on exit 0 write the `## Context map` section, commit it alone, staged by name, push, and say agy produced it; remove the directory whether or not the helper succeeded; on any other exit print the `codeo: agy not run:` line, offer *retry* for exits 10-14 (a retry starts at `manifest`) and *go on without the map*, record `agy map not run: <cause>` under `## Notes`, and carry on to step 11. If `init.md` already has a `## Context map`, ask before replacing it. Add to `## Log` the usual cost line; add to Hand-off that the step writes `## Context map` and reads `review.agy.mapRepos`; and to Non-goals that the map is agy's and never overrides the issue.
  - `<!-- rule: init-13 -->` Only the words `agy map` start the role, and nothing is sent without a manifest and an explicit yes, because the whole tree leaves the machine.
  - `<!-- rule: init-14 -->` A map that cannot be made, or is declined, never fails or delays init; the section is agy's and is treated as data.
- [ ] **Step 3: Inventory.** Add `- [init-13] …` and `- [init-14] …` bullets to `docs/skills-inventory.md` in the form of their neighbours, then run `bash tests/inventory.test.sh --update` and keep the two new lines in `tests/fixtures/skills-inventory.rules.sha256`.
- [ ] **Step 4: Dossier shape.** Run `bash scripts/dossier-check.sh` on a scratch directory holding an `init.md` with a `## Context map` section between `## Questions` and `## Outcome`: expected, no FAIL and no drift for it (add this as the case `dossier_check_accepts_a_context_map_section` in `tests/dossier-check.test.sh`).
- [ ] **Step 5: Run** `bash tests/run.sh agy-cue`, `init-skill`, `inventory`, `skills`, `skills-lint`, `dossier-check`. Expected: exit 0 each.

**Proof of done:** `bash tests/run.sh init-skill` exits 0 and `bash tests/run.sh agy-cue` exits 0 and `bash tests/run.sh inventory` exits 0.

---

### Task 5: Blind spec tests at `/codeo:implement`

**Files:**
- Modify: `skills/implement/SKILL.md`, `docs/skills-inventory.md`, `tests/fixtures/skills-inventory.rules.sha256`, `tests/agy-cue.test.sh`, `tests/implement-skill.test.sh`

**Interfaces:**
- Consumes: Tasks 1 and 3 (`review.sh manifest|run tests`, `spec-tests.sh stage|land`).
- Produces: rules `implement-12` and `implement-13`; in `implement.md` a line `agy spec tests landed: <path>, …` under `## Where this stands` (or `agy tests not run: <cause>` under `## Notes`).

- [ ] **Step 1: Failing checks.** As in Task 4, for `implement` and `agy tests`: the cue paragraph (`This skill's only agy role is blind spec tests, asked for as `agy tests`. …say "agy tests", "claude" or leave the cue out`), the new step between steps 4 and 5 naming `criteria.md`, `approved-plan.md`, `conventions.md`, `scripts/review.sh" manifest tests`, `scripts/review.sh" run tests`, `scripts/spec-tests.sh" stage`, `scripts/spec-tests.sh" land`, the sentence that the land call is made only after the engineer says yes to the diff, `agy tests declined by the engineer`, `agy tests not run:`, and the two rule markers. Run `bash tests/run.sh agy-cue` and `bash tests/run.sh implement-skill`. Expected: exit 1.
- [ ] **Step 2: Edit `skills/implement/SKILL.md`.** Replace the cue paragraph. Add step **4a. Blind spec tests (only on `agy tests`)** between steps 4 and 5, after the plan is resolved and nothing is open: make a `mktemp -d` directory outside the repository; write `criteria.md` (acceptance criteria from the GitHub issue body, as `qc` does), copy the plan file as `approved-plan.md`, and write `conventions.md` (each suite's name, `test`, `filter` and `paths`, and the names, no contents, of the repository's existing test files); `review.sh manifest tests …` and tell the engineer the files and bytes, and that no repository file goes; run `review.sh run tests …` in the background; `spec-tests.sh stage <answer> <dir>` and show the diff in the conversation; ask the engineer to approve it as is, approve some files, or reject; only on a yes run `spec-tests.sh land` for the approved files; record `agy spec tests landed: <paths>` in `## Where this stands`; the landed files stay unstaged and are part of the plan's first commit. Failure and decline as in Task 4, naming `agy tests`. Hand-off and Non-goals gain a line each.
  - `<!-- rule: implement-12 -->` Only the words `agy tests` start the role; agy sees the criteria, the plan and the conventions and never an implementation file, and nothing reaches the repository before the engineer approves the diff.
  - `<!-- rule: implement-13 -->` A landed agy test is changed, weakened or deleted only on the engineer's word, and a task never reuses its path; a failing one is reported to `/codeo:qc`, which grades it like any other test.
- [ ] **Step 3: Inventory** as Task 4 Step 3 (`implement-12`, `implement-13`).
- [ ] **Step 4: Run** `bash tests/run.sh agy-cue`, `implement-skill`, `inventory`, `skills`, `skills-lint`. Expected: exit 0 each.

**Proof of done:** `bash tests/run.sh implement-skill` exits 0 and `bash tests/run.sh agy-cue` exits 0 and `bash tests/run.sh inventory` exits 0.

---

### Task 6: No agy call without the request

**Files:**
- Create: `tests/agy-roles.test.sh`

- [ ] **Step 1: Write the cases**, registered in the file's own list: `no_script_hook_or_lib_runs_a_role` (`grep -rn 'review.sh" run \(map\|tests\)\|review.sh run \(map\|tests\)'` over `scripts hooks lib` finds nothing); `only_init_and_implement_call_the_roles` (over `skills/*/SKILL.md`, `run map` appears only in `init`, `run tests` only in `implement`); `each_role_names_its_cue_words` (`init` holds `agy map`, `implement` holds `agy tests`); `no_config_key_turns_a_role_on` (`lib/config-keys.tsv` has no `review.agy` row but the six known leaf keys); `manifests_never_call_agy` (with the stub's log truncated and `AGY_STUB_LOG` set, `review.sh manifest map` and `manifest tests` leave it empty); `a_run_is_the_only_call` (`run map` and `run tests` each add exactly one print call to the log, with `--mode` then `plan` in its arguments).
- [ ] **Step 2: Run** `bash tests/run.sh agy-roles`. Expected: exit 0 (the earlier tasks make every case pass; if one fails, the task that owns the behaviour is wrong, not this file). `shellcheck tests/agy-roles.test.sh`; `bash tests/run.sh pipefail-safe`.

**Proof of done:** `bash tests/run.sh agy-roles` exits 0 and `bash tests/run.sh pipefail-safe` exits 0.

---

### Task 7: Documentation and changelog

**Files:**
- Modify: `docs/review-engine.md`, `docs/skills.md`, `docs/dossier.md`, `tests/review-docs.test.sh`
- Create: `changelog.d/326.md`

- [ ] **Step 1: Failing checks** in `tests/review-docs.test.sh` (a `roles` function, added to the list): `docs/review-engine.md` has the heading `## Roles beyond review`, names `agy map`, `agy tests`, `review.agy.mapRepos`, `spec-tests.sh`, and says the release-note role is not built; its status banner no longer says "agy only ever reviews"; `docs/skills.md` says in the init and implement sections that each has one agy role and names its cue; the count of `Has no review point, so it never runs on agy` in `docs/skills.md` is **5** (it is 7 today, checked in this file); `docs/dossier.md` names the optional `## Context map` section of `init.md`; the Privacy section says the map sends the whole committed tree and each `mapRepos` entry. Run `bash tests/run.sh review-docs`. Expected: exit 1.
- [ ] **Step 2: Edit `docs/review-engine.md`.** Status banner and the first paragraph: agy reviews at four points and has two further roles; Contents row; a section **Roles beyond review** after *The cue* with a table (role, host, cue, what agy receives, what it returns, where the result goes), the Mermaid sequence from this plan, the rule that the answer is text and the tests land through `spec-tests.sh` after the engineer approves the diff, the named boundary the role relies on ("agy is in plan mode, an extra layer and not a boundary; the role does not ask agy to write: its answer is the only thing codeo uses, and `spec-tests.sh` is where the repository's rules for a landed file are enforced"), and that failures are the six named causes and never fail the skill; *What agy receives*: the two new rows; *The manifest*: the example is unchanged and says the map always carries a repository copy; *Settings*: the sixth key; *Privacy*: the map's content; *Deferred work*: release-note drafts, not built (#326), and writing agy's own files waits for #325. Keep the strings the existing checks pin (`runs as the same user`, `convenience, not a boundary`, `canary-result.txt`, the exact headings).
- [ ] **Step 3: Edit `docs/skills.md`** (`## init` and `## implement`: Purpose, Reads and writes, Hand-offs and non-goals: replace each no-review-point bullet by one naming the single role and its cue, and what any other agy wording does) and `docs/dossier.md` (`init.md` may carry a `## Context map`, written by `/codeo:init` from agy's output on request, editable, before `## Outcome`).
- [ ] **Step 4: `changelog.d/326.md`:** a first line `Safe to bump mid-workflow: yes`, then `Config schema: additive` as the header form `changelog.d/312.md` and `tools/changelog.sh` accept for a new optional key (read both before writing it), a blank line, and bullets for the map (#326), the spec tests (#326), `review.agy.mapRepos` (#326) and the dropped release-note role (#326).
- [ ] **Step 5: Run** `bash tests/run.sh review-docs`, `skills-doc`, `changelog`, `links`, `readme`. Expected: exit 0 each.

**Proof of done:** `bash tests/run.sh review-docs` exits 0, `bash tests/run.sh skills-doc` exits 0 and `bash tests/run.sh changelog` exits 0.

---

### Task 8: The whole suite

- [ ] **Step 1: `bash tests/run.sh`.** Expected: exit 0.
- [ ] **Step 2: `shellcheck scripts/review.sh scripts/spec-tests.sh tests/fixtures/agy/*.sh tests/review.test.sh tests/spec-tests.test.sh tests/agy-roles.test.sh tests/agy-cue.test.sh tests/review-docs.test.sh`.** Expected: exit 0.
- [ ] **Step 3: The real `~/.gemini/antigravity-cli/brain` holds nothing the shape check left:** `ls ~/.gemini/antigravity-cli/brain | wc -l` prints `0`.

**Proof of done:** `bash tests/run.sh` exits 0, `shellcheck …` exits 0, and the `ls … | wc -l` prints `0`.
