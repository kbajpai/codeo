# Issue #576 — issue

## Questions

None: the engineer's triage answer settles the scope.

## Draft

Title: URL credential redaction can delete text across spaces

### Description

The pattern that strips credentials from URLs, `s#://[^/]*@#://#g`, can match across spaces. When a URL with no `/` after its host is followed on the same line by any `@`, everything between is deleted:

```
see https://github.com for codeo@codeo   →   see https://codeo
```

A `plugins.sh` error that names a URL and the plugin `codeo@codeo` on one line can be cut this way. A URL with a path (a `/` after the host) is not affected.

### Motivation / Context

#570 made the last error line the thing the user reads; this can garble it.

### Key Requirements

- Redaction never crosses whitespace, in `.devcontainer/scripts/devcontainer-start.sh`, `.devcontainer/codeo-container.sh`, `.devcontainer/codeo`, `.devcontainer/codeo-serve.sh` and `.sbx/codeo-sandbox.sh`.
- `user:password@` and `token@` are still removed from URLs.
- Templates under `templates/containers/` stay in step with the installed files.

### Acceptance Criteria

- [ ] In all five files, `see https://github.com for codeo@codeo` comes through unchanged.
- [ ] In all five files, `https://user:token@host/path` still comes out as `https://host/path`.
- [ ] A test covers both cases.

### Out of Scope

- A password holding an unencoded `/`, which is not removed today; such a URL is malformed.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- #570, `qc.md` finding G4 and the matching note in `implement.md`.

## Log

- 2026-12-23 — drafted from triage, at the review gate
- 2026-12-23 — approved with five files covered; filing
