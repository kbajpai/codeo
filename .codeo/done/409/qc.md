# Issue #409 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/409 |
| Branch | `feat/409-speed-up-split-slowest-monolithic` |
| Updated | 2026-12-13 |

## Where this stands

Round 3 is written: the build and the full suite pass, round 2's blocking finding is fixed, and the independent review found no blocking defect, only four documentation or comment slips and one optional robustness note. The verdict is clear.

## Questions

### Q1 — #408 also edits `CONTRIBUTING.md`: proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh 409` printed

```
408	CONTRIBUTING.md
408	glob:CONTRIBUTING.md
```

#408 (branch `feat/408-shard-ci-test-runs-schedule`, assignee kbajpai, step `implement`, waiting on `/codeo:qc`) adds a paragraph about `--shard`, `--list` and `tests/weights.tsv` to the tests section of `CONTRIBUTING.md` (its hunk at old line 30). This branch adds two paragraphs at old line 44 and one sentence at old line 60. The hunks do not touch the same lines, so git should merge them without a conflict. #408's own footprint already reads `beside #409 — both edit the Tests section of CONTRIBUTING.md, ours as a new paragraph (Q5)`.

A related point that is not an overlap `overlap.sh` reports: #408's new `tests/weights.tsv` names `codeo-command.test.sh 377`, `wiki.test.sh 197` and `release.test.sh 337`. After both merge, those weights describe the old monoliths, and the six `codeo-command*` files and `wiki-fingerprint.test.sh` fall back to the file-size weight. #408's `CONTRIBUTING.md` text calls a stale or missing entry harmless. Whichever branch merges second can refresh the table.

**Options:**

- **(a) Proceed and coordinate** (recommended): this branch goes on as it is. The `CONTRIBUTING.md` hunks are disjoint, and the `tests/weights.tsv` refresh is left to whichever of #408 and #409 merges second.
- **(b) Sequence after #408**: wait for #408 to merge, then sync and re-grade.
- **(c) Re-scope**: drop or move this branch's `CONTRIBUTING.md` text.

**Answer:**
(a) Proceed and coordinate. (The engineer's words, "Proceed and coordinate"; recorded here by the skill.)

## Notes

Step 2 output, this pass:

- `bash scripts/sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0)
- `git merge-base HEAD origin/main` → `56f0b673af3f541a1d3e60d1024fdaaf9c140e5f`
- `bash scripts/overlap.sh 409` → `408	CONTRIBUTING.md` and `408	glob:CONTRIBUTING.md` (exit 0)

## Outcome

### Round 1 — 2026-12-13

Graded base: 56f0b673af3f541a1d3e60d1024fdaaf9c140e5f

Step 2 (after Q1 was answered): `git fetch` then `git rev-parse origin/main` printed `56f0b673af3f541a1d3e60d1024fdaaf9c140e5f`, and `git merge-base --is-ancestor origin/main HEAD` said the branch contains it, so there was nothing to merge (the second `sync-main.sh` call stopped on the answered `qc.md` in the tree, `sync-main: the tree is not clean`; the first one in this round had printed `sync-main: the branch already contains origin/main`). `scope.sh origin/main HEAD` printed `suite.shell=true` (needed for unclassified paths `.codeo/409/*`, `CONTRIBUTING.md`, `changelog.d/409.md`); the `shell` suite is the only one, and no environment is configured.

**Build.** `true` (the `shell` suite's `build`): exit 0.

**Suite.** `bash tests/run.sh`: `all cases passed`, 544s wall (rc 0). Solo, idle machine, each touched file and the three guards the criteria name:

| File | Wall | Last line |
|---|--:|---|
| `tests/release.test.sh` | 96s | `all cases passed` |
| `tests/wiki.test.sh` | 37s | `all cases passed` |
| `tests/wiki-fingerprint.test.sh` | 66s | `all cases passed` |
| `tests/codeo-command.test.sh` | 32s | `all cases passed` |
| `tests/codeo-command-rm.test.sh` | 32s | `all cases passed` |
| `tests/codeo-command-check.test.sh` | 29s | `all cases passed` |
| `tests/codeo-command-go-done-serve.test.sh` | 21s | `all cases passed` |
| `tests/codeo-command-update.test.sh` | 31s | `all cases passed` |
| `tests/codeo-command-update-2.test.sh` | 32s | `all cases passed` |
| `tests/codeo-command-cases.test.sh` | 0s | `all cases passed` |
| `tests/gnu-free.test.sh` | 347s | `all cases passed` |
| `tests/pipefail-safe.test.sh` | 1s | `all cases passed` |
| `tests/sleep-ledger.test.sh` | 1s | `all cases passed` |

**Acceptance criteria**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `codeo-command*` no longer rebuilds the 32-tool `sys/` mirror per case; no file over 90s | met | `tests/fixtures/codeo-command-lib.sh:26-44` builds `cm_sys_shared` once and `cm_sys` is one `cp -a`; six files at 21-32s (table). The copy's idempotence is F1. |
| 2 | `wiki.test.sh` uses a copied template in `new_repo`; at least 2x faster than 138s, cases passing | met — per file | `tests/fixtures/wiki-lib.sh:36-64` copies the template; `wiki.test.sh` 37s (3.7x) and `wiki-fingerprint.test.sh` 66s (2.1x), 103s for both (1.3x of total work). The split was the engineer's decision after the template alone reached about 109s. |
| 3 | `release.test.sh` at least 2x faster than 303s, still verifying preparation, publishing, `SHA256SUMS` and release-PR test survival | met | 96s; the outer run still runs every `publish_*` case; the nested run no longer does (see F2). |
| 4 | Every existing case preserved, no assertion silently dropped, every case isolated | not met | The reviewer's byte-comparison (364 `codeo-command` cases, 146 wiki functions) found no case lost, but F1 shows `t_check_failures_are_1_not_100` no longer tests its `nosha` sub-case. |
| 5 | `bash tests/run.sh` passes locally and in CI; no regression in `gnu-free`, `pipefail-safe`, `sleep-ledger` | not yet checkable — passes locally | Local: `all cases passed` (544s); the three named files pass solo (table). The CI run happens on the pull request. |

**Documentation check.** `CONTRIBUTING.md` and `changelog.d/409.md` describe the split, the library, the guard and the template copies; three sentences overstate (F2, F3). The plan's footprint does not list `tests/wiki-fingerprint.test.sh` and `tests/fixtures/wiki-lib.sh` (`overlap.sh --outside 409` printed exactly those two); both come from the engineer's wiki-split decision, recorded in `implement.md`'s Notes. The plan said the change moves no page under `docs/`; no page under `docs/` names these test files.

**Overlap with #408** (Q1, answered *proceed and coordinate*): the `CONTRIBUTING.md` hunks do not touch the same lines. #408's `tests/weights.tsv` names `codeo-command.test.sh 377`, `wiki.test.sh 197` and `release.test.sh 337`; the new `codeo-command-*` files and `wiki-fingerprint.test.sh` fall back to the file-size weight, which #408's text calls harmless. Whichever of the two merges second refreshes the table.

#### Review

`superpowers:requesting-code-review`'s reviewer, dispatched on opus with a `QC review:` description, handed the five criteria, the diff without dossiers or plan, and a one-line description. Its function-by-function comparison found `codeo-command` bodies identical except `cm_sys`, `new_repo`, `new_wiki`, `plugin_copy` and the bulk `touch`; the six `cases=(` arrays equal the original 364, with no inversions; the template code in `new_release_repo`, `new_repo` and `new_wiki` is safe (never called in a subshell, each copy repoints its own origin, no index-refresh issue); the nested run still ends `all cases passed`.

**Findings** (classified at step 8; the cause of F1 is read from the diff and the pre-change `git show 56f0b67:tests/codeo-command.test.sh`, so no separate debugging run was needed)

- **F1 — blocking — `/codeo:implement`'s.** `tests/fixtures/codeo-command-lib.sh:44`, `cm_sys() { cp -a "$cm_sys_shared" "$cm_dir/sys"; }`. When `$cm_dir/sys` already exists, `cp -a` nests a `sys/sys-shared` and leaves the old `sys/` as it was; the pre-change `cm_sys` re-ran `mkdir -p` and `ln -sf` for every tool, so a tool a case had removed came back at the next `cm_setup` under the same name. Cause: the copy is not idempotent. `t_check_failures_are_1_not_100` (`tests/codeo-command-check.test.sh:137-153`) calls `check_setup` (so `cm_setup "$current"`, one directory) once per pass: the `nocmp` pass removes `sys/cmp` and `bin/cmp`, and the `nosha` pass that follows now runs with `cmp` still missing, so `cmd_update` stops on `command -v cmp` (`.devcontainer/codeo:2635`) before the `sha256sum`/`shasum` check (`:2408`), and the sub-case, which asserts only exit 1 and a `codeo:` line, passes without testing the path it names. The reviewer named a second case, `t_update_skew_line` (`tests/codeo-command-update.test.sh:224-235`): not weakened, because `cm_setup` recreates the `bin/jq` stub, which precedes `sys/jq` on `PATH`. `t_plugin_root_matches_codeo_root_sh` and `t_home_checkout_collision_stops_go_and_sandbox_done` also re-run setup under one name and leave a stray nested `sys/sys-shared`, removing nothing. This is the plan's own constraint (Global Constraints: the mirror is copied per case so a case may remove a tool from its own copy), not honoured on a second setup. Fix: `cm_sys() { rm -rf "$cm_dir/sys"; cp -a "$cm_sys_shared" "$cm_dir/sys"; }`, and one check that a second `cm_setup` under the same name restores a removed tool.
- **F2 — non-blocking — `/codeo:implement`'s.** `CONTRIBUTING.md:67` says the nested run stops before `# ---- publish` "because the outer run already ran the publish cases". The outer run ran them against the unreleased checkout; the nested run existed to run them against a just-prepared release. The engineer approved the trade (plan Q1a). The sentence should say that the publish cases are not re-run on a prepared release and that the release pull request's own CI covers that.
- **F3 — non-blocking — `/codeo:implement`'s.** `CONTRIBUTING.md:49`: `bash tests/run.sh wiki` also runs `tests/wiki-skill.test.sh` (three files), and the two `seed_hook` cases in `tests/release.test.sh` (lines 280 and 355) still build from scratch, so "instead of running `git init`, commit and push per case" overstates.
- **F4 — non-blocking — `/codeo:implement`'s.** `tests/wiki-fingerprint.test.sh:39`: the comment still says "a copy of the whole plugin root"; `plugin_copy` leaves out `docs` and `tests`.
- **F5 — non-blocking — `/codeo:implement`'s.** `tests/wiki-fingerprint.test.sh`, the comment above the first `xargs -0 touch` says the fingerprint reads "names and stat data of ignored paths"; the case appends to ignored files and asserts `fingerprint-check` still exits 0, and `scripts/wiki.sh` (`ignored_dir_files`) hashes only names there.
- **F6 — non-blocking — `/codeo:implement`'s.** `tests/codeo-command-cases.test.sh:79`: `t_every_file_sources_the_library_or_is_whole` checks nothing for a file that does not source the library; rename it, or check that each `expected_files` entry sources the library.
- **F7 — non-blocking — `/codeo:implement`'s.** `tests/pipefail-safe.test.sh` scans `tests/*.test.sh` only, so the roughly 700 lines now in `tests/fixtures/codeo-command-lib.sh` and `tests/fixtures/wiki-lib.sh` are outside its scan (the reviewer ran `hits.awk` over both: clean today); `tests/fixtures/wiki-lib.sh` has no `# shellcheck shell=bash` directive. Out of the change's own scope to fix the guard; recorded so it is a decision, not an accident.

No issue was filed from this pass.

**Routing.** F1 is the blocking one and the code does not do what the plan says (a private mirror per case). F2 to F7 ride in the same send-back as one fix wave, since each further round costs a whole pass.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-13

(after implement.md round 2)

Graded base: 74e02b8c00103326c88561e2f521dffba49da923

Step 2: `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0; `implement.md` round 2 had merged #408's `74e02b8`). `overlap.sh 409` printed nothing (exit 0). `scope.sh origin/main HEAD` printed `suite.shell=true` (needed for unclassified paths `.codeo/409/*`, `CONTRIBUTING.md`, `changelog.d/409.md`). Graded head: `b57adca`. Overlays `qc invariants-extra` and `qc wiki-rules` exited 3 (none); no invariants file, no environment.

**Build.** `true` (the `shell` suite's `build`): exit 0.

**Suite.** `bash tests/run.sh`: `all cases passed`, rc 0, 423s wall. That run cannot see F1: the skipped cases pass by not running. Single files were not re-timed this pass.

**Acceptance criteria**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `codeo-command*` no longer rebuilds the 32-tool `sys/` mirror per case; no file over 90s | not yet checkable — not re-timed this pass | `tests/fixtures/codeo-command-lib.sh` builds `cm_sys_shared` once, and `cm_sys` is `rm -rf` plus one `cp -a` (line 45). Round 1 timed the six files at 21-32s; the round 2 diff does not change their cost beyond one `rm -rf` per setup. |
| 2 | `wiki.test.sh` copies a template in `new_repo`; at least 2x faster than 138s, cases passing | not yet checkable — not re-timed this pass | The template copy is unchanged since round 1 (37s and 66s); the full suite passes. |
| 3 | `release.test.sh` at least 2x faster than 303s, still verifying preparation, publishing, `SHA256SUMS`, release-PR test survival | not met | The plain run still verifies all four, but the BSD-tools run of the same file no longer verifies publishing or `SHA256SUMS` (F1). |
| 4 | Every existing case preserved, no assertion silently dropped, every case isolated | not met | F1: under `tests/gnu-free-release.test.sh`, 24 `publish_*` cases plus `release_docs_name_the_script`, `prepare_without_sed_i_or_gnu_hash`, `publish_checks_sums_with_shasum_only` and `publish_needs_a_hash_tool` no longer run, and the file still prints `all cases passed`. The reviewer's function-by-function comparison found the codeo-command (364 + 1 new) and wiki (129 + 1 new) cases complete; round 1's F1 (`cm_sys`) is fixed. |
| 5 | `bash tests/run.sh` passes locally and in CI; no regression in `gnu-free`, `pipefail-safe`, `sleep-ledger` | not met | Locally `all cases passed` (423s), but `gnu-free` regressed (F1). `pipefail-safe` now scans `tests/fixtures/*-lib.sh` as well; `sleep-ledger` passes in the suite. CI runs on the pull request. |

**Documentation check.**
- `CONTRIBUTING.md` and `changelog.d/409.md` cover the split. Two sentences are untrue (F2, F4).
- `docs/wiki.md` line 84 says `` `tests/wiki.test.sh` proves the detection with a stub agy that, case by case, commits to the repository … ``. That case, `fingerprint_check_names_what_agy_changed`, is now in `tests/wiki-fingerprint.test.sh` (F5).
- The plan said "No page under `docs/` names these three files". That was wrong, because `docs/wiki.md` names `tests/wiki.test.sh` twice. It only matters because the engineer's wiki split (Task 2b) moved one of the two cases the page cites.

**Footprint.** `overlap.sh --outside 409` printed four paths: `tests/fixtures/wiki-lib.sh`, `tests/pipefail-safe.test.sh`, `tests/weights.tsv`, `tests/wiki-fingerprint.test.sh` (F7).

#### Review

`superpowers:requesting-code-review`'s reviewer ran on opus with a `QC review:` description. It was given the five criteria verbatim, the base and head above, and a one-line description. It found:
- `cm_sys` portable and fully resetting;
- the release template keyed on a directory, so it is safe inside `$(...)`;
- `release.sh`'s clean-tree check (`git status --porcelain`) immune to copied index stat data;
- no change under `.devcontainer/`, `scripts/` or `tools/`.

Its verdict, quoted plainly: Ready to merge: With fixes.

**Findings**

- **F1 (blocking in round 1) — fixed by `75439b8`.** `cm_sys` resets `sys/` on a second setup under one name. The new case `t_a_second_setup_under_one_name_restores_a_removed_tool` fails on the old code and passes on the fix (`implement.md` round 2). F2 to F7 of round 1 were fixed by `417e641`; their round-2 counterparts below are new.
- **F1 — blocking — `/codeo:implement`'s.**
  - *Where:* `tests/release.test.sh:613-616`: `if [[ -n ${CODEO_RELEASE_TEST_NESTED:-} ]]; then echo "nested: stopped before publish"; finish_cases; fi`.
  - *Cause (read from the code, no debugging run needed):* `CODEO_RELEASE_TEST_NESTED` meant "skip the nested self-run" (line 598). #408, merged to main and into this branch by `implement.md` round 2, runs `gnu_free_run release CODEO_RELEASE_TEST_NESTED=1` (`tests/gnu-free-release.test.sh:10`) for that purpose. This branch gave the same variable a second meaning: stop before `# ---- publish` (line 618).
  - *Effect:* under BSD-style tools the file now stops at line 613. It skips the 24 `publish_*` cases, the shasum-only publish (`publish_checks_sums_with_shasum_only`, line 954), `publish_needs_a_hash_tool` (966), `prepare_without_sed_i_or_gnu_hash` (938) and `release_docs_name_the_script` (916), and still prints `all cases passed`. That is #365's BSD coverage of `tools/release.sh publish`. `implement.md` round 2 timed the file at 29s against #408's 130 and wrote 29 into `tests/weights.tsv`, so that weight records the lost coverage, not a speed-up.
  - *Whose:* the plan (Q1a) stops only the nested run before publish, so the code does not do what the plan says.
  - *Fix:* gate the early stop on a variable only the nested invocation at line 606 sets, leave `CODEO_RELEASE_TEST_NESTED` meaning what #408's wrapper relies on, then re-time `gnu-free-release` and correct its weight.
- **F2 — non-blocking — `/codeo:implement`'s.** `CONTRIBUTING.md` (the release paragraph) and the comment at `tests/release.test.sh:594-596` call everything after the marker "the publish cases". `release_docs_name_the_script` (916) and `prepare_without_sed_i_or_gnu_hash` (938) also sit there, so the nested run no longer checks them on a prepared release, which plan Q1a did not choose. Either move the two above the marker, with the setup they need, or name them in the text.
- **F3 — non-blocking — `/codeo:implement`'s.** `tests/weights.tsv:1` says weights are seconds "8 files at once on 8 cores". The ten rows this branch wrote are one-file-at-a-time times on an idle machine (`implement.md` round 2 says so). `tests/run.sh`'s greedy deal adds weights into bin loads, so magnitudes count, not only order, and these files are under-weighted next to `doctor.test.sh 209`. Re-measure them under the header's conditions, or say in the table which rows differ.
- **F4 — non-blocking — `/codeo:implement`'s.** `CONTRIBUTING.md` (the host-command paragraph) says "The library builds the system-tool mirror once, and each case's `cm_setup` copies it". The mirror (`system_mirror`) was already built once per file. What the library builds once is `cm_sys_shared`, a directory of tool links built from the mirror, and that is what `cm_setup` copies.
- **F5 — non-blocking — `/codeo:implement`'s.** `docs/wiki.md:84` names `tests/wiki.test.sh` as the file that proves agy-change detection with the stub agy. That case is now in `tests/wiki-fingerprint.test.sh`. The page needs the new file name. The page is outside the plan's footprint and its documentation task, so adding it is also part of F7.
- **F6 — non-blocking — `/codeo:plan`'s.** The plan's documentation line ("No page under `docs/` names these three files") is wrong: `docs/wiki.md` names `tests/wiki.test.sh`. Recorded so a later plan round does not repeat the claim.
- **F7 — non-blocking — `/codeo:plan`'s.** Four changed files are outside the footprint (above), and `docs/wiki.md` would be a fifth. The work needs each of them: the engineer's wiki split, the shard-weight coordination answered in Q1, and round 1's F7. Only a plan round can add them. `plan.md`'s `## Outcome` has no `### Round 2`, so by rule this is not blocking now. It becomes blocking once a later plan round exists.

No issue was filed from this pass.

**Routing.** F1 is blocking, and the code does not do what the plan says. F2 to F5 go back in the same send-back as one fix wave. F6 and F7 are the plan's and do not block on their own: the engineer can take them to `/codeo:plan` once this branch is otherwise clear, or accept the footprint gap at close.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-13

(after implement.md round 3)

Graded base: 74e02b8c00103326c88561e2f521dffba49da923

Step 2: `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0), so there is no `Behind:` line. `overlap.sh 409` printed nothing (exit 0). `scope.sh origin/main HEAD` printed `suite.shell=true` (needed for unclassified paths `.codeo/409/*`, `CONTRIBUTING.md`, `changelog.d/409.md`). Graded head: `17f9387`. Overlays `qc invariants-extra` and `qc wiki-rules` exited 3 (none); no invariants file, no environment.

**Build.** `true` (the `shell` suite's `build`): exit 0.

**Suite.** `bash tests/run.sh`: `all cases passed`, rc 0, 428s wall. Each touched file solo, on an idle machine, after the suite:

| File | Wall | Last line |
|---|--:|---|
| `tests/release.test.sh` | 100s | `all cases passed` |
| `tests/gnu-free-release.test.sh` | 79s | `all cases passed` |
| `tests/wiki.test.sh` | 38s | `all cases passed` |
| `tests/wiki-fingerprint.test.sh` | 65s | `all cases passed` |
| `tests/codeo-command.test.sh` | 34s | `all cases passed` |
| `tests/codeo-command-rm.test.sh` | 32s | `all cases passed` |
| `tests/codeo-command-check.test.sh` | 29s | `all cases passed` |
| `tests/codeo-command-go-done-serve.test.sh` | 20s | `all cases passed` |
| `tests/codeo-command-update.test.sh` | 32s | `all cases passed` |
| `tests/codeo-command-update-2.test.sh` | 31s | `all cases passed` |

`gnu-free-release` took 79s here against 29s in round 2's tree, which skipped the publish cases; that is the restored coverage. `tests/pipefail-safe.test.sh` and `tests/sleep-ledger.test.sh` ran in the suite and passed; `tests/gnu-free.test.sh` is now `tests/gnu-free-<suite>.test.sh` on main.

**Acceptance criteria**

| # | Criterion | Verdict | Settled by |
|---|---|--:|---|
| 1 | `codeo-command*` no longer rebuilds the 32-tool `sys/` mirror per case; no file over 90s | met | `tests/fixtures/codeo-command-lib.sh` builds `cm_sys_shared` once and `cm_sys` is `rm -rf` plus `cp -a`; the six files take 20-34s solo (table); the new case `t_a_second_setup_under_one_name_restores_a_removed_tool` pins that a second setup restores a removed tool. |
| 2 | `wiki.test.sh` copies a template in `new_repo`; at least 2x faster than 138s, cases passing | met — per file | `new_repo` and `new_wiki` copy a template (`tests/fixtures/wiki-lib.sh`; case `new_repo_copies_a_template_and_repoints_origin`); `wiki.test.sh` 38s (3.6x) and `wiki-fingerprint.test.sh` 65s (2.1x). Together 103s against 138s, about 1.3x of the total work; the split is the engineer's decision (`implement.md` Notes). |
| 3 | `release.test.sh` at least 2x faster than 303s, still verifying preparation, publishing, `SHA256SUMS`, release-PR test survival | met | 100s (3.0x). The plain run keeps every `prepare_*` and `publish_*` case, `SHA256SUMS` (`publish_refuses_stale_sums`, `publish_checks_sums_with_shasum_only`), and the nested `release_tests_survive_a_release`, which runs the pre-publish cases on a prepared release (plan Q1a: the nested run no longer runs the publish section). |
| 4 | Every existing case preserved, no assertion dropped, every case isolated | met | The reviewer compared 432 codeo-command functions and 145 wiki functions byte for byte against `74e02b8`: only `cm_sys`, `repo_root`, `new_repo`, `new_wiki`, `plugin_copy` and the bulk `touch` differ. The codeo-command arrays hold the original 364 cases plus one, the wiki lists 128 plus one, and the guard `tests/codeo-command-cases.test.sh` fails a case listed twice or not at all. In the BSD-tools run (`NESTED=1`, `STOP` unset) the publish cases run again. |
| 5 | `bash tests/run.sh` passes locally and in CI; no regression in `gnu-free`, `pipefail-safe`, `sleep-ledger` | met locally — CI runs on the pull request | `bash tests/run.sh` rc 0, `all cases passed`, 428s. |

**Documentation check.** `CONTRIBUTING.md` and `changelog.d/409.md` describe the split, the library, the guard, the template copies and the nested run; three sentences still overstate (F3, F4 below), and `docs/wiki.md:84` now has a sentence whose subject is the wrong file (F2). The plan's claim that no page under `docs/` names these files was wrong; `docs/wiki.md` names `tests/wiki.test.sh`, and the engineer approved editing it (Q1, `implement.md`).

**Footprint.** `overlap.sh --outside 409` printed five paths: `docs/wiki.md`, `tests/fixtures/wiki-lib.sh`, `tests/pipefail-safe.test.sh`, `tests/weights.tsv`, `tests/wiki-fingerprint.test.sh`. The plan has no `### Round 2`, so this is not blocking by rule (F7).

#### Review

`superpowers:requesting-code-review`'s reviewer ran on opus with a `QC review:` description, handed the five criteria verbatim, the base and head above and a one-line description. It found no Critical or Important defect. It confirmed:
- `cm_sys` resets `sys/` on a second setup;
- the release template is built inside `$(...)` safely because its sentinel is a directory on disk;
- `tools/release.sh prepare` uses neither `gh` nor the test overrides, so the moved BSD prepare case needs no stub `gh`;
- under `gnu-free-release.test.sh` the file runs every pre-publish case, skips only the nested run, and runs all publish cases;
- no production file changed.

Its verdict, quoted plainly: Ready to merge: With fixes (the four documentation or comment slips below).

**Findings**

- **F1 (blocking in round 2) — fixed by `a85061a`.** The BSD-tools run stops before the publish section only when `CODEO_RELEASE_TEST_STOP_AT_PUBLISH` is set, which the nested invocation alone sets; `gnu-free-release.test.sh` took 79s here with the publish cases back. F2 to F5 of round 2 were fixed by `a85061a`, `401a763` and the `docs/wiki.md` edit; F6 and F7 of round 2 are carried below as F6 and F7.
- **F2 — non-blocking — `/codeo:implement`'s.** `docs/wiki.md:84`: the edit made `tests/wiki-fingerprint.test.sh` the subject of the next sentence, "It proves the fresh clone with a stub that plants a commit and a replace ref in the first clone". That case, `generate_cannot_plant_what_the_fresh_clone_would_push`, is `tests/wiki.test.sh:1043`. That sentence needs `tests/wiki.test.sh` as its subject.
- **F3 — non-blocking — `/codeo:implement`'s.** `CONTRIBUTING.md:53` says "`bash tests/run.sh wiki` runs both and `tests/wiki-skill.test.sh`". `run.sh` matches by substring, so `tests/review-wiki.test.sh` runs too (four files).
- **F4 — non-blocking — `/codeo:implement`'s.** `CONTRIBUTING.md:71` says the nested run leaves the publish cases to "run once, on the checkout under test", but a full `bash tests/run.sh` runs them twice there: in `tests/release.test.sh` and again under BSD-style tools in `tests/gnu-free-release.test.sh`, as the parenthetical just before it says.
- **F5 — non-blocking — `/codeo:implement`'s.** `tests/fixtures/wiki-lib.sh:3` says "Sourced; defines, runs nothing", but lines 6-24 run when it is sourced (`mktemp`, the `EXIT` trap, exports, `mkdir`, the `points.tsv` write); line 4 of the same header says it installs the trap.
- **F6 — non-blocking — `/codeo:implement`'s, optional.** `tests/release.test.sh:116-136`: the template build runs inside `$(...)`, where `-e` is off, and its "already built" sentinel (`$tpl.origin.git`) exists before `remote add`, `fetch` and `--set-upstream-to` run. A failure at one of them once would leave a half-built template for every later case; those cases would then fail loudly, none would pass silently. Not a defect today (the template built in every run of this pass).
- **F7 — non-blocking — `/codeo:plan`'s.** Round 2's F6 and F7 stand: the plan's documentation line is wrong about `docs/wiki.md`, and five changed files are outside the footprint (above). Only a `/codeo:plan` round can add them; the engineer approved each cause (wiki split, shard weights in `qc.md` Q1, `docs/wiki.md` in `implement.md` Q1).

No issue was filed from this pass.

**Routing.** No blocking finding. F2 to F6 are non-blocking polish and do not send the change back; the engineer can take them in a later change or ask for a further `/codeo:implement` round. F7 is the plan's and does not block on its own.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-13 — Q1 raised · cost: codeo 1.1.1 · 1m · opus-5-5 305k in + 989k cached / 3k out · time: model 0m28s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m36s · on linux-x86_64
- 2026-12-13 — round 1: back to /codeo:implement (F1 blocking, F2-F7 non-blocking) · cost: codeo 1.1.1 · 47m · opus-5-5 482k in + 8.7M cached / 41k out · sonnet-5-5 48k in + 4.7M cached / 14k out · time: model 8m05s · tools 14m51s · network 0m00s · engineer 24m19s · idle 0m00s · wall 47m15s · on linux-x86_64
- 2026-12-13 — round 2: back to /codeo:implement (F1 blocking, F2-F7 non-blocking) · cost: codeo 1.1.1 · 8m · opus-5-5 387k in + 9.4M cached / 45k out · time: model 1m35s · tools 6m40s · network 0m00s · engineer 0m00s · idle 0m00s · wall 8m15s · on linux-x86_64
- 2026-12-13 — round 3: clear, forward to /codeo:close (F2-F6 non-blocking) · cost: codeo 1.1.1 · 16m · opus-5-5 228k in + 9.5M cached / 44k out · sonnet-5-5 31k in + 1M cached / 6k out · time: model 7m52s · tools 7m55s · network 0m00s · engineer 0m00s · idle 0m00s · wall 15m47s · on linux-x86_64
