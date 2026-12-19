# Issue #362 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/362 |
| Branch | `feat/362-spike-record-how-antigravity-agy` |
| Updated | 2026-12-19 |

## Where this stands

Round 1 is written: two blocking findings in the findings document (a `confirmed` verdict resting on half its assumption, and a Key Requirement sub-item neither recorded nor declared unrecorded). Back to `/codeo:implement`.

## Questions

None.

## Notes

None.

## Outcome

### Round 1 — 2026-12-19

Graded base: 6a97f68e6ac4c8fb85fae70905be96bc7b7aae5e

Sync: `sync-main: the branch already contains origin/main` (exit 0). Overlap: `overlap.sh 362` printed nothing (exit 0); `overlap.sh --outside 362` printed nothing (exit 0).

Scope (`scope.sh origin/main HEAD`):

```
scope: suite shell needed for unclassified paths:
  .codeo/362/implement.md
  .codeo/362/init.md
  .codeo/362/issue.md
  .codeo/362/plan.md
  changelog.d/362.md
suite.shell=true
```

No `deploy=` line: no shared environment is configured.

**Build.** Suite `shell`, build `true`: exit 0.

**Suite.** `bash tests/run.sh` (whole suite, `shell`), exit 1:

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
failed: review.test.sh
```

No other file failed, `agy-spike-fixtures.test.sh` included. The same case fails identically on a clean worktree of `origin/main` at 6a97f68 (`bash tests/review.test.sh`: `FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]`, `1 case(s) failed`), and this diff touches neither `scripts/review.sh` nor `tests/review.test.sh`: pre-existing, not a finding against this change. The reviewer separately ran `bash tests/run.sh agy-spike-fixtures`: `all cases passed`, no live model call; `shellcheck` on both new scripts clean.

**Rules.** No invariants file; `overlay.sh qc invariants-extra` exit 3 (none); `overlay.sh qc wiki-rules` exit 3 (conventions of the existing pages).

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Every Key Requirements item has a fixture or a stated reason it could not be recorded | not met — item 1's "native discovery vs `agy plugin install` staging" and claude-side loading of the dual layout are neither recorded nor listed as not recorded (F2) | `spike-capture.sh:218-226` (claude side is `claude plugin validate` only); findings "What could not be recorded and why" |
| 2 | Capture script: repo root, refuses without `agy usage`/`timeout`/`jq`, sends no repo content, isolates global installs, removes what it created | met | `need_tools`, `signin_gate`, `in_iso`/temporary `HOME`, temporary `CLAUDE_CONFIG_DIR`, exit trap in `tests/fixtures/agy/spike-capture.sh`; pinned by `tests/agy-spike-fixtures.test.sh` (passes) |
| 3 | Findings mark every assumption confirmed / different / not possible, citing fixture and exact version | not met — A12 is `confirmed` while its "ignored" half is not recorded; A13's `confirmed` leans on evidence that does not prove `/codeo:qc` invocation (F1) | findings rows A12, A13 against `spike-skills-result.txt` |
| 4 | A recommendation per on-hold item: file as written / rewrite / drop, with reason | met | findings "Recommendations": five items, each with a verdict and reason |
| 5 | Suite pins the new fixtures' shapes; `bash tests/run.sh` passes with no live call | met — for this change: the shape pins pass with stubs; the one whole-suite failure (`review.test.sh`) fails identically on `origin/main` | suite output above; `result_shape` and the JSON sample checks in `tests/agy-spike-fixtures.test.sh` |
| 6 | No product code, plugin package or backend | met | `git diff origin/main...HEAD --name-only` lists nothing under `scripts/`, `lib/`, `hooks/` or `skills/` |

**Documentation.** The plan names the findings document, `tests/fixtures/agy/README.md`, one sentence in `docs/review-engine.md` and `changelog.d/362.md`; all four are in the diff. `docs/review-engine.md` gains one present-tense sentence linking the findings. The README's `## The spike capture` says something untrue in one place (F3).

**Review** (independent, `superpowers:requesting-code-review`, opus; criteria from `init.md`, diff `6a97f68..25dc71c`, `.codeo` excluded). Its assessment: "Ready to merge? With fixes". Its findings are F1-F2 and F3-F13 below.

**Findings.**

- **F1 — blocking — `/codeo:implement`.** `docs/plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md` row A12 has the verdict `confirmed` for "ignored, not rejected", while its own text says only "not rejected" is recorded and "ignored" is not (`spike-skills-result.txt`: "not rejected, effect not observable"). A reader of the Verdict column takes "ignored" as established. A13 has the same shape: `confirmed`, while `/codeo:qc` itself is not recorded and a plain `/probe` ran its script with nothing expanded, so only the `expanded [spike-probe:probe]` evidence shows skill invocation. Change: split A12 into "not rejected: confirmed" and "ignored: not recorded" (or mark it `not recorded` with the partial result in the text), and say in A13's verdict what it rests on. The plan's own rule (facts only from fixtures, a claim without one is not recorded) already requires this, so it is the implementer's.
- **F2 — blocking — `/codeo:implement`.** Key Requirement 1 asks how agy discovers a plugin natively vs `agy plugin install` staging, and how both manifests coexist. The capture runs only `agy plugin validate`/`install`; the claude key `claude-dual-discovery` is `claude plugin validate` (records "Validation passed with warnings" without the warnings) and never loads the layout. Neither gap is in "What could not be recorded and why", and A2 reads "confirmed … agy reads the root `plugin.json`, claude the `.claude-plugin/` one", which validation alone does not show. Change: list native discovery and claude-side loading as not recorded, and soften A2 to "validates under both; discovery and loading not recorded" (or record the warnings). Documentation-only.
- **F3 — non-blocking — `/codeo:implement`.** `tests/fixtures/agy/README.md:104` says "A probe that timed out or failed twice is written `not-recorded`"; `spike-capture.sh` (`probe_rc`, ~line 199) retries only timeouts and records a single non-zero `validate`/`install` exit as the answer. Reword to match.
- **F4 — non-blocking — `/codeo:implement`.** `spike-hooks-result.txt` lines 6 and 7 are cut mid-word by `rec`'s 300-character cap; the findings disclose only the events line. `rec_long` exists for such keys.
- **F5 — non-blocking — `/codeo:implement`.** Findings A15 says token fields are "on model-response lines"; the fixture says 2 of 3.
- **F6 — non-blocking — `/codeo:implement`.** A16's "a plan-mode Write goes to a plan file" is fixed text in `spike-capture.sh` (~line 1488); the `find` over both the plans directory and the work directory cannot tell which matched.
- **F7 — non-blocking — `/codeo:implement`.** Some `cleanup:` values are fixed text (`spike-env-result.txt` says "workspace hooks and skill" though the plugin form ran); the README's "`~/.gemini/config/` is never written" is unverified for the `--print` runs in the real `HOME`.
- **F8 — non-blocking — `/codeo:implement`.** `cleanup()` (`spike-capture.sh` ~line 62) matches `<uuid>.db` only, so `<uuid>.db-wal`/`-shm` side files would stay in `conversations/`.
- **F9 — non-blocking — `/codeo:implement`.** The interactive line inherits the transcripts run's `agy-version:` and `date:` although it was captured separately.
- **F10 — non-blocking — `/codeo:implement`.** A16 and the symmetric-review recommendation leave implicit that, by default, `claude -p --tools "" --permission-mode plan` ran a project's SessionStart hook and listed its project skill (`untrusted-input-hooks: default: hook marker yes, project skill listed yes`): the direct answer to "can untrusted input trigger hooks".
- **F11 — non-blocking — `/codeo:implement`.** "agy transcripts: file as written" is generous given the separate subagent transcript with different keys and token fields on 2 of 3 model lines; "rewrite (name these)" fits the record better.
- **F12 — non-blocking — `/codeo:implement`.** The stub tests leave the real `claude` on `PATH`, so `finish` runs `claude --version` (local, no network).
- **F13 — non-blocking — `/codeo:implement`.** Copied OAuth credentials refreshed inside the temporary `HOME`/config dir are discarded with it; if the provider rotates refresh tokens the engineer's stored token could go stale. One README line.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-19 — round 1: back to /codeo:implement (F1, F2 blocking) · cost: codeo 1.4.0 · 31m · opus-5-5 412k in + 7.6M cached / 37k out · time: model 1m42s · tools 29m06s · network 0m01s · engineer 0m00s · idle 0m00s · wall 30m49s · on linux-x86_64
