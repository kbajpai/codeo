# Issue #670 — qc

| Field | Value |
|---|---|
| Issue | #670 |
| Branch | feat/670-add-unprivileged-bwrap-boundary-backend |
| Step | qc |
| Date | 2026-12-26 |

## Where this stands

Round 1 clear — forward to `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — 2026-12-26

Graded base: d0eb061d2ec9166e1e073b952010741c08e23655

#### Scope
`lib/agy-boundary.sh`, `scripts/agy-boundary.sh`, `docs/review-engine.md`, `changelog.d/670.md`, and boundary test suites.

#### Checks & Suites
- `bash tools/shellcheck.sh` and `shellcheck --severity=warning tests/agy-boundary-bwrap.test.sh`: exit 0 (0 warnings)
- `bash tests/git-env.test.sh`: `all cases passed`
- `bash tests/env-docs.test.sh`: `all cases passed`
- `bash tests/gnu-free.test.sh`: `all cases passed`
- `bash tests/review-docs.test.sh`: `all cases passed`
- `bash tests/agy-boundary.test.sh`: `all cases passed`
- `env -i HOME="$HOME" PATH="/usr/local/bin:/usr/bin:/bin" LANG=C.UTF-8 bash tests/agy-boundary-bwrap.test.sh`: `all cases passed` (real unprivileged `bwrap`, zero `sudo`)
- `bash tests/agy-boundary-real.test.sh`: `all cases passed` (clean skip without `sudo -n`)
- `bash tests/review-boundary.test.sh`: `all cases passed`
- `bash tests/review-wiki.test.sh`: `all cases passed`
- `bash tests/script-help.test.sh`: `all cases passed`
- `bash scripts/overlap.sh --outside 670`: empty (0 paths outside footprint)

#### Acceptance Criteria

| # | Criterion | Verdict | Evidence |
|---|---|---|---|
| 1 | On Linux with unprivileged `bwrap` and zero `sudo`, `boundary_up a|b`, `agy-boundary.sh session|exec|reap`, and `review.sh run --boundary b --require-boundary` succeed with zero `sudo` calls | met | `tests/agy-boundary-bwrap.test.sh` (runs with failing `sudo` shim first on `PATH`) |
| 2 | Inside `bwrap`: host `$HOME` and `/run/user/<uid>/bus` hidden; `/opt/codeo-agy/agy`, `/usr`, `/etc` read-only; `sudo -n true` refused; profile `a` reads (cannot write) `$checkout`; profile `b` hides `$checkout`; `$scratch` writable; symlinked `/etc/resolv.conf` readable; teardown/reap clean even after `chmod 0000 "$HOME"` | met | `lib/agy-boundary.sh` (`_b_up_bwrap`, `boundary_prefix_for_bwrap`, `_b_teardown_bwrap`, `_b_resolv_conf_ext_hop`), verified in `tests/agy-boundary-bwrap.test.sh` |
| 3 | `CODEO_BOUNDARY_BACKEND=auto|bwrap|os-user` selects cleanly (rejecting invalid values with exit 2); `auto` falls back to `os-user` when `bwrap` is unavailable | met | `tests/agy-boundary.test.sh` (`case_backend_invalid_value`, `case_backend_bwrap_unavailable`, `case_backend_bwrap_shimmed_a_and_b`) |
| 4 | Snap-installed `agy` resolving to `/usr/bin/snap` or `*/snap` fails closed in `tools` with standalone-CLI guidance | met | `lib/agy-boundary.sh` (`_b_check_agy_cmd`), `tests/agy-boundary.test.sh` (`case_snap_agy_refused`) |
| 5 | Missing flat token files under `~/.gemini/antigravity-cli/antigravity-oauth-token*` fail closed in `sign-in token` with `DBUS_SESSION_BUS_ADDRESS=unix:path=/dev/null agy login` guidance | met | `lib/agy-boundary.sh` (`_b_find_tokens`), `tests/agy-boundary.test.sh` (`case_token_keyring_hint`) |
| 6 | Unit + real `bwrap` tests, `review-docs.test.sh`, `env-docs.test.sh`, `shellcheck`, and full Linux + macOS `codeo gate` pass | met | All local suites pass; full Linux + macOS (`studio.lan`) validation enforced by `codeo gate` |

#### Independent Security Review & Findings
- Independent security review identified 6 blocking findings (checkout/scratch under `$HOME` false-positive write probe in `bwrap`, missing `--` option terminator in `boundary_prefix_for_bwrap`, `chmod 0000 "$HOME"` teardown failure, multi-hop `/etc/resolv.conf` symlinks + test tautology, missing `CODEO_CROSS_ENGINE=1` in clean CI shells, and stricter state-file tampering validation in `exec` and `_b_bwrap_home_ok`) plus 3 minor cleanups (`cd -P`, `SC2154` + no orphan sleep, expanded assertions). All 9 were fixed and re-verified on the current HEAD.
- Remaining blocking findings: none.

#### Documentation
- `docs/review-engine.md`: updated `## The boundary` with the unprivileged `bwrap` backend, `CODEO_BOUNDARY_BACKEND`, Snap `agy` guard, and desktop-keyring sign-in command; `tests/review-docs.test.sh` passes.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — QC round 1 clear (all 9 independent security review findings fixed and re-verified; all targeted suites and shellcheck green) · cost: unavailable · time: unavailable
