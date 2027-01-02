# Issue #761 — init

| | |
|---|---|
| Issue | #761 |
| Branch | `fix/761-fix-go-home-pick-misses` |
| Owner | kbajpai |
| Step | init |
| Status | complete |

## Where this stands

Branch `fix/761-fix-go-home-pick-misses` cut off `main` at `5172f696e6fcf751e01258a26bd5bf706a28cab6` and claimed on origin.

## Questions

None.

## Outcome

**Restatement:** `home_pick` in `.devcontainer/codeo` skips caller-owned pre-hash `legacy_owner_slug` home containers (`codeo-<owner>-home`), falling back to a host clone even when the container exists; and `go_start_container` leaves `go_host=local` when its `codeo issue` fallback starts a container or worktree on a remote pool worker. Fixing `home_pick` to recognize caller-owned `legacy_owner_slug` home containers (rejecting other owners) and passing the actual started host back from `cmd_issue` to `go_start_container` aligns `[7/7] container` and stdout `host:` with reality.

**Acceptance criteria (verbatim from #761):**
- [ ] When a caller-owned `codeo-<legacy_owner_slug>-home` container exists (and `CODEO_HOME_CLONE` is unset), `home_pick` selects `hm_mode=container` rather than falling back to a host clone or failing.
- [ ] A `codeo-<legacy_owner_slug>-home` container belonging to a different owner is not selected by `home_pick`.
- [ ] When `codeo go <N> --host <worker>` (or `--caps` / fallback scheduling) takes the `codeo issue` fallback path and starts the container or worktree on `<worker>`, both the `[7/7] container` step line and the stdout `host:` line report `<worker>`, not `local`.
- [ ] When the `codeo issue` fallback path starts locally (or starts a sandbox), both lines continue to report `local`.
- [ ] Automated tests cover both `home_pick` with a legacy owner-slug home container and `codeo go` fallback host reporting when `codeo issue` starts on a remote pool worker.

**Out of scope:**
- Automatically renaming existing `codeo-<owner>-home` containers to the hashed owner-slug format.
- Changing how `codeo-pool.sh` picks or schedules workers.

| Field | Value |
|---|---|
| Board | Ready → In progress |

## Log

- 2027-01-02 — initialized: branch fix/761-fix-go-home-pick-misses off main at 5172f696e6fcf751e01258a26bd5bf706a28cab6 · cost: codeo 1.15.0 · 47m · gemini-4-neon-high 324k in + 15.5M cached / 69k out · gemini-helium-tiered-xhigh 144k in + 2.2M cached / 49k out ·  · time: model 7m36s · tools 6m02s · network 2m26s · engineer 0m00s · idle 31m20s · wall 47m24s · on unrecorded
