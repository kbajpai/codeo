# Issue #200 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/200 |
| Branch | `feat/200-detect-report-codeo-version-skew` |
| Updated | 2026-11-30 |

## Where this stands

Round 4 is written: verdict clear, forward to `/codeo:close`. Q1 and Q2 are answered (the engineer took the recommended option for each). Build and the full suite pass; no finding is blocking. The non-blocking findings (F24 to F31) and the follow-up issues are listed in round 4.

## Questions

### Q1 — Must `/codeo:init`'s resume, and `lock.sh take`, refuse on a newer codeo's stamp?

**Why it matters:** the first acceptance criterion says an older codeo reading a newer dossier prints one `codeo:` line. The plan scoped the check to `lock.sh verify` (`plan.md` Q1), which `/codeo:plan`, `/codeo:implement`, `/codeo:qc` and `/codeo:close` run first; `/codeo:init` does not. Scenario: a teammate on a newer codeo stashes the issue, and you, on an older one, run `/codeo:init` to resume it. Init reads the stashed dossier, appends the resume line, pushes (`claim.sh --resume`) and only then takes the lock; `lock.sh take` makes no skew check, so the first refusal comes at `/codeo:plan`, after the older codeo has already written into the newer dossier, moved the board card and pushed. This was raised as F4 in rounds 1 and 2 and again by this round's reviewer. If the answer is *yes*, it is a blocking finding and it is `/codeo:plan`'s: the check belongs in `skills/init/SKILL.md`'s resume path (before `claim.sh --resume`), which the plan's footprint does not list, takes the `skill:init` lease and needs a plan round; if *no*, it stays non-blocking, goes to its own issue, and the verdict can be clear.
**Options:** yes, check before init resumes: back to `/codeo:plan` for a new round that adds it (my recommendation if you want the criterion to cover every step that reads a dossier) · no, only `lock.sh verify`; file the init resume gap as its own issue and say so in `docs/handoff.md` (my recommendation if the scope is as planned: init is the one step that runs before a lock exists, and it already warns through `inflight.sh`) · check in `lock.sh take` only (does not stop the resume that happens before it, so not recommended).

**Answer:**
No, only `lock.sh verify`: file the init resume gap as its own issue and say so in `docs/handoff.md`. (Engineer, 2026-11-30: "Go with your picks", the recommended option; recorded by the skill.)

### Q2 — Which pin must `plugin-pin` compare the running plugin with: `plugin.ref` in `.codeo/config.json`, or the project's pin in `.claude/settings.json`?

**Why it matters:** the issue says "`doctor` compares the installed plugin to `plugin.ref`", and the check does exactly that. But `plugin.ref` is written only by the container scripts (`setup --containers`, `codeo-init.sh`) and read only by the dev container; the pin teammates actually install from is `ref` under `extraKnownMarketplaces.codeo.source` in `.claude/settings.json` (`docs/updating.md`, *Moving a project's pin*; `install.sh --scope project`). In a project without containers pinned to `v1.0.9` in `settings.json`, with no `plugin.ref`, `doctor` printed `ok plugin-pin: not pinned` (reproduced by this round's reviewer), so the mismatch the criterion is about goes unreported, and the check's own failure text sends the engineer to edit the settings file it never reads. If the answer is *both*, it is `/codeo:plan`'s (a new task reading `.claude/settings.json`, its tests and docs; `scripts/doctor.sh` and `docs/skills.md` are under no other workflow's lease now); if *`plugin.ref` only*, the code is as asked, the gap is documented and the finding stays non-blocking.
**Options:** `plugin.ref` only, as the issue says; document in `docs/updating.md` and the README that `plugin-pin` checks the container pin and file a follow-up issue for the settings pin (my recommendation: it is what the issue asks for, and a settings-file reader is a design of its own) · read `.claude/settings.json`'s `ref` as well, failing on a mismatch with either: back to `/codeo:plan` · read only the settings pin.

**Answer:**
`plugin.ref` only, as the issue says: document that `plugin-pin` checks the container pin and file a follow-up issue for the settings pin. (Engineer, 2026-11-30: "Go with your picks", the recommended option; recorded by the skill.)


## Notes

Pre-existing and out of scope, recorded once: none load-bearing.


**Round 4 pass so far (no verdict yet, two questions open).** Graded base 90a6c5c12d51a59725728fdeaf13ba3169983c38; `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0); `overlap.sh 200` printed nothing; `scope.sh origin/main HEAD` printed `suite.shell=true`; build `true` exit 0; `bash tests/run.sh` (whole `shell` suite, this pass) printed `all cases passed`, exit 0, 2m21s. `overlap.sh --outside 200` printed `lib/env.sh`, `tests/init.test.sh`, `tests/readme.test.sh` (F5, unchanged, `plan.md` still has no `### Round 2`). Round 3's blocking findings F19 and F20 are fixed and re-checked by hand: an unclosed fence in `issue.md` no longer hides a `9.9.9` stamp in `plan.md`; column-0 `codeo: 2.x` and `codeo: 9.9.9` lines and a bullet under `## Notes` are not read; a `~~~` block containing a backtick line stays open; real writer shapes (CRLF, trailing-space `## Log  `, a stamp ending the line) read back. The independent reviewer (model `opus`) said "Ready to merge: With fixes".

Findings of this pass (classified now so the round can be written as soon as Q1 and Q2 are answered; none of them is blocking on its own):

- F24 — non-blocking, `/codeo:implement`'s. A Log entry wrapped onto an indented continuation line, with ` · cost: codeo <v>` on the continuation, is missed (`dossier-check.sh` joins such lines; `codeo_stamps_of` does not). The protocol allows the wrap but no real dossier has one (none of 499 archived and live dossier files has a cost field on an indented line), so it fails open only on hand-wrapped entries. Join continuation lines inside `## Log` before the match.
- F25 — non-blocking, `/codeo:implement`'s. The refusal for an unreadable stamp ends "update this codeo (docs/updating.md)", while `docs/updating.md`, `docs/handoff.md` and the README say updating does not lift it and the stamp must be corrected; the message should name the real fix.
- F26 — non-blocking, `/codeo:implement`'s. The README's `config-keys` sample (`unknown key baseBrach …; did you mean baseBranch?`) cannot occur: a misspelt required key makes `config` fail first and `config-keys` print `skipped: config is unusable`. Use an optional key in the sample.
- F27 — non-blocking, `/codeo:implement`'s. `README.md` line 420 says doctor "fails a flat key that contains a dot" (not so under the free maps `labelTypes` and `board.statuses`) and still says doctor does not check `resources`, `environment`, `hooks`, `modules`, `models` (it now checks their key names).
- F28 — non-blocking, `/codeo:implement`'s. `config-keys` shows an array element as `suites.[].paralel` with no index or name, and a flat dotted key whose nested path is not known (`"plugin.reff"`) gets no flat-key note.
- F29 — non-blocking, `/codeo:plan`'s (supersedes F17). A non-string `plugin.ref` reads as `not pinned`; `plugin.repo` is used in the install URL without a format check, and `install.sh` installs `kbajpai/codeo` whatever the URL says.
- F30 — non-blocking, `/codeo:implement`'s. `changelog.d/200.md` says a stamp-shaped line in an issue body cannot fake a stamp; `issue.md` embeds the body, and a body with its own column-0 `## Log` heading and Log-shaped bullets would be read. Soften the sentence.
- F4 and F9 are now Q1 and Q2; F5, F8, F11, F23 are as classified in rounds 1 to 3.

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

### Round 3 — 2026-11-30

Graded base: 90a6c5c12d51a59725728fdeaf13ba3169983c38

**Sync and scope.** `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0), so no `Behind:` line. `overlap.sh 200` printed nothing (exit 0). `scope.sh origin/main HEAD` printed `suite.shell=true` after `scope: suite shell needed for unclassified paths:` and the seven paths `.codeo/200/{implement,init,issue,plan,qc}.md`, `README.md`, `changelog.d/200.md`.

**Build.** The `shell` suite's build is `true`: exit 0.

**Suite.** `bash tests/run.sh` (whole `shell` suite, this pass, after the sync): `all cases passed`, exit 0, 2m18s.

**Footprint.** `overlap.sh --outside 200` printed `lib/env.sh`, `tests/init.test.sh` and `tests/readme.test.sh` (exit 0), as in rounds 1 and 2 (F5). `plan.md` still has no `### Round 2`, so it is not blocking by rule.

**Round 2's blocking finding, re-checked by hand this pass.** F12 (blocking in round 2) — fixed by 6cdefa7: `version_skew` now reads `$CODEO_STATE_DIR/done/<N>/*.md` as well (`scripts/lock.sh:308`), the Log stamp `cost: codeo 1.0.14` in an archived dossier reads as `1.0.14`, and `tests/lock-verify.test.sh` has the three archived-dossier cases. F13, F14, F16 and F18 are fixed in fea6ea1, f202656 and c9da29e; this issue's own dossiers and lock carry no stamp that would refuse (`codeo_stamps_of` over `.codeo/200/*.md` and `.codeo/active` printed nothing).

**Criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | An older codeo reading a newer dossier prints one `codeo:` line. | `tests/lock-verify.test.sh` skew cases (lock stamped newer, Log stamped newer, archived dossier stamped newer, equal and older pass, mangled, override, CRLF, prose, fenced example) and `tests/inflight.test.sh` / `tests/overlap.test.sh` skew cases | not met for one input class: stamps are read from every dossier file as one concatenated stream, so an unclosed fence in an earlier file (an issue body copied into `issue.md` that ends inside a code block) hides the stamps of every later file, and the older codeo passes `verify` on a dossier a newer one wrote (F20, reproduced by hand); the lock, a Log stamp in a well-formed dossier and an archived dossier are covered |
| 2 | `doctor` fails on a plugin/pin mismatch and on an unknown config key. | `tests/doctor.test.sh` plugin-pin and config-keys cases; by-hand runs in round 2 | met |
| 3 | Tests cover each case. | `tests/version.test.sh`, `tests/usage.test.sh`, `tests/lock.test.sh`, `tests/lock-verify.test.sh`, `tests/inflight.test.sh`, `tests/overlap.test.sh`, `tests/doctor.test.sh` | met for the cases the criteria name; none covers an unclosed fence in an earlier file, a column-0 stamp line outside the lock, or a development build in `inflight`, `overlap` and `plugin-pin` (F19-F22) |

**Documentation.** The pages the diff touches agree with the code on the refusal, the archived dossier, the development-version rule for `lock.sh` and `usage.sh`, both doctor checks and the flat-key hint. Two statements are untrue: `changelog.d/200.md` says a development version "skips the check", which holds for `lock.sh verify` but not for the warnings in `inflight.sh` and `overlap.sh` (F21), and `docs/handoff.md`, the README troubleshooting entry and `docs/updating.md` say the fix for an unreadable stamp is to correct it "in the lock or in the `## Log` line", which is wrong when the line is in issue text or notes (F19). No added page line carries an issue number or "now".

**Independent review** (reviewer model `opus`, handed the criteria and the diff only): "Ready to merge? With fixes." Its six findings are classified below; I reproduced items 1 to 3 by hand (a newer stamp in `plan.md` after an unclosed fence in `issue.md` printed nothing; `codeo: 2.x` and `codeo: 9.9.9` at column 0 each printed as stamps; a plugin at `1.0.14-dev` warned about a `1.0.13` stamp).

**Findings.**

- **F19 — blocking, `/codeo:implement`'s.** `codeo_stamps_of` applies its column-0 lock rule to every dossier file and its Log rule to any bullet anywhere, not to the lock and to `## Log` only. `issue.md` carries the GitHub issue body verbatim, and notes and QC findings quote locks; a line `codeo: 2.x` or `codeo: 9.9.9` at column 0 outside a fence reads as a stamp, and `lock.sh verify` then refuses with the unreadable-stamp or newer-stamp line, which `--override` does not lift, while the documented fix ("correct the stamp in `.codeo/active` or in the `## Log` line") points at the wrong place. This is the same class as round 2's F15, which round 2 ruled non-blocking as a low-probability false positive; with `issue.md` as a verbatim, user-written source and an issue about codeo itself the likely carrier, and the refusal unoverridable, it is blocking. Fix: the `codeo:` rule reads only the lock's text and the Log rule only lines under `## Log`; callers feed the lock and each dossier file separately.
- **F20 — blocking, `/codeo:implement`'s.** The fence skip added in round 1's fix wave keeps its state across the concatenated files (`cat <dir>/*.md` in `version_skew`, the per-step `git show` loops in `inflight.sh` and `overlap.sh`), and toggles on any fence marker whatever its type or length, so one unclosed fence, or a three-backtick line inside a `~~~` block, hides every later stamp: the check fails open on shared input, which defeats criterion 1. Fix: reset the fence state per file (read each file on its own), and close a fence only with the same character and at least the opener's length. F19's per-file reading is the same change.
- **F21 — non-blocking, `/codeo:implement`'s.** `codeo_skew_warn` does not use `codeo_version_stampable`, so a development build warns about every stamped workflow in `inflight.sh` and `overlap.sh` (reproduced), against the changelog's "skips the check". Guard it like `version_skew`; add a case to each of the two tests.
- **F22 — non-blocking, `/codeo:implement`'s.** `plugin-pin` with a development version such as `1.0.14-dev` gets `?` from the comparison, falls into the "older" branch and tells the engineer to install the pinned release; it should say `ok … cannot verify` (the plugin's version is not a release). The README `plugin-pin` paragraph then needs the case.
- **F23 — non-blocking, `/codeo:plan`'s.** One stray newer stamp (a pre-release run once on a project pinned to an older release) leaves every teammate between the pin and the refusal until the pin moves or the Log lines are edited; `docs/updating.md` mentions moving the pin but not this trap. A design and documentation point for a plan round.
- **F4, F5, F8, F9, F11, F15, F17 (earlier rounds) — non-blocking, unchanged.** F15 is superseded by F19. The reviewer also notes the issue's fourth Key Requirement (a malformed dossier or tracker row is reported, not skipped silently) is not an acceptance criterion; `plan.md` Q5 settled it as already met by `codeo-track.sh` and `dossier-check.sh`.

Blocking findings from earlier rounds: F1, F2 (round 1) and F12 (round 2), all fixed.

**Verdict: back to `/codeo:implement`.** Fix F19 and F20 together (read the lock and each dossier file separately; `codeo:` rule on the lock only, Log rule under `## Log` only, fence state per file and per fence type), with tests for an unclosed fence in an earlier file, a column-0 `codeo:` line in `issue.md`, and a `~~~` block containing a backtick fence line; F21 and F22 are cheap to take in the same round, and F23 and the earlier open findings are for a plan round or follow-up issues.

### Round 4 — 2026-11-30

Graded base: 90a6c5c12d51a59725728fdeaf13ba3169983c38

**Sync and scope.** `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0, again on resuming after the answers), so no `Behind:` line. `overlap.sh 200` printed nothing (exit 0). `scope.sh origin/main HEAD` printed `suite.shell=true` after `scope: suite shell needed for unclassified paths:` and the seven paths `.codeo/200/{implement,init,issue,plan,qc}.md`, `README.md`, `changelog.d/200.md`.

**Build.** The `shell` suite's build is `true`: exit 0.

**Suite.** `bash tests/run.sh` (whole `shell` suite, this pass, after the sync): `all cases passed`, exit 0, 2m21s.

**Footprint.** `overlap.sh --outside 200` printed `lib/env.sh`, `tests/init.test.sh` and `tests/readme.test.sh` (exit 0), as in every round (F5). `plan.md` has no `### Round 2`, so it is not blocking by rule.

**Round 3's blocking findings, re-checked by hand this pass.** F19 and F20 (blocking in round 3) — fixed by ac5ad64 and 23b48a3: an unclosed fence in `issue.md` no longer hides a `9.9.9` stamp in `plan.md` (each file is read on its own); column-0 `codeo: 2.x` and `codeo: 9.9.9` lines and a stamp-shaped bullet under `## Notes` are not read; a `~~~` block containing a backtick line stays open; the lock reader returns only the lock's own `codeo:` line; real writer shapes (CRLF, a `## Log  ` heading with trailing spaces, a stamp ending the line) read back. F21 and F22 are fixed in the same commits. `git diff --summary` over the branch shows no mode change on an existing file.

**Questions answered.** Q1: only `lock.sh verify` refuses, so the init resume gap is not part of this change (it goes to its own issue and `docs/handoff.md` says so). Q2: `plugin-pin` compares `plugin.ref`, as the issue says (the settings pin is a follow-up issue and the docs say which pin is checked).

**Criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | An older codeo reading a newer dossier prints one `codeo:` line. | `tests/lock-verify.test.sh` skew cases (lock stamped newer, Log stamped newer, archived dossier, equal and older pass, mangled, override, CRLF, prose, fenced example, unclosed fence in an earlier file, column-0 `codeo:` text in `issue.md`, development build) and `tests/inflight.test.sh` / `tests/overlap.test.sh` skew cases; by-hand runs above | met — for every step that runs `lock.sh verify` (plan, implement, qc, close), as scoped by `plan.md` Q1 and confirmed by Q1 here; `/codeo:init`'s resume is outside that scope |
| 2 | `doctor` fails on a plugin/pin mismatch and on an unknown config key. | `tests/doctor.test.sh` plugin-pin cases (older and newer pin, non-tag ref, not pinned, development version) and config-keys cases (misspelt, nested, flat dotted, several, free maps), by-hand runs in round 2 | met — the pin is `plugin.ref`, as the issue says and Q2 confirms |
| 3 | Tests cover each case. | `tests/version.test.sh`, `tests/usage.test.sh`, `tests/lock.test.sh`, `tests/lock-verify.test.sh`, `tests/inflight.test.sh`, `tests/overlap.test.sh`, `tests/doctor.test.sh` | met |

**Documentation.** The pages the diff touches agree with the code on the stamp, the refusal, the archived dossier, what is read (the lock's `codeo:` line and each file's `## Log` bullets, outside fences), the development-version rule and both doctor checks. Findings: F26, F27 and F30 below are statements that are wrong or overstated; the two sentences Q1 and Q2 commit the docs to (init's resume is not covered; `plugin-pin` checks the container pin) are not written yet (F31). No added page line carries an issue number or "now".

**Independent review** (reviewer model `opus`, handed the criteria and the diff only): "Ready to merge: With fixes." Its nine findings are classified below.

**Findings.** None is blocking.

- F19, F20 (blocking in round 3) — fixed by ac5ad64 and 23b48a3; F12 (blocking in round 2) — fixed by 6cdefa7; F1, F2 (blocking in round 1) — fixed by 586adc2.
- F24 — non-blocking, `/codeo:implement`'s. A Log entry wrapped onto an indented continuation line, with its cost field on the continuation, is missed by `codeo_stamps_of` (`dossier-check.sh` joins such lines). No real dossier does this (none of 499 archived and live dossier files has a cost field on an indented line); it fails open only on hand-wrapped entries.
- F25 — non-blocking, `/codeo:implement`'s. The refusal for an unreadable stamp ends "update this codeo", while the docs say updating does not lift it and the stamp must be corrected.
- F26 — non-blocking, `/codeo:implement`'s. The README `config-keys` sample (`unknown key baseBrach …; did you mean baseBranch?`) cannot occur: a misspelt required key makes `config` fail first and `config-keys` print `skipped: config is unusable`.
- F27 — non-blocking, `/codeo:implement`'s. `README.md` line 420 says doctor fails a flat key that contains a dot (not so under the free maps) and still lists `resources`, `environment`, `hooks`, `modules`, `models` as unchecked although their key names are now checked.
- F28 — non-blocking, `/codeo:implement`'s. `config-keys` shows an array element as `suites.[].paralel` without an index or name, and a flat dotted key whose nested path is not known gets no flat-key note.
- F29 — non-blocking, `/codeo:plan`'s (supersedes F17). A non-string `plugin.ref` reads as `not pinned`; `plugin.repo` goes into the install URL without a format check and `install.sh` installs `kbajpai/codeo` whatever the URL says.
- F30 — non-blocking, `/codeo:implement`'s. `changelog.d/200.md` says a stamp-shaped line in an issue body cannot fake a stamp; a body with its own column-0 `## Log` heading and Log-shaped bullets, embedded in `issue.md`, would be read.
- F31 — non-blocking, `/codeo:implement`'s. The answers to Q1 and Q2 chose to document the two limits: `docs/handoff.md` should say `/codeo:init`'s resume runs before any lock and is not checked, and `docs/updating.md`, the README and `docs/skills.md` should say `plugin-pin` checks `plugin.ref` (the container pin), not the pin in `.claude/settings.json`, so `ok … not pinned` does not speak for that file. Small enough to ride along with any later change; say so and I route it back now.
- Follow-up issues the answers commit to, not filed here (filing runs through `/codeo:issue` with the engineer): the init resume check (F4, Q1) and a `plugin-pin` that reads the settings pin (F9, Q2). F5 (the footprint in `plan.md` omits `lib/env.sh`, `tests/init.test.sh` and `tests/readme.test.sh`), F8, F11 and F23 are as classified in earlier rounds; they and F24 to F31 are what `/codeo:triage` collects once the dossier is archived.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-11-30 — checked round 1: build and full suite pass, two blocking findings, back to implement · cost: 8m · opus-5-5 454k in + 5.7M cached / 29k out · sonnet-5-5 344k in + 1.5M cached / 9k out
- 2026-11-30 — checked round 2: build and full suite pass, round 1's blocking findings fixed, one new blocking finding, back to implement · cost: 5m · opus-5-5 504k in + 2.5M cached / 19k out · sonnet-5-5 31k in + 2.2M cached / 7k out
- 2026-11-30 — checked round 3: build and full suite pass, round 2's blocking finding fixed, two new blocking findings, back to implement · cost: 4m · opus-5-5 567k in + 2.8M cached / 16k out · sonnet-5-5 29k in + 2M cached / 7k out
- 2026-11-30 — checked round 4: build and full suite pass, round 3's blocking findings fixed, two questions raised (Q1-Q2), no verdict yet · cost: 7m · opus-5-5 665k in + 4.4M cached / 26k out · sonnet-5-5 35k in + 2.9M cached / 8k out
- 2026-11-30 — resumed after Q1-Q2 answered; wrote round 4: build and full suite pass, no blocking finding, clear, forward to close · cost: 13m · opus-5-5 665k in + 4.4M cached / 26k out · sonnet-5-5 41k in + 5.2M cached / 16k out
