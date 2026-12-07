# Issue #301 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/301 |
| Branch | `docs/301-document-every-codeo-variable-code` |
| Updated | 2026-12-07 |

## Where this stands

Planned. Q1-Q3 are answered and the plan is approved; see ## Outcome. Next: /codeo:implement.
the code reads 61 `CODEO_*` variables, and 24 of them (not 5) are in no documentation page, so the
new test cannot pass on the issue's list alone. Q1-Q3 decide what the test counts as "documented",
what happens to the 19 variables the issue does not name, and how far the test reaches. The draft
waits for all three.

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

### Footprint

```
files:      tests/env-docs.test.sh, tests/env-allow.tsv, tests/codeo-help.test.sh, tests/manpage.test.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, docs/setting-up.md, .devcontainer/README.md, changelog.d/301.md, docs/plans/2026-12-07-document-codeo-variables-301.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-07 — Q1-Q3 raised · cost: codeo 1.1.0 · 1m · fable-5-2 87k in + 582k cached / 6k out
- 2026-12-07 — planned: docs/plans/2026-12-07-document-codeo-variables-301.md · cost: codeo 1.1.0 · 7m · fable-5-2 97k in + 922k cached / 11k out · sonnet-5-5 135k in + 1.5M cached / 21k out
