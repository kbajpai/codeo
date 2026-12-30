# Issue #740 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/740 |
| Branch | `docs/740-docs-update-doctor-row-inventory` |
| Updated | 2026-12-30 |

## Where this stands

Round 1 done: **clear — forward to `/codeo:close`**. All suites pass cleanly (`all cases passed`), every acceptance criterion is met, and the independent code review found no blocking defects.

## Questions

None.

## Notes

- No invariants file, no shared environment, and no `qc/invariants-extra` or `qc/wiki-rules` overlay are configured.

## Outcome

### Round 1 — 2026-12-30

Graded base: 5cc18a5e939a0ef1cba72c16c81765d61dce1aa0

Graded head: `0d0b32b26ea51a0a54b274d3770077911d5de839`. `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 740` printed nothing (exit 0). `overlap.sh --outside 740` printed nothing (exit 0).

`scope.sh origin/main HEAD`:

```
scope: suite containers needed for unclassified paths:
  .codeo/740/implement.md
  .codeo/740/init.md
  .codeo/740/issue.md
  .codeo/740/plan.md
  changelog.d/740.md
suite.containers=true
scope: suite shellcheck needed for unclassified paths:
  .codeo/740/implement.md
  .codeo/740/init.md
  .codeo/740/issue.md
  .codeo/740/plan.md
  changelog.d/740.md
suite.shellcheck=true
scope: suite tests needed for unclassified paths:
  .codeo/740/implement.md
  .codeo/740/init.md
  .codeo/740/issue.md
  .codeo/740/plan.md
  changelog.d/740.md
suite.tests=true
scope: suite mac needed for unclassified paths:
  .codeo/740/implement.md
  .codeo/740/init.md
  .codeo/740/issue.md
  .codeo/740/plan.md
  changelog.d/740.md
suite.mac=true
```

**Build.** All four configured suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` (exit 0).

**Suites.**
- `containers`: `bash scripts/containers.sh --check` → exit 0 (every managed file `ok`).
- `shellcheck`: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` → exit 0.
- `tests`: `bash tests/run.sh` (with default `SIGHUP` disposition) → exit 0, `all cases passed` (180/180 files including `readme.test.sh`, `skills-doc.test.sh`, `review-docs.test.sh`, `doctor.test.sh`, `doctor-2.test.sh`, `doctor-3.test.sh`).
- `mac`: runs on `studio.lan` via `codeo gate`; `scripts/doctor.sh` diff is comment-only (`lines 548-549`).

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `docs/troubleshooting.md` (`**plugin-allow.**`, `**plugin-pin.**`, `**plugins: refusing ...**`), `docs/skills.md` (`## doctor`), and the `plugin-allow` comment in `scripts/doctor.sh` all state that `plugin.sha` is required when `plugin.ref` is set, with no remaining advice to omit or remove `plugin.sha`. | `docs/troubleshooting.md:378,387,390,562`, `docs/skills.md:408`, `scripts/doctor.sh:548-549`; verified no remaining omit/remove/unset wording and `plugin-pin` example matches `scripts/doctor.sh:530` verbatim. | met |
| 2 | `docs/skills.md` `## doctor` counts and describes every check emitted by `scripts/doctor.sh`, including `commit-signing`, `secret-scanning`, `team-config`, `team-org-2fa`, `team-members`, `team-token-scopes`, `team-codeowners`, `qc-config`, and `home-guard`. | `docs/skills.md:408`; all 42 distinct `report` row names in `scripts/doctor.sh` verified present and described (23 + 19). | met |
| 3 | `docs/troubleshooting.md` covers all ⚠️ (`unverified`) outcomes emitted by `scripts/doctor.sh` for `image`, `host-service`, `git-identity`, and `commit-signing`, and `docs/skills.md` `## doctor` mentions the working-tree-differs (`--run-probes`) ⚠️ case in its `host-service` description. | `docs/troubleshooting.md:482,496,512,518` (all 2 `git-identity`, 5 `commit-signing`, 7 `host-service`, and 2 `image` `unverified` outcomes verified against `scripts/doctor.sh`) and `docs/skills.md:408` (`host-service` parenthetical). | met |
| 4 | The `ruleset` ⚠️ entry in `docs/skills.md` states that the missing-integration-id warning applies under local `gate.mode` without `gate.appId` and the disabled `strict_required_status_checks_policy` warning applies under non-local `gate.mode`. | `docs/skills.md:408` (`ruleset` ⚠️ summary verified against `scripts/doctor.sh:1022-1080`). | met |
| 5 | All relevant tests (including `shellcheck` and any docs/doctor tests in `tests/run.sh`) pass. | `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh`, and `bash tests/run.sh` all exited 0 (`all cases passed`). | met |

**Documentation.** Pages touched: `docs/troubleshooting.md`, `docs/skills.md`, and `changelog.d/740.md`. Verified accurate against `scripts/doctor.sh` and `.devcontainer/scripts/plugins.sh`, with no "now", "no longer", history phrasing, or issue numbers in `docs/`.

**Review (independent `research` subagent, `pro` model, `QC Code Reviewer #740`).** Handed only the verbatim acceptance criteria and the non-`.codeo/` diff (`5cc18a5e..0d0b32b2`). Verified all 42 doctor rows, every `report unverified` branch, all 12 `plugins.sh` refusal reasons, and that `scripts/doctor.sh` changed only comment lines `548-549`. Found no blocking defects; four minor non-blocking items are classified below.

**Findings.**

- **F1 — non-blocking — `/codeo:plan`'s.** `docs/skills.md:408` groups `commit-signing` and `secret-scanning` into the 23 core checks (qualifying later that both print whenever `.codeo/config.json` is valid), whereas `scripts/doctor.sh:21-36` buckets them under conditional rows (`21 + 21` vs `23 + 19`). Left as non-blocking.
- **F2 — non-blocking — `/codeo:implement`'s.** `docs/troubleshooting.md:390` says `plugin.sha` is "absent or empty", omitting `null` (which `doctor.sh:399` and `plugins.sh:142` treat the same way). Left as non-blocking.
- **F3 — non-blocking — `/codeo:implement`'s.** `docs/skills.md:408`: `image` parenthetical leaves the working-tree-differs (`--run-probes`) ⚠️ note to the later ⚠️ summary list, and `plugin-allow` says `40 hex characters` without `lower-case`. Left as non-blocking.
- **F4 — non-blocking — `/codeo:implement`'s.** `docs/troubleshooting.md:562`: `installed marketplace commit '<sha>' does not match plugin.sha` glosses over the `'unknown'` fallback when `marketplace_head` is empty. Left as non-blocking.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-30 — round 1 written: clear — forward to /codeo:close · cost: unavailable · time: unavailable
