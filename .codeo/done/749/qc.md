# Issue #749 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/749 |
| Branch | `feat/749-feat-agy-container-parity-turbo` |
| Updated | 2026-12-31 |

## Where this stands

Verdict: **CLEAR**. All 183/183 tests, shellcheck, containers check, and independent code review passed cleanly. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — clear

**Verdict: clear** — ready for `/codeo:close`.

**Suites:**
- `containers`: PASS (`bash scripts/containers.sh --check`)
- `shellcheck`: PASS (`bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh`)
- `tests`: PASS (`bash tests/run.sh` — 183/183 files passed, `all cases passed`, including new `tests/agy-container-parity.test.sh` and `agy plugin validate`)

**Acceptance Criteria:**
- [x] On a fresh `agy`-mode container start, `~/.gemini/antigravity-cli/settings.json` sets `"agentMode": "accept-edits"`, `"toolPermission": "always-proceed"`, `"artifactReviewPolicy": "always-proceed"`, preserves credential/`rm -rf` denies and `command(sudo)` ask, omits `command(git push)` and `command(gh)` from `ask`, includes the container workspace path in `trustedWorkspaces`, and configures `title.command` to run `window-title.sh --print` (`tests/agy-container-parity.test.sh`).
- [x] An existing user `~/.gemini/antigravity-cli/settings.json` is not clobbered; only `trustedWorkspaces` is safely merged (and invalid JSON / non-array `trustedWorkspaces` is left untouched with a TODO).
- [x] In an `agy`-mode container shell, interactive `agy` passes `--remote-control` automatically while subcommands and print/prompt/help/version flags do not (`tests/agy-container-parity.test.sh`).
- [x] Under `agy`, `session-title.sh` titles a new container conversation `<codename> [home|#N] · <NN>-<convId8>` via `ConversationService/UpdateConversation` using the shared `.git/codeo/session-seq` ledger, leaves manually renamed conversations untouched, refreshes `window-title.sh`, and exits 0 silently when `ConversationService` is unavailable.
- [x] `hooks.json` registers `hooks/session-title.sh` alongside existing `PreToolUse`/`PreInvocation`/`PostToolUse`/`Stop` hooks without breaking `home-guard.sh`, `subagent-model.sh`, or `live-signal.sh`, and `agy plugin validate` exits 0.
- [x] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, and `bash tests/run.sh` (183/183) pass cleanly.

**Independent Code Review:**
- Reviewer: `QC Code Reviewer #749` (`research` subagent)
- Verdict: **CLEAR** (no blocking findings; 3 non-blocking polish notes recorded for future consideration: `curl -K -` stdin CSRF header, `--remote-control=*` flag match, and expanding `session-title.sh` header comment).

## Log

- 2026-12-31 — qc round 1: CLEAR (183/183 tests pass, shellcheck/containers pass, independent code review CLEAR) · cost: unavailable · time: unavailable
