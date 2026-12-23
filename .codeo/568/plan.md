# Issue #568 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/568 |
| Branch | `feat/568-wire-single-engine-host-modes` |
| Updated | 2026-12-23 |

## Where this stands

Round 1. The code, tests and docs in scope are mapped. Nothing is drafted: Q1-Q5 decide the shape of the plan.

## Questions

### Q1 — How does a user pick the engine that `codeo go`, `codeo issue`, `codeo home` and `codeo update` use?

**Why it matters:** an agy session is detected from `ANTIGRAVITY_*`, but nothing sets the mode for a host shell or a container start script, so everything there reads as `claude` today. The answer decides the new CLI surface and what gets passed into containers (as `CODEO_HOST_MODE`).
**Options:**
- **(a) A saved per-user choice** (recommended): `codeo engine [claude|agy]`, stored like `codeo default [container|sandbox]`, with a `--engine` flag on `go`, `issue` and `home` for one run. Unset means detect: the one CLI present on this machine, and `claude` when both are.
- **(b) A project setting** in `.codeo/config.json`: everyone on a project uses the same engine.
- **(c) `--engine` / `CODEO_HOST_MODE` per run only**, nothing saved.

**Answer:**

### Q2 — Should `codeo go <N>` in agy mode run `/codeo:init` unattended, and with what permissions?

**Why it matters:** `go` runs `claude -p` with an explicit tool allow-list and reads Claude's result JSON. agy 1.6.2 has no equivalent allow-list flag, and the settings `devcontainer-start.sh` seeds make `git push` and `gh` ask first, which an unattended run cannot answer. agy is signed in in this container, so whichever you pick can be tried for real.
**Options:**
- **(a) Unattended, with per-run settings** (recommended): `agy --print` with `--mode accept-edits` and a `--settings` object that allows just what init needs. Whether `--settings` can override a saved `ask` rule is not verified; the plan's first task proves it, and if it cannot, the plan comes back to you.
- **(b) Unattended, with `--dangerously-skip-permissions`** inside the dev container only. Simplest and certain to run, but any command the model chooses runs without a prompt, next to your GitHub token.
- **(c) No unattended init in agy mode:** `go` prepares the branch container and tells you to start `agy` and run `/codeo:init` yourself.

**Answer:**

### Q3 — In containers, what happens when two projects pin different codeo versions under agy?

**Why it matters:** agy installs plugins under `~/.gemini`, which is one volume shared by all of your containers, so there is only one installed codeo for agy. Claude's plugins are pinned per project. agy cannot install by tag, so the plan clones the pinned tag and installs that folder either way.
**Options:**
- **(a) Each container start installs its project's pin** (recommended): the last container started wins, and `doctor` already reports a version that differs from the pin.
- **(b) Never downgrade:** the newest version wins.
- **(c) Keep agy's plugin folder per project** with a separate volume: true pinning, but a change to `devcontainer.json` and the container script, and existing containers need a rebuild.

**Answer:**

### Q4 — With no `--engine` flag on a machine that has both `claude` and `agy`, which should `install.sh` and `codeo update` install for?

**Why it matters:** decides whether an existing user who has `agy` only as a second reviewer suddenly gets codeo installed into it. With only one CLI present, that one is used; that part is not in question.
**Options:**
- **(a) Whichever already has codeo installed, else Claude** (recommended): today's behaviour is unchanged, and `codeo update` keeps both current if you installed both.
- **(b) Both.**

**Answer:**

### Q5 — Is agy mode for `--sandbox` out of scope?

**Why it matters:** the sandbox is built on a Claude-only image (`codeo-sandbox.sh` accepts only `sbx/claude`). Supporting agy there means a new image and sign-in path; the issue asks for devcontainers.
**Options:**
- **(a) Out of scope** (recommended): `--sandbox` with agy refuses with one line saying to use `--container`, and the docs say so.
- **(b) In scope:** add an agy sandbox to this plan.

**Answer:**

## Notes

- Overlap: #566 is the only other workflow in flight (at init, no footprint, no changed files), so there is nothing to compare yet.
- Findings the plan must handle regardless of the answers:
  - `.devcontainer/scripts/codeo-root.sh` finds the plugin only in Claude's `installed_plugins.json`; `go`, the start script and locks all use it.
  - `plugins.sh` calls `claude` unguarded; the start script's sign-in TODOs and folder trust are Claude-only.
  - `install.sh` skips plugins entirely when `claude` is absent, and `--plugin-only` fails.
  - `docs/setting-up.md:187` wrongly says `~/.gemini` is not on a volume.
- My calls unless you say otherwise: the version pin keeps being read from the project's `.claude/settings.json` in both modes; both CLIs stay baked into the dev container image; an existing seeded agy settings file is not rewritten.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-23 — Q1-Q5 raised · cost: codeo 1.7.0 · 3m · fable-5-2 84k in + 668k cached / 5k out · sonnet-5-6 372k in + 2.5M cached / 27k out · time:  · time: model 3m21s · tools 0m07s · network 0m01s · engineer 0m00s · idle 0m00s · wall 3m29s · on linux-x86_64
