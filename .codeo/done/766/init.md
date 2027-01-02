# Issue #766 — init

| | |
|---|---|
| Issue | #766 |
| Branch | `feat/766-feat-meta-improve-host-agy-diagnostics` |
| Owner | kbajpai |
| Step | init |
| Status | complete |

## Where this stands

Branch `feat/766-feat-meta-improve-host-agy-diagnostics` cut off `main` at `748d3e0cb70c519f8eb4259d6c1bced2bb68eb1f` and claimed on origin.

## Questions

None.

## Outcome

**Restatement:** Improve `scripts/meta.sh` and `skills/meta/SKILL.md` for host checkouts, `agy`, SSH commit signing, and agent terminal sandboxes (`agy` auth presence + active host mode, host uptime on Linux/macOS, `codeo` CLI version + root `plugin.json` fallback, `(SSH sign on)` vs `(GPG sign on)`, unambiguous host-checkout banner & closing-block rule, and terminal sandbox note) and add `codeo meta [--verbose|--full] [record-path]` (with `-p`/`--project`, working from anywhere) to the host CLI (`templates/containers/.devcontainer/codeo`, help, completions, `codeo.1`), with offline automated tests and docs updates.

**Acceptance criteria (verbatim from #766):**
- [ ] Under `--verbose`, `Auth & SSH` reports `agy` config/auth presence (presence-only, offline) alongside `gh`, `claude`, and `SSH agent`, and the live table identifies the active host mode (`claude` or `agy`).
- [ ] On a host checkout (Linux and macOS/BSD), `--verbose` includes host uptime in `Uptime & TZ` (e.g., `up <duration> · TZ <tz>`) when readable from the OS, falling back cleanly to `TZ <tz>` when unavailable.
- [ ] Under `--verbose`, `Core CLIs` includes `codeo <version>` when `codeo` is installed on `PATH`; `live_codeo` resolves the version from `$plugin_root/plugin.json` if `.claude-plugin/plugin.json` is absent.
- [ ] Under `--verbose`, `Git identity` reports `(SSH sign on)` when `commit.gpgsign=true` and `gpg.format=ssh`, and `(GPG sign on)` for default/OpenPGP signing.
- [ ] A healthy host checkout does not trigger the missing-record recovery closing-block rule in `skills/meta/SKILL.md`, while a container or sandbox missing `~/.codeo-host` still prints its `No host record:` recovery command and surfaces it as step 1.
- [ ] When run inside a restricted agent terminal sandbox where host state is masked, `meta.sh` (and/or `skills/meta/SKILL.md`) clearly notes that host/auth/network facts may reflect the terminal sandbox rather than the underlying host.
- [ ] Running `codeo meta [--verbose|--full] [record-path]` (from anywhere, or with `-p <project>`) invokes the resolved plugin's `scripts/meta.sh` with flags and exit status passed through, exits 4 when the plugin cannot be found, and is documented in `codeo help`, completions, and `codeo.1`.
- [ ] Automated tests in `tests/` cover all six `meta.sh` changes and the `codeo meta` CLI subcommand without requiring network access, and container template sync checks (`scripts/containers.sh --check`, `tests/man-embed.test.sh`) pass.

**Out of scope:**
- Making network or authenticated API calls (`gh api`, `agy usage`, SSH probes) from `meta.sh` — live network verification remains `/codeo:doctor`'s job.
- Changing the 15-row schema of `~/.codeo-host` records captured by `codeo-host.sh`.
- Bypassing or weakening any agent terminal sandbox from `meta.sh`.

| Field | Value |
|---|---|
| Board | Ready → In progress |

## Log

- 2027-01-02 — initialized: branch feat/766-feat-meta-improve-host-agy-diagnostics off main at 748d3e0cb70c519f8eb4259d6c1bced2bb68eb1f · cost: codeo 1.15.0 · 1m · gemini-4-neon-high 19k in + 1.2M cached / 2k out · time: model 0m22s · tools 0m04s · network 0m18s · engineer 0m00s · idle 0m00s · wall 0m44s · on unrecorded
