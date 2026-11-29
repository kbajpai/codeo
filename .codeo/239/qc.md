# Issue #239 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/239 |
| Branch | `docs/239-close-low-priority-qc-leftovers` |
| Updated | 2026-11-29 |

## Where this stands

Round 1 is written: **back to `/codeo:plan`**. The build, the full suite and the footprint checks are clean, but the stale-ref refusal (plan Task 4, dossier Q4) does not report the real cause on current git: the plan chose "keep the first line of git's stderr", and that line is cut off mid-sentence and names no ref (F1, blocking). Two non-blocking findings are worth fixing in the same plan round (F2, F3). Q1 (overlap with #240) is answered.

## Questions

### Q1 — #240 now changes 23 test files covered by this branch's footprint, 13 of which this branch also changed. Proceed alongside it?

`overlap.sh 239` (exit 0) printed these for **#240** (branch `fix/240-close-medium-priority-qc-leftovers`, assignee `kbajpai`, step `qc` (working), waits for `/codeo:implement`):
`tests/changelog.test.sh`, `tests/cleanup.test.sh`, `tests/codeo-help.test.sh`, `tests/containers.test.sh`, `tests/devcontainer.test.sh`, `tests/doctor.test.sh`, `tests/home-guard.test.sh`, `tests/host-launch.test.sh`, `tests/init-skill.test.sh`, `tests/init.test.sh`, `tests/inventory-pin.test.sh`, `tests/live-signal.test.sh`, `tests/live.test.sh`, `tests/lock-verify.test.sh`, `tests/lock.test.sh`, `tests/meta.test.sh`, `tests/pipefail-safe.test.sh`, `tests/readme.test.sh`, `tests/sandbox.test.sh`, `tests/scope.test.sh`, `tests/session-start-hook.test.sh`, `tests/skills.test.sh`, `tests/sync-main.test.sh`.

At plan time, `plan.md` Q9 answered `glob:tests/*.test.sh` with *proceed and coordinate*. #240 has since pushed its implementation, so `overlap.sh` now reports the concrete files, and it counts a pair as raised only when a question names both the issue and the exact path. Some of these paths come from this branch's `tests/**` glob, not from edits this branch made: this branch does not touch `tests/changelog.test.sh`, `tests/containers.test.sh`, `tests/codeo-help.test.sh`, `tests/home-guard.test.sh`, `tests/init-skill.test.sh`, `tests/init.test.sh`, `tests/inventory-pin.test.sh`, `tests/scope.test.sh`, `tests/skills.test.sh` or `tests/sync-main.test.sh`. Both branches add cases to the same files, so the second one to merge rebases test-case additions.

**Why it matters:** *proceed and coordinate* lets this pass continue now, and the second pull request to merge resolves conflicts in the test files. *Sequence after #240* stops this QC until #240 merges, then re-runs on the merged base. *Re-scope* would mean a plan round that drops the shared test files, which would undo most of the plan's proofs.
**Options:** *proceed and coordinate* (recommended: as in `plan.md` Q7 and Q9, the cases differ and both branches only add) · *sequence after #240* · *re-scope*.

**Answer:**
Proceed and coordinate (the engineer, in conversation: "go with your picks", taking the recommended option).

## Notes

- Step 0: the role check exits 0. `lock: verified #239 as kbajpai`.
- Step 2: `sync-main: the branch already contains origin/main` (exit 0). Graded base would be `704063a4586f7e493ca90cadfc21aa7fe5d8cb57` (not recorded as a round line, since no round is graded yet).
- `scope.sh origin/main HEAD` (exit 0):
  ```
  scope: suite shell needed for unclassified paths:
    .claude/hooks/session-start.sh
    .codeo/239/implement.md
    .codeo/239/init.md
    .codeo/239/plan.md
    README.md
    changelog.d/239.md
    templates/containers/.sbx/codeo-sandbox.sh
  suite.shell=true
  ```
- No shared environment (`environment.resource` unset) and no invariants file.

## Outcome

### Round 1 — 2026-11-29

Graded base: 704063a4586f7e493ca90cadfc21aa7fe5d8cb57

Pass history: the first attempt stopped at step 2 on Q1 (overlap with #240's test files). Q1 was answered (*proceed and coordinate*) and the pass re-ran from step 0.

**Commands run, with their output**

- `bash ${CLAUDE_PLUGIN_ROOT}/scripts/lock.sh verify` → `lock: verified #239 as kbajpai`. Role check exit 0.
- `bash ${CLAUDE_PLUGIN_ROOT}/scripts/sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0). No `also changed on main:` lines and no `Behind:` line.
- `bash ${CLAUDE_PLUGIN_ROOT}/scripts/overlap.sh 239` → no output, exit 0 (the 23 test files #240 changes are covered by Q1's answer). `overlap.sh --outside 239` → no output, exit 0: every changed path is inside the plan's footprint.
- `bash ${CLAUDE_PLUGIN_ROOT}/scripts/scope.sh origin/main HEAD` → `suite.shell=true` (unclassified paths listed under Notes above). No `deploy=` line: no shared environment.
- Build: the `shell` suite's `build` is `true`; exit 0.
- Suite `shell`: `bash tests/run.sh` → `all cases passed`, `exit=0`.
- `bash scripts/containers.sh --check` → only `containers: ok …` lines (template parity holds, including the Command Line Tools guard).
- `bash tests/pipefail-safe.test.sh`, `tests/readme.test.sh`, `tests/cleanup.test.sh`, `tests/inflight.test.sh`, `tests/lock-verify.test.sh` → each `all cases passed`.
- Reproduction of the stale-ref refusal on git 2.53.0 in a scratch repository (`refs/codeo/verify/feat` present, fetching into `refs/codeo/verify/feat/x`): git's whole stderr is `error: some local refs could not be updated; try running` / ` 'git remote prune origin' to remove any old, conflicting branches`; its first line (what `scripts/lock.sh` keeps) is `error: some local refs could not be updated; try running`.
- Independent code review (opus, `QC review:`), given the acceptance criteria and the diff only: assessment *With fixes*; its findings are classified below.

**Acceptance criteria** (one row per `- [ ]` in `init.md`)

| Criterion | Verdict | Settled by |
|---|---|---|
| Each requirement above is fixed, or the pull request names it as dismissed with a reason | not met — the #195 requirement that a stale `refs/codeo/verify/feat` "reports the real cause" is not satisfied (F1); every other requirement is fixed or carries a ledger disposition in the plan | `scripts/lock.sh:109-116`; reproduction above |
| `session-start.sh` and `installed_entry` agree on two `superpowers@*` entries, or the comment states the difference; a test pins it | met | `.claude/hooks/session-start.sh:2-6`; `tests/session-start-hook.test.sh` `first_superpowers_disabled_second_enabled_skips` |
| `docs/release-checklist.md` step 6 names every release-version stub and example, none in a contradicting group | met | `docs/release-checklist.md` step 6 against the literals in `tests/install.test.sh` (reviewer cross-checked each) |
| `docs/home-checkout.md` says the `codeo` command, not `install.sh`, needs `flock` | met | `docs/home-checkout.md:22`; `grep flock install.sh` is empty |
| `open_on_macos_without_code_is_one_line` runs on a host with `code` on a standard path; `a_failing_uname_is_not_macos` asserts the exit code | met | `tests/sandbox.test.sh` (`SB_PATH` override; `((sb_rc == 1))`) |
| `bash tests/run.sh` ends `all cases passed` | met | `all cases passed`, exit 0, this pass |
| `inflight.sh` and its header name the archive-to-`pr create` window, and a test covers it | met | `scripts/inflight.sh` `waits_of` and header; `tests/inflight.test.sh` `waits_on_close_before_the_pr_is_recorded`, `waits_on_close_when_close_md_is_missing`, `waits_on_review_once_the_pr_is_recorded` |
| `cleanup.sh` refuses `{issue-number}` and `{a.b}`, accepts `{a,b}` and `{{.Names}}`; the dossier and intake comment state the real reason; the removal-record delete is documented | met | `scripts/cleanup.sh:160`; `tests/cleanup.test.sh`; `docs/dossier.md`, `scripts/intake.sh:117-119`, `docs/skills.md` |
| A stale `refs/codeo/verify/*` ref produces its own message, not "cannot reach origin" | met — the message is its own, but on git 2.53 it is cut off and names no ref (F1) | `tests/lock-verify.test.sh` stale-ref cases; reproduction above |
| The #195 test and doc gaps listed above are covered or recorded as accepted | met | `tests/lock.test.sh`, `tests/live-signal.test.sh`, `tests/lock-verify.test.sh`, `docs/handoff.md` flowchart; the rest are ledger rows in the plan |
| The README, changelog and header text for #181 match `session-title.sh`, and `seq_file` no longer needs git 2.31 | met | `.devcontainer/scripts/session-title.sh:31-40`; `.devcontainer/README.md`; `changelog.d/239.md`; `tests/devcontainer.test.sh` |
| Every #213 README and changelog item corrected under `## Unreleased`, and `readme.test.sh` passes | met — corrections live in `changelog.d/239.md` (no `## Unreleased` heading exists; the fragment is what the next release assembles); see F2 for the header lines | `changelog.d/239.md`; `tests/readme.test.sh` `all cases passed` |
| `bash tests/run.sh` passes | met | as above |
| `README.md:173`, `:562`, `:27`, `:542-544`, `.devcontainer/README.md:106` and the WSL2 sentence match what the code prints | met — the WSL2 sentence says what the docs now say, but `fact_lan` still records the unconditional label (F3) | `README.md` against `scripts/doctor.sh`, `.devcontainer/codeo`, `skills/close/SKILL.md`; reviewer re-read each against the code |
| Each finding listed above is fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist; the ledger is in the plan for `/codeo:close` to paste | — |
| `/codeo:meta`'s no-record container advice says where to run `devcontainer-start.sh`; a test covers it | met | `scripts/meta.sh:31`; `tests/meta.test.sh` `no_record_advice_says_where_devcontainer_start_runs` |
| `hits.awk`'s header states what it cannot detect | met | `tests/fixtures/pipefail-safe/hits.awk:9-11` (reviewer probed each form) |
| `bash tests/readme.test.sh` and `bash tests/run.sh` pass | met | both `all cases passed` |
| Every finding above is fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist | — |

**Documentation check.** Every page the diff rewrote was read against the code it describes (README.md doctor/`codeo-root:`/guard/step 6 sentences; `.devcontainer/README.md` home-directory list, `--force` paragraph, session-title paragraph; `.sbx/README.md`; `docs/dossier.md`, `docs/skills.md`, `docs/handoff.md`). All are accurate except the points under F5 and F9. The plan names no wiki module and no diagram tool, so the rules are the conventions of the existing pages; the one diagram changed (`docs/handoff.md`'s `verify` flowchart) matches `scripts/lock.sh`.

**Findings**

- **F1 — blocking — `/codeo:plan`'s.** `scripts/lock.sh:109-116`. The stale-ref refusal keeps only the first line of git's stderr, and on current git that line is `error: some local refs could not be updated; try running`: the sentence stops at "try running", the conflicting ref is never named, and the cut-off hint (`git remote prune origin`) would not remove a `refs/codeo/verify/*` ref anyway. The same `could not update <ref>:` wording is also printed for every other fetch error that prints something (an authentication or network failure after `ls-remote` succeeded), where no local ref is at fault. The code does what the plan's Task 4 and dossier Q4 say, so the plan was wrong: the requirement is that the refusal reports the real cause. The fix needs the conflicting ref found and named (the parent prefixes of `$ref`, and any ref under `$ref/`, in `refs/codeo/verify/`), with the way to clear it (`git update-ref -d <that ref>`), and the generic wording kept for the other errors. The lock-verify test only asserts the prefix, so it passes either way.
- **F2 — non-blocking — `/codeo:plan`'s.** `changelog.d/239.md:2-3`. `Safe to bump mid-workflow: no — …` makes the assembled release header unsafe to bump (`tools/changelog.sh:92-97`: a `no` sets `safe_no`) because of checks that shipped in v1.0.11, which this change does not alter; and the `Shared state:` line presents #195's owner read and #204's close-phase read as this release's state, when only `inflight.sh` reading `close.md` is new. The #213 requirement is that v1.0.11's `yes` carry its #195 caveats: a `yes, with …` header (the precedent is v1.0.9's `yes, with one step`) or a bullet that corrects v1.0.11's header says that without marking the next release unsafe.
- **F3 — non-blocking — `/codeo:plan`'s (dossier Q5).** `.devcontainer/codeo-host.sh:363` (`fact_lan`) and its template still append `(WSL2 VM, <distro>)` to every WSL2 `lan_ip`, while the three READMEs now say that under `networkingMode=mirrored` the address is the Windows machine's. The engineer chose wording only (Q5); the criterion names `fact_lan` as well, so the pull request should record this as accepted.
- **F4 — non-blocking — `/codeo:implement`'s.** `tests/live-signal.test.sh:333-334`: `run_settings` runs in a subshell, so `assert_eq "exit" 0 "$rc"` reads an earlier case's value (the file's existing pattern; the published-branch and `user: carol` assertions carry the case).
- **F5 — non-blocking — `/codeo:plan`'s.** `.sbx/README.md:58-64`: the `sbx login` over SSH device-code bullet (seen on the Mac trial, T14) moved into a section that says it holds on Linux, macOS and WSL2; #176 F10 named only the `sbx secret set`, `sbx setup ssh` and git-identity bullets as host-independent.
- **F6 — non-blocking.** `scripts/inflight.sh:335`: the label still prints `(PR open)` in the window before `pr create`; kept on purpose (plan Q3), so the pull request description should say so.
- **F7 — non-blocking — `/codeo:plan`'s.** `.sbx/codeo-sandbox.sh:390-394`: the Command Line Tools guard runs after `track_confirm`, so a Mac user answers the tracker's prompt before being told to install the tools (nothing is left behind).
- **F8 — non-blocking — `/codeo:plan`'s.** `.claude/hooks/session-start.sh:5-6`: the "`install` enables the first" half of the comment has no test in `tests/install.test.sh`; only the hook half is pinned.
- **F9 — non-blocking — `/codeo:implement`'s.** `docs/handoff.md:103-105`: the list of could-not-check refusals does not name the new stale-ref refusal (it returns 2 and `--override` does not lift it).
- Recapped from the task reviews, accepted by the final review and not re-raised: the deferred minors listed in `implement.md`.

No issue was filed by this pass. The dropped `skills/close/SKILL.md` wording edits stay with #240.

**Verdict: back to `/codeo:plan`.**

## Log

- 2026-11-29 — round 1 stopped at step 2: Q1 raised (overlap with #240's test files) · cost: 0m · opus-5-5 358k in + 406k cached / 960 out
- 2026-11-29 — round 1 graded: back to /codeo:plan (F1 blocking) · cost: 12m · opus-5-5 529k in + 8.2M cached / 33k out · sonnet-5-5 397k in + 4.5M cached / 10k out
