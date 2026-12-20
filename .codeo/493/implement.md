# Issue #493 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/493 |
| Branch | `fix/493-fix-three-behaviour-defects-left` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

All five plan tasks are built, each reviewed clean (spec and quality) by a fresh reviewer, and the whole-branch review found no Critical or Important issue. The shell suite's build step (`true`) passes. Next step: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-20 — started as `/codeo:implement only agy` and then `agy`; neither is a cue this skill accepts (only `agy tests`), so each stopped with the one-line refusal. The run that built the change had no cue.
- 2026-12-20 — will be filed as its own issue, from the home checkout with `/codeo:issue`: `config show` prints `file=…` and any earlier keys to stdout before it fails with exit 2 on a later bad key, so a script parsing it sees a partial listing with a non-zero exit (nothing in the repository parses it).

## Outcome

Plan: `docs/plans/2026-12-20-per-user-gate-settings-fixes-493.md`, run with `superpowers:subagent-driven-development`, every dispatch on `sonnet` (`models.subagent` unset). Base: `aef151a` was already merged in (`sync-main.sh`: nothing to merge); `overlap.sh` printed nothing.

**Built**
1. `9922d3d` — `gate_user_file` ignores a relative `XDG_CONFIG_HOME`; test `t_a_relative_xdg_config_home_is_ignored`.
2. `4bbbbe1` — `config set`/`unset` refuse a symlinked `gate.json` (dangling too, `-L` before `-e`), naming link and target; four tests.
3. `36900e6` — the allowed-value check moved into `_gate_user_value` (get/show only), so the gate commands and `doctor` report `user settings <file>: gate.mode must be …`; `set`/`unset` still repair. Updated `t_an_invalid_user_value_is_reported_like_a_repository_one` and `t_config_unset_repairs_a_bad_value`; new `t_every_per_user_key_is_checked_on_read_and_names_the_file` and `doctor_gate_user_bad_value_names_the_user_file`. `scripts/gate.sh` and `scripts/doctor.sh` needed no change.
4. `04c702a` — `cmd_watch` runs `gate_settings`, `gate_require_local` and `gate_prereqs` in the parent shell at the top of every cycle; four tests (user unset, repository edit, valid change keeps going, invalid setting).
5. `9a1a53d` — `docs/gate.md` (per-user section, `watch` row) and `changelog.d/493.md`.

**Documentation pages changed:** `docs/gate.md` only; `.devcontainer/README.md` deliberately untouched (in #499's footprint, still true).

**Build result:** the `shell` suite's build command is `true`; it exited 0. (Task 5's implementer also ran `bash tests/run.sh`: one failure, the known container-only `review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed`; grading the suite is `/codeo:qc`'s.)

**Deviations from the plan:** none. `scripts/gate.sh`'s and `lib/gate-user.sh`'s header comments were updated where they described the changed behaviour, except `scripts/gate.sh:11`, which still reads `${XDG_CONFIG_HOME:-$HOME/.config}` (see Deferred).

**Deferred (not fixed, for `/codeo:qc` or triage):** `scripts/gate.sh:11` header slightly stale on the relative-value rule; `config show` partial output on a later bad key (Notes); no test for a symlinked parent directory or a read through a dangling link; the repeated `[[ ]] && echo present || echo absent` idiom in the Task 1 test; the multi-key test checks only that the file is named, not each key's reason text; the `t_watch_*` "names watch" assertion is weak and the invalid-setting watch test's `sed` rewrites every `"off"` (harmless, the file holds one key); a transiently unreadable config or user file now ends a running `watch` with exit 2 (by decision, documented). No `Ruling:` was needed.

## Log

- 2026-12-20 — implemented: 5 tasks, build ok · cost: codeo 1.4.0 · 65m · sonnet-5-5 599k in + 13.2M cached / 67k out · time: model 65m05s · tools 0m20s · network 0m01s · engineer 0m00s · idle 0m00s · wall 65m26s · on linux-x86_64
