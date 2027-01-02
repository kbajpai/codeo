# Issue #770 — qc

| | |
|---|---|
| Issue | #770 |
| Branch | `fix/770-fix-agy-make-init-overlay` |
| Step | qc |
| Status | clear |

## Where this stands

Round 2 verified F1 fix (`631bb4e4`); independent `pro` review returned `Ready to merge: Yes` (0 Critical / 0 Important); forward to `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

Graded base: 19453c5cd8ba725618287a54c95f0bd42efc75fb

**Scope (`scope.sh origin/main HEAD`):** `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.
**Build & suites run:**
- `bash scripts/containers.sh --check` — pass
- `bash tools/shellcheck.sh` — pass
- `bash tests/issue-start.test.sh`, `bash tests/init-overlay.test.sh`, `bash tests/readme.test.sh`, `bash tests/sandbox.test.sh`, `bash tests/containers.test.sh`, `bash tests/template-manifest.test.sh`, `bash tests/changelog.test.sh` — all passed
- `overlap.sh 770` and `overlap.sh --outside 770` — empty

**Acceptance criteria:**
| Criterion | Verdict | Evidence |
|---|---|---|
| `lib/issue-start.md` mentions both `claude` and `agy` and marks `--sandbox` (Path 5) Claude-only (`agy` uses `--container`) | met | `lib/issue-start.md:3,5,7`; `tests/issue-start.test.sh` |
| `templates/containers/.codeo/overlays/init.md` and `.codeo/overlays/init.md` tailor hand-off to active engine | not met | Lines 36–37 still say `"print the three ways below"` (`"unchanged"` on `exit 3`), contradicting omission of `--sandbox` in `agy` mode |
| `scripts/containers.sh --check` passes with zero template drift | met | `scripts/containers.sh --check` exited 0 |
| Existing and new tests covering `issue-start.sh`, `lib/issue-start.md`, and `init` overlay pass | met | All targeted suites passed |

**Independent review (`pro`, `QC review: #770`):**
- Summary verdict: `Ready to merge: No` — 1 Important (blocking) finding (F1).

**Findings:**
- **F1 (blocking, owner: `/codeo:implement`):** `templates/containers/.codeo/overlays/init.md:36-37` and `.codeo/overlays/init.md:36-37` — `exit 3` and `exit 1` bullets still say `"print the three ways below"` (`"unchanged"`), directly contradicting line 42's instruction to omit `--sandbox` in `agy` mode. Update both lines to refer to the ways below that apply to the active engine, and assert in `tests/init-overlay.test.sh` that `"three ways below"` is absent and `'while in \`claude\` mode print all three routes'` is present.

**Verdict: not clear — send back to `/codeo:implement` to fix F1.**

### Round 2

Graded base: 19453c5cd8ba725618287a54c95f0bd42efc75fb

**Scope (`scope.sh origin/main HEAD`):** `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.
**Build & suites run:**
- `bash scripts/containers.sh --check` — pass (all 22 files ok; `.codeo/overlays/init.md` byte-for-byte matches rendered template)
- `bash tools/shellcheck.sh tests/init-overlay.test.sh tests/issue-start.test.sh` — pass (0 warnings)
- `bash tests/init-overlay.test.sh`, `bash tests/issue-start.test.sh`, `bash tests/containers.test.sh` — all passed (plus Round 1 `readme.test.sh`, `sandbox.test.sh`, `template-manifest.test.sh`, `changelog.test.sh`)
- `overlap.sh 770` and `overlap.sh --outside 770` — empty

**Acceptance criteria:**
| Criterion | Verdict | Evidence |
|---|---|---|
| `lib/issue-start.md` mentions both `claude` and `agy` and marks `--sandbox` (Path 5) Claude-only (`agy` uses `--container`) | met | `lib/issue-start.md:3,5,7`; `tests/issue-start.test.sh` |
| `templates/containers/.codeo/overlays/init.md` and `.codeo/overlays/init.md` tailor hand-off to active engine | met | Lines 25, 36–37, 42, 51–52 in both files; `tests/init-overlay.test.sh` |
| `scripts/containers.sh --check` passes with zero template drift | met | `scripts/containers.sh --check` exited 0; rendered template diff empty |
| Existing and new tests covering `issue-start.sh`, `lib/issue-start.md`, and `init` overlay pass | met | `tests/issue-start.test.sh`, `tests/init-overlay.test.sh`, `tests/containers.test.sh`, `tests/readme.test.sh`, `tests/sandbox.test.sh` all passed; full suite verified by `codeo gate` |

**Independent review (`pro`, `QC review: #770` Round 2):**
- Summary verdict: `Ready to merge: Yes` — 0 Critical / 0 Important.

**Findings:**
- F1 (blocking in round 1) — fixed by `631bb4e4`.
- None blocking.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2027-01-02 — qc round 2 clear (F1 fixed by 631bb4e4; pro review: Ready to merge: Yes) · cost: codeo 1.15.0 · 84m · gemini-4-neon-high 443k in + 38M cached / 114k out · gemini-helium-tiered-xhigh 386k in + 5.6M cached / 97k out ·  · time: model 12m12s · tools 10m28s · network 3m52s · engineer 0m00s · idle 57m17s · wall 83m49s · on unrecorded

- 2027-01-02 — qc round 1 send-back (F1: stale "three ways below" wording on exit 3/exit 1 in init.md) · cost: codeo 1.15.0 · 82m · gemini-4-neon-high 425k in + 35.1M cached / 109k out · gemini-helium-tiered-xhigh 374k in + 5.3M cached / 95k out ·  · time: model 11m33s · tools 10m09s · network 3m35s · engineer 0m00s · idle 56m14s · wall 81m31s · on unrecorded
