# Issue #667 — plan

| Field | Value |
|---|---|
| Issue | #667 |
| Branch | fix/667-preserve-legacy-serve-volume-compatibility |
| Step | plan |
| Date | 2026-12-26 |

## Where this stands

Plan written at `docs/plans/667-preserve-legacy-serve-volume-compatibility.md`. No open questions; ready for implementation.

## Questions

None.

## Outcome

- Plan: `docs/plans/667-preserve-legacy-serve-volume-compatibility.md`
- Shape: executable task-by-task plan under `docs/plans/`.
- Key design decisions:
  - Cryptographically verify legacy unhashed serve volume ownership via `/d/id_ed25519.pub` (or `ssh-keygen -y` fallback) matched against the caller's `${CODEO_SSH_DIR:-$HOME/.ssh}/authorized_keys` forced-command line plus optional `codeo.owner` label / `serve.conf` owner check, preventing multi-user collision adoption.
  - Non-destructively migrate verified legacy serve volumes into the hashed serve volume on `codeo serve install` (`cp -a /src/. /dst/` via `serve_util_image`) so enrolled pool workers are never locked out by key rotation.
  - Keep the hashed-volume fast path free of extra Docker/SSH checks, and short-circuit `codeo-container.sh` on `authorized_keys` presence so non-controller hosts incur zero extra Docker calls.
- Documentation pages changed: none (existing docs already use generic `<codename>-serve-<owner>`).

### Footprint

```
files:      templates/containers/.devcontainer/codeo-serve.sh, templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.devcontainer/codeo-container.sh, .devcontainer/codeo-serve.sh, .devcontainer/codeo-pool.sh, .devcontainer/codeo-container.sh, templates/containers.manifest, docs/plans/667-preserve-legacy-serve-volume-compatibility.md, changelog.d/667.md, tests/serve.test.sh, tests/codeo-pool.test.sh, tests/serve-multiproject.test.sh, tests/container-runtime.test.sh
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-26 — planned: docs/plans/667-preserve-legacy-serve-volume-compatibility.md (optional engineering skills unavailable) · cost: unavailable · time: unavailable
