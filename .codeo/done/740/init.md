# Issue #740 — init

| | |
|---|---|
| Issue | [#740](https://github.com/kbajpai/codeo/issues/740) |
| Branch | `docs/740-docs-update-doctor-row-inventory` |
| Owner | `kbajpai` |
| Base | `main` at `5cc18a5e939a0ef1cba72c16c81765d61dce1aa0` |
| Updated | 2026-12-30 |

## Where this stands

Branch `docs/740-docs-update-doctor-row-inventory` cut off `main` at `5cc18a5e939a0ef1cba72c16c81765d61dce1aa0` and pushed. Handing off to `/codeo:plan`.

## Questions

None.

## Outcome

Bring `/codeo:doctor` documentation in `docs/troubleshooting.md` and `docs/skills.md` (and the stale `plugin-allow` comment in `scripts/doctor.sh`) into alignment with `scripts/doctor.sh` and `.devcontainer/scripts/plugins.sh`: state that `plugin.sha` is required whenever `plugin.ref` is set, update the `## doctor` row count and inventory to cover all 42 emitted checks, document missing ⚠️ warning cases for `image`, `host-service`, `git-identity`, and `commit-signing`, and clarify the gate-mode scope of each condition in the `ruleset` ⚠️ summary.

**Acceptance criteria (verbatim from #740):**

- [ ] `docs/troubleshooting.md` (`**plugin-allow.**`, `**plugin-pin.**`, `**plugins: refusing ...**`), `docs/skills.md` (`## doctor`), and the `plugin-allow` comment in `scripts/doctor.sh` all state that `plugin.sha` is required when `plugin.ref` is set, with no remaining advice to omit or remove `plugin.sha`.
- [ ] `docs/skills.md` `## doctor` counts and describes every check emitted by `scripts/doctor.sh`, including `commit-signing`, `secret-scanning`, `team-config`, `team-org-2fa`, `team-members`, `team-token-scopes`, `team-codeowners`, `qc-config`, and `home-guard`.
- [ ] `docs/troubleshooting.md` covers all ⚠️ (`unverified`) outcomes emitted by `scripts/doctor.sh` for `image`, `host-service`, `git-identity`, and `commit-signing`, and `docs/skills.md` `## doctor` mentions the working-tree-differs (`--run-probes`) ⚠️ case in its `host-service` description.
- [ ] The `ruleset` ⚠️ entry in `docs/skills.md` states that the missing-integration-id warning applies under local `gate.mode` without `gate.appId` and the disabled `strict_required_status_checks_policy` warning applies under non-local `gate.mode`.
- [ ] All relevant tests (including `shellcheck` and any docs/doctor tests in `tests/run.sh`) pass.

**Out of scope:** Changing any runtime check logic or exit codes in `scripts/doctor.sh` or `.devcontainer/scripts/plugins.sh`; regenerating the GitHub Wiki (handled separately by `/codeo:docs wiki`); changing `CONTRIBUTING.md`.

**Unresolved questions:** None.

**Board:** `Ready` → `In progress` on `#3 Codeo`.

## Log

- 2026-12-30 — initialized: branch docs/740-docs-update-doctor-row-inventory off main at 5cc18a5e939a0ef1cba72c16c81765d61dce1aa0 · cost: codeo 1.14.0 · 32m · gemini-4-neon-high 331k in + 11.9M cached / 54k out · gemini-helium-tiered-xhigh 122k in + 1.8M cached / 29k out · time: model 4m25s · tools 5m59s · network 2m47s · engineer 0m00s · idle 19m07s · wall 32m18s · on unrecorded
