# Issue #740 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/740 |
| Branch | `docs/740-docs-update-doctor-row-inventory` |
| Updated | 2026-12-30 |

## Where this stands

All tasks in `docs/plans/2026-12-30-740-docs-doctor-inventory-plugin-sha-warnings.md` are complete and the build commands pass. Handing off to `/codeo:qc`.

## Questions

None.

## Notes

None.

## Outcome

Implemented all three tasks from `docs/plans/2026-12-30-740-docs-doctor-inventory-plugin-sha-warnings.md`:

- **Task 1 (`docs/troubleshooting.md`):**
  - Updated `**plugin-pin.**` (prose and quoted move-forward output), `**plugin-allow.**`, and `**plugins: refusing <repo>@<ref>: <reason>.**` so all state that `plugin.sha` is required whenever `plugin.ref` is set, with no remaining advice to omit or remove `plugin.sha`.
  - Documented the missing ⚠️ (`unverified`) outcomes emitted by `scripts/doctor.sh` for `**git-identity.**` (unmatched verified GitHub email warning, and cannot verify email against GitHub), `**commit-signing.**` (`gh` not installed, cannot verify on `<repo>@<base>`, and signing ruleset also covering `codeo-claim/**` or `codeo-live/**`), `**host-service.**` (working-tree `.devcontainer/scripts/home-launch.sh` differs from base branch unless `--run-probes` is passed), and `**image.**` (working-tree `.devcontainer/scripts/image-check.sh` differs from base branch unless `--run-probes` is passed).
- **Task 2 (`docs/skills.md`, `scripts/doctor.sh`):**
  - Updated `docs/skills.md` (`## doctor`) to count and describe all 42 emitted doctor rows (23 core checks including `commit-signing` and `secret-scanning`, plus 19 conditional checks including `home-guard`, `qc-config`, `team-config`, `team-org-2fa`, `team-members`, `team-codeowners`, and `team-token-scopes`).
  - Added the working-tree-differs (`--run-probes`) ⚠️ case to the `host-service` description paragraph in `docs/skills.md`.
  - Clarified the gate-mode scope of each condition in the `ruleset` ⚠️ summary entry in `docs/skills.md` (missing integration id under local `gate.mode` without `gate.appId`; disabled `strict_required_status_checks_policy` under non-local `gate.mode`).
  - Updated the `plugin-allow` sentence in `docs/skills.md` and the `plugin-allow` header comment in `scripts/doctor.sh` (lines 548–549, comment-only) to state that `plugin.sha` is required when `plugin.ref` is set.
- **Task 3 (`changelog.d/740.md`):**
  - Added changelog fragment `changelog.d/740.md`.

**Documentation:** Updated `docs/troubleshooting.md`, `docs/skills.md`, and added `changelog.d/740.md`.

**Build:** All configured suite `build` commands (`containers`, `shellcheck`, `tests`, `mac`) are `true` (exit 0).

**Deviations:** None.

## Log

- 2026-12-30 — implemented tasks 1–3 from docs/plans/2026-12-30-740-docs-doctor-inventory-plugin-sha-warnings.md · cost: unavailable · time: unavailable
