# Issue #763 — Init

| Field | Value |
|---|---|
| Issue | #763 |
| Branch | `fix/763-fix-install-single-engine-agy` |
| Owner | kbajpai |
| Step | init |
| Status | complete |

## Where this stands

Branch `fix/763-fix-install-single-engine-agy` cut off `main` at `37f51c99ef07c03bdc9fb66ffbbc1b293e242a1e` and claimed on origin.

## Questions

None.

## Outcome

**Restatement:** Single-engine `agy` plugin installs in `install.sh` run `clone_and_install_agy_superpowers` / `clone_and_install_agy` inside subshells while `install_plugins` has a parent spinner active, causing `run_step` and `say` to spawn orphaned spinners (and interleave output) that outlive `install.sh` and leave the cursor hidden. Converting those helpers to regular functions with explicit + trap `rm -rf` cleanup and guarding `say`/`run_step`/`inst_spin_start` against non-owning subshells fixes both the leak and TTY rendering while keeping Bash 3.2 portability.

**Acceptance criteria (verbatim from #763):**
- [ ] Running `install.sh --plugin-only --engine agy` on an interactive TTY (installing `codeo`, `superpowers`, or both) leaves zero lingering spinner or `sleep` background processes after `install.sh` exits on both success and failure paths.
- [ ] `install.sh --plugin-only --engine agy` on an interactive TTY emits no `Killed` job-control output, prints `agy plugin install` output cleanly without spinner overlap, and restores the terminal cursor.
- [ ] Calling `run_step`, `say`, or `inst_spin_start` inside a subshell in `install.sh` while a parent spinner is active never spawns an orphaned spinner that outlives the subshell or `install.sh`.
- [ ] Automated regression tests cover the single-engine `agy` TTY spinner lifecycle in `install.sh`, and `tests/mac-check.sh` passes.

**Out of scope:**
- The repo-wide `*_spin_stop` subshell-ownership check across `.devcontainer/codeo`, `lib/ui.sh`, `scripts/gate.sh`, `.devcontainer/codeo-pool.sh`, and `.devcontainer/codeo-container.sh` (tracked separately in `#760`).
- Changing `agy plugin install` itself or the dual-engine subshell isolation added in `#626`.

| Field | Value |
|---|---|
| Board | Ready → In progress |

## Log

- 2027-01-02 — initialized: branch fix/763-fix-install-single-engine-agy off main at 37f51c99ef07c03bdc9fb66ffbbc1b293e242a1e · cost: codeo 1.15.0 · 10m · gemini-4-neon-high 71k in + 824k cached / 6k out ·  · time: model 1m00s · tools 0m13s · network 0m28s · engineer 0m00s · idle 8m45s · wall 10m26s · on unrecorded
