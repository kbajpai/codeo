# Issue #770 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/770 |
| Updated | 2027-01-01 |

## Where this stands

Filed as [#770](https://github.com/kbajpai/codeo/issues/770) after explicit engineer approval at the Step 6 review gate. Intake dossier renamed from `new-agy-init-start-instructions.kbajpai` to `770`.

## Questions

### Q1 — How should `lib/issue-start.md` (public GitHub issue text) vs. the `init` overlay handle `claude` vs. `agy`?

**Why it matters:** GitHub issue bodies are shared across engineers using either engine, whereas `/codeo:init` runs in a known active engine (`claude` vs. `agy`).
**Options:** Neutral dual-engine text in `lib/issue-start.md` (marking `--sandbox` Claude-only, naming `claude`/`agy`) + engine-aware guidance in `init` overlay · Static dual-engine text in both · Runtime engine-aware output in both.

**Answer:**
Neutral dual-engine text in `lib/issue-start.md` (marking `--sandbox` Claude-only, naming `claude`/`agy`) + engine-aware guidance in `init` overlay (omit `--sandbox` and name `agy` in `agy` mode).

### Q2 — Should we also update the `claude`-only sign-in/launch lines in the `init` overlay (e.g., `claude auth login`, `start claude`)?

**Why it matters:** Determines whether the issue covers only `--sandbox` or all remaining `claude`-only instructions in `init.md` and `lib/issue-start.md`.
**Options:** Yes — cover all `claude`-only references in `init.md` overlay and `lib/issue-start.md` · No — only address `--sandbox`.

**Answer:**
Yes — cover all `claude`-only references in `init.md` overlay (including `claude auth login` and `start claude`) and `lib/issue-start.md`.

## Notes

### Draft (Step 6 review gate)

- **Title:** `fix(agy): make init overlay engine-aware and update issue-start.md for agy and Claude-only --sandbox`
- **Issue Type:** _(none — user-owned repository; `github.sh issue-types` returned empty)_
- **Labels:** `bug`, `agy`, `documentation`
- **Priority:** `priority: medium` — _Rubric: "worth doing; there is a workaround, or the effect is limited, and the default when neither `blocker`, `high` nor `low` fits." (`codeo issue --sandbox` errors immediately in `agy` mode, though `--container` works as the supported alternative.)_

#### Body

### Description

When running `/codeo:init` in Antigravity (`agy`) mode, the hand-off instructions printed from `.codeo/overlays/init.md` (and `templates/containers/.codeo/overlays/init.md`) — as well as the `How to start this issue` block added to GitHub issues by `scripts/issue-start.sh` from `lib/issue-start.md` — still hardcode `claude` and unconditionally recommend `--sandbox`, even though `codeo issue` rejects `--sandbox` under `agy`:

```text
$ codeo issue 769 fix/769-fix-tests-spike-capture-run --sandbox
codeo: engine: agy, because agy is on PATH and claude is not; to choose, run: codeo engine claude|agy
codeo: issue: --sandbox does not support agy; use --container
```

Specifically:
- `templates/containers/.codeo/overlays/init.md` (synced to `.codeo/overlays/init.md`):
  - Line 25 instructs `run claude auth login once in its terminal` (no `agy` equivalent).
  - Line 51 instructs `opens a shell in <container>; start claude there.`
  - Line 52 unconditionally includes the `In a Docker Sandboxes sandbox:` route (`codeo issue <N> <branch> --sandbox`), which fails immediately when the active engine is `agy`.
- `lib/issue-start.md` (inserted into every filed GitHub issue by `scripts/issue-start.sh`):
  - Path 1 says `start claude and run /codeo:init #<N>` and Path 3 says `no host claude` without mentioning `agy`.
  - Path 5 recommends `codeo issue <N> --sandbox` / `codeo shell <N> --sandbox` without noting that `--sandbox` is Claude-only (`agy` requires `--container`).

### Motivation / Context

Following `#558` and `#568` (native `agy` host mode), engineers running `codeo` on `agy` see stale `claude`-only instructions and copy-pasteable `--sandbox` commands that immediately error out. Because GitHub issue bodies are public to both `claude` and `agy` engineers while `/codeo:init` runs in a known active host mode, keeping `lib/issue-start.md` engine-neutral and making the `init` overlay engine-aware eliminates dead-end commands for `agy` users while preserving full clarity for `claude` users.

### Key Requirements

- **Neutral dual-engine wording in `lib/issue-start.md`:** Update the default `How to start this issue` text inserted by `scripts/issue-start.sh` so that:
  - Paths that mention starting or requiring `claude` name both engines (`claude` or `agy`).
  - Path 5 (`--sandbox`) explicitly notes that Docker Sandboxes (`--sandbox`) is Claude-only (and that `agy` uses `--container`).
- **Engine-aware guidance in `templates/containers/.codeo/overlays/init.md` (and synced `.codeo/overlays/init.md`):**
  - When `/codeo:init` runs in `agy` mode, omit the unsupported `--sandbox` route (or do not present it as an option for `agy`), and name `agy` instead of `claude` in the container launch and sign-in steps (e.g., signing in / running `agy` in the container instead of `claude auth login` and `start claude`).
  - When `/codeo:init` runs in `claude` mode, preserve the existing `--container`, VS Code, and `--sandbox` routes and `claude` sign-in/launch instructions.
- **Keep templates, sync checks, and tests in sync:** Update `templates/containers/.codeo/overlays/init.md`, bump and sync managed container files (`scripts/containers.sh --stamp`, `--force`, `--check`), and update any tests or fixtures asserting on `lib/issue-start.md` or `.codeo/overlays/init.md`.

### Acceptance Criteria

- [ ] `lib/issue-start.md` mentions both `claude` and `agy` where an agent CLI is named, and explicitly marks the `--sandbox` path (Path 5) as Claude-only (`agy` uses `--container`).
- [ ] `templates/containers/.codeo/overlays/init.md` and `.codeo/overlays/init.md` instruct `/codeo:init` to tailor its hand-off output to the active engine: in `agy` mode it omits the `--sandbox` route and names `agy` (including sign-in/launch steps), while in `claude` mode it keeps `--sandbox` and `claude` instructions.
- [ ] `scripts/containers.sh --check` passes with zero template drift after syncing `.codeo/overlays/init.md`.
- [ ] Existing and new tests covering `issue-start.sh`, `lib/issue-start.md`, and the `init` overlay pass (`bash tests/run.sh`).

### Out of Scope

- Adding `agy` support to Docker Sandboxes (`codeo issue --sandbox` / `.sbx/codeo-sandbox.sh`).
- Changing `codeo open` or VS Code `code` CLI detection.
- Retroactively editing already-filed GitHub issues.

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

- `lib/issue-start.md` (lines 1–10)
- `scripts/issue-start.sh`
- `templates/containers/.codeo/overlays/init.md` and `.codeo/overlays/init.md` (lines 25, 51–52)
- `.devcontainer/codeo` (`codeo: issue: --sandbox does not support agy; use --container`)
- Related closed issues: `#558`, `#568`

## Outcome

- **Issue:** #770 — https://github.com/kbajpai/codeo/issues/770
- **Title:** `fix(agy): make init overlay engine-aware and update issue-start.md for agy and Claude-only --sandbox`
- **Labels:** `bug`, `agy`, `documentation`, `priority: medium`
- **Open at intake:** none

## Log

- 2027-01-01 — Q1–Q2 answered and draft prepared for review gate · cost: codeo 1.15.0 · 1m · gemini-4-neon-high 12k in + 1.5M cached / 4k out
- 2027-01-01 — Filed #770 and renamed intake dossier · cost: codeo 1.15.0 · 3m · gemini-4-neon-high 30k in + 4.2M cached / 10k out
