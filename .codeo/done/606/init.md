# Issue #606 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/606 |
| Branch | `docs/606-review-overhaul-codeo-1-man` |
| Owner | kbajpai |
| Updated | 2026-12-25 |

## Where this stands

Initialized on branch `docs/606-review-overhaul-codeo-1-man` off `main` at `087a6b95`. Next: `/codeo:plan`. No open questions.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/606 — Review and overhaul `codeo(1)` man page for accuracy, completeness, scannability, and roff hygiene |
| State | open · labels `documentation`, `priority: medium` |
| Branch | `docs/606-review-overhaul-codeo-1-man` off `main` at `087a6b95` |
| Board | Ready → In progress |

**Problem.** The `codeo(1)` man page has drifted since the v1.6–v1.9 additions: several flags lack `OPTIONS` entries,
descriptions and examples are stale, and the long flat `COMMANDS` list is hard to scan. Roff source has unescaped
hyphens, raw UTF-8 symbols and lint `STYLE` notes. The `codeo help` texts, and so completions, share some gaps.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Every command, subcommand, flag, exit code, environment variable and file in `codeo` is accurately documented in `codeo.1`, with no duplicate or missing `OPTIONS` entries.
- [ ] Each command's help text lists every flag that command accepts and describes `pool.conf` as the code reads it; `codeo completion bash|zsh` offers the added flags.
- [ ] `NAME`, `DESCRIPTION`, command prose and `EXAMPLES` cover worktrees, `codeo project`, `codeo engine`, pool capability tags, the `codeo serve hosts` table and `codeo gate`.
- [ ] `COMMANDS` is organised with `.SS` subsections, and `man codeo` renders cleanly at 80 columns on Linux and macOS.
- [ ] `mandoc -T lint` prints nothing, `STYLE` notes included, for both `templates/containers/.devcontainer/codeo.1` and `.devcontainer/codeo.1`.
- [ ] Literal flags and filenames in the page use `\-`, and it has no raw UTF-8 `✓`/`✗`.
- [ ] `bash tools/man-embed.sh --check`, `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh` and `bash tests/run.sh` pass.

**Out of scope.** Changing what `codeo` does (behaviour, flags, exit codes; output is unchanged apart from help texts
and the completions generated from them). Rewriting the Markdown docs under `docs/`, except where a cross-link or
summary directly contradicts `codeo.1`.

**Open at intake.** For `/codeo:plan`: does `codeo(1)` stay one page or do large groups get their own pages; should
`tests/manpage.test.sh` guard against unescaped `--flag` hyphens and check that every synopsis flag has an `OPTIONS` entry.

## Log

- 2026-12-25 — initialized: branch docs/606-review-overhaul-codeo-1-man off main at 087a6b95 · cost: codeo 1.9.0 · 0m · sonnet-5-6 63k in + 342k cached / 3k out · time: model 0m18s · tools 0m01s · network 0m05s · engineer 0m00s · idle 0m00s · wall 0m24s · on linux-x86_64
