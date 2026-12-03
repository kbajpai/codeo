# Issue #262 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/262 |
| Branch | `feat/262-add-codeo-update-dry-run` |
| Updated | 2026-12-03 |

## Where this stands

Round 3 is written: the build and the whole suite pass, the three acceptance criteria are met, F10–F13 are fixed and no blocking finding is open. The verdict is clear: next `/codeo:close`. No question is open.

## Questions

None open.

## Notes

- Non-blocking findings from the independent review, none sending the change back on its own: see F2-F9 in Round 1. F3 (a failed `SHA256SUMS` fetch of any kind installs unverified) is already recorded in `implement.md` Notes as later work, with no issue number yet.
- Later work, no issue number yet: F2, F3, F8, F9, F14–F16 (rounds 1–2), F17 (a leftover fragment in `docs/updating.md` and `codeo --check` in `changelog.d/262.md`), F18 (`--check` ignores a missing completion while the docs say "would change at least one file"), F19 (the man-page note under `--check` says "was not updated"), and the over-general release wording for adopted projects. File with `/codeo:triage`.

## Outcome

### Round 1 — 2026-12-03

Graded base: 59b4c8ef8dfa081ecb90cb476d1e6304f3b04e5d

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0); there are no `also changed on main` lines and no `Behind:` line.

**Overlap.** `overlap.sh 262` printed nothing (exit 0); `overlap.sh --outside 262` printed nothing (exit 0), so `tests/codeo-help.test.sh` is covered by plan round 2's footprint.

**Scope.** `scope.sh origin/main HEAD` printed `suite.shell=true` (needed for unclassified paths: `changelog.d/262.md`, `templates/containers.manifest`, the two template files, and the `.codeo/262/` dossiers). No `deploy=` line: no shared environment is configured.

**Build.** Suite `shell`, build command `true`: exit 0, nothing to run.

**Suite.** `bash tests/run.sh` (the whole suite, since the diff alters the code every criterion depends on): ends `all cases passed`, exit 0, 7m16s. The reviewer also ran `codeo-command`, `manpage` and `codeo-help` separately: all pass.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | It exits 0 when current. | met | `t_check_man_page_problem_is_a_note` (exit 0, `codeo is already the newest version`), `t_check_quiet_is_exit_code_only` (current: exit 0 with `--check` and `--dry-run`) |
| 2 | It exits non-zero and lists files when behind. | met | `t_check_same_version_differing_files_is_behind` (exit 100, `Would get:1` and `Hit:2` lines, `1 file would change; run codeo update`), `t_check_without_codeo_home` (six `Would get` lines and `Would fetch 6 files`) |
| 3 | It makes no change to any installed file. | met | `t_check_changes_nothing` (for `--check` and `--dry-run`, four variants: newer version, same version with a script differing, man page only, installed script missing; installed state identical before and after, no `mv`, staging directory gone) |

Folded in from #260 (its criteria are built on this branch; the table above is the init criteria): all met and each has its own `t_update_*` case, except the one that F1 breaks: "A failure at any point leaves every installed file unchanged" holds for a failed download, a checksum mismatch and a failed `mv` (`t_update_failure_at_any_mv_changes_nothing`) but not for an interrupt (F1).

**Further rules.** `overlay.sh qc invariants-extra` exit 3 and no invariants file configured: the criteria are the whole standard.

**Documentation.** The pages the plan named are all changed (`.devcontainer/README.md`, `docs/updating.md`, `docs/setting-up.md`, `docs/container-templates.md`, the man page, the help text, `changelog.d/262.md`). A scan of the added lines for "now", "no longer", "used to" and issue numbers found none. The Mermaid flowchart in `docs/updating.md` was read and matches the flow, but not rendered: no Mermaid renderer (`mmdc`) is installed here. Findings F6, F7 and F9 are documentation that says something untrue in a corner.

**Independent review** (opus, given the criteria and the diff only): Ready to merge — with fixes. Findings, classified:

- **F1 — blocking, `/codeo:implement`'s.** `templates/containers/.devcontainer/codeo:1560-1562` leaves `trap 'exit 130' INT` and `trap 'exit 143' TERM` active while `upd_swap` runs. An interrupt between two `mv`s exits at once, and `upd_cleanup` (line 1257) then removes `$upd_tmp`, which holds the backups, so nothing is rolled back and no message names the mixed state. Root cause (confirmed by reading the code and by the reviewer's reproduction, a wrapper `mv` that sends SIGINT after its third call: exit 130, new `codeo-container.sh`, `codeo-host.sh` and `codeo-sandbox.sh`, old `codeo-track.sh`, `codeo` still v1.0.14, no backups left): the signal traps and the EXIT cleanup know nothing about the swap's rollback. This breaks "a failure at any point leaves every installed file unchanged" and `docs/updating.md`'s "The install is all or nothing". The code does what the plan's Task 2 says, which names failure of an `mv`, not a signal, so the plan did not call for signal handling; the fix is small and inside the existing swap (defer INT and TERM for the length of `upd_swap`, or run the same rollback from the trap), so it goes to `/codeo:implement` and not a new plan round.
- **F2 — non-blocking.** `CODEO_RAW_URL` pointed at a branch (`main`) will refuse every update after the next release: the committed `SHA256SUMS` goes stale as soon as a covered file changes, and the failure reads like tampering. The docs present the variable as a general override.
- **F3 — non-blocking.** Any failure fetching `SHA256SUMS` (a 5xx or a timeout as well as a 404) is read as "no SHA256SUMS published", so the update installs unverified with one note that `-q` hides. #260's criterion says a release without `SHA256SUMS` updates with one note, so the code does what was asked; already in `implement.md` Notes as later work.
- **F4 — non-blocking.** In `--check` the plugin/pin mismatch line prints before `N files would change; run codeo update`, where a real update prints it last (`...codeo:1639-1644`).
- **F5 — non-blocking.** `--check` reports a host ahead of the highest tag (one installed from `main`) as an update (exit 100, `codeo vNEWER → vOLDER`), and `codeo update` would downgrade it. `docs/updating.md` says so on purpose; the man page and help describe 100 as "a newer version, or the same version with a differing file", which is untrue in this case.
- **F6 — non-blocking.** The man page says each script "must also be non-empty"; the code also requires a leading `#!` (`codeo:1581`).
- **F7 — non-blocking.** The man page's `CODEO_RAW_URL` entry describes `codeo update` only; `ensure_home` (`raw_base`, `codeo:601`) still reads it and still defaults to `main`, so a missing script is fetched unverified from `main`.
- **F8 — non-blocking.** `curl` in `upd_fetch` (`codeo:1421`) has no `--connect-timeout` or `--max-time` while `git` is capped at 20 s, so a stalled server hangs `codeo update`.
- **F9 — non-blocking.** `upd_plugin_line` runs `.devcontainer/scripts/codeo-root.sh` from the current directory (`codeo:1398`), which executes an untrusted checkout's script when `codeo update` is run there; the existing `home_clone` code does the same, so it is not new risk.

Also set aside by the reviewer, not findings: concurrent `codeo update` runs, same-origin `SHA256SUMS` (integrity without signature), `upd_size` rounding at 999,950 B, a cross-device man-page `mv`, pre-release tags for `--version`, `--color=always` over `NO_COLOR`, duplicate `SHA256SUMS` entries, and the `CODEO_VERSION` bump (the release script's job). From `implement.md`'s Notes, the deferred Minors (`Would fetch 1 files` grammar and the rest) were not re-raised.

**Routing.** Only F1 blocks, and it is the code's, not the plan's: fix the swap so an interrupt rolls back (or cannot land mid-swap), add a test that sends an interrupt between two `mv`s and asserts every installed file is unchanged, and re-run `/codeo:qc`. F2-F9 are non-blocking; fixing F4, F5, F6 and F7 in the same pass is cheap and keeps the docs true, and the rest can go to `/codeo:triage`.

**Verdict: back to `/codeo:implement`.**


### Round 2 — 2026-12-03

Graded base: 0082fb8747e79451db5a9e7341181fd74022d345

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0); no `also changed on main` lines, no `Behind:` line.

**Overlap.** `overlap.sh 262` printed nothing (exit 0); `overlap.sh --outside 262` printed nothing (exit 0).

**Scope.** `scope.sh origin/main HEAD` printed `suite.shell=true` (unclassified paths: the `.codeo/262/` dossiers, `changelog.d/262.md`, `templates/containers.manifest`, the two template files). No `deploy=` line: no shared environment.

**Build.** Suite `shell`, build `true`: exit 0.

**Suite.** `bash tests/run.sh` (whole): `all cases passed`, exit 0, 5m01s. `bash tools/man-embed.sh --check` exit 0; `bash scripts/containers.sh --check` exit 0 (every rendered file `ok`).

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | It exits 0 when current. | met | `t_check_exits_0_when_current` (`--check` and `--dry-run`: exit 0, `codeo is already the newest version`); the reviewer also ran it in a scratch HOME |
| 2 | It exits non-zero and lists files when behind. | met | `t_check_lists_files_and_exits_100_when_behind` (exit 100, `Would get:` / `Hit:` lines, `4 files would change; run codeo update`) |
| 3 | It makes no change to any installed file. | met | `t_check_changes_nothing` (four variants, state identical, no `mv`), `t_update_check_writes_no_completion`; the reviewer confirmed no `~/codeo`, man directory or completion is written |

**Round 1 recap.** F1 (blocking in round 1) — fixed by `59531c9`: `t_update_signal_during_swap_changes_nothing` (INT after each of six `mv`s, TERM after the third) passes and the reviewer found the swap rolls back and exits 130/143. F4, F5, F6, F7 fixed by `59531c9` and `5d6a6f5`. F2, F3, F8 and F9 stay non-blocking later work.

**Further rules.** `overlay.sh qc invariants-extra` exit 3; no invariants file. `overlay.sh qc wiki-rules` exit 3. The Mermaid flowchart in `docs/updating.md` was not re-rendered (no `mmdc`).

**Independent review** (opus, criteria and diff only): "Ready to merge? With fixes." Report: `qc2-review.md` in the session scratchpad. Findings, each checked against the code by this pass:

- **F10 — blocking, `/codeo:plan`'s.** `templates/containers/.devcontainer/codeo:1505-1531` (`upd_resolve`) reads release tags from `https://github.com/@REPO_SLUG@.git` and downloads from `raw.githubusercontent.com/@REPO_SLUG@/<tag>`. The template is rendered per adopting project (`scripts/containers.sh:81` fills `@REPO_SLUG@` with that project's `owner/repo`), so an adopted project's `codeo update` now looks for `vX.Y.Z` tags in its own repository. A project with none fails with `cannot read the releases: no release tag found` (exit 1) where before it downloaded from its base branch (`@BASE_BRANCH@`, `0082fb8:...codeo:775`); a project that tags its own app `vX.Y.Z` installs that tag's files, checked against no `SHA256SUMS`. `docs/container-templates.md:24` and `:140` still say the command downloads from `@BASE_BRANCH@`, while the help, man page and README say "the codeo repository", so the docs disagree with each other for adopters. The code does what plan Task 1 says (it names `@REPO_SLUG@` in `upd_resolve`); the plan never decides what an adopted project's update follows, so only a new plan round can settle it: adopters keep updating from `@BASE_BRANCH@` (tags only for codeo's own repository), or adopters need their own release tags, or the tag source is codeo's repository whatever the project. The engineer's call.
- **F11 — non-blocking, `/codeo:implement`'s.** `...codeo:1880-1884`: when every file is a `Hit` the update returns before `upd_completions`, so a host that lacks the completion files (a failed earlier write, or a deleted file) never gets them from `codeo update`, and the sentence that said to run it again was removed from `docs/updating.md`.
- **F12 — non-blocking, `/codeo:implement`'s.** `.devcontainer/README.md:129`: the command table row lost `codeo completion bash|zsh` in the #263 merge (origin/main has it), while the paragraph above says the commands are in that table.
- **F13 — non-blocking, `/codeo:implement`'s.** The documented output (`.devcontainer/README.md:116`, `docs/updating.md`) does not mention the `installing/installed <shell> completion` lines a real update prints, and `changelog.d/262.md` says the `installing`/`installed` messages are gone.
- **F14 — non-blocking.** `upd_plugin_line` (`...codeo:1586`) runs `.devcontainer/scripts/codeo-root.sh` from the current directory, `--check` included (F9 from round 1, same cause).
- **F15 — non-blocking.** A real Ctrl-C landing in `mv` itself reports exit 1 and "could not be installed" instead of 130 (round 1's Minor, same cause).
- **F16 — non-blocking.** `SHA256SUMS` fetch failure is treated as "none published" (F3 again); `-q` does not silence the completion notes; the rollback message says "codeo-sandbox.sh are new" for one file; `CODEO_REPO_URL` picks the tag but the files come from `@REPO_SLUG@`; a mode-644 script with identical content counts as `Hit`.

Set aside by the reviewer, not findings: exit 100 and the `--check`/`--dry-run` synonym (settled in the plan), the move from `main` to release tags for codeo itself, the apt-style wording, the cross-filesystem man-page move, symlinked installed scripts, concurrent `codeo update` runs, `tools/release.sh`.

**Routing.** F10 blocks and is the plan's: Task 1 does what it says, and the plan left open what an adopted project's update follows. Round 3 of `/codeo:plan` should settle that with the engineer, then `/codeo:implement` fixes it together with F11-F13 (cheap, and they keep the docs true); F14-F16 can go to `/codeo:triage`.

**Verdict: back to `/codeo:plan`.**


### Round 3 — 2026-12-03

Graded base: 1b72fd4b084c99f6b4b18f7c7474e10499c22386

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0); no `also changed on main` lines, no `Behind:` line.

**Overlap.** `overlap.sh 262` printed nothing (exit 0); `overlap.sh --outside 262` printed nothing (exit 0).

**Scope.** `scope.sh origin/main HEAD` printed `suite.shell=true` (unclassified paths: the `.codeo/262/` dossiers, `changelog.d/262.md`, `templates/containers.manifest`, the two template files). No `deploy=` line: no shared environment.

**Build.** Suite `shell`, build `true`: exit 0.

**Suite.** `bash tests/run.sh` (whole): `all cases passed`, exit 0. `bash tools/man-embed.sh --check` exit 0; `bash scripts/containers.sh --check` exit 0 (every rendered file `ok`). The reviewer also ran `tests/codeo-command.test.sh`, `tests/template-manifest.test.sh` and `tests/manpage.test.sh`: all passed.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | It exits 0 when current. | met | `t_check_exits_0_when_current` (`--check` and `--dry-run`: exit 0, `codeo is already the newest version`); `t_check_adopted_project` for an adopted project |
| 2 | It exits non-zero and lists files when behind. | met | `t_check_lists_files_and_exits_100_when_behind` (exit 100, `Would get:` / `Hit:` lines, files-would-change line) |
| 3 | It makes no change to any installed file. | met | `t_check_changes_nothing` (four variants, state identical, no `mv`), `t_update_check_writes_no_completion` |

**Earlier rounds, recapped.** F1 (blocking in round 1) — fixed by `59531c9`. F10 (blocking in round 2) — fixed by `aa0e3a4` (plan round 3, Q9 A): an adopted project's `codeo update` downloads from its base branch, looks up no tag, refuses `--version`, prints no SHA256SUMS note; `t_update_adopted_project_follows_its_base_branch`, `_ignores_its_own_tags`, `_version_flag_refused`, `_without_sums_is_silent` pass. F11 (completions written when missing or different, also on the already-newest path, never by `--check`) — fixed, `t_update_current_host_installs_missing_completions` and `t_update_rewrites_a_stale_completion` pass. F12 (README table row) and F13 (completion lines documented) — fixed in `aa0e3a4`.

**Further rules.** `overlay.sh qc invariants-extra` exit 3; no invariants file. `overlay.sh qc wiki-rules` exit 3. The Mermaid flowchart in `docs/updating.md` was not rendered (no `mmdc`).

**Documentation.** `docs/updating.md`, `docs/setting-up.md`, `docs/container-templates.md`, `.devcontainer/README.md`, the man page and `changelog.d/262.md` describe both modes, `--check`, the checksums, rollback and the completion lines. No page prose talks about the issue (the changelog's `(#262)` tags follow that directory's convention). Defects in the wording are F17 and F18 below.

**Independent review** (opus, criteria and diff only): "Ready to merge? With fixes", no Critical, no Important. Report: `qc3-review.md` in the session scratchpad. Findings, each checked against the code or page by this pass:

- **F17 — non-blocking, `/codeo:implement`'s.** `docs/updating.md:142`: "…and its man page `codeo.1` the files it downloaded." is a leftover fragment; drop it. `changelog.d/262.md:10` says "`codeo --check` never writes one"; it should read `codeo update --check`.
- **F18 — non-blocking, `/codeo:implement`'s.** `--check` exits 0 and says the host is the newest version when every downloaded file is identical, though a completion file is missing or stale, which a following `codeo update` would write (pinned on purpose by a test). The help, man page, README and `docs/updating.md` say "exit 100 when an update would change at least one file"; word them as the six downloaded files, or say completions are not counted.
- **F19 — non-blocking.** Under `--check` a man page that cannot be downloaded prints "…; the man page was not updated"; "would not be updated" is accurate (`t_check_man_page_problem_is_a_note` pins the current text). Cosmetic.
- Carried, non-blocking, unchanged: F2, F3, F8, F9, F14, F15, F16, the help/man/`docs/updating.md` wording that is over-general about releases for adopted projects, and an adopter whose codename is `codeo` read as codeo's own repository. None is filed; see Notes.

Set aside by the reviewer: whether the release-tag, checksum, rollback and apt-style work belongs in this issue (the plan's call, folded in with #260); the "Fetched 0 files" report when only the man page differs and its install fails; `upd_plugin_line` running `codeo-root.sh` from `$PWD` (F14).

**Routing.** No blocking finding. All three criteria are met, the build and the whole suite pass, and F10–F13 are fixed. F17–F19 are documentation or cosmetic and, on their own, send nothing back.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-03 — round 1: build and suite pass, three criteria met, one blocking finding (F1), back to implement · cost: codeo 1.0.14 · 8m · opus-5-5 221k in + 4.1M cached / 25k out · sonnet-5-5 139k in + 830k cached / 6k out
- 2026-12-03 — round 2: build and suite pass, three criteria met, round 1 fixes confirmed, one blocking finding (F10, adopted projects' update source), back to plan · cost: codeo 1.0.14 · 6m · opus-5-5 232k in + 3.3M cached / 27k out · sonnet-5-5 125k in + 606k cached / 5k out
- 2026-12-03 — round 3: build and suite pass, three criteria met, F10–F13 confirmed fixed, no blocking finding (F17–F19 non-blocking), clear to close · cost: codeo 1.0.14 · 7m · opus-5-5 190k in + 2.4M cached / 15k out · sonnet-5-5 105k in + 403k cached / 1k out
