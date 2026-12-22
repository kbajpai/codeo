# Issue #556 — issue

| | |
|---|---|
| Owner | kbajpai |
| Updated | 2026-12-22 |

## Where this stands

The engineer supplied a complete brief. Checked against `origin/main`: `go_start_container` is lines 4355–4407, `codeo go` has seven numbered steps, `-v` is `--version` (line 484), `codeo list --verbose` exists (2644), `CODEO_VERBOSE` does not exist yet, and the fallback and `TODO` lines come from `home-launch.sh`, `codeo-pool.sh`, `devcontainer-start.sh` and `scripts/lock.sh`. No open duplicate: #523, the nearest match, is closed. The draft is at the review gate.

## Questions

_None open._

## Draft

**Title:** Keep codeo progress output quiet on success (hide noisy Docker/plumbing logs unless failed or --verbose)
**Issue Type:** none (user-owned repository)
**Labels:** `enhancement`, `priority: medium`
**Priority:** medium. There is a workaround (scroll back past the noise; nothing breaks), and the effect is readability only.

### Description

With live step-by-step progress in place (#523), steps `[1/7]` through `[6/7]` of `codeo go <N>` render as six crisp lines. `[7/7] container` then dumps 60+ lines to stderr: raw Docker BuildKit logs (`#6 CACHED`…`#12 CACHED`, image digests, `docker-desktop://` links), raw 64-character container IDs, and expected fallback plumbing (`home-launch: no host service configured` from `.devcontainer/scripts/home-launch.sh`, `no pool host holds #<N>` from `codeo-pool.sh`).

That wall of noise buries the lines that need action, which come at the end (for example `devcontainer-start: TODO — Claude Code is not logged in: run claude auth login`). The same Docker build and start output appears in `codeo issue <N>` and `codeo home`.

### Motivation / Context

Now that `codeo` commands show live step progress with elapsed-time spinners, streaming every cached Docker layer and every internal fallback line by default makes a healthy run harder to read and helps nobody. Capturing noisy non-interactive child output to a log file gives a clean default without hiding errors or losing debuggability, as long as the spinner stays alive, actionable `TODO` and warning lines still show on success, the full error output shows on failure, and `--verbose` brings back the raw logs on request.

### Key Requirements

1. **Compact default output on success** (`codeo go`, `codeo issue`, `codeo home`, and the other container and sandbox start paths):
   - Verbose non-interactive child output (`home-launch.sh start`, `docker build`, `docker run`, `git clone`, `plugins.sh`, `lock.sh`, `devcontainer-start.sh`, and the expected `home-launch: no host service configured` / `no pool host holds` fallback notes) goes to a temporary log file instead of raw to stderr.
   - Live progress stays active while output is captured (spinner and elapsed time, plus sub-phase updates such as building image, cloning or starting container where practical), so a 1–3 minute cold Docker build never looks hung.
   - stdout contracts stay exactly as they are (for example `codeo go`'s three lines `container:`, `branch:` and `host:`).

2. **Errors and actionable notices are never hidden:**
   - **On failure (non-zero exit):** the captured error output, or its relevant tail plus the path of the kept log file when it is large, goes to stderr before the non-zero exit, so every failure stays diagnosable on the spot.
   - **On success:** actionable notices still show beneath the completed step line: `devcontainer-start: TODO — …` (with its ordered follow-up lines), `lock: TODO — …` (`scripts/lock.sh`), and genuine warnings such as permission-denial notes.

3. **Raw output on request (`--verbose` / `CODEO_VERBOSE=1`):**
   - `codeo go`, `codeo issue` and `codeo home` accept `--verbose`, matching `codeo list --verbose` (not `-v`, which is already `--version`). `CODEO_VERBOSE=1` does the same and is inherited by sub-invocations such as `codeo go` → `codeo issue`. Either one streams the raw Docker and helper output live, as today.
   - Interactive commands (`codeo shell`, interactive login prompts) are never captured or buffered.

4. **Templates, completions, docs and tests:**
   - `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-container.sh` (if sub-phase markers or quiet flags belong there), `.devcontainer/codeo.1`, the shell completions, `.devcontainer/README.md`, `docs/quickstart.md` and `docs/troubleshooting.md` describe the new behaviour. The managed templates are re-embedded, re-stamped and re-rendered (`tools/man-embed.sh`, `scripts/containers.sh --stamp --force --check`).
   - Tests cover compact success output, `TODO` lines on success, error output on failure, `--verbose` / `CODEO_VERBOSE=1` streaming, and the unchanged stdout contracts.

### Acceptance Criteria

- [ ] A successful `codeo go <N>` prints only the compact `[1/7]`–`[7/7]` progress lines, any actionable `TODO` or warning lines, and the 3-line stdout response. stderr carries no raw Docker BuildKit layers, no container ID and no expected fallback plumbing lines.
- [ ] When `devcontainer-start.sh` or `lock.sh` prints `TODO` lines during a successful start, those lines appear on stderr without `--verbose`.
- [ ] When the container build, clone or start fails, the captured error output from Docker or the helpers appears on stderr (never swallowed), and the non-zero exit code is unchanged.
- [ ] `codeo go <N> --verbose`, `codeo issue <N> --verbose`, `codeo home --verbose` and `CODEO_VERBOSE=1` stream the raw build and start output live, as before.
- [ ] During a slow uncached build without `--verbose`, the progress line keeps showing live activity and elapsed time (no silent hang), and the TTY versus non-TTY, `NO_COLOR` and `SIGINT` cleanup rules from #523 still hold.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh` and `bash tests/run.sh` pass.

### Out of Scope

- Changing `codeo` stdout contracts or exit codes.
- Capturing or wrapping interactive commands (`codeo shell`, `codeo open`).
- Changing `codeo update`'s apt-style output or `codeo list`'s columns.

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

- `templates/containers/.devcontainer/codeo`: `go_start_container` (lines 4355–4407), `cmd_go` (4416), `cmd_issue` (2313), `cmd_home` (2092), the #523 progress helpers `prog_step_start` / `prog_step_done` / `prog_step_fail` (lines 312–340), `codeo list --verbose` (2644), `codeo --version | -v` (484)
- `templates/containers/.devcontainer/codeo-container.sh`, `templates/containers/.devcontainer/codeo-pool.sh:659`, `.devcontainer/scripts/home-launch.sh:136`, `.devcontainer/scripts/devcontainer-start.sh`, `scripts/lock.sh:531`
- Related: #523, #440

## Notes

- The 60+ line observation is the engineer's, from a live run; it was not reproduced here.

## Outcome

Filed as #556 (labels enhancement, priority: medium; no Issue Type: user-owned repository). Draft approved by the engineer at the review gate.

## Log
- 2026-12-22 — filed #556 · cost: codeo 1.6.0 · 2m · opus-5-5 25k in + 971k cached / 6k out · sonnet-5-5 106k in + 23k cached / 823 out
