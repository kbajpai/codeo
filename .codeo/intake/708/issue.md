# Issue #708 — issue

| | |
|---|---|
| Draft | `new-gate-container-tests-run.kbajpai` |
| Updated | 2026-12-28 |

## Where this stands

Filed as #708. No question is open.

## Questions

### Q1 — Include the second `meta.test.sh` case?

`image_freshness_formats_status_and_shortens_sha` inherits `CODEO_IMAGE_*` and fails in a dev container that sets them. It is not one of the gate failures reported.
Recommendation: include it; same file, same kind of fault.

**Answer:** Yes, keep it (2026-12-28). Draft approved as shown: labels bug and priority: high, into the Backlog.

## Notes

- Reproduced on `main` at `88e55c49`: the four files exit 1 with a dead proxy and 0 without; `meta.test.sh` exits 1 with an empty `CLAUDE_CONFIG_DIR`, 0 with a populated one once `CODEO_IMAGE_*` are unset.
- Not run here: the gate's real `docker run` (result taken from #704's dossier).
- Priority high was suggested by the engineer.

## Draft

**Title:** fix(tests): make tests/run.sh pass in the gate's container runner, without network or caller environment
**Labels:** bug, priority: high

### Description

`bash tests/run.sh` fails when `codeo gate` runs it with `"runner": "container"`, whatever the pull request contains. The gate's checkout is not the cause: #704 fixes that, and these failures remain. Five test files depend on something the container does not have.

**1. Four files download codeo's host scripts from GitHub.** The gate starts a container suite with `--network=none`. These tests run the real `codeo` command with a `CODEO_HOME` that lacks some of its helper scripts, so `ensure_home` (`.devcontainer/codeo`) downloads the missing ones from this repository's `main` branch.

| Test file | Failing cases without a network |
|---|---|
| `tests/container-runtime.test.sh` | `t_codeo_cli_allow_privileged_forwarding_and_sandbox_refusal` |
| `tests/pool-scheduling.test.sh` | `t_codeo_issue_auto_dispatches_when_controller_marked_fallback`, `t_codeo_issue_and_serve_hosts_agree_on_controller_role` |
| `tests/ui.test.sh` | `t_codeo_serve_live_progress_and_stdout_exit` |
| `tests/worktree-pool.test.sh` | `t_pool_issue_start_forwards_all_four_flags_and_handles_older_host` |

The usual message is `codeo: could not download https://raw.githubusercontent.com/kbajpai/codeo/main/.sbx/codeo-sandbox.sh`. The `ui` case hides it, and its `CODEO_HOME` lacks other helper scripts too, not only `codeo-sandbox.sh`.

**2. `tests/meta.test.sh` reads the caller's environment.** The case `verbose_and_full_show_developer_details_without_secrets` sets `HOME` to a prepared directory but leaves `CLAUDE_CONFIG_DIR` alone. `scripts/meta.sh` prefers `CLAUDE_CONFIG_DIR`, which the dev container image sets. In a fresh container that directory is empty, so the row says `claude: not configured` and the test expects `claude: configured`.

A second case in that file, `image_freshness_formats_status_and_shortens_sha`, has the same kind of fault. It expects no image record but inherits `CODEO_IMAGE_DOCKERFILE_SHA256` and `CODEO_IMAGE_REF`. It did not fail in the gate's container; it fails in a dev container that has those variables set.

**Steps to reproduce** (without Docker, on `main` at `88e55c49`):

| Command | Observed | Expected |
|---|---|---|
| Each of the four files above, with `https_proxy=http://127.0.0.1:9` | exit 1 | exit 0, as with a network |
| `env -u CODEO_IMAGE_DOCKERFILE_SHA256 -u CODEO_IMAGE_REF CLAUDE_CONFIG_DIR=<empty directory> bash tests/meta.test.sh` | exit 1, `claude: not configured` | exit 0 |
| `bash tests/meta.test.sh` in a dev container that sets the two `CODEO_IMAGE_*` variables | exit 1, `unverifiable mark missing` | exit 0 |

The failures under the gate's real `docker run` flags were seen on a gatekeeper during #704.

### Motivation / Context

- #701 moves this repository's Linux suites to the container runner. Its `tests` suite cannot pass until this is fixed.
- #704's criterion that `tests/run.sh` passes under the gate's `docker run` flags moved to this issue.
- With a network, these tests fetch the helper scripts from `main`, not from the change under test, and fail when GitHub is unreachable. `pool-scheduling` and `ui` failed that way once during #704.

### Key Requirements

- `tests/run.sh` needs no network access.
- Where a test needs codeo's helper scripts, it uses the ones in the checkout under test, or stubs.
- The two `meta.test.sh` cases give the same result whatever `CLAUDE_CONFIG_DIR` and `CODEO_IMAGE_*` hold in the caller's environment.
- The affected cases still check what they check today; none is skipped when there is no network.
- The container runner keeps `--network=none`, and `codeo` still downloads a missing helper script for a user.

### Acceptance Criteria

- [ ] With the gate's `docker run` flags, `tests/run.sh` passes in a checkout prepared by the gate: `bash tests/gate-container-real.sh` on a gatekeeper prints `PASS tests`.
- [ ] The four files in the first table pass with outbound network access blocked.
- [ ] `tests/meta.test.sh` passes with `CLAUDE_CONFIG_DIR` unset, set to an empty directory and set to a populated one.
- [ ] `tests/meta.test.sh` passes with `CODEO_IMAGE_DOCKERFILE_SHA256` and `CODEO_IMAGE_REF` set in the caller's environment.
- [ ] No test case is removed or skipped to meet these criteria.

### Out of Scope

- The checkout a container suite gets: #704.
- Changing `runner` for this repository's suites: #701.
- The container runner's network rules, and how `codeo` installs or downloads its helper scripts.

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

- `.devcontainer/codeo`: `ensure_home`, `home_fetch`
- `scripts/meta.sh`: `live_auth_wiring`
- `scripts/gate.sh`: `gate_run_container_suite` (`--network=none`)
- `tests/gate-container-real.sh` is on #704's branch, `fix/704-fix-gate-give-local-container`, and reaches `main` with #704.
- Surfaced in #704: `.codeo/704/implement.md`, `## Notes`, on that branch
- Blocks #701. Related: #704
