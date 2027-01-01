# Draft — install-agy-orphaned-spinner — issue

| | |
|---|---|
| Draft | `new-install-agy-orphaned-spinner.kbajpai` |
| Updated | 2027-01-01 |

## Where this stands

Phase 1 root-cause investigation and duplicate check complete. Open issue `#760` already covers subshells inheriting a spinner PID and SIGKILLing the parent's spinner, while the orphaned-spinner leak in `install.sh`'s single-engine `agy` subshells (`clone_and_install_agy` / `clone_and_install_agy_superpowers` calling `run_step` → `inst_spin_start`) is distinct and uncovered. The engineer directed proceeding with our recommended picks; the full draft is ready at the Step 6 review gate awaiting explicit approval before creating the GitHub issue.

## Questions

### Q1 — File a separate issue for the `install.sh` orphaned-spinner leak, or fold it into `#760`?

**Why it matters:** `#760` already tracks the `Killed` diagnostic from subshells SIGKILLing a parent's spinner, whereas the orphaned spinner that survives `install.sh` exit is a separate failure mode in `install.sh`'s `agy` subshells calling `run_step` → `inst_spin_start`.
**Options:** File a new issue cross-referencing `#760` · Fold into `#760` instead of filing a new issue.

**Answer:**
Engineer directed "Go with your picks" — filing a separate issue for the `install.sh` orphaned-spinner leak, cross-referencing `#760`.

### Q2 — Should the issue scope stay on `install.sh` or also include repo-wide `*_spin_start` subshell guards?

**Why it matters:** Keeping scope on `install.sh` (the `clone_and_install_agy*` subshells, `run_step`, `say`, and `inst_spin_start`) avoids colliding with `#760`'s cross-file `*_spin_stop` footprint while fully fixing the observed leak.
**Options:** Scope to `install.sh` (cross-referencing `#760`) · Expand to all spinner helpers repo-wide.

**Answer:**
Engineer directed "Go with your picks" — scoped to `install.sh`, cross-referencing `#760` for the repo-wide `*_spin_stop` ownership check.

## Notes

### Draft (Step 6 review gate)

- **Title:** `fix(install): single-engine agy install leaks an orphaned spinner after install.sh exits`
- **Issue Type:** _(none — user-owned repository; `github.sh issue-types` returned empty)_
- **Labels:** `bug`, `agy`
- **Priority:** `priority: medium` — _Rubric: "worth doing; there is a workaround, or the effect is limited, and the default when neither `blocker`, `high` nor `low` fits." (The install succeeds; the leaked spinner can be killed manually or suppressed with `CODEO_PROGRESS=0`, and affects single-engine `--engine agy` on an interactive TTY.)_

#### Body

### Description

When running `bash install.sh --plugin-only --version v1.15.0 --engine agy` on an interactive TTY (Ubuntu Linux / WSL, Bash 5.3.9), `install.sh` installs the plugin cleanly and prints `Done in 7s`, but leaves an orphaned spinner background process running indefinitely that keeps overwriting the terminal after `install.sh` has exited (observed still ticking at `3m 31s`), alongside a `Killed` job-control dump on line 426:

```text
  [ok]    codeo
          ✔ skills      : 13 installed (cleanup, close, docs, doctor, implement, init, issue, meta, plan, qc, release, setup, triage)
          ✔ hooks       : 1 installed (codeo)
          Installed to /home/kbajpai/.gemini/config/plugins/codeo
  ◰ [2/2] plugins  installing plugins... (4s)/home/kbajpai/codeo-home/install.sh: line 426:   528 Killed                     ( sp=""; ... ) < /dev/null
install: codeo v1.15.0 installed (agy)
  ✓ [2/2] plugins  installed (4s)
install: done - codeo v1.15.0 in agy
install: restart any agy sessions already open to load the plugins
Done in 7s · Next: run /codeo:doctor in a project checkout
  ◳ [2/2] plugins  installing plugins... (3m 31s)
```

**Steps to reproduce:**
1. On an interactive TTY with `agy` installed and `codeo` (or `superpowers`) not yet installed in `~/.gemini/config/plugins/`, run `bash install.sh --plugin-only --version v1.15.0 --engine agy` (with default `CODEO_PROGRESS` unset, i.e., animated TTY progress enabled).
2. Observe step `[2/2] plugins`: `install_plugins` starts the step spinner in the parent shell (`inst_spin_pid`), then calls `ensure_agy_superpowers` / `ensure_agy_codeo`, which call the subshell functions `clone_and_install_agy_superpowers() ( ... )` / `clone_and_install_agy() ( ... )`.
3. Inside the subshell, `run_step` runs `agy plugin install`, sees non-empty command output and inherited non-empty `inst_spin_pid`, calls `inst_spin_stop` (killing the parent's spinner), prints the output, and calls `inst_spin_start` inside the subshell.
4. When the subshell exits (its `EXIT` trap only removes `$tmp`), its new `inst_spin_pid` is discarded while the parent still holds the dead spinner PID.

**Observed:**
- The parent's spinner is killed from inside the subshell, emitting the `install.sh: line 426: <pid> Killed ...` job-control dump.
- A second spinner started by `run_step` inside the subshell survives the subshell's exit and continues running as an orphan after `install.sh` finishes, continuously printing `◳ [2/2] plugins  installing plugins... (<elapsed>)` to the terminal until manually killed (and leaving the cursor hidden).

**Expected:**
- `install.sh` settles `[2/2] plugins` cleanly on a TTY with no `Killed` output and no background spinner process left alive after `install.sh` exits (whether `install.sh` succeeds or fails).
- `agy plugin install` output prints cleanly without racing against or interleaving with an active spinner, and the terminal cursor is restored.

### Motivation / Context

Issue `#760` already tracks the general subshell-ownership bug where a subshell inherits a parent spinner PID and sends `SIGKILL` to it (producing the `line 426: <pid> Killed` notice). However, even once `inst_spin_stop` refuses to kill a parent-owned spinner under `#760`, `run_step` (and `say`) in `install.sh` still check `[[ -n "$inst_spin_pid" ]]` inside `clone_and_install_agy` / `clone_and_install_agy_superpowers` subshells and call `inst_spin_start`, which would still spawn an orphaned spinner that outlives `install.sh` and still print `agy plugin install` output on top of the parent's active spinner.

### Key Requirements

- Single-engine `agy` plugin installs (`clone_and_install_agy`, `clone_and_install_agy_superpowers`) on an interactive TTY must never leave an orphaned spinner process running after `install.sh` exits (on either success or error exit).
- `run_step`, `say`, and `inst_spin_start` in `install.sh` must not spawn a resumed spinner owned by a short-lived subshell whose PID is lost on subshell exit.
- Output from `agy plugin install` (and `say` lines during plugin installation) must render cleanly on a TTY without interleaving with an active spinner and with the terminal cursor restored on exit.
- Preserve Bash 3.2 / macOS portability of `install.sh` (`tests/mac-check.sh`).

### Acceptance Criteria

- [ ] Running `install.sh --plugin-only --engine agy` on an interactive TTY (installing `codeo`, `superpowers`, or both) leaves zero lingering spinner or `sleep` background processes after `install.sh` exits on both success and failure paths.
- [ ] `install.sh --plugin-only --engine agy` on an interactive TTY emits no `Killed` job-control output, prints `agy plugin install` output cleanly without spinner overlap, and restores the terminal cursor.
- [ ] Calling `run_step`, `say`, or `inst_spin_start` inside a subshell in `install.sh` while a parent spinner is active never spawns an orphaned spinner that outlives the subshell or `install.sh`.
- [ ] Automated regression tests cover the single-engine `agy` TTY spinner lifecycle in `install.sh`, and `tests/mac-check.sh` passes.

### Out of Scope

- The repo-wide `*_spin_stop` subshell-ownership check across `.devcontainer/codeo`, `lib/ui.sh`, `scripts/gate.sh`, `.devcontainer/codeo-pool.sh`, and `.devcontainer/codeo-container.sh` (tracked separately in `#760`).
- Changing `agy plugin install` itself or the dual-engine subshell isolation added in `#626`.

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

- `install.sh`: `say` (lines 338–349), `inst_spin_stop` / `inst_spin_start` (lines 420–504), `run_step` (lines 1274–1297), `clone_and_install_agy_superpowers` (lines 1560–1573), `clone_and_install_agy` (lines 1588–1602), `install_plugins` (lines 1628–1681)
- Related issues: `#760` (subshells inheriting spinner PID and SIGKILLing parent spinner), `#746`, `#733`, `#626`

## Outcome

_Pending — awaiting review gate approval._

## Log

- 2027-01-01 — Draft prepared for review gate · cost: codeo 1.15.0 · 2m · gemini-4-neon-high 43k in + 1.3M cached / 8k out
