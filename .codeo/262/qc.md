# Issue #262 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/262 |
| Branch | `feat/262-add-codeo-update-dry-run` |
| Updated | 2026-12-03 |

## Where this stands

Round 1 is written: the build and the whole suite pass and the three acceptance criteria are met, but one blocking finding goes back to `/codeo:implement` (an interrupt during the install swap leaves a mixed install and deletes the backups). No question is open.

## Questions

None open.

## Notes

- Non-blocking findings from the independent review, none sending the change back on its own: see F2-F9 in Round 1. F3 (a failed `SHA256SUMS` fetch of any kind installs unverified) is already recorded in `implement.md` Notes as later work, with no issue number yet.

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

## Log

- 2026-12-03 — round 1: build and suite pass, three criteria met, one blocking finding (F1), back to implement · cost: codeo 1.0.14 · 8m · opus-5-5 221k in + 4.1M cached / 25k out · sonnet-5-5 139k in + 830k cached / 6k out
