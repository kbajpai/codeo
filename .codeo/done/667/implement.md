# Issue #667 — implement

| Field | Value |
|---|---|
| Issue | #667 |
| Branch | fix/667-preserve-legacy-serve-volume-compatibility |
| Step | implement |
| Date | 2026-12-26 |

## Where this stands

All 4 plan tasks completed and committed. Ready for `/codeo:qc`.

## Questions

None.

## Outcome

- Implemented ownership-verified legacy pre-`#611` unhashed serve volume fallback (`<codename>-serve-<legacy_slug><sfx>`) and non-destructive key-preserving migration:
  - `templates/containers/.devcontainer/codeo-serve.sh` (stamped to `.devcontainer/codeo-serve.sh`): added `legacy_serve_volume`, `volume_has_files`, `volume_pubkey`, `legacy_volume_owned`, `choose_serve_volume`, and `migrate_script`; `cmd_install` migrates a verified legacy volume via `cp -a /src/. /dst/` without rotating the SSH keypair; `cmd_check`, `cmd_sync`, and `controller_pubkey` resolve verified legacy volumes cleanly while refusing foreign/colliding ones.
  - `templates/containers/.devcontainer/codeo-pool.sh` (stamped to `.devcontainer/codeo-pool.sh`): added `legacy_serve_volume`, `ssh_dir`, `has_serve_key_line`, `legacy_volume_owned`, and `choose_serve_volume`; wired into `probe_ready_check`, `sync_pool` (primary and secondary project volumes), and `public_key`.
  - `templates/containers/.devcontainer/codeo-container.sh` (stamped to `.devcontainer/codeo-container.sh`): added `serve_util_image`, `has_serve_authorized_key`, `legacy_serve_volume_owned`, and `resolve_home_serve_volume` so `home` containers mount verified legacy serve volumes instead of auto-creating empty shadowing hashed volumes, with zero extra Docker calls when no `codeo-serve` key exists in `authorized_keys`.
- Stamped `templates/containers.manifest` and added `changelog.d/667.md`.
- Added regression tests in `tests/serve.test.sh`, `tests/codeo-pool.test.sh`, `tests/serve-multiproject.test.sh`, and `tests/container-runtime.test.sh`.
- Build / check results: `containers.sh --check` ok, `tools/shellcheck.sh` ok (0 warnings), `tests/env-docs.test.sh` ok, `tests/git-env.test.sh` ok, `tests/gnu-free.test.sh` ok, `tests/serve.test.sh` ok, `tests/codeo-pool.test.sh` ok, `tests/serve-multiproject.test.sh` ok, `tests/container-runtime.test.sh` ok, `tests/cmd-mode.test.sh` ok, `tests/serve-portable.test.sh` ok.
- Documentation pages changed: none (existing docs already use generic `<codename>-serve-<owner>`).

## Log

- 2026-12-26 — implemented tasks 1–4 of `docs/plans/667-preserve-legacy-serve-volume-compatibility.md` · cost: unavailable · time: unavailable
