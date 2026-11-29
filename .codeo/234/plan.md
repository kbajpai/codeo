# Issue #234 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/234 |
| Branch | `docs/234-release-v1-0-13-once` |
| Updated | 2026-11-29 |

## Where this stands

Planned and approved: `docs/plans/2026-11-29-release-v1-0-13.md` (unstaged). Q1-Q3 are answered, nothing is open, `overlap.sh 234` printed nothing and no lease is held. The next step is `/codeo:implement`, once the plan is reviewed and committed.

What exploration found:
- **The gate is met.** #233 closed 2026-11-29T14:23:40Z. `origin/main` is `c3d483f`, six issues past `v1.0.12`: #193, #198, #220, #224, #227, #233. `inflight.sh --except 234` printed `no other workflow in flight`; #198's PR (#237) has merged, so it ships in this release (see Q2).
- **The release PR keeps the v1.0.12 shape.** It is cut from `origin/main` in a worktree on `release/v1.0.13`, because `qc-verdict` fails a head that carries a live dossier. This branch carries the plan, the dossier and the pin (`.codeo/config.json`); `/codeo:close` opens its PR after the tag exists.
- **The version moves dry-run clean** (scratch clone of `c3d483f`): `plugin.json`, both `CODEO_VERSION=` lines and, new since v1.0.12, the `.TH` line of both `codeo.1` copies go to `1.0.13` (the `.TH` date is already `2026-11-29`). In `README.md` and `docs/updating.md` every `1.0.12` becomes `1.0.13` and then every `1.0.11` becomes `1.0.12`, in one `sed` call per file. In `tests/install.test.sh` the same two substitutions, skipping `t_bad_version_usage` and taking only the ordering stub `v1.0.13` to `v1.0.14` in `t_latest_is_highest_release`. `install.sh:61`'s help example (`--version v1.0.12`) is the latest-release stub too and moves to `v1.0.13`.
- **The changelog assembles with no fold.** `main` has no `## Unreleased` section; `bash tools/changelog.sh assemble v1.0.13 2026-11-29` exits 0 and writes nine bullets (#193 one, #198 four, #220 one, #224 one, #227 one, #233 one), `Config schema: 1 (unchanged)`, and a **caution**: `Safe to bump mid-workflow: no — a workflow mid-triage or mid-issue keeps its old-named file; finish or restart it first` (from #198), with `Shared state:` naming the changed `.codeo/intake/` names.
- **Assembly breaks one test.** `bash tests/run.sh` on the dry-run ends `failed: quickstart.test.sh`: `case_changelog_fragment_exists` reads `changelog.d/233.md`, which the assembly deletes. Reading `bash tools/changelog.sh cat` instead (the form `CONTRIBUTING.md` names, and the fix v1.0.12 made for `tests/meta-skill.test.sh`) passes in the scratch clone; the full suite was not re-run with it. This puts `tests/quickstart.test.sh` in the footprint.
- **README audit** (a read-only agent compared the README with the code changed since v1.0.12; I re-read the lines it cites). `bash tests/readme.test.sh` passes today.

| | README | What the code does |
|---|---|---|
| M1 | l.666: `codeo update` "ends with `updated codeo, its four scripts and its man page`" and prints `downloading`/`downloaded` for each | `cmd_update` (`templates/containers/.devcontainer/codeo:1299-1324`) prints the man page's `downloading`/`downloaded`/`installing`/`installed` lines and that closing line only when the page was installed; otherwise the line is `updated codeo and its four scripts`. The note has two more causes than the README names (`HOME is not set`, `could not install the man page into <dir>`). `.devcontainer/README.md:116` already says it right. |

| | Omission | Where it belongs |
|---|---|---|
| O1 | #233: the README never says `codeo --help`, `codeo help <command>`, `codeo <command> --help`, `man codeo` (nor the `MANPATH` hint), nor that a usage error exits 2 with a `Try 'codeo --help'` line | the paragraph at l.310 ("On the host the command also starts and finishes an issue…"). `.devcontainer/README.md:137-184` and `docs/quickstart.md:75-97` already cover it. |
| O2 | #198: `/codeo:close` archives and un-archives through `scripts/archive.sh`, which refuses (one `archive: …` line, exit 1, nothing touched) when the source is missing or untracked or the destination exists | the `It writes` bullet of `/codeo:close` (l.391), and a Troubleshooting line. |
| O3 | #198: triage and cleanup run files are `.codeo/intake/{triage,cleanup}/<date>.<login>.md` (a second run that day `.2`), `/codeo:triage` resumes only the caller's own run, an old unowned `<date>.md` is never resumed, and the ledger never lets a `deferred` or `fix named` row replace a firmer one | the `/codeo:triage` and `/codeo:cleanup` rows (l.729-730) or l.719. Only `new-<slug>.<login>` (l.337) is covered today. |

## Questions

### Q1 — Which of the README findings does the release PR fix?

**Why it matters:** you asked for the README to be updated with this release. M1 is a sentence the code contradicts, so it is in whatever you pick. O1-O3 are true statements the README leaves out, each one prose no test guards (`tests/readme.test.sh` pins headings, leads and link targets, not these sentences), in a release PR that is otherwise mechanical; picking more adds one documentation task each to Task 3 and widens the PR's diff beyond the version files.
**Options:**
- **M1 only.**
- **M1 plus O1** (how to get help and the man page, the headline of this release).
- **M1 plus O1, O2 and O3** (everything the release introduced; older omissions are not fixed, as for v1.0.11 and v1.0.12).

*Recommendation:* the third. All three omissions come from work in this release, #233's help and man page and #198's names, and a reader of the release's README should find them. Whichever you pick, `README.md` is the only page edited; the other pages already say it.

**Answer:**
Go with the recommendation: M1 plus O1, O2 and O3, in `README.md` only (engineer, in the conversation, 2026-11-29: "Go with your picks"; recorded here by the skill).

### Q2 — #198 is on `main` and is not in the issue's list. Does it ship in v1.0.13?

**Why it matters:** the issue fixes the list at #233 and says an issue "filed or started later ships in a later version". #198 merged (PR #237) before this workflow started, after #233, so it is in `main` as the release PR will be cut from it, and its fragment is in the assembly. Keeping it out would mean cutting the release from `1f6053d` (#233's merge) instead of `main`'s tip, and a changelog without #198's fragment. Shipping it brings `Safe to bump mid-workflow: no` and a changed `Shared state:` into the release: a project that bumps while a workflow is mid-triage or mid-issue keeps the old-named file until that workflow is finished or restarted.
**Options:** ship `main` as it stands, #198 included · cut from `1f6053d`, without #198 · no preference, you pick.

*Recommendation:* ship `main` as it stands. The release's scope is whatever is on `main` when the release PR opens (v1.0.12's rule), #198 is merged and tested, and the changelog's caution says honestly what it changes.

**Answer:**
Go with the recommendation: ship `main` as it stands, #198 included, with the `Safe to bump mid-workflow: no` caution (engineer, in the conversation, 2026-11-29: "Go with your picks"; recorded here by the skill).

### Q3 — `tests/quickstart.test.sh` fails once the changelog is assembled. How does the release PR keep the suite passing?

**Why it matters:** criterion 3 needs `bash tests/run.sh` to end `all cases passed` on the merged commit, and the dry-run ended `failed: quickstart.test.sh`: its `case_changelog_fragment_exists` reads `changelog.d/233.md`, which the assembly deletes.
**Options:**
- **Read `bash tools/changelog.sh cat`.** It prints `CHANGELOG.md` and then every fragment, so the case holds before and after assembly. It keeps the `codeo(1)` check and asks for a bullet ending `(#233).`. This is what v1.0.12 did for `tests/meta-skill.test.sh`, and `CONTRIBUTING.md` names the form.
- **Read `CHANGELOG.md` only.** Holds after assembly only, which is all `main` needs from here on.
- **Drop the case.** The entry is then unguarded.

*Recommendation:* the first, as in v1.0.12.

**Answer:**
Go with the recommendation: `tests/quickstart.test.sh` reads `bash tools/changelog.sh cat` (engineer, in the conversation, 2026-11-29: "Go with your picks"; recorded here by the skill).

## Notes

Decisions made without a question (corrections welcome):
- The release PR comes from `release/v1.0.13`, cut from `origin/main` in a worktree, as for v1.0.11 and v1.0.12; this branch carries the pin.
- The date in the changelog heading is the UTC date the release PR opens; 2026-11-29 in the dry-run.
- The lock's host is `container`, so the merge, the tag push and the container rebuild are tasks on the engineer's host, each a single neutral command; no shell question is needed.
- No shared environment, no invariants document, no `wiki` module; `tests/quickstart.test.sh` matches neither `skills/**` nor `tests/*-skill.test.sh`, so the footprint names no `exclusive` resource and takes no lease.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-11-29-release-v1-0-13.md` (unstaged until reviewed and committed) |
| Shape | A plan under `$PLANS`: 12 tasks, two pull requests (the release PR from `release/v1.0.13`, then the pin PR from this branch) |

**Decisions.**
- Q1: `README.md` only, M1 (how `codeo update` ends) plus O1 (`codeo help`, `man codeo`, exit 2), O2 (`archive.sh` refusals) and O3 (per-login run files). Rejected: M1 only; M1 plus O1.
- Q2: ship `main` as it stands, #198 included, so the changelog carries `Safe to bump mid-workflow: no`. Rejected: cutting from `1f6053d` without #198.
- Q3: `tests/quickstart.test.sh` reads `bash tools/changelog.sh cat`. Rejected: reading `CHANGELOG.md` only; dropping the case.
- The release PR comes from a worktree on `release/v1.0.13` so `qc-verdict` passes; the date is the UTC date it opens; Tasks 7, 9 and 12 run on the engineer's host with single neutral commands; no lease and no overlap (`overlap.sh 234` printed nothing, `inflight.sh` showed no other workflow).

**Documentation the plan changes:** `README.md` (Tasks 3-4) and `docs/updating.md` (version numbers only). `.devcontainer/README.md` and `docs/quickstart.md` already say it. No intake question was resolved by this skill; no `/codeo:issue` filed; `engineering:*` skills were not needed (no new component or technology choice).

### Footprint

```
files:      .claude-plugin/plugin.json, .devcontainer/codeo, .devcontainer/codeo.1, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, install.sh, README.md, docs/updating.md, CHANGELOG.md, changelog.d/**, tests/install.test.sh, tests/quickstart.test.sh, .codeo/config.json, docs/plans/2026-11-29-release-v1-0-13.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-11-29 — Q1-Q3 raised · cost: 4m · fable-5-2 103k in + 1.4M cached / 11k out · sonnet-5-5 276k in + 3.2M cached / 26k out
- 2026-11-29 — planned: docs/plans/2026-11-29-release-v1-0-13.md · cost: 7m · fable-5-2 103k in + 1.4M cached / 11k out · sonnet-5-5 301k in + 4.4M cached / 44k out
