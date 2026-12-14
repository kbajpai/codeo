# Issue #367 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/367 |
| Branch | `feat/367-use-gtimeout-fallback-across-all` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

All five tasks of `docs/plans/2026-12-13-gtimeout-fallback-remaining-367.md` are built, reviewed and committed. Nothing is open; the next step is `/codeo:qc`.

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

## Log

- 2026-12-14 — implemented: five tasks, build exits 0 · cost: codeo 1.1.1 · 60m · sonnet-5-5 689k in + 15.4M cached / 79k out · time: model 50m10s · tools 1m17s · network 0m00s · engineer 8m49s · idle 0m00s · wall 60m16s · on linux-x86_64
