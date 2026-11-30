# Issue #200 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/200 |
| Branch | `feat/200-detect-report-codeo-version-skew` |
| Updated | 2026-11-30 |

## Where this stands

Round 2 is written and routed back to `/codeo:implement`: one blocking finding (F12, the skew check does not read an archived dossier); the two blocking findings of round 1 are fixed and re-checked. Build and the full suite pass.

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

### Round 2 — 2026-11-30

Graded base: 90a6c5c12d51a59725728fdeaf13ba3169983c38

**Sync and scope.** `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0), so no `Behind:` line. `overlap.sh 200` printed nothing (exit 0). `scope.sh origin/main HEAD` printed `suite.shell=true` after `scope: suite shell needed for unclassified paths:` and the seven paths `.codeo/200/{implement,init,issue,plan,qc}.md`, `README.md`, `changelog.d/200.md`.

**Build.** The `shell` suite's build is `true`: exit 0.

**Suite.** `bash tests/run.sh` (whole `shell` suite, this pass, after the sync): `all cases passed`, exit 0, 2m17s.

**Footprint.** `overlap.sh --outside 200` printed `lib/env.sh`, `tests/init.test.sh` and `tests/readme.test.sh` (exit 0): the same three paths as round 1 (F5). `plan.md` has no `### Round 2` yet, so this is still not blocking by rule.

**Round 1's blocking findings, re-checked by hand this pass** (scratch repos, real `scripts/doctor.sh` and `lib/version.sh`):
- F1 (blocking in round 1) — fixed by 586adc2: with `plugin.ref` `v0.0.1` (running 1.0.13) doctor prints `fail plugin-pin: this plugin is 1.0.13 but plugin.ref pins 0.0.1; the pin is behind, so move it forward instead of downgrading: set plugin.ref in .codeo/config.json and ref under extraKnownMarketplaces.codeo.source in .claude/settings.json to v1.0.13 and commit (see docs/updating.md, Moving a project's pin)` and no install command; with `v99.0.0` and `plugin.repo` `acme/codeo` it prints the install command naming `acme/codeo`; an equal pin prints `ok plugin-pin: this plugin is 1.0.13, as plugin.ref pins`.
- F2 (blocking in round 1) — fixed by 586adc2: a config with the flat keys `"plugin.ref"` and `"models.subagent"` prints `fail config-keys: unknown key models.subagent (misspelt, or written for a newer codeo); "models.subagent" is a flat key, nest it as models → subagent, unknown key plugin.ref …`; a dotted key under `labelTypes` still prints `ok config-keys: every key is known`.
- F3 (fixed by 586adc2): a fenced `codeo: 99.0.0` and a fenced Log-shaped line yield no stamp, an unfenced stamp after the fence still reads `1.0.13`. F6, F7 and F10 are fixed in 586adc2 and 9e6de4e.

**Criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | An older codeo reading a newer dossier prints one `codeo:` line. | `tests/lock-verify.test.sh` cases `skew: lock stamped newer`, `skew: dossier Log stamped newer, lock unstamped`, `skew: --override does not lift it`, the CRLF and prose cases and the fenced-example case; `tests/inflight.test.sh` and `tests/overlap.test.sh` for other workflows | not met for one input: `lock.sh verify` reads `.codeo/<N>/*.md` only, so a dossier archived under `.codeo/done/<N>/` while its pull request waits is not read, and `/codeo:close`'s own `verify` passes over a newer codeo's stamps (F12); the live dossier and the lock are covered |
| 2 | `doctor` fails on a plugin/pin mismatch and on an unknown config key. | `tests/doctor.test.sh` `doctor_plugin_pin_fails_on_an_older_or_newer_pin`, the config-keys cases for a misspelt, nested, flat dotted and several unknown keys, and the by-hand runs above | met |
| 3 | Tests cover each case. | `tests/version.test.sh`, `tests/usage.test.sh`, `tests/lock.test.sh`, `tests/lock-verify.test.sh`, `tests/inflight.test.sh`, `tests/overlap.test.sh`, `tests/doctor.test.sh` | met for the cases the criteria name; none covers an archived dossier (F12) |

**Documentation.** The pages the diff touches describe the stamp, the refusal, both doctor checks and the new advice, and agree with `scripts/doctor.sh` and `scripts/lock.sh`, with two exceptions: the doctor paragraph in `docs/skills.md` still lists "plugin pin" a second time among what runs only for container projects, and a sentence about the flat dotted key follows the `plugin-pin` sentence so that "It" reads as that check (F18). No added page line carries an issue number or "now".

**Independent review** (reviewer model `opus`, handed the criteria and the diff only): "Ready to merge? With fixes." Its nine findings are classified below; its point 9 (the changelog line overstating the stamp) is not raised, because the `resumed:` lines `init` writes end with `usage.sh`'s cost like every other Log line, and the one Log-adjacent line without a cost, the override line from `lock.sh`, is not a Log entry of a skill.

**Findings.**

- **F12 — blocking, `/codeo:implement`'s.** `version_skew` in `scripts/lock.sh` reads `$CODEO_STATE_DIR/active` and `$CODEO_STATE_DIR/<N>/*.md` only. Once `/codeo:close` opens the pull request, the dossier lives under `.codeo/done/<N>/` (`skills/close/SKILL.md` names `.codeo/done/<N>/close.md` while the pull request waits) and `close` runs `lock.sh verify` again at its step 0; `local_init` in the same script already looks in both places. Scenario: Alice on 1.0.14 opens the pull request, Bob on 1.0.13 takes the workflow over and runs `/codeo:close` to route a review round; his lock says 1.0.13, `.codeo/<N>/` does not exist, so `verify` passes and the older codeo reads and writes the newer dossier with no `codeo:` line. Fix: also read `done/<N>/*.md` (one helper for the issue's dossier directory, live else archived), with a test.
- **F13 — non-blocking, `/codeo:implement`'s.** When this plugin's own version is not exactly X.Y.Z (a development build such as `1.0.14-dev`), `usage.sh` and `lock.sh take` write it as a stamp, every teammate then gets the unreadable-stamp refusal for it, and the author's own `verify` refuses their own lock naming a good stamp. Released versions are all X.Y.Z. Fix: treat an own version that is not X.Y.Z like an unreadable one (no stamp written, no check).
- **F14 — non-blocking, `/codeo:implement`'s.** The fence skip in `lib/version.sh` toggles only on a line starting with three backticks; a `~~~` fence or a fence indented by up to three spaces is not skipped, so a Log-shaped example inside one reads as a stamp.
- **F15 — non-blocking, `/codeo:implement`'s.** The Log pattern matches a bullet anywhere in a dossier, not only under `## Log`, while `docs/dossier.md` and `docs/handoff.md` say only Log lines are read.
- **F16 — non-blocking, `/codeo:implement`'s.** The "nest it as" hint for a flat dotted key drops the key's parent path (`{"environment": {"hooks.start": …}}` suggests `hooks → start`) and does not check that the nested form is a known key.
- **F17 — non-blocking, `/codeo:plan`'s.** A `plugin` value of the wrong type (`"plugin": "v1.0.13"`, a numeric `plugin.ref`) reads as `not pinned` and passes `config-keys`, which checks names, not types; no check in the plan covers value types.
- **F18 — non-blocking, `/codeo:implement`'s.** The `docs/skills.md` doctor paragraph names "plugin pin" twice, the second time among what only a project with container scripts gets, and a misplaced "It also fails a flat dotted key" sentence (see Documentation above).
- **F4, F5, F8, F9, F11 (from round 1) — non-blocking, unchanged and not blocking.** F4 is raised again by the reviewer as the second gap on criterion 1: `/codeo:init`'s resume has no skew check and `lock.sh take` has none, so an older codeo can resume a newer dossier and only `/codeo:plan` refuses. The plan scoped the check to `lock.sh verify` (`plan.md` Q1), so it is the plan's; file it as its own issue. F5 (the footprint omits `lib/env.sh`, `tests/init.test.sh`, `tests/readme.test.sh`), F8 (`plugin.json` can lag a tag), F9 (`doctor` reads `plugin.ref`, not the `.claude/settings.json` pin) and F11 (the skills do not mention the new stderr warning) are as classified in round 1.

Blocking findings from earlier rounds: F1 and F2, both fixed (above).

**Verdict: back to `/codeo:implement`.** Fix F12 (read the archived dossier under `done/<N>` in the skew check, with a test); F13, F14, F15, F16 and F18 are cheap to take in the same round; F4, F5, F8, F9, F11 and F17 are for a plan round or follow-up issues.

## Log

- 2026-11-30 — checked round 1: build and full suite pass, two blocking findings, back to implement · cost: 8m · opus-5-5 454k in + 5.7M cached / 29k out · sonnet-5-5 344k in + 1.5M cached / 9k out
- 2026-11-30 — checked round 2: build and full suite pass, round 1's blocking findings fixed, one new blocking finding, back to implement · cost: 5m · opus-5-5 504k in + 2.5M cached / 19k out · sonnet-5-5 31k in + 2.2M cached / 7k out
