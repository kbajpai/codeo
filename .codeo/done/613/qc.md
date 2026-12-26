# Issue #613 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/613 |
| Branch | `fix/613-harden-intake-sh-leases-live` |
| Updated | 2026-12-25 |

## Where this stands

Round 1 QC clear. Synced cleanly with `origin/main` (`a5dea4c39cd91725b4464d6e3a52323d5b56a8b2`, including #614), verified all 30 targeted test suites (including `git-env`, `gnu-free*`, `pipefail-safe`, `dossier-check`, `qc-verdict`, and `markdown`), `shellcheck.sh`, `containers.sh --check`, `overlap.sh --outside 613`, and full diff Bash 3.2 portability audit. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

2026-12-25

Graded base: a5dea4c39cd91725b4464d6e3a52323d5b56a8b2

- Commit graded: `56b4bf21` (synced with `origin/main` at `a5dea4c39cd91725b4464d6e3a52323d5b56a8b2`; resolved conflicts in `scripts/dossier-check.sh`, `scripts/qc-verdict.sh`, and `tests/qc-verdict.test.sh` preserving both #613 and #614)
- Diff & portability audit (`git diff origin/main..HEAD`):
  - Only planned files under `lib/`, `scripts/`, `tests/`, `changelog.d/613.md`, `docs/plans/2026-12-25-harden-state-parsers-613.md`, and `.codeo/613/` changed (`scripts/overlap.sh --outside 613` returns empty).
  - Bash 3.2 + BSD/macOS portability verified: zero `${var,,}`/`${var^^}`, `local -n`, GNU `date -d`, `sed -i`, or bare `sha256sum` additions; `tests/gnu-free.test.sh`, `tests/gnu-free-{inflight,intake-lease,intake-lease-steal,qc-verdict,dossier-check}.test.sh`, `tests/pipefail-safe.test.sh`, `tests/git-env.test.sh`, and `bash tools/shellcheck.sh` all pass cleanly.
  - `bash scripts/containers.sh --check` passes (all 22 managed files `ok`).
  - `bash scripts/dossier-check.sh .codeo/613` exits 0 with zero FAIL findings.
- Suites verified (30/30 targeted suites green, plus post-merge re-verification of all 9 merged/guard suites):
  - `bash tools/shellcheck.sh` — pass (zero warnings)
  - `bash scripts/containers.sh --check` — pass (`ok` across all managed files)
  - `tests/run.sh`: `markdown`, `identity`, `version`, `base-moved`, `sync-main`, `triage-scan`, `qc-verdict`, `overlap`, `inflight`, `github`, `live`, `live-signal`, `claim`, `lock`, `lock-verify`, `owner`, `context-map-inert`, `intake`, `intake-lease`, `intake-lease-cases`, `intake-lease-steal`, `dossier-check`, `git-env`, `gnu-free`, `gnu-free-inflight`, `gnu-free-intake-lease`, `gnu-free-intake-lease-steal`, `gnu-free-qc-verdict`, `gnu-free-dossier-check`, `pipefail-safe` — `30/30` passed (`all cases passed`)
  - Post-merge re-run after syncing `origin/main` (`56b4bf21`): `qc-verdict`, `gnu-free-qc-verdict`, `dossier-check`, `gnu-free-dossier-check`, `markdown`, `overlap`, `git-env`, `gnu-free`, `pipefail-safe` — `9/9` passed (`all cases passed`)
- Acceptance criteria:

| Criterion | Verdict |
|---|---|
| `intake.sh lease take/steal/release` rejects an issue number the caller does not own, and `intake.sh commit`/`--drop` rejects `leases`, `..`, and nested paths. | met |
| `intake.sh` passes concurrency/retry tests without wedging local `refs/heads/codeo/intake`, and `lease steal` re-verifies ownership after hooks. | met |
| `live.sh list` ignores signals whose payload does not match their ref path or whose timestamp is >60s in the future. | met |
| `claim.sh --release` verifies claimant ownership and `--resume` updates `Claimant:` on handoff. | met |
| Quoted examples inside fenced code blocks in `init.md`, `close.md`, or `qc.md` cannot hijack owner, park/resume, override, or graded-base detection. | met |
| `overlap.sh` detects concurrent edits to `.codeo/config.json` and `.codeo/overlays/*.md`. | met |
| `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass. | met |

- Blocking findings: none.
- Documentation pages changed under `docs/`: none (implementation plan added under `docs/plans/`).
- **Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-25 — QC round 1: synced origin/main (`a5dea4c3`), clear across all 30 targeted suites, post-merge verification, dossier-check, overlap --outside, shellcheck, containers --check, and Bash 3.2 portability; forwarded to `/codeo:close` · cost: unavailable · time: unavailable
