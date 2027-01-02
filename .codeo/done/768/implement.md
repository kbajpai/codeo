# Issue #768 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/768 |
| Branch | `fix/768-fix-update-codeo-update-stops` |
| Updated | 2027-01-01 |

## Where this stands

Implemented all three tasks of `docs/plans/2027-01-01-update-gh-and-757-leftovers-768.md`, passed fast mechanical pre-flight (`containers.sh --check`, `shellcheck.sh`, `overlap.sh --outside 768`, `dossier-check.sh`), ready for `/codeo:qc`.

## Questions

None.

## Outcome

- **Task 1 (F22, F23):** Updated `upd_find_running_home`, `upd_sync_homes`, and `cmd_update` in `templates/containers/.devcontainer/codeo` so an unreadable `gh` login with a running home container records `upd_home_login_err` and returns 0 instead of exiting 1 silently, runs host plugin sync and `CODEO_HOME_CLONE` sync, emits `upd_step_note "home container was not synced: ..."` on real updates (including under `CODEO_UPDATE_REMOTE=1` / `-q`), preserves `--check` exit 100/0, and reports missing or unusable `CODEO_HOME_CLONE` checkouts via `upd_step_note`.
- **Task 2 (F17, F19, F21):** Updated `upd_remote` (`type -P codeo || true` and `if [ -n "$c" ]; then ...; else (exit 127); fi` when referencing `'"$c"'`), `upd_worker_env` (fallback to `upd_conf_read` with `serve.conf` validation when `"$c" serve env` exits 127), `upd_worker` (`if ...; then ...; else rc=$?; (exit "$rc"); fi` so `~/.bash_logout` never runs on failure), and mirrored `upd_remote` in `tests/update-live.sh` (`worker_ssh`). Added regression tests in `tests/codeo-command-update-2.test.sh`, `tests/codeo-command-update-3.test.sh`, and `tests/update-live.test.sh`.
- **Task 3 (F18, F20 & templates):** Updated `docs/updating.md`, `templates/containers/.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo` (`codeo update --help`), and wrote `changelog.d/768.md`. Regenerated embedded man page and synced managed files (`man-embed.sh`, `containers.sh --stamp`, `--force`, `--check`).
- **Build:** all four configured suites have `build: true` (exit 0).
- **Pre-flight:** `containers.sh --check` (22 `ok`), `shellcheck.sh` (exit 0), `overlap.sh --outside 768` (empty), `dossier-check.sh .codeo/768` (exit 0).
- **Deviations:** None.

## Log

- 2027-01-01 — implemented tasks 1–3 of docs/plans/2027-01-01-update-gh-and-757-leftovers-768.md · cost: codeo 1.15.0 · 55m · gemini-4-neon-high 458k in + 18.9M cached / 91k out · time: model 5m29s · tools 7m09s · network 2m29s · engineer 29m27s · idle 10m50s · wall 55m24s · on unrecorded
