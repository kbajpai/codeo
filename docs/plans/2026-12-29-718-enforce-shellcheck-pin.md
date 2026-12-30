# Enforce Pinned `shellcheck` Version in Local Gate Suite (#718)

> **REQUIRED SUB-SKILL:** Use `superpowers:executing-plans` to execute this plan task-by-task.

**Goal:** Restore pinned `shellcheck` version enforcement in this repository's local gate `shellcheck` container suite so it verifies the container's installed `shellcheck` matches `tools/shellcheck.sh --pin` (`0.11.0`) before linting (failing with a message naming both versions on mismatch), cover this with a test that fails on current `main`, update `CONTRIBUTING.md`, and verify all three Linux container suites pass on both x86_64 and aarch64.

**Architecture:**
- Update `.codeo/config.json`'s `shellcheck` container suite `.test` command from `bash tools/shellcheck.sh` to `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` (keeping `"runner": "container"`, `"build": "true"`, and no host `"preflight"`). `tools/shellcheck.sh --check-host` already checks `shellcheck --version` against `$pin` (`0.11.0`) and exits `1` with `shellcheck <installed> is installed but tools/shellcheck.sh pins 0.11.0` on mismatch.
- Add `gate_shellcheck_suite_enforces_the_pin` in `tests/shellcheck.test.sh` to execute the `.codeo/config.json` `shellcheck` suite `.test` command against a fixture repo with stubbed off-pin (`0.99.0`) and pinned (`0.11.0`) `shellcheck` binaries.
- Update `CONTRIBUTING.md`'s `Shellcheck and the macOS job` pin paragraph to describe the enforced version check accurately.

**Tech Stack:** Bash (`set -euo pipefail`), `jq`, `shellcheck`, Docker container runner (`scripts/gate.sh`, `scripts/gate-linux.sh`).

## Global Constraints

- Do not change the pinned `shellcheck` version (`0.11.0`).
- Do not modify shipped container templates under `templates/containers/`.
- Keep `shellcheck` as `"runner": "container"` with no host `"preflight"` (`tests/repo-config.test.sh`).

## File Structure

- `.codeo/config.json`
- `tests/shellcheck.test.sh`
- `CONTRIBUTING.md`
- `changelog.d/718.md`

## Tasks

- [ ] **Task 1: Add failing test for `shellcheck` suite pin enforcement and update `.codeo/config.json` (TDD)**
  - Add `gate_shellcheck_suite_enforces_the_pin` to `tests/shellcheck.test.sh` and confirm it fails against today's `.codeo/config.json`.
  - Update `.codeo/config.json`'s `shellcheck` suite `.test` to `"bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh"`.
  - **Proof of done:** `bash tests/shellcheck.test.sh` and `bash tests/repo-config.test.sh` exit `0` and print `all cases passed`.

- [ ] **Task 2: Update `CONTRIBUTING.md` and add `changelog.d/718.md`**
  - Update the pin paragraph in `CONTRIBUTING.md` (`## Shellcheck and the macOS job`) to accurately state that the local gate's `shellcheck` container suite runs `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh`, verifying the container's `shellcheck` matches the pinned version before linting.
  - Add `changelog.d/718.md`.
  - **Proof of done:** `bash tests/links.test.sh`, `bash tests/pipefail-safe.test.sh`, `bash tests/system-path.test.sh`, and `bash tools/shellcheck.sh` exit `0`.

- [ ] **Task 3: Verify all three Linux container suites pass on x86_64 and aarch64**
  - Verify `containers`, `shellcheck`, and `tests` container suites on x86_64 (`ubuntu`, via `codeo gate run`) and on aarch64 (`spark.lan`, via `CODEO_GATE_LINUX_HOST=spark.lan codeo gate run --dry-run` or `gate-container-real.sh`).
  - **Proof of done:** All three Linux suites pass on both x86_64 and aarch64.
