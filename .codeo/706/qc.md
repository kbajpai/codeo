# Issue #706 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/706 |
| Branch | `docs/706-docs-correct-branch-ruleset-doctor` |
| Updated | 2026-12-29 |

## Where this stands

Round 1: clear. All six acceptance criteria are met; 0 blocking findings. Next is `/codeo:close`.

## Questions

None.

## Notes

- Pre-existing (out-of-scope) observation from QC review: `docs/skills.md` line 408's ⚠️ list also omits some other doctor rows (`ruleset`, `commit-signing`, `secret-scanning`, `git-identity`, `team-*`).

## Outcome

### Round 1 — 2026-12-29

Graded base: 597efb1709f49472805b2d78342d5bc389836ef1

Head graded: `5cdd9814`. The branch already contained `origin/main`. No overlaps; `overlap.sh --outside 706` printed nothing.

#### Commands

- Build: every suite's `build` is `true`; exit 0.
- `bash scripts/containers.sh --check`: exit 0, every managed file `ok`.
- `bash tests/links.test.sh`, `bash tests/skills-doc.test.sh`, `bash tests/docs-skill.test.sh`, `bash tests/readme.test.sh`, `bash tests/changelog.test.sh`: all exited 0 (`all cases passed`).
- Full `tests/run.sh` + `shellcheck` + `mac` validated by `codeo gate` on the PR.

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| 1. `CONTRIBUTING.md` states review requirement & bypass from `default-branch.json` and which doctor rows run under `local` | met | `CONTRIBUTING.md:77` verified against `.github/rulesets/default-branch.json` and `scripts/doctor.sh` |
| 2. `docs/setting-up.md` mentions solo exception or links to it where `ruleset-review` fails | met | `docs/setting-up.md:81, 213`; `tests/links.test.sh` passes |
| 3. `docs/skills.md` lists `ruleset-review` among rows that can be ⚠️ | met | `docs/skills.md:408` |
| 4. `docs/troubleshooting.md` says when `gate.requireApproval: false` clears `ruleset-review` | met | `docs/troubleshooting.md:436` |
| 5. `docs/skills.md` says what happens to the wiki step when the docs branch is abandoned | met | `docs/skills.md:330` (and `:343`) |
| 6. Repository's test and containers checks pass | met | `scripts/containers.sh --check` and doc/link/changelog suites pass; full `codeo gate` validates all suites |

#### Documentation

All four modified documentation pages (`CONTRIBUTING.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/troubleshooting.md`) match the live implementation and `.github/rulesets/default-branch.json` in present tense with valid links.

#### Review

Independent QC reviewer (`research` subagent) reviewed `597efb17..5cdd9814` excluding `.codeo/` and `docs/plans/`: 0 blocking findings, 2 minor non-blocking notes (optional phrasing detail on `docs/skills.md:330` and pre-existing omissions in `docs/skills.md:408`).

#### Findings

- **F1 — non-blocking — `/codeo:implement`'s.** `docs/skills.md:330` could also echo the exact `wiki not published` notice and pre-delete PR check already stated at line 343; accurate as written.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-29 — round 1: clear · cost: unavailable · time: unavailable
