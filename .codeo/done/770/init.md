# Issue #770 — init

| | |
|---|---|
| Issue | #770 |
| Branch | `fix/770-fix-agy-make-init-overlay` |
| Owner | kbajpai |
| Step | init |
| Status | complete |

## Where this stands

Branch `fix/770-fix-agy-make-init-overlay` cut off `main` at `19453c5cd8ba725618287a54c95f0bd42efc75fb` and claimed on origin.

## Questions

None.

## Outcome

**Restatement:** `lib/issue-start.md` and `templates/containers/.codeo/overlays/init.md` (synced to `.codeo/overlays/init.md`) still hardcode `claude` and unconditionally recommend `--sandbox`, which `codeo issue` rejects under `agy`. Updating `lib/issue-start.md` to name both `claude` and `agy` and mark Path 5 (`--sandbox`) as Claude-only (`agy` uses `--container`), and making the `init` overlay engine-aware (omitting `--sandbox` and naming `agy` for sign-in/launch in `agy` mode while preserving existing `claude` instructions), removes dead-end `agy` commands while keeping all template and test checks green.

**Acceptance criteria (verbatim from #770):**
- [ ] `lib/issue-start.md` mentions both `claude` and `agy` where an agent CLI is named, and explicitly marks the `--sandbox` path (Path 5) as Claude-only (`agy` uses `--container`).
- [ ] `templates/containers/.codeo/overlays/init.md` and `.codeo/overlays/init.md` instruct `/codeo:init` to tailor its hand-off output to the active engine: in `agy` mode it omits the `--sandbox` route and names `agy` (including sign-in/launch steps), while in `claude` mode it keeps `--sandbox` and `claude` instructions.
- [ ] `scripts/containers.sh --check` passes with zero template drift after syncing `.codeo/overlays/init.md`.
- [ ] Existing and new tests covering `issue-start.sh`, `lib/issue-start.md`, and the `init` overlay pass (`bash tests/run.sh`).

**Out of scope:**
- Adding `agy` support to Docker Sandboxes (`codeo issue --sandbox` / `.sbx/codeo-sandbox.sh`).
- Changing `codeo open` or VS Code `code` CLI detection.
- Retroactively editing already-filed GitHub issues.

| Field | Value |
|---|---|
| Board | Ready → In progress |

## Log

- 2027-01-02 — initialized: branch fix/770-fix-agy-make-init-overlay off main at 19453c5cd8ba725618287a54c95f0bd42efc75fb · cost: codeo 1.15.0 · 86m · gemini-4-neon-high 460k in + 30.8M cached / 104k out · gemini-helium-tiered-xhigh 296k in + 4.9M cached / 81k out ·  · time: model 11m26s · tools 9m28s · network 3m45s · engineer 0m00s · idle 61m29s · wall 86m08s · on unrecorded
