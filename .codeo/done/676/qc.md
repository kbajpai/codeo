# Issue #676 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/676 |
| Branch | `fix/676-doctor-do-not-fail-ruleset` |
| Updated | 2026-12-27 |

## Where this stands

Round 3 is clear. Next: `/codeo:close`.

## Questions

### Q1 — How does #676 proceed beside #665, which overlaps on `changelog.d/676.md` and `glob:changelog.d/**`?

#665: branch `fix/665-close-codeo-docs-docs-branch`, assignee kbajpai, at plan (waiting for `/codeo:implement`).

**Why it matters:** sequencing or re-scoping stops this pass.
**Options:** proceed and coordinate · sequence after #665 · re-scope.

**Answer:**
Proceed and coordinate (asked in the conversation, 2026-12-26).

### Q2 — How does #676 proceed beside #677, whose `changelog.d/677.md` falls under `changelog.d/**`?

#677: branch `fix/677-gate-cannot-merge-solo-repository`, assignee kbajpai, at qc (waiting for `/codeo:close`). `overlap.sh` printed `677	changelog.d/677.md`.

**Why it matters:** sequencing or re-scoping stops this pass.
**Options:** proceed and coordinate · sequence after #677 · re-scope.

**Answer:**
Proceed and coordinate (asked in the conversation, 2026-12-27).

## Outcome

### Round 1 — 2026-12-26

Graded base: a624fb84d01cf99a61970b5455cde831dc79bdc4

**Overlap.** `overlap.sh` printed `665	changelog.d/676.md` and `665	glob:changelog.d/**` (Q1: proceed and coordinate).

**Scope.** `scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true` (needed for unclassified paths). `overlap.sh --outside 676` printed nothing.

**Commands.** Each suite's `build` is `true` and exited 0.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash tests/run.sh` | exit 1 — `failed: authz.test.sh manpage.test.sh worktree-pool.test.sh` |
| `bash tests/mac-check.sh` | exit 1 — `failed: worktree-pool.test.sh`, `mac-check: suites FAILED`; run in the Linux container, not on a Mac |
| `bash tests/run.sh authz manpage worktree-pool` on a clone at `a624fb84` | exit 1 — the same three files, with the same failure lines |

The failures predate this change. Cause (Phase 1 only): `worktree-pool` — `role.sh` sees the container marker files and reads the test's `codeo-alice-…-42` folder as `stray`; `manpage` — `mandoc -T lint` reports STYLE lines longer than 80 bytes in the two `codeo.1` files; `authz` — `tools/release.sh --dry-run` as an sde exits 0, cause not established. None is in a file this branch changes. They are load-bearing: `codeo gate` runs the same suites.

| Criterion | Verdict | Settled by |
|---|---|---|
| Solo repository, local mode, 0 approvals: `ruleset-review` does not fail and doctor can exit 0 | met | `doctor_ruleset_review_solo_local`, first two runs (`tests` suite, `doctor-3.test.sh` passed) |
| Multi-developer repository, local mode, 0 approvals: still fails | met | same test, two-writer and second-page runs |
| `github` mode behaves as before | met | same test, last run; guard at `scripts/doctor.sh:1108` |
| Tests cover these, and `docs/troubleshooting.md` describes the rule | met | same test; `docs/troubleshooting.md:436` |

**Documentation check.** `docs/troubleshooting.md:436` and `changelog.d/676.md` match the code. `docs/skills.md:408` and `docs/configuration.md:131` still say the base branch must require review, with no exception (F2).

**Findings.** Independent review on opus; the reviewer's verdict was "with fixes".

- F1 (blocking, `/codeo:plan`) — `scripts/doctor.sh:1108` excludes only an explicit `gate.requireApproval: true`. `scripts/gate.sh:171-186` also turns approval on when the key is unset and `.github/rulesets/default-branch.json` requires at least 1 approval with empty `bypass_actors`, the shape of `templates/rulesets/default-branch.json`. A solo adopter with that file and 0 approvals live gets `ok ... none needed` while `codeo gate run` refuses each unapproved pull request; doctor's own `gate` row (`scripts/doctor.sh:1368-1373`) applies the automatic rule. The code does what the plan says; the plan's condition is wrong. No test covers the case.
- F2 (non-blocking, `/codeo:plan`) — `docs/skills.md:408` and `docs/configuration.md:131` describe the review requirement without the exception; the plan named neither. `docs/skills.md` is also in #665's footprint.
- F3 (non-blocking, `/codeo:plan`) — a non-boolean `gate.requireApproval` (`"true"`) passes the `!= true` test, while `gate.sh` rejects the value.
- F4 (non-blocking, `/codeo:implement`) — in `doctor_ruleset_review_solo_local` the code-owner case would also pass with `report ok`, since text output prints `unverified` as `ok`.

Outside the diff, once: the `CONTRIBUTING.md:77` paragraph on the local merge queue is stale.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-26

Graded base: a624fb84d01cf99a61970b5455cde831dc79bdc4

Graded head: 34e824f57a7ce3c64dcfae1abad96060c60ef98e. `overlap.sh 676` and `overlap.sh --outside 676` printed nothing.

**Scope.** `scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.

**Commands.** Each suite's `build` exited 0.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash tests/run.sh` | exit 1 — `failed: authz.test.sh manpage.test.sh worktree-pool.test.sh` |
| `bash tests/mac-check.sh` | exit 1 — `failed: worktree-pool.test.sh`; run in the Linux container, not on a Mac |
| `bash tests/run.sh authz manpage worktree-pool` on a clone at `a624fb84` | exit 1 — the same three files, with the same failure lines |

The three failures happen on the base commit too and are in no file this branch changes. They are load-bearing: `codeo gate` runs the same suites.

| Criterion | Verdict | Settled by |
|---|---|---|
| Solo repository, local mode, 0 approvals: `ruleset-review` does not fail and doctor can exit 0 | met — except where the gate itself requires an approval, where the row fails by design | `doctor_ruleset_review_solo_local`, the `ok` cases with exit 0; `scripts/doctor.sh:1141-1147` |
| Multi-developer repository, local mode, 0 approvals: still fails | met | same test, two-writer and second-page cases |
| `github` mode behaves as before | met | same test, last case; `scripts/doctor.sh:1130` |
| Tests cover these, and `docs/troubleshooting.md` describes the rule | met | same test; `docs/troubleshooting.md:436` |

**Documentation check.** The pages the plan named say what the code does, apart from G2-G4. `docs/setting-up.md` was not named and is now incomplete (G1).

**Round 1 findings.** F1 (blocking in round 1) — fixed by 5af10d09. F2 — fixed by 902070b6. F3 — fixed by 5af10d09. F4 — fixed by 5af10d09.

**Findings.** Independent review on opus: no critical or important defect; its verdict was "with fixes", for G1, G2 and G4.

- G1 (non-blocking, `/codeo:plan`) — `docs/setting-up.md:81` and `:213` say `ruleset-review` fails until the base branch requires a reviewed pull request, with no exception.
- G2 (non-blocking, `/codeo:plan`) — `docs/skills.md:408` omits `ruleset-review` from the rows that can be ⚠️, and `docs/skills.md:408` and `docs/configuration.md:131` state the exemption without its 0-approval and gate conditions (the linked entry has them).
- G3 (non-blocking, `/codeo:plan`) — `scripts/doctor.sh:1143-1144`: the code-owner warning says owned files are blocked even with no CODEOWNERS file.
- G4 (non-blocking, `/codeo:plan`) — `docs/troubleshooting.md:436` offers `gate.requireApproval: false` as a fix without saying it only clears the row with one writer.
- G5 (non-blocking, `/codeo:implement`) — no test asserts the `gate` row for a `null` key or a symlinked ruleset file.

**Verdict: clear — forward to `/codeo:close`.**

### Round 3 — 2026-12-27

Graded base: a624fb84d01cf99a61970b5455cde831dc79bdc4

Graded head: ca600fd3c4574a8e5da8202c51cb675631d78cb4. Since round 2's graded head only dossier files changed. `overlap.sh 676` printed `677	changelog.d/677.md` (Q2: proceed and coordinate); `overlap.sh --outside 676` printed nothing.

**Scope.** `scope.sh origin/main HEAD` printed `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true` (needed for unclassified paths).

**Commands.** Each suite's `build` is `true` and exited 0.

| Command | Result |
|---|---|
| `bash scripts/containers.sh --check` | exit 0 |
| `bash tools/shellcheck.sh` | exit 0 |
| `bash tests/run.sh` | exit 1 — `failed: authz.test.sh manpage.test.sh worktree-pool.test.sh` |
| `bash tests/mac-check.sh` | exit 1 — `failed: worktree-pool.test.sh`, `mac-check: suites FAILED`; run in the Linux container, not on a Mac |
| `bash tests/run.sh authz manpage worktree-pool` on a clone at `a624fb84` | exit 1 — the same three files, with the same failure lines |

The three failures happen on the base commit too and are in no file this branch changes. Causes are recorded in round 1.

| Criterion | Verdict | Settled by |
|---|---|---|
| Solo repository, local mode, 0 approvals: `ruleset-review` does not fail and doctor can exit 0 | met — except where the gate itself requires an approval, where the row fails by design | `doctor_ruleset_review_solo_local` (`doctor-3.test.sh` passed), the `ok` cases with exit 0 |
| Multi-developer repository, local mode, 0 approvals: still fails | met | same test, two-writer and second-page cases |
| `github` mode behaves as before | met | same test, last case |
| Tests cover these, and `docs/troubleshooting.md` describes the rule | met | same test; `docs/troubleshooting.md:436` |

**Documentation check.** `docs/troubleshooting.md` and `changelog.d/676.md` match the code. Other pages are incomplete (H3-H5).

**Gate failure (`close.md` round 2).** Not a finding against this diff: it comes from the gate's remote Linux path (`implement.md` round 3, Q1). This pass did not run the gate.

**Findings.** Independent review on opus: no critical or important defect; its verdict was "Yes".

- H1 (non-blocking, `/codeo:implement`) — `scripts/doctor.sh:1135`: the cause is the first line of merged stdout and stderr, so a read that fails after page 1 prints collaborator JSON as the cause. The row still fails. The reviewer showed it with a stubbed `gh`.
- H2 (non-blocking, `/codeo:implement`) — no test asserts the `gate` row for a `null` key or a symlinked ruleset file (G5 in round 2); putting the old condition back leaves `doctor-3.test.sh` passing.
- H3 (non-blocking, `/codeo:plan`) — `docs/setting-up.md:81` and `:213` state no exception (G1 in round 2).
- H4 (non-blocking, `/codeo:plan`) — `docs/skills.md:408` omits `ruleset-review` from the rows that can be ⚠️, and `:412` does not mention the collaborator read (partly G2 in round 2).
- H5 (non-blocking, `/codeo:plan`) — `docs/gate.md:81` says `ruleset-review` stays enforced under committed `local`, with no solo exception.

G2's other half and G3, G4 from round 2 stand unchanged, all non-blocking.

**Verdict: clear — forward to `/codeo:close`.**


## Log

- 2026-12-26 — round 1: back to plan (F1) · cost: codeo 1.12.0 · 9m · opus-5-6 330k in + 1.4M cached / 11k out · sonnet-5-6 56k in + 1.7M cached / 6k out · time: model 8m57s · tools 0m08s · network 0m02s · engineer 0m03s · idle 0m00s · wall 9m10s · on linux-x86_64
- 2026-12-26 — round 2: clear · cost: codeo 1.12.0 · 8m · opus-5-6 462k in + 1.2M cached / 13k out · sonnet-5-6 36k in + 1M cached / 3k out · time: model 8m26s · tools 0m05s · network 0m01s · engineer 0m00s · idle 0m00s · wall 8m32s · on linux-x86_64
- 2026-12-27 — round 3: clear · cost: codeo 1.12.0 · 9m · opus-5-6 456k in + 2.1M cached / 17k out · sonnet-5-6 64k in + 1.3M cached / 3k out · time: model 9m01s · tools 0m08s · network 0m01s · engineer 0m04s · idle 0m00s · wall 9m14s · on linux-x86_64
