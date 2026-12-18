# Issue #452 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/452 |
| Branch | `fix/452-stop-install-sh-replacing-another` |
| Owner | kbajpai |
| Updated | 2026-12-17 |

## Where this stands

Branch `fix/452-stop-install-sh-replacing-another` cut off `main` at `6d7dad7a456ec3264dcbac334114c1dcd267d034`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-17 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/452 — Stop install.sh replacing another project's rendered codeo launcher and close the #402 installer leftovers |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/452-stop-install-sh-replacing-another` off `main` at `6d7dad7` |
| Board | Ready → In progress |

**Problem.** `install.sh` installs the `codeo` host command, man page and completions, and a plain or `--cli-only` run overwrites `~/.local/bin/codeo` even when it is another project's rendered launcher (it embeds that project's repository and codename). That is the first item; how it is detected is `/codeo:plan`'s to decide. The issue also closes the installer wording, error-message, doc and test leftovers `/codeo:qc` recorded as non-blocking across nine rounds of #402 (PR #449): F4 (the set-up hint reprints on every upgrade), F5 (message does not name `--plugin-only`), F6 (rename loop has no rollback), G4 (missing-tools advice recommends `--cli-only` though it needs curl), G5 (`--version` before v1.0.12 fails without saying why), H2 (`--help` overstates the SHA256SUMS check), H3 (`--scope project` silently ignored without `claude`), H4 (transcript test ignores stderr; README plain command never run as written), H5/J2 (transcripts say v1.0.14, which prints other notes), J1 (hash tool checked late), J4 (Mermaid chart order). Each item is checked against `main` first, since some may have moved, and is fixed or recorded under `Out of Scope` with its reason.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A plain and a `--cli-only` run on a machine whose `~/.local/bin/codeo` is a rendered project launcher do not overwrite it silently, and a test covers it.
- [ ] A second run of `install.sh` at the same release, with the man page and completions unchanged, does not print the "set your shell up once" hint.
- [ ] The F5 message names `--plugin-only`; the G4 message does not recommend `--cli-only` when `curl` is missing.
- [ ] Every statement in `install.sh --help`, `docs/installing.md` and `docs/updating.md` named above matches a real run, and the transcripts say which release they were taken from.
- [ ] The transcript test fails when an unexpected line appears on stderr, and the README's plain command is run as written.
- [ ] Each item above is either fixed or recorded under the issue's `Out of Scope` with its reason.

**Out of scope.** A 404 on a `SHA256SUMS`-listed file and the relative `docs/quickstart.md` path in the set-up hint (fixed in `9c30fbf`); making `codeo update` replace `install.sh` (#406); documentation consolidation and the wiki refresh (#407).

**Open at intake.** The launcher-detection method is left to `/codeo:plan`. Each leftover is to be checked against `main` before changing it. Copilot threads: https://github.com/kbajpai/codeo/pull/449#discussion_r4947232651 and https://github.com/kbajpai/codeo/pull/449#discussion_r4948005852. Related: #406, #407, #450.

## Log

- 2026-12-17 — initialized: branch fix/452-stop-install-sh-replacing-another off main at 6d7dad7a456ec3264dcbac334114c1dcd267d034 · cost: codeo 1.3.0 · 0m · sonnet-5-5 23k in + 353k cached / 3k out · time: model 0m16s · tools 0m00s · network 0m14s · engineer 0m00s · idle 0m00s · wall 0m30s · on linux-x86_64
