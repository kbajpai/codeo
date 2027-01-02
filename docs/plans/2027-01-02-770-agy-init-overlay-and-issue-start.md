> **REQUIRED SUB-SKILL:** Use `superpowers:subagent-driven-development` (or `superpowers:executing-plans`) to execute this plan task-by-task.

# Issue #770 — Engine-Aware `init` Overlay and Dual-Engine `issue-start.md`

## Goal

Update `lib/issue-start.md` to name both `claude` and `agy` and explicitly mark the `--sandbox` path as Claude-only (`agy` uses `--container`), and update `templates/containers/.codeo/overlays/init.md` (synced to `.codeo/overlays/init.md`) so `/codeo:init` tailors its hand-off output to the active engine (`agy` vs `claude`).

## Architecture

```mermaid
flowchart LR
    A["lib/issue-start.md"] --> B["scripts/issue-start.sh (GitHub issues)"]
    B --> C["Dual-engine Paths 1 & 3 (claude or agy) + Claude-only Path 5 (--sandbox)"]
    D["templates/containers/.codeo/overlays/init.md"] -->|rendered sync| E[".codeo/overlays/init.md"]
    E --> F["/codeo:init hand-off"]
    F -->|claude mode| G["VS Code + --container + --sandbox; claude auth login / start claude"]
    F -->|agy mode| H["VS Code + --container (omit --sandbox); start agy & sign in"]
```

1. **`lib/issue-start.md`:** Name both `claude` and `agy` in Path 1 and Path 3 (preserving the `no host \`claude\`` phrasing checked by `tests/readme.test.sh` via ``no host `claude` or `agy` ``) and explicitly note in Path 5 that Docker Sandboxes (`--sandbox`) is Claude-only (`agy` uses `--container`).
2. **`templates/containers/.codeo/overlays/init.md` and `.codeo/overlays/init.md`:** Update the `exit 0` sign-in step, the manual-routes preamble, the CLI launch step, and the Docker Sandboxes bullet so `/codeo:init` tailors output to the active engine: in `agy` mode it omits the `--sandbox` route and names `agy` for sign-in/launch; in `claude` mode it preserves `--container`, VS Code, `--sandbox`, and `claude` sign-in/launch instructions verbatim.
3. **Sync and tests:** Sync `.codeo/overlays/init.md` from `templates/containers/.codeo/overlays/init.md`, run `scripts/containers.sh --check`, add assertions in `tests/issue-start.test.sh` and `tests/init-overlay.test.sh`, and write `changelog.d/770.md`.

## Tech Stack

- Markdown templates (`lib/issue-start.md`, `templates/containers/.codeo/overlays/init.md`, `.codeo/overlays/init.md`)
- Plain Bash tests (`tests/issue-start.test.sh`, `tests/init-overlay.test.sh`, `tests/sandbox.test.sh`, `tests/readme.test.sh`, `tests/containers.test.sh`, `tests/template-manifest.test.sh`)

## Global Constraints

- Plain bash only; no Python in committed files.
- Keep all existing `claude`-mode needles checked by `tests/init-overlay.test.sh`, `tests/sandbox.test.sh`, `tests/containers.test.sh`, and `tests/readme.test.sh`.
- `scripts/containers.sh --check` must pass with zero drift.
- No standalone documentation pages under `docs/` move (`lib/issue-start.md`, `templates/containers/.codeo/overlays/init.md`, `.codeo/overlays/init.md`, and `changelog.d/770.md` are updated).

## File Structure

- `lib/issue-start.md` — dual-engine wording and Claude-only `--sandbox` note.
- `templates/containers/.codeo/overlays/init.md` — engine-aware `/codeo:init` hand-off template.
- `.codeo/overlays/init.md` — synced repo copy rendered from `templates/containers/.codeo/overlays/init.md`.
- `tests/issue-start.test.sh` — assertions verifying dual-engine wording and Claude-only `--sandbox` note in `lib/issue-start.md`.
- `tests/init-overlay.test.sh` — assertions verifying engine-aware `agy` and `claude` guidance in both init overlay copies.
- `changelog.d/770.md` — single-line changelog entry.

## Tasks

- [ ] **Task 1 — Update `lib/issue-start.md`, `templates/containers/.codeo/overlays/init.md`, and `.codeo/overlays/init.md`**
  - Edit `lib/issue-start.md` Paths 1, 3, and 5 for `claude`/`agy` and Claude-only `--sandbox` (`agy` uses `--container`).
  - Edit `templates/containers/.codeo/overlays/init.md` for engine-aware hand-off (`agy` omits `--sandbox` and uses `agy` sign-in/launch; `claude` keeps all three routes and `claude` instructions).
  - Render `templates/containers/.codeo/overlays/init.md` into `.codeo/overlays/init.md` and verify `bash scripts/containers.sh --check`.
  - Proof of done: `bash scripts/containers.sh --check && bash tests/containers.test.sh && bash tests/template-manifest.test.sh` exits 0.

- [ ] **Task 2 — Update tests and add changelog entry**
  - Add assertions to `tests/issue-start.test.sh` and `tests/init-overlay.test.sh`.
  - Write `changelog.d/770.md`.
  - Proof of done: `bash tests/issue-start.test.sh && bash tests/init-overlay.test.sh && bash tests/readme.test.sh && bash tests/sandbox.test.sh && bash tests/containers.test.sh && bash tests/template-manifest.test.sh && bash tests/changelog.test.sh && bash tools/shellcheck.sh` all exit 0.
