# Issue — issue

## Status

Drafted for Review Gate (Phase 2 — Workflow Guards & Lease/Identity Integrity, plan item `S5`). Approved in principle via `multi-dev-security-implementation-plan.md`; awaiting explicit per-issue Review Gate approval before GitHub creation.

- **Title:** Harden intake.sh leases, live.sh ref binding, claim.sh, and fence-aware dossier parsers
- **Issue Type:** none (user-owned repository)
- **Labels:** `bug`, `enhancement`
- **Priority:** `priority: high` — Prevents lease queue jumping, arbitrary path overwrites on codeo/intake, live-signal/override spoofing, and multi-developer contention failures.

## Draft Body

### Description

Fix authorization, path-integrity, concurrency, and Markdown-parsing flaws across `scripts/intake.sh`, `scripts/live.sh`, `scripts/claim.sh`, `scripts/lock.sh`, `scripts/overlap.sh`, and `lib/identity.sh` so multiple concurrent developers cannot jump shared-environment queues, clobber `codeo/intake` state, spoof live signals or overrides, or poison dossier parsers.

### Motivation / Context

Under concurrent multi-developer usage:
- `intake.sh lease take`, `steal`, and `release` skip `own_issue_or_die "$issue"` for verified callers, letting Developer B pass Developer A's queued issue number to jump the shared-environment queue and delete A's wait entry.
- `intake.sh commit <dir> --drop <drop>` validates only `new-*` prefixes — allowing `leases`, `leases/stolen`, `triage`, or `..` path traversal to overwrite or delete lease state and audit logs on `origin/codeo/intake`.
- `intake.sh` uses shared `FETCH_HEAD` in `sign_of_life` (raceable), skips post-hook recheck and `take:` nonce in `steal`, omits newline sanitization on `purpose`/`override`, retries only 3 times with zero jitter, and leaves local `refs/heads/codeo/intake` wedged on failed `commit` pushes.
- `live.sh list` trusts commit-message `issue`/`user`/`machine` fields without checking the ref path and allows `+ttl` future skew; `claim.sh --release` skips claimant verification; `--resume` leaves stale `Claimant:` on handoff; `--recorded-override` trusts local uncommitted `init.md`; and `github.sh user login` does not reject non-`User` accounts.
- `identity.sh`, `claim.sh`, `lock.sh`, `qc-verdict.sh`, and `base-moved.sh` parse Markdown without ignoring fenced code blocks or restricting to designated sections; `overlap.sh` / `inflight.sh` exclude all of `.codeo/`, missing concurrent edits to `.codeo/config.json` and `.codeo/overlays/*`.

### Key Requirements

1. **Harden `intake.sh` leases, commits, and multi-dev contention:**
   - Enforce `own_issue_or_die "$issue"` unconditionally in `lease take`, `lease steal`, and `lease release`.
   - Restrict `intake.sh commit` `<dir>` and `--drop` to a strict single-component allowlist (`triage`, `cleanup`, `^[0-9]+$`, `^new-[a-z0-9-]+\.[A-Za-z0-9-]+$`), rejecting `/`, `..`, `.`, and `leases`.
   - Fix `sign_of_life` to fetch into a private ref (`--no-write-fetch-head`), add `take:` nonce + `took_lease` post-hook recheck + local wait cleanup to `lease steal`, sanitize `purpose`/`override` newlines, add randomized retry backoff (5–6 attempts), and avoid advancing/wedging local `refs/heads/codeo/intake` on failed `commit` pushes.
   - Escape or reject `|` and newlines in `triage/ledger.md` writers.
2. **Harden `live.sh`, `claim.sh`, `lock.sh`, `machine.sh`, and `identity.sh`:**
   - In `live.sh list`, verify commit-message `issue`, `user` (via `codeo_ref_label`), and `machine` match the ref path `<issue>/<login>/<machine>`, and clamp acceptable future clock skew to 60s.
   - In `claim.sh`, verify `codeo_whoami` matches `claim_claimant` on `--release` (unless `--force` / verified merged PR), update `Claimant:` atomically on `--resume` when ownership changes, and validate `<login>`.
   - In `lock.sh`, read `--recorded-override` from `origin/<branch>` (never solely local uncommitted `init.md`) with bounded expiry, make `.codeo/active` writes atomic, expire `codeo-live-confirmed` entries, and warn when `version_skew` is skipped on non-semver versions.
   - Reject non-`User` accounts in `github.sh user login`, verify `who_type` before `intake.sh commit` of drafts/runs, and include a short physical-path hash in local `lib/machine.sh` labels.
3. **Fence-aware dossier parsers & config/overlay overlap detection:**
   - Extract a shared fence-aware Markdown section parser in `lib/` and use it in `identity.sh`, `claim.sh`, `lock.sh`, `qc-verdict.sh`, and `base-moved.sh`.
   - Update `overlap.sh` and `inflight.sh` to exclude only dossier directories (`.codeo/[0-9]*`, `.codeo/done/**`, `.codeo/intake/**`) so concurrent edits to `.codeo/config.json` and `.codeo/overlays/**` are detected.
   - Detect `plugin.ref`/`plugin.sha` bumps in `scripts/sync-main.sh` after merging `origin/<baseBranch>`.

### Acceptance Criteria

- [ ] `intake.sh lease take/steal/release` rejects an issue number the caller does not own, and `intake.sh commit`/`--drop` rejects `leases`, `..`, and nested paths.
- [ ] `intake.sh` passes concurrency/retry tests without wedging local `refs/heads/codeo/intake`, and `lease steal` re-verifies ownership after hooks.
- [ ] `live.sh list` ignores signals whose payload does not match their ref path or whose timestamp is >60s in the future.
- [ ] `claim.sh --release` verifies claimant ownership and `--resume` updates `Claimant:` on handoff.
- [ ] Quoted examples inside fenced code blocks in `init.md`, `close.md`, or `qc.md` cannot hijack owner, park/resume, override, or graded-base detection.
- [ ] `overlap.sh` detects concurrent edits to `.codeo/config.json` and `.codeo/overlays/*.md`.
- [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Role-based lease restrictions (`team.guards.envLeases`) and GitHub audit comments on `--override`/`steal` (tracked in S11).

### Open Questions

For `/codeo:plan`:
- Should `intake.sh commit <N>` also verify issue ownership or fast-forward base blob matching when updating an existing filed issue dossier?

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

- `scripts/intake.sh`, `scripts/live.sh`, `scripts/claim.sh`, `scripts/lock.sh`, `scripts/github.sh`
- `scripts/overlap.sh`, `scripts/inflight.sh`, `scripts/base-moved.sh`, `scripts/sync-main.sh`, `scripts/triage-scan.sh`
- `lib/identity.sh`, `lib/machine.sh`, `lib/version.sh`
