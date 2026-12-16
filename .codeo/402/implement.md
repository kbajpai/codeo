# Issue #402 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/402 |
| Branch | `feat/402-install-codeo-host-command-man` |
| Updated | 2026-12-15 |

## Where this stands

Round 9 done: Copilot's `install.sh:385` finding (a listed optional file that answers 404 is refused, not skipped) is fixed; hand off to `/codeo:qc`. Rounds 1-8 stand as recorded in `## Outcome`.

## Questions

### Q1 — `glob:.devcontainer/README.md`: proceed beside #416, sequence after it, or re-scope?

**Why it matters:** #416 (branch `feat/416-improve-codeo-meta-pool-role`, assignee kbajpai, step `init`, waiting on its plan questions Q4-Q5) lists `.devcontainer/README.md` in its footprint, and so does this plan (Task 6). This plan rewrites only the install one-liner under *Installing the `codeo` command* (line ~252); #416 is about `codeo meta` and the pool role, so its edits are most likely in other sections. The answer decides whether Task 6 touches that file or leaves it, and whether this branch waits.
**Options:** proceed and coordinate (recommended: the two edits are in different sections and git merges them) · sequence after #416 · re-scope (drop `.devcontainer/README.md` from this plan and leave its one-liner for later).

**Answer:** Proceed & Coordinate for both

### Q2 — `glob:tests/script-help.test.sh`: proceed beside #416, sequence after it, or re-scope?

**Why it matters:** #416 also lists `tests/script-help.test.sh`. This plan changes two lines in it (Task 1: the `install.sh` environment list at line 80 and its reader at line 86); #416 most likely edits the `codeo-host.sh` entries. The answer decides whether Task 1 edits the file now.
**Options:** proceed and coordinate (recommended: different lines, a clean merge) · sequence after #416 · re-scope (leave `CODEO_HOME` out of the `install.sh` environment list, which the help text would then contradict).

**Answer:** Proceed & Coordinate for both

### Q3 — Copilot's callers finding needs files the plan never named: proceed here, or re-plan?

**Why it matters:** Copilot's review of #449 (discussion r4940433856, r4947232516, r4947729860) holds against the code. `scripts/codeo-init.sh:162` and `.claude/hooks/session-start.sh:29` run `install.sh` with no mode flag, and `scripts/doctor.sh:306` prints a plain `curl … | bash -s -- --version …` remedy. A plain run now also installs the CLI, so these plugin-only callers can fail on a CLI prerequisite or a `~/codeo` git checkout, and with no `claude` init reports `ok install: plugins` after the plugins were skipped. The fix is `--plugin-only` at the three sites plus the tests that pin them (`tests/init.test.sh`, `tests/session-start-hook.test.sh`, `tests/doctor.test.sh`) and the transcript in `docs/troubleshooting.md` ~L335. None of these files is in the plan, and the plan says nothing about callers: that is a plan gap. With a one-round plan `overlap.sh --outside` reports them as non-blocking and `overlap.sh 402` shows no other workflow touching them; after a new plan round the footprint would name them. This round does the edits either way; the answer decides only whether `/codeo:plan` runs first.
**Options:** proceed in this round and let QC record the footprint gap as non-blocking (recommended: no other workflow is in flight on these files, and the edit is one flag at three sites) · re-plan first, so a plan round 2 names the files and the tasks (slower; makes any later stray file blocking).

**Answer:** Proceed in this round without a /codeo:plan round. Add --plugin-only at all three sites, update their tests and docs/troubleshooting.md, and let QC note the plan-list gap as non-blocking.

### Q4 — What should a plain `install.sh` do to an existing `~/.local/bin/codeo` that is an adopted project's launcher?

**Why it matters:** Copilot (r4947232651, r4948005852) says a plain run replaces an adopted project's rendered launcher, which embeds that project's repository and codename, with kbajpai/codeo's command, so later `codeo issue` calls target the wrong repository. Placement is by content and executable bit only (`install.sh` `install_cli`). `docs/setting-up.md` ~L120 already documents one command slot per machine: installing another project's command at that path replaces the first, and a second project installs under its own file name. What turns this into a regression is the silent callers in Q3, and the `--plugin-only` fix removes them. What remains is a deliberate plain or `--cli-only` run. The plan has no rule for it, and each option builds something different.
**Options:**
- **A — document it, and rely on Q3's flag** (recommended): add one sentence to `docs/installing.md` that a plain or `--cli-only` run replaces whatever `codeo` command is at that path, with a pointer to `--plugin-only` and to `docs/setting-up.md`'s one-slot rule; no new behaviour in `install.sh`. Small, in the plan's footprint, and matches what the project already documents.
- **B — refuse to replace a launcher that is not a release `codeo`**, with a message naming `--plugin-only`: this needs a way to tell a rendered launcher from the release command (a marker check against the launcher template, which I have not read or designed), an exit code and message, a way to override it, and new tests. It is a behaviour change to the CLI half beyond the seven acceptance criteria, so it is likely a `/codeo:plan` round.
- **C — replace but print a note** when the existing file differs and is not a release `codeo` (same detection need as B, softer outcome).

**Answer:** A, with one addition: add the --plugin-only note for adopted projects to both docs/installing.md and docs/updating.md (since manually rerunning plain install.sh to update plugins is the remaining overwrite path). Keep a Later work: note in close.md for guarding against overwriting another project's ~/.local/bin/codeo (option B) so triage tracks it as its own designed follow-up.

## Notes

- `exclusive:` is `none` in this plan, so no lease is involved. #359 and #420 share no path with this plan.

## Outcome

### Round 1

2026-12-15

Built the plan's six tasks through `superpowers:subagent-driven-development`, every implementer and reviewer on `sonnet`. Each task passed its task review; Task 4 and Task 6 took one fix round each; the whole-branch review said ready to merge, with no Critical or Important finding.

- **Task 1** (`151d993`): `--cli-only` / `--plugin-only` flags, the new usage line, help listing `CODEO_HOME`, the two `tests/script-help.test.sh` lines.
- **Task 2** (`b07fb9a`): `in_release` fixture and a `curl` stub in `tests/install.test.sh`.
- **Task 3** (`7e49d71`): stage, verify against `SHA256SUMS`, then install the `codeo` command, man page and six helpers; 404 rules as in `cmd_update`.
- **Task 4** (`2d329a7`, fix `0952384`): completions from the staged `codeo`, idempotent re-runs, `-L` before `cmp`, PATH and set-up hints; the fix reports a failed write by its destination path.
- **Task 5** (`47b4545`): default mode, the mode-dependent prerequisite matrix, `--plugin-only` that writes nothing else; summary line with both halves.
- **Task 6** (`78e9950`, fix `88d6944`): `docs/quickstart.md`, `docs/installing.md`, `docs/updating.md`, `docs/home-checkout.md`, `README.md`, `.devcontainer/README.md` (install section only) and `changelog.d/402.md`.

**Documentation pages changed:** the six above, plus the changelog entry.

**Build:** the `shell` suite's `build` is `true`; it exited 0. The full test suites are `/codeo:qc`'s to run (the implementers ran `bash tests/install.test.sh`, `bash tests/run.sh shellcheck script-help` and, for Task 6, the full `bash tests/run.sh` once green; one `doctor.test.sh` failure in the first full run did not repeat and passed alone).

**Deviations from the plan, and why:**
- `tests/quickstart.test.sh` was also changed (not in the plan's footprint): it pinned the old hand-written quick-start one-liner, so its cases now expect `install.sh | bash -s -- --cli-only`.
- `.devcontainer/README.md`: besides the one-liner, one paragraph in the same install section was reworded, because it described the removed one-liner and was false for `install.sh`. Nothing outside that section changed (#416 overlap, Q1-Q2: proceed and coordinate).
- Plan ruling: "twelve files" means the eight fetched files; `install.sh` appears only in `SHA256SUMS`. In Task 3, `main` ran `install_cli` only for `--cli-only` until Task 5 widened it. The plan's own text still says "12 files" (the plan is not edited here).
- Task fixture: the stub tag list uses a hex-like sha (`a`), because `resolve_release` needs one.
- The commits' author is `tester <tester@example.com>`, set by one implementer with `-c` because the repository had no git identity configured; amend if another identity is wanted.

**Deferred minors (from the task reviews, none blocks merge):** the help text and `cli_dest` comment wording; the sums stub's robustness nits; no test asserts the CLI half runs before the plugin half; a plugin failure after the CLI was installed prints claude's last line without saying the CLI stayed (the plan fixes that behaviour); `docs/updating.md` ~L192 "even then" is about `codeo update` and is accurate.

### Round 2

2026-12-15

(send-back from qc.md round 1)

QC round 1 sent back three blocking documentation findings (F1-F3). Each was checked against `install.sh` before any change: all three held. Fixed in `b0668c6` (`docs(install): make the install transcripts match what install.sh prints (#402)`), by a `sonnet` implementer; this skill reviewed the diff.

- **F1** `docs/installing.md`: the host-command transcript now lists the `wrote` lines in install order (`codeo`, the six helpers, `codeo.1`, then the two completions) and the PATH and set-up hint lines, labelled as a run without `claude`. A new test, `t_installing_transcript_lists_files_in_install_order`, failed on the old page (RED) and passes.
- **F2** `docs/updating.md` and `docs/installing.md`: the transcripts are the plugin half's output, what `install.sh --plugin-only` prints; each page says so, and says what a plain run adds (the host command's `wrote` lines and `codeo command v<ver>, ` at the head of the `done` line). The installing.md re-run example says `--plugin-only`. The wider search the QC finding did not name (every `install: done` block in `docs/*.md` and `README.md`) found the same transcripts in `docs/updating.md` (four) and `docs/installing.md` (project scope); all are covered.
- **F3** `docs/quickstart.md` step 4 says the installer in step 3 already put the six scripts in `~/codeo` and that `codeo` downloads one only when it is missing.

**Not done, and why:**
- F4 (the set-up hint reprints on every upgrade, and links a repository path): the hint's text and the `cli_newdoc` rule are fixed by the plan's Global Constraints and pinned by tests; changing them is a plan change.
- F5 (a `~/codeo` git checkout also blocks the plugin half of a plain run) and F6 (the rename loop has no rollback): both are what the plan specifies; left for the engineer to decide whether they deserve an issue.
- F7 (`tests/quickstart.test.sh` outside the plan's footprint): recorded in round 1's deviations; the plan is not edited here.

**Documentation pages changed:** `docs/installing.md`, `docs/updating.md`, `docs/quickstart.md`.

**Build:** the `shell` suite's `build` is `true`; exit 0. The implementer ran `bash tests/install.test.sh`, `bash tests/quickstart.test.sh` and `bash tests/run.sh shellcheck`: all passed. The full suites are `/codeo:qc`'s to run.

**Known gap:** the updating.md note says a plain re-run prints `wrote` lines "for each file that changed (or none when nothing changed)" and does not mention the PATH hint a re-run prints when `~/.local/bin` is off `PATH`.

### Round 3

2026-12-15

(send-back from qc.md round 2)

QC round 2 sent back two blocking findings (G1, G2) and one non-blocking one (G3) for this round. Each was checked against `install.sh` and the pages before any change; all held. Fixed in `a9ed3f9` (`docs(install): show what a plain run prints, and check the inline install lines (#402)`).

- **G1** `docs/updating.md`: the note now says a plain run prints `install: release v1.0.14` first, then one `wrote` line per changed host file, then the two PATH lines (whenever `~/.local/bin` is off `PATH`, even when nothing changed) and the shell set-up line (after the man page or a completion is written), then the plugin half's lines without a second release line, ending in the `install: done - codeo command v1.0.14, codeo v1.0.14, …` summary. This also closes round 2's known gap.
- **G2** `docs/installing.md`: the host-command transcript opens with the two real lines (`install: release v1.0.14` and the skip note) in place of the made-up comment line; the sentence above it names the skip note; the same-version re-run sentence says what a re-run prints (release, skip note, PATH lines, then `nothing changed`). `t_installing_transcript_lists_files_in_install_order` no longer drops the release and skip lines before comparing.
- **G3** `tests/install.test.sh`: `readme_install_prose` read the whole pipe in its first `grep`, so the inline-code spans were never checked. It now reads from a variable, and `t_readme_install_blocks_match_the_script` has seven host-command scenarios (fresh and re-run, with and without `claude`, missing tool, `~/codeo` a git checkout, release without `SHA256SUMS`), so every inline `install:` line in `docs/installing.md` and `docs/updating.md` is checked against a run. One sentence in `docs/updating.md` that quoted a bare `install: done` was reworded to name the summary line, since no run prints that bare text. Scenario output now shows the scratch home as `/home/you`.

**Not done, and why:**
- G4 (the missing-tools message always suggests `--cli-only`, which needs `git`, `curl` and `cmp` too) and G5 (a plain run with `--version` of a release up to v1.0.8 fails on the missing `codeo-track.sh`): QC marked both `/codeo:plan`'s; the text and the required file set are the plan's and pinned by tests. Left for the engineer to decide on a plan round or an issue.
- G6 (the set-up hint reprints whenever a completion or the man page is rewritten) is F4 of round 1 again; the plan fixes it.
- F5, F6, F7 of round 1 stand as recorded.

**Documentation pages changed:** `docs/installing.md`, `docs/updating.md`.

**Build:** the `shell` suite's `build` is `true`; exit 0. `bash tests/install.test.sh` ran whole: `all cases passed`. The full suites are `/codeo:qc`'s to run, on a quiet machine, since round 2's full run failed two load-dependent cases that pass alone.

### Round 4

2026-12-15

(send-back from qc.md round 3)

QC round 3 sent back one blocking finding (H1) and four non-blocking ones for this round (H2, H4, H5; H3 and the widened G5 were left to the engineer). Each was checked against the code and the pages before any change. The round started by merging `origin/main` (one commit, `3a444d6`, the pipefail guard from #446); it touches no file this branch changes, and `bash tests/run.sh pipefail-safe` passes on the merged tree. Fixes in `d1e2177`.

- **H1** `docs/updating.md`: the sentence now says the plain run's *summary line* is `install: done - codeo command v1.0.14, codeo v1.0.14, …`, with the versions of the run, and that `install: restart any Claude Code sessions already open to load the plugins` follows it.
- **H2** `install.sh` `--help`: the SHA256SUMS sentence now says every downloaded file is checked before the first is written, that the completions are generated by the downloaded `codeo`, and that a release with no `SHA256SUMS` is installed unchecked with a note.
- **H4** `tests/install.test.sh`: `t_installing_transcript_lists_files_in_install_order` now also fails when stderr is not empty. The other half of H4 (`t_readme_install_command_runs` rewrites the README's plain command to `--plugin-only`) is left as it is: that case has no release to fetch the CLI from, and the plain run is covered by the `t_default_*` cases.
- **H5** `docs/installing.md`: one sentence says the transcripts show a release that publishes every file, that a release lacking `codeo-serve.sh`, `codeo-pool.sh` or `codeo.1` prints `install: <file> is not in <tag>; skipped` for each, and that one with no `SHA256SUMS` prints the note described below. A new scenario (`cli-old-release`, a release without `codeo-serve.sh` and `SHA256SUMS`) feeds `t_readme_install_blocks_match_the_script`, so the quoted line is checked against a run.

**Not done, and why:**
- H3 (in the default mode without `claude`, `--scope project` is accepted and ignored with no note) and the widened G5 (a plain `--version` of a release before v1.0.12 fails on a missing file, and the plugins are not installed): QC left both to the engineer; the skip note's text and the required file set are the plan's, pinned by tests. Left for a plan round or an issue.
- G4, F4/G6, F5, F6, F7 stand as recorded.

**Documentation pages changed:** `docs/updating.md`, `docs/installing.md`; `install.sh`'s help text.

**Build:** the `shell` suite's `build` is `true`; exit 0. `bash tests/install.test.sh` ran whole: `all cases passed`; `bash tests/run.sh script-help shellcheck readme quickstart pipefail-safe`: `all cases passed`. The full suites are `/codeo:qc`'s to run.

### Round 5

2026-12-16

(send-back from close.md round 2)

Pull request #449 conflicted with `main` in `tests/script-help.test.sh`. `sync-main.sh` merged `origin/main` (three commits: `7cfb068` #445, `1dd8383` #448, `1d0e5df` #447), exit 2 on that one file; resolved in `e9ddf2b`.

- **`tests/script-help.test.sh`** — both sides edited the `tool_variables` table: this branch added `CODEO_HOME` to the `install.sh` row, `main` added a `scripts/meta.sh` row and left the `install.sh` row as it was. Kept both: `install.sh) CLAUDE_CONFIG_DIR CODEO_HOME` and `scripts/meta.sh) CODEO_HOST_RECORD …`. The `tool_read_variables` branch (`CLAUDE_CONFIG_DIR|CODEO_HOME`) merged without a conflict.

`base-moved.sh 402` named three files QC graded that `main` has since changed; each re-checked against the plan:

- `README.md` — `main` rewrote the `/codeo:meta` skills-table row (#448); this branch's install paragraph (two lines) is untouched and still names `install.sh`.
- `.devcontainer/README.md` — `main` reworded the host-record paragraphs; this branch's install one-liner and the `install.sh` verification paragraph in the same file are intact.
- `tests/script-help.test.sh` — the conflict above.

No code change beyond the conflict. Also in this round's tree, from the pull request's CI: `3ae7c17` (macOS `wc -l` padding in `t_fixture_serves_a_release`, `==` to `-eq`), pushed before the send-back; QC round 4 did not grade it.

**Documentation pages changed:** none.

**Build:** the `shell` suite's `build` is `true`; exit 0. Checked the resolution with `bash tests/run.sh script-help readme install`: `all cases passed`. The full suites are `/codeo:qc`'s to run.

### Round 6

2026-12-16

(send-back from qc.md round 5)

QC round 5 sent back one blocking finding (K1). Checked against the code before any change: it holds. `tests/install.test.sh` had six `sed -i '<script>' <file>` calls (the `SHA256SUMS` edits at the release fixtures and the two `codeo` completion edits); BSD `sed` reads the script as `-i`'s backup suffix, so the first one aborts the file under `set -euo pipefail`, which is what the `macos` job's log shows. Fixed in `602ad92`:

- **K1** — a new helper `in_sed <sed args> <file>` (above `in_setup`) writes `sed`'s output to a scratch file and copies it back with `cat`, which keeps the file's mode (the staged `codeo` is executable). All six calls use it. The two CRLF edits (`s/$/\r/`) also relied on GNU `sed` expanding `\r` in a replacement, which BSD `sed` does not; they now pass a literal carriage return from `printf '\r'`.

No other GNU-only `sed -i` is left in `tests/install.test.sh` (`grep -n "sed -i" tests/install.test.sh` prints nothing). I cannot run the `macos` job here, so the proof that the file now passes there is that job's result on the pushed head, which `/codeo:qc` reads.

**Documentation pages changed:** none.

**Build:** the `shell` suite's `build` is `true`; exit 0. `bash tests/install.test.sh` ran whole: `all cases passed`; `bash tests/run.sh shellcheck gnu-free`: `all cases passed`. The full suites are `/codeo:qc`'s to run.

### Round 7

2026-12-16

(send-back from qc.md round 6)

QC round 6 sent back one blocking finding (L1). Checked against the code and by reproduction before any change: it holds. `in_run` starts `install.sh` under `env -i`, which drops `PWD`, so the child bash takes `PWD` from `getcwd()`, the physical path; `$scratch` came from `mktemp -d` and kept its logical path, which on macOS is under `/var`, a symbolic link to `/private/var`. `t_cli_relative_codeo_home` builds its expected `install: wrote` lines from `$in_dir`, so they differ from `install.sh`'s (which is right: it is the same directory). Fixed in `064ee23`:

- **L1** — `scratch=$(cd "$(mktemp -d)" && pwd -P)` in `tests/install.test.sh`, so every path the file builds from `$scratch` is the physical one `install.sh` reports. One line at the source, not a change to the case.

Reproduced without a Mac: with `TMPDIR` set to a symbolic link, the file at the previous head fails `t_cli_relative_codeo_home` twice (`stdout:` and `unnormalised:`, the two lines the `macos` job printed); with the change it prints `all cases passed` under the same `TMPDIR` and under the default one. `install.sh` is unchanged. The `macos` job on the pushed head is the check on a real Mac, which `/codeo:qc` reads.

L2 (the `docs/installing.md` sentence on placement failures, J5 again) is non-blocking and left as recorded.

**Documentation pages changed:** none.

**Build:** the `shell` suite's `build` is `true`; exit 0. `bash tests/install.test.sh` ran whole: `all cases passed`; `bash tests/run.sh shellcheck`: `all cases passed`. The full suites are `/codeo:qc`'s to run.

### Round 8

2026-12-16

(answers Copilot's review of #449, recorded in close.md's `## Notes`; close.md has no review-feedback round to name)

Copilot's review of #449 raised four points still open after rounds 5-7 (its `sed -i`, `wc -l` and stale-dossier points were fixed there). Each was checked against the code and the plan before any change, and all four hold. `sync-main.sh`: the branch already contains `origin/main`; `overlap.sh 402` and `base-moved.sh 402` printed nothing. Q3 and Q4 were answered by the engineer (transcribed under each question) and fixed the scope. Built in `8e7800b`:

- **Callers without `--plugin-only` (Q3: proceed here, no plan round).** `scripts/codeo-init.sh` now runs `install.sh --plugin-only --scope … [--version …]`, `.claude/hooks/session-start.sh` runs `bash install.sh --plugin-only`, and the remedy `scripts/doctor.sh` prints is `… | bash -s -- --plugin-only --version <ref>`; `docs/troubleshooting.md`'s transcript of that line matches. Tests: `tests/doctor.test.sh` pins the new remedy; `tests/session-start-hook.test.sh`'s stub records its arguments and every case that runs the installer asserts `ran --plugin-only`; `tests/init.test.sh` gains `the_wizard_installs_the_plugins_only`, the first case that runs the wizard's install step (every other case uses `--skip-install`), through a symlinked plugin root with a stub `install.sh`. With no `claude`, `--plugin-only` fails, so init no longer reports `ok install: plugins` after plugins were skipped.
- **Inherited `CODEO_HOME` (item 3).** `in_setup` in `tests/install.test.sh` runs `unset CODEO_HOME`, so no case inherits it through `in_run`; cases that need a value still set it as a prefix. New `t_setup_clears_an_exported_codeo_home` exports a `CODEO_HOME`, runs a case and checks the helpers land in the scratch home and nothing is written to the exported path.
- **Relative hint (item 4).** `install.sh` prints `…see $repo_url/blob/main/docs/quickstart.md#3-install-the-codeo-command` (a full URL); the expected line in `tests/install.test.sh` and the transcript in `docs/installing.md` match.
- **The launcher (Q4: option A plus one addition).** No new behaviour in `install.sh`. `docs/installing.md` (after the options) and `docs/updating.md` (the opening paragraph) say a run without `--plugin-only` replaces whatever `codeo` command is at `~/.local/bin/codeo`, so an adopted project installs and updates its plugins with `--plugin-only`. Option B, a guard against replacing another project's command, is recorded as `Later work:` in close.md's `## Notes` for triage.

**Checked, not assumed.** Each new guard fails on the old code: with the flag removed from `codeo-init.sh` and the hook, `tests/init.test.sh` reports `install.sh arguments: --scope project --version v9.9.9` and `tests/session-start-hook.test.sh` reports `want [ran --plugin-only] got [ran ]` (8 failures); without the `unset`, `t_setup_clears_an_exported_codeo_home` reports `in_setup left CODEO_HOME=…`. My first draft of that case restored the contributor's value before `in_run` and wrote into the exported directory; fixed, and the whole file now passes with `CODEO_HOME` exported and writes nothing there.

**Documentation pages changed:** `docs/installing.md`, `docs/updating.md`, `docs/troubleshooting.md`.

**Deviation from the plan, per Q3's answer:** seven files the plan does not name were touched: `.claude/hooks/session-start.sh`, `scripts/codeo-init.sh`, `scripts/doctor.sh`, `docs/troubleshooting.md`, `tests/init.test.sh`, `tests/session-start-hook.test.sh` and `tests/doctor.test.sh`. The plan omitted the callers of `install.sh`; the engineer chose to proceed without a plan round, so `/codeo:qc` records the footprint gap as non-blocking.

**Build:** the `shell` suite's `build` is `true`; exit 0. Run whole and passing: `tests/install.test.sh` (also under a symlinked `TMPDIR` and with `CODEO_HOME` exported), `init`, `session-start-hook`, `doctor`, `script-help`, `quickstart`, `readme`, `example`, and `tests/run.sh shellcheck`. The full suites are `/codeo:qc`'s to run.

### Round 9

2026-12-16

(answers Copilot's review of #449, comment r4948270088; close.md has no review-feedback round to name)

Copilot's new inline comment on `install.sh:385` asks to refuse a 404 for a file `SHA256SUMS` lists. Checked against the code and the plan before any change, and it holds: `cli_stage` skipped a 404 on `codeo-serve.sh`, `codeo-pool.sh` or `codeo.1` before `cli_verify` ran, whether or not the sums listed it, and `ensure_home` in `.devcontainer/codeo` (`codeo serve`) downloads a helper missing from the runtime directory from `raw_base`, with no `SHA256SUMS` check. The plan says only that those three files are skipped when they answer 404 (an older release); it is silent on a release that lists one, so this narrows the skip and does not contradict the plan. `sync-main.sh`: the branch already contains `origin/main`; `overlap.sh 402` and `base-moved.sh 402` printed nothing. Fixed in `a6df4e5`:

- `install.sh`, in `cli_stage`: a 404 on one of the three optional files dies with `install: <path> is listed in SHA256SUMS but could not be fetched: HTTP 404; nothing changed` when the sums are loaded and list that path; the skip and its note stay for a release whose sums omit the file or that publishes no sums.
- `tests/install.test.sh`: new `t_cli_listed_optional_file_404_refused` (each of the three files omitted from a release whose sums list it: exit 1, the message above, no `skipped` note, nothing written; and a `--no-sums` release missing `codeo-serve.sh` still installs with the skip note). `t_cli_old_release_skips_serve_and_pool` is unchanged and still pins the older-release skip.
- `docs/installing.md`: the two sentences about a missing optional file now say it is skipped unless the release's `SHA256SUMS` lists it, and that a listed file that cannot be fetched is refused with `nothing changed`.

**Checked, not assumed.** With the guard line removed the new case fails four ways for each of the three files (exit 0, no refusal message, a `skipped` note, files written); with it restored the whole file passes.

**Other open items, unchanged:** the QC round 8 non-blocking findings N1-N7 stand (N5 is the changelog, N3 and N4 are pre-existing wording the engineer may sweep); the unrelated `cmd-mode.test.sh` race on CI shard 2 needs a re-run of that job and is not this change's.

**Documentation pages changed:** `docs/installing.md`.

**Build:** the `shell` suite's `build` is `true`; exit 0. `bash tests/install.test.sh` ran whole: `all cases passed`; `bash tests/run.sh shellcheck`, `script-help`, `quickstart` and `readme`: `all cases passed`. The full suites are `/codeo:qc`'s to run.

## Log

- 2026-12-15 — Q1-Q2 raised · cost: codeo 1.1.1 · 1m · sonnet-5-5 18k in + 773k cached / 3k out · time: model 0m06s · tools 0m24s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m30s · on linux-x86_64
- 2026-12-15 — implemented: 6 tasks, 9 commits · cost: codeo 1.1.1 · 168m · sonnet-5-5 1.2M in + 24.1M cached / 148k out · time: model 97m25s · tools 1m00s · network 0m00s · engineer 69m25s · idle 0m00s · wall 167m50s · on linux-x86_64
- 2026-12-15 — round 2: QC F1-F3 fixed (b0668c6) · cost: codeo 1.1.1 · 9m · sonnet-5-5 107k in + 3.1M cached / 13k out · time: model 8m39s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 8m53s · on linux-x86_64
- 2026-12-15 — round 3: QC G1-G3 fixed (a9ed3f9) · cost: codeo 1.1.1 · 7m · sonnet-5-5 172k in + 5M cached / 12k out · time: model 3m34s · tools 3m39s · network 0m00s · engineer 0m00s · idle 0m00s · wall 7m13s · on linux-x86_64
- 2026-12-15 — round 4: QC H1, H2, H4, H5 fixed (d1e2177) · cost: codeo 1.1.1 · 6m · sonnet-5-5 27k in + 5.5M cached / 8k out · time: model 1m56s · tools 4m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 6m10s · on linux-x86_64
- 2026-12-16 — round 5: merged origin/main, resolved tests/script-help.test.sh (e9ddf2b) · cost: codeo 1.1.1 · 1m · sonnet-5-5 22k in + 1.2M cached / 2k out · time: model 0m18s · tools 0m37s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m55s · on macos-arm64
- 2026-12-16 — round 6: QC K1 fixed, BSD-safe sed in install.test.sh (602ad92) · cost: codeo 1.1.1 · 2m · sonnet-5-5 19k in + 1.3M cached / 4k out · time: model 0m26s · tools 1m37s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m03s · on macos-arm64
- 2026-12-16 — round 7: QC L1 fixed, physical scratch directory in install.test.sh (064ee23) · cost: codeo 1.1.1 · 2m · sonnet-5-5 18k in + 948k cached / 1k out · time: model 0m20s · tools 1m24s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m44s · on macos-arm64
- 2026-12-16 — round 8 stopped at step 4: Copilot review of #449 checked against the code, Q3-Q4 raised, nothing built · cost: codeo 1.1.1 · 1m · sonnet-5-5 30k in + 1.3M cached / 8k out · time: model 1m00s · tools 0m06s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m06s · on macos-arm64
- 2026-12-16 — round 8: Copilot review of #449 fixed (callers pass --plugin-only, fixtures drop CODEO_HOME, full-URL hint, adopted-project docs; 8e7800b) · cost: codeo 1.1.1 · 11m · sonnet-5-5 68k in + 6.9M cached / 26k out · time: model 3m36s · tools 5m41s · network 0m00s · engineer 2m06s · idle 0m00s · wall 11m23s · on macos-arm64
- 2026-12-16 — round 9: listed optional file that 404s is refused, not skipped (a6df4e5) · cost: codeo 1.1.1 · 2m · sonnet-5-5 12k in + 2.4M cached / 6k out · time: model 0m51s · tools 1m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m55s · on macos-arm64
