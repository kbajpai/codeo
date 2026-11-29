# Issue #239 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/239 |
| Branch | `docs/239-close-low-priority-qc-leftovers` |
| Updated | 2026-11-29 |

## Where this stands

Round 3, after a send-back from `/codeo:qc` round 2: the round 3 plan is approved and saved at `docs/plans/2026-11-29-close-low-qc-leftovers-239-round-3.md`, the footprint overlap checks are clean, and the outcome is written. Next: `/codeo:implement`.

**What exploration found, before the questions.**

- **Already fixed on `main`, so recorded as such:** #213's `TODO-set-me` sentences (README `:177` and `:572`, from #193, pinned by `doctor-skips`); #185's F4 (`.devcontainer/README.md` now names the stop-failure line for both a refusal and a cannot-check); #173's F3 "step 6 does not name `docs/updating.md`" (it does now); #195's "failed `assignee-add` is recorded" (init writes it under `## Notes` and `lock.sh verify` refuses on it); the no-`restore` half of #206 (`record` no longer calls `restore`); #181's "state path is a directory" test (`session_title_falls_back_to_the_old_shape`).
- **Verified false today (these are the real defects):** `README.md:177`/`:572` omit that `priority-labels` prints nothing and `schema` can say `ok`; the `{issue-number}` and `{a.b}` tokens pass `cleanup.sh`'s placeholder check; `seq_file`'s fallback joins the wrong root and `--path-format=absolute` needs git 2.31; `hits.awk` misreads heredoc and multi-line-string bodies and flags `grep -e -q x`; `docs/home-checkout.md:22` puts `flock` on `install.sh`; `scripts/meta.sh:31` omits where `devcontainer-start.sh` runs from.
- **No `## Unreleased` heading and no `changelog.d/` exist.** `CONTRIBUTING.md:31` says `CHANGELOG.md` is edited only by `tools/changelog.sh assemble`, and an issue's entry is `changelog.d/<issue>.md`. Four of the corrections the issue asks for sit in released sections (v1.0.10 #176 bullet, v1.0.11 `Shared state:` and `Safe to bump`, v1.0.12 #181 bullet, v1.0.13 #193 and #224 bullets). See Q1.
- **Not verifiable from this container, so recorded as accepted rather than guessed:** whether a new hosted session loads the plugins (R2-F5, `CONTRIBUTING.md:15` already hedges); whether `codeo open <N> --sandbox` on a Mac connects VS Code to the sandbox (F18, T14 already says "Not shown"); whether `networkingMode=mirrored` changes the LAN address (no WSL here). I will say so in the pull request rather than add claims.

## Questions

### Q1 — How do the corrections to already-released changelog text land?

**Why it matters:** the issue says "corrected under `## Unreleased`", but there is no such heading, and `CONTRIBUTING.md:31` forbids editing `CHANGELOG.md` by hand. The choice decides whether the plan has a `changelog.d/239.md` task or a task that edits released sections, and whether `tools/changelog.sh` and its tests are touched. Affected text: #176's bullet (v1.0.10), #213's `Shared state:` and `Safe to bump mid-workflow: yes` (v1.0.11), #181's bullet (v1.0.12), #193's missing `doctor-skips` and #224's `open` wording (v1.0.13).
**Options:** one `changelog.d/239.md` fragment that restates each correction as a bullet, with a `Shared state:` line naming #195's `resumed: by` owner read and #204's close-phase read, and a `Safe to bump mid-workflow:` caution carrying #195's caveats (recommended: it follows the repo's own rule, and the next release is the first that can carry it; the released sections stay as shipped) · edit the released sections in place (rewrites shipped release notes against `CONTRIBUTING.md:31`) · fragment only for new facts, and record the rest as accepted.

**Answer:**
Fragment (the engineer, in conversation: "Go with your picks", taking the recommended option). One `changelog.d/239.md`; released sections stay as shipped.

### Q2 — Should the session-start hook and `installed_entry` agree, or should the comment say they differ?

**Why it matters:** with two `superpowers@*` entries, the first disabled, the hook skips (any enabled entry counts) and `install.sh` enables the first. Making them agree changes the hook's jq and its `yes`/`no` test expectations; documenting the difference changes two comments and adds one test that pins today's behaviour.
**Options:** keep the hook as it is, fix its header and line 16's "both counts", and add a test that pins "skips" for that input (recommended: #173's plan chose this deliberately, and a skip when any enabled `superpowers@*` exists is the safe direction) · make the hook judge only the first entry, as `installed_entry` does, and pin "installs".

**Answer:**
Keep the hook, fix its comments, pin "skips" with a test (the engineer, in conversation: "Go with your picks").

### Q3 — How far does the `inflight.sh` archive-to-`pr create` window go?

**Why it matters:** the acceptance criterion says `inflight.sh` and its header name the window and "a test covers it". A comment alone cannot be tested. Reading `close.md` for a `— pull request opened` round (`#<N> <url>`) needs no network and lets `waits:` say `/codeo:close` while no PR is recorded and `review — dossier archived` once one is; it also changes the fixtures of `tests/inflight.test.sh` cases for #36 and #9, and the `(PR open)` label stays because `--tsv` and `skills/init`/`triage` read the `pr-open` token.
**Options:** read `close.md`, change only the `waits:` line and the header, keep the `(PR open)` label and the `pr-open` token, add a no-PR-record case (recommended) · comment-only, and record the test as accepted · also relabel `(PR open)` (touches the `--tsv` token and two skills; not recommended).

**Answer:**
Read `close.md`; change only `waits:` and the header; keep the `(PR open)` label and `pr-open` token; add a no-PR-record case (the engineer, in conversation: "Go with your picks").

### Q4 — What does a stale `refs/codeo/verify/*` ref report?

**Why it matters:** `lock.sh check_owner` sends the fetch's stderr to `/dev/null`, so a git D/F ref conflict reads "cannot reach origin". The fix decides whether `check_owner` keeps the first line of git's error or tests for the conflict first.
**Options:** keep the first line of the fetch's stderr in the refusal, as `codeo: could not check who owns #N: could not update refs/codeo/verify/<branch>: <git's line>`, keeping the `could not check` prefix tests and docs assert, and keeping "cannot reach origin" for a real unreachable origin (recommended: it reports any cause, not just this one) · delete a conflicting private ref before the fetch (the ref is private and regenerated, but the finding asks to *report* the cause, and a deletion hides it) · flatten the ref name (removes the conflict, but changes where the ref lives and what `docs/handoff.md` and `tests/skills-doc.test.sh` name).

**Answer:**
Keep the first line of the fetch's stderr in the refusal (the engineer, in conversation: "Go with your picks").

### Q5 — Is the WSL2 LAN-address caveat reworded, or does `fact_lan` learn `mirrored`?

**Why it matters:** `wsl_version()` reads only the kernel release, and I cannot probe the networking mode here or in CI. Detecting it adds code in both copies of `codeo-host.sh` (byte parity), new test stubs, and a probe nobody has verified; rewording changes three pages and no code. The memory caveat is true in either mode and stays.
**Options:** reword the README, `.devcontainer/README.md` and `.sbx/README.md` to say the address caveat holds in NAT mode and that under `networkingMode=mirrored` the address is the Windows machine's; make no code change (recommended) · detect `mirrored` and drop the suffix, with stubs and tests.

**Answer:**
Reword to NAT mode only; no code change (the engineer, in conversation: "Go with your picks").

### Q6 — Does `hits.awk` handle the forms #193's F3 named, or state that it cannot?

**Why it matters:** probing the real awk showed: `|&`, `| command grep -q` and `| sudo grep -q` are missed; `grep -e -q x` is flagged though `-q` is the pattern; heredoc bodies and multi-line quoted strings are read as code. Handling them means heredoc tracking and word skipping in the awk plus fixture lines and bumped counts (`flagged.sh:6`, `flagged.sh:4`) in two tests; documenting means one "Limits:" sentence kept in step in three copies (`hits.awk`, `tests/pipefail-safe.test.sh`, `tests/readme.test.sh`).
**Options:** document every form as a limit, in all three copies (recommended: no test statement in this repo uses any of them, and the issue accepts "states it cannot detect") · handle them and add a fixture line per form.

**Answer:**
Document every form as a limit, in all three copies (the engineer, in conversation: "Go with your picks").

### Q7 — #240 and this plan touch the same files. Proceed alongside it?

**Why it matters:** `#240` (`fix/240-close-medium-priority-qc-leftovers`, assignee kbajpai, step plan, waits for `/codeo:implement`) lists these files in its footprint, and this plan would edit them too: `README.md`, `docs/dossier.md`, `docs/skills.md`, `docs/home-checkout.md`, `docs/release-checklist.md`, `CONTRIBUTING.md`, `.devcontainer/README.md`, `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo`, `scripts/intake.sh`, `tests/inflight.test.sh` (via its `tests/*.test.sh`), `tests/codeo-command.test.sh`, `tests/intake.test.sh`. The edits are to different paragraphs, but a shared file means the second branch to merge rebases text edits, and `.devcontainer/codeo` and its template must keep byte parity on both branches.
**Options:** *proceed and coordinate*: the second pull request rebases, with `bash scripts/containers.sh --check` run after the rebase (recommended: the paragraphs differ, and waiting would hold a documentation fix behind a larger change) · *sequence after #240* · *re-scope* to drop `.devcontainer/codeo`, `scripts/intake.sh` and their tests (the #206 reason sentence and the removal-record procedure would then wait).

**Answer:**
Proceed and coordinate (the engineer, in conversation: "Go with your picks").

### Q8 — #240 holds `exclusive:skill:close`. This plan edits `skills/close/SKILL.md`. What then?

**Why it matters:** `skill:close` is a configured exclusive resource (`skills/**`, `tests/*-skill.test.sh`), and `#240` lists `skill:close, skill:init, skill:triage`. This plan's only edit in that resource is #195's `close` wording: `skills/close/SKILL.md:759` and `:815` say "the assignee" where rule close-16 (`:710-717`) removes the *recorded owner*, plus a line in `tests/close-skill.test.sh` that pins it. Two changes to one exclusive resource on parallel branches do not merge cleanly. If I take the lock, `/codeo:implement` for #239 waits for #240's `/codeo:close`.
**Options:** *lock* `skill:close` behind #240, which holds the lease until it merges (what the rule would otherwise default to) · *re-scope*: drop the two `close` wording edits from this plan, record them in the pull request as left to #240 and offer to file them with `/codeo:issue` (recommended: it is two sentences in a skill, and it keeps every other task unblocked) · *proceed and coordinate* (not recommended for an exclusive resource).

**Answer:**
Re-scope: drop the two `skills/close/SKILL.md` wording edits and their pin; record them in the pull request as left to #240 (the engineer, in conversation: "Go with your picks").

### Q9 — Which of #240's pushed paths does this plan overlap, and how is each handled?

`overlap.sh` compared the footprint as committed against every other pushed workflow and printed these lines for **#240** (branch `fix/240-close-medium-priority-qc-leftovers`, assignee `kbajpai`, step `plan`, waits for `/codeo:implement`): `docs/plans/2026-11-29-close-medium-qc-leftovers-240.md`, `glob:.devcontainer/README.md`, `glob:README.md`, `glob:docs/container-templates.md`, `glob:docs/dossier.md`, `glob:docs/home-checkout.md`, `glob:docs/plans/2026-11-29-close-medium-qc-leftovers-240.md`, `glob:docs/release-checklist.md`, `glob:docs/skills.md`, `glob:scripts/intake.sh`, `glob:tests/*.test.sh`. Q7 settled the principle (proceed and coordinate); this records it per overlap, as `overlap.sh` requires.

- `docs/plans/…-240.md` and `glob:docs/plans/…-240.md` are an artifact of this plan's coarse `docs/**` glob, not an edit: this plan only creates `docs/plans/2026-11-29-close-low-qc-leftovers-239.md`. I will narrow `files:` to the specific `docs/` pages the tasks touch, so these two lines drop out.
- The rest are real shared files. This plan's edits: `README.md` (doctor, step 6, `jq`, WSL, the over-general sentences), `.devcontainer/README.md` (`:90`, `:112`, `:229`, `:330`, `:357`), `docs/container-templates.md:168`, `docs/dossier.md` (the rebuilt-push reason), `docs/home-checkout.md:22`, `docs/release-checklist.md` step 6, `docs/skills.md:264`, `scripts/intake.sh:117-118` (a comment), and `tests/*.test.sh` (about fifteen test files, each a new case or a tightened assertion). #240's plan edits `scripts/intake.sh`'s run-file behaviour and the same pages for #192, #198, #207, #217, #233 and #190.

**Why it matters:** if proceeding alongside #240, the footprint's `sequenced:` line says `beside #240` and no task changes; the second branch to merge rebases. If sequencing, this plan waits for #240's pull request to merge before `/codeo:implement` starts. If re-scoping, `scripts/intake.sh`, `docs/dossier.md` and `docs/skills.md` leave Task 2 (the rebuilt-push reason and the removal-record delete procedure).
**Options:** *proceed and coordinate* (recommended, as in Q7: the edits are to different paragraphs, and `scripts/intake.sh` here is one comment) · *sequence after #240* · *re-scope* as above.

**Answer:**
Proceed and coordinate (the engineer, in conversation: "proceed and coordinate"). `sequenced:` records `beside #240`; `files:` is narrowed to the specific `docs/` pages.

### Q10 — How should `lock.sh` handle a stale `refs/codeo/verify/*` ref that conflicts with the fetch? (send-back from qc.md round 1, F1)

**Why it matters:** round 1's Q4 answer (keep the first line of git's stderr) produces `error: some local refs could not be updated; try running` on git 2.53: cut off, and naming no ref. Naming the conflicting ref means `check_owner` looks for it after a failed fetch and refuses with the ref and the command that clears it; deleting it means `lock.sh` removes a ref on its own and retries.
**Options:** name it and refuse, with `git update-ref -d <ref>` as the fix, and a generic "fetch failed" wording carrying git's text for every other fetch error (recommended) · delete it and retry.

**Answer:**
Name it and refuse (the engineer, through the question tool, 2026-11-29).

### Q11 — Which of QC's non-blocking findings go into round 2 with F1?

**Why it matters:** each one adds a task: F2 rewrites the changelog fragment's header lines, F5 moves a bullet in `.sbx/README.md`, F7 moves the Command Line Tools guard before the tracker prompt, F8 adds a test to `tests/install.test.sh`, F9 adds the stale-ref refusal to `docs/handoff.md`. F4 and F6 would be recorded as accepted either way.
**Options:** F1 + F2, F5, F7, F8, F9 (recommended) · F1 and F2 only · F1 only.

**Answer:**
F1 + F2, F5, F7, F8, F9; F4 and F6 recorded as accepted (the engineer, through the question tool, 2026-11-29).

### Q12 — F3: `fact_lan` still records `(WSL2 VM, <distro>)` under mirrored networking. Accept, or soften the recorded note?

**Why it matters:** softening the note changes both copies of `codeo-host.sh`, the host tests and the README strings that pin the text; accepting changes nothing and is recorded in the pull request.
**Options:** record as accepted (recommended; Q5 chose wording only, and mirrored mode cannot be probed here) · soften the recorded note.

**Answer:**
Record as accepted (the engineer, through the question tool, 2026-11-29).

## Notes

Decisions I took without a question, because the code or `CONTRIBUTING.md` settles them. Say so in the answers if any is wrong.

- **No code change unless a criterion asks for one.** Code tasks: `cleanup.sh` placeholder pattern (`\{[A-Za-z0-9_][A-Za-z0-9_.-]*\}`, so `{issue-number}` and `{a.b}` are refused and `{a,b}` and `{{.Names}}` pass; `{1..3}` becomes refused and a test pins that), `seq_file` (`--git-path` anchored on `$here`, not the toplevel, so the ledger stays in the common dir and git 2.31 is not needed), `scripts/meta.sh:31` (says "from the clone's root"; four `has` lines in `tests/meta.test.sh` change with it), `.sbx/codeo-sandbox.sh` (F17: on macOS with no usable git, one line before the clone), and the tests that pin each.
- **Test-only fixes:** `open_on_macos_without_code_is_one_line` runs on every host by giving `sb_run` a PATH override; `a_failing_uname_is_not_macos` asserts exit 1; `unreadable_record_says_so` prints the `overlay.test.sh:123` skip note under uid 0 and the gap is recorded as accepted; a `*` in `sbx version` text gets a case in `t_engine_line_names_sbx`; `record ""` (quoted) and `record 0` get cases; the weak `assert_contains "local" "local"` becomes the real note; a `take` web-checkout case with an `unverified` login and a web + variable + failing `/user` live-signal case are added.
- **Documentation only:** the doctor-skips sentences (README `:177`, `:572`, F1/F2, keeping every backticked skipped-check name in the one "config is unusable" sentence, which `doctor-skips` pins); README step 6 (whose watch, and `web`); `.devcontainer/README.md:112` list; the `codeo-root:` first symptom for a host without `jq`; the container `open` wording at `.devcontainer/README.md:330` and `docs/container-templates.md:168`; the four over-general README sentences and the two placement notes; `<id8>` defined in the README; the `flock` sentence; `docs/release-checklist.md` step 6 (by role: ordering, refused, asked-for, so it does not need re-editing each release); T14 (second `codeo issue 176 --sandbox --yes`, the later `rm` "inferred, not pasted"); `.sbx/README.md` On macOS (drop the repeated last bullet, say which bullets hold on every host); the `docs/dossier.md` and `scripts/intake.sh` "reason a rebuilt push is safe"; the removal-record delete procedure (delete the local file, then `commit cleanup --drop`, other clones delete theirs first), which I will run by hand before documenting it; the `verify` flowchart's no-owner and could-not-check edges.
- **Dismissed with a reason in the pull request:** F13 (the literal `<N>` in the macOS missing-`sbx` message, optional and a placeholder like the usage lines); F18 and R2-F5 (unverifiable here); #195's `ls-remote` tail matching (judged: it can only fail closed, one comment added); #195's "later step reads the `assignee-add` note" (judged: `verify` reads the assignees themselves, which is the stronger check); the #227 minors on `hostname -I`/macOS tunnel caveat (accepted in #227's QC, recorded; the docs already limit the caveat to Linux with `ip`), the duplicated footer suffix in `meta.sh` (one shared variable, output unchanged) and `tests/meta-skill.test.sh:109` (a footprint note, nothing to change).
- **The `.sbx/README.md` curl line** moves under `## The host record`.





## Outcome

**Plan:** `docs/plans/2026-11-29-close-low-qc-leftovers-239.md` (unstaged, approved by the engineer). **Shape:** an executable plan under `$PLANS` (12 tasks, each ending in its own proof command); no reference doc, since nothing here is a standing decision.

**Decisions** (Q1-Q9, all taken at the recommended option in conversation): corrections to released text go in one `changelog.d/239.md` fragment, never into a released section (Q1); the session-start hook keeps its behaviour, its comments are fixed and a test pins "skips" (Q2); `inflight.sh` reads `close.md` for the pull-request round, changing only `waits:` and the header and keeping the `(PR open)` label and `pr-open` token (Q3); `check_owner` keeps the first line of the fetch's stderr in its refusal (Q4); the WSL2 LAN caveat is reworded to NAT mode only, no code (Q5); `hits.awk`'s limits are documented in three copies, not handled (Q6); proceed and coordinate with #240 on the shared paragraphs (Q7, Q9); the two `skills/close/SKILL.md` "the assignee" edits are dropped and left to #240, so this plan holds no exclusive resource (Q8).

**Rejected:** editing released changelog sections in place; making the hook judge only the first entry; relabelling `(PR open)`; deleting or flattening the private verify ref; detecting `networkingMode=mirrored`; handling the `hits.awk` forms; locking or sequencing behind #240.

**Documentation pages the plan changes:** `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/dossier.md`, `docs/skills.md`, `docs/handoff.md` (the verify flowchart), `docs/container-templates.md`, `docs/home-checkout.md`, `docs/release-checklist.md`, `docs/extension-points.md` (if it describes the placeholder characters), `docs/dev-environment-sbx-evaluation.md` (T14).

**Intake questions resolved here:** none (init.md's "Open at intake" named only the #240 overlap, answered by Q7-Q9). No `/codeo:issue` filed; the two dropped `close` wording edits are named in the pull request for #240. The `engineering` skills (system-design, architecture) were not used: no new component or technology choice.



### Round 2

2026-11-29
(send-back from qc.md round 1)

**Plan:** `docs/plans/2026-11-29-close-low-qc-leftovers-239-round-2.md` (unstaged until committed, approved by the engineer). **Shape:** an executable plan under `$PLANS`, 6 tasks, each ending in its own proof command; round 1's plan stands for everything it does not change.

**Decisions** (Q10-Q12, taken through the question tool): the stale verify-ref refusal names the conflicting ref and the command that clears it (`git update-ref -d <ref>`), refuses, and deletes nothing (Q10); F2, F5, F7, F8 and F9 go into this round, F4 and F6 are recorded as accepted (Q11); F3, the unconditional `(WSL2 VM, <distro>)` label in `fact_lan`, is recorded as accepted (Q12).

**Rejected:** deleting the stale ref and retrying; fixing only F1 or only F1 and F2; softening the recorded WSL2 note.

**Documentation pages the plan changes:** `docs/handoff.md` (the could-not-check list), `.sbx/README.md` (the `## On every host` and `## On macOS` bullets), `changelog.d/239.md`.

**Intake questions resolved here:** none. No `/codeo:issue` filed. The `engineering` skills were not used: no new component or technology choice.

The footprint is unchanged from round 1 except that it lists this round's plan file; `overlap.sh --outside 239` and `overlap.sh 239` print nothing.

### Round 3

2026-11-29
(send-back from qc.md round 2)

**Plan:** `docs/plans/2026-11-29-close-low-qc-leftovers-239-round-3.md` (unstaged until committed, approved by the engineer). **Shape:** an executable plan under `$PLANS`, 6 tasks, each ending in its own proof command; rounds 1 and 2 stand for everything it does not change.

**Decisions** (taken without a question, the code and QC's findings settling them): G1 (blocking) corrects `docs/handoff.md`'s `waits:` paragraph to the `close.md` pull-request round the code reads; G2 names every stale child ref, singular message for one and a plural one with a single `git for-each-ref … | git update-ref --stdin` command for several; G3 drops the removal record on the branch first, then each clone deletes its copy; G4 moves the `sbx setup ssh` pre-trust warning to `## On macOS`; G6 says which `rm` the pasted `removed` row belongs to; G7 widens the "do not move" lead-in so `v1.0.5` needs no parenthetical; G8 names both disagreements in the changelog fragment. G5 is recorded as accepted (round 1's F4).

**Rejected:** naming only the parent ref for G2; leaving the record's delete order and documenting the `restore` window; any change under `skills/**` (so `skills/triage/SKILL.md:340` stays).

**Documentation pages the plan changes:** `docs/handoff.md`, `docs/skills.md`, `.sbx/README.md`, `docs/dev-environment-sbx-evaluation.md`, `docs/release-checklist.md`, `changelog.d/239.md`.

**Intake questions resolved here:** none. No `/codeo:issue` filed. The `engineering` skills were not used: no new component or technology choice.

The footprint is round 2's plus this round's plan file; `overlap.sh --outside 239` and `overlap.sh 239` print nothing.

### Footprint

```
files:      scripts/cleanup.sh, scripts/inflight.sh, scripts/lock.sh, scripts/intake.sh, scripts/meta.sh, .devcontainer/scripts/session-title.sh, .sbx/codeo-sandbox.sh, templates/containers/.sbx/codeo-sandbox.sh, .claude/hooks/session-start.sh, tests/**, README.md, .devcontainer/README.md, .sbx/README.md, docs/dossier.md, docs/skills.md, docs/handoff.md, docs/container-templates.md, docs/home-checkout.md, docs/release-checklist.md, docs/extension-points.md, docs/dev-environment-sbx-evaluation.md, docs/plans/2026-11-29-close-low-qc-leftovers-239.md, docs/plans/2026-11-29-close-low-qc-leftovers-239-round-2.md, docs/plans/2026-11-29-close-low-qc-leftovers-239-round-3.md, changelog.d/239.md
wiki:       none
exclusive:  none
sequenced:  beside #240 — shared docs, README and test paragraphs (Q7, Q9); rescoped — the two skills/close/SKILL.md wording edits dropped because of #240 (Q8)
```

## Log

- 2026-11-29 — Q1-Q8 raised · cost: unavailable
- 2026-11-29 — Q1-Q8 answered in conversation ("Go with your picks"); plan drafted, awaiting approval · cost: unavailable
- 2026-11-29 — plan approved and saved; footprint committed; overlap.sh raised Q9 · cost: unavailable
- 2026-11-29 — planned: docs/plans/2026-11-29-close-low-qc-leftovers-239.md · cost: 38m · fable-5-2 80k in + 403k cached / 10k out · sonnet-5-5 686k in + 20.5M cached / 147k out
- 2026-11-29 — round 2 (send-back from qc.md round 1): Q10-Q12 raised and answered through the question tool; round 2 plan drafted, awaiting approval · cost: 4m · fable-5-2 419k in + 1.3M cached / 11k out
- 2026-11-29 — planned round 2: docs/plans/2026-11-29-close-low-qc-leftovers-239-round-2.md · cost: 8m · fable-5-2 426k in + 2.2M cached / 12k out · sonnet-5-5 429k in + 28k cached / 2k out
- 2026-11-29 — planned round 3: docs/plans/2026-11-29-close-low-qc-leftovers-239-round-3.md · cost: 5m · sonnet-5-5 56k in + 1.5M cached / 13k out
