# Issue #200 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/200 |
| Branch | `feat/200-detect-report-codeo-version-skew` |
| Updated | 2026-11-30 |

## Where this stands

Round 1 is written and routed back to `/codeo:implement`: two blocking findings (F1, F2). Build, the full suite and the three acceptance criteria's tests pass for what they cover; the two findings are inputs those tests do not cover.

## Questions

None.

## Notes

Pre-existing and out of scope, recorded once: none load-bearing.

## Outcome

### Round 1 — 2026-11-30

Graded base: 90a6c5c12d51a59725728fdeaf13ba3169983c38
Behind: merged 1 commit(s) from origin/main before grading

**Sync and scope.** `sync-main.sh --abort-on-conflict` printed `sync-main: merged origin/main (1 commit(s))` (exit 0; the merge brought in #249: `.devcontainer/Dockerfile`, `CONTRIBUTING.md`, `docs/container-templates.md`, `tests/containers.test.sh`, none touched by this branch). `overlap.sh 200` printed nothing (exit 0). `scope.sh origin/main HEAD` printed `suite.shell=true`, after `scope: suite shell needed for unclassified paths:` and the six paths `.codeo/200/*.md`, `README.md`, `changelog.d/200.md`.

**Build.** The `shell` suite's build is `true`: exit 0.

**Suite.** `bash tests/run.sh` (whole `shell` suite, after the sync): `all cases passed`, exit 0, 2m17s.

**Footprint.** `overlap.sh --outside 200` printed three paths the footprint in `plan.md` does not list: `lib/env.sh`, `tests/init.test.sh`, `tests/readme.test.sh` (exit 0). See F5.

**Criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | An older codeo reading a newer dossier prints one `codeo:` line. | `tests/lock-verify.test.sh` cases `skew: lock stamped newer`, `skew: dossier Log stamped newer, lock unstamped`, `skew: --override does not lift it` (exactly one stderr line, exit 1); `tests/inflight.test.sh` and `tests/overlap.test.sh` skew cases for other workflows | met — for the steps that run `lock.sh verify` (plan, implement, qc, close); `/codeo:init`'s resume reads a stashed dossier with no check (F4, non-blocking) |
| 2 | `doctor` fails on a plugin/pin mismatch and on an unknown config key. | `tests/doctor.test.sh` `doctor_plugin_pin_fails_on_an_older_or_newer_pin`, `doctor_config_keys_names_a_misspelt_key_with_its_nearest_known_key`, `doctor_config_keys_reaches_into_arrays_of_objects` | not met for one input class: a config with the flat dotted keys `"plugin.ref"` and `"models.subagent"` prints `ok plugin-pin: not pinned` and `ok config-keys: every key is known` (reproduced in a scratch repo, F2); a mismatch and a misspelt or nested unknown key do fail |
| 3 | Tests cover each case. | `tests/version.test.sh`, `tests/usage.test.sh`, `tests/lock.test.sh`, `tests/lock-verify.test.sh`, `tests/inflight.test.sh`, `tests/overlap.test.sh`, `tests/doctor.test.sh` | met for the cases the criteria name; no test covers a flat dotted key (F2) or the pin-newer-than-pin interaction (F1) |

**Documentation.** `README.md`, `docs/dossier.md`, `docs/handoff.md`, `docs/updating.md`, `docs/skills.md` and `skills/doctor/SKILL.md` describe the stamp, the refusal and both doctor checks; no added page line uses an issue number or "now". Two claims are untrue or contradictory: `docs/updating.md` says to install the pinned release "or a newer one" while doctor fails any difference from the pin (F1), and three pages say the fix for a stamp that is not X.Y.Z "is the same" as for a newer one, when no update lifts it (F6).

**Independent review** (reviewer model `opus`, handed the criteria and the diff only): "Ready to merge? With fixes." Its eleven findings are classified below; it ran focused tests only and dispatched no subagent.

**Findings.**

- **F1 — blocking, `/codeo:implement`'s.** `scripts/doctor.sh:79` fails `plugin-pin` on any difference and always tells the engineer to install the pinned release. When the running plugin is newer than `plugin.ref`, that is a downgrade, and the lock and Log lines the engineer's own newer codeo wrote then fail `lock.sh verify` (`update this codeo to <X> or newer`). Scenario: pin v1.0.13, Alice runs 1.0.14 and works the issue, doctor says install v1.0.13, she does, and every later step on the issue stops; upgrading again fails doctor again. `docs/updating.md` says "the release the project's `plugin.ref` pins, or a newer one", which doctor then rejects. The behaviour (fail on any difference) is the engineer's decision in `plan.md` Q3; the defect is the advice. A pin that is behind the running plugin should say to move `plugin.ref` forward, not to downgrade, and the page should agree. Root cause read from `doctor.sh:63-80` and `lock.sh`'s `version_skew`; no debugging needed.
- **F2 — blocking, `/codeo:implement`'s.** `scripts/doctor.sh` (the `config-keys` path derivation) joins path segments with `.`, so a flat top-level key named `plugin.ref` or `models.subagent` is indistinguishable from the nested key and passes. The README's config table writes keys in dotted form, so writing them flat is the likely mistake, and it is the one `config-keys` exists to catch (a key nobody reads is ignored). Reproduced here: a config with `"plugin.ref":"v9.9.9"` and `"models.subagent":"haiku"` printed `ok plugin-pin: not pinned` and `ok config-keys: every key is known`. Fix by comparing path arrays, or by rejecting a key that itself contains a `.`, with a test.
- **F3 — non-blocking, `/codeo:implement`'s.** The stamp reader (`lib/version.sh`) takes any matching line of any `.codeo/<N>/*.md`, fenced examples included, so a dossier of a codeo-on-codeo issue that quotes the lock example from `docs/handoff.md` would read as a newer stamp. Reading only `## Log`, outside fences, would close it.
- **F4 — non-blocking, `/codeo:plan`'s.** `/codeo:init`'s resume of a stashed dossier written by a newer codeo has no skew check; `lock.sh take` has none either, so the refusal comes at `/codeo:plan`, after init has added the assignee, moved the board card and pushed a resume line. The plan scoped the check to `lock.sh verify` (`plan.md` Q1); worth its own issue.
- **F5 — non-blocking, `/codeo:plan`'s.** `lib/env.sh` (the pointer to `lib/config-keys.tsv`), `tests/init.test.sh` and `tests/readme.test.sh` are real parts of this change and are missing from `files:` in `plan.md`'s footprint, where only a new plan round can add them. Not blocking on a first-round plan.
- **F6 — non-blocking, `/codeo:implement`'s.** `README.md`, `docs/updating.md` and `docs/handoff.md` say that for a stamp that is not X.Y.Z "the fix is the same" (update codeo); no codeo can read a hand-mangled stamp such as `1.0`, so the fix there is to correct the dossier line.
- **F7 — non-blocking, `/codeo:implement`'s.** The install command in doctor's `plugin-pin` failure always names `kbajpai/codeo`, whatever `plugin.repo` says (`scripts/setup.sh` keeps a fork's repo).
- **F8 — non-blocking, `/codeo:plan`'s.** `plugin-pin` and the stamps read `plugin.json`'s version, which has lagged a tag before (`install.sh` acknowledges it). Inherent to the plan's choice of source.
- **F9 — non-blocking, `/codeo:implement`'s.** `doctor` reads `plugin.ref` from `.codeo/config.json`, which only the container scripts read, while teammates install from `ref` in `.claude/settings.json`; the pin teammates actually use is not the one checked, and the failure text points at the page about the other. The issue text names `plugin.ref`, so the code does what was asked; whether the check should also read the settings file is a question for a follow-up.
- **F10 — non-blocking, `/codeo:implement`'s.** `lib/version.sh:4` calls the lock line the "leading" one; `take` writes it after `host:`. `changelog.d/200.md` line 2 says every `## Log` line opens its cost with the stamp, which is not so for `cost: unavailable` or an unreadable version.
- **F11 — non-blocking, `/codeo:plan`'s.** `skills/implement`, `qc`, `plan` and `close` say "each line it prints is an overlap" about `overlap.sh` and `inflight.sh` and say nothing of the new stderr `codeo:` warning; changing them needs per-skill edits the plan did not include.

Blocking findings from earlier rounds: none.

**Verdict: back to `/codeo:implement`.** Fix F1 (what `plugin-pin` and `docs/updating.md` advise when the running plugin is newer than the pin) and F2 (a flat dotted key must fail `config-keys`, with a test); F3, F6, F7 and F10 are cheap to take in the same round, and F4, F5, F8, F9 and F11 are for a plan round or follow-up issues.

## Log

- 2026-11-30 — checked round 1: build and full suite pass, two blocking findings, back to implement · cost: 8m · opus-5-5 454k in + 5.7M cached / 29k out · sonnet-5-5 344k in + 1.5M cached / 9k out
