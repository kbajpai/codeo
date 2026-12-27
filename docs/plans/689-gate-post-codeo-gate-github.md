# Issue #689 — Post `codeo/gate` as a GitHub App so `gate.appId` can be pinned

## Problem

`gate.appId` pins the `codeo/gate` required commit status to a GitHub App in `.github/rulesets/codeo-gate.json` (`scripts/rulesets.sh`, `tools/rulesets.sh`) and is verified by `/codeo:doctor`. However, `scripts/gate.sh` and `scripts/release.sh` post `codeo/gate` statuses with the operator's own `gh` login, and nothing in codeo authenticates as the App. Enabling `gate.appId` therefore blocks every merge.

## Architecture

Add a Bash 3.2 + BSD/macOS-portable GitHub App status-authentication library `lib/gate-app.sh` shared by `scripts/gate.sh` and `scripts/release.sh`, extend the per-user settings file (`lib/gate-user.sh`) with `appKeyFile`, emit host-runner warnings in `scripts/gate.sh` and `scripts/doctor.sh`, and document the full App setup, roll-out, recovery, and known limit in `docs/gate.md` and `docs/configuration.md`.

```mermaid
flowchart TD
  A["gate.sh / release.sh starts"] --> B{"gate.appId set?"}
  B -- no --> OP["post codeo/gate with operator gh login (no key read)"]
  B -- yes --> K["gate_app_init: resolve key (CODEO_GATE_APP_KEY_FILE -> gate.json appKeyFile -> ~/.config/codeo/gate-app-ID.pem)"]
  K --> V["validate key: exists, regular file, not symlink, outside repo, mode & 077 == 0, readable, valid PEM via openssl"]
  V -- fail --> STOP["stop before any suite or merge; name cause; post NOTHING"]
  V -- ok --> JWT["sign short-lived RS256 JWT (iat=now-60, exp=now+540, iss=appId)"]
  JWT --> INST["GET /repos/owner/repo/installation (Bearer JWT)"]
  INST -- fail / 404 --> STOP
  INST --> TOK["POST /app/installations/ID/access_tokens scoped to repo + statuses:write"]
  TOK -- fail / missing statuses:write --> STOP
  TOK --> RUN["run suites / release steps (all non-status gh calls keep operator login)"]
  RUN --> POST["gate_app_post_status: proactive refresh if within 300s of expires_at, else reactive refresh on HTTP 401"]
  POST --> API["GH_TOKEN=app_token gh api -X POST repos/owner/repo/statuses/sha"]
```

## Detailed Design

### 1. Per-user key path configuration (`lib/gate-user.sh`, `lib/env.sh`)

- Add `appKeyFile` as a 7th per-user key in `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json` (never stored in `.codeo/config.json`, never printed by `gate.sh settings` or `gate.sh status`, never leaked to suites or logs).
- `gate_check_value appKeyFile <v>` requires an absolute path (`/*`), no leading `-`, no newlines, and no `..` path segments.
- Key path precedence in `lib/gate-app.sh`:
  1. `CODEO_GATE_APP_KEY_FILE` (explicit env override, absolute path only; never allowlisted in `gate_host_env_strip`).
  2. Per-user `appKeyFile` via `gate_user_get appKeyFile`.
  3. Default `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate-app-<appId>.pem` (ignoring relative `XDG_CONFIG_HOME`, matching `gate_user_file`).

### 2. GitHub App token library (`lib/gate-app.sh`)

Bash 3.2 + BSD/macOS + GNU Linux portable (no associative arrays, no `${var,,}`, no GNU-only `stat -c` without `stat -f`, no `base64 -w0`, no `date -d` — uses `lib/time.sh`'s `time_epoch_of_iso` and `openssl base64 -A`):

- **`gate_app_reset`**: clears all cached App ID, repo, key path, installation ID, token, and expiry state.
- **`gate_app_init <app_id> <owner/repo> [repo_root]`**:
  - When `<app_id>` is empty, resets state and returns 0 without reading any key.
  - Validates `<app_id>` is a positive integer.
  - Resolves key path and validates:
    - absolute path, no newlines;
    - not a symbolic link (`! -L`), exists (`-e`), regular file (`-f`);
    - canonical parent directory (`cd && pwd -P`) is strictly outside `<repo_root>`, `$CODEO_PROJECT_ROOT`, `git rev-parse --show-toplevel`, and `git rev-parse --git-common-dir`;
    - permissions (`stat -f '%Lp' ... || stat -c '%a' ...`): no group or other bits (`(8#$mode & 077) == 0`), owner read bit set (`(8#$mode & 0400) != 0`), readable (`-r`), non-empty (`-s`);
    - `openssl` is on `PATH`, key parses cleanly (`openssl pkey -in <key> -noout -passin pass:`) and signs cleanly (`openssl dgst -sha256 -sign <key> -passin pass:`).
  - Mints and verifies an installation access token upfront:
    - Signs RS256 JWT (`iat = now - 60`, `exp = now + 540`, `iss = <app_id>`).
    - `GH_TOKEN="$jwt" gh api -X GET "repos/$repo/installation"` with `Authorization: Bearer $jwt` (fails clearly if HTTP 404 App not installed, HTTP 401 key mismatch, or wrong `app_id` / missing `statuses: write`).
    - `GH_TOKEN="$jwt" gh api -X POST "app/installations/$inst_id/access_tokens"` with `Authorization: Bearer $jwt` and body `{"repositories":["<repo_name>"],"permissions":{"statuses":"write"}}`.
    - Validates response has non-empty `.token`, `.permissions.statuses == "write"`, and valid future `.expires_at` (ISO 8601 normalized and parsed via `time_epoch_of_iso`).
  - Reuses an already-minted valid token if re-called with the same `<app_id>`, `<repo>`, and key path while outside the 300s refresh buffer (still re-checking key file permissions).
  - Never leaks the key contents, resolved key path, JWT, or installation token in `GATE_APP_ERR` or stderr.
- **`gate_app_post_status <owner/repo> <sha> <state> <context> <description>`**:
  - When `_GATE_APP_ID` is empty, posts via plain `gh api` (operator login).
  - When `_GATE_APP_ID` is set, NEVER falls back to operator login:
    - Proactively refreshes the token when empty or within 300s of `_GATE_APP_EXPIRES` (re-validating the key file first).
    - Posts strictly with per-command env `GH_TOKEN="$_GATE_APP_TOKEN" gh api -X POST "repos/$repo/statuses/$sha" ...` (never exported).
    - On HTTP 401 / `unauthorized` / `bad credentials`, invalidates the cached token, mints a fresh one once, and retries the status POST once.
    - Sanitizes any error text (stripping tokens, JWTs, `Bearer`, PEM lines) into `GATE_APP_ERR`.

### 3. `scripts/gate.sh` integration

- Source `lib/time.sh` and `lib/gate-app.sh`.
- In `run_pr`: when `mode != dry-run` and `g_app_id` is non-empty, call `gate_app_init "$g_app_id" "$gate_repo" "$gate_cfg_root"` BEFORE `gate_status pending`, `wt_setup`, any suite, or any merge. On failure, clear `gate_status_sha=`, report `$GATE_APP_ERR`, and return `EX_INFRA` (4) without posting any status.
- In `gate_reload_trusted_settings`: after reloading `g_app_id` from `$main_wt/.codeo/config.json`, re-run `gate_app_init "$g_app_id" "$gate_repo" "$main_wt"` when `mode != dry-run` (or `gate_app_reset` if `g_app_id` became empty), failing closed (`gate_status_sha=`, exit `EX_INFRA`) if unusable.
- In `gate_status`: when `g_app_id` is set, require `_GATE_APP_ID == $g_app_id` and post exclusively through `gate_app_post_status` (refusing operator fallback).
- Zero leakage: keep `gate_host_env_strip` strict (never allowlist `CODEO_GATE_APP_*` / `GH_TOKEN` / `GITHUB_TOKEN`), unset `CODEO_GATE_APP_KEY_FILE` when invoking `qc-verdict.sh`, host preflight commands, and `review.sh`, and keep container, Linux SSH, and Mac SSH paths free of any key, key path, or token.
- Local host-runner warning: in `run_gates`, when `g_app_id` is set, `g_linux_mode != required`, and at least one configured suite uses `runner: "host"`, emit one clear warning on stderr naming the known limit (same OS user can read the key; prefer `runner: "container"` or `gate.linuxMode: "required"`). Do not warn when `gate.appId` is unset, no host suite is configured, or `gate.linuxMode == required`.

### 4. `scripts/release.sh` integration

- Source `lib/time.sh`, `lib/gate-user.sh`, and `lib/gate-app.sh`.
- Add `read_gate_app_id <root> <base>` (reading `.gate.appId` from `origin/<base>:.codeo/config.json`) and `init_release_gate_app <root> <owner/repo> <base> <eff_mode>` (no-op when `eff_mode != local` or `gate.appId` unset; calls `gate_app_init` and dies naming `$GATE_APP_ERR` before any suite or merge when unusable).
- Call `init_release_gate_app` at:
  1. Pre-gate check in `main` (right after `eff_gate_mode=$(read_gate_mode "$root")`, before Step 5 `gate` and before any merge).
  2. Post-approval check in `main` Step 6 (right after re-reading `eff_gate_mode`, before `post_gate_status` / merge).
  3. Pre-gate check in `run_pin_only_resume` (right after `eff_gate_mode=$(read_gate_mode "$root")`, before `run_pin_gate` and before merge).
  4. `merge_verified_pin_pr` (right after `eff_mode=$(read_gate_mode "$root")`, before `post_gate_status` / merge).
- Route `post_gate_status` through `gate_app_post_status` whenever `rel_app_id` is non-empty (fail closed, never falling back to operator login); keep plain `gh api` when `rel_app_id` is unset. All other `gh` calls in `release.sh` keep the operator's login.

### 5. `scripts/doctor.sh` integration

- In the `gate` row (both on the host and inside a container): when `gate.appId` is set (valid positive integer), `linuxMode != required`, and `.suites[]` includes a `runner: "host"` (or omitted `runner`) suite, append a clear warning (`warning: gate.appId is combined with local runner "host" suite(s) ...`) and mark the row `unverified` (`⚠️` in markdown). Do not warn when `gate.appId` is unset, no host suite is configured, or `linuxMode == required`.
- On the host, when `gate.appId` is set, also verify `openssl` is on `PATH`.

### 6. Ownership, Portability, Docs, and Tests

- Add `/lib/gate-app.sh` to `.github/CODEOWNERS`, `tools/rulesets.sh`, and `tests/rulesets.test.sh`.
- Add `lib/gate-app.sh` to `scripts=(...)` in `tests/gnu-free.test.sh` so GNU-only forms are permanently guarded.
- Update `docs/gate.md` (under "The `codeo/gate` status and ruleset" and "Switching modes, per user") and `docs/configuration.md` (`gate.appId` row) to cover creating the App, minimal permissions (`Commit statuses: Read and write`), placing the `0600` key outside the repository (`gate-app-<appId>.pem`, `appKeyFile`, `CODEO_GATE_APP_KEY_FILE`), safe roll-out order, recovery from a blocked merge, and the local `runner: "host"` known limit.
- Add `tests/gate-app.test.sh` (sourcing `tests/git-env.sh` right after `set -euo pipefail`) plus cases in `tests/gate-user.test.sh`, `tests/release-runner.test.sh`, and `tests/doctor-3.test.sh` covering all 9 acceptance criteria.
- Add `changelog.d/689.md`.
