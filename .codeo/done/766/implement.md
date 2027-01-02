# Issue #766 — implement

| | |
|---|---|
| Issue | #766 |
| Branch | `feat/766-feat-meta-improve-host-agy-diagnostics` |
| Owner | kbajpai |
| Step | implement |
| Status | complete |

## Where this stands

Implemented all four tasks from `docs/plans/2027-01-02-766-meta-host-agy-diagnostics-and-cli.md` (holding exclusive lease `skill:meta`). Ready for `/codeo:qc`.

## Questions

None.

## Outcome

### Round 1 — 2027-01-02

- **Plan executed:** `docs/plans/2027-01-02-766-meta-host-agy-diagnostics-and-cli.md`
- **Lease held:** `skill:meta` (`intake.sh lease take skill:meta 766`)
- **Task 1 — `scripts/meta.sh` & `tests/env-allow.tsv`:**
  - Sourced `lib/engine.sh` and added `Host mode` (`claude` or `agy`) row to `render_live`.
  - Added offline presence-only `agy` config/auth status (`agy: configured` / `agy: not configured`) to `live_auth_wiring`.
  - Extended `live_uptime_tz` on host checkouts to read `${CODEO_PROC_UPTIME:-/proc/uptime}` (Linux) and `sysctl -n kern.boottime` (macOS/BSD, honoring `CODEO_NOW`), falling back cleanly to `TZ <tz>`. Registered `CODEO_PROC_UPTIME` in `tests/env-allow.tsv`.
  - Included `codeo` in `live_core_clis` and updated `live_codeo` to fall back to `$plugin_root/plugin.json` (parsing both compact and multi-line JSON).
  - Updated `live_git_identity` to inspect `git config gpg.format` when `commit.gpgsign=true` (`(SSH sign on)`, `(X.509 sign on)`, or `(GPG sign on)`).
  - Replaced `render_host_checkout`'s `No host record:` banner with an informational `Host checkout:` banner (preserving container/sandbox `No host record:` messages verbatim) and added a trailing `Note:` when readings indicate a restricted agent terminal sandbox.
- **Task 2 — `skills/meta/SKILL.md` & `docs/skills.md`:**
  - Clarified `skills/meta/SKILL.md` closing-block rule so healthy `Host checkout:` closes with `Next goal: nothing further`, while container/sandbox `No host record:` and `Image freshness` `❌` surface recovery/rebuild commands; documented restricted terminal sandbox masking.
  - Updated `docs/skills.md` `## meta` section.
- **Task 3 — `codeo meta` host CLI subcommand & template sync:**
  - Added `cmd_meta`, `help_text meta`, overview entry, completion wiring, and `main` dispatch (optional `project_resolve` only when `-p`/`--project` is passed so `codeo meta` works from anywhere) in `templates/containers/.devcontainer/codeo`, plus `templates/containers/.devcontainer/codeo.1` updates (all lines <= 80 bytes).
  - Ran `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` (zero drift).
- **Task 4 — Tests & changelog:**
  - Updated `tests/meta.test.sh`, `tests/meta-skill.test.sh`, `tests/codeo-help.test.sh`, `tests/manpage.test.sh`; created `tests/codeo-meta-cli.test.sh` and `changelog.d/766.md`.
- **Verification (all exit 0):**
  - `tests/meta.test.sh`, `tests/meta-skill.test.sh`, `tests/codeo-meta-cli.test.sh`, `tests/codeo-help.test.sh`, `tests/codeo-command.test.sh`, `tests/manpage.test.sh`, `tests/man-embed.test.sh`, `tests/env-docs.test.sh`, `tests/template-manifest.test.sh`, `tests/gnu-free.test.sh`, `tests/pipefail-safe.test.sh`, `tests/system-path.test.sh`, `tests/changelog.test.sh`, `tests/readme.test.sh`, `tests/inventory.test.sh`
  - `tools/shellcheck.sh`, `scripts/containers.sh --check`, `overlap.sh --outside 766` (empty)

### Round 2 — 2027-01-02

(send-back from qc.md round 1)

- Documented `CODEO_PROC_UPTIME` in `scripts/meta.sh` `help_text()`'s `ENVIRONMENT` section to resolve QC Round 1 Blocking #1.
- Verification (all exit 0): `tests/script-help.test.sh`, `tests/meta.test.sh`, `tests/env-docs.test.sh`, `tools/shellcheck.sh scripts/meta.sh`.

## Notes

None.

## Log

- 2027-01-02 — implemented all 4 plan tasks and passed all 15 verification suites · cost: codeo 1.15.0 · 55m · gemini-4-neon-high 256k in + 16M cached / 61k out · gemini-helium-tiered-xhigh 150k in + 2.1M cached / 20k out · time: model 7m55s · tools 3m24s · network 2m56s · engineer 0m00s · idle 41m14s · wall 55m29s · on unrecorded
- 2027-01-02 — round 2: added CODEO_PROC_UPTIME to meta.sh help_text ENVIRONMENT and verified script-help.test.sh · cost: codeo 1.15.0 · 59m · gemini-4-neon-high 275k in + 17.0M cached / 65k out · gemini-helium-tiered-xhigh 178k in + 2.6M cached / 24k out · time: model 8m25s · tools 3m40s · network 3m05s · engineer 0m00s · idle 43m50s · wall 59m00s · on unrecorded
