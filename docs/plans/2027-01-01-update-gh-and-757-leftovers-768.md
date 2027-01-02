# Plan: `codeo update` handles unreadable `gh` login and #757 leftovers (#768)

> **For agentic workers:** REQUIRED SUB-SKILL: Use `superpowers:subagent-driven-development` (or `superpowers:executing-plans`) to execute this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

## Goal

Ensure `codeo update` (and `--check`, both standalone and on pool workers) never exits silently when `gh` cannot resolve the caller's login while a home container is running, reports missing or unusable `CODEO_HOME_CLONE` checkouts as notes that reach a pool controller under `-q`, fixes the remaining `#757` pool-update gaps (`serve.conf` `path=` lookup on real updates, refusing shell functions/aliases when no `codeo` file exists, preventing `~/.bash_logout` from altering a failed worker update's status or stderr), and updates `docs/updating.md`, `codeo.1`, and `codeo update --help` to match.

## Architecture

All runtime behaviour lives in `templates/containers/.devcontainer/codeo` (synced to `.devcontainer/codeo` with embedded `codeo.1` and stamped manifest) and its mirror helper `worker_ssh` in `tests/update-live.sh`.

```mermaid
flowchart TD
    A["upd_find_running_home"] --> B{"running home container?"}
    B -- no --> Z["upd_home_c=''"]
    B -- yes --> C{"caller_login=$(owner_raw)"}
    C -- ok --> D["match hashed / legacy / unscoped container"]
    C -- fail --> E["record upd_home_login_err, return 0"]
    E --> F["upd_sync_plugin & upd_sync_homes still run"]
    F --> G{"--check?"}
    G -- no --> H["upd_step_note: home container was not synced: ..."]
    G -- yes --> I["exit 100 if anything else would change, else 0"]
```

```mermaid
sequenceDiagram
    participant C as controller
    participant W as worker (bash -lc)
    C->>W: if [ -n "$c" ]; then "$c" serve env; else (exit 127); fi
    alt exit 127 (no codeo on login PATH or install dirs)
        C->>W: upd_conf_read (read serve.conf for path=, docker_host=, docker_config=)
    end
    C->>W: if [ -n "$c" ]; then "$c" --version; else (exit 127); fi
    C->>W: if [ -n "$c" ]; then if codeo update ...; then echo codeo-after-update; "$c" --version || true; else rc=$?; (exit "$rc"); fi; else (exit 127); fi
```

## Tech Stack

Plain bash (Bash 4.3+ for `.devcontainer/codeo`, Bash 3.2 / BSD safe for helper tools and tests), roff (`codeo.1`), Markdown.

**Spec:** [issue #768](https://github.com/kbajpai/codeo/issues/768), Q1–Q3 in `.codeo/768/issue.md`, and F17–F23 in `.codeo/done/757/qc.md`.

## Global Constraints

- Edit templates under `templates/containers/.devcontainer/` (never `.devcontainer/codeo` or `.devcontainer/codeo.1` directly) and regenerate with:
  `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`
- Keep all comment lines in `.devcontainer/codeo` at most 120 columns (`t_comments_within_120_columns`).
- Keep commands sent over `ssh` free of single quotes, and avoid executing top-level `exit` inside `bash -lc` so `~/.bash_logout` is never triggered.
- Keep `tests/update-live.sh` `worker_ssh` in sync with `upd_remote`.
- Never hardcode system directories in test `PATH` assignments (`tests/system-path.test.sh`).
- Release notes go in `changelog.d/768.md`. No wiki pages. No shared environment.

## File Structure

- `templates/containers/.devcontainer/codeo` — `upd_find_running_home`, `upd_sync_homes`, `upd_remote`, `upd_worker_env`, `upd_worker`, `cmd_update`, `codeo update --help`
- `templates/containers/.devcontainer/codeo.1` — `-q` controller note exception and first-update controller note
- `templates/containers.manifest`, `.devcontainer/codeo`, `.devcontainer/codeo.1` — regenerated via `man-embed.sh` and `containers.sh`
- `docs/updating.md` — `-q` controller note exception, first-update controller behaviour, unusable `CODEO_HOME_CLONE` / unreadable `gh` home container note
- `tests/update-live.sh`, `tests/update-live.test.sh` — keep `worker_ssh` in sync with `upd_remote` (`type -P codeo || true` + `[ -n "$c" ]` guard)
- `tests/codeo-command-update-2.test.sh`, `tests/codeo-command-update-3.test.sh` — updated command-string assertions and new regression tests covering every criterion
- `changelog.d/768.md` — release note fragment

---

### Task 1: Handle unreadable `gh` login in `upd_find_running_home` and unusable `CODEO_HOME_CLONE` in `upd_sync_homes` (F22, F23)

**Files:** Modify `templates/containers/.devcontainer/codeo` (`cmd_update`, `upd_find_running_home`, `upd_sync_homes`); test `tests/codeo-command-update-2.test.sh` and `tests/codeo-command-update-3.test.sh`.

- [ ] Initialize `upd_home_login_err=""` in `cmd_update` and `upd_find_running_home`.
- [ ] In `upd_find_running_home`, resolve `caller_login` via `caller_login=$(owner_raw 2>"$upd_tmp/login.err")` instead of `upd_hush need_login` so a failing `gh` never exits the process; capture the first non-empty error line (stripping leading `codeo: `) in `upd_home_login_err` and return 0.
- [ ] In `upd_sync_homes`:
  - When `CODEO_HOME_CLONE` is set and not `--check`, emit `upd_step_note "home checkout was not synced ($CODEO_HOME_CLONE): directory does not exist"` if `! -d "$CODEO_HOME_CLONE"`, or `upd_step_note "home checkout was not synced ($CODEO_HOME_CLONE): no .devcontainer/scripts/home-sync.sh"` if `! -f "$CODEO_HOME_CLONE/.devcontainer/scripts/home-sync.sh"`.
  - When `upd_home_c` is empty, not `--check`, and `upd_home_login_err` is non-empty, emit `upd_step_note "home container was not synced: $upd_home_login_err"`.
- [ ] Write regression tests covering:
  - running home container + failing `gh`: `codeo update` still updates host plugin and syncs `CODEO_HOME_CLONE`, prints the home-container note, and exits 0;
  - same state under `codeo update --check`: exits 100 when something would change and 0 when nothing would;
  - controller updating such a worker (`CODEO_UPDATE_REMOTE=1` / `-q`): counts worker updated/unchanged and prints the note;
  - missing `CODEO_HOME_CLONE` and `CODEO_HOME_CLONE` without `home-sync.sh`: note printed standalone and reaches controller under `-q`.
- [ ] **Proof of done:** `bash tests/run.sh codeo-command-update-2 codeo-command-update-3` exits 0 (`all cases passed`).

---

### Task 2: Fix worker `path=` fallback (F17), function/alias exclusion (F19), and `~/.bash_logout` isolation (F21)

**Files:** Modify `templates/containers/.devcontainer/codeo` (`upd_remote`, `upd_worker_env`, `upd_worker`), `tests/update-live.sh` (`worker_ssh`), `tests/update-live.test.sh`, `tests/codeo-command-update-2.test.sh`, `tests/codeo-command-update-3.test.sh`.

- [ ] In `upd_remote`, replace `type -P codeo || echo codeo` with `type -P codeo || true`. When `$4` references `'"$c"'`, wrap it as `if [ -n "$c" ]; then $4; else (exit 127); fi` so an absent `codeo` file exits 127 without executing any function/alias or `~/.bash_logout`, while `upd_conf_read` (which does not use `"$c"`) still runs normally.
- [ ] In `upd_worker_env`, when not `--check`, run `"$c" serve env`; if it exits `127`, fall back to `upd_conf_read` and parse `serve.conf` with the same first-line-wins / reject-on-bad-value rules as `--check`.
- [ ] In `upd_worker`, replace `|| exit; echo codeo-after-update; ...` with `if <update_cmd>; then echo codeo-after-update; ${env}"$c" --version || true; else rc=$?; (exit "$rc"); fi` so a failed worker update preserves its exit code without running `~/.bash_logout`.
- [ ] Mirror the `upd_remote` lookup/guard change in `tests/update-live.sh` (`worker_ssh`) and update `tests/update-live.test.sh`, `tests/codeo-command-update-2.test.sh`, and `tests/codeo-command-update-3.test.sh`.
- [ ] Add real-shell worker regression tests in `tests/codeo-command-update-3.test.sh` for:
  - worker whose only `codeo` is in `serve.conf`'s `path=` directory (updated cleanly by real `codeo update`, matching `--check`);
  - worker with no `codeo` file and only a shell function named `codeo` (reports `codeo not found on its PATH` and does not invoke the function);
  - worker with no `codeo` file and only an alias named `codeo` with `expand_aliases` (reports `codeo not found on its PATH` and does not invoke the alias);
  - worker with a `~/.bash_logout` that prints to stderr and exits 9 when `codeo update` fails with exit 3 (controller still reports `codeo update exited 3` with no logout output).
- [ ] **Proof of done:** `bash tests/run.sh codeo-command-update update-live` exits 0 (`all cases passed`).

---

### Task 3: Update documentation (`docs/updating.md`, `codeo.1`, `codeo update --help`), regenerate templates, and write `changelog.d/768.md` (F18, F20)

**Files:** Modify `docs/updating.md`, `templates/containers/.devcontainer/codeo.1`, `templates/containers/.devcontainer/codeo`, create `changelog.d/768.md`, regenerate `.devcontainer/codeo`, `.devcontainer/codeo.1`, and `templates/containers.manifest`.

- [ ] Update `docs/updating.md` (`-q` paragraph and "Updating a pool"):
  - clarify that on a pool controller `-q` still prints each worker's failed-step `codeo:` notes on stderr after a successful update;
  - state that the update which installs a new `codeo` on the controller still updates the workers with the controller's old code (running `codeo update` or `codeo update --host <name>` again uses the new code);
  - note that a running home container whose login `gh` cannot resolve, or an unusable `CODEO_HOME_CLONE`, produces a non-fatal failed-step note (shown on a controller under `-q` too).
- [ ] Update `templates/containers/.devcontainer/codeo.1` (`codeo update` description and `.SH OPTIONS` `-q, --quiet` entry) and `templates/containers/.devcontainer/codeo` (`codeo update --help`) with the same `-q` controller exception and first-update controller behaviour.
- [ ] Write `changelog.d/768.md`.
- [ ] Run `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` and `bash tools/shellcheck.sh`.
- [ ] **Proof of done:** `bash scripts/containers.sh --check && bash tools/shellcheck.sh && bash tests/run.sh man-embed template-manifest containers codeo-command update-live` exits 0.
