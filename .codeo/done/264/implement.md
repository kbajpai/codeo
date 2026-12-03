# Issue #264 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/264 |
| Branch | `fix/264-one-codeo-update-should-install` |
| Updated | 2026-12-03 |

## Where this stands

Round 1 is built: all six tasks of `docs/plans/2026-12-03-man-page-bootstrap-264.md` are committed, each passed its task review, and the final whole-branch review found nothing blocking. The configured build (`true`) exits 0. Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-03 — `sync-main.sh`: the branch already contained `origin/main`; `overlap.sh` printed nothing. No shared environment is configured, so no lease and no deploy.
- 2026-12-03 — every implementer and reviewer ran on `sonnet` (the project's subagent model), the final whole-branch review included.

## Outcome

**Built.** All six tasks:
1. `tools/man-embed.sh` and `tests/man-embed.test.sh` (66b8067).
2. `ensure_man_page` and the embedded page in the template `codeo`, called from `main` for every command but `update`; the man page's ENVIRONMENT prose; templates stamped (`codeo` 3, `codeo.1` 2), manifest and rendered copies regenerated (20ac92a).
3. A frozen v1.0.12 `codeo` as `tests/fixtures/codeo-1.0.12` and `t_one_update_from_a_codeo_without_the_man_page_installs_it`: the old command's update leaves no page, the next `help` installs it (c7d102a).
4. `tools/release.sh prepare` runs `man-embed.sh` after `move_versions` and before `--stamp` (dc11b37).
5. Documentation (1c0114a).
6. `changelog.d/264.md` (cf7bebd).

**Documentation pages changed.** `docs/updating.md`, `docs/quickstart.md`, `.devcontainer/README.md` (the update paragraph and the `man codeo` paragraph), `CONTRIBUTING.md`, `docs/release-checklist.md`, and the man page. The plan named exactly these; nothing unplanned was written. No wiki module.

**Build result.** The `shell` suite's build is `true`: exit 0. As a bonus check outside this skill's remit, the task-6 implementer ran `bash scripts/containers.sh --check` (14 lines `containers: ok`) and `bash tests/run.sh` (exit 0, all passed, 307 s); `/codeo:qc` grades the suites itself.

**Deviations from the plan.**
- The docs test greps `a second time to install`, not `second time`: `.devcontainer/README.md:356` has an unrelated "read a second time". The plan's proof grep `grep -rn 'second time' …` therefore prints that one line; nothing else.
- `tests/release.test.sh`'s `numstat` assertion for the template `codeo` moved from 2/2 to 3/3, because `prepare` now also moves the embedded `.TH` line. The reviewer judged it a legitimate consequence.
- The pages do not link the plan for the why (the plan's interface line said they would); pages under `docs/` do not link plans, and the page rules forbid history.
- Task 2's implementer fixed a bug its own test caught: a `return 1` inside a `{ …; } || true` group made `help` exit 1 when the man directory could not be created.

**Parked Minors (none blocks merge):**
- Final review: the docs do not say outright that a page deleted on purpose comes back on the next command (`docs/updating.md`, `.devcontainer/README.md:116`, `:184`). Q2 chose "only when missing", so it follows; one clause ("so deleting the page does not stick") would state it.
- Final review: `codeo foo` or a usage error in a fresh `HOME` still creates `~/.local/share/man/man1/codeo.1`, because the bootstrap runs before arguments are checked. Plan reading: "any command except update".
- `tools/man-embed.sh:170-171`: `--check` creates and removes a temp file beside the target. `:160-164`: a page line that looks like a marker is not guarded.
- Tests: the existing-page case does not check status or stderr; the update-skip case does not check stdout; the unwritable case covers only a regular file at `~/.local`; `tests/quickstart.test.sh:184-187` guards one exact phrase and skips `quickstart.md` in the positive check; the premise-check message at `tests/codeo-command.test.sh:1783` does not name the premise.

## Log

- 2026-12-03 — implemented: 6 of 6 tasks, each reviewed clean on sonnet; final review clean; build `true` exit 0; no lease, no deploy · cost: codeo 1.0.14 · 53m · sonnet-5-5 552k in + 14.4M cached / 88k out
