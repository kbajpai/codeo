### Description

`/codeo:meta` (and `scripts/meta.sh --verbose`) currently has six gaps and misleading outputs on host checkouts and Antigravity (`agy`) sessions — and there is no `codeo meta` host CLI subcommand to inspect live checkout and host context directly from a shell without opening an agent session:

1. **`Auth & SSH` omits `agy` auth presence and active host mode:** `live_auth_wiring` checks `gh`, `claude`, and `SSH agent`, but never reports `agy` config/auth presence, and `### This checkout, now` (and container/sandbox tables) does not show the active host mode (`claude` vs. `agy`).
2. **`Uptime & TZ` omits host uptime on host checkouts:** `live_uptime_tz` skips uptime whenever `noun == checkout`, so host checkouts print `Uptime & TZ | TZ EST` with no uptime even though host uptime is available offline via `/proc/uptime` (Linux) or `sysctl -n kern.boottime` (macOS).
3. **Host `codeo` CLI version is omitted from `Core CLIs` and `live_codeo` ignores root `plugin.json`:** `live_core_clis` lists `claude`, `agy`, `gh`, `git`, `jq`, and `bash`, omitting the `codeo` host CLI (`codeo --version`), while `live_codeo` reads only `$plugin_root/.claude-plugin/plugin.json` without falling back to `$plugin_root/plugin.json` (used by native `agy` plugin layouts).
4. **`Git identity` hardcodes `(GPG sign on)` for SSH commit signing:** `live_git_identity` appends `(GPG sign on)` whenever `commit.gpgsign=true`, even when `gpg.format=ssh` (SSH signing).
5. **Host-checkout `No host record:` banner collides with `skills/meta/SKILL.md` closing-block rules:** On a healthy host checkout, `render_host_checkout` prints `No host record: ... run codeo issue <N> --sandbox on the host to write its record.`, which reads like an error on a normal host checkout and conflicts with `skills/meta/SKILL.md`'s rule (*"if `No host record:` named a recovery command, make that rebuild or recovery command the goal and step 1"*).
6. **Agent terminal sandbox masking is unreported:** When `meta.sh` runs inside an agent's restricted terminal sandbox (such as Antigravity's default terminal sandbox where host files, Docker socket, and network interfaces are hidden), it reports `Host name | sandbox`, `gh: not configured`, `Engine | unknown: docker printed nothing`, and `LAN IP | unknown: ip printed nothing usable` without indicating that readings may be masked by a terminal sandbox.
7. **No `codeo meta` subcommand on the host CLI:** Unlike `codeo gate` and `codeo release`, the `codeo` host command (`.devcontainer/codeo`) does not expose a `codeo meta` subcommand, so engineers cannot quickly run `codeo meta --verbose` directly in a terminal (outside an agent session or sandbox).

### Motivation / Context

`/codeo:meta` is the fast, read-only diagnostic engineers use to orient themselves across host checkouts, dev containers, sandboxes, and engines (`claude` and `agy`). Making its output accurate for `agy` users, host checkouts, SSH commit signing, and sandboxed shells removes false alarms and eliminates guesswork without adding network calls or slowing down `meta.sh`. Adding `codeo meta` to the host CLI (following `codeo gate` / `codeo release`) lets engineers run the same report straight from their terminal.

### Key Requirements

- **Engine and `agy` auth visibility:** Report `agy` config/auth presence alongside `gh`, `claude`, and `SSH agent` in `Auth & SSH` (presence-only, never reading or printing secrets or making network calls), and surface the active host mode (`claude` vs. `agy`) in the live table.
- **Host uptime in `Uptime & TZ`:** Report host uptime alongside timezone on host checkouts (using local OS interfaces such as `/proc/uptime` on Linux and `sysctl -n kern.boottime` on macOS/BSD), remaining purely offline and gracefully falling back to timezone-only if unavailable.
- **`codeo` CLI version and `plugin.json` fallback:** Include the `codeo` host CLI version in `Core CLIs` when `codeo` is on `PATH`, and allow `live_codeo` to fall back to `$plugin_root/plugin.json` when `.claude-plugin/plugin.json` is absent.
- **Accurate commit-signing label in `Git identity`:** When `commit.gpgsign=true`, inspect `gpg.format` so SSH signing displays `(SSH sign on)` (or matching format) instead of hardcoding `(GPG sign on)`.
- **Unambiguous host-checkout banner and `SKILL.md` closing-block rule:** Separate a healthy host-checkout informational note from missing-record recovery warnings in `scripts/meta.sh` and clarify `skills/meta/SKILL.md` so a normal host checkout unambiguously closes with `Next goal: nothing further`, while a missing container/sandbox host record still flags its recovery command as step 1.
- **Agent terminal sandbox awareness:** Detect or note when `meta.sh` is running inside a restricted agent terminal sandbox (and/or document in `skills/meta/SKILL.md` how to distinguish sandbox-masked host readings from actual unconfigured host state), while keeping `meta.sh` strictly read-only, offline, and never printing secrets.
- **`codeo meta` host CLI subcommand:** Add a `codeo meta` subcommand to the `codeo` host command (`templates/containers/.devcontainer/codeo`, synced to `.devcontainer/codeo`) following the `cmd_gate` / `cmd_release` pattern: support `-p <project>` (while still working outside any project checkout when no `-p` is given, matching `meta.sh`'s "from anywhere" contract), locate the installed plugin's `scripts/meta.sh` (exiting 4 with an actionable error if not found), pass through arguments (`--verbose`, `--full`, `-h`/`--help`, optional record path) and exit status unchanged, and update `codeo help`, shell completions, and the embedded `codeo.1` man page.
- **Keep existing invariants:** Preserve read-only/offline execution, no eval/source of records or config, `CODEO_NOW` testability, and full test/doc/template coverage (`tests/meta*.test.sh`, `scripts/containers.sh --check`, `tests/man-embed.test.sh`, `skills/meta/SKILL.md`, and docs referencing `/codeo:meta`).

### Acceptance Criteria

- [ ] Under `--verbose`, `Auth & SSH` reports `agy` config/auth presence (presence-only, offline) alongside `gh`, `claude`, and `SSH agent`, and the live table identifies the active host mode (`claude` or `agy`).
- [ ] On a host checkout (Linux and macOS/BSD), `--verbose` includes host uptime in `Uptime & TZ` (e.g., `up <duration> · TZ <tz>`) when readable from the OS, falling back cleanly to `TZ <tz>` when unavailable.
- [ ] Under `--verbose`, `Core CLIs` includes `codeo <version>` when `codeo` is installed on `PATH`; `live_codeo` resolves the version from `$plugin_root/plugin.json` if `.claude-plugin/plugin.json` is absent.
- [ ] Under `--verbose`, `Git identity` reports `(SSH sign on)` when `commit.gpgsign=true` and `gpg.format=ssh`, and `(GPG sign on)` for default/OpenPGP signing.
- [ ] A healthy host checkout does not trigger the missing-record recovery closing-block rule in `skills/meta/SKILL.md`, while a container or sandbox missing `~/.codeo-host` still prints its `No host record:` recovery command and surfaces it as step 1.
- [ ] When run inside a restricted agent terminal sandbox where host state is masked, `meta.sh` (and/or `skills/meta/SKILL.md`) clearly notes that host/auth/network facts may reflect the terminal sandbox rather than the underlying host.
- [ ] Running `codeo meta [--verbose|--full] [record-path]` (from anywhere, or with `-p <project>`) invokes the resolved plugin's `scripts/meta.sh` with flags and exit status passed through, exits 4 when the plugin cannot be found, and is documented in `codeo help`, completions, and `codeo.1`.
- [ ] Automated tests in `tests/` cover all six `meta.sh` changes and the `codeo meta` CLI subcommand without requiring network access, and container template sync checks (`scripts/containers.sh --check`, `tests/man-embed.test.sh`) pass.

### Out of Scope

- Making network or authenticated API calls (`gh api`, `agy usage`, SSH probes) from `meta.sh` — live network verification remains `/codeo:doctor`'s job.
- Changing the 15-row schema of `~/.codeo-host` records captured by `codeo-host.sh`.
- Bypassing or weakening any agent terminal sandbox from `meta.sh`.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #766`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell 766` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #766`. It prints the commands to run on the host. Run them there, then `codeo shell 766`.
3. **One command from the host.** Run `codeo go 766`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue 766`, then `codeo shell 766`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue 766 --sandbox`, then `codeo shell 766 --sandbox`. `codeo open 766` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #766` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `scripts/meta.sh`: `live_codeo` (lines 471–488), `live_uptime_tz` (lines 540–553), `live_git_identity` (lines 556–565), `live_auth_wiring` (lines 574–595), `live_core_clis` (lines 618–632), `render_host_checkout` (lines 732–764)
- `templates/containers/.devcontainer/codeo` / `.devcontainer/codeo`: `cmd_gate` (lines 3644–3672), `cmd_release` (lines 3675+), `cmd_completion`, `cmd_help`
- `skills/meta/SKILL.md`: closing-block rules (lines 17–28)
- Related closed issues: `#496` (live-first layout and `--verbose`/`--full`), `#416`, `#558` (Antigravity port)

