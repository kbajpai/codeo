# Issue #568 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/568 |
| Branch | `feat/568-wire-single-engine-host-modes` |
| Updated | 2026-12-23 |

## Where this stands

Round 2. Q1-Q5 are answered. Planned and approved; nothing is open. Next is `/codeo:implement`.

## Questions

### Q1 — How does a user pick the engine that `codeo go`, `codeo issue`, `codeo home` and `codeo update` use?

**Why it matters:** an agy session is detected from `ANTIGRAVITY_*`, but nothing sets the mode for a host shell or a container start script, so everything there reads as `claude` today. The answer decides the new CLI surface and what gets passed into containers (as `CODEO_HOST_MODE`).
**Options:**
- **(a) A saved per-user choice** (recommended): `codeo engine [claude|agy]`, stored like `codeo default [container|sandbox]`, with a `--engine` flag on `go`, `issue` and `home` for one run. Unset means detect: the one CLI present on this machine, and `claude` when both are.
- **(b) A project setting** in `.codeo/config.json`: everyone on a project uses the same engine.
- **(c) `--engine` / `CODEO_HOST_MODE` per run only**, nothing saved.

**Answer:**
(a) — saved per-user `codeo engine [claude|agy]` with `--engine` for one run (precedence: `--engine` > `CODEO_HOST_MODE` > saved `codeo engine` > auto-detect).
(Answered in the conversation, 2026-12-23; recorded here.)

### Q2 — Should `codeo go <N>` in agy mode run `/codeo:init` unattended, and with what permissions?

**Why it matters:** `go` runs `claude -p` with an explicit tool allow-list and reads Claude's result JSON. agy 1.6.2 has no equivalent allow-list flag, and the settings `devcontainer-start.sh` seeds make `git push` and `gh` ask first, which an unattended run cannot answer. agy is signed in in this container, so whichever you pick can be tried for real.
**Options:**
- **(a) Unattended, with per-run settings** (recommended): `agy --print` with `--mode accept-edits` and a `--settings` object that allows just what init needs. Whether `--settings` can override a saved `ask` rule is not verified; the plan's first task proves it, and if it cannot, the plan comes back to you.
- **(b) Unattended, with `--dangerously-skip-permissions`** inside the dev container only. Simplest and certain to run, but any command the model chooses runs without a prompt, next to your GitHub token.
- **(c) No unattended init in agy mode:** `go` prepares the branch container and tells you to start `agy` and run `/codeo:init` yourself.

**Answer:**
(a) — unattended `agy --print` with `--mode accept-edits` and per-run `--settings` allowing only what init needs; verify in Task 1 that `--settings` overrides saved `ask` rules.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q3 — In containers, what happens when two projects pin different codeo versions under agy?

**Why it matters:** agy installs plugins under `~/.gemini`, which is one volume shared by all of your containers, so there is only one installed codeo for agy. Claude's plugins are pinned per project. agy cannot install by tag, so the plan clones the pinned tag and installs that folder either way.
**Options:**
- **(a) Each container start installs its project's pin** (recommended): the last container started wins, and `doctor` already reports a version that differs from the pin.
- **(b) Never downgrade:** the newest version wins.
- **(c) Keep agy's plugin folder per project** with a separate volume: true pinning, but a change to `devcontainer.json` and the container script, and existing containers need a rebuild.

**Answer:**
(a) — last container started installs its project's pin (make sure reinstalling over an existing `codeo` plugin replaces it cleanly); `doctor` reports mismatches.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q4 — With no `--engine` flag on a machine that has both `claude` and `agy`, which should `install.sh` and `codeo update` install for?

**Why it matters:** decides whether an existing user who has `agy` only as a second reviewer suddenly gets codeo installed into it. With only one CLI present, that one is used; that part is not in question.
**Options:**
- **(a) Whichever already has codeo installed, else Claude** (recommended): today's behaviour is unchanged, and `codeo update` keeps both current if you installed both.
- **(b) Both.**

**Answer:**
(a) — install/update whichever already has `codeo` installed, else Claude.
(Answered in the conversation, 2026-12-23; recorded here.)

### Q5 — Is agy mode for `--sandbox` out of scope?

**Why it matters:** the sandbox is built on a Claude-only image (`codeo-sandbox.sh` accepts only `sbx/claude`). Supporting agy there means a new image and sign-in path; the issue asks for devcontainers.
**Options:**
- **(a) Out of scope** (recommended): `--sandbox` with agy refuses with one line saying to use `--container`, and the docs say so.
- **(b) In scope:** add an agy sandbox to this plan.

**Answer:**
(a) — `--sandbox` under `agy` is out of scope; refuse with a one-line message pointing to `--container`.
(Answered in the conversation, 2026-12-23; recorded here.)

## Notes

- Overlap: #566 is the only other workflow in flight (at init, no footprint, no changed files), so there is nothing to compare yet.
- Findings the plan must handle regardless of the answers:
  - `.devcontainer/scripts/codeo-root.sh` finds the plugin only in Claude's `installed_plugins.json`; `go`, the start script and locks all use it.
  - `plugins.sh` calls `claude` unguarded; the start script's sign-in TODOs and folder trust are Claude-only.
  - `install.sh` skips plugins entirely when `claude` is absent, and `--plugin-only` fails.
  - `docs/setting-up.md:187` wrongly says `~/.gemini` is not on a volume.
- My calls unless you say otherwise: the version pin (`plugin.repo`, `plugin.ref`, `plugin.sha`, `plugin.allow`) keeps being read from `.codeo/config.json` in both modes (corrected 2026-12-23 by the engineer; this note first named `.claude/settings.json`); both CLIs stay baked into the dev container image; an existing seeded agy settings file is not rewritten.

## Outcome

Plan: `docs/plans/2026-12-23-single-engine-host-modes-568.md` (an implementation plan, nine tasks; no reference doc). Approved by the engineer on 2026-12-23. The plan file is left uncommitted for review.

**Decided.**
- Engine precedence: `--engine` > `CODEO_HOST_MODE` > saved `codeo engine` > auto-detect.
- `codeo go` under `agy` runs `agy --print` with `--mode accept-edits` and per-run `--settings`; Task 1 proves this first and stops the work if the saved `ask` rules cannot be overridden.
- One shared `agy` plugin folder: the last container started installs its project's pin; `doctor` reports a mismatch.
- `install.sh` and `codeo update` act on whichever engine already has codeo, else Claude.
- `--sandbox` with `agy` is refused. The pin stays in `.codeo/config.json`.
- The engine does not travel to a host service or pool host.

**Rejected.** A project-level engine setting; `--dangerously-skip-permissions`; a per-project `agy` plugin volume; installing into both engines by default; an `agy` sandbox.

**Documentation to change.** `README.md`, `docs/quickstart.md`, `docs/installing.md`, `docs/setting-up.md`, `docs/updating.md`, `docs/review-engine.md`, `docs/skills.md`, `.devcontainer/README.md`, `codeo.1`. The GitHub Wiki is refreshed with `/codeo:wiki` after merge.

### Footprint

```
files:      install.sh, templates/containers/**, templates/containers.manifest, .devcontainer/**, scripts/doctor.sh, tests/**, docs/**, README.md, changelog.d/568.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-23 — Q1-Q5 raised · cost: codeo 1.7.0 · 3m · fable-5-2 84k in + 668k cached / 5k out · sonnet-5-6 372k in + 2.5M cached / 27k out · time: model 3m21s · tools 0m07s · network 0m01s · engineer 0m00s · idle 0m00s · wall 3m29s · on linux-x86_64
- 2026-12-23 — Q1-Q5 answered, draft presented for approval · cost: codeo 1.7.0 · 7m · fable-5-2 84k in + 668k cached / 5k out · sonnet-5-6 463k in + 3.6M cached / 49k out · time: model 5m37s · tools 0m07s · network 0m05s · engineer 1m18s · idle 0m00s · wall 7m07s · on linux-x86_64
- 2026-12-23 — planned: docs/plans/2026-12-23-single-engine-host-modes-568.md (engineering:architecture and system-design structure not invoked; decisions recorded in Q1-Q5) · cost: codeo 1.7.0 · 8m · fable-5-2 84k in + 668k cached / 5k out · sonnet-5-6 466k in + 4.3M cached / 52k out · time: model 5m55s · tools 0m07s · network 0m15s · engineer 1m40s · idle 0m00s · wall 7m57s · on linux-x86_64
