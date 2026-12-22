# Issue #555 — issue

| | |
|---|---|
| Owner | kbajpai |
| Updated | 2026-12-22 |

## Where this stands

The engineer supplied a complete draft. I confirmed the code: `keychain_check` (lines 4243–4251) is called before `home_pick` in `cmd_go` (4433 vs 4436) and `cmd_done` (4602 vs 4604). No open duplicate: the keychain search found only closed issues (#381, #170, #217, …). The draft is at the review gate. No open questions: the two undecided points (clone-mode `done`, the exact Docker-keychain condition) go to `/codeo:plan`, as the draft says.

## Questions

_None open._

## Draft

**Title:** Only require an unlocked macOS login keychain in `codeo go` and `codeo done` when host keychain access is needed
**Issue Type:** none (user-owned repository; `issue-types` printed nothing)
**Labels:** `bug`, `priority: medium`
**Priority:** medium. There is a workaround (unlock the keychain over SSH), and the effect is limited to macOS hosts with a locked keychain.

### Description

`keychain_check()` in `templates/containers/.devcontainer/codeo` (lines 4243–4251) runs unconditionally at the start of `codeo go` (`cmd_go`, call at line 4433) and `codeo done` (`cmd_done`, call at line 4602) on macOS, before `home_pick` decides where the home runs. When `~/Library/Keychains/login.keychain-db` is locked it refuses with:

`codeo: the login keychain is locked, and claude and docker read it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db`

That guard predates #405 (which moved `claude` into the home container) and #381 (which gave macOS Docker a credential-free `docker-config/config.json`). Today:

- In container home mode (`hm_mode=container`, the default), neither `codeo go` nor `codeo done` runs host `claude`.
- `codeo done` does not pull images or invoke host `claude` at all.
- On a macOS host reached over SSH (where `login.keychain-db` is locked by default and `gh` uses `--insecure-storage`), `codeo go` and `codeo done` are still blocked even though nothing they run needs the macOS login keychain.

### Motivation / Context

Headless macOS hosts and SSH sessions start with `login.keychain-db` locked. Requiring an unlocked login keychain even in container mode (`hm_mode=container`) breaks remote `codeo go` and `codeo done` for no reason, and the error message wrongly says that host `claude` reads the keychain.

### Key Requirements

- `keychain_check` in `cmd_go` and `cmd_done` runs **after `home_pick`**, or only when host keychain access is actually required:
  - **`hm_mode=clone` (host checkout / `CODEO_HOME_CLONE`):** `codeo go` still requires an unlocked macOS login keychain, because host `claude` reads it. `/codeo:plan` decides whether `codeo done` in clone mode needs it (it runs `git`/`gh`/`cleanup.sh`, not `claude`).
  - **`hm_mode=container` (home container, the default):**
    - `codeo done` does not run host `claude` or pull images, so it must not require an unlocked login keychain.
    - `codeo go` does not run host `claude`. It skips `keychain_check` when host Docker will not hit the macOS keychain: for example, when Docker's active config has no macOS keychain `credsStore` (`desktop`/`osxkeychain`), when `go` uses the host service's credential-free `docker-config/config.json`, or when it delegates the container start over SSH to a pool host. `/codeo:plan` settles the exact Docker-keychain condition and updates the error wording so it does not claim `claude` reads the keychain when only Docker does.
- When the login keychain really is required and locked, `codeo go` and `codeo done` still refuse with a clear message.
- `docs/setting-up.md`, `docs/troubleshooting.md`, `.devcontainer/README.md` and `.devcontainer/codeo.1` describe the new behaviour. The managed templates are re-embedded, re-stamped and re-rendered (`tools/man-embed.sh`, `scripts/containers.sh --stamp/--force`).
- `tests/codeo-command-go-done-serve.test.sh` (including `t_go_keychain_locked_makes_no_other_call` and the `cm_keychain` call-order expectations) covers both container mode (a locked keychain is allowed when it is not needed) and clone or keychain-dependent mode (a locked keychain is refused).

### Acceptance Criteria

- [ ] On macOS with a locked `login.keychain-db`, `codeo done <N>` in container mode (`hm_mode=container`) succeeds without failing on `keychain_check`.
- [ ] On macOS with a locked `login.keychain-db`, `codeo go <N>` in container mode succeeds when host Docker does not depend on the macOS keychain (for example, a credential-free `DOCKER_CONFIG` or the pool/serve path), and fails with an accurate message when host keychain access is actually required.
- [ ] On macOS with a locked `login.keychain-db` and `CODEO_HOME_CLONE` (`hm_mode=clone`), `codeo go <N>` still refuses before running host `claude`.
- [ ] Managed templates are re-stamped and re-rendered (`bash scripts/containers.sh --check` passes), and the docs and man page match the new behaviour.
- [ ] `tests/codeo-command-go-done-serve.test.sh`, `tests/mac-check.sh`, `tools/shellcheck.sh` and `bash tests/run.sh` pass.

### Out of Scope

- Changing macOS keychain settings (`security set-keychain-settings`) or unlocking the keychain automatically.
- Changing `gh` authentication on macOS (`gh auth login --insecure-storage` stays documented separately).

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

- `templates/containers/.devcontainer/codeo`: `keychain_check` at lines 4243–4251, `cmd_go` at line 4416 (call at 4433, `home_pick` at 4436), `cmd_done` at line 4580 (call at 4602, `home_pick` at 4604)
- `tests/codeo-command-go-done-serve.test.sh` (lines 116, 124, 421–425, 640–648)
- Related: #381, #405, #440

## Notes

- Reproduction on macOS not run here (Linux container); the code path is confirmed by reading.

## Outcome

Filed as #555 (labels bug, priority: medium; no Issue Type: user-owned repository). Draft approved by the engineer at the review gate.

## Log
- 2026-12-22 — filed #555 · cost: codeo 1.6.0 · 2m · opus-5-5 84k in + 519k cached / 5k out · sonnet-5-5 22k in + 188k cached / 1k out
