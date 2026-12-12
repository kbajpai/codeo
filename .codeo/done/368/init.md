# Issue #368 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/368 |
| Branch | `feat/368-replace-mktemp-u-wiki-sh` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Branch `feat/368-replace-mktemp-u-wiki-sh` cut off `main` at `193c57a9b96ec44790e202cda76213f83556b5cb`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-12 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/368 — Replace mktemp -u in wiki.sh and make codeo update and tests/run.sh macOS-friendly |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/368-replace-mktemp-u-wiki-sh` off `main` at `193c57a` |
| Board | Ready → In progress |

**Problem.** Three small hardening and macOS-portability cleanups: `scripts/wiki.sh` `clone_tree()` (line 715) uses `mktemp -u` for `GIT_INDEX_FILE`, which races in a shared temp directory and leaks the path if interrupted; `cmd_update()` in `.devcontainer/codeo` (line 2567) and its template use `readlink -f`, which fails on macOS before 12.3, while `.devcontainer/codeo-serve.sh` already has a portable `resolve_link`; `tests/run.sh` (line 17) falls back to 2 workers when `nproc` is absent instead of `sysctl -n hw.ncpu`. `templates/containers.manifest` follows if the managed `codeo` template changes.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `scripts/wiki.sh` contains no `mktemp -u`, creates its temporary git index inside a private `mktemp -d` directory, and cleans it up on both success and failure.
- [ ] `.devcontainer/codeo` resolves symlinks in `cmd_update` without `readlink -f`, and `tests/codeo-command.test.sh` passes.
- [ ] `tests/run.sh` uses `sysctl -n hw.ncpu` when `nproc` is unavailable and `CODEO_TEST_JOBS` is unset, and falls back to `2` when neither is available.
- [ ] `scripts/containers.sh --check` and `bash tests/run.sh` pass, and `shellcheck` is clean.

**Out of scope.** Changing `wiki.sh` fingerprint or clone verification logic (#352); the larger macOS GNU `date`/`sed` fixes in `inflight.sh`, `intake.sh`, `qc-verdict.sh`, `dossier-check.sh` and `tools/release.sh` (separate issue).

**Open at intake.** None.

## Log

- 2026-12-12 — initialized: branch feat/368-replace-mktemp-u-wiki-sh off main at 193c57a9b96ec44790e202cda76213f83556b5cb · codeo 1.1.1 · 0m · sonnet-5-5 22k in + 298k cached / 2k out ·  · time: model 0m17s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m25s · on linux-x86_64
