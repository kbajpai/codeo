# Issue #392 — issue

## Questions

Scope and priority answered by the engineer in `/codeo:triage` 2026-12-13 (run file `2026-12-13.kbajpai.md`); no further questions.

## Draft (approved and filed)

### Description

`examples/csharp-angular/.devcontainer/Dockerfile` fetches `dotnet-install.sh`, NodeSource, Docker's apt key, `kubectl` and Playwright's Chrome without pinning or verifying them. The core Dockerfile has pinned and verified its downloads since #344.

### Motivation / Context

#344 deliberately left the example's own toolchain downloads for a later issue. Until they are pinned, the example teaches an unverified pattern and `pins.sh check` cannot vouch for it.

### Key Requirements

- Pin and verify each of the five downloads, following the core Dockerfile's approach.
- A download that cannot be verified is listed in `docs/installing.md` as unverifiable, with the reason.

### Acceptance Criteria

- [ ] Each of the five downloads is pinned and checked, or listed in `docs/installing.md` as unverifiable with the reason.
- [ ] `pins.sh check` covers the example Dockerfile and passes.
- [ ] The `pins`, `containers`, `example` and `devcontainer` tests pass.

### Out of Scope

- The core `pins.sh` and Dockerfile gaps (filed separately).

### Reference

- `.codeo/done/344/implement.md` ("promised for `/codeo:issue`" note) on `origin/main`.
- Surfaced by `/codeo:triage` on 2026-12-13.

## Outcome

Filed as #392 and left in the Backlog.

## Log

- 2026-12-13 — filed #392 · cost: unavailable
