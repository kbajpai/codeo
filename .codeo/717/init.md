# Issue #717 — init

| | |
|---|---|
| Issue | [#717](https://github.com/kbajpai/codeo/issues/717) |
| Branch | `docs/717-docs-correct-doctor-gate-row` |
| Owner | `kbajpai` |
| Base | `main` at `ca27eaa94ce7c591f166f37e2720397cde82170d` |
| Updated | 2026-12-29 |

## Where this stands

Branch `docs/717-docs-correct-doctor-gate-row` cut off `main` at `ca27eaa94ce7c591f166f37e2720397cde82170d` and pushed; workflow lock taken. Handing off to `/codeo:plan`.

## Questions

None.

## Outcome

Correct two outdated documentation descriptions so they match the live repository: (1) update the doctor `gate` row description in `docs/skills.md` to match what `scripts/doctor.sh` actually checks (no built-in `shellcheck` probe; checks `flock`, `setsid --wait`, `git`, `gh`, `jq`, plus `openssl` for `gate.appId`, `docker` for container suites when `linuxMode != required`, `tar` when `macMode` or `linuxMode` is active, optional host-suite `preflight` under `--run-probes`, and `linuxHost`/`macHost` probes); (2) update the bootstrap command and default-branch ruleset descriptions in `docs/release-checklist.md` so they agree with `.github/rulesets/default-branch.json` (1 approving review and code-owner review in both modes, not 0 approvals / no code-owner review under `local`).

**Acceptance criteria (verbatim from #717):**

- [ ] The `gate` row description in `docs/skills.md` matches what `scripts/doctor.sh` checks.
- [ ] The bootstrap command and the ruleset description in `docs/release-checklist.md` agree with `.github/rulesets/default-branch.json` on required approvals and code-owner review.
- [ ] The repository's test and containers checks pass.

**Out of scope:** Changing any ruleset, or what `/codeo:doctor` checks; the pages listed in #706.

**Unresolved questions:** None.

**Board:** `Ready` → `In progress` on `#3 Codeo`.

## Log

- 2026-12-29 — initialized: branch docs/717-docs-correct-doctor-gate-row off main at ca27eaa94ce7c591f166f37e2720397cde82170d · cost: unavailable · time: unavailable
