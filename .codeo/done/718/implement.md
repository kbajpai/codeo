# Issue #718 — implement

| | |
|---|---|
| Issue | [#718](https://github.com/kbajpai/codeo/issues/718) |
| Branch | `fix/718-fix-gate-shellcheck-suite-no` |
| Plan | `docs/plans/2026-12-29-718-enforce-shellcheck-pin.md` |
| Updated | 2026-12-29 |

## Where this stands

Plan tasks 1–2 implemented with TDD red/green verification; committing for x86_64 and aarch64 container suite verification and `/codeo:qc`.

## Questions

None.

## Outcome

- **Task 1 (TDD test & `.codeo/config.json`):** Added `gate_shellcheck_suite_enforces_the_pin` to `tests/shellcheck.test.sh` (confirmed failing on `main`'s `.codeo/config.json`), then updated `.codeo/config.json`'s `shellcheck` container suite `.test` to `"bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh"` (keeping `"runner": "container"`, `"build": "true"`, and no `"preflight"`). Confirmed `tests/shellcheck.test.sh` and `tests/repo-config.test.sh` pass.
- **Task 2 (`CONTRIBUTING.md` & changelog):** Updated the pin paragraph in `CONTRIBUTING.md` (`## Shellcheck and the macOS job`) to match the enforced pin check, and added `changelog.d/718.md`.
- **Checks:** `tests/repo-config.test.sh`, `tests/links.test.sh`, `tests/pipefail-safe.test.sh`, `tests/system-path.test.sh`, `tests/gnu-free.test.sh`, `scripts/containers.sh --check`, and `tests/shellcheck.test.sh` all passed.
- **Deviations from plan:** None.

## Log

- 2026-12-29 — implemented #718 tasks 1–2 (enforced shellcheck pin in gate suite, added failing-first test, updated CONTRIBUTING.md) · cost: unavailable · time: unavailable
