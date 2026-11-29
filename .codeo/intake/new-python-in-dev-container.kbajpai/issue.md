# Issue — issue (draft: Python in the dev container)

## Where this stands

Round 1. Problem confirmed in the code; no duplicate issue found (searched "python", "devcontainer python"). Q1-Q4 open.

## Outcome

_Pending — written at the hand-off._

## Problem statement

The dev container has no Python. When Claude Code wants to make a bulk or scripted change (rewrite many files, transform JSON, compute something) it says "Without Python, I'll use Edit." and falls back to many single Edit calls, which is slower, costs more tokens and is easier to get wrong on large mechanical changes. The image is deliberately minimal: `.devcontainer/Dockerfile` installs git, jq, gh, Claude Code and, in its "Project toolchain" section, only `shellcheck` ("codeo is plain bash"). The shipped template `templates/containers/.devcontainer/Dockerfile` is stack-neutral by design ("no language runtimes", `docs/container-templates.md:111`), and the sbx sandbox (`templates/containers/.sbx/`) is a third image. The question is whether, and where, Python should be added.

## Notes

My recommendation going in: **yes for this repo's own container, no for the shipped template.**
- This repo: python3 costs tens of MB, and it gives Claude a better tool for mechanical work. The risk is that the repo drifts towards Python (helper scripts, tests that need it) when codeo promises to be plain bash. A stated rule that committed code and tests never use Python handles that.
- Template: adding a runtime breaks the "stack-neutral" promise, and every project that adopts codeo would inherit it. A sentence in `docs/container-templates.md` that suggests adding it in the toolchain section is enough.

## Questions

### Q1 — Which containers are in scope?
**Why it matters:** decides which files the issue touches and whether codeo's stack-neutral promise changes.
**Options:** A. this repo's `.devcontainer` only (my recommendation) · B. A + a recommendation in `docs/container-templates.md` · C. the shipped template too · D. also the sbx sandbox image.

**Answer:**

### Q2 — Should "committed code and tests stay plain bash" be a requirement?
**Why it matters:** with Python present, nothing stops a script or test suite from quietly depending on it, which would break in projects whose container has none.
**Options:** yes, as a stated rule (e.g. in CONTRIBUTING.md) · yes, and enforced by a check · no.

**Answer:**

### Q3 — Is image size a constraint?
**Why it matters:** `python3-minimal` is smaller but lacks much of the standard library (json is there; many modules are not); the full `python3` is larger. Whether size matters sets the requirement, not the package.
**Options:** keep it small · full stdlib, size doesn't matter · you pick.

**Answer:**

### Q4 — What does "done" look like?
**Why it matters:** becomes the acceptance criteria.
My default: after a rebuild, `python3 --version` works in the container as `dev`; the `.devcontainer/Dockerfile` change stays inside the project-toolchain section; the plain-bash rule (if Q2 says so) is written down.

**Answer:**

## Log

- 2026-11-29 — Q1-Q4 raised · cost: unavailable
