# Issue #630 — init

| | |
|---|---|
| Issue | [#630](https://github.com/kbajpai/codeo/issues/630) — Leftovers from the container runtime work: sidecars after a failed clone, override and name hint |
| Step | init |
| Branch | `fix/630-leftovers-container-runtime-work-sidecars` |
| Owner | `kbajpai` |
| Base | `main` at `ab7bce75d05d8d399a977f8b24f4619df068a2cd` |
| Started | 2026-12-25 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/630-leftovers-container-runtime-work-sidecars` off `main` at `ab7bce75d05d8d399a977f8b24f4619df068a2cd`.

## Questions

None.

## Notes

- 2026-12-25 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** - If cloning fails after Compose sidecars start, the sidecars keep running until `codeo rm`. - Cache volume reuse ignores `--override`, so `--rebuild --override` on another owner's container is refused. - The sidecar name hint assumes Compose v2 naming when the cached compose file is absent.
- **Acceptance Criteria:**
  - [ ] A failed clone leaves no sidecar container or network from that start.
  - [ ] `--rebuild --override` either reuses the cache volume or names why it cannot.
  - [ ] The name hint is correct or omitted.
- **Out of Scope:** - The wider runtime and isolation changes in #610 and #611.
- **Unresolved Questions:** None.
- **Branch:** `fix/630-leftovers-container-runtime-work-sidecars` off `origin/main` (`ab7bce75d05d8d399a977f8b24f4619df068a2cd`).
- **Adopted Intake Dossier:** `.codeo/630/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-25 — initialized: branch fix/630-leftovers-container-runtime-work-sidecars off main at ab7bce75d05d8d399a977f8b24f4619df068a2cd · cost: unavailable · time: unavailable
