# Issue #367 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/367 |
| Branch | `feat/367-use-gtimeout-fallback-across-all` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Round 3 graded the merged branch (`83dd33b`, containing `origin/main` at `b830b4c`) and is clear: no blocking finding. The one full-suite failure is the unrelated 8-second wall-clock case (F6), which passes alone. Next: `/codeo:close`.

## Questions

### Q1 — #366 (`feat/366-run-shellcheck-ci-add-macos`, kbajpai, at `plan`, waits for `/codeo:implement`) changes the same files: proceed beside it, sequence after #366, or re-scope?

The overlap check printed these lines against #366: `.devcontainer/codeo`, `.devcontainer/codeo-serve.sh`, `scripts/doctor.sh`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-serve.sh`, and the same six as `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo-serve.sh`, `glob:scripts/doctor.sh`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo-serve.sh`.

**Why it matters:** #366 fixes shellcheck findings in the same two templates, their rendered copies and `scripts/doctor.sh`, and re-stamps the same manifest lines. Its own dossier already chose `beside #367` (its Q8). *Proceed and coordinate* sends this branch on to `/codeo:close` now, and whichever merges second re-runs `containers.sh --stamp` and `--force` on the merged templates. *Sequence after #366* holds this branch until #366 merges, then needs a new `/codeo:implement` round to merge and re-stamp. *Re-scope* would drop the `codeo`, `codeo-serve.sh` or `doctor.sh` changes from this issue, which leaves acceptance criteria unmet.

**Options:** *proceed and coordinate* (recommended: #366 already agreed to go beside this issue, and no file is an exclusive resource) · *sequence after #366* · *re-scope*.

**Answer:**

proceed and coordinate (the engineer's words: "Proceed and coordinate for all four (Q1–Q4)", 2026-12-14; recorded here at their request).

### Q2 — #379 (`feat/379-make-codeo-open-attach-vs`, kbajpai, at `plan`, waits for `/codeo:implement`) changes the same files: proceed beside it, sequence after #379, or re-scope?

The overlap check printed these lines against #379: `.devcontainer/codeo`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, and `glob:.devcontainer/codeo`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`.

**Why it matters:** #379 changes `codeo open` in the same `codeo` template, in different functions from `upd_git`, and re-stamps the same `codeo` manifest line. Its own dossier already chose `beside #367` (its Q6). The options cost the same as in Q1.

**Options:** *proceed and coordinate* (recommended: different hunks, and the manifest line has a mechanical resolution) · *sequence after #379* · *re-scope*.

**Answer:**

proceed and coordinate (the engineer's words: "Proceed and coordinate for all four (Q1–Q4)", 2026-12-14; recorded here at their request).

### Q3 — #381 (`fix/381-preserve-docker-desktop-cli-plugins`, kbajpai, at `plan`, waits for `/codeo:implement`) changes the same files: proceed beside it, sequence after #381, or re-scope?

The overlap check printed these lines against #381: `.devcontainer/codeo-serve.sh`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-serve.sh`, `tests/serve.test.sh`, and `glob:.devcontainer/codeo-serve.sh`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo-serve.sh`, `glob:tests/serve.test.sh`.

**Why it matters:** #381 adds a `docker info` check to the same `codeo-serve.sh` template, bounded with its own copy of the inline `timeout`, then `gtimeout`, then no bound lookup this branch puts into `git_t`. It adds cases to `tests/serve.test.sh` and re-stamps the same manifest line. Its own dossier already chose `beside #367` (its Q6 and Q7). The options cost the same as in Q1.

**Options:** *proceed and coordinate* (recommended: #381 wrote its lookup to need nothing from this branch) · *sequence after #381* · *re-scope*.

**Answer:**

proceed and coordinate (the engineer's words: "Proceed and coordinate for all four (Q1–Q4)", 2026-12-14; recorded here at their request).

### Q4 — #387 (`fix/387-close-remaining-gaps-codeo-track`, kbajpai, at `implement`, waits for `/codeo:qc`) changes the same file: proceed beside it, sequence after #387, or re-scope?

The overlap check printed these lines against #387: `templates/containers.manifest` and `glob:templates/containers.manifest`.

**Why it matters:** #387 re-stamps the `codeo-track.sh` line of the manifest. This branch changes the `codeo` and `codeo-serve.sh` lines, so the two edits touch different lines of one file. Its own dossier already chose `beside #367` (its Q4 and Q8). *Sequence after #387* would hold this branch for a file that git merges line by line.

**Options:** *proceed and coordinate* (recommended: different lines) · *sequence after #387* · *re-scope*.

**Answer:**

proceed and coordinate (the engineer's words: "Proceed and coordinate for all four (Q1–Q4)", 2026-12-14; recorded here at their request).

## Notes

- 2026-12-14 — no engine cue: step 7's review will be Claude's alone, on the reviewer model (`opus`).
- 2026-12-14 — `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). The merge base is `508162f19444ad90cccc09caeb9152d8c69843bd`.
- 2026-12-14 — `overlap.sh 367` exit 0 printed 28 lines against #366, #379, #381 and #387. Q1 to Q4 quote each one. All four workflows' footprints already record `beside #367`, but no `### Q` block in #367's own dossiers names them.
- 2026-12-14 — `scope.sh origin/main HEAD` printed `suite.shell=true`, with these unclassified paths: `.codeo/367/implement.md`, `.codeo/367/init.md`, `.codeo/367/plan.md`, `changelog.d/367.md`, `install.sh`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-serve.sh`. There is no `deploy=` line, because no environment is configured.

## Outcome

### Round 1 — 2026-12-14

Graded base: 508162f19444ad90cccc09caeb9152d8c69843bd

**What ran.**
- `lock.sh verify` → `lock: verified #367 as kbajpai`. `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0), so no `Behind:` line.
- `overlap.sh 367` → nothing (exit 0) after Q1-Q4. `overlap.sh --outside 367` → nothing (exit 0): every changed path is in the footprint.
- `scope.sh origin/main HEAD` → `suite.shell=true` (the dossiers, `changelog.d/367.md`, `install.sh`, `templates/containers.manifest` and the two templates are unclassified paths, which need the suite). No `deploy=` line: no shared environment is configured.
- Build: the `shell` suite's `build` is `true` → exit 0.
- Suite: `bash tests/run.sh` → one failing file, `wiki-fingerprint.test.sh`: `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]` (`suite_rc=1`). That case asserts a walk finishes within 8 wall-clock seconds, the run shared the machine with an agy-free review agent and a shellcheck comparison, and the file is not in this branch's diff. Run alone, `bash tests/wiki-fingerprint.test.sh` → `all cases passed`. Recorded as F6, non-blocking. Every other file passed.
- `bash scripts/containers.sh --check` → every line `ok` (exit 0). `bash tests/serve-portable.test.sh` → `all cases passed`.
- `shellcheck`, touched files at warning level and above, base → head: 46 → 46, so the branch adds no warning. Counting every note, `hooks/live-signal.sh` 0 → 1, `tests/serve.test.sh` 17 → 18, `tests/live-signal.test.sh` 62 → 91; the added ones are info-level SC1091 (the new `# shellcheck source=` directives, as in `hooks/subagent-model.sh`) and SC2030/SC2031 from the `( export … )` subshell pattern that file already used. The files carry pre-existing findings; those are not this change's (F5).
- Overlays: `qc invariants-extra` and `qc wiki-rules` exit 3 (none). No invariants file, no wiki module, no shared environment.

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Only `gtimeout` on `PATH`: each of the seven call sites runs its bounded command under `gtimeout` | met | `doctor_plugin_allow_uses_gtimeout_when_timeout_is_absent`, `doctor_wiki_uses_gtimeout_when_timeout_is_absent` (tests/doctor.test.sh); `net_git_uses_gtimeout_when_timeout_is_absent` (tests/wiki.test.sh); `beat_bounds_with_gtimeout_when_timeout_is_absent` (tests/live.test.sh); `hook_takes_under_gtimeout_when_timeout_is_absent` (tests/live-signal.test.sh); `t_git_checks_run_under_gtimeout_when_timeout_is_absent` (tests/serve.test.sh); `t_update_release_lookup_uses_gtimeout_when_timeout_is_absent`; `t_release_lookup_uses_gtimeout_when_timeout_is_absent` (tests/install.test.sh); all pass in the files' runs |
| Neither binary on `PATH`: each site still succeeds unbounded | met | the `…without_a_timeout_binary` / `…runs_unbounded…` cases of the same files, plus the tightened `doctor_plugin_allow_asks_origin_without_timeout`; doctor's `wiki` site has no neither-case of its own (F4, non-blocking) |
| `timeout` on `PATH`: behaviour unchanged | met | the `…prefer(s)_timeout` cases of every file, and the diff: with `timeout` present `codeo_timeout_bin` prints `timeout` and each inline lookup sets `t=timeout`, so every command line, `GIT_TERMINAL_PROMPT=0`, `</dev/null` and the durations are as before |
| `containers.sh --check`, `serve-portable.test.sh` and `run.sh` pass with new cases, and `shellcheck` is clean | untestable as written: `containers.sh --check` and `serve-portable` met; `run.sh` met apart from the unrelated timing case F6, which passes alone | the outputs above. `shellcheck` is not clean on `main` for these files (46 warnings), so "clean" cannot hold without fixing debt this change did not add; the branch adds no warning (F5) |

**Documentation.** `docs/handoff.md:342` now says the hosted-session lock take is bounded by `timeout 8`, or `gtimeout 8` when `timeout` is absent, which matches `hooks/live-signal.sh`; `changelog.d/367.md` is in the house form. Two more pages describe these bounds and now say something untrue, and the plan named neither (F1): `docs/wiki.md:114` ("each git call to the wiki … is cut off after 60 seconds where `timeout` exists, and is otherwise not bounded") and `docs/updating.md:221` ("gives up after 20 seconds where `timeout` is installed"). The plan's Global Constraints say no other page names these bounds by binary; that claim does not hold.

**Review.** The independent reviewer (opus, Claude alone: no agy cue) found no Critical issue, and answered "Ready to merge: with fixes" on F1 and F2 (its items 1 and 2); F3-F5 are its Minor items 3-5 plus the shellcheck note. It confirmed the three inline lookups are bash 3.2 safe, the hook stays silent and exits 0 when `lib/env.sh` is missing, and the templates, stamps (53, 95) and manifest are consistent.

**Findings.**
- F1 — blocking, `/codeo:plan`'s. `docs/wiki.md:114` and `docs/updating.md:221` still say these git calls are bounded only where `timeout` exists, which is untrue with `gtimeout`. The plan named only `docs/handoff.md`, and its footprint lacks both pages, so the fix needs a plan round that adds them (`overlap.sh --outside` blocks from the second plan round on).
- F2 — blocking, `/codeo:implement`'s. `doctor_wiki_uses_gtimeout_when_timeout_is_absent` and `doctor_bounds_prefer_timeout` (`tests/doctor.test.sh:1446`, `:1458`) set `wiki.publish` true without pointing the wiki URL at a local bare repository, so `wiki.sh status` runs a real `git ls-remote https://github.com/acme/widgets.wiki.git`. That breaks the file's own rule at `tests/doctor.test.sh:119` ("No case reaches the network"), and passes offline only because `^ok wiki: ` also matches "not verified". The plan's step said to use the config of `doctor_wiki_reports_each_state_as_ok`, which carries the `GIT_CONFIG_COUNT`/`insteadOf` pointing at `$wbare`; the cases omitted it. Fix: add the same three `GIT_CONFIG_*` variables and assert `ok wiki: reachable`.
- F3 — non-blocking, `/codeo:implement`'s. `net_git_uses_gtimeout_when_timeout_is_absent` and `net_git_prefers_timeout` (`tests/wiki.test.sh:509`, `:532`) avoid the network only through `GIT_CONFIG_*` variables an earlier case exported and never unset; run alone or reordered they reach github.com. Call `new_wiki` or `point_wiki_at "$wbare"` in each.
- F4 — non-blocking, `/codeo:implement`'s. No neither-binary case for doctor's `wiki` check (`scripts/doctor.sh:817-819`); the code path is an empty array expanded with `+`.
- F5 — non-blocking, `/codeo:plan`'s. The criterion "`shellcheck` is clean" cannot hold for files that carry 46 warnings on `main`; the plan already narrowed it to "no finding on a line this branch adds", and that holds at warning level. Clearing the debt belongs to #366.
- F6 — non-blocking, unrelated to this change. `wiki-fingerprint.test.sh` `fingerprint_bounds_the_walk_of_ignored_ignore_files` failed its 8-second wall-clock bound once under a loaded machine and passes alone. The file is not in the diff.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-14

(after `plan.md` round 2 and `implement.md` round 2)

**Commands and output.**
- `bash .devcontainer/scripts/role.sh --check qc`: exit 0. `lock.sh verify`: `lock: verified #367 as kbajpai`.
- `bash "$P/scripts/sync-main.sh" --abort-on-conflict`: `sync-main: conflict: templates/containers.manifest`, exit 2. The merge was aborted and `git status --short` prints nothing. No base was graded, so this round has no `Graded base:` line.
- `origin/main` gained one commit since round 1's base `508162f`: `b830b4c fix: close the remaining gaps in the tracker's cause-line credential redaction (#387) (#419)`. It re-stamps `.devcontainer/codeo-track.sh` in the manifest (`10 03e1669d…` → `12 bb808eea…`). That line sits right below this branch's re-stamped `.devcontainer/codeo-serve.sh` line (`52 2ab54ca3…` → `53 e12c5aa3…`), so git cannot merge the two hunks. `qc.md` Q4 recorded this overlap as *proceed and coordinate*.

| Criterion | Verdict | Settled by |
|---|---|---|
| Only `gtimeout` on `PATH`: each of the seven call sites runs its bounded command under `gtimeout` | not yet checkable — pass stopped at step 2 | — |
| Neither binary on `PATH`: each site still succeeds unbounded | not yet checkable — pass stopped at step 2 | — |
| `timeout` on `PATH`: behaviour unchanged | not yet checkable — pass stopped at step 2 | — |
| `containers.sh --check`, `serve-portable.test.sh` and `run.sh` pass with new cases, and `shellcheck` is clean | not yet checkable — pass stopped at step 2 | — |

**Documentation.** Not reached: the pass stopped at step 2.

**Findings.**
- F7 — blocking, `/codeo:implement`'s: `templates/containers.manifest` conflicts with `origin/main` (`b830b4c`, #387). Both sides re-stamp different entries in a generated file. The likely way to resolve it, for implement to confirm: merge `origin/main`, keep both stamps (`53 … codeo-serve.sh` from this branch, `12 … codeo-track.sh` from `main`), then regenerate with `bash scripts/containers.sh --stamp` and check with `bash scripts/containers.sh --check`, rather than editing hashes by hand.
- F1 to F4 (F1 and F2 blocking in round 1): implement round 2 reports them done (`b987fb1`, `e19b1df`). This round did not re-grade them, because the pass stopped first; round 3 checks them.
- F5 and F6 (non-blocking) stand as recorded in round 1.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-14

(after `implement.md` round 3, which merged `origin/main`)

Graded base: b830b4c1800d52f5084a91e9234c1c07bca43238

**Commands and output.**
- Role check exit 0; `lock.sh verify`: `lock: verified #367 as kbajpai`.
- `bash "$P/scripts/sync-main.sh" --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0. No `Behind:` line.
- `overlap.sh 367`: nothing, exit 0. `overlap.sh --outside 367`: nothing, exit 0 (the footprint covers `docs/wiki.md` and `docs/updating.md` since plan round 2).
- `git diff origin/main...HEAD --stat` (dossiers excluded): 22 files, 674 insertions, 41 deletions.
- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `changelog.d/367.md`, `install.sh`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-serve.sh`, the dossiers). No environment is configured, so there is no `deploy=` line and step 9 does not apply.
- Build (`shell` suite): `true`, exit 0.
- `bash tests/run.sh`: `1 case(s) failed`, `failed: wiki-fingerprint.test.sh` (`fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`), every other file passed. The machine's load average was 17 to 31. `bash tests/wiki-fingerprint.test.sh` alone: `all cases passed`, exit 0 (F6, non-blocking, unrelated: an 8-second wall-clock bound).
- `bash scripts/containers.sh --check`: exit 0, every entry `ok` (including `.devcontainer/codeo-serve.sh` at stamp 53 and `.devcontainer/codeo-track.sh` at stamp 12). `bash tests/serve-portable.test.sh`: `all cases passed`.
- `shellcheck -S warning` on the 14 touched scripts and tests: 46 warnings in all, none on a line this branch adds or changes (the same 46 as on `main`).
- Old wording: `grep -rnE 'where .timeout. (exists|is installed|is not installed)'` over `docs/*.md`, `README.md`, `CONTRIBUTING.md` and `.devcontainer/README.md` prints nothing.

| Criterion | Verdict | Settled by |
|---|---|---|
| Only `gtimeout` on `PATH`: each of the seven call sites runs its bounded command under `gtimeout` | met | `doctor_plugin_allow_uses_gtimeout_when_timeout_is_absent`, `doctor_wiki_uses_gtimeout_when_timeout_is_absent` (tests/doctor.test.sh); `net_git_uses_gtimeout_when_timeout_is_absent` (tests/wiki.test.sh); `beat_bounds_with_gtimeout_when_timeout_is_absent` (tests/live.test.sh); `hook_takes_under_gtimeout_when_timeout_is_absent` (tests/live-signal.test.sh); `t_git_checks_run_under_gtimeout_when_timeout_is_absent` (tests/serve.test.sh); `t_update_release_lookup_uses_gtimeout_when_timeout_is_absent` (tests/codeo-command-update-2.test.sh); `t_release_lookup_uses_gtimeout_when_timeout_is_absent` (tests/install.test.sh); all in the full run, which passed every file but `wiki-fingerprint.test.sh` |
| Neither binary on `PATH`: each site still succeeds unbounded | met | the `…without_a_timeout_binary` / `…runs_unbounded…` cases of the same files, now including doctor's `wiki` check (`doctor_wiki_runs_without_a_timeout_binary`) and `net_git_succeeds_without_a_timeout_binary`; the reviewer notes they assert success, which is what the criterion asks |
| `timeout` on `PATH`: behaviour unchanged | met | the `…prefer(s)_timeout` cases of every file, and the diff: with `timeout` present `codeo_timeout_bin` prints `timeout` and each inline lookup sets `t=timeout`, so every command line and duration is as before |
| `containers.sh --check`, `serve-portable.test.sh` and `run.sh` pass with new cases, and `shellcheck` is clean | untestable as written: `containers.sh --check` and `serve-portable` met; `run.sh` met apart from the unrelated timing case F6, which passes alone | the outputs above. `shellcheck` is not clean on `main` for these files (46 warnings), so "clean" cannot hold without fixing debt this change did not add; the branch adds none (F5) |

**Documentation.** `docs/handoff.md:342`, `docs/wiki.md:114` and `docs/updating.md:221` each say the bound is `timeout`, or `gtimeout` when `timeout` is absent, and what happens with neither, which matches the code at the seven call sites. The three pages read in the present tense with no issue number; `changelog.d/367.md` carries `(#367)`, as changelog fragments do. `docs/troubleshooting.md:35` and `.devcontainer/README.md:404` say "a git call that ran over 60 seconds" without naming a binary and without a caveat for a host with neither (F8).

#### Review

The independent reviewer (opus) found no Critical or Important issue. It confirmed all seven sites use `timeout`, then `gtimeout`, then no bound; the helper always exits 0, so `$(…)` is safe under `set -e`; the hook's `lib/env.sh` sourcing changes no shell options and runs unbounded if the file is missing (a test covers it); the templates match their `.devcontainer` copies; and no new test reaches the network. Its minor notes:
- Two pages state the 60-second bound with no caveat for a host with neither binary: `.devcontainer/README.md:404` and `docs/troubleshooting.md:35` (recorded as F8).
- Four "neither binary" cases only check the command still succeeds, which is what the criterion asks, since nothing else could be called with no binary on `PATH` (no finding).
- `hooks/live-signal.sh:44` adds an SC1091 info note of a kind the base already has (no finding).

**Findings.**
- F1 (blocking in round 1) — fixed by `e19b1df` (`docs/wiki.md`, `docs/updating.md`).
- F2 (blocking in round 1) — fixed by `b987fb1` (the two doctor cases use a local wiki and assert `ok wiki: reachable`).
- F3 — fixed by `b987fb1` (the `net_git` cases call `new_wiki`).
- F4 — fixed by `b987fb1` (`doctor_wiki_runs_without_a_timeout_binary`).
- F5 — non-blocking, `/codeo:plan`'s: criterion 4's "shellcheck is clean" cannot hold on files that carry 46 warnings on `main`; the branch adds none. Unchanged from round 1.
- F6 — non-blocking, unrelated: `wiki-fingerprint.test.sh` `fingerprint_bounds_the_walk_of_ignored_ignore_files` is bounded by 8 wall-clock seconds and fails on a loaded machine; it passes alone. Unchanged from round 1. It looks like debt worth its own issue; none was filed here.
- F7 (blocking in round 2) — fixed by merge `4623cc6` (`templates/containers.manifest` keeps both stamps; `containers.sh --check` exit 0).
- F8 — non-blocking, `/codeo:plan`'s: `docs/troubleshooting.md:35` and `.devcontainer/README.md:404` describe the 60-second git bound without the caveat the wiki and updating pages now carry. They predate the change, are accurate where a bound binary exists, and the plan named them as left as they are, so this is optional polish and does not send the change back.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-14 — Q1-Q4 raised · cost: codeo 1.1.1 · 1m · opus-5-5 264k in + 857k cached / 2k out · time: model 0m16s · tools 0m29s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m45s · on linux-x86_64
- 2026-12-14 — round 1: back to `/codeo:plan` · cost: codeo 1.1.1 · 39m · opus-5-5 119k in + 3.5M cached / 21k out · sonnet-5-5 59k in + 5.7M cached / 10k out · time: model 29m41s · tools 8m59s · network 0m00s · engineer 0m00s · idle 0m00s · wall 38m40s · on linux-x86_64
- 2026-12-14 — round 2: stopped at step 2, merge conflict in `templates/containers.manifest` with `origin/main` (#387); back to `/codeo:implement` · cost: codeo 1.1.1 · 1m · opus-5-5 215k in + 714k cached / 3k out · time: model 0m27s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m39s · on linux-x86_64
- 2026-12-14 — round 3: clear, forward to `/codeo:close`; no environment configured · cost: codeo 1.1.1 · 27m · opus-5-5 381k in + 4.7M cached / 16k out · sonnet-5-5 36k in + 2.6M cached / 6k out · time: model 18m41s · tools 8m03s · network 0m00s · engineer 0m00s · idle 0m00s · wall 26m44s · on linux-x86_64
