# Issue #309 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/309 |
| Branch | `docs/309-tighten-wording-notes-left-over` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Round 2 graded the merged tree (`bfca289`): no blocking finding. F1 from round 1 (the conflict with `origin/main`) is fixed; four non-blocking wording notes (F2-F5) are recorded below. Clear, forward to `/codeo:close`.

## Questions

None.

## Notes

- `origin/main` gained #314 (`16e5836`, removes the empty `.PP` in the man page's ENVIRONMENT section and stamps the managed files to 28) and #310 (`6207949`, rulesets) since this branch was cut. This branch stamps the same files 28 then 29, hence the conflict.

## Outcome

### Round 1 — 2026-12-08

**Commands.**

`bash .../scripts/sync-main.sh --abort-on-conflict` — exit 2:

    sync-main: conflict: .devcontainer/codeo
    sync-main: conflict: .devcontainer/codeo.1
    sync-main: conflict: templates/containers.manifest
    sync-main: conflict: templates/containers/.devcontainer/codeo
    sync-main: conflict: templates/containers/.devcontainer/codeo.1

`git log --oneline HEAD..origin/main`:

    16e5836 fix: remove the empty .PP in the codeo man page's ENVIRONMENT section and check for it without a renderer (#314) (#320)
    6207949 fix: apply the checked-in rulesets so doctor's ruleset-review, ruleset-bypass and ruleset-branches pass (#319)

`origin/main`'s `templates/containers/.devcontainer/codeo.1` stamp: `codeo-template: 28`; this branch's: `29`. `origin/main` also changed `tests/manpage.test.sh` (+37/-1), which merged without a conflict but must be re-checked beside this branch's three new assertions.

`overlap.sh 309` printed nothing (exit 0). `scope.sh origin/main HEAD`: `suite.shell=true`. No build, suite, criterion or review ran: the pass stopped at step 2.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Each sentence named above reads correctly against the code it describes, with the code location checked. | not yet checkable — pass stopped at step 2 | — |
| No behaviour changes; only docs, the man page template if it carries the sentence, and any test that pins a changed sentence. | not yet checkable — pass stopped at step 2 | — |
| `bash tests/run.sh` passes apart from failures that exist on the base commit. | not yet checkable — pass stopped at step 2 | — |

**Documentation check.** Not reached.

**Findings.**

- F1 — blocking, `/codeo:implement`'s: the branch does not merge with `origin/main`. The five generated or managed files above conflict because #314 restamped them (to 28) after this branch's Task 5 and fix commit restamped them (28, then 29). Resolve by merging `origin/main` (`sync-main.sh`), taking `origin/main`'s side of the conflicted managed files, re-applying this branch's one-line edit to `templates/containers/.devcontainer/codeo.1` (the `CODEO_OWNER` entry) on top of #314's version, then running `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force` for the next stamp (29), and checking `tests/manpage.test.sh` holds both #314's new case and this branch's three assertions. Never hand-edit the generated files. The plan's Global Constraints foresaw this ("whichever pull request merges second rebases, re-runs the three commands above and takes the higher stamp").

No issue filed.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-08

Graded base: 16e5836508ba2955f77316c0290527390f6f36bd

**Commands.**

- `sync-main.sh --abort-on-conflict` — exit 0: `sync-main: the branch already contains origin/main` (so no `Behind:` line and no `also changed on` lines).
- `overlap.sh 309` — nothing printed, exit 0. `overlap.sh --outside 309` — nothing printed, exit 0 (every changed path is in the plan's footprint).
- `scope.sh origin/main HEAD` — exit 0: `scope: suite shell needed for unclassified paths:` `.codeo/309/*.md`, `changelog.d/309.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, then `suite.shell=true`.
- Build: the `shell` suite's `build` is `true` — exit 0.
- Suite: `bash tests/run.sh` (the `shell` suite's whole `test`) — exit 0, final line `all cases passed`. No failure, so none exists on the base either (#314 removed the empty `.PP` that failed `manpage.test.sh` on the earlier base).
- `bash tools/man-embed.sh --check` — exit 0 (run in the implement round and re-run by the reviewer); `bash scripts/containers.sh --check` — exit 0.
- `qc/invariants-extra` and `qc/wiki-rules` overlays: exit 3 (none). No invariants file and no `wiki` module are configured. No shared environment is configured, so step 9 does not apply.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Each sentence named above reads correctly against the code it describes, with the code location checked. | met | the independent review and my own diff reading: F13/F16 prefixes (`docs/troubleshooting.md:58` against the four `die` functions, `.devcontainer/codeo:1586/1633/1840`, `codeo-container.sh:772/812/837`, `pool_holder` `.devcontainer/codeo:1259-1290`, `codeo-pool.sh:418-455`); F17 qualifier and Docker check (`.devcontainer/codeo:1521-1524`, `codeo-container.sh` `require_docker` before `owner_raw`); F18/F19 (`skills/init/SKILL.md` step 3 `:98-105`, step 6 `:235-241`); F20 (`codeo-serve.sh:722-731`); F21 (`codeo-serve.sh:692-709`, `serve.known_hosts` written at `:623`). Four non-blocking imprecisions are recorded as F2-F5. |
| No behaviour changes; only docs, the man page template if it carries the sentence, and any test that pins a changed sentence. | met | `git diff origin/main...HEAD --stat`: docs pages, `.devcontainer/README.md`, the man page template and its generated copies, three assertions in `tests/manpage.test.sh`, `changelog.d/309.md`, the plan and the dossiers. The diff of `.devcontainer/codeo` and the template `codeo` is the embedded man page and the stamp only (`# codeo-template: 56` to `57`, one line of the embedded page). No script body changed. |
| `bash tests/run.sh` passes apart from failures that exist on the base commit. | met | the run above: exit 0, `all cases passed`. |

**Documentation check.** The pages the plan names are the deliverable and were read against the code (above). No issue number and none of "now", "no longer", "yet", "still" in the added page text (checked on the word-level diff of the five pages). No page still carries a corrected sentence in its old form (`grep` for `leaves only the volume`, `whoever runs it`, `whether serve.conf records the login`, `saved the sandbox as the default)` over `docs/`, the READMEs and the man page template matches only `docs/plans/`, which describe the change). The plan's claim that the change moves no other page holds: `docs/uninstalling.md:57` and `.devcontainer/README.md:501` describe a logged-in uninstall and do not contradict the new sentences.

**Independent review** (opus, `QC review:`): no Critical or Important finding; "Ready to merge? With fixes (all optional/minor)". Its minor points, classified:

- F1 (blocking in round 1) — fixed by `f1d4e1d` (merge of `origin/main`, the five managed files resolved, stamp 29); the grading above is on the merged tree.
- F2 — non-blocking, `/codeo:plan`'s: `docs/quickstart.md:62` still says nothing about what `serve uninstall` leaves, so the issue's F21 text ("the README and `docs/quickstart.md` say…") is met for the README only. The plan recorded this on purpose (`.codeo/309/plan.md`, Notes: the quickstart line lists what was removed and never claimed anything about what is left) and nothing on the page is false.
- F3 — non-blocking, `/codeo:plan`'s: `docs/troubleshooting.md:105` says anyone but the assignee "stops at its assignee check (step 3), naming the assignee". When the winner's `assignee-add` failed (`skills/init/SKILL.md:295`) the issue has no assignee, step 3 passes and the run stops at step 6 on `claim.sh`'s line instead. It stops either way; the sentence is imprecise in that rare case only.
- F4 — non-blocking, `/codeo:implement`'s: `changelog.d/309.md:4` says `home`, `issue` and `shell home` "check Docker first", without the pages' "`issue` unless it starts a sandbox".
- F5 — non-blocking, `/codeo:plan`'s: `docs/setting-up.md:98`, "a `serve.conf login:` line only when `serve.conf` records no login or one other than…", could be read as covering a missing `serve.conf`; the same sentence reports `serve.conf` presence separately, and no line is printed then (`codeo-serve.sh:722`).

Earlier minors parked at the implement round and left standing (`implement.md`, "Rulings"): "leaves the volume" is exact for the no-login case it describes; `troubleshooting.md:58` lists `codeo-container:` for `issue` and `shell home` without the sandbox qualifier. The reviewer also set aside, as outside the named sentences: the code comment `codeo-serve.sh:697` ("no login leaves only the volume"), `docs/uninstalling.md:57` and `.devcontainer/README.md:501` (full uninstall, not changed here), `codeo done <N>` reaching `pool_holder`, and the `init.test.sh` host-image failure (out of scope per the issue). No issue filed.

None of F2-F5 blocks the merge, and on their own they send nothing back.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-08 — round 1: stopped at step 2 (conflict with origin/main in 5 managed files), sent back to /codeo:implement · cost: codeo 1.1.0 · 0m · opus-5-5 253k in + 564k cached / 3k out
- 2026-12-08 — round 2: graded the merged tree, build and suite exit 0, review clear with four non-blocking notes · cost: codeo 1.1.0 · 11m · opus-5-5 396k in + 3.2M cached / 17k out · sonnet-5-5 310k in + 2M cached / 5k out
