# Issue #489 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/489 |
| Branch | `feat/489-support-reversible-per-user-switch` |
| Updated | 2026-12-19 |

## Where this stands

Round 1 is built: all six tasks of `docs/plans/2026-12-19-per-user-gate-mode-switch-489.md` are done, committed and pushed, each through a task review, and the branch had one whole-branch review and one fix wave. Nothing is open. One plan gap is recorded below (`docs/setting-up.md` is changed but not in the plan's footprint). Next is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-19 — will be filed as its own issue, from the home checkout with `/codeo:issue` (the role check refuses it in an issue container): `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails in this container (wants exit 15, gets 127; the case puts an `rm` shim first on `PATH`). It fails the same way on `7751f36`, the commit before any work on #489, so it is not caused by this change; the rest of the suite passed when last run.
- 2026-12-19 — will be filed as its own issue, from the home checkout with `/codeo:issue`: hardening of the per-user file that the whole-branch review found and the plan does not cover: a relative `XDG_CONFIG_HOME` is used as given (the XDG spec says to ignore it), `config set` replaces a symlinked `gate.json` with a regular file, and two concurrent `config set` calls for different keys can drop one (the write is atomic, the read-modify-write is not locked).

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-19-per-user-gate-mode-switch-489.md` (committed `7751f36`) |
| Commits | `e431636`, `cc13d7e`, `a4d0d7b`, `d4fd7ae`, `6a585cb`, `49b66a4`, `d5c1260`, `fd44686` |
| Build | the `shell` suite's build command is `true`: exit 0 |
| Environment | none configured: no lease taken, no deploy |

**Built, by task.**
1. `lib/gate-user.sh` and `gate.sh config set|unset|show|get`: the per-user file `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json`, keyed by lowercase `<owner>/<name>`, for `mode`, `macHost`, `macMode`, `prReview`; invalid JSON or the wrong shape is refused by every verb and left untouched, a bad value is repaired by `unset`; `tests/run.sh` and `tests/fixtures/gate-lib.sh` isolate the user file; `tests/gate-user.test.sh`.
2. `gate_settings` layers user, then repo, then default (`CODEO_GATE_MAC_HOST` first for `macHost`); `settings --sources` and `status` show the source (`env`, `user`, `repo`, `default`); the merging-run refusal names `codeo gate config set mode local`.
3. `scripts/doctor.sh` takes the effective mode from `gate.sh config get mode`: it decides the `gate` row and the ruleset skip (` (your user setting)` appended when the user's own setting made it `local`); an unusable user file prints one `fail gate` row; `tests/doctor-3.test.sh` and `tests/fixtures/doctor-lib.sh`.
4. The `codeo gate` help and man page, edited in the two templates and regenerated (`tools/man-embed.sh`, `containers.sh --stamp`, `--force`; stamps `codeo` 135 and `codeo.1` 61); `.devcontainer/README.md`; `tests/codeo-help.test.sh`.
5. Documentation: `docs/gate.md` (new "Switching modes, per user" section with the precedence flowchart and a coexistence sequence diagram, the rewritten "Turning off the GitHub workflows"), `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, and `docs/setting-up.md`.
6. `changelog.d/489.md` and the `lib/env.sh` header comment.

**Documentation pages changed:** the ones in task 5 above.

**Deviations from the plan, and why.**
- `docs/setting-up.md` was changed (its doctor-row paragraph said the rows depended on `gate.mode` alone and contradicted `docs/gate.md`) but is neither in the plan's documentation list nor in its footprint, so `overlap.sh --outside 489` prints it. The plan needs `docs/setting-up.md` added to the `files:` line of its footprint before `/codeo:qc`'s `qc-verdict` check; this step does not edit `plan.md`.
- `settings --sources` annotates the five lines in place (`mode=local (user)`), where the Q7 option text said "appends"; the plan's draft and the engineer's approval use the in-place form.
- Task 4 needed one fix round: the help and man page listed three sources and omitted `env` (`macHost` under `CODEO_GATE_MAC_HOST`). Fixed in `6a585cb`.
- The whole-branch review's one fix wave (`fd44686`): `gate_layer` no longer uses a temp file (it leaked one per call with a corrupt user file; a test pins an empty `TMPDIR`), a stale comment above doctor's `gate` row, and a guessed pronoun and a double-backtick span in `docs/gate.md`.

**Test state.** The tasks' covering suites pass (`gate`, `doctor`, `doctor-3`, `readme`, `skills`, `env-docs`, `changelog`, `codeo-help`, `manpage`, `man-embed`, `template-manifest`, `containers`) and `bash tools/shellcheck.sh` exits 0 at the pinned 0.11.0. The whole suite was run once before the fix wave and failed in one case only, the unrelated `review.test.sh` case in the notes; the full suite is `/codeo:qc`'s to run.

**Parked minor findings, for `/codeo:qc`'s triage** (left on purpose by the whole-branch review): the root of `null`, `false` or an empty file reports "invalid JSON" instead of "expected an object"; `config get` with a missing `repo.owner` or `repo.name` returns "absent"; `stat -c %a` in `tests/gate-user.test.sh` is GNU-only; no test for `config unset colour`; a few strictness gaps in the coexistence, status and invalid-file tests; doctor's `config get mode` call merges stderr into the value and ignores exits other than 0, 1 and 2; no doctor test for a user value `"mode":"bogus"` and the host is not exercised through doctor; two small wording points in `troubleshooting.md` and `CONTRIBUTING.md`.

## Log

- 2026-12-19 — built: docs/plans/2026-12-19-per-user-gate-mode-switch-489.md, 6 tasks — 1 fix round (task 4), 1 whole-branch review and fix wave; `/codeo:issue` refused by the role check (two follow-ups noted, not filed) · cost: codeo 1.4.0 · 70m · sonnet-5-5 1.1M in + 26.1M cached / 142k out · time: model 56m45s · tools 3m41s · network 0m03s · engineer 9m44s · idle 0m00s · wall 70m13s · on linux-x86_64
