# Issue #568 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/568 |
| Branch | `feat/568-wire-single-engine-host-modes` |
| Updated | 2026-12-23 |

## Where this stands

Round 3 built the six tasks of the second plan file; the full checks pass. Next is `/codeo:qc`.

## Questions

### Q1 — Overlap with #566 (`feat/566-enforce-local-codeo-gate-results`, kbajpai, init (working)): proceed?

**Why it matters:** decides whether implementation starts now. Overlaps: `glob:docs/configuration.md`, `glob:docs/gate.md`, `glob:docs/handoff.md`, `glob:docs/plans/2026-12-23-gate-commit-status-required-check-566.md`, `glob:docs/release-checklist.md`, `glob:docs/troubleshooting.md`, `glob:tests/fixtures/gate-lib.sh`, `glob:tests/gate.test.sh`, `glob:tests/rulesets.test.sh`.
**Options:** proceed and coordinate · sequence after #566 · re-scope.

**Answer:**
Proceed and coordinate.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q2 — Overlap with #570 (`fix/570-quiet-output-can-hide-real`, kbajpai, init (working)): proceed?

**Why it matters:** decides whether implementation starts now; both change the container scripts and template stamps. Overlaps: `glob:.devcontainer/codeo-container.sh`, `glob:.devcontainer/scripts/devcontainer-start.sh`, `glob:changelog.d/**`, `glob:docs/plans/2026-12-23-quiet-output-hides-reason-570.md`, `glob:docs/troubleshooting.md`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo-container.sh`, `glob:tests/devcontainer.test.sh`, `glob:tests/host-launch.test.sh`.
**Options:** proceed and coordinate · sequence after #570 · re-scope.

**Answer:**
Proceed and coordinate.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q3 — `codeo go` under `agy`: the override needs every command allowed. Accept it?

**Why it matters:** plan.md Q2 approved per-run settings "allowing only what init needs". Task 1 (`docs/plans/2026-12-23-agy-headless-init-568-findings.md`) found that a command-name list is refused on init's `$(...)` calls; the working JSON allows `command(*)` and replaces the saved `ask` list with `command(sudo)`. Saved `deny` rules stay.
**Options:** allow all commands · containers only · no unattended init.

**Answer:**
Allow all commands.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q4 — Correction to Q3: a shell `cat` reads files the saved `deny` rules name. Which now?

**Why it matters:** Q3 was answered on the statement that saved `deny` rules still protect the `gh` token files. A dummy-file probe showed they stop only `agy`'s file tool, not a shell command.
**Options:** allow all commands anyway · containers only · no unattended init.

**Answer:**
Containers only: unattended `agy` init inside the home container (Claude mode's container boundary, keeping any baseline deny rules that still apply); refuse unattended `agy` init in host-clone mode with a clear message to run `agy` interactively or use the home container. Document that shell access inside the home container can read the container's `gh` token, same as Claude mode.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q5 — Overlap with #571 (`fix/571-timing-sensitive-codeo-go-tests`, kbajpai, qc (working)): proceed?

**Why it matters:** #571 is live in its own container and sent back from its QC. Overlaps: `docs/plans/2026-12-23-event-driven-go-tests-571.md`, `glob:docs/plans/2026-12-23-event-driven-go-tests-571.md`, `glob:tests/codeo-command-go-done-serve.test.sh`, `tests/codeo-command-go-done-serve.test.sh`, `tests/portable-helpers.sh`. #571 rewrites how the `codeo go` tests wait; this branch adds `agy` cases to the same test file.
**Options:** proceed and coordinate · sequence after #571 · re-scope.

**Answer:**
Proceed and coordinate.
(Answered in the conversation, 2026-12-23; recorded here.)

## Notes

## Outcome

Built all nine tasks of `docs/plans/2026-12-23-single-engine-host-modes-568.md`, then one round of fixes after the whole-branch review (commit 2aa3a6d):

- `codeo engine [claude|agy]` and `--engine` on the host, passed into containers when it is `agy`; `install.sh --engine`; `plugins.sh` and start-up work for `agy` without Claude.
- `codeo go` under `agy` runs unattended init in the home container only; a home checkout is refused.
- `codeo update` and `doctor` handle the `agy` plugin.

Documentation: `README.md`, `.devcontainer/README.md`, `docs/quickstart.md`, `docs/installing.md`, `docs/setting-up.md`, `docs/updating.md`, `docs/review-engine.md`, `docs/skills.md`, `docs/home-checkout.md`, `docs/troubleshooting.md`, `codeo.1`, `changelog.d/568.md`.

Build: the one suite (`shell`) has the build command `true`; exit 0.

Checks: `tests/run.sh`, `tests/mac-check.sh` (on Linux), `containers.sh --check` and `shellcheck.sh` passed at 1de1e27. The fix commit 2aa3a6d ran only the affected test files, shellcheck, `containers.sh --check` and mac-check; `tests/run.sh` has not run on it.

Deviations from the plan:

- Unattended `agy` init is containers only (Q4), not the plan's first per-run settings.
- `plugins.sh` and `install.sh` install over an existing `agy` codeo and never uninstall it first.
- Under `agy`, a pushed branch with a denied command says init stopped early rather than "recovered".
- `codeo-container.sh` detects `agy` itself when nothing names the engine; the host prints one line when it picked `agy` only because `claude` is not on PATH.

Not proven: no real `codeo go --engine agy` or `/codeo:init` has run under `agy`; loading an installed `agy` plugin's skills and hooks is not established; "sudo is refused" and the `agy` superpowers update command in `docs/updating.md` were never tried.

Note for QC: `tests/agy-host-mode.test.sh` (from #558) calls the real `agy plugin validate` and `list` when `agy` is installed.

### Round 2 — 2026-12-23
(send-back from qc.md round 1)

F1: `main` (618d968: #570, #572) is merged in ac6d99d. Resolved:

- `.devcontainer/scripts/devcontainer-start.sh`: `main`'s reason line in the `plugins.sh` TODO and this branch's skip on an unknown engine; every printed retry command, `main`'s two new ones included, carries `CODEO_HOST_MODE=agy` under `agy`.
- `tests/codeo-command.test.sh`: this branch's `agy` scenarios with `main`'s `PATH`.
- `codeo-container.sh` and its template, `devcontainer-start.sh`, `templates/containers.manifest`: restamped (65, 12) and regenerated.
- `tests/devcontainer.test.sh`: the retry-command assertions follow `main`'s TODO wording, with one new case for the lock TODO.

F2: `mac-check.sh` (on Linux), which runs the codeo-command suites, passed on the merged tree. Of the files `main` also changed, the go-done-serve, update-2, devcontainer and host-launch tests passed; `docs/troubleshooting.md` merged cleanly.

Build: `true`, exit 0. shellcheck and `containers.sh --check` passed. `tests/run.sh` has not run on the merged tree.

### Round 3 — 2026-12-24

(after plan.md round 2)

Plan: `docs/plans/2026-12-23-single-engine-host-modes-qc2-568.md`, committed as ed8b044. All six tasks are done. `sync-main`: the branch already contains origin/main.

**Built.**
- A host service or pool host uses the saved engine, else `claude`, with no `PATH` guess (8dba31c).
- Quiet `codeo` and `codeo go` output keeps the start script's re-run line (a8ccb5e).
- `doctor` on a host under `agy` says to move a stale pin forward (8bf575d).
- Permission, `--scope` and uninstall notes corrected (58f8991, 3aabb36, 51efa08).
- Probe: an unattended `agy --print` run (1.6.3) loaded an installed stand-in plugin; its skill expanded and its hook ran. The probe was uninstalled (43694f8).
- Changelog (1f6d0b6).

**Documentation changed.** `.devcontainer/README.md`, `docs/installing.md`, `docs/uninstalling.md`, `codeo.1`, the `agy` findings page, `changelog.d/568.md`.

**Build.** `bash -c true` exits 0. Task 6's proof, run because the plan names it (not a grade): `containers.sh --check`, `shellcheck.sh`, `tests/run.sh` and `mac-check.sh` (on Linux) each exit 0.

**Deviations.**
- The first full run failed `t_readme_install_blocks_match_the_script`: no scenario printed the `agy`-only `--scope project` line the guide quotes. A scenario was added in `tests/install.test.sh` (2b1c452).
- Task 4 words the deny-rule sentence unlike its brief, which would have failed the task's own grep.
- One task review covered Tasks 2-4, and the sub-skill's whole-branch review was not run: `/codeo:qc`'s independent review is next on the same diff.

**Left as they are.**
- `codeo-serve.sh` does not drop a `CODEO_HOST_MODE` exported in the host's own sshd session, which would beat the saved engine.
- A service installed from a codeo home other than the one `codeo engine` writes to does not see the saved engine.
- `docs/troubleshooting.md` (plugin-pin) does not say that in an `agy` container either direction names `plugins.sh`.
- `scripts/doctor.sh` repeats the install command in its two host messages.

## Log
- 2026-12-23 — implemented: nine tasks and the final fix round · cost: codeo 1.7.0 · 421m · sonnet-5-6 5.2M in + 67.7M cached / 406k out · time: model 343m44s · tools 0m33s · network 0m20s · engineer 75m57s · idle 0m00s · wall 420m34s · on linux-x86_64
- 2026-12-23 — round 2: merged main; Q5 raised · cost: codeo 1.7.0 · 24m · sonnet-5-6 221k in + 2.6M cached / 9k out · time: model 13m08s · tools 11m05s · network 0m01s · engineer 0m00s · idle 0m00s · wall 24m14s · on linux-x86_64
- 2026-12-23 — round 2: Q5 answered, main merged · cost: codeo 1.7.0 · 26m · sonnet-5-6 223k in + 3.1M cached / 11k out · time: model 13m21s · tools 11m05s · network 0m11s · engineer 1m48s · idle 0m00s · wall 26m25s · on linux-x86_64
- 2026-12-24 — round 3: six tasks done, full checks pass · cost: codeo 1.7.0 · 104m · sonnet-5-6 544k in + 15M cached / 64k out · time: model 91m12s · tools 3m15s · network 0m06s · engineer 9m06s · idle 0m00s · wall 103m39s · on linux-x86_64
