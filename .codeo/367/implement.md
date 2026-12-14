# Issue #367 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/367 |
| Branch | `feat/367-use-gtimeout-fallback-across-all` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Round 3 merged `origin/main` (#387, `b830b4c`) into the branch and resolved the one conflict, in `templates/containers.manifest`. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-14 — no shared environment is configured, so no lease was taken and nothing was deployed.
- 2026-12-14 — no `agy tests` cue, so no blind spec tests.

## Outcome

**Built.** Task 1 `7909b1b`: `doctor.sh`'s `plugin-allow` and `wiki` checks, `wiki.sh` `net_git` and `live.sh` `bounded` take their binary from `codeo_timeout_bin`, with gtimeout-only, neither and prefers-`timeout` cases in `tests/doctor.test.sh`, `tests/wiki.test.sh` and `tests/live.test.sh` and the existing no-`timeout` doctor case tightened to hide `gtimeout` too. Task 2 `88f0402`: `hooks/live-signal.sh` sources `lib/env.sh` in its no-lock branch and bounds `lock.sh take web` with the helper (silent and unbounded when the library is missing), four cases in `tests/live-signal.test.sh`, and `hook_bounds_the_take` skips only with neither binary. Task 3 `33af296`: `git_t` in the `codeo-serve.sh` template carries the inline bash 3.2 lookup, stamp 52 to 53, manifest and `.devcontainer/codeo-serve.sh` refreshed, three cases in `tests/serve.test.sh`. Task 4 `719c4bc`: `upd_git` in the `codeo` template (stamp 94 to 95, manifest and `.devcontainer/codeo` refreshed) and `install.sh` `remote_git` carry the same inline lookup, three cases each in `tests/codeo-command-update-2.test.sh` and `tests/install.test.sh`. Task 5 `cc43514`: `docs/handoff.md` and `changelog.d/367.md`.

**Documentation pages changed.** `docs/handoff.md` (the hosted-session lock take is bounded by `timeout 8`, or `gtimeout 8` when `timeout` is absent). No wiki module.

**Build.** The `shell` suite's build command is `true`; it exits 0. The implementer of Task 5 also ran the full `bash tests/run.sh` (all cases passed), `bash scripts/containers.sh --check` (exit 0) and `bash tests/run.sh links`; that is evidence for `/codeo:qc`, which grades it again.

**Deviations from the plan.** None in scope. Small additions inside the plan's files: shared test helpers (`plugin_allow_origin_setup`, `timeout_stubs`, `git_t_stubs`); the wiki cases set `wiki.publish` true so `status` reaches `ls-remote`; the hook's and `upd_git`'s header comments are wrapped to pass the repository's width tests; `# shellcheck source=` directives follow `hooks/subagent-model.sh`. `shellcheck` adds only info and note findings on added lines (SC1091, SC2030, SC2031), the kinds these files already carry.

**Reviews.** Each task passed a spec and quality review on the subagent model; the whole-branch review found no Critical or Important issue. Minors left as they are: short `-ge 1` log checks (Task 1), one short line in the hook's header comment (Task 2), `path_without` alone proving a binary absent (Task 3), a line-prefix match in the update test and a hard-coded `v*` in the install test (Task 4), one long comment line on `git_t` (Task 3).

### Round 2

2026-12-14
(after plan.md round 2)

**Built.** Task 6 `b987fb1` (tests only): `doctor_wiki_uses_gtimeout_when_timeout_is_absent` and `doctor_bounds_prefer_timeout` point the wiki URL at a local bare repository and assert the whole row `ok wiki: reachable`; new `doctor_wiki_runs_without_a_timeout_binary`; `net_git_uses_gtimeout_when_timeout_is_absent` and `net_git_prefers_timeout` call `new_wiki` (so they no longer depend on variables an earlier case exported) and assert `remote=reachable`; new `net_git_succeeds_without_a_timeout_binary`. They answer `qc.md` round 1 F2, F3 and F4. Task 7 `e19b1df`: `docs/wiki.md` and `docs/updating.md` name `timeout`, or `gtimeout` when `timeout` is absent, and say the call is not bounded with neither (F1).

**Documentation pages changed.** `docs/wiki.md`, `docs/updating.md`. No wiki module.

**Build.** The `shell` suite's build command is `true`; it exits 0. Beyond the build, the Task 6 implementer ran `bash tests/run.sh doctor` and `bash tests/wiki.test.sh` (both `all cases passed`, the new wiki cases also alone with `GIT_CONFIG_*` unset); the Task 7 grep for the old wording prints nothing, `bash tests/run.sh links` and `bash scripts/containers.sh --check` pass; `bash tests/serve-portable.test.sh` prints `all cases passed`. The full `bash tests/run.sh` failed twice on the same case, `wiki-fingerprint.test.sh` `fingerprint_bounds_the_walk_of_ignored_ignore_files` (an 8-second wall-clock bound, load average 15 to 50), and `bash tests/wiki-fingerprint.test.sh` alone prints `all cases passed` each time: `qc.md` round 1 F6, unrelated to this change. Grading is `/codeo:qc`'s.

**Deviations from the plan.** None. No task touched production code in this round.

**Reviews.** Each task passed a spec and quality review on the subagent model with no Critical or Important finding. No whole-branch review was repeated: this round adds two commits, both reviewed, and `qc.md` round 1's independent review covered the rest. Minors left as they are: a `PATH` restore that a failing `fail` would skip, in the new doctor neither case (it matches its sibling cases); two parentheticals side by side in `docs/updating.md` (the plan fixes the wording).

### Round 3

2026-12-14
(send-back from qc.md round 2)

**Merge with `origin/main`.** `sync-main.sh` merged `origin/main` (one commit, `b830b4c`, #387) and stopped on one conflict, `templates/containers.manifest`: this branch re-stamped the `.devcontainer/codeo-serve.sh` line (`52` to `53`) and `main` re-stamped the `.devcontainer/codeo-track.sh` line (`10` to `12`), two adjacent lines. Resolved by keeping both: `53 e12c5aa3… .devcontainer/codeo-serve.sh` from this branch and `12 bb808eea… .devcontainer/codeo-track.sh` from `main`. Merge commit `4623cc6`. No hash was typed by hand: both lines are the values each side already generated, and `bash scripts/containers.sh --check` confirms every entry is `ok` (exit 0).

`also changed on main:` `.devcontainer/README.md`, `.devcontainer/codeo-track.sh`, `docs/home-checkout.md`, `templates/containers/.devcontainer/codeo-track.sh`, `tests/track.test.sh`, `changelog.d/387.md`, `docs/plans/2026-12-13-close-redaction-gaps-387.md` and #387's dossier under `.codeo/done/387/`. None is a file this branch changed, so only the manifest needed re-checking against the plan; `overlap.sh 367` and `overlap.sh --outside 367` print nothing.

**Built.** No code or documentation changed in this round beyond the manifest resolution. The `shell` suite's build command is `true`; it exits 0. After the merge, `bash scripts/containers.sh --check`, `bash tests/serve-portable.test.sh`, `bash tests/run.sh containers` and `bash tests/track.test.sh` each pass. Grading, including the full suite, is `/codeo:qc`'s.

**Deviations from the plan.** None.

## Log

- 2026-12-14 — implemented: five tasks, build exits 0 · cost: codeo 1.1.1 · 60m · sonnet-5-5 689k in + 15.4M cached / 79k out · time: model 50m10s · tools 1m17s · network 0m00s · engineer 8m49s · idle 0m00s · wall 60m16s · on linux-x86_64
- 2026-12-14 — implemented (round 2): Tasks 6 and 7, build exits 0 · cost: codeo 1.1.1 · 62m · sonnet-5-5 230k in + 8.2M cached / 29k out · time: model 47m48s · tools 13m45s · network 0m00s · engineer 0m00s · idle 0m00s · wall 61m33s · on linux-x86_64
- 2026-12-14 — implemented (round 3): merged origin/main, resolved templates/containers.manifest, build exits 0 · cost: codeo 1.1.1 · 3m · sonnet-5-5 48k in + 1.5M cached / 3k out · time: model 0m30s · tools 2m51s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m21s · on linux-x86_64
