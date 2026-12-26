# Issue #613 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/613 |
| Branch | `fix/613-harden-intake-sh-leases-live` |
| Updated | 2026-12-25 |

## Where this stands

Planned under autonomous `/goal` execution. Plan saved at `docs/plans/2026-12-25-harden-state-parsers-613.md`. Next: `/codeo:implement`. No open questions.

## Questions

None.

## Outcome

Plan: `docs/plans/2026-12-25-harden-state-parsers-613.md`.

Decisions:

- Extract a Bash 3.2 + BSD/macOS-portable fence-aware Markdown parser in `lib/markdown.sh` and wire it into `lib/identity.sh`, `lib/version.sh`, `scripts/claim.sh`, `scripts/lock.sh`, `scripts/qc-verdict.sh`, `scripts/base-moved.sh`, and `scripts/inflight.sh` so fenced code blocks and out-of-section text cannot hijack owner, park/resume, override, verdict, or graded-base detection.
- Harden `scripts/intake.sh`: enforce `own_issue_or_die "$issue"` unconditionally in `lease take`, `lease steal`, and `lease release`; restrict `commit` `<dir>` and `--drop` to the strict single-component allowlist (`triage`, `cleanup`, `^[0-9]+$`, `^new-[a-z0-9-]+\.[A-Za-z0-9-]+$`); verify `who_type == User` before committing drafts/runs; fetch `sign_of_life` into a private ref with `--no-write-fetch-head`; add `take:` nonce, post-hook re-verification, and local wait cleanup to `lease steal`; sanitize `purpose`/`override` newlines; raise retries to 6 with randomized jitter backoff; stop advancing local `refs/heads/codeo/intake` on failed `commit` pushes; and handle escaped `\|` cleanly in `merge_ledger` alongside `scripts/triage-scan.sh` cell escaping/validation.
- Keep `intake.sh commit <N>` free of `gh` calls (answering the open question in `issue.md`): filed dossier commits continue to work offline/without `gh`, while drafts (`new-*`), triage/cleanup runs, and all lease writes enforce identity/ownership checks.
- Harden `scripts/live.sh` (`list` enforces exact 3-segment `<issue>/<login>/<machine>` ref-path binding and 60s max future clock skew), `scripts/claim.sh` (`--release` verifies claimant ownership unless `--force` or verified merged PR, `--resume` atomically updates `Claimant:` on handoff, `<login>` validated), `scripts/lock.sh` (`--recorded-override` read from `origin/<branch>` with bounded expiry, atomic `.codeo/active` writes, TTL expiry on `codeo-live-confirmed`, warning when `version_skew` is skipped on non-semver plugin versions), `scripts/github.sh` (`user login` rejects non-`User` accounts), and `lib/machine.sh` (short physical-path hash in `local` machine labels).
- Update `scripts/overlap.sh` and `scripts/inflight.sh` to exclude only dossier directories (`.codeo/[0-9]*`, `.codeo/done/**`, `.codeo/intake/**`, `.codeo/active`) so concurrent edits to `.codeo/config.json` and `.codeo/overlays/**` are detected, and detect `plugin.ref`/`plugin.sha` bumps in `scripts/sync-main.sh` after clean merges.

Documentation pages changed under `docs/`: none (implementation plan added under `docs/plans/`).

### Footprint

```
files:      lib/markdown.sh, lib/identity.sh, lib/machine.sh, lib/version.sh, scripts/intake.sh, scripts/live.sh, scripts/claim.sh, scripts/lock.sh, scripts/github.sh, scripts/overlap.sh, scripts/inflight.sh, scripts/base-moved.sh, scripts/sync-main.sh, scripts/triage-scan.sh, scripts/qc-verdict.sh, scripts/dossier-check.sh, tests/fixtures/intake-lease-lib.sh, tests/env-allow.tsv, tests/markdown.test.sh, tests/intake.test.sh, tests/intake-lease.test.sh, tests/intake-lease-steal.test.sh, tests/live.test.sh, tests/claim.test.sh, tests/lock-verify.test.sh, tests/lock.test.sh, tests/github.test.sh, tests/overlap.test.sh, tests/inflight.test.sh, tests/base-moved.test.sh, tests/sync-main.test.sh, tests/triage-scan.test.sh, tests/identity.test.sh, tests/qc-verdict.test.sh, tests/context-map-inert.test.sh, changelog.d/613.md, docs/plans/2026-12-25-harden-state-parsers-613.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-25 — planned: docs/plans/2026-12-25-harden-state-parsers-613.md (autonomous `/goal` execution; no open questions) · cost: unavailable · time: unavailable
