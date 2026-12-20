# Issue #499 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/499 |
| Branch | `feat/499-enhance-codeo-list-codeo-ls` |
| Owner | kbajpai |
| Updated | 2026-12-19 |

## Where this stands

Branch `feat/499-enhance-codeo-list-codeo-ls` cut off `main` at `6a97f68e6ac4c8fb85fae70905be96bc7b7aae5e`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-19 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/499 — Enhance codeo list with a codeo ls alias and richer developer output |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/499-enhance-codeo-list-codeo-ls` off `main` at `6a97f68` |
| Board | Ready → In progress |

**Problem.** `codeo list` (`.devcontainer/codeo`, `cmd_list`) prints only four unaligned fields (`#<N> <kind> <state> <branch>`). There is no `codeo ls` shorthand, columns zig-zag across issue-number widths and kinds, the caller's home container is silently omitted, and the container name, workspace volume, image, uptime or stopped age, and working-tree state are all hidden, forcing manual `docker ps` / `docker volume ls` / `docker inspect` / `docker stats` follow-ups. The issue asks for a `codeo ls` alias (both names working identically), aligned columns with a header and the extra local facts, and a `--verbose` / `--full` mode for deeper detail.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `codeo ls` and `codeo list` work identically, including `--help`, `codeo help ls`, bash/zsh completions, and the man page (`codeo.1`).
- [ ] Default output renders aligned columns including container/sandbox name, workspace volume (or sandbox path), state/uptime, and branch/working-tree state (plus home container visibility per the plan), while preserving ownership filtering, legacy `unowned` handling, and partial-failure exit status (`1`).
- [ ] `codeo ls --verbose` (and `--full`) prints the extended details (image, image freshness, detailed volumes/labels, resources, and lock summary) without mutating or starting stopped environments.
- [ ] Help text (`-h` / `--help`), `man-embed.sh --check`, `containers.sh --check`, `tools/shellcheck.sh`, `tests/mac-check.sh`, and `bash tests/run.sh` (including `codeo-command` and `script-help` suites) pass.

**Out of scope.** Pool-aware multi-host listing on a controller (tracked in #383; the columns are to be designed so a host column composes); network queries (GitHub PR status, board status, `git fetch`); changing `codeo shell`, `codeo rm`, `codeo open` or `codeo done`.

**Open at intake.** The issue leaves three things to settle at planning: whether `codeo ls` is documented as an alias of `codeo list` or becomes the primary name; the exact column split between the default output and `--verbose` / `--full`; and whether the `home` container and orphaned caller volumes appear by default or under `--verbose` / `--all`, including whether any existing script parses `codeo list`'s unaligned text.

## Log

- 2026-12-19 — initialized: branch feat/499-enhance-codeo-list-codeo-ls off main at 6a97f68e6ac4c8fb85fae70905be96bc7b7aae5e · cost: codeo 1.4.0 · 1m · sonnet-5-5 24k in + 628k cached / 3k out · time: model 0m16s · tools 0m01s · network 0m15s · engineer 0m00s · idle 0m00s · wall 0m32s · on linux-x86_64
