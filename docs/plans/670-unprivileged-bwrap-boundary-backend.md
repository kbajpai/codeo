# Add Unprivileged `bwrap` Boundary Backend, Snap `agy` Guard, and Keyring Token Diagnostic (#670)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Enable `--boundary a|b` (including `--require-boundary` used by `/codeo:docs wiki` and `/codeo:implement agy tests`) on standard Linux hosts without `NOPASSWD` sudo by adding an unprivileged `bwrap` (Bubblewrap) namespace backend to `lib/agy-boundary.sh` and `scripts/agy-boundary.sh`, plus a Snap `agy` symlink guard and desktop-keyring token diagnostic.

**Architecture:**
- `CODEO_BOUNDARY_BACKEND` selects the boundary backend (`auto` default, `bwrap`, `os-user`; any other value exits 2):
  - `auto` prefers unprivileged `bwrap` when installed and passing a live namespace probe on Linux, falling back to `os-user` (`sudo -n`), and failing closed when neither is available.
- `bwrap` backend isolation model:
  - Uses `--unshare-pid --unshare-ipc --unshare-uts --die-with-parent --new-session --tmpfs / --dev /dev --proc /proc --tmpfs /tmp --tmpfs /run --ro-bind /usr /usr --ro-bind /etc /etc` plus symlink/ro-bind handling for `/bin`, `/lib`, `/lib64`, `/lib32`, `/sbin` and resolved symlink target bind for `/etc/resolv.conf` (so `systemd-resolved` DNS works while `/run` stays an isolated tmpfs).
  - Mounts standalone `agy` read-only at `/opt/codeo-agy/agy` (`--dir /opt/codeo-agy --ro-bind "$agy_real" /opt/codeo-agy/agy --chmod 0555 /opt/codeo-agy`), a private throwaway `$bhome` (mode `0700`, containing only copied `antigravity-oauth-token*` files) at `/home/agy`, `$scratch` read-write at `$scratch`, and for profile `a` mounts `$checkout` read-only (`--ro-bind "$checkout" "$checkout"`); for profile `b` `$checkout` is not mounted at all.
  - Runs live probes inside the sandbox (`true`, checkout write refused, host `$HOME` write refused, `sudo -n true` refused, checkout read matches profile `a`/`b`, `$scratch` writable) before returning 0.
  - Records `backend=bwrap` in the flock-locked state file under `$(boundary_state_dir)` so `scripts/agy-boundary.sh exec`, `boundary_down`, and `boundary_reap` manage `bwrap` sessions cleanly with zero `sudo` calls.
- Snap `agy` guard (both backends): resolves symlinks on `command -v "$agy_cmd"` via a portable `readlink` loop and refuses targets ending in `/snap` with an actionable standalone CLI install message.
- Desktop-keyring token diagnostic (both backends): appends `(if signed in via desktop keyring, run: DBUS_SESSION_BUS_ADDRESS=unix:path=/dev/null agy login)` to the `sign-in token` failure detail without mounting host D-Bus.

**Global Constraints:**
- Preserve Bash 3.2 / macOS portability (`tests/gnu-free*.test.sh`, `tests/mac-check.sh`) and zero `shellcheck` warnings (`tools/shellcheck.sh`).
- Preserve all existing `os-user` tests (`tests/agy-boundary.test.sh`, `tests/agy-boundary-real.test.sh`, `tests/review-boundary.test.sh`) and all `tests/review-docs.test.sh` assertions on `docs/review-engine.md`.
- Every new `tests/*.test.sh` must source `tests/git-env.sh` right after `set -euo pipefail`.
- Document `CODEO_BOUNDARY_BACKEND` in `docs/review-engine.md` (and `scripts/agy-boundary.sh --help`) so `tests/env-docs.test.sh` passes.

## Tasks

- [ ] **Task 1: Implement `bwrap` backend, Snap `agy` guard, and keyring token diagnostic in `lib/agy-boundary.sh` and `scripts/agy-boundary.sh`**
  - Add `CODEO_BOUNDARY_BACKEND` validation (`auto`, `bwrap`, `os-user`), `_b_resolve_link`, Snap `agy` check, `_b_find_tokens` with keyring hint, `_b_bwrap_base_args`, `_b_bwrap_probe`, `boundary_prefix_for_bwrap`, `_b_up_bwrap`, and `backend=bwrap` support in `_b_read_state`, `_b_teardown`, `boundary_down`, `boundary_reap`, and `scripts/agy-boundary.sh exec`.
  - Proof: `bash tools/shellcheck.sh` exits 0.

- [ ] **Task 2: Update shims and add comprehensive unit + real `bwrap` integration tests**
  - Add `bwrap` shim to `tests/fixtures/agy-boundary-shims.sh` (unavailable by default unless `flag.bwrap` is set, preserving deterministic `os-user` unit tests).
  - Set `CODEO_BOUNDARY_BACKEND=os-user` in `tests/agy-boundary-real.test.sh`.
  - Add unit test cases in `tests/agy-boundary.test.sh` for Snap `agy` refusal, keyring token hint, invalid `CODEO_BOUNDARY_BACKEND`, unavailable `bwrap`, and shimmed `bwrap` profile `a`/`b` + `reap`.
  - Add `tests/agy-boundary-bwrap.test.sh` exercising real unprivileged `bwrap` on Linux (profile `a`, profile `b`, DNS `/etc/resolv.conf`, `exec`, `reap` after `SIGKILL`, `review.sh --boundary b --require-boundary`, zero `sudo`), auto-skipping cleanly where unprivileged `bwrap` is unavailable.
  - Proof: `bash tests/agy-boundary.test.sh && bash tests/agy-boundary-bwrap.test.sh && bash tests/review-boundary.test.sh && bash tests/agy-boundary-real.test.sh` all pass.

- [ ] **Task 3: Update `docs/review-engine.md` and add `changelog.d/670.md`**
  - Document the unprivileged `bwrap` backend, `CODEO_BOUNDARY_BACKEND`, Snap `agy` guard, and desktop-keyring sign-in guidance in `docs/review-engine.md` under `## The boundary` while keeping all `tests/review-docs.test.sh` assertions intact.
  - Add `changelog.d/670.md`.
  - Proof: `bash tests/review-docs.test.sh && bash tests/env-docs.test.sh && bash tests/git-env.test.sh && bash tools/shellcheck.sh` all exit 0.
