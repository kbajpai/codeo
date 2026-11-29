# Issue #239 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/239 |
| Branch | `docs/239-close-low-priority-qc-leftovers` |
| Updated | 2026-11-29 |

## Where this stands

Round 5 is written: **clear, forward to `/codeo:close`**. The merged tree builds, the full suite passes, round 4's blocking findings are fixed and the reviewer found no critical or important defect. Three non-blocking wording notes (J1-J3) go into the pull request description with the accepted F3, F4 and F6.

## Questions

### Q1 — #240 now changes 23 test files covered by this branch's footprint, 13 of which this branch also changed. Proceed alongside it?

`overlap.sh 239` (exit 0) printed these for **#240** (branch `fix/240-close-medium-priority-qc-leftovers`, assignee `kbajpai`, step `qc` (working), waits for `/codeo:implement`):
`tests/changelog.test.sh`, `tests/cleanup.test.sh`, `tests/codeo-help.test.sh`, `tests/containers.test.sh`, `tests/devcontainer.test.sh`, `tests/doctor.test.sh`, `tests/home-guard.test.sh`, `tests/host-launch.test.sh`, `tests/init-skill.test.sh`, `tests/init.test.sh`, `tests/inventory-pin.test.sh`, `tests/live-signal.test.sh`, `tests/live.test.sh`, `tests/lock-verify.test.sh`, `tests/lock.test.sh`, `tests/meta.test.sh`, `tests/pipefail-safe.test.sh`, `tests/readme.test.sh`, `tests/sandbox.test.sh`, `tests/scope.test.sh`, `tests/session-start-hook.test.sh`, `tests/skills.test.sh`, `tests/sync-main.test.sh`.

At plan time, `plan.md` Q9 answered `glob:tests/*.test.sh` with *proceed and coordinate*. #240 has since pushed its implementation, so `overlap.sh` now reports the concrete files, and it counts a pair as raised only when a question names both the issue and the exact path. Some of these paths come from this branch's `tests/**` glob, not from edits this branch made: this branch does not touch `tests/changelog.test.sh`, `tests/containers.test.sh`, `tests/codeo-help.test.sh`, `tests/home-guard.test.sh`, `tests/init-skill.test.sh`, `tests/init.test.sh`, `tests/inventory-pin.test.sh`, `tests/scope.test.sh`, `tests/skills.test.sh` or `tests/sync-main.test.sh`. Both branches add cases to the same files, so the second one to merge rebases test-case additions.

**Why it matters:** *proceed and coordinate* lets this pass continue now, and the second pull request to merge resolves conflicts in the test files. *Sequence after #240* stops this QC until #240 merges, then re-runs on the merged base. *Re-scope* would mean a plan round that drops the shared test files, which would undo most of the plan's proofs.
**Options:** *proceed and coordinate* (recommended: as in `plan.md` Q7 and Q9, the cases differ and both branches only add) · *sequence after #240* · *re-scope*.

**Answer:**
Proceed and coordinate (the engineer, in conversation: "go with your picks", taking the recommended option).

### Q2 — #240 and this branch's new change to `tests/install.test.sh`: proceed alongside it?

`overlap.sh 239` (exit 0, round 2) printed `240	tests/install.test.sh` for **#240** (branch `fix/240-close-medium-priority-qc-leftovers`, assignee `kbajpai`, step `qc` (working)). #240's branch does not change the file; its footprint's `tests/*.test.sh` glob covers it. This branch added `t_two_superpowers_entries_first_disabled_enables_the_first` there in plan round 2.

**Why it matters:** *proceed and coordinate* lets round 2 continue now; *sequence after #240* stops it until #240 merges; *re-scope* sends F8's test back to `/codeo:plan`.
**Options:** *proceed and coordinate* (recommended, as Q1) · *sequence after #240* · *re-scope*.

**Answer:**
Proceed and coordinate (the engineer, through the question tool, 2026-11-29).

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


### Round 2 — 2026-11-29

Graded base: 704063a4586f7e493ca90cadfc21aa7fe5d8cb57

Pass history: re-run from step 0 after the send-back; the overlap with #240 on `tests/install.test.sh` was raised as Q2 and answered (*proceed and coordinate*).

**Commands run, with their output**

- `lock.sh verify` → `lock: verified #239 as kbajpai`. Role check exit 0.
- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0). No `also changed on main:` lines and no `Behind:` line.
- `overlap.sh 239` → `240	tests/install.test.sh` (raised as Q2, answered), then no output once answered; `overlap.sh --outside 239` → no output, exit 0.
- `scope.sh origin/main HEAD` → `suite.shell=true`.
- Build: the `shell` suite's `build` is `true`; exit 0.
- Suite `shell`: `bash tests/run.sh` → `all cases passed`, `exit=0`.
- `bash scripts/containers.sh --check` → only `containers: ok …` lines.
- `bash tests/lock-verify.test.sh`, `tests/sandbox.test.sh`, `tests/install.test.sh`, `tests/changelog.test.sh`, `tests/readme.test.sh`, `tests/pipefail-safe.test.sh` → each `all cases passed`.
- `git diff --stat 704063a..HEAD -- CHANGELOG.md skills` → empty (released changelog and skills untouched).
- Independent code review (opus, `QC review:`), given the acceptance criteria and the diff only; it reproduced the stale-ref conflicts on git 2.53.0 in scratch repositories. Assessment: *With fixes*; classified below.

**Acceptance criteria** (one row per `- [ ]` in `init.md`)

| Criterion | Verdict | Settled by |
|---|---|---|
| Each requirement above is fixed, or the pull request names it as dismissed with a reason | not met — #204's requirement leaves `docs/handoff.md` describing the old `waits:` behaviour (G1); every other requirement is fixed or carries a ledger disposition in the plan | `docs/handoff.md:211-213` against `scripts/inflight.sh:261-268` |
| `session-start.sh` and `installed_entry` agree on two `superpowers@*` entries, or the comment states the difference; a test pins it | met | `.claude/hooks/session-start.sh:2-6`; `tests/session-start-hook.test.sh`; `tests/install.test.sh` `t_two_superpowers_entries_first_disabled_enables_the_first` |
| `docs/release-checklist.md` step 6 names every release-version stub and example, none in a contradicting group | met (the `v1.0.5` placement is clumsy: G7) | `docs/release-checklist.md` step 6 against `tests/install.test.sh` |
| `docs/home-checkout.md` says the `codeo` command, not `install.sh`, needs `flock` | met | `docs/home-checkout.md:22` |
| `open_on_macos_without_code_is_one_line` runs on a host with `code` on a standard path; `a_failing_uname_is_not_macos` asserts the exit code | met | `tests/sandbox.test.sh` |
| `bash tests/run.sh` ends `all cases passed` | met | `all cases passed`, exit 0, this pass |
| `inflight.sh` and its header name the archive-to-`pr create` window, and a test covers it | met | `scripts/inflight.sh` header and `waits_of`; `tests/inflight.test.sh` (cases 36, 91, 92) |
| `cleanup.sh` refuses `{issue-number}` and `{a.b}`, accepts `{a,b}` and `{{.Names}}`; the dossier and intake comment state the real reason; the removal-record delete is documented | met (the delete procedure has an unmentioned window: G3) | `scripts/cleanup.sh`; `tests/cleanup.test.sh`; `docs/dossier.md`, `scripts/intake.sh`, `docs/skills.md:264` |
| A stale `refs/codeo/verify/*` ref produces its own message, not "cannot reach origin" | met | `scripts/lock.sh` `verify_conflict` and `check_owner`; `tests/lock-verify.test.sh` conflict cases on real git (reviewer reproduced both directions) |
| The #195 test and doc gaps listed above are covered or recorded as accepted | met | `tests/lock.test.sh`, `tests/live-signal.test.sh`, `tests/lock-verify.test.sh`, `docs/handoff.md` flowchart and could-not-check list |
| The README, changelog and header text for #181 match `session-title.sh`, and `seq_file` no longer needs git 2.31 | met | `.devcontainer/scripts/session-title.sh`; `.devcontainer/README.md`; `changelog.d/239.md`; `tests/devcontainer.test.sh` |
| Every #213 README and changelog item corrected under `## Unreleased`, and `readme.test.sh` passes | met — corrections live in `changelog.d/239.md` (no `## Unreleased` heading exists; the fragment is what the next release assembles); its header is now `Safe to bump mid-workflow: yes` | `changelog.d/239.md`; `tests/readme.test.sh` `all cases passed` |
| `bash tests/run.sh` passes | met | as above |
| `README.md:173`, `:562`, `:27`, `:542-544`, `.devcontainer/README.md:106` and the WSL2 sentence match what the code prints | met — `fact_lan` still records the unconditional WSL2 label, accepted for the pull request | `README.md` against `scripts/doctor.sh`, `.devcontainer/codeo`, `skills/close/SKILL.md` (reviewer re-read each) |
| Each finding listed above is fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist | — |
| `/codeo:meta`'s no-record container advice says where to run `devcontainer-start.sh`; a test covers it | met | `scripts/meta.sh:31`; `tests/meta.test.sh` |
| `hits.awk`'s header states what it cannot detect | met | `tests/fixtures/pipefail-safe/hits.awk:9-11` |
| `bash tests/readme.test.sh` and `bash tests/run.sh` pass | met | both `all cases passed` |
| Every finding above is fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist | — |

**Documentation check.** Every page the diff rewrote was read against the code (README.md, `.devcontainer/README.md`, `.sbx/README.md`, `docs/*.md`, `changelog.d/239.md`); the reviewer re-read the doctor, guard, `jq`, `--force`, session-title and #195 sentences against the code and found them true. Not true or not clear: `docs/handoff.md:211-213` (G1), `docs/skills.md:264` (G3), `.sbx/README.md:48-53` (G4), `docs/dev-environment-sbx-evaluation.md:554` (G6), `docs/release-checklist.md:84-89` (G7), `changelog.d/239.md:11` (G8). The plan names no wiki module or diagram tool; the changed `verify` flowchart matches `scripts/lock.sh`.

**Round 1's findings, recapped:** F1 (blocking in round 1) — fixed by ca91eb1; F2 — fixed by 92dc2d4; F5 — fixed by b4aab19 and 5d57796; F7 — fixed by 2213c74; F8 — fixed by 357ac0e; F9 — fixed by ca91eb1; F3, F4 and F6 are accepted for the pull request.

**Findings** (round 2; `G` numbers)

- **G1 — blocking — `/codeo:plan`'s.** `docs/handoff.md:211-213` still says `waits:` shows `review — dossier archived` once `close` has archived the dossier, and "the line does not look for a pull request: in the window between `close`'s archive push and `pr create` none is open, and the workflow waits for `/codeo:close` to open it, not for review". The code now does the opposite in that window: `scripts/inflight.sh:261-268` prints `/codeo:close` until `done/<N>/close.md` has a `— pull request opened` round with a `#<number> <url>` line, and `review — dossier archived` only after it; the read is from the branch, no GitHub lookup. The page documents the line this change altered, and the plan named no documentation task for the `waits:` change, so it is the plan's. (`skills/triage/SKILL.md:340` describes the same line, but only as the archived state, which is still true; skills are frozen on this branch.)
- **G2 — non-blocking — `/codeo:plan`'s.** `scripts/lock.sh:98` (`verify_conflict`): `for-each-ref --count=1` names one ref below `<ref>/`. With two (`feat2/y`, `feat2/z` blocking `feat2`) the message names one, and after it is removed the next run names the other. The plan specified naming the first ref found; listing every ref, or naming the parent with the one-line `git for-each-ref … | git update-ref --stdin` suggestion, would clear it in one step.
- **G3 — non-blocking — `/codeo:plan`'s.** `docs/skills.md:264`: step 1 has every other engineer delete their local copy of a removal record before the branch-side `--drop`, but `/codeo:cleanup` step 0 runs `intake.sh restore cleanup`, which writes any file the branch has and the clone lacks, so an engineer who runs it in that window gets the record back. Dropping on the branch first and then having each clone delete its copy before its next commit avoids it.
- **G4 — non-blocking — `/codeo:plan`'s.** `.sbx/README.md:48-53` says the `## On every host` bullets "hold on Linux, macOS and WSL2 alike", but on WSL2 the program is `sbx.exe`, and the "could not pre-trust the host key" warning was observed only on the macOS trial; Linux was never tried.
- **G5 — non-blocking — accepted (round 1's F4).** `tests/live-signal.test.sh:333-334`: `assert_eq "exit" 0 "$rc"` reads a stale `rc` because `run_settings` runs in a subshell; the file's existing pattern, accepted for the pull request.
- **G6 — non-blocking — `/codeo:plan`'s.** `docs/dev-environment-sbx-evaluation.md:554`: the new sentence says "the later `codeo rm 176 --sandbox` is inferred from the `removed` row", but the only `removed` row shown belongs to the first `rm` (lines 545-549); the sentence should say which `rm` is inferred and from what.
- **G7 — non-blocking — `/codeo:plan`'s.** `docs/release-checklist.md:84-89`: `v1.0.5` (an older release asked for) fits none of the three kinds the "do not move" lead-in names and is kept there by a parenthetical.
- **G8 — non-blocking — `/codeo:implement`'s.** `changelog.d/239.md:11` says the docs "disagreed with what the scripts print"; `docs/release-checklist.md` disagreed with the test, not a script.

Edge cases the reviewer set aside as beyond the issue: a corrupt loose ref under `refs/codeo/verify` that `show-ref --verify` rejects falls through to git's own message; `inflight.sh` accepts only `http(s)://` in the `#<N> <url>` line, which `close` always writes; the stale-ref wording is used even when a fetch failed for another reason while a stale ref also exists, which `ls-remote` having reached origin makes unlikely.

No issue was filed by this pass.

**Verdict: back to `/codeo:plan`.**

### Round 3 — 2026-11-29

Graded base: 851014499c4cd85a136546e2ba37b0a2edb78e26

Pass history: re-run from step 0 after the send-back to `/codeo:plan` (round 2) and the implement and plan rounds that answered it. Main had moved by #240's merge (PR #245); `/codeo:implement` merged it before this pass, resolving `README.md` and `docs/dossier.md`, so this pass's sync found nothing to merge.

**Commands run, with their output**

- `lock.sh verify` → `lock: verified #239 as kbajpai`. Role check exit 0.
- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0). No `also changed on main:` lines and no `Behind:` line.
- `overlap.sh 239` → no output, exit 0; `overlap.sh --outside 239` → no output, exit 0.
- `scope.sh origin/main HEAD` → `suite.shell=true` (unclassified paths: `.claude/hooks/session-start.sh`, `.codeo/239/*`, `README.md`, `changelog.d/239.md`, `templates/containers/.sbx/codeo-sandbox.sh`).
- Build: the `shell` suite's `build` is `true`; exit 0.
- Suite `shell`: `bash tests/run.sh` → `all cases passed`, `exit=0`.
- `bash scripts/containers.sh --check` → only `containers: ok …` lines.
- Independent code review (opus, `QC review:`), given the acceptance criteria and the diff only. Assessment: *With fixes*. I checked each finding against the code before classifying it; H1 and H2 hold, H3-H5 hold as minor.

**Acceptance criteria** (one row per `- [ ]` in `init.md`)

| Criterion | Verdict | Settled by |
|---|---|---|
| Each requirement above is fixed, or the pull request names it as dismissed with a reason | not met — two corrections are untrue as written (H1: the removal-record delete order; H2: the release checklist's do-not-move group); round 2's G1-G8 are otherwise fixed | `docs/skills.md:264`, `docs/release-checklist.md:84-87` against `scripts/intake.sh` `build` and `tests/install.test.sh` |
| `session-start.sh` and `installed_entry` agree on two `superpowers@*` entries, or the comment states the difference; a test pins it | met | `.claude/hooks/session-start.sh:2-6`; `tests/session-start-hook.test.sh`; `tests/install.test.sh` `t_two_superpowers_entries_first_disabled_enables_the_first` |
| `docs/release-checklist.md` step 6 names every release-version stub and example, none in a contradicting group | not met — the "do not move" lead-in says stubs asked for with `--version` stay put, but `--version v1.0.13` and `v1.0.12` are in the two move groups (H2) | `docs/release-checklist.md:84-87` against `tests/install.test.sh:247,277,297,525` |
| `docs/home-checkout.md` says the `codeo` command, not `install.sh`, needs `flock` | met | `docs/home-checkout.md:22` |
| `open_on_macos_without_code_is_one_line` runs on a host with `code` on a standard path; `a_failing_uname_is_not_macos` asserts the exit code | met | `tests/sandbox.test.sh` |
| `bash tests/run.sh` ends `all cases passed` | met | `all cases passed`, exit 0, this pass |
| `inflight.sh` and its header name the archive-to-`pr create` window, and a test covers it | met | `scripts/inflight.sh` header and `waits_of`; `tests/inflight.test.sh` (cases 36, 91, 92) |
| `cleanup.sh` refuses `{issue-number}` and `{a.b}`, accepts `{a,b}` and `{{.Names}}`; the dossier and intake comment state the real reason; the removal-record delete is documented | not met — the code is as before and the comments hold for deletion (H4 notes the overwrite), but the documented delete order does not delete the record (H1) | `docs/skills.md:264` against `scripts/intake.sh` `build` (its `git add -f --ignore-removal` of `removed/` re-adds the running engineer's local copy); `tests/cleanup.test.sh:651-657` deletes it first |
| A stale `refs/codeo/verify/*` ref produces its own message, not "cannot reach origin" | met | `scripts/lock.sh` `verify_conflict` and `check_owner`; `tests/lock-verify.test.sh` conflict cases on real git (reviewer reproduced both directions) |
| The #195 test and doc gaps listed above are covered or recorded as accepted | met | `tests/lock.test.sh`, `tests/live-signal.test.sh`, `tests/lock-verify.test.sh`, `docs/handoff.md` flowchart and could-not-check list |
| The README, changelog and header text for #181 match `session-title.sh`, and `seq_file` no longer needs git 2.31 | met | `.devcontainer/scripts/session-title.sh`; `.devcontainer/README.md`; `changelog.d/239.md`; `tests/devcontainer.test.sh` |
| Every #213 README and changelog item corrected under `## Unreleased`, and `readme.test.sh` passes | met — corrections live in `changelog.d/239.md` (no `## Unreleased` heading exists; the fragment is what the next release assembles); its header is now `Safe to bump mid-workflow: yes` | `changelog.d/239.md`; `tests/readme.test.sh` `all cases passed` |
| `bash tests/run.sh` passes | met | as above |
| `README.md:173`, `:562`, `:27`, `:542-544`, `.devcontainer/README.md:106` and the WSL2 sentence match what the code prints | met — `fact_lan` still records the unconditional WSL2 label, accepted for the pull request | `README.md` against `scripts/doctor.sh`, `.devcontainer/codeo`, `skills/close/SKILL.md` (reviewer re-read each) |
| Each finding listed above is fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist | — |
| `/codeo:meta`'s no-record container advice says where to run `devcontainer-start.sh`; a test covers it | met | `scripts/meta.sh:31`; `tests/meta.test.sh` |
| `hits.awk`'s header states what it cannot detect | met | `tests/fixtures/pipefail-safe/hits.awk:9-11` |
| `bash tests/readme.test.sh` and `bash tests/run.sh` pass | met | both `all cases passed` |
| Every finding above is fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist | — |

**Documentation check.** Round 2's G1-G8 are fixed: `docs/handoff.md`'s `waits:` paragraph now matches `scripts/inflight.sh:261-268` (and keeps the phrase `tests/inflight.test.sh` pins); the stale child refs are all named (`scripts/lock.sh`, two new cases, both removal commands clear the refusal in the tests); `docs/dev-environment-sbx-evaluation.md` says which `rm` its row belongs to; `changelog.d/239.md` names both disagreements. Not true: `docs/skills.md:264` (H1), `docs/release-checklist.md:84-87` (H2), `.sbx/README.md:50-53` (H3), `docs/dossier.md:229-230` and `scripts/intake.sh:121-122` (H4), `changelog.d/239.md:4` (H5). The plan names no wiki module or diagram tool.

**Findings** (round 3; `H` numbers)

- **H1 — blocking — `/codeo:implement`'s.** `docs/skills.md:264` says to run `intake.sh commit cleanup … --drop cleanup/removed/<N>.md` first, and only then to have every engineer, "the one who ran it included", delete their local copy. `scripts/intake.sh` `build` drops the path from the index and then runs `git add -f --ignore-removal` on `.codeo/intake/cleanup/removed`, which `run_paths` always includes, so the running engineer's still-present local `<N>.md` goes straight back into the same commit: the tree is unchanged, nothing is committed and the record stays on the branch. `tests/cleanup.test.sh:651-657` deletes the running engineer's copy before the drop, which is the order that works. Round 3's plan told the implementer to run the sequence once in a scratch clone before writing it; that run was replaced by reading `restore` (`implement.md` says so), and it would have shown this. The right order is: the engineer who runs the drop deletes their own copy first, then drops; every other engineer deletes theirs before their next `commit cleanup` (`restore` cannot bring it back once the branch lacks it).
- **H2 — blocking — `/codeo:implement`'s.** `docs/release-checklist.md:84` now says the stubs that "are asked for with `--version` (found or not)" do not move, but `--version v1.0.13` (`tests/install.test.sh:247,277,297`) is in the "move to the release being cut" group and `--version v1.0.12` (`:525`) in the "move to the release before it" group, so the lead-in contradicts both. The acceptance criterion asks for none in a contradicting group. Also false at `:86-87`: `v1.0.5` "also orders tags"; its only uses (`:781,783`) are a `--version` lookup beside a tag stub. The plan said to keep the sentence true to `tests/install.test.sh`; it is not. A true reading: the do-not-move stubs only order tags, are asked for and not found (`v9.9.9`), are refused, or name a fixed old release the test asks for by number (`v1.0.5`, `t_restore_line_is_not_a_replace`).
- **H3 — non-blocking — `/codeo:implement`'s.** `.sbx/README.md:50-53`: "These hold on Linux, macOS and WSL2 alike" over `sbx secret set …`, but from WSL2 the program is `sbx.exe` (the page says so at `:19` and `:63`), and Linux was never tried; the git-identity bullet is also untrue when `GIT_AUTHOR_NAME` and `GIT_AUTHOR_EMAIL` are set (`.sbx/codeo-sandbox.sh:348-352`, one key at a time).
- **H4 — non-blocking — `/codeo:implement`'s.** `docs/dossier.md:229-230` and `scripts/intake.sh:121-122` give "only adds and updates files and deletes only what `--drop` names" as the reason a rebuilt retry is safe; a retry still overwrites a file both writers changed (`build` takes this clone's copy), which the old "each writer owns its files" reason covered. True for the deletion it names, silent about overwrite.
- **H5 — non-blocking — `/codeo:implement`'s.** `changelog.d/239.md:4` says `cleanup.sh` refuses "a placeholder with `-` or `.` in it"; the pattern requires a first character of letter, digit or `_`, so `{-x}` and `{.x}` pass (`scripts/cleanup.sh:47` is right).
- **H6 — non-blocking — accepted (round 1's F4).** `tests/live-signal.test.sh:333-334` asserts `exit` from a stale `rc`; the file's existing pattern, accepted for the pull request.

Accepted for the pull request, as in round 2: F3 (`fact_lan` records `(WSL2 VM, <distro>)` in either networking mode), F4 and F6 (the `(PR open)` label is kept on purpose). No issue was filed by this pass.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-11-29

Graded base: 851014499c4cd85a136546e2ba37b0a2edb78e26

Pass history: re-run from step 0 after the send-back to `/codeo:implement` (round 3) and the implement round that answered it.

**Commands run, with their output**

- `lock.sh verify` → `lock: verified #239 as kbajpai`. Role check exit 0.
- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0). No `also changed on main:` lines and no `Behind:` line.
- `overlap.sh 239` → no output, exit 0; `overlap.sh --outside 239` → no output, exit 0.
- `scope.sh origin/main HEAD` → `suite.shell=true`.
- Build: the `shell` suite's `build` is `true`; exit 0.
- Suite `shell`: `bash tests/run.sh` → `all cases passed`, `exit=0`.
- `bash scripts/containers.sh --check` → only `containers: ok …` lines.
- `git diff --stat 851014499c4cd85a136546e2ba37b0a2edb78e26..HEAD -- CHANGELOG.md skills` → empty (released changelog and skills untouched since the graded base).
- Independent code review (opus, `QC review:`), given the acceptance criteria and the diff only. Assessment: *With fixes*. I checked each finding against the code before classifying it: I1 and I2 hold; I3-I5 hold as minor.

**Acceptance criteria** (one row per `- [ ]` in `init.md`)

| Criterion | Verdict | Settled by |
|---|---|---|
| Each requirement above is fixed, or the pull request names it as dismissed with a reason | not met — two statements are untrue as written: the #181 header sentence on the ledger fallback (I1) and the reason a rebuilt push is safe (I2); round 3's H1-H5 are otherwise fixed | `.devcontainer/scripts/session-title.sh:23-24`, `docs/dossier.md:229-232`, `scripts/intake.sh:121-123` |
| `session-start.sh` and `installed_entry` agree on two `superpowers@*` entries, or the comment states the difference; a test pins it | met | `.claude/hooks/session-start.sh:2-6`; `tests/session-start-hook.test.sh`; `tests/install.test.sh` `t_two_superpowers_entries_first_disabled_enables_the_first` |
| `docs/release-checklist.md` step 6 names every release-version stub and example, none in a contradicting group | met — the do-not-move group covers every tag and `--version` stub in `tests/install.test.sh` and none contradicts a move group (reviewer traced each; `docs/updating.md` has only `v1.0.12` and `v1.0.13`) | `docs/release-checklist.md:84-88` against `tests/install.test.sh`; `bash tests/install.test.sh` `all cases passed` |
| `docs/home-checkout.md` says the `codeo` command, not `install.sh`, needs `flock` | met | `docs/home-checkout.md:22` |
| `open_on_macos_without_code_is_one_line` runs on a host with `code` on a standard path; `a_failing_uname_is_not_macos` asserts the exit code | met | `tests/sandbox.test.sh` |
| `bash tests/run.sh` ends `all cases passed` | met | `all cases passed`, exit 0, this pass |
| `inflight.sh` and its header name the archive-to-`pr create` window, and a test covers it | met | `scripts/inflight.sh` header and `waits_of`; `tests/inflight.test.sh` (cases 36, 91, 92) |
| `cleanup.sh` refuses `{issue-number}` and `{a.b}`, accepts `{a,b}` and `{{.Names}}`; the dossier and intake comment state the real reason; the removal-record delete is documented | not met — the regex and the delete procedure now hold (the procedure matches `tests/cleanup.test.sh:651-657`), but the stated reason a rebuilt push is safe is untrue for a changed file (I2) | `scripts/cleanup.sh`; `docs/skills.md:264`; `docs/dossier.md:229-232`, `scripts/intake.sh:121-123` against `build` and `commit` |
| A stale `refs/codeo/verify/*` ref produces its own message, not "cannot reach origin" | met | `scripts/lock.sh` `verify_conflict` and `check_owner`; `tests/lock-verify.test.sh` conflict cases on real git (reviewer reproduced both directions) |
| The #195 test and doc gaps listed above are covered or recorded as accepted | met | `tests/lock.test.sh`, `tests/live-signal.test.sh`, `tests/lock-verify.test.sh`, `docs/handoff.md` flowchart and could-not-check list |
| The README, changelog and header text for #181 match `session-title.sh`, and `seq_file` no longer needs git 2.31 | not met — the header still says a failed ledger gives a title with no number, but the code keeps a session's own number (I1); `seq_file` and the README and changelog text hold | `.devcontainer/scripts/session-title.sh:23-24` against `:124-125`; `.devcontainer/README.md`, `changelog.d/239.md` |
| Every #213 README and changelog item corrected under `## Unreleased`, and `readme.test.sh` passes | met — corrections live in `changelog.d/239.md` (no `## Unreleased` heading exists; the fragment is what the next release assembles); its header is now `Safe to bump mid-workflow: yes` | `changelog.d/239.md`; `tests/readme.test.sh` `all cases passed` |
| `bash tests/run.sh` passes | met | as above |
| `README.md:173`, `:562`, `:27`, `:542-544`, `.devcontainer/README.md:106` and the WSL2 sentence match what the code prints | met — `fact_lan` still records the unconditional WSL2 label, accepted for the pull request | `README.md` against `scripts/doctor.sh`, `.devcontainer/codeo`, `skills/close/SKILL.md` (reviewer re-read each) |
| Each finding listed above is fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist | — |
| `/codeo:meta`'s no-record container advice says where to run `devcontainer-start.sh`; a test covers it | met | `scripts/meta.sh:31`; `tests/meta.test.sh` |
| `hits.awk`'s header states what it cannot detect | met | `tests/fixtures/pipefail-safe/hits.awk:9-11` |
| `bash tests/readme.test.sh` and `bash tests/run.sh` pass | met | both `all cases passed` |
| Every finding above is fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist | — |

**Documentation check.** Round 3's H1-H5 are fixed: `docs/skills.md`'s removal-record delete now matches `scripts/intake.sh` (`build` re-adds the working-tree copy, `restore` writes only missing files) and `tests/cleanup.test.sh:651-657`; the release checklist's do-not-move group covers every stub and contradicts no move group; the `.sbx/README.md` host bullets and the changelog placeholder rule are corrected. Not true: `.devcontainer/scripts/session-title.sh:23-24` (I1), `docs/dossier.md:229-232` and `scripts/intake.sh:121-123` (I2), `README.md:516` (I3), `.sbx/README.md:64` and `changelog.d/239.md:9` (I4), `.sbx/README.md:50` (I5). The plan names no wiki module or diagram tool.

**Findings** (round 4; `I` numbers)

- **I1 — blocking — `/codeo:implement`'s.** `.devcontainer/scripts/session-title.sh:23-24` (the #181 header) says that when the ledger cannot be read or written, or `flock` is missing, "the title falls back to `<window title> · <eight characters of the id>` with no number". The code at `:122` does `nn=$(seq_take "$sid" "$own_nn") || nn=$own_nn`: a session whose own title already carries a number keeps it when the ledger fails; only a session with no number of its own gets the unnumbered title. The README and the changelog's #181 bullet already say so; the header was left behind, and the criterion names the header. A resumed session titled `… · 1A-<id8>` with `flock` missing keeps `1A`.
- **I2 — blocking — `/codeo:implement`'s.** `docs/dossier.md:229-232` and `scripts/intake.sh:121-123` give as the reason a rebuilt push is safe that a retry "takes this clone's copy of each file it commits, so a file two writers both changed ends as the retrying writer's, which is why each file has one writer". For `commit <N>`, `paths=("$base/$dir")` (`scripts/intake.sh:483`), so `build` re-adds every file in the clone's directory, changed or not. The same engineer on two machines is one writer with two clones: machine 2 restores `<N>/issue.md`, machine 1 edits and pushes it, machine 2 edits `<N>/notes.md` and commits, and `issue.md` goes back to the old text. "Each file has one writer" does not prevent that, so the sentence added in round 4 is untrue as written. The true reason: a retry commits exactly what the first attempt would have, on origin's new tip, deleting only what `--drop` names, so a retry is no riskier than the first commit; and any commit puts this clone's copy of every file in the directory on the branch.
- **I3 — non-blocking — `/codeo:implement`'s.** `README.md:516` lists "these git writes" as if the list were complete (`commit`, `push`, … `switch -c`), but `hooks/home-guard.sh` also refuses `update-index`, `update-ref`, `notes` and `sparse-checkout` (`:68-69`), and a `git commit` with `--amend`, `--only`/`-o`, `-i`/`--include` or `--` is always refused (`:97-104`) even when it touches only `.codeo/`. `docs/home-checkout.md:46` carries the full list.
- **I4 — non-blocking — `/codeo:implement`'s.** `.sbx/README.md:64` still reads as if `issue` fails only when it clones, and `changelog.d/239.md:9` says the sandbox script stops "instead of opening the installer"; `codeo issue <N> --sandbox` with no branch runs the host's `git` for the `.lookup.git` clone (`.devcontainer/codeo:643-658`) before `.sbx/codeo-sandbox.sh:386-391` is reached, so through the `codeo` command the installer can still open. True for `codeo-sandbox.sh issue <N> <branch>` run directly.
- **I5 — non-blocking — `/codeo:implement`'s.** `.sbx/README.md:50`: "hold on macOS, and on Linux and WSL2 as far as they were tried" suggests Linux evidence that does not exist (`docs/dev-environment-sbx-evaluation.md` and `:64` say Linux was never tried).
- **I6 — non-blocking — accepted (round 1's F4).** `tests/live-signal.test.sh:333-334` asserts `exit` from a stale `rc`; the file's existing pattern, accepted for the pull request.

Accepted for the pull request, as in rounds 2 and 3: F3 (`fact_lan` records `(WSL2 VM, <distro>)` in either networking mode), F4 and F6 (the `(PR open)` label is kept on purpose). Round 3's H1-H5 recapped: H1 (blocking in round 3) fixed by 3ef8a6a; H2 (blocking in round 3) fixed by f777a7a; H3, H4 and H5 changed by 75eef95, with H4's sentence now I2. No issue was filed by this pass.

**Verdict: back to `/codeo:implement`.**

### Round 5 — 2026-11-29

Graded base: 851014499c4cd85a136546e2ba37b0a2edb78e26

Pass history: re-run from step 0 after the send-back to `/codeo:implement` (round 4) and the implement round that answered it.

**Commands run, with their output**

- `lock.sh verify` → `lock: verified #239 as kbajpai`. Role check exit 0.
- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0). No `also changed on main:` lines and no `Behind:` line.
- `overlap.sh 239` → no output, exit 0; `overlap.sh --outside 239` → no output, exit 0.
- `scope.sh origin/main HEAD` → `suite.shell=true`.
- Build: the `shell` suite's `build` is `true`; exit 0.
- Suite `shell`: `bash tests/run.sh` → `all cases passed`, `exit=0`.
- `bash scripts/containers.sh --check` → only `containers: ok …` lines.
- `git diff --stat 851014499c4cd85a136546e2ba37b0a2edb78e26..HEAD -- CHANGELOG.md skills` → empty (released changelog and skills untouched).
- Independent code review (opus, `QC review:`), given the acceptance criteria and the diff only. Assessment: *Ready*; no critical or important finding. I checked its three minor findings against the code and each holds.

**Acceptance criteria** (one row per `- [ ]` in `init.md`)

| Criterion | Verdict | Settled by |
|---|---|---|
| Each requirement above is fixed, or the pull request names it as dismissed with a reason | met — rounds 3 and 4's blocking findings (H1, H2, I1, I2) are fixed and the reviewer found no blocking defect; three wording notes remain, non-blocking (J1-J3); F3, F4 and F6 are for the pull request description | `docs/skills.md:264`, `docs/release-checklist.md:84-88`, `.devcontainer/scripts/session-title.sh:23-25`, `docs/dossier.md`, `scripts/intake.sh:119-124` |
| `session-start.sh` and `installed_entry` agree on two `superpowers@*` entries, or the comment states the difference; a test pins it | met | `.claude/hooks/session-start.sh:2-6`; `tests/session-start-hook.test.sh`; `tests/install.test.sh` `t_two_superpowers_entries_first_disabled_enables_the_first` |
| `docs/release-checklist.md` step 6 names every release-version stub and example, none in a contradicting group | met — the do-not-move group covers every tag and `--version` stub in `tests/install.test.sh` and none contradicts a move group (reviewer traced each; `docs/updating.md` has only `v1.0.12` and `v1.0.13`) | `docs/release-checklist.md:84-88` against `tests/install.test.sh`; `bash tests/install.test.sh` `all cases passed` |
| `docs/home-checkout.md` says the `codeo` command, not `install.sh`, needs `flock` | met | `docs/home-checkout.md:22` |
| `open_on_macos_without_code_is_one_line` runs on a host with `code` on a standard path; `a_failing_uname_is_not_macos` asserts the exit code | met | `tests/sandbox.test.sh` |
| `bash tests/run.sh` ends `all cases passed` | met | `all cases passed`, exit 0, this pass |
| `inflight.sh` and its header name the archive-to-`pr create` window, and a test covers it | met | `scripts/inflight.sh` header and `waits_of`; `tests/inflight.test.sh` (cases 36, 91, 92) |
| `cleanup.sh` refuses `{issue-number}` and `{a.b}`, accepts `{a,b}` and `{{.Names}}`; the dossier and intake comment state the real reason; the removal-record delete is documented | met — the regex refuses and accepts the named tokens (`tests/cleanup.test.sh`); the stated reason is true for `commit <N>`, imprecise for `commit triage` and `commit cleanup` (J1, non-blocking); the delete procedure matches `scripts/intake.sh` and `tests/cleanup.test.sh:651-657` | `scripts/cleanup.sh`; `docs/skills.md:264`; `docs/dossier.md`, `scripts/intake.sh:119-124` |
| A stale `refs/codeo/verify/*` ref produces its own message, not "cannot reach origin" | met | `scripts/lock.sh` `verify_conflict` and `check_owner`; `tests/lock-verify.test.sh` conflict cases on real git (reviewer reproduced both directions) |
| The #195 test and doc gaps listed above are covered or recorded as accepted | met | `tests/lock.test.sh`, `tests/live-signal.test.sh`, `tests/lock-verify.test.sh`, `docs/handoff.md` flowchart and could-not-check list |
| The README, changelog and header text for #181 match `session-title.sh`, and `seq_file` no longer needs git 2.31 | met — the header says a session whose own title carries a number keeps it when the ledger fails, as `:122` does; `seq_file` anchors a relative `--git-path` on `` (reviewer confirmed from a subdirectory on git 2.53) | `.devcontainer/scripts/session-title.sh:23-25`, `:122`; `.devcontainer/README.md`; `changelog.d/239.md`; `tests/devcontainer.test.sh` |
| Every #213 README and changelog item corrected under `## Unreleased`, and `readme.test.sh` passes | met — corrections live in `changelog.d/239.md` (no `## Unreleased` heading exists; the fragment is what the next release assembles); its header is now `Safe to bump mid-workflow: yes` | `changelog.d/239.md`; `tests/readme.test.sh` `all cases passed` |
| `bash tests/run.sh` passes | met | as above |
| `README.md:173`, `:562`, `:27`, `:542-544`, `.devcontainer/README.md:106` and the WSL2 sentence match what the code prints | met — `fact_lan` still records the unconditional WSL2 label, accepted for the pull request | `README.md` against `scripts/doctor.sh`, `.devcontainer/codeo`, `skills/close/SKILL.md` (reviewer re-read each) |
| Each finding listed above is fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist | — |
| `/codeo:meta`'s no-record container advice says where to run `devcontainer-start.sh`; a test covers it | met | `scripts/meta.sh:31`; `tests/meta.test.sh` |
| `hits.awk`'s header states what it cannot detect | met | `tests/fixtures/pipefail-safe/hits.awk:9-11` |
| `bash tests/readme.test.sh` and `bash tests/run.sh` pass | met | both `all cases passed` |
| Every finding above is fixed or recorded as accepted in the pull request description | not yet checkable — the pull request does not exist | — |

**Documentation check.** Round 4's I1-I5 are fixed and the reviewer re-read each against the code: the `session-title.sh` header matches `:122`; the intake and dossier reason is true for `commit <N>`; the README edit-guard paragraph is partial and says so, and its `.codeo/` exemptions match `hooks/home-guard.sh`; `.sbx/README.md`'s Command Line Tools bullet and macOS lead-in are accurate. Imprecise, none blocking: `docs/dossier.md` and `scripts/intake.sh:122-124` (J1), `scripts/inflight.sh:19-21` and `docs/handoff.md:374-376` (J2), `changelog.d/239.md:9` (J3). The plan names no wiki module or diagram tool.

**Findings** (round 5; `J` numbers)

- **J1 — non-blocking — `/codeo:implement`'s.** `docs/dossier.md` (the "Several engineers push here at once" bullet) and `scripts/intake.sh:122-124` say "Like any commit it puts this clone's copy of every file in the directory on the branch". That holds for `commit <N>` (`paths=("$base/$dir")`); `commit triage` and `commit cleanup` add only the caller's own run files, `ledger.md` (merged by fingerprint through `merge_ledger`, not replaced) and `removed/` (`run_paths`). The page says so a few lines earlier.
- **J2 — non-blocking — `/codeo:implement`'s.** `scripts/inflight.sh:19-21` and `docs/handoff.md:374-376` describe the `/codeo:close` wait as the window from `close`'s archive push to `pr create`; the line stays `/codeo:close` until `close` writes the `#<number> <url>` record (step 6, after `pr create`). A close interrupted between `pr create` and the record shows `/codeo:close` with the pull request already open, which is right (close still owes the record); only the description is off.
- **J3 — non-blocking — `/codeo:implement`'s.** `changelog.d/239.md:9` says the Command Line Tools stop applies "when it is run directly", naming only the branchless `codeo issue <N> --sandbox` as the exception; `codeo issue <N> <branch> --sandbox` runs no host `git` and reaches `codeo-sandbox.sh issue` too (`.devcontainer/codeo:831-835`), so it gets the stop. `.sbx/README.md:64` words it correctly.
- **J4 — non-blocking — accepted (round 1's F4).** `tests/live-signal.test.sh:333-334` asserts `exit` from a stale `rc`; the file's existing pattern, accepted for the pull request.

Accepted for the pull request, as in rounds 2 to 4: F3 (`fact_lan` records `(WSL2 VM, <distro>)` in either networking mode), F4 and F6 (the `(PR open)` label is kept on purpose). Round 4's I1 and I2 (blocking in round 4) are fixed by d76d6eb and 42aa185; I3-I5 by ae1c77e. J1-J3 are recorded for the pull request description and open no further round. No issue was filed by this pass; no shared environment is configured, so no lease is held or released.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-11-29 — round 1 stopped at step 2: Q1 raised (overlap with #240's test files) · cost: 0m · opus-5-5 358k in + 406k cached / 960 out
- 2026-11-29 — round 1 graded: back to /codeo:plan (F1 blocking) · cost: 12m · opus-5-5 529k in + 8.2M cached / 33k out · sonnet-5-5 397k in + 4.5M cached / 10k out
- 2026-11-29 — round 2 graded: back to /codeo:plan (G1 blocking: docs/handoff.md still describes the old waits: line); Q2 raised and answered · cost: 11m · opus-5-5 725k in + 13.9M cached / 43k out · sonnet-5-5 542k in + 1.7M cached / 1k out
- 2026-11-29 — round 3 graded: back to /codeo:implement (H1, H2 blocking: the removal-record delete order and the release checklist do-not-move group are untrue as written) · cost: 6m · opus-5-5 138k in + 2.1M cached / 15k out · sonnet-5-5 38k in + 2.2M cached / 11k out
- 2026-11-29 — round 4 graded: back to /codeo:implement (I1, I2 blocking: the #181 header sentence and the stated reason a rebuilt push is safe are untrue) · cost: 8m · opus-5-5 386k in + 5.3M cached / 28k out · sonnet-5-5 35k in + 2.2M cached / 7k out
- 2026-11-29 — round 5 graded: clear, forward to /codeo:close (J1-J3 non-blocking wording notes) · cost: 7m · opus-5-5 459k in + 5.9M cached / 26k out · sonnet-5-5 21k in + 585k cached / 465 out
