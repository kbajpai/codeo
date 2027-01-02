# Issue #768 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/768 |
| Branch | `fix/768-fix-update-codeo-update-stops` |
| Updated | 2027-01-01 |

## Where this stands

Planned in `docs/plans/2027-01-01-update-gh-and-757-leftovers-768.md`, footprint checked (`overlap.sh 768` clean), ready for `/codeo:implement`.

## Questions

None.

## Notes

- Intake Q1–Q3 in `issue.md` settled all design choices (succeed with note when `gh` fails; honour `serve.conf` `path=` on real updates; fix both F19 function/alias and F21 `~/.bash_logout` in code).
- `engineering:system-design` and `engineering:architecture` skills are not installed; applied structure directly in the plan.

## Outcome

Plan file: `docs/plans/2027-01-01-update-gh-and-757-leftovers-768.md` (scoped executable plan).

**Decisions:**
- Resolve `caller_login` via `$(owner_raw 2>"$upd_tmp/login.err")` inside `upd_find_running_home` instead of `upd_hush need_login`, recording the error in `upd_home_login_err` and emitting `upd_step_note` from `upd_sync_homes` (not under `--check`, and skipped when `CODEO_HOME_SYNC=off`).
- Emit `upd_step_note` in `upd_sync_homes` when `CODEO_HOME_CLONE` is set and either does not exist or lacks `.devcontainer/scripts/home-sync.sh` (not under `--check`).
- Drop `|| echo codeo` in `upd_remote` (`type -P codeo || true`) and guard commands referencing `'"$c"'` with `if [ -n "$c" ]; then ...; else (exit 127); fi`; mirror in `tests/update-live.sh` `worker_ssh`.
- Fall back to `upd_conf_read` (with `conf` validation rules) in `upd_worker_env` when `"$c" serve env` exits 127 on a real update.
- Replace `|| exit;` in `upd_worker` with `if ...; then ...; else rc=$?; (exit "$rc"); fi` so `~/.bash_logout` is never executed on a failed update.
- Update `docs/updating.md`, `templates/containers/.devcontainer/codeo.1`, and `codeo update --help` for F18 (`-q` on controllers) and F20 (first update on a controller runs old code for workers).

**Documentation changed:** `docs/updating.md`, `templates/containers/.devcontainer/codeo.1` (and synced `.devcontainer/codeo.1`), `templates/containers/.devcontainer/codeo` (`codeo update --help`), `changelog.d/768.md`.

### Footprint

files: templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, docs/updating.md, tests/codeo-command-update-2.test.sh, tests/codeo-command-update-3.test.sh, tests/update-live.sh, tests/update-live.test.sh, docs/plans/2027-01-01-update-gh-and-757-leftovers-768.md, changelog.d/768.md
wiki: none
exclusive: none
sequenced: none

## Log

- 2027-01-01 — planned: docs/plans/2027-01-01-update-gh-and-757-leftovers-768.md (engineering skills unavailable) · cost: codeo 1.15.0 · 42m · gemini-4-neon-high 369k in + 8.8M cached / 61k out · time: model 2m05s · tools 5m18s · network 2m16s · engineer 29m22s · idle 2m56s · wall 41m57s · on unrecorded
