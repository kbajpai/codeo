# Issue #670 — implement

| Field | Value |
|---|---|
| Issue | #670 |
| Branch | feat/670-add-unprivileged-bwrap-boundary-backend |
| Step | implement |
| Date | 2026-12-26 |

## Where this stands

All 3 plan tasks completed and committed. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

- Implemented unprivileged `bwrap` (Bubblewrap) boundary backend, Snap `agy` symlink guard, and desktop-keyring token diagnostic:
  - `lib/agy-boundary.sh`: added `CODEO_BOUNDARY_BACKEND` (`auto`, `bwrap`, `os-user`), `_b_resolve_link`, `_b_check_agy_cmd` (refusing Snap wrappers resolving to `/usr/bin/snap`), `_b_find_tokens` (adding `DBUS_SESSION_BUS_ADDRESS=unix:path=/dev/null agy login` hint), `_b_bwrap_base_args` (including symlinked `/etc/resolv.conf` target bind for `systemd-resolved`), `_b_bwrap_probe`, `boundary_prefix_for_bwrap`, `_b_up_bwrap`, and `backend=bwrap` support in `_b_read_state`, `_b_teardown_bwrap`, `boundary_down`, and `boundary_reap`.
  - `scripts/agy-boundary.sh`: updated `cmd_exec` to reconstruct `boundary_prefix_for_bwrap` for `backend=bwrap` state files and documented `CODEO_BOUNDARY_BACKEND` in `--help`.
  - `docs/review-engine.md`: documented the `bwrap` backend, `CODEO_BOUNDARY_BACKEND`, Snap `agy` guard, and desktop-keyring token guidance under `## The boundary`.
  - `changelog.d/670.md`: added changelog fragment.
  - Tests: updated `tests/fixtures/agy-boundary-shims.sh` (`bwrap` shim), pinned `CODEO_BOUNDARY_BACKEND=os-user` in `tests/agy-boundary-real.test.sh`, added unit tests in `tests/agy-boundary.test.sh`, and added real unprivileged `bwrap` integration suite `tests/agy-boundary-bwrap.test.sh` (exercising profiles `a` and `b`, `session`/`exec`/`reap`, and `review.sh run --boundary b --require-boundary` with zero `sudo`).
- Verification: `tools/shellcheck.sh`, `tests/git-env.test.sh`, `tests/env-docs.test.sh`, `tests/gnu-free.test.sh`, `tests/review-docs.test.sh`, `tests/agy-boundary.test.sh`, `tests/agy-boundary-bwrap.test.sh`, `tests/agy-boundary-real.test.sh`, `tests/review-boundary.test.sh`, `tests/review-wiki.test.sh`, and `tests/wiki.test.sh` all passed.
- Documentation pages changed: `docs/review-engine.md`.

## Log

- 2026-12-26 — implemented tasks 1–3 of `docs/plans/670-unprivileged-bwrap-boundary-backend.md` · cost: unavailable · time: unavailable
