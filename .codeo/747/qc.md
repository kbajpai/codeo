# Issue #747 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/747 |
| Branch | `fix/747-fix-tests-gate-hangup-case` |
| Updated | 2026-12-30 |

## Where this stands

Round 1 done: **clear — forward to `/codeo:close`**. All suites pass cleanly natively even in a `SIGHUP`-ignored tool shell (`all cases passed`), every acceptance criterion is met, and the independent code review found no blocking defects.

## Questions

None.

## Notes

- No invariants file, no shared environment, and no `qc/invariants-extra` or `qc/wiki-rules` overlay are configured.

## Outcome

### Round 1 — 2026-12-30

Graded base: f1520019aa7028f302dc3b5b5a9c04baf8bcfc5f

Graded head: `5d9296857d847b240bcb7a10e0f49088e14dead1`. `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 747` printed nothing (exit 0; Q1 in `plan.md` answered `#745` `glob:changelog.d/**`). `overlap.sh --outside 747` printed nothing (exit 0).

`scope.sh origin/main HEAD`:

```
scope: suite containers needed for unclassified paths:
  .codeo/747/implement.md
  .codeo/747/init.md
  .codeo/747/issue.md
  .codeo/747/plan.md
  changelog.d/747.md
suite.containers=true
scope: suite shellcheck needed for unclassified paths:
  .codeo/747/implement.md
  .codeo/747/init.md
  .codeo/747/issue.md
  .codeo/747/plan.md
  changelog.d/747.md
suite.shellcheck=true
scope: suite tests needed for unclassified paths:
  .codeo/747/implement.md
  .codeo/747/init.md
  .codeo/747/issue.md
  .codeo/747/plan.md
  changelog.d/747.md
suite.tests=true
scope: suite mac needed for unclassified paths:
  .codeo/747/implement.md
  .codeo/747/init.md
  .codeo/747/issue.md
  .codeo/747/plan.md
  changelog.d/747.md
suite.mac=true
```

**Build.** All four configured suites (`containers`, `shellcheck`, `tests`, `mac`) have build command `true` (exit 0).

**Suites.**
- `containers`: `bash scripts/containers.sh --check` → exit 0 (every managed file `ok`).
- `shellcheck`: `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` → exit 0.
- `tests`: `bash tests/run.sh` (executed natively in a `SIGHUP`-ignored tool shell with no wrapper) → exit 0, `all cases passed` (180/180 files including `tests/gate.test.sh`). Also directly verified all four modes: `(trap '' HUP; GATE_ONLY=t_hangup_after_success bash tests/gate.test.sh)` (exit 0, `all cases passed`), default `SIGHUP` disposition (`env --default-signal=HUP env GATE_ONLY=t_hangup_after_success bash tests/gate.test.sh`, exit 0, `all cases passed`), `perl`-only fallback (stub `env` rejecting `--default-signal`, exit 0, `all cases passed`), and skip fallback (stub `env` + disabled `perl`, printed `SKIP: t_hangup_after_success_overwrites_it — SIGHUP is ignored on entry and cannot be restored to default disposition` and exited 0).
- `mac`: runs on `studio.lan` via `codeo gate`; no Bash 4+ constructs or Python dependencies introduced.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | The command `(trap '' HUP; GATE_ONLY=t_hangup_after_success bash tests/gate.test.sh)` passes, or the case reports that it was skipped and why. | `tests/gate.test.sh:827-864` (`sighup_is_ignored`, `signal_while_blocked`), `tests/gate.test.sh:908-923` (`t_hangup_after_success_overwrites_it`, `t_hangup_under_ignored_sighup_passes`); verified exact command exits 0 (`all cases passed`), `perl` fallback exits 0, and skip fallback prints `SKIP:` explaining why and exits 0. | met |
| 2 | With the default `SIGHUP` disposition the case still runs and still checks exit 129. | `tests/gate.test.sh:860-863,914-915`; under default `SIGHUP`, `sighup_is_ignored` returns 1, taking the unchanged direct `exec bash "$plugin_root/scripts/gate.sh" run 7` branch and asserting `exit code == 129` and `"pending success error "`. Verified with `env --default-signal=HUP env GATE_ONLY=t_hangup_after_success bash tests/gate.test.sh` (exit 0). | met |

**Documentation.** No page under `docs/` moves (confirmed: only `tests/gate.test.sh`, plan doc, and `changelog.d/747.md` changed). `changelog.d/747.md` accurately summarizes the fix.

**Review (independent `research` subagent, `pro` model, `QC Code Reviewer #747`).** Handed only the verbatim acceptance criteria and the non-`.codeo/` diff (`f1520019..5d929685`). Verified all signal probes, `set -euo pipefail` safety, Bash 3.2 portability, and plain-bash compliance (no Python). Found no blocking defects; three minor non-blocking items are classified below.

**Findings.**

- **F1 — non-blocking — `/codeo:implement`'s.** `tests/gate.test.sh:851`: `perl -e '...; exec @ARGV'` omits `or die`, so a failed `exec` would exit 0 instead of non-zero (still caught by the subsequent marker/exit-code assertions). Left as non-blocking.
- **F2 — non-blocking — `/codeo:implement`'s.** `tests/gate.test.sh:918-923`: `t_hangup_under_ignored_sighup_passes` checks `"all cases passed"` which matches both reset-pass and `SKIP:` output. Left as non-blocking.
- **F3 — non-blocking — `/codeo:implement`'s.** `tests/gate.test.sh:829-830`: `sighup_is_ignored` treats any non-42 exit from `bash -c` as ignored (e.g., if `bash` were missing from `PATH`). Left as non-blocking.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-30 — round 1 written: clear — forward to /codeo:close · cost: unavailable · time: unavailable
