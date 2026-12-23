# Issue #568 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/568 |
| Branch | `feat/568-wire-single-engine-host-modes` |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Initialized. Branch `feat/568-wire-single-engine-host-modes` off `main` at `0bf4a838560d291c63e1e223b77d25bbaa42e555`. Next: `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-23 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/568 — Wire single-engine host modes (claude / agy) into devcontainer templates, install.sh, host codeo CLI, and user docs/wiki |
| State | open · labels `enhancement`, `priority: medium`, `agy` |
| Branch | `feat/568-wire-single-engine-host-modes` off `main` at `0bf4a838560d291c63e1e223b77d25bbaa42e555` |
| Board | Ready → In progress |

**Problem.** #558 made `agy` a native single-engine host for the plugin, hooks and review scripts,
but left devcontainer templates, `install.sh`, the host `codeo` CLI and user docs behind. Plugin
install and update are still Claude-first, `codeo go` has no `agy` path, and docs still describe
`agy` mainly as a second reviewer. Wire both single-engine modes through end to end.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `install.sh` and `codeo update` can install and update `codeo` for `agy` cleanly without requiring `claude` to be installed or signed in (and vice versa for `claude` mode).
- [ ] Devcontainer startup (`plugins.sh`, `devcontainer-start.sh`) initializes `codeo` cleanly in `agy`-only mode without requiring Claude auth or printing Claude-only TODOs when in `agy` mode.
- [ ] User-facing docs and `codeo.1` accurately document native `agy` usage, single-engine defaults, and cross-engine opt-in.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

**Out of scope.** `agy` transcript parsing for `usage.sh` / `clock.sh` (tracked separately);
`claude -p` read-only review backend (tracked separately); Antigravity App / IDE GUI verification.

**Open at intake.** The issue lists no unresolved questions. It was filed with no intake dossier.

## Log

- 2026-12-23 — initialized: branch feat/568-wire-single-engine-host-modes off main at 0bf4a838560d291c63e1e223b77d25bbaa42e555 · cost: codeo 1.7.0 · 0m · sonnet-5-6 55k in + 269k cached / 4k out · time:  · time: model 0m21s · tools 0m01s · network 0m05s · engineer 0m00s · idle 0m00s · wall 0m27s · on linux-x86_64
