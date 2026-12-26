# Issue #670 — plan

| Field | Value |
|---|---|
| Issue | #670 |
| Branch | feat/670-add-unprivileged-bwrap-boundary-backend |
| Step | plan |
| Date | 2026-12-26 |

## Where this stands

Plan written at `docs/plans/670-unprivileged-bwrap-boundary-backend.md`. No open questions; ready for implementation.

## Questions

None.

## Outcome

- Plan: `docs/plans/670-unprivileged-bwrap-boundary-backend.md`
- Shape: executable task-by-task plan under `docs/plans/`.
- Key design decisions:
  - Add unprivileged `bwrap` (Bubblewrap) namespace backend as the preferred Linux backend in `CODEO_BOUNDARY_BACKEND=auto` (with `os-user` fallback and explicit `bwrap` / `os-user` overrides), giving strictly stronger isolation (host `$HOME`, `/run/user/<uid>/bus`, and profile-`b` checkout do not exist in the mount namespace; `PR_SET_NO_NEW_PRIVS` disables setuid `sudo`; `--die-with-parent` prevents surviving processes) with zero `NOPASSWD` sudo and zero host permission mutations.
  - Keep `scripts/review.sh` unchanged by bind-mounting `$scratch` at `$scratch` and standalone `agy` read-only at `/opt/codeo-agy/agy` while isolating `$HOME` at `/home/agy`.
  - Add a portable `readlink` Snap `agy` guard and an actionable desktop-keyring hint (`DBUS_SESSION_BUS_ADDRESS=unix:path=/dev/null agy login`) on `sign-in token` failure without mounting host D-Bus.
- Documentation pages changed: `docs/review-engine.md`.

### Footprint

```
files:      lib/agy-boundary.sh, scripts/agy-boundary.sh, docs/review-engine.md, docs/plans/670-unprivileged-bwrap-boundary-backend.md, changelog.d/670.md, tests/fixtures/agy-boundary-shims.sh, tests/agy-boundary.test.sh, tests/agy-boundary-real.test.sh, tests/agy-boundary-bwrap.test.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — planned: docs/plans/670-unprivileged-bwrap-boundary-backend.md (optional engineering skills unavailable) · cost: unavailable · time: unavailable
