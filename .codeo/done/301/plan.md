# Issue #301 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/301 |
| Branch | `docs/301-document-every-codeo-variable-code` |
| Updated | 2026-12-07 |

## Where this stands

Round 2 planned. Q4 is answered and the round-2 plan is approved; see `## Outcome` (`### Round 2`). Next: `/codeo:implement`.

## Questions

### Q1 — Which files count as "the docs" for the new test, and is one mention enough?

**Why it matters:** it sets how many variables fail the test on day one. I propose that a variable
is documented when its name appears in any one of: `docs/*.md` (not `docs/plans/`), `README.md`,
`.devcontainer/README.md`, `.sbx/README.md`, `.devcontainer/codeo.1`. A script's own `--help` does
not count (the issue treats `CODEO_SERVE_DIR`, which is only in `home-launch.sh --help`, as
undocumented). Under this rule 24 variables are undocumented. The stricter reading, that a variable
must be under `docs/` itself, adds 8 more that today are only in `.devcontainer/README.md` or
`.sbx/README.md` (`CODEO_CHECKOUT`, `CODEO_GITCONFIG_WAIT`, `CODEO_HOST`, `CODEO_SBX`,
`CODEO_SBX_IMAGE`, `CODEO_TRACK_NOW` among them), each needing a new line under `docs/` or an
allowlist entry.
**Options:** any one of the five places (recommended) · must be under `docs/` · any one place, and `--help` counts too.

**Answer:**
Any one of the five places (recommended). (engineer: "Go with picks", 2026-12-07)

### Q2 — 19 undocumented variables are not named in the issue. Allowlist them all here, or document the user-facing ones too?

**Why it matters:** the test must pass on the fixed tree, so each needs a doc line or an allowlist
entry in this change. The list is under `## Notes`. By my reading 17 are internal (test seams such
as `CODEO_TODAY` and `CODEO_DOCKERENV`, or values the scripts set for themselves such as
`CODEO_PLUGIN_ROOT`) and belong on the allowlist whatever the answer. Two are tuning knobs a user
could reasonably set: `CODEO_SERVE_LOCK_TRIES` and `CODEO_SERVE_LOCK_SLEEP` (how long
`codeo serve` waits for its lock). The issue puts docs changes beyond its named variables out of
scope, so documenting those two widens it slightly; allowlisting them records them as internal.
**Options:** allowlist all 19, each with its reason (recommended; stays inside the issue's scope) · allowlist the 17, document the two lock knobs in `.devcontainer/README.md` · allowlist all 19 and file a follow-up issue to review which deserve docs.

**Answer:**
Allowlist all 19, each with its reason (recommended). (engineer: "Go with picks", 2026-12-07)

### Q3 — Should the new test also catch the bug behind the first two criteria (a variable in the docs but missing from `--help` and the man page)?

**Why it matters:** the docs-or-allowlist test the issue asks for would not have caught
`CODEO_SERVE_HOME` and `CODEO_SERVE_PORT`: both are in `docs/setting-up.md`, so that test passes
while `codeo serve --help` and `codeo.1` still omit them. I will add fixed assertions for those two
names either way. A general check ("every variable a command's script reads and documents is in
that command's ENVIRONMENT") is a second, larger test: it needs a map from each `codeo` command to
the scripts it runs, and would likely surface more gaps to fix in this change.
**Options:** fixed assertions for the two serve variables only (recommended) · add the general help/man check here · fixed assertions here, general check as a follow-up issue.

**Answer:**
Fixed assertions for the two serve variables only (recommended). (engineer: "Go with picks", 2026-12-07)

### Q4 — Which of QC's non-blocking findings (F2-F5) ride round 2 with the F1 fix?

**Why it matters:** F1 alone is one sentence in `docs/setting-up.md`. Each extra item adds files to the round, and F4 alone adds the template, stamp and `man-embed` cycle again. What I would do with each:
- F2 (the scan misses reads written without `$`, through `[[ -v … ]]` or `${!name}`): state the limits in the header comment of `tests/env-docs.test.sh` and add one assertion that the real tree yields at least one read. I would not widen the pattern: matching bare `CODEO_X` would count assignments as reads.
- F3 (three allowlist reasons omit a reader): add `role.sh` to the `CODEO_CONTAINERENV` and `CODEO_DOCKERENV` rows and `doctor.sh` to `CODEO_EXTENSION_POINTS`.
- F4 (`CODEO_SERVE_PORT` "read by serve install", though the internal `authorize` verb reads it too): leave as it is. `authorize` is not a verb a user runs, and changing it costs another stamp of `codeo` and `codeo.1`.
- F5 (commit `7226fff`'s message says the `CODEO_ASSUME_YES` row mentions the user's environment; it does not): a pushed commit message is not rewritten; make the row say it instead.
**Options:** F1 plus F2, F3 and F5 as described, F4 left (recommended: three small files, no template cycle) · F1 only, the rest left for `/codeo:triage` · F1 plus all four, F4 reworded to "read by serve install and by the authorize step of serve add".

**Answer:**
F1 plus F2, F3 and F5 as described, F4 left (recommended option). (engineer: "Go with your picks", 2026-12-07)

## Notes

Settled by this step, not asked (intake left it to `/codeo:plan`): the five leftover variables.

| Variable | Class | Reason |
|---|---|---|
| `CODEO_PLUGIN_URL` | user-facing, document | the git URL releases are looked up in and fetched from; how a mirror or private host is named. Goes beside `CODEO_PLUGIN_REPO` in `docs/container-templates.md` or `docs/installing.md` |
| `CODEO_PLUGIN_BASE` | internal, allowlist | stands in for `https://github.com`; `lib/codename.sh` says tests point it at local bare repositories |
| `CODEO_ASSUME_YES` | internal, allowlist | set by `codeo-init.sh --yes`; the flag is the interface |
| `CODEO_NO_MAN_PAGE` | internal, allowlist | `codeo` sets it when it calls itself, so the inner call does not install the man page |
| `CODEO_INIT_FETCHED` | internal, allowlist | `codeo-init.sh` sets it before re-running from its fetched clone, to stop a second fetch |

The 19 variables read by code, absent from every page in Q1's proposed set, and not named in the
issue: `CODEO_CONTAINERENV`, `CODEO_DOCKERENV`, `CODEO_EXTENSION_POINTS`, `CODEO_MEMINFO`,
`CODEO_MOUNTINFO`, `CODEO_OS_RELEASE`, `CODEO_PLUGIN_ROOT`, `CODEO_PLUGINS_FILE`,
`CODEO_PROC_VERSION`, `CODEO_PROJECT_ROOT`, `CODEO_PROMPT_TTY`, `CODEO_SCHEMA`,
`CODEO_SERVE_LOCK_SLEEP`, `CODEO_SERVE_LOCK_TRIES`, `CODEO_SSH_DIR`, `CODEO_SSHD_KEY`,
`CODEO_TEST_BASH_VERSION`, `CODEO_TODAY`, `CODEO_TRACK_TTY`.

Calls I am making unless told otherwise:

- "The code" the test scans is `scripts/`, `lib/`, `hooks/`, `.devcontainer/` (scripts and `codeo`),
  `.sbx/*.sh`, `install.sh` and `tools/`. Not `tests/` (test-only variables), not
  `templates/containers/` (rendered copies of the same scripts), not `examples/`. `tools/` adds
  `CODEO_RELEASE_RAW_BASE` and `CODEO_RELEASE_TEST_CMD`, both test seams of `tools/release.sh`, to the allowlist.
- A "read" is `$CODEO_X` or `${CODEO_X…}`; a name that is only assigned, or only appears in a comment or a heredoc terminator (`CODEO_MAN_PAGE`), is not.
- The allowlist is a file, `tests/env-allow.tsv`, one `name<TAB>reason` row per variable, like `tests/plugin-allow.tsv`. The test also fails on a row with an empty reason and on a row whose variable the code no longer reads, so the list cannot rot.
- The help and man page edits are made in `templates/containers/.devcontainer/` as well, with the template stamps and the embedded man page (`tools/man-embed.sh`) brought back in step.

Round 2, settled by this step (not asked): the corrected `CODEO_PLUGIN_URL` sentence. It says the variable is the git URL the release is looked up and cloned from, for a mirror of the same repository; that a fork sets `CODEO_PLUGIN_REPO` (which is what `codeo-init.sh` writes as `plugin.repo`); and that `/codeo:setup` and `/codeo:doctor` use the same URL when they look the plugin pin up (`setup.sh:67,76`, `doctor.sh:118`).

No other workflow is in flight (`inflight.sh --except 301`), so there is no overlap to raise yet.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-07-document-codeo-variables-301.md` (unstaged, awaiting the engineer's commit) |
| Shape | a plan under `docs/plans/`; no reference doc, no standing decision |

**Decisions.** "Documented" means a whole-word mention in `docs/*.md`, `README.md`, `.devcontainer/README.md`, `.sbx/README.md` or `codeo.1`; a script's own `--help` does not count (Q1). The 19 variables the issue did not name, plus `CODEO_RELEASE_RAW_BASE` and `CODEO_RELEASE_TEST_CMD`, are allowlisted with reasons in `tests/env-allow.tsv`, including the two serve lock knobs (Q2). The serve variables get fixed assertions in `tests/codeo-help.test.sh` and `tests/manpage.test.sh`, not a general help-versus-reads check (Q3). The test fails on stale allowlist rows, so the list cannot rot.

**Intake question resolved here.** `CODEO_PLUGIN_URL` is user-facing and gets documented; `CODEO_PLUGIN_BASE`, `CODEO_ASSUME_YES`, `CODEO_NO_MAN_PAGE` and `CODEO_INIT_FETCHED` are internal and allowlisted.

**Rejected.** Requiring mentions under `docs/` itself; counting `--help` as documentation; documenting the two lock knobs; a follow-up issue for a general help check.

**Documentation pages changed.** `docs/setting-up.md` (two paragraphs), `.devcontainer/README.md` (one section). Man page and `codeo serve --help` via the templates.

**Finding for the implementer.** `tests/codeo-help.test.sh:234` pins serve's exact ENVIRONMENT set and changes with Task 2.

### Round 2

2026-12-07
(send-back from qc.md round 1)

| | |
|---|---|
| Plan | `docs/plans/2026-12-07-document-codeo-variables-301-round-2.md` (unstaged, awaiting the engineer's commit) |
| Shape | a plan under `docs/plans/`, after round 1's (precedent: the `-round-2` plans for #194 and #259) |

**Decisions.** F1 (blocking, the round-1 plan's wording): the `CODEO_PLUGIN_URL` sentence is corrected to say the variable is for a mirror of the same repository, that a fork sets `CODEO_PLUGIN_REPO`, and that `/codeo:setup` and `/codeo:doctor` use the same URL for the plugin-pin lookup. Q4: F2 (the scan's limits stated in the test header, plus a case that fails when the scan finds nothing), F3 (three allowlist reasons name every reader) and F5 (the `CODEO_ASSUME_YES` row says a user's environment can set it) ride the round; F4 (`CODEO_SERVE_PORT` "read by serve install") is left, because the other reader is an internal verb and rewording means another stamp and `man-embed` cycle; F6 (the suite `paths` gap) is pre-existing and not this change's.

**Rejected.** Widening the scan's pattern to bare `CODEO_X` (it would count assignments as reads); F1 alone with everything else left for `/codeo:triage`; all four with F4 reworded.

**Documentation pages the plan changes.** `docs/setting-up.md`, one sentence. No help text, man page or template this round.

### Footprint

```
files:      tests/env-docs.test.sh, tests/env-allow.tsv, tests/codeo-help.test.sh, tests/manpage.test.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, docs/setting-up.md, .devcontainer/README.md, changelog.d/301.md, docs/plans/2026-12-07-document-codeo-variables-301.md, docs/plans/2026-12-07-document-codeo-variables-301-round-2.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-07 — Q1-Q3 raised · cost: codeo 1.1.0 · 1m · fable-5-2 87k in + 582k cached / 6k out
- 2026-12-07 — planned: docs/plans/2026-12-07-document-codeo-variables-301.md · cost: codeo 1.1.0 · 7m · fable-5-2 97k in + 922k cached / 11k out · sonnet-5-5 135k in + 1.5M cached / 21k out
- 2026-12-07 — Q4 raised (round 2, send-back from qc.md round 1) · cost: codeo 1.1.0 · 0m · fable-5-2 271k in + 319k cached / 1k out
- 2026-12-07 — planned round 2: docs/plans/2026-12-07-document-codeo-variables-301-round-2.md · cost: codeo 1.1.0 · 39m · fable-5-2 278k in + 917k cached / 4k out · sonnet-5-5 32k in + 1.2M cached / 9k out
