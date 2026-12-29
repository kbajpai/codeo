# Issue #701 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/701 |
| Branch | `chore/701-chore-gate-run-linux-suites` |
| Updated | 2026-12-29 |

## Where this stands

Round 2: clear. All six acceptance criteria are met; the open findings are non-blocking. Next is
`/codeo:close`.

## Questions

None.

## Notes

- The dev container image's unpinned `shellcheck` (F2) is already listed as a follow-up to file in
  `implement.md`.
- Follow-up to file with `/codeo:issue` from `codeo-home`: `CONTRIBUTING.md` says that under `local`
  doctor reads the rulesets only for `ruleset-claims`; `scripts/doctor.sh` judges every `ruleset*` row.
- Follow-up to file with `/codeo:issue` from `codeo-home`: `docs/skills.md` line 408 says the doctor
  `gate` row looks for `shellcheck` and checks its pinned version; `scripts/doctor.sh` has no such probe.
- Follow-up to file with `/codeo:issue` from `codeo-home`: `docs/release-checklist.md` creates the
  default-branch ruleset with 0 approvals and no code-owner review, unlike `default-branch.json`.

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

### Round 2 — 2026-12-29

(after implement.md round 2)

Graded base: d780ecbd1f2a8846ca317e6df5da944436f5e5d7

Head graded: `8f59d49e`. The branch already contained `origin/main`. No overlaps; `overlap.sh
--outside` printed nothing.

#### Commands

- `scope.sh origin/main HEAD`: `suite.containers=true`, `suite.shellcheck=true`,
  `suite.tests=true`, `suite.mac=true`. No `deploy=` line: no environment is configured.
- Build: every suite's `build` is `true`; exit 0.
- `bash scripts/containers.sh --check`: exit 0, every managed file `ok`.
- `bash tools/shellcheck.sh` (0.11.0): exit 0, no findings.
- `bash tests/run.sh`: exit 0, `all cases passed`.
- `bash tests/mac-check.sh`: exit 0, `files 31`, `mac-check: suites ok (110s)`. Run on Linux here,
  not on the Mac.
- `bash tools/rulesets.sh check`: exit 0.
- `diff` of `default-branch.json` against `gh api repos/kbajpai/codeo/rulesets/25344511`: the one
  difference is the live side's empty `required_reviewers: []`.

#### Host evidence

Run by the engineer for this pass, each in a fresh clone of the branch in `/tmp/codeo-701-proof`,
and pasted into the session:

- `bash tests/gate-container-real.sh` on `spark`: `PASS containers`, `PASS shellcheck`, `PASS tests`.
- The same on `linux`: `PASS containers`, `PASS shellcheck`, `PASS tests`.
- `/codeo:doctor --run-probes` on `spark`: `gate` ✅ `local; flock, setsid, git, gh, jq, openssl,
  docker, tar found; studio.lan answers ssh (macMode required)`; `commit-signing` ✅.
- The same on `linux`: `gate` ✅ (`linux pool worker spark ready (linuxMode required)`);
  `commit-signing` ✅; `git-identity` ⚠️ (commit email not verifiable with that token).

`linuxMode required` suppresses the host-suite warning, so the `linux` doctor row alone would not
tell this branch from `main`. The `spark` row does: it lists `docker`, which the row needs only for
a container suite, and it carries no warning.

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| 1. Three suites `container`, none `host` | met | `.codeo/config.json`; 0 host suites by `jq`; `tests/repo-config.test.sh` |
| 2. No `shellcheck` host preflight | met | `.codeo/config.json`; `tests/repo-config.test.sh` |
| 3. Doctor `gate` ✅ and `commit-signing` ✅ | met | host evidence: the `spark` doctor rows |
| 4. Suites pass inside containers | met | host evidence: `gate-container-real.sh` on `spark` and `linux` |
| 5. Ruleset file matches `25344511` | met | the `gh api` diff; `tools/rulesets.sh check` exit 0 |
| 6. Existing tests pass | met | the commands above |

#### Documentation

`docs/gate.md` and `CONTRIBUTING.md` describe the container suites, with the inaccuracies in F2-F4.
`docs/configuration.md` and `docs/troubleshooting.md` use the `shellcheck` preflight as a generic
example and stay true.

#### Review

Independent reviewer on opus: no functional defect; "with fixes" for documentation. It reported that
it could see the pasted host results in its context, so it was not wholly blind to this session; it
did not read the dossiers or the plan.

It graded two statements as important that are not findings here, because `main` already has them
and this change did not alter them: the `ruleset-claims` sentence in `CONTRIBUTING.md`, and
`docs/skills.md` line 408 (generic doctor text, untrue since `f8957a2a` removed the built-in probe).
Both, and its `docs/release-checklist.md` point, are follow-ups under `## Notes`.

#### Findings

- **F1 (blocking in round 1) — fixed by `1baa25dc`.**
- **F2 — non-blocking — `/codeo:plan`'s.** The container image installs `shellcheck` unpinned, so
  `CONTRIBUTING.md`'s statement that a newer release cannot fail a pull request is not guaranteed for
  the local gate. The issue requires removing the preflight.
- **F3 — non-blocking — `/codeo:plan`'s.** `CONTRIBUTING.md`: "nothing in the gate compares that
  version with the pin" is not literally true; `tests/shellcheck.test.sh` compares it and skips on a
  mismatch.
- **F4 — non-blocking — `/codeo:plan`'s.** The `gate` row sentence in `CONTRIBUTING.md` is
  incomplete: `tar` is also needed when `gate.linuxMode` is not `off`, and the row fails when a
  required Linux worker is unavailable.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-28 — round 1: back to plan (F1) · cost: codeo 1.13.2 · 8m · opus-5-6 462k in + 1.7M cached / 12k out · sonnet-5-6 47k in + 1.8M cached / 6k out ·  · time: model 4m01s · tools 2m04s · network 2m06s · engineer 0m00s · idle 0m00s · wall 8m11s · on linux-x86_64
- 2026-12-29 — round 2: clear · cost: codeo 1.13.2 · 9m · opus-5-6 137k in + 672k cached / 9k out · sonnet-5-6 66k in + 2.5M cached / 13k out ·  · time: model 8m36s · tools 0m08s · network 0m01s · engineer 0m00s · idle 0m00s · wall 8m45s · on linux-x86_64
