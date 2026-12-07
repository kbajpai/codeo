# Issue #301 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/301 |
| Branch | `docs/301-document-every-codeo-variable-code` |
| Updated | 2026-12-07 |

## Where this stands

Round 2 graded clear: the round-1 blocking finding (F1) is fixed, all six criteria are met, and nothing blocking remains. Four non-blocking findings are recorded. No question is open. Next: `/codeo:close`.

## Questions

None.

## Notes

- Suite `shell`: `bash tests/run.sh` exits 1 on this host, in `tests/init.test.sh` only (`fail image: the image was built from a different Dockerfile than this clone's … rebuild it with codeo home --rebuild`). The same file, run in a detached worktree of `origin/main` in this pass, exits 1 with the same `FAIL: doctor's fail lines are not just the ruleset rows, plugin-pin and plugin-allow` and the same `fail image` line, so the failure is the host's stale image, not this change. Everything else in the suite passes.
- No shared environment is configured (`.environment.resource` absent), so there is no `#### Environment` block.
- Pre-existing, mentioned once: the suite's `paths` in `.codeo/config.json` do not list `README.md`, `install.sh` or `tools/**`, which `tests/env-docs.test.sh` scans; a change to only one of those would not select the suite. Not a finding against this change.

## Outcome

### Round 1 — 2026-12-07

**Commands and output (this pass).**

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0.
- `overlap.sh 301`: no output, exit 0. `overlap.sh --outside 301`: no output, exit 0 (no path outside the footprint).
- `scope.sh origin/main HEAD`: `suite.shell=true`, because of unclassified paths (`.codeo/301/*.md`, `changelog.d/301.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`).
- Build, suite `shell`: `true`, exit 0.
- Test, suite `shell`: `bash tests/run.sh`, exit 1; the only line `failed: init.test.sh` (see Notes). `bash tests/env-docs.test.sh`: `all cases passed`, exit 0. `bash tools/man-embed.sh --check`: exit 0. `bash scripts/containers.sh --check`: every line `ok`, exit 0.
- Mutation check, in a detached worktree of `HEAD` (removed afterwards): appending `: "${CODEO_ZZ_QC_PROBE:-}"` to `scripts/usage.sh` gives `FAIL case_every_variable_read_is_documented_or_allowlisted: CODEO_ZZ_QC_PROBE is read by the code but not documented; document it, or add it to tests/env-allow.tsv with a reason`, exit 1.

Graded base: 472c62ddded64d714625ac643033320075f09099

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| `codeo serve --help` lists `CODEO_SERVE_HOME` and `CODEO_SERVE_PORT` under ENVIRONMENT | met | `bash .devcontainer/codeo serve --help` prints both under ENVIRONMENT; `case_serve_variables_are_in_help_and_page` and `tests/codeo-help.test.sh:234` pin them |
| `codeo.1` lists the same two variables, and `tests/manpage.test.sh` passes | met | `.devcontainer/codeo.1:204,207` and the template; `bash tests/run.sh manpage` passes in the suite run |
| `CODEO_SERVE_DIR` appears in `docs/` and `.devcontainer/README.md` | met | `docs/setting-up.md:106`, `.devcontainer/README.md:341` |
| Each of the five variables is documented or on the allowlist with a reason | met | `CODEO_PLUGIN_URL` in `docs/setting-up.md`; the other four are rows of `tests/env-allow.tsv` with a reason each (see F1 for the wording of the `CODEO_PLUGIN_URL` sentence) |
| A new test fails on an undocumented, non-allowlisted read; passes on the fixed tree; a temporary variable makes it fail | met | `tests/env-docs.test.sh`: passes on the tree; fails with `CODEO_ZZ_QC_PROBE` in the mutation check above |
| The existing doc-drift tests still pass | met | the suite run: every file passes except `init.test.sh`, which fails identically on `origin/main` |

**Documentation check.** The pages the diff moves are `docs/setting-up.md` (two paragraphs), `.devcontainer/README.md` (one section), `codeo serve --help` and `codeo.1`. The defaults they state match the code (`codeo-serve.sh:146,569`, `home-launch.sh:116`, `codeo-init.sh:28`). None of the added lines says "now", "no longer" or names an issue. One sentence is untrue for a fork (F1). No wiki module, no diagram.

**Independent review** (model `opus`, given the criteria alone): all six criteria met; one Important finding (F1), five Minor (F2-F6 below). In its words: "Ready to merge: With fixes."

**Findings.**

- **F1 — blocking — `/codeo:plan`'s.** `docs/setting-up.md:129` says `CODEO_PLUGIN_URL` is the git URL the release is looked up and cloned from and to "set it to use a mirror or a fork". Cause (read in the code): with only `CODEO_PLUGIN_URL` set to a fork, `scripts/codeo-init.sh:219` finds the fork's newest tag, but `:225` writes `plugin.repo` from `CODEO_PLUGIN_REPO` (default `kbajpai/codeo`), so the config pins the upstream repository at the fork's tag. The same variable also drives the plugin-pin lookup in `scripts/setup.sh:67,76` and `scripts/doctor.sh:118`, which the sentence does not say. The code is as the plan says: the plan's Task 3, Step 3 mandated the "mirror or a fork" wording, so the wording is the plan's to correct. Needed: say a mirror (a URL serving the same repository's tags), say a fork also sets `CODEO_PLUGIN_REPO`, and name the pin lookups the variable also reaches; then `bash tests/run.sh env-docs` and `links` still pass.
- **F2 — non-blocking — `/codeo:implement`'s.** The scan in `tests/env-docs.test.sh` sees only `$CODEO_X` and `${CODEO_X…}`: a read written as `((schema > CODEO_SCHEMA))` (`scripts/doctor.sh:52`), `[[ -v CODEO_X ]]` or `${!name}` is seen only when the name also appears with a `$` elsewhere; the skills' embedded bash is not scanned. No real read is missed today. Already parked in `implement.md`; state the limits in the test's header comment or widen the pattern.
- **F3 — non-blocking — `/codeo:implement`'s.** Three allowlist reasons name fewer readers than there are: `CODEO_CONTAINERENV` and `CODEO_DOCKERENV` omit `.devcontainer/scripts/role.sh`, `CODEO_EXTENSION_POINTS` omits `scripts/doctor.sh`. True but incomplete.
- **F4 — non-blocking — `/codeo:implement`'s.** `CODEO_SERVE_PORT` is described as "read by serve install" (help text and `codeo.1`); `cmd_authorize` (`codeo-serve.sh:633`, run over SSH by `serve add`) reads it too through `conf_inputs`. `authorize` is an internal verb, so the text is defensible.
- **F5 — non-blocking — `/codeo:implement`'s.** Commit `7226fff`'s message says both the `CODEO_NO_MAN_PAGE` and `CODEO_ASSUME_YES` rows now say a user's environment can set them; only the first row does.
- **F6 — non-blocking — pre-existing.** The suite `paths` gap in Notes. Not filed here: it is the configuration's, not this change's.

No issue was filed from this pass.

**Routing.** F1 is blocking and the plan's, so the change returns to `/codeo:plan` for a round 2 that corrects the sentence; F2-F5 can ride the same round (a handful of lines in `tests/env-docs.test.sh`, `tests/env-allow.tsv`, and the help text/man page templates, which then needs the stamp and `man-embed` flow again).

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-07

**Commands and output (this pass).**

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0.
- `overlap.sh 301`: no output, exit 0. `overlap.sh --outside 301`: no output, exit 0 (no path outside the footprint, which is blocking from this round on, and there is none).
- `scope.sh origin/main HEAD`: `suite.shell=true`, because of unclassified paths (`.codeo/301/*.md`, `changelog.d/301.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`).
- Build, suite `shell`: `true`, exit 0.
- Test, suite `shell`: `bash tests/run.sh`, exit 1; the only failure line is `failed: init.test.sh`, with `fail image: the image was built from a different Dockerfile than this clone's … rebuild it with codeo home --rebuild`. Every other test file passed. The diff touches no Dockerfile (`git diff origin/main...HEAD --name-only | grep -ci dockerfile` prints 0), and round 1 reproduced the same failure on `origin/main`, so it is the host's stale image.
- `bash tests/env-docs.test.sh`: `all cases passed`, exit 0.
- Mutation check, on a `git archive HEAD` copy (removed afterwards): appending `echo "${CODEO_ZZ_QC2_PROBE:-}"` to `scripts/meta.sh` gives `FAIL case_every_variable_read_is_documented_or_allowlisted: CODEO_ZZ_QC2_PROBE is read by the code but not documented; document it, or add it to tests/env-allow.tsv with a reason`, exit 1. The reviewer's own mutation (`${CODEO_ZZ_UNDOC:-}` in `scripts/meta.sh`, and `$CODEO_YY_BARE` in a new `hooks/` file) also failed with exit 1.
- `bash .devcontainer/codeo serve --help` prints `CODEO_SERVE_HOME` and `CODEO_SERVE_PORT` under ENVIRONMENT.
- Plugin and invariants overlays: `qc invariants-extra` and `qc wiki-rules` both exit 3 (none configured).

Graded base: 472c62ddded64d714625ac643033320075f09099

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| `codeo serve --help` lists `CODEO_SERVE_HOME` and `CODEO_SERVE_PORT` under ENVIRONMENT | met | the `serve --help` output above; `case_serve_variables_are_in_help_and_page` and `tests/codeo-help.test.sh:234` pin them |
| `codeo.1` lists the same two variables, and `tests/manpage.test.sh` passes | met | `.devcontainer/codeo.1:204-209` and the template; `manpage.test.sh` passes in the suite run |
| `CODEO_SERVE_DIR` appears in `docs/` and `.devcontainer/README.md` | met | `docs/setting-up.md:106`, `.devcontainer/README.md:341` |
| Each of the five variables is documented or on the allowlist with a reason | met | `CODEO_PLUGIN_URL` at `docs/setting-up.md:129`; the other four are rows of `tests/env-allow.tsv` with a reason each |
| A new test fails on an undocumented, non-allowlisted read; passes on the fixed tree; a temporary variable makes it fail | met | `tests/env-docs.test.sh` passes on the tree; fails on the mutation above |
| The existing doc-drift tests still pass | met | the suite run: every file passes except `init.test.sh`, a stale-image failure that is not this change |

**Documentation check.** The `CODEO_PLUGIN_URL` sentence now says a mirror serves the same repository's tags, a fork sets `CODEO_PLUGIN_REPO`, and `/codeo:setup` and `/codeo:doctor` look the pin up at the same URL; the reviewer checked it against `codeo-init.sh:28,219,225`, `lib/codename.sh:87-101`, `setup.sh:67` and `doctor.sh:118`. The serve defaults match `codeo-serve.sh:412,569` and `home-launch.sh:116-131`. None of the added lines says "now", "no longer" or names an issue. No wiki module, no diagram.

**Independent review** (model `opus`, given the criteria alone): all six criteria met; no Critical or Important finding; three Minor. In its words: "Ready to merge: Yes."

**Findings.**

- F1 (blocking in round 1) — fixed by `978ecc7`; the sentence is now accurate for a mirror and a fork.
- F2 (non-blocking in round 1) — fixed by `01f838e`: the header comment lists the forms the scan does not see, and a case fails when the scan matches nothing.
- F3 (non-blocking in round 1) — fixed by `01f838e`: the three reasons name every reader.
- F5 (non-blocking in round 1) — fixed by `01f838e`: the `CODEO_ASSUME_YES` reason says a user's environment can set it.
- F4 — non-blocking — `/codeo:implement`'s: "read by serve install" for `CODEO_SERVE_PORT` is incomplete, because `conf_inputs` also reads it for `codeo serve authorize` (`codeo-serve.sh:633`). Carried from round 1; `authorize` is an internal verb.
- F6 — non-blocking — pre-existing: the suite `paths` gap in Notes. Not this change's.
- F7 — non-blocking — `/codeo:implement`'s: the header comment of `tests/env-docs.test.sh` (lines 19-20) says a name "in a comment" is not a read, but a `$CODEO_X` inside a comment, or inside the embedded man page in `.devcontainer/codeo`, is counted (`scripts/intake.sh:38`). It only makes the test stricter, so nothing is missed.
- F8 — non-blocking — `/codeo:implement`'s: `CODEO_SERVE_HOME`'s description omits that `codeo-pool.sh:77` keeps its `known_hosts` files there too. True as written, and it matches the existing `docs/setting-up.md` wording.

Also parked by `/codeo:implement`, not raised again: "at the same URL" is exact for `setup` and `doctor` only when `CODEO_PLUGIN_URL` is set.

No issue was filed from this pass. No shared environment is configured, so there is nothing to release.

**Routing.** No blocking finding. The non-blocking ones (F4, F6, F7, F8) are recorded for `/codeo:triage` and do not hold the change.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-07 — graded round 1: back to /codeo:plan, 1 blocking, 5 non-blocking · cost: codeo 1.1.0 · 6m · opus-5-5 333k in + 4.5M cached / 24k out · sonnet-5-5 244k in + 559k cached / 2k out
- 2026-12-07 — graded round 2: clear, 0 blocking, 4 non-blocking · cost: codeo 1.1.0 · 7m · opus-5-5 184k in + 2.1M cached / 15k out · sonnet-5-5 118k in + 550k cached / 5k out
