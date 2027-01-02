# Issue #765 — init

| | |
|---|---|
| Issue | #765 |
| Branch | `feat/765-feat-doctor-add-host-readiness` |
| Owner | kbajpai |
| Step | init |
| Status | complete |

## Where this stands

Branch `feat/765-feat-doctor-add-host-readiness` cut off `main` at `a623c1680957ce2b1d564884f743da1bd84fec49` and claimed on origin.

## Questions

None.

## Outcome

**Restatement:** Add four host readiness checks to `scripts/doctor.sh` (`plugin-pin` installed vs running-tree fallback, host-checkout `.tools` check, local git `commit-signing` readiness when `required_signatures` is enforced, and host `codeo` CLI freshness) and expose `codeo doctor [flags]` on the host CLI (`templates/containers/.devcontainer/codeo`, `codeo help`, completions, `codeo.1`), with full tests and doctor documentation updates.

**Acceptance criteria (verbatim from #765):**
- [ ] When `codeo` is not installed in the active engine's plugin directory (e.g., `~/.gemini/config/plugins/codeo` absent in `agy` mode), `doctor.sh --markdown` reports `plugin-pin` as `⚠️` noting that the plugin is not installed in that engine (with install guidance) and exits 0 rather than reporting `✅` via a silent tree fallback.
- [ ] On a host checkout where `.codeo/config.json` lists `.tools`, `doctor.sh --markdown` reports a `tools` row: `✅` when all resolve, `⚠️` (exit 0) when a declared tool is missing and only non-host suites are configured, and `❌` (non-zero exit) when a `host`-runner suite requires a missing tool; existing dev-container `tools` behavior is unchanged.
- [ ] When `baseBranch` requires `required_signatures` and local git does not have commit signing configured (`commit.gpgsign` disabled/unset or `user.signingkey` unset), `doctor.sh --markdown` reports `commit-signing` as `⚠️` (exit 0) explaining that remote signing is required while local git signing is not configured; when both remote and local signing are configured, it reports `✅`.
- [ ] On a host checkout, `doctor.sh --markdown` checks the `codeo` host CLI on `PATH`, reporting `✅` when installed and matching `plugin.ref`, and `⚠️` (exit 0) with install/update guidance when missing or out of sync; the check is skipped inside dev containers and sandboxes.
- [ ] Running `codeo doctor [flags]` from a project checkout (or with `-p <project>`) invokes the resolved plugin's `scripts/doctor.sh` with flags and exit status passed through, exits 4 when the plugin cannot be found, and is documented in `codeo help`, completions, and `codeo.1`.
- [ ] Automated tests in `tests/` cover all four `doctor.sh` checks (across `claude` and `agy` modes) and the `codeo doctor` CLI subcommand, container template sync checks (`scripts/containers.sh --check`, `tests/man-embed.test.sh`) pass, and doctor documentation is updated.

**Out of scope:**
- Changing existing dev-container `tools` failure behavior (`❌` with Dockerfile rebuild guidance) or `image` / `host-service` checks.
- Running live GPG/SSH test-signing operations or unlocking keychains/agents during `doctor.sh` (local signing checks inspect git configuration only, never trigger passphrase prompts).
- Auto-installing missing plugins, tools, or `codeo` CLI binaries from inside `doctor.sh` (`doctor.sh` remains strictly diagnostic).

| Field | Value |
|---|---|
| Board | Ready → In progress |

## Log

- 2027-01-02 — initialized: branch feat/765-feat-doctor-add-host-readiness off main at a623c1680957ce2b1d564884f743da1bd84fec49 · cost: codeo 1.15.0 · 106m · gemini-4-neon-high 549k in + 42.4M cached / 128k out · gemini-helium-tiered-xhigh 386k in + 5.6M cached / 97k out ·  · time: model 14m34s · tools 10m58s · network 4m53s · engineer 0m00s · idle 75m29s · wall 105m54s · on unrecorded
