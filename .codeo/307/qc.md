# Issue #307 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/307 |
| Branch | `fix/307-make-tests-init-test-sh` |
| Updated | 2026-12-07 |

## Where this stands

Round 1 is written: clear. Q1 is answered (the engineer defers filing the manpage issue to `/codeo:triage`), so criterion 4 stays untestable until the issue exists and does not block. Next: `/codeo:close`.

## Questions

### Q1 — Criterion 4 needs the `manpage.test.sh` failure listed in #307. Is the issue filed, and how should this round treat it?

**Why it matters:** criterion 4 reads "`bash tests/run.sh` ends `all cases passed` in the dev container, or any remaining failure is listed in the issue". This pass ran the whole suite: it ends `failed: manpage.test.sh` (`mandoc: .devcontainer/codeo.1:191:2: WARNING: skipping paragraph macro: PP empty`), and #307 does not list it, so the criterion is *not met* as it stands. Everything else is clear, so the answer decides the route: with the number and the comment done, this round is clear and goes to `/codeo:close`; otherwise it is a blocking finding owned by `/codeo:implement` (plan Task 3), which cannot finish without a number only you can obtain (`/codeo:issue` runs in a home checkout).
**Options:**
- **Filed and listed** — give the issue number and say the comment is posted on #307; I re-check it with `gh issue view 307` and clear the round.
- **Back to implement** — send the round back for Task 3; file the issue first so `/codeo:implement` has the number.
- **Treat as post-merge** — accept criterion 4 as untestable-as-written until the issue exists, with the plan's Task 3 left to `/codeo:triage`. Not recommended: the criterion has an explicit way to be met.

**Answer:**
Add to triage and we'll file later (engineer, in the conversation, 2026-12-07): treat as post-merge; the manpage issue is filed later, through `/codeo:triage`.

## Notes

- 2026-12-07 — later work, no issue yet: `tests/manpage.test.sh` fails at base and on this branch (`mandoc: .devcontainer/codeo.1:191:2: WARNING: skipping paragraph macro: PP empty`; an empty `.PP` before a `.TP` in the ENVIRONMENT section, from #292, in `.devcontainer/codeo.1` and its template `templates/containers/.devcontainer/codeo.1`). The engineer deferred filing it to `/codeo:triage` (Q1); #307 should then list its number (plan Task 3).

## Outcome

### Round 1 — 2026-12-07

Graded base: ecbe9ceaaac68ae6648393b578ff500240fb422a

Commands run this pass, with real output:

- Sync: `sync-main: the branch already contains origin/main` (exit 0), run again when the round was written with the same result. `overlap.sh 307` and `overlap.sh --outside 307` print nothing (exit 0).
- Diff: `tests/init.test.sh` +5, `changelog.d/307.md` +3, `docs/plans/2026-12-07-init-test-host-state-307.md` +67, and the `.codeo/307` dossiers. `scope.sh origin/main HEAD`: `suite.shell=true` (needed for the unclassified paths `.codeo/307/*` and `changelog.d/307.md`).
- Build: the `shell` suite's build is `true`, exit 0.
- Suite: `bash tests/run.sh`, whole, exit 1; the last lines are `=== FAIL: manpage.test.sh`, `FAIL case_renders_when_a_renderer_exists: mandoc failed: … .devcontainer/codeo.1:191:2: WARNING: skipping paragraph macro: PP empty`, `failed: manpage.test.sh`. `init.test.sh` is not listed.
- Overlay rules (`invariants-extra`, `wiki-rules`): none (exit 3); no invariants file and no wiki module configured; no shared environment, so no environment block.
- Documentation: the plan moves no page, and that holds: the diff changes a test and adds a changelog fragment, and no documented behaviour. `changelog.d/307.md` follows `CONTRIBUTING.md`'s format.
- Independent review (opus): Critical none, Important none, one Minor (F1).

| Criterion | Verdict | Settled by |
|---|---|---|
| `bash tests/init.test.sh` passes in the dev container on `main` with no `codeo home --rebuild` | met | `init.test.sh` is absent from the failures of this pass's full-suite run; the review ran it on this branch and read `all cases passed`, and the pre-change test exits 1 with the `image` row |
| `bash tests/init.test.sh` passes on a host whose image was built from the current Dockerfile | met | the masking (`tests/init.test.sh:36`) removes the image row on any host, so the result does not depend on the image; the review read the code that way. Not reproduced on a second host |
| A fail line outside the intended set still fails the case | met | the count of exactly 8 and its three conditions are unchanged in the diff (`tests/init.test.sh:83`); the new guard at line 84 fails on any image row |
| `bash tests/run.sh` ends `all cases passed`, or any remaining failure is listed in the issue | untestable — the suite ends `failed: manpage.test.sh` and #307 cannot list it until that issue is filed; the engineer deferred filing to triage (Q1) | the full-suite run above |

Findings:

- F1 (non-blocking, `/codeo:implement`'s) — `tests/init.test.sh:33-34`: the comment says the container's image "never matches" the scratch project's Dockerfile; that holds only in a container `codeo-container.sh` built with a recorded hash (elsewhere doctor prints no row, or `ok image: cannot verify`). The fix is right in every case; only the wording overstates. Not worth a round on its own.
- F2 (non-blocking, the engineer's) — criterion 4: `manpage.test.sh` is not listed in #307. Filing it is deferred to `/codeo:triage` (Q1); plan Task 3 follows once the issue exists. It does not touch what this change builds.

No issue was filed by this pass: `/codeo:issue` is refused in this checkout (role `issue:307`), and the finding is recorded under `## Notes` for triage.

Blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-07 — Q1 raised; the pass is graded up to the verdict · cost: codeo 1.1.0 · 12m · opus-5-5 243k in + 1.2M cached / 7k out · sonnet-5-5 27k in + 565k cached / 4k out
- 2026-12-07 — Q1 answered; verdict written: clear · cost: codeo 1.1.0 · 23m · opus-5-5 243k in + 1.2M cached / 7k out · sonnet-5-5 32k in + 1.2M cached / 7k out
