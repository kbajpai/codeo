# Issue #701 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/701 |
| Branch | `chore/701-chore-gate-run-linux-suites` |
| Updated | 2026-12-28 |

## Where this stands

Round 1: back to `/codeo:plan` on one blocking documentation finding (F1). Code, configuration,
ruleset and suites are sound.

## Questions

None.

## Notes

- The dev container image's unpinned `shellcheck` (F2) is already listed as a follow-up to file in
  `implement.md`.

## Outcome

### Round 1 — 2026-12-28

Graded base: d780ecbd1f2a8846ca317e6df5da944436f5e5d7

Head graded: `cdeadfec`. The branch already contained `origin/main`. No overlaps; `overlap.sh
--outside` printed nothing.

#### Commands

- `scope.sh origin/main HEAD`: `suite.containers=true`, `suite.shellcheck=true`,
  `suite.tests=true`, `suite.mac=true` (unclassified paths: the dossiers, `.codeo/config.json`,
  the ruleset file, `changelog.d/701.md`). No `deploy=` line: no environment is configured.
- Build: every suite's `build` is `true`; exit 0.
- `bash tests/run.sh`: exit 0, `all cases passed`.
- `bash tools/shellcheck.sh`: exit 0, no findings.
- `bash scripts/containers.sh --check`: exit 0, every managed file `ok`.
- `bash tests/mac-check.sh`: exit 0, `files 31`, `mac-check: suites ok (113s)`. Run on Linux
  here, not on the Mac.
- `bash tools/rulesets.sh check`: exit 0.
- `doctor.sh --markdown --run-probes`, inside the issue container: `commit-signing` ✅; `gate` ⚠️
  `host-only checks skipped inside a container`, with no `runner "host"` warning; no Docker here.

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| 1. Three suites `container`, none `host` | met | `.codeo/config.json`; `tests/repo-config.test.sh`; 0 host suites by `jq` |
| 2. No `shellcheck` host preflight | met | `.codeo/config.json`; `tests/repo-config.test.sh` |
| 3. Doctor `gate` ✅ and `commit-signing` ✅ | not yet checkable — the `gate` row is host-only | `commit-signing` ✅ here; `gate` needs the gatekeeper |
| 4. Suites pass inside containers | not yet checkable — no Docker here | needs `bash tests/gate-container-real.sh` on a gatekeeper |
| 5. Ruleset file matches `25344511` | met | `gh api` diff: only the live empty `required_reviewers: []` is absent; `tools/rulesets.sh check` exit 0 |
| 6. Existing tests pass | met | the three commands above |

The engineer ran criteria 3 and 4 during implementation (`implement.md` Q3), and nothing outside
`.codeo/` has changed since. That run is not evidence from this pass, so the next round needs it
again.

#### Documentation

`docs/gate.md` matches the change. `docs/configuration.md` and `docs/troubleshooting.md` use the
`shellcheck` preflight as a generic example and stay true. `CONTRIBUTING.md` does not (F1).

#### Findings

- **F1 — blocking — `/codeo:plan`'s.** `CONTRIBUTING.md` line 77 says this repository's doctor
  `gate` row fails when `shellcheck` is missing or not the pinned version. Both came from the removed
  preflight, so both are now false. It also omits `docker`, which the row now requires, and
  contradicts `docs/gate.md`. No plan task names the page, so `/codeo:implement` may not edit it.
  The new plan round needs a task for it and `CONTRIBUTING.md` in the footprint's `files:`.
- **F2 — non-blocking — `/codeo:plan`'s.** The removed preflight was the gate's only check that
  `shellcheck` is 0.11.0; the image installs it from apt unpinned, so line 71's statement that a
  newer release cannot fail a pull request is no longer guaranteed by the gate. The issue requires
  removing the preflight.

Not a finding, predates this change: line 77 and `docs/release-checklist.md` also say the default
branch requires 0 approvals, while the ruleset requires 1. Worth correcting in the same edit.

**Verdict: back to `/codeo:plan`.**

## Log

- 2026-12-28 — round 1: back to plan (F1) · cost: codeo 1.13.2 · 8m · opus-5-6 462k in + 1.7M cached / 12k out · sonnet-5-6 47k in + 1.8M cached / 6k out ·  · time: model 4m01s · tools 2m04s · network 2m06s · engineer 0m00s · idle 0m00s · wall 8m11s · on linux-x86_64
