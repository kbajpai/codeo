# Issue #251 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/251 |
| Branch | `feat/251-release-v1-0-14-main` |
| Updated | 2026-11-30 |

## Where this stands

Planned and approved: `docs/plans/2026-11-30-release-v1-0-14.md` (unstaged). Q1 is answered, nothing is open, `overlap.sh 251` printed nothing and no lease is held. The next step is `/codeo:implement`, once the plan is reviewed and committed.

What exploration found (all on `origin/main` = `4a5c652`, seven commits past `v1.0.13`; `inflight.sh --except 251` printed `no other workflow in flight`):
- **Release scope** is #239, #240, #243, #246, #249 and #200 (init Q1: everything on `main` ships). Six fragments sit in `changelog.d/`: `200.md 239.md 240.md 243.md 246.md 249.md`.
- **The release keeps the v1.0.13 shape.** The release PR is cut from `origin/main` in a worktree on `release/v1.0.14`, because `qc-verdict` fails a head that carries a live dossier. This branch carries the plan, the dossier and the pin (`.codeo/config.json`); `/codeo:close` opens its PR after the tag exists.
- **Dry-run in a scratch clone of `4a5c652`.** `bash tools/changelog.sh assemble v1.0.14 2026-11-30` exits 0 and folds all six fragments: `Config schema: 1 (unchanged)`; a `Shared state:` line that carries #200's stamp (every `## Log` cost opens with `codeo <version> · `, and `.codeo/active` gains a `codeo: <version>` line) and #239's `inflight.sh` read of `done/<N>/close.md`; and `Safe to bump mid-workflow: yes; a teammate on an older codeo is not protected … ; yes, with steps: run codeo update …, run containers.sh --force …` (#200's and #240's notes joined). No `## Unreleased` section exists.
- **The version moves differ from v1.0.13 in one way.** #200 added examples that use `1.0.14` as "a release newer than the latest": `docs/updating.md:119` (`written by codeo 1.0.14, this is codeo 1.0.13`) and `tests/install.test.sh`'s `t_latest_is_highest_release` stub. The v1.0.13 sed order (`1.0.14`→`1.0.15`, then `1.0.13`→`1.0.14`, then `1.0.12`→`1.0.13`) moves both correctly in the dry-run: no `1.0.12` is left, and the line reads `written by codeo 1.0.15, this is codeo 1.0.14; update this codeo to 1.0.15 or newer`. `README.md:598` and `lib/version.sh`, `tests/*` use `1.0.14-dev` as a development-build example; those are not release versions and stay (the README one is the only one in a file the sed touches: it reads `1.0.15-dev` after the sed, which is also valid, so the plan keeps it that way). `docs/dossier.md:213`, `docs/handoff.md:42` and `tests/version.test.sh` use `1.0.14` as an arbitrary stamp in fixtures; they are not in the version-move list and stay.
- **The whole suite passes on the dry-run**: `bash tests/run.sh` in the scratch clone, with the versions moved and the changelog assembled, ends `all cases passed` (no test reads a deleted fragment this time).
- **README audit** (a read-only agent compared the README with the code changed since v1.0.13; I re-read the cited lines). `bash tests/readme.test.sh` passes today. The `/codeo:doctor` table (README 214-228) and every message string quoted for a check match `scripts/doctor.sh`; `/codeo:meta`'s description (README 304) matches `scripts/meta.sh`. One sentence is false:

| | README | What the code does |
|---|---|---|
| M1 | l.316: a bad or missing argument or an unknown command prints `Try 'codeo --help' for more information.` | `short_usage` (`templates/containers/.devcontainer/codeo:24-37`, #240) prints `Try 'codeo <command> --help'` whenever the command has a help page (`Try 'codeo go --help'`); only an unknown command, no command, `help` or the overview gets `Try 'codeo --help'`. `.devcontainer/README.md:135` already says it right. |

Omissions that are true statements the README leaves out (none is a falsehood; `tests/readme.test.sh` does not guard any):

| | Omission | Already covered in |
|---|---|---|
| O1 | `doctor.sh --markdown` is named only in passing; a bad flag prints `usage: doctor.sh [--markdown]` and exits 2, and the exit status is 1 when any check failed (`scripts/doctor.sh:20-25`, `:424`); l.232 says only that `bash scripts/doctor.sh` prints plain lines | `docs/skills.md:310-312` (the flag, not the exit codes) |
| O2 | the skew refusal also reads an archived dossier under `.codeo/done/<N>/`, and a development version writes no stamp and skips the check (l.532-533 says only `.codeo/<N>/`) | `docs/updating.md:122`, `lib/version.sh` header |
| O3 | `lock.sh verify`'s three fetch-failure refusals (#239): `the stale private ref <ref> is in the way of …`, `the fetch of origin's <branch> failed: …`, `cannot reach origin` (`scripts/lock.sh:136-154`) have no Troubleshooting entry | `docs/handoff.md:106` (the stale ref only) |
| O4 | `codeo update` on an unchanged version prints `(same version; the files differ from / are identical to the installed ones)` (l.316, l.702 say only "the version change") | `.devcontainer/README.md:116` |
| O5 | `setup.sh --containers` refuses a `TODO-set-me` owner or name before writing; the wizard's codename default order on a rerun; `containers.sh --force` replaces a symlink and renders with `sed` | not checked; the audit marked these unverified |

## Questions

### Q1 — Which of the README findings does the release PR fix?

**Why it matters:** the issue's criterion is "the README matches what `/codeo:doctor` and `/codeo:meta` print in v1.0.14", and the audit found that already true: the doctor table and the meta description match the code. M1 is the one sentence the code contradicts (about `codeo`'s usage errors, not doctor or meta), so it is in whatever you pick. Each of O1-O4 is a true statement the README leaves out, one prose paragraph no test guards, and picking more adds one documentation task each to a release PR that is otherwise mechanical and widens its diff beyond the version files. O5 I have not verified, so I would not put it in a release PR without reading the code.
**Options:**
- **M1 only.** The release PR changes the version files, the changelog and one README sentence.
- **M1 plus O1** (the `--markdown` flag and doctor's exit codes, the part of the README that is about `/codeo:doctor`'s output and what the issue asks for).
- **M1 plus O1-O4** (everything six-issue-old that the README leaves out and I verified; O5 is left for `/codeo:triage`).

*Recommendation:* the second. It fixes the false sentence and covers the one omission that is about `/codeo:doctor`'s output, which is what the criterion names; O2-O4 are covered on another page and are not what a README reader needs to start. Whichever you pick, `README.md` is the only page edited.

**Answer:**
Go with the recommendation: M1 plus O1, in `README.md` only (engineer, in the conversation, 2026-11-30: "Go with your picks"; recorded here by the skill).

## Notes

Decisions made without a question (corrections welcome):
- The release PR comes from `release/v1.0.14`, cut from `origin/main` in a worktree, as for v1.0.11-v1.0.13; this branch carries the plan, the dossier and the pin.
- The date in the changelog heading and both `.TH` lines is the UTC date the release PR opens (`gh pr view --json createdAt`); 2026-11-30 in the dry-run, corrected before merge if it opens on a later day.
- The assembled changelog is not edited: its `Shared state:` and `Safe to bump mid-workflow:` lines are read against the dossier conventions the checklist names (`qc round at review: <k>`, `### Round <n> — stashed|abandoned`, and the forms the dossier checker reads) and against #200's stamp. #200's `Shared state:` line names the new `codeo:` lock line and the cost stamp; the plan checks that nothing else a script reads back is missing.
- The tag is lightweight and pushed by the engineer; the agent publishes the GitHub Release only after being told the tag is pushed, from the changelog section alone, never `--generate-notes`. The merges and the container rebuild are the engineer's too.
- The lock's host is `container`, so the merge, the tag push and the rebuild are tasks marked `Runs on: the engineer's host`, each a single neutral command; no shell question is needed.
- The pin PR is this branch's PR, opened by `/codeo:close` after the tag exists; the pin moves `.codeo/config.json`'s `plugin.ref` only (`.claude/settings.json` carries no pinned ref in this repository).
- No shared environment, no invariants document, no `wiki` module; the footprint touches no `skills/**` file and no `tests/*-skill.test.sh`, so it names no `exclusive` resource and takes no lease.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-11-30-release-v1-0-14.md` (unstaged until reviewed and committed) |
| Shape | A plan under `$PLANS`: 10 tasks, two pull requests (the release PR from `release/v1.0.14`, then the pin PR from this branch) |

**Decisions.**
- Q1: `README.md` only, M1 (the usage-error line says `Try 'codeo <command> --help'`) plus O1 (`doctor.sh --markdown`, its exit statuses and the bad-flag exit 2). Rejected: M1 only; M1 plus O1-O4 (O2-O4 are covered on other pages; O5 was unverified and is left for `/codeo:triage`).
- Release scope is `main` as it stands (#239, #240, #243, #246, #249, #200), per init Q1; the issue's out-of-scope line about #249 and #200 no longer applies.
- The release PR comes from a worktree on `release/v1.0.14` so `qc-verdict` passes; the date is the UTC date it opens. The version substitution adds a first step `1.0.14`→`1.0.15` because #200 made `1.0.14` an example of a newer codeo. `tests/quickstart.test.sh` needs no change. The assembled changelog's caution line is not edited. Tasks 5, 7 and 10 run on the engineer's host with single neutral commands; no lease and no overlap (`overlap.sh 251` printed nothing, `inflight.sh` showed no other workflow).

**Documentation the plan changes:** `README.md` (Task 2) and `docs/updating.md` (version numbers only). `.devcontainer/README.md` and `docs/skills.md` already say what Task 2 adds. No intake question was resolved by this skill; no `/codeo:issue` filed; `engineering:*` skills were not needed (no new component or technology choice).

### Footprint

```
files:      .claude-plugin/plugin.json, .devcontainer/codeo, .devcontainer/codeo.1, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, install.sh, README.md, docs/updating.md, CHANGELOG.md, changelog.d/**, tests/install.test.sh, .codeo/config.json, docs/plans/2026-11-30-release-v1-0-14.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-11-30 — Q1 raised · cost: 4m · fable-5-2 108k in + 1.3M cached / 11k out · sonnet-5-5 199k in + 1.3M cached / 15k out
- 2026-11-30 — planned: docs/plans/2026-11-30-release-v1-0-14.md · cost: 18m · fable-5-2 108k in + 1.3M cached / 11k out · sonnet-5-5 228k in + 2.5M cached / 32k out
