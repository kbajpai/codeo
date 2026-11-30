# Issue #200 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/200 |
| Branch | `feat/200-detect-report-codeo-version-skew` |
| Owner | kbajpai |
| Updated | 2026-11-30 |

## Where this stands

Round 1. Q1-Q8 answered; the plan is written (docs/plans/2026-11-30-version-skew-200.md, unstaged) and the skill:doctor lease is held.
Done at this step; next is /codeo:implement.

## Questions

### Q1 — When a codeo reads a lock or dossier stamped by a newer codeo, does it refuse or only warn?

**Why it matters:** the acceptance criterion says "prints one `codeo:` line" and does not say what
happens next. *Refuse* puts the check in `lock.sh verify`, which every skill already runs at step 0
and already treats exit 1 as "print the line and stop": no skill file changes, and nobody can miss
the line, but an engineer one patch release behind a teammate cannot work on that issue until they
update. *Warn* prints the line and carries on: nobody is blocked, but the skills say "on exit 0
carry on", so each skill's step 0 has to be edited to relay the line, or it is lost in tool output.
**Options:** refuse, exit 1 (my recommendation: the whole point is that mixed versions stop failing
quietly, and the fix is one update command the line names) · warn and carry on · refuse on a
major/minor difference, warn on a patch difference.

**Answer:**
Refuse, exit 1, from `lock.sh verify`. (Engineer, 2026-11-30: "Go with your picks", the recommended option; recorded by the skill.)

### Q2 — Which readers make that check: only this workflow's own files, or other workflows' dossiers too?

**Why it matters:** `lock.sh verify` reads this checkout's `.codeo/active` and `.codeo/<N>/*.md`.
`inflight.sh` and `overlap.sh` also read *other* issues' `plan.md` from their pushed branches, and
a footprint written by a newer codeo is exactly where a changed regex would bite. Covering them
adds a check and tests to two more scripts; there it could only be a warning on stderr (a newer
teammate must not stop my unrelated plan), which `/codeo:plan` would quote like its existing
`overlap: skipping` warning.
**Options:** own workflow only, in `lock.sh verify` · also `inflight.sh` and `overlap.sh`, as a
non-fatal `codeo:` line per newer workflow (my recommendation) · you name others.

**Answer:**
Own workflow in `lock.sh verify`, plus a non-fatal `codeo:` line per newer workflow from `inflight.sh` and `overlap.sh`. (Engineer, 2026-11-30: "Go with your picks", the recommended option; recorded by the skill.)

### Q3 — What does `doctor` compare for the plugin/pin check, and what when `plugin.ref` is not a release tag?

**Why it matters:** `plugin.ref` may be a tag or a branch. I would compare the `version` in the
running plugin's own `.claude-plugin/plugin.json` (the plugin that is actually executing `doctor`)
with `plugin.ref` minus its leading `v`, and fail on any difference, newer or older. A branch ref
such as `main` has no version to compare. `install.sh` already notes that a tag's `plugin.json`
may not have been bumped, though the release checklist and `tests/codeo-command.test.sh` now hold
the two together.
**Options for a non-tag ref:** `ok plugin-pin: cannot verify, plugin.ref is not a vX.Y.Z tag` (my
recommendation, matching the `superpowers` check's "cannot verify") · fail, a pin must be a release
tag. **Options for no `plugin` key at all:** `ok plugin-pin: not pinned` (my recommendation; the
key is optional) · fail.

**Answer:**
Compare the running plugin's `plugin.json` version with `plugin.ref` minus `v`, fail on any difference. A non-tag ref is `ok … cannot verify`; no `plugin` key is `ok … not pinned`. (Engineer, 2026-11-30: "Go with your picks", the recommended option; recorded by the skill.)

### Q4 — How deep does the unknown-key check go?

**Why it matters:** top-level only catches `enviroment` but not `board.gateProjct` or
`environment.hooks.preflght`, which are the misspellings that silently disable a gate. Checking
every documented level means `doctor` carries the full key list from `lib/env.sh`'s header
(one table, tested against that header so the two cannot drift), and that an older codeo reading a
config with a legitimately new key fails `doctor` too, with a message that says "misspelt, or
written for a newer codeo".
**Options:** every documented level, with `board.statuses` and `labelTypes` left as free maps (my
recommendation) · top level only.

**Answer:**
Every documented level, `board.statuses` and `labelTypes` left as free maps, the key table tested against `lib/env.sh`'s header. (Engineer, 2026-11-30: "Go with your picks", the recommended option; recorded by the skill.)

### Q5 — Key requirement 4, "a malformed dossier or tracker row is reported, not skipped silently": which skips are in scope?

**Why it matters:** this requirement has no acceptance criterion, and the example the issue quotes
is already loud: `codeo-track.sh` prints `track: tracking comment … has a malformed row (…) and was
left untouched` and exits 3, and `dossier-check.sh` fails malformed dossiers. The skips that are
still silent are: `inflight.sh` dropping an `Updated` or `## Log` date that does not parse,
`live.sh` dropping a malformed heartbeat, and `intake.sh` dropping a malformed `since` on a lease
wait. Each one made loud is a stderr line, a test, and a doc sentence.
**Options:** all three print one `codeo:` line on stderr and carry on · none: the requirement is
already met, say so in the plan and leave these alone (my recommendation, they are not version
skew) · none here, and I file the three as one follow-up issue through `/codeo:issue` · you name
which.

**Answer:**
None: the requirement is already met by `codeo-track.sh` and `dossier-check.sh`; the plan says so and leaves the three date skips alone. (Engineer, 2026-11-30: "Go with your picks", the recommended option; recorded by the skill.)

### Q6 — Do `install.sh` and the host `codeo` command change, or does `doctor` alone report the mismatch?

**Why it matters:** audit finding C7 says `install.sh` installs the highest release tag and ignores
`plugin.ref`, and the host scripts refresh only on a manual `codeo update`. The key requirements
and acceptance criteria name only `doctor`, and automatic upgrades are out of scope. Making
`install.sh` default to the project's pin when run inside a project, or making host `codeo`
compare its `CODEO_VERSION` with the pin, each adds a task with its own tests and touches the
`.devcontainer/` and `templates/` copies.
**Options:** `doctor` only; its fail line names the command that installs the pinned version (my
recommendation) · also `install.sh` defaults to `plugin.ref` inside a project · also host `codeo`
prints one line when its version differs from the pin · both.

**Answer:**
`doctor` only; its fail line names the command that installs the pinned version. `install.sh` and the host `codeo` do not change. (Engineer, 2026-11-30: "Go with your picks", the recommended option; recorded by the skill.)

### Q7 — This plan overlaps #243 on `exclusive:skill:doctor` and `scripts/doctor.sh`: sequence, coordinate or re-scope?

**Why it matters:** #243 (branch `feat/243-show-codeo-meta-s-host`, assignee kbajpai, step qc,
round 1 sent back to `/codeo:implement`) has `exclusive:skill:doctor` in its footprint and has
changed `scripts/doctor.sh`, `tests/doctor.test.sh`, `skills/doctor/SKILL.md`, `docs/skills.md`,
`README.md` and `.devcontainer/README.md`. This plan adds two checks to `scripts/doctor.sh`, their
cases to `tests/doctor.test.sh`, and the check list in `skills/doctor/SKILL.md` and
`docs/skills.md`. #243 reshapes `doctor`'s output into tables, so two branches editing the same
`report` calls will not merge cleanly. The footprint is not drafted yet; this is raised early
because the overlap is certain.
**Options:** take the `skill:doctor` lock behind #243, so this plan's `doctor` tasks are written
against #243's merged output (my recommendation; the lock replaces *sequence after* for an
exclusive resource) · proceed and coordinate · re-scope: this issue keeps the stamp and reader
check, and the two `doctor` checks move to a new issue.

**Answer:**
Take the `skill:doctor` lock behind #243; the `doctor` tasks are written against #243's merged output. (Engineer, 2026-11-30: "Go with your picks", the recommended option; recorded by the skill.)

### Q8 — The footprint overlaps #243 on five paths; Q7 settled the lock, but how do these paths proceed?

`overlap.sh` reads the footprint and finds #243 (branch `feat/243-show-codeo-meta-s-host`, assignee
kbajpai, step qc, sent back to `/codeo:implement`) changing `glob:README.md`, `glob:docs/skills.md`,
`glob:scripts/doctor.sh`, `glob:skills/doctor/SKILL.md` and `glob:tests/doctor.test.sh`. Q7 raised the same
workflow before the footprint existed, with the paths spelled differently, so this is the same overlap
in the form `overlap.sh` reads.

**Why it matters:** *sequence after #243* means Tasks 6-8 (and the `README.md` and `docs/skills.md` edits
in them) start only once #243's `doctor` output has merged, which is what the `skill:doctor` lock
already enforces; Task 5's `README.md` edit is in a different section from #243's and can run beside it.
*Proceed and coordinate* means both branches edit those files at once and the second to merge rebases.
*Re-scope* drops Tasks 6-8 into a new issue.
**Options:** sequence after #243 for Tasks 6-8, proceed and coordinate for Task 5 (my recommendation,
and it is what Q7 chose) · proceed and coordinate for everything · sequence after #243 for everything ·
re-scope.

**Answer:**
Sequence after #243 for Tasks 6-8, proceed and coordinate for Task 5. (Engineer, 2026-11-30: "Go with your picks", the recommended option; recorded by the skill.)

## Notes

**The request as I read it.** Three things make mixed codeo versions fail quietly, and each gets a
loud line: (1) nothing records which codeo wrote a lock or dossier, so an older reader cannot know
it is behind; (2) `doctor` checks only the config schema, never the running plugin against
`plugin.ref`; (3) `config.json` keys nobody reads are ignored, so a misspelt key does nothing.

**How it works today.** The version lives in `.claude-plugin/plugin.json` (`1.0.13`) and in
`CODEO_VERSION` in the host `codeo` command; no script under `scripts/` or `lib/` reads either.
`lock.sh` writes `.codeo/active` as `key: value` lines. Dossier files are written by the skills
from the shape in `docs/dossier.md`, a header table of `Issue`, `Branch`, `Owner`, `Updated`.
`doctor.sh` prints one `ok|fail <check>: <detail>` line per check. `lib/env.sh`'s header is the
only list of config keys.

**Calls I intend to make unless you correct them** (none needs an answer):

- The version has one reader: a `codeo_version` function in `lib/`, printing `plugin.json`'s
  `version`, exposed to skills as `config.sh version`.
- (Changed at drafting: the dossier stamp is not a header row and `dossier-check.sh` is unchanged. Every `## Log`
  line carries it, through `usage.sh`'s output, so no skill file changes; the next bullet is superseded.)
- The lock gains a `codeo: <version>` line, written by `lock.sh`. A dossier gains a `Codeo` row in
  its header table, written by the skill that writes the file, updated to the writer's version
  whenever the file is written.
- A lock or dossier with no stamp was written before this change: it is read as older, silently.
  `dossier-check.sh` reports a missing `Codeo` row as drift, never FAIL, so archived dossiers
  still pass.
- Versions compare numerically field by field (`1.0.9` is older than `1.0.13`). A stamp that is
  not `X.Y.Z` is reported with the same one line as a newer one.
- One line per invocation however many files are newer, naming the newest stamp, this codeo's
  version and the update command.
- `doctor` gets two new checks, `plugin-pin` and `config-keys`, each one line like the others.
- One pull request. A plan under `docs/plans/`, no standing reference doc: `docs/dossier.md`,
  `docs/handoff.md`, `docs/skills.md`, `docs/updating.md` and `README.md` get the documentation
  tasks.
- A truly older codeo (1.0.13 and before) cannot be made to print anything; the criterion holds
  from the release that ships this onwards.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-11-30-version-skew-200.md` (unstaged, for the engineer to review and commit) |
| Shape | A plan under `docs/plans/`, eight tasks; no standing reference doc |
| Lease | `skill:doctor` taken on 2026-11-30 after #243 merged (`468d32b`) |

**Decisions.**
- A stamp is a version a codeo wrote into a file. `usage.sh`, which every skill already runs for its `## Log` line, opens its output with `codeo <version>`, so every Log line records its writer; `lock.sh take` writes a `codeo:` line into the lock. `lib/version.sh` holds the version, the comparison and the reader.
- Q1: `lock.sh verify` refuses a newer or unreadable stamp with one `codeo:` line, exit 1, and `--override` does not lift it. Q2: `inflight.sh` and `overlap.sh` warn once per newer workflow, never fatal.
- Q3: `doctor`'s `plugin-pin` compares the running plugin's `plugin.json` version with `plugin.ref`; a non-tag ref is `ok … cannot verify`, no `plugin` key is `ok … not pinned`. Q4: `config-keys` checks every documented level against `lib/config-keys.tsv`, `board.statuses` and `labelTypes` free.
- Q5: the malformed-row requirement is already met (`codeo-track.sh`, `dossier-check.sh`); the date skips in `inflight.sh`, `live.sh` and `intake.sh` are left alone. Q6: `install.sh` and the host `codeo` do not change.
- Q7, Q8: `skill:doctor` locked behind #243; Tasks 6-8 were written against its merged output (`doctor.sh --markdown`, the table) and Task 5's `README.md` edit ran beside it.

**Rejected.** A `Codeo` row in every dossier header (eight skill edits and a stamp that goes stale); warn-only on skew; top-level-only key check; a pin-aware `install.sh`; making the three silent date skips loud.

**Documentation the plan changes.** `docs/dossier.md` (the Log line), `docs/handoff.md` (the lock, the fifth check), `docs/updating.md` (*Version skew*), `docs/skills.md` (doctor's checks), `README.md` (troubleshooting, doctor checks and samples), `skills/doctor/SKILL.md` (description), `changelog.d/200.md`.

**Intake questions resolved.** None: init's *Open at intake* was empty. No issue filed; no optional skill unavailable.

### Footprint

```
files: lib/version.sh, lib/config-keys.tsv, scripts/usage.sh, scripts/lock.sh, scripts/inflight.sh, scripts/overlap.sh, scripts/doctor.sh, skills/doctor/SKILL.md, tests/version.test.sh, tests/usage.test.sh, tests/lock.test.sh, tests/lock-verify.test.sh, tests/inflight.test.sh, tests/overlap.test.sh, tests/doctor.test.sh, docs/dossier.md, docs/handoff.md, docs/updating.md, docs/skills.md, README.md, changelog.d/200.md, docs/plans/2026-11-30-version-skew-200.md
wiki: none
exclusive: skill:doctor
sequenced: locked — skill:doctor behind #243 (Q7); after #243 — Tasks 6-8 edit the doctor files it reshapes (Q8); beside #243 — Task 5 edits README.md in another section (Q8)
```


## Log

- 2026-11-30 — Q1-Q7 raised · cost: 1m · fable-5-2 73k in + 530k cached / 6k out
- 2026-11-30 — Q1-Q7 answered, plan drafted for review · cost: 6m · fable-5-2 83k in + 827k cached / 12k out · sonnet-5-5 117k in + 823k cached / 19k out
- 2026-11-30 — plan approved and written; footprint committed; overlap with #243 raised as Q8 · cost: 8m · fable-5-2 83k in + 827k cached / 12k out · sonnet-5-5 123k in + 2M cached / 24k out
- 2026-11-30 — Q8 answered; footprint recommitted; skill:doctor lease refused (held by #243), wait recorded · cost: 9m · fable-5-2 83k in + 827k cached / 12k out · sonnet-5-5 127k in + 2.4M cached / 26k out
- 2026-11-30 — re-invoked: skill:doctor still leased to #243, still waiting · cost: 0m · fable-5-2 144k in + 195k cached / 956 out
- 2026-11-30 — planned: docs/plans/2026-11-30-version-skew-200.md · cost: 11m · fable-5-2 145k in + 364k cached / 1k out · sonnet-5-5 21k in + 832k cached / 2k out
