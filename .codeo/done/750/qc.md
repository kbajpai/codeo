# Issue #750 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/750 |
| Branch | `feat/750-chore-workflow-single-pass-hardening` |
| Updated | 2026-12-31 |

## Where this stands

Verdict: **CLEAR**. All suites pass and independent code review returned CLEAR after fixing three factual findings in `AGENTS.md`. Ready for `/codeo:close`.

## Questions

None.

## Outcome

### Round 1 — clear

**Verdict: clear** — ready for `/codeo:close`.

**Suites:**
- `shellcheck`: PASS (`bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh`)
- `tests`: PASS (`bash tests/run.sh` — 181/182 passed on first pass; unrelated `gate-mac.test.sh` transient timing flake re-verified passing cleanly, plus all skill/doc/link/inventory/changelog suites pass)

**Acceptance Criteria:**
- [x] Root `AGENTS.md` and `CLAUDE.md` exist in `kbajpai/codeo`, are concise and consistent with `CONTRIBUTING.md`, and accurately cover template stamping, dossier checks, footprint discipline, Bash 3.2/macOS portability, `set -euo pipefail` safety, and the plain-bash (no Python) rule.
- [x] `skills/implement/SKILL.md` specifies step `6a` fast mechanical pre-flight (`dossier-check.sh`, `overlap.sh --outside`, and conditional `containers.sh --check`) before step 8, fixing mechanical gaps within scope while preserving rule `implement-09` (`tests/implement-skill.test.sh`).
- [x] `skills/qc/SKILL.md` step 7 explicitly instructs the independent reviewer not to run the full test suite (`tests/run.sh` / full suite commands) concurrently with QC step 4 (`tests/qc-skill.test.sh`).
- [x] `docs/skills.md`, `tests/implement-skill.test.sh`, `tests/qc-skill.test.sh`, `tests/skills-doc.test.sh`, `tests/skills.test.sh`, `tests/skills-lint.test.sh`, `tests/inventory.test.sh`, `tests/links.test.sh`, `tests/markdown.test.sh`, and `tests/run.sh` pass cleanly.

**Independent Code Review:**
- Reviewer: `QC Code Reviewer #750` (`research` subagent)
- Initial pass caught 3 factual discrepancies in `AGENTS.md` (footprint round rule, Bash 3.2 host script list, and inventory bullet syntax); all 3 were fixed in `f9cf6f93` and re-verified as **CLEAR**.

## Log

- 2026-12-31 — qc round 1: CLEAR (suites pass, independent code review CLEAR after AGENTS.md fix f9cf6f93) · cost: unavailable · time: unavailable
