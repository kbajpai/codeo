# Issue #289 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/289 |
| Branch | `fix/289-harden-codeo-update-refuse-any` |
| Updated | 2026-12-07 |

## Where this stands

Explored `cmd_update` and its helpers in `.devcontainer/codeo` (rendered from `templates/containers/.devcontainer/codeo`), the update cases in `tests/codeo-command.test.sh` and their `curl` and `mv` stubs, `docs/updating.md`, the `update` help, `.devcontainer/scripts/codeo-root.sh`, `tools/release.sh` and #262's `qc.md` (F2, F3, F8, F9, F14–F19). Nothing is drafted yet: Q1–Q5 are the choices the issue left to the plan, or that the code turned up. #292, #293 and #299 are in flight, all at `init` with no footprint and no changed files yet, so there is nothing to compare and no overlap question is raised.

## Questions

### Q1 — What should `codeo update` do about `SHA256SUMS` when `CODEO_RAW_URL` is set?

**Why it matters:** the issue leaves this to the plan (intake Q3). It decides whether `upd_fetch SHA256SUMS` runs at all under the variable, which note or refusal the engineer sees, and what `docs/updating.md`, the help and the man page say. One fact bears on it: the variable is used on branches in practice. `docs/dev-environment-sbx-evaluation.md:466` tells the reader to run `env CODEO_RAW_URL=https://raw.githubusercontent.com/kbajpai/codeo/feat/176-… codeo update`, and that command refuses today on any branch where a covered file changed since the last release. A URL does not say whether it names a branch or a tag, so the code cannot tell the two apart.
**Options:**
- **A — the variable skips verification, with a note (my pick).** With `CODEO_RAW_URL` set, `SHA256SUMS` is not fetched and `update` prints one `codeo: note: CODEO_RAW_URL is set; the downloads were not verified` line (none under `-q`, as for the other notes). The branch command above works again. What is lost: a mirror of a release is no longer checked for a corrupted download. Whoever sets the variable already chooses the source and its `SHA256SUMS`, so the check never protected against a hostile source.
- **B — keep verifying; the docs restrict the variable to release tags.** Code changes only in the refusal text under the variable: `… does not match SHA256SUMS; nothing changed (CODEO_RAW_URL must name a release tag or a copy of one: a branch's SHA256SUMS is as of its last release)`. The docs say the same. The branch command in `dev-environment-sbx-evaluation.md` stays broken and its line is corrected to say so.
- **C — verify when it can, skip on a mismatch.** Rejected by me: a check that gives way when it fails is no check.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, `CODEO_RAW_URL` skips `SHA256SUMS` with one note.

### Q2 — How should the plugin line learn the installed plugin's version without running a file from the current directory?

**Why it matters:** the issue leaves this to the plan (intake Q2). `upd_plugin_line` runs `bash .devcontainer/scripts/codeo-root.sh` in `$PWD` to find the plugin root, then reads its `plugin.json`. The choice decides whether the line keeps its "the installed plugin is vX" clause and how much lookup code `codeo` carries.
**Options:**
- **A — `codeo` reads the plugin registry itself, as data (my pick).** A new function does what `codeo-root.sh` does, with `jq` and no script: `$CODEO_ROOT` when set, else in `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json` the first `codeo@codeo` entry whose `projectPath` resolves to the current directory, else the first with no `projectPath`; then `version` from that root's `.claude-plugin/plugin.json`. Nothing under `$PWD` is executed: `.codeo/config.json` is read with `jq` as now, and the presence of `.devcontainer/scripts/codeo-root.sh` stays the "this is a project" test (a file test only). No `git` is run in the directory either. The line prints exactly what it prints today. Cost: about 25 lines that repeat the script's selection rule; a test runs both on the same fixture registry and requires the same answer, so they cannot drift unnoticed.
- **B — drop the installed-plugin clause.** The line compares only `plugin.ref` from `.codeo/config.json`. Smallest change, but a host whose plugin is behind its pin is no longer told, and `docs/updating.md` loses half of that paragraph.
- **C — run a trusted copy of `codeo-root.sh`.** There is none on the host: `codeo update` installs six scripts into `~/codeo` and `codeo-root.sh` is not one of them. Adding a seventh download changes `SHA256SUMS`, `release.sh` and every older release, so I would not.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, `codeo` reads the plugin registry itself as data.

### Q3 — The `codeo --check` wording is no longer in `changelog.d/262.md`: correct it in `CHANGELOG.md`?

**Why it matters:** the criterion names `changelog.d/262.md`, but v1.1.0 folded that fragment into `CHANGELOG.md` (line 62: "and `codeo --check` never writes one") and deleted the file. `CONTRIBUTING.md:45` says `CHANGELOG.md` is edited only by `tools/changelog.sh assemble`. The answer decides whether the plan has a task that edits a released section by hand.
**Options:**
- **A — correct the one phrase in `CHANGELOG.md` (my pick).** `codeo --check` becomes `codeo update --check` in the v1.1.0 section, as a stated exception to the rule: a correction of a released line, not a new entry. `changelog.d/289.md` records it. The GitHub Release notes of v1.1.0 keep the old wording; the plan does not touch a published release.
- **B — leave the released text.** The criterion is met by the file no longer existing; `changelog.d/289.md` describes `codeo update --check` correctly and nothing else moves. The wrong command name stays in `CHANGELOG.md`.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, correct the one phrase in `CHANGELOG.md`.

### Q4 — How does `--check` learn that a completion file is missing or stale, without writing or installing anything?

**Why it matters:** `update` builds the completions by running the `codeo` it has just installed, and `--check` installs nothing. The answer decides what `--check` runs and what it lists.
**Options:**
- **A — compare only when all eight files are identical (my pick).** Then the installed `codeo` is byte for byte the one the release has, so `--check` runs it (`codeo completion bash|zsh`) into its temporary directory, as `update` does, and compares. A missing or differing file prints `Would install bash completion` (zsh likewise), then `1 file would change; run codeo update`, and exits 100. When any of the eight differs, `--check` already exits 100 and the completions are not listed: what the new `codeo` would print is only known by running a file that is downloaded and not installed. The docs say so in one sentence.
- **B — always compare, running the downloaded `codeo` when it differs.** The list is complete in every case, but `--check` then executes a download it has not installed (verified against `SHA256SUMS` when there is one, unverified for an adopted project or under Q1 A).

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, compare completions only when all eight files are identical.

### Q5 — The two other `curl` calls in `codeo` have no timeout either: add them here?

**Why it matters:** the issue names `upd_fetch`. `codeo home`, `issue` and `open` download a missing script with the same bare `curl -fsSL` at `.devcontainer/codeo:892` and `:916`, and hang the same way. The answer decides whether those two lines and one more test are in this plan or in an issue of their own.
**Options:**
- **A — in this plan (my pick).** One helper holds the flags and all three calls use it; the criterion "a fetch that hangs ends within the timeout" then holds for every fetch `codeo` makes. Two more lines of code and one test.
- **B — only `upd_fetch`; the other two filed through `/codeo:issue`.**

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, all three `curl` calls get the timeouts.

### Q6 — Overlap with #292: seven files shared, including `codeo`, `codeo.1` and the test file

**Why it matters:** #292 (`fix/292-fix-open-findings-local-build`, assignee kbajpai, at `init`, waiting on its own plan.md Q4) lists in its footprint seven files this plan also changes: `glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1` and `glob:tests/codeo-command.test.sh` (it has pushed no changed files yet). Neither is an exclusive resource, so nothing locks. The changes are in different places (this plan edits the `update` code and help, `docs/updating.md` and the README's update paragraphs; #292 concerns the local build context), but the rendered `.devcontainer/codeo` and `codeo.1`, the embedded man page block and `templates/containers.manifest` conflict on every merge whichever lands second, and both must bump the template stamp. The answer decides how this plan is ordered against #292.
**Options:**
- **A — proceed and coordinate (my pick).** Both branches edit the templates; whichever merges second rebases, re-runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `--force` (the generated files are never merged by hand), and re-runs the suite. The plan's Task 8 already ends that way.
- **B — sequence after #292.** Start `/codeo:implement` only once #292 has merged; no rebase work, but this issue waits on a plan that is itself waiting on an answer.
- **C — re-scope.** Drop the `.devcontainer/README.md` paragraph edits from this plan to #292's branch or a later issue; the code files still overlap, so this removes only one of the seven.

**Answer:**
Proceed & Coordinate (the engineer, in the session on 2026-12-07): option A, proceed and coordinate.

### Q7 — Overlap with #293: `templates/containers.manifest` only

**Why it matters:** #293 (`fix/293-fix-open-doctor-ruleset-documentation`, assignee kbajpai, at `plan`, waiting on `/codeo:implement`) lists `glob:templates/containers.manifest` in its footprint, the one file shared. Both branches rewrite it through `scripts/containers.sh --stamp`, so the second to merge gets a textual conflict in a generated file and no logic conflict.
**Options:**
- **A — proceed and coordinate (my pick).** The second to merge regenerates the manifest with `--stamp` after rebasing.
- **B — sequence after #293.** Wait for it to merge; I do not recommend it for one generated file.
- **C — re-scope.** Not applicable: the manifest is a consequence of editing the `codeo` templates.

**Answer:**
Proceed & Coordinate (the engineer, in the session on 2026-12-07): option A, proceed and coordinate.

## Notes

- Not questions, stated so they can be corrected:
  - **`SHA256SUMS` fetch (intake Q1 A).** It is fetched without `-f` and with `-w '%{http_code}'`: 200 loads it, 404 means "none published" (the existing note; silent for an adopted project), any other status or a `curl` failure refuses with `could not fetch SHA256SUMS: <HTTP 500 | timed out | curl exit N>; nothing changed`, exit 1, under `--check` too. The test stub for `curl` learns to answer with a status and an exit code per file.
  - **Timeouts.** `--connect-timeout 10 --max-time 60` on every fetch, held in two constants at the top of `codeo`. The hang is proved with the real `curl` against a local `python3` socket that accepts and never answers, in a copy of `codeo` whose two constants the test shortens with `sed` (as `adopt_command` already edits the copy), so no new `CODEO_*` variable is added.
  - **Ctrl-C inside `mv`.** A failed `mv` with a recorded signal, or an exit status above 128, is an interrupt: the half-done move is rolled back with the others, the message is `interrupted; nothing was changed` and the exit is 130 (143 for TERM). The `mv` stub gains a mode that signals `codeo` and dies before it moves.
  - **F16.** `-q` silences the completion notes (the issue asks for it; `docs/updating.md` says today that they still print, and changes). The rollback message says `is new` / `is still old` for one file. A script whose content is identical but which is not executable is a `Get`, and is installed with mode 755. `CODEO_REPO_URL` is stated, not changed: it names where the release tags are read, the files still come from `kbajpai/codeo` at that tag, and `CODEO_RAW_URL` moves the files.
  - **F19.** Under `--check` the man-page note ends `would not be updated`.
  - **Release wording.** The help, the man page, `.devcontainer/README.md` and `docs/updating.md` say "in codeo's own repository" wherever they speak of releases, `--version <tag>` and a host ahead of the latest release, and say what an adopted project's command does instead.
  - `home_clone` and `plugin_root` also run a script of the checkout they are pointed at (`role.sh`, `codeo-root.sh`). That is `codeo go` and `codeo home` acting on the clone the engineer names as theirs, #262's reviewer called it existing behaviour, and the issue asks only for `update`; it is left alone and not filed.
  - Shape: an implementation plan `docs/plans/2026-12-07-harden-codeo-update-289.md`, no reference doc. Code changes go into `templates/containers/.devcontainer/codeo` and are rendered to `.devcontainer/codeo`; the embedded man page follows `codeo.1`. Each change is written test first in `tests/codeo-command.test.sh`. Documentation tasks: `docs/updating.md` (with its flowchart), `.devcontainer/README.md`, `codeo.1`, the help, `changelog.d/289.md`. No task runs on your host and none needs a lease; no file falls under the `skill` resource, so `exclusive:` is `none`.

## Outcome

**Plan:** `docs/plans/2026-12-07-harden-codeo-update-289.md`, approved 2026-12-07 and left unstaged. Shape: an executable plan under `docs/plans/` with no reference doc; eight tasks, code in the template `templates/containers/.devcontainer/codeo` rendered to `.devcontainer/codeo`.

**Decisions.**
- Q1 A: `CODEO_RAW_URL` skips the `SHA256SUMS` fetch with one note. Without it only a 404 means "none published"; any other status, a timeout or a `curl` error refuses with "nothing changed", `--check` included (intake Q1 A).
- Q2 A: the plugin line reads the plugin registry with `jq` by the rule of `codeo-root.sh` and never runs a file from the current directory; a test keeps the two answers equal.
- Q3 A: the one `codeo --check` phrase is corrected in `CHANGELOG.md` line 62 as an exception to "assemble only"; `changelog.d/289.md` records it.
- Q4 A: `--check` compares the completions, by running the installed `codeo`, only when all eight files are identical; it lists `Would install <shell> completion` and exits 100.
- Q5 A: the two other `curl` calls (`home`, `issue`, `open`) share the timeouts, through one `fetch_curl` (10 s connect, 60 s total; plain variables, no new `CODEO_*` setting).
- Interrupt inside `mv` exits 130/143 after rollback; `-q` silences completion notes; one-file rollback wording; a non-executable identical script is a `Get`; `--check` man note says "would not be updated"; release wording scoped to codeo's own repository.
- Q6 and Q7: proceed and coordinate with #292 (seven shared files) and #293 (`templates/containers.manifest`): the second branch to merge re-runs `man-embed.sh`, `containers.sh --stamp` and `--force`.
- Documentation moved: `docs/updating.md` (with its flowchart), `.devcontainer/README.md`, the `update` help, `codeo.1`, `CHANGELOG.md` line 62, `changelog.d/289.md`. No wiki module.
- Intake questions resolved here: none left open.

**Options rejected.** Keeping `SHA256SUMS` verification under `CODEO_RAW_URL` with a docs-only restriction (the documented branch command would stay broken); verifying and skipping on a mismatch; dropping the installed-plugin clause; running a trusted `codeo-root.sh` (no host copy exists); leaving the released changelog text; always running the downloaded `codeo` under `--check`; filing the two other `curl` calls separately; a Python socket for the hang test (repo rule: plain bash).

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, tests/codeo-command.test.sh, docs/updating.md, .devcontainer/README.md, CHANGELOG.md, changelog.d/289.md, docs/plans/2026-12-07-harden-codeo-update-289.md
wiki:       none
exclusive:  none
sequenced:  beside #292 — seven files shared: templates/containers/.devcontainer/codeo, its rendered copy, codeo.1, tests/codeo-command.test.sh, .devcontainer/README.md, templates/containers.manifest (Q6); beside #293 — templates/containers.manifest (Q7)
```

## Log

- 2026-12-07 — Q1-Q5 raised · cost: codeo 1.1.0 · 4m · fable-5-2 118k in + 1.2M cached / 18k out
- 2026-12-07 — Q6-Q7 raised (overlaps with #292 and #293) · cost: codeo 1.1.0 · 2m · sonnet-5-5 20k in + 300k cached / 3k out
- 2026-12-07 — planned: docs/plans/2026-12-07-harden-codeo-update-289.md · cost: codeo 1.1.0 · 13m · sonnet-5-5 167k in + 3M cached / 34k out
