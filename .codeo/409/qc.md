# Issue #409 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/409 |
| Branch | `feat/409-speed-up-split-slowest-monolithic` |
| Updated | 2026-12-13 |

## Where this stands

Round 1 is written: the build and every suite pass, and the independent review found one blocking defect (F1: the new `cm_sys` weakens `t_check_failures_are_1_not_100`) and six non-blocking ones. The round routes back to `/codeo:implement`. Q1 (overlap with #408) is answered: proceed and coordinate.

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

## Log

- 2026-12-13 — Q1 raised · cost: codeo 1.1.1 · 1m · opus-5-5 305k in + 989k cached / 3k out · time: model 0m28s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m36s · on linux-x86_64
- 2026-12-13 — round 1: back to /codeo:implement (F1 blocking, F2-F7 non-blocking) · cost: codeo 1.1.1 · 47m · opus-5-5 482k in + 8.7M cached / 41k out · sonnet-5-5 48k in + 4.7M cached / 14k out · time: model 8m05s · tools 14m51s · network 0m00s · engineer 24m19s · idle 0m00s · wall 47m15s · on linux-x86_64
