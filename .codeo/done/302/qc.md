# Issue #302 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/302 |
| Branch | `docs/302-make-codeo-issue-add-how` |
| Updated | 2026-12-08 |

## Where this stands

Round 1 done. The build passes, all six acceptance criteria are met, the independent review found nothing Critical or Important, and the verdict is clear. Two test files fail in the full run; both fail the same way on `origin/main` (Notes). Next: `/codeo:close`.

## Questions

None.

## Notes

- Non-blocking, from the reviewer and this pass: see F1-F5 in Round 1.
- Not this change's, said once: `bash tests/run.sh` lists `codeo-pool.test.sh` and `home-launch.test.sh` as failed (`N sleep process(es) left behind`). In this pass the same two files, run in a clean worktree of `origin/main` (`f95d321`), fail the same way, so the diff does not cause them and no file of theirs is touched. `dossier-check.sh .codeo/302` also reports `issue.md`'s log line with no cost; `issue.md` is `/codeo:issue`'s file from intake, and this pass leaves it alone.

## Outcome

### Round 1 — 2026-12-08

Graded base: f95d3213ce1a2b31ca32afcd2438b5202e2e1b51

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 302`: nothing printed, exit 0. `overlap.sh --outside 302`: nothing printed, exit 0 (no path outside the footprint).

`scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/302/implement.md
  .codeo/302/init.md
  .codeo/302/issue.md
  .codeo/302/plan.md
  changelog.d/302.md
suite.shell=true
```

No shared environment is configured: no `deploy=` line, no `#### Environment` block, no lease.

**Build.** Suite `shell`, build `true`: exit 0.

**Tests.** `bash tests/run.sh`, run whole: every file passed except `codeo-pool.test.sh` and `home-launch.test.sh` (`FAIL t_holder_gives_up_on_a_hung_host_with_exit_5: 2 sleep process(es) left behind`, and four `left behind` cases in `home-launch`), which fail identically on `origin/main` in this pass (Notes). Run by name on the final tree: `skills-doc`, `skills-lint`, `inventory`, `overlay`, `issue-start` and `issue-skill` each print `all cases passed`.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| An issue filed through `/codeo:issue` contains a "How to start this issue" section with the real issue number in every command | met | `skills/issue/SKILL.md` step 6 runs `issue-start.sh add` before the gate; step 7 files `<body with section>` (both create calls), then `fill <N>` and one `PATCH`, only after `fill` exits 0. `tests/issue-start.test.sh` `fill_replaces_the_number_in_the_section_only` checks `/codeo:init #302`, `codeo go 302` and `codeo issue 302 --sandbox` carry the number and the Description's own `<N>` is untouched; `tests/issue-skill.test.sh` pins the order. The skill is prose, so this is proved in those two halves. |
| The section names each start path the docs describe and the Ready-first requirement | met | `lib/issue-start.md`: the Ready-first sentence and paths 1-6 (home container with and without the host service, `codeo go`, `codeo issue` then `codeo shell`, sandbox, no role guard), against `docs/quickstart.md` and `docs/first-workflow.md`; the reviewer checked every command and flag against `codeo help <command>`. |
| A project overlay can replace the section's text; without one, the default text is used | met | `an_overlay_replaces_the_default` and `a_broken_overlay_uses_the_default_and_says_so` in `tests/issue-start.test.sh`. |
| The new extension point is listed in `lib/extension-points.tsv` and documented in `docs/extension-points.md`, and `tests/overlay.test.sh` covers it | met | the `issue start-section` row; `### issue/start-section` in `docs/extension-points.md`; `issue_start_section_is_registered` in `tests/overlay.test.sh` (absent: exit 3; present: the text). `overlay` passes. |
| A test fails if the default section text names a command that `codeo --help` does not list | met | `the_default_names_only_real_commands` runs `check_text` on `lib/issue-start.md`; `the_command_check_sees_a_bad_text` shows it flags a bad command, a bad flag, a missing skill and a missing doc link; the implement round also saw case 8 fail on a mutated default. |
| `docs/skills.md` describes the section, and `tests/skills-doc.test.sh`, `tests/skills-lint.test.sh` and `tests/inventory.test.sh` pass | met | `docs/skills.md` (purpose paragraph, reads-and-writes bullet, non-goal, extension-points bullet); `skills-doc`, `skills-lint` and `inventory` each print `all cases passed`. |

**Documentation.** `docs/skills.md`, `docs/first-workflow.md`, `docs/extension-points.md` and the inventory rule describe what the skill does after the change, with no issue numbers outside `changelog.d/302.md`. The plan names no wiki module, and none is configured. One wording defect in them is F2.

**Project rules.** No invariants document and no further rules from the overlay (exit 3 each).

**Independent review** (reviewer model `opus`, given the acceptance criteria and the range only). Quoted, in plain text: no Critical, no Important; ready to merge with minor fixes. It checked the skill's steps as a model would follow them literally and found the filing and its failure handling safe as written.

**Findings.**
- F1 (non-blocking) — `scripts/issue-start.sh` `fill`, the `tmp=$(mktemp)` line: with an unwritable `TMPDIR`, `fill` exits 1 with mktemp's raw message and not one `codeo:` line as the header promises, unlike `add`, which was hardened. The skill stays safe (no PATCH runs, the retry commands are reported).
- F2 (non-blocking) — `docs/skills.md` (purpose paragraph) and `docs/first-workflow.md` (step 1) say the issue "ends with" the section, and `docs/skills.md` adds "before `Reference`"; the section is before `Reference` when the body has one, at the end only when it has none.
- F3 (non-blocking) — `lib/issue-start.md` path 5 reads as a standalone start, but `codeo issue <N>` looks the branch up on origin, which exists only after `/codeo:init` (path 4 says so; `codeo go <N> --sandbox` is the one-command form). The wording follows the hand-written section on #301 and the plan; changing how a start path works is out of scope.
- F4 (non-blocking) — `skills/issue/SKILL.md` step 6 does not say what to do when `add` exits non-zero (report its `codeo:` line and do not show the gate). The gate would show an empty body, so the risk is low.
- F5 (non-blocking) — `skills/issue/SKILL.md` step 6 does not say to re-run `add` after a change requested at the gate. `add` is idempotent, so re-running is safe.

**Routing.** No blocking finding; F1-F5 are for a follow-up, not for this change.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-08 — qc round 1: clear, 0 blocking, 5 non-blocking · cost: codeo 1.1.0 · 9m · opus-5-5 354k in + 2.9M cached / 14k out · sonnet-5-5 273k in + 1.8M cached / 5k out
