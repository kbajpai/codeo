# Plan: Fix git dubious ownership in container suites when UIDs differ (#713)

> **REQUIRED SUB-SKILL:** Use `superpowers:executing-plans` (or `superpowers:subagent-driven-development`) to execute this plan task-by-task.

## Goal

Ensure `git` works inside a `runner: "container"` suite's mounted checkout (`/workspaces/<repo>`) when the container's user ID differs from the host checkout's owner (both when the image runs as `root` and when the gatekeeper/worker UID differs from the image user's), while keeping all container hardening flags (`--cap-drop=ALL`, `--security-opt=no-new-privileges`, `--pids-limit=512`, `--network=none`) and ensuring the gate removes the checkout afterwards.

## Architecture

Both `scripts/gate.sh` (`gate_run_container_suite`) and `scripts/gate-linux.sh` (remote Linux worker container runner) mount the host-owned isolated checkout into `/workspaces/<repo>` (or `/workspaces/<repo-slug>`) without passing `--user`. Rather than overriding the image's `USER` (which can break images whose toolchains or `$HOME` expect the image's configured user), pass scoped Git environment configuration on `docker run`:

```
-e GIT_CONFIG_COUNT=1
-e GIT_CONFIG_KEY_0=safe.directory
-e GIT_CONFIG_VALUE_0=/workspaces/<repo>
```

Scoped strictly to the mounted checkout path (not `*`), this satisfies Git's ownership check for both `root` images and non-root images whose UID differs from the gatekeeper's, preserves `--cap-drop=ALL` (so even `root` cannot bypass host directory permissions on cleanup), and ensures `gate_remove_tree` / `rm -rf` leaves no checkout behind.

Cases that still do not work when UIDs differ are documented explicitly in `docs/gate.md`:
- Commands or test runners that clear `GIT_CONFIG_*` (e.g., `env -i` or `tests/run.sh`) before calling `git` on the mounted checkout lose the injected `safe.directory` setting.
- Suites that must write files inside `/workspaces/<repo>` when UIDs differ (including `root` images, because `--cap-drop=ALL` drops `CAP_DAC_OVERRIDE`) still require matching UIDs (or writing outside `/workspaces/<repo>`, e.g., `/tmp`).
- An image's own `ENV GIT_CONFIG_COUNT` / `GIT_CONFIG_KEY_0` / `GIT_CONFIG_VALUE_0` is replaced by the runner's `-e` flags.

## Tech Stack

- Bash (`scripts/gate.sh`, `scripts/gate-linux.sh`)
- Bash test harness (`tests/gate-suites.test.sh`, `tests/gate-linux.test.sh`)
- Real Docker verification on the gatekeeper (`docker run` with `USER root` and `USER 1001`)

## Global Constraints

- Keep `--cap-drop=ALL`, `--security-opt=no-new-privileges`, `--pids-limit=512`, and `--network=none` (when no Compose stack is configured).
- Do not modify `host` or `macos` runners.
- Documentation page moved: `docs/gate.md`.

## File Structure

- `scripts/gate.sh` — pass `-e GIT_CONFIG_COUNT=1 -e GIT_CONFIG_KEY_0=safe.directory -e "GIT_CONFIG_VALUE_0=/workspaces/$repo_name"` in `gate_run_container_suite`
- `scripts/gate-linux.sh` — pass `-e GIT_CONFIG_COUNT=1 -e GIT_CONFIG_KEY_0=safe.directory -e "GIT_CONFIG_VALUE_0=/workspaces/$repo_slug"` in the container runner branch
- `tests/gate-suites.test.sh` — add `t_container_suite_sets_safe_directory_for_differing_owner` (fails on today's `scripts/gate.sh` under `GIT_TEST_ASSUME_DIFFERENT_OWNER=1 git status`, passes after fix, checks hardening flags and cleanup)
- `tests/gate-linux.test.sh` — verify `scripts/gate-linux.sh` passes `safe.directory` and succeeds under `GIT_TEST_ASSUME_DIFFERENT_OWNER=1 git status`
- `docs/gate.md` — document the `safe.directory` injection for differing container/host UIDs and the cases that still do not work
- `changelog.d/713.md` — single-bullet changelog fragment

## Tasks

- [ ] **Task 1 (TDD red): Add differing-owner tests in `tests/gate-suites.test.sh` and `tests/gate-linux.test.sh`**
  - Add `t_container_suite_sets_safe_directory_for_differing_owner` in `tests/gate-suites.test.sh` running `GIT_TEST_ASSUME_DIFFERENT_OWNER=1 git status` using the `-e GIT_CONFIG_*` flags `gate.sh` passes to `docker run` (remapping `/workspaces/<repo>` to the mounted checkout path), asserting hardening flags and `assert_no_leftovers`.
  - Add differing-owner assertion in `tests/gate-linux.test.sh` (`t_container_runner_offloads_with_hardening_and_base_dockerfile`).
  - Proof of done (red): both tests fail on unmodified `scripts/gate.sh` and `scripts/gate-linux.sh` with `dubious ownership` / missing `safe.directory`.

- [ ] **Task 2 (TDD green): Inject scoped `safe.directory` in `scripts/gate.sh` and `scripts/gate-linux.sh`**
  - Add `-e GIT_CONFIG_COUNT=1 -e GIT_CONFIG_KEY_0=safe.directory -e "GIT_CONFIG_VALUE_0=/workspaces/$repo_name"` in `scripts/gate.sh` (`gate_run_container_suite`) and matching `/workspaces/$repo_slug` in `scripts/gate-linux.sh`.
  - Proof of done (green): `bash tests/gate-suites.test.sh`, `bash tests/gate-linux.test.sh`, and `bash tools/shellcheck.sh` pass.

- [ ] **Task 3: Update `docs/gate.md` and add `changelog.d/713.md`**
  - Document the container `safe.directory` behavior and the cases that still do not work when UIDs differ in `docs/gate.md` under **What runs from where**.
  - Add `changelog.d/713.md`.
  - Proof of done: `bash tests/links.test.sh`, `bash tests/release.test.sh`, and real Docker verification (root image + non-matching UID image running `git status`, leaving no checkout behind) pass.
