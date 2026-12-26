# Issue #613 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/613 |
| Branch | `fix/613-harden-intake-sh-leases-live` |
| Updated | 2026-12-25 |

## Where this stands

Implementation complete and pushed. Ready for `/codeo:qc` (sync with `origin/main`, full diff audit, footprint/dossier verification, and acceptance criteria check).

## Questions

None.

## Outcome

Implemented `docs/plans/2026-12-25-harden-state-parsers-613.md`:

- **Shared fence-aware Markdown parser (`lib/markdown.sh`):** added CommonMark-compatible `codeo_md_strip_fences`, `codeo_md_preamble`, `codeo_md_section`, and `codeo_md_section_or_all` (Bash 3.2 + BSD awk portable), and wired it into `lib/identity.sh`, `lib/version.sh`, `scripts/claim.sh`, `scripts/lock.sh`, `scripts/qc-verdict.sh`, `scripts/dossier-check.sh`, `scripts/base-moved.sh`, and `scripts/inflight.sh`.
- **Hardened `scripts/intake.sh` and `scripts/triage-scan.sh`:**
  - Enforced `own_issue_or_die "$issue"` unconditionally in `lease take`, `lease steal`, and `lease release` (in addition to `wait` and `release-all`).
  - Added strict single-component path allowlist `validate_intake_dir` (`triage`, `cleanup`, `^[0-9]+$`, `^new-[a-z0-9-]+\.[A-Za-z0-9-]+$`) rejecting `/`, `..`, `.`, `leases`, and nested paths for `commit <dir>`, `--drop`, and `restore <dir>`.
  - Verified `who_type == User` (`me_verified`) before committing drafts (`new-*`) or `triage`/`cleanup` runs.
  - Updated `sign_of_life` to fetch into a per-process private ref (`refs/codeo/intake-life/$$`) with `--no-write-fetch-head` and clean it up afterwards.
  - Added `take:` nonce, lost-push recovery, local `$waiting` cleanup, and post-hook origin ownership re-verification (`stole_lease`) to `lease steal`.
  - Sanitized newlines/tabs in `purpose` and `--override` before writing lease files.
  - Increased push retry attempts to 6 with randomized sub-second jitter backoff (`retry_backoff`), and removed pre-push `git update-ref` in `commit()` so failed pushes never advance or wedge local `refs/heads/codeo/intake`.
  - Added `triage-scan.sh row` using `lib/mdcell.sh` (`codeo_md_cell`), validated `CODEO_TODAY` against `|` and newlines in `settle`, and updated `merge_ledger` and `triage-scan.sh` `open_numbers` to handle escaped `\|` cleanly.
- **Hardened `scripts/live.sh`, `scripts/claim.sh`, `scripts/lock.sh`, `scripts/github.sh`, and `lib/machine.sh`:**
  - `live.sh list`: enforced exact 3-segment `<issue>/<login>/<machine>` ref-path binding against commit-message fields and clamped acceptable future clock skew to `min(ttl, 60)` seconds.
  - `claim.sh`: validated `<login>`, verified `codeo_whoami` matches `claim_claimant` on `--release` (unless `--force` or verified merged PR), and atomically updated `Claimant:` on `--resume` when ownership changes.
  - `lock.sh`: read `--recorded-override` from fetched `origin/<branch>` with bounded expiry (`CODEO_OVERRIDE_TTL_DAYS`, default 7), wrote `.codeo/active` atomically via temp file + `mv`, timestamped and expired `codeo-live-confirmed` entries (`CODEO_LIVE_CONFIRMED_TTL_SECONDS`, default 86400), warned on stderr when `version_skew` is skipped on non-semver plugin versions, and replaced Bash 4 `${var,,}` with portable lowercase comparison.
  - `github.sh`: rejected non-`User` accounts in `user login` and replaced `${var,,}` in `ref` verification with portable lowercase comparison.
  - `lib/machine.sh`: appended a portable 8-hex physical-path hash (`pwd -P`) to `local` machine labels so distinct checkouts on the same host never collide.
- **Overlap & `sync-main.sh`:**
  - Updated `scripts/overlap.sh` and `scripts/inflight.sh` to exclude only dossier directories (`.codeo/[0-9]*`, `.codeo/done/**`, `.codeo/intake/**`, `.codeo/active`) so concurrent edits to `.codeo/config.json` and `.codeo/overlays/**` are detected.
  - Updated `scripts/sync-main.sh` to detect and report `plugin.ref` / `plugin.sha` bumps after merging `origin/<baseBranch>`.
- **Tests & changelog:** added `tests/markdown.test.sh` (sourcing `tests/git-env.sh`), updated and expanded 16 test suites + `tests/fixtures/intake-lease-lib.sh`, and added `changelog.d/613.md`.
- **Verification:** `bash tools/shellcheck.sh` (clean), `bash scripts/containers.sh --check` (all ok), and 30/30 targeted test suites (including `git-env`, `gnu-free*`, `pipefail-safe`, `dossier-check`, `qc-verdict`, `intake*`, `live*`, `claim`, `lock*`, `overlap`, `inflight`, `github`, `base-moved`, `sync-main`, `triage-scan`, `identity`, `markdown`) all passed.

## Log

- 2026-12-25 — implemented: docs/plans/2026-12-25-harden-state-parsers-613.md (30/30 targeted suites, shellcheck, and containers --check green) · cost: unavailable · time: unavailable
