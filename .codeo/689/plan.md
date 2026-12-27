# Issue #689 — plan

| | |
|---|---|
| Issue | [#689](https://github.com/kbajpai/codeo/issues/689) — gate: post codeo/gate as a GitHub App so gate.appId can be pinned |
| Branch | `feat/689-gate-post-codeo-gate-github` |
| Updated | 2026-12-27 |

## Where this stands

Plan complete and ready for `/codeo:implement`.

## Questions

None.

## Notes

- Key lives strictly on the gatekeeper, outside the repository, mode `0600` (or `0400` — `mode & 077 == 0`), resolved from `CODEO_GATE_APP_KEY_FILE` -> per-user `gate.json` `appKeyFile` -> `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate-app-<appId>.pem`.
- `lib/gate-app.sh` is Bash 3.2 + BSD/macOS portable because `scripts/release.sh` sources it and runs on macOS.
- Installation access token is passed strictly per-command (`GH_TOKEN="$_GATE_APP_TOKEN" gh api ...`) for `codeo/gate` status writes only, never exported, and proactively refreshed within 300s of `expires_at` (plus reactive refresh on HTTP 401).

## Outcome

Plan: `docs/plans/689-gate-post-codeo-gate-github.md`.

**Decisions.**
- Add `lib/gate-app.sh` (RS256 JWT via `openssl`, installation lookup, scoped `statuses: write` token minting, proactive + reactive refresh, fail-closed key validation including permission and outside-repo checks, and token/path redaction).
- Extend `lib/gate-user.sh` with per-user `appKeyFile` (never stored in `.codeo/config.json`, never printed in `settings`/`status`).
- Wire `lib/gate-app.sh` into `scripts/gate.sh` (`run_pr`, `gate_reload_trusted_settings`, `gate_status`) and `scripts/release.sh` (`post_gate_status`, pre-gate, post-approval, pin-only resume, and `merge_verified_pin_pr`), failing closed before any suite or merge with zero fallback to the operator's login.
- Emit clear warnings in `scripts/gate.sh` and `scripts/doctor.sh` when `gate.appId` is combined with a local `runner: "host"` suite (and not when `gate.appId` is unset, no host suite is configured, or `gate.linuxMode == required`).
- Register `/lib/gate-app.sh` in `.github/CODEOWNERS`, `tools/rulesets.sh`, `tests/rulesets.test.sh`, and `tests/gnu-free.test.sh`.

**Rejected.** Exporting `GH_TOKEN` into the shell environment (would contaminate non-status `gh` calls and risk leaking into child processes); falling back to the operator's login when the App token is unusable (explicitly prohibited); storing key paths in `.codeo/config.json` (key lives only on the gatekeeper); OS-user separation for host suites (explicitly out of scope per issue Q2).

**Documentation.** `docs/gate.md`, `docs/configuration.md`, `lib/env.sh`, `changelog.d/689.md`, and `docs/plans/689-gate-post-codeo-gate-github.md`.

### Footprint

```
files:      .github/CODEOWNERS, lib/env.sh, lib/gate-app.sh, lib/gate-user.sh, scripts/doctor.sh, scripts/gate.sh, scripts/release.sh, tools/rulesets.sh, docs/configuration.md, docs/gate.md, docs/plans/689-gate-post-codeo-gate-github.md, changelog.d/689.md, tests/doctor-3.test.sh, tests/gate-app.test.sh, tests/gate-user.test.sh, tests/gnu-free.test.sh, tests/release-runner.test.sh, tests/rulesets.test.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-27 — planned: docs/plans/689-gate-post-codeo-gate-github.md · cost: unavailable
