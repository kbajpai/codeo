# Intake collisions (#198) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Two engineers using `/codeo:triage`, `/codeo:cleanup`, `/codeo:issue` and `/codeo:close` at the same time no longer overwrite each other's run files, drafts, ledger decisions or archives.

**Architecture:** `scripts/intake.sh` learns who is acting (`lib/identity.sh`'s `codeo_whoami`) and owns every name under `.codeo/intake/` that belongs to one engineer: `run-file` and `draft-dir` choose them, `commit` pushes only the caller's own, and `--drop` refuses someone else's draft. `merge_ledger` ranks decisions in two tiers. A new `scripts/archive.sh` is the only thing that moves a dossier into or out of `done/`, and refuses when the destination exists. The skills call these instead of choosing names or running `git mv` themselves.

**Tech Stack:** bash, git plumbing, awk; the suite is `bash tests/run.sh [pattern]` (suite `shell`).

**Spec:** the six decisions in `.codeo/198/plan.md` Q1-Q6 (no separate reference doc; the pages that describe the behaviour are updated in Tasks 7-8).

---

## Global Constraints

- **Out of scope (issue):** changing the dossier format otherwise. Only names under `.codeo/intake/` and two merge/move rules change.
- **Nothing is removed or renamed on `codeo/intake`** apart from what `docs/dossier.md → Intake` already allows (a `new-*` directory at its rename). Old `triage/<date>.md`, `cleanup/<date>.md` and `new-<slug>/` stay; they are nobody's (Q3).
- **Names (Q1):** run file `<YYYY-MM-DD>.<login>.md`, later runs that day `<YYYY-MM-DD>.<login>.2.md`, `.3.md`…; draft directory `new-<slug>.<login>/`. A GitHub login and a slug hold letters, digits and hyphens, never a dot, so the first dot ends the date and the next ends the login. The login is compared as an exact string.
- **Login source:** `codeo_whoami` (`lib/identity.sh`). `commit` of `triage`, `cleanup` or a `new-*` directory needs it and stops with its `codeo:` line when it fails; `commit <N>`, `restore` and every `lease` verb stay login-free.
- **Ledger (Q4):** a decision cell starting `deferred` or `fix named` is weak; every other is firm. A weak row never replaces a firm row; a firm row always replaces a weak; within a tier the later date wins and a tie keeps the local row.
- **Archive (Q5/Q6):** `/codeo:close` runs `git mv` on a dossier only through `scripts/archive.sh`. That makes this plan edit `skills/close/SKILL.md` and `tests/close-skill.test.sh`, which #220 holds under `exclusive:skill:close` (Q6: wait behind #220 for the lease).
- **Leases:** `exclusive:` is `skill:triage, skill:cleanup, skill:issue, skill:close`. No shared environment is configured: no task needs one, and all tasks run in this checkout.
- **Documentation moved:** `docs/dossier.md` (Intake), `docs/skills.md` (the triage, cleanup, issue and close entries), `docs/skills-inventory.md` and its pin where a rule's text changes, `changelog.d/198.md`. `docs/handoff.md` names `.codeo/intake/triage/` only generally and stays as it is.
- **Proof form:** no `filter` is configured for suite `shell`, so each task's proof is `bash tests/run.sh <pattern>` (the suite's `test` command with its own pattern argument); Task 9 runs the whole suite.
- **Invariants document:** none configured.

## File Structure

| File | Change |
|---|---|
| `scripts/intake.sh` | login helper, `run-file`, `draft-dir`, owned-files-only `commit`, `--drop` guard, tiered `merge_ledger`, header comment |
| `scripts/archive.sh` | new: `archive.sh <N>` / `archive.sh --undo <N>` |
| `skills/triage/SKILL.md`, `skills/cleanup/SKILL.md`, `skills/issue/SKILL.md`, `skills/close/SKILL.md` | call the new verbs and script |
| `tests/intake.test.sh`, `tests/archive.test.sh` (new) | behaviour cases |
| `tests/triage-skill.test.sh`, `tests/cleanup-skill.test.sh`, `tests/issue-skill.test.sh`, `tests/close-skill.test.sh` | wording guards |
| `docs/dossier.md`, `docs/skills.md`, `docs/skills-inventory.md`, `tests/fixtures/skills-inventory.rules.sha256`, `changelog.d/198.md` | documentation |

```mermaid
flowchart LR
    A[triage / cleanup step 0] -->|run-file| B{caller's open run file?}
    B -- yes --> C[resume it]
    B -- no --> D[next free name, counted on origin too]
    E[issue step 3] -->|draft-dir slug| F[new-slug.login]
    C & D & F --> G[commit: caller's own files + ledger only]
    G --> H[merge_ledger: weak never over firm]
    I[close step 4 and un-archive] -->|archive.sh| J{destination exists?}
    J -- yes --> K[refuse, name it]
    J -- no --> L[git mv]
```

---

### Task 1: `intake.sh` knows who is acting; `draft-dir` and the `--drop` guard

**Files:** `scripts/intake.sh`, `tests/intake.test.sh`

- [ ] Write the failing cases in `tests/intake.test.sh`. Add a stub `gh` on `PATH` answering only `gh api user` from `$GH_STUB_USER` (the idiom of `tests/lock-verify.test.sh:51`), and export `GH_STUB_USER` as `{"login":"alice","type":"User"}` for the file. Cases: `draft_dir_prints_new_slug_dot_login` (`intake.sh draft-dir fix-it` prints `new-fix-it.alice`); `draft_dir_refuses_a_bad_slug` (an uppercase or dotted slug exits 1); `draft_dir_refuses_without_a_login` (`GH_STUB_USER=FAIL` exits 1, one `codeo:` line); `drop_removes_the_callers_own_draft`; `drop_refuses_another_logins_draft` (origin holds `new-fix-it.bob/`, alice runs `commit 42 … --drop new-fix-it.bob`: exit 1, stderr names bob, origin unmoved); `drop_of_a_legacy_unowned_draft_is_allowed_and_says_so`; `commit_of_another_logins_draft_is_refused`; `two_drafts_with_one_slug_do_not_overwrite` (alice and bob commit `new-fix-it.alice` and `new-fix-it.bob`; origin holds both).
- [ ] Run `bash tests/run.sh intake` — expected: the new cases FAIL (`unknown verb` / drop succeeds).
- [ ] Implement in `scripts/intake.sh`: `source lib/identity.sh`; `me()` prints the login or dies with `codeo_whoami`'s line; `draft-dir <slug>` (slug `^[a-z0-9]+(-[a-z0-9]+)*$`); in `commit`, when `<dir>` or `--drop`'s argument matches `new-*.*`, compare the text after the first `.` to `me` and refuse a mismatch with `intake: <dir> belongs to <login>, not <you>`; a `new-*` name with no dot is legacy, allowed, with `intake: <dir> names no owner; treating it as yours`. Add both verbs to the usage lines and the header comment.
- [ ] **Proof:** `bash tests/run.sh intake` → `all cases passed`.

### Task 2: `run-file`, and `commit` pushes only the caller's own run files

**Files:** `scripts/intake.sh`, `tests/intake.test.sh`

- [ ] Failing cases: `run_file_triage_names_today_and_login` (`run-file triage` prints `new<TAB>triage/<today>.alice.md`); `run_file_counts_origin_too` (origin holds `triage/<today>.alice.md`, the local folder is empty: prints `new<TAB>…alice.2.md`); `run_file_resumes_only_the_callers_open_run` (alice's file has a `### Q1` with an empty `**Answer:**` and bob's likewise: alice gets `resume<TAB>…alice.md`, never bob's; a run with every question answered is not resumed); `run_file_ignores_unowned_old_files` (`triage/2026-11-07.md` with an open question is never resumed); `two_logins_the_same_day_make_two_run_files` (acceptance criterion 1: both commit; origin holds `<today>.alice.md` and `<today>.bob.md`); `commit_does_not_push_a_stale_copy_of_anothers_run_file` (bob's file in alice's working folder differs from origin's: origin's is unchanged after alice's commit); `commit_triage_still_pushes_the_ledger_and_removed_records`; `cleanup_run_file_is_new_and_owned` (`run-file cleanup`).
- [ ] Run `bash tests/run.sh intake` — expected: the new cases FAIL.
- [ ] Implement: `run-file <triage|cleanup>` reads origin's branch (after the usual `tip`) and the local folder, lists the caller's files matching `^<date>\.<login>(\.[0-9]+)?\.md$`, prints `resume<TAB><path>` for the newest with an open question (an `**Answer:**` line followed only by blank lines up to the next `#` heading) and otherwise `new<TAB><path>` with the next free counter for today. For `triage` and `cleanup`, `commit` builds its path list instead of the whole directory: `ledger.md`, `removed/`, and the caller's own run files; a file it leaves out stays on the branch untouched.
- [ ] **Proof:** `bash tests/run.sh intake` → `all cases passed`.

### Task 3: the ledger never lets a weaker decision replace a firmer one

**Files:** `scripts/intake.sh`, `tests/intake.test.sh`

- [ ] Failing cases beside `commit_unions_the_triage_ledger_rows_by_fingerprint`: `deferred_cannot_replace_filed` (origin `filed #4` dated 2026-10-01, local `deferred` dated 2026-10-09: merged row is `filed #4` — acceptance criterion 2); `deferred_cannot_replace_dismissed`; `fix_named_cannot_replace_filed`; `filed_replaces_deferred_whatever_the_date`; `dismissed_then_filed_still_lands` (firm over firm, later wins); `backlog_becomes_ready_later`; `a_tie_in_one_tier_keeps_the_local_row`. The existing case stays and must still pass (its `stashed`/`dropped`/`kept` cells are firm).
- [ ] Run `bash tests/run.sh intake` — expected: `deferred_cannot_replace_filed` and the `fix_named` and `dismissed` cases FAIL.
- [ ] Implement in `merge_ledger`'s awk: the decision is the cell before the date (`f[n-2]`), lower-cased and trimmed; `weak = decision ~ /^(deferred|fix named)/`. Replace a held row when the incoming row is firmer (held weak, incoming firm), keep the held row when it is firmer, and fall back to `d >= dated[key]` only within one tier. Update the comment above the function.
- [ ] **Proof:** `bash tests/run.sh intake` → `all cases passed`.

### Task 4: `scripts/archive.sh`

**Files:** `scripts/archive.sh` (new), `tests/archive.test.sh` (new)

- [ ] Write `tests/archive.test.sh` on scratch git repos, in the style of `tests/sync-main.test.sh`: `archive_moves_a_live_dossier_to_done` (tracked `.codeo/5/`, `archive.sh 5`: `done/5/init.md` exists, git records a rename); `archive_creates_done_the_first_time`; `archive_refuses_when_done_n_exists` (acceptance criterion 4: exit 1, one `archive:` line naming `.codeo/done/5`, no `done/5/5` nesting, both directories untouched); `archive_refuses_without_a_live_dossier`; `undo_moves_it_back`; `undo_refuses_when_a_live_dossier_exists`; `a_non_number_is_a_usage_error`.
- [ ] Run `bash tests/run.sh archive` — expected: FAIL (`scripts/archive.sh` missing).
- [ ] Write `scripts/archive.sh` (`set -euo pipefail`, `source lib/env.sh`, header comment like `scripts/cleanup.sh`): `archive.sh <N>` runs `mkdir -p $state/done` and `git mv $state/<N> $state/done/<N>`; `archive.sh --undo <N>` the reverse; each first checks source present and destination absent and `die`s with `archive: <dir> already exists; nothing moved`.
- [ ] **Proof:** `bash tests/run.sh archive` → `all cases passed`.

### Task 5: `/codeo:triage` and `/codeo:cleanup` call `run-file`

**Files:** `skills/triage/SKILL.md`, `skills/cleanup/SKILL.md`, `tests/triage-skill.test.sh`, `tests/cleanup-skill.test.sh`

- [ ] Add `must_contain` guards (idiom of `tests/triage-skill.test.sh`): triage names `intake.sh" run-file triage`, `<YYYY-MM-DD>.<login>.md`, "resumes only the caller's own" and drops "A second run on the same day adds `-2`"; its two `intake.sh commit triage` lines stay and a sentence says the commit pushes only the caller's run files and the ledger; the ledger paragraph says a weak decision (`deferred`, `fix named`) never replaces a firm one; cleanup names `run-file cleanup`, `<YYYY-MM-DD>.<login>.md` and drops "a second run on the same day adds `-2`".
- [ ] Run `bash tests/run.sh triage-skill` and `bash tests/run.sh cleanup-skill` — expected: the new guards FAIL.
- [ ] Edit triage's "Where it keeps its record" (the run-file bullet and `triage-01`'s merge sentence), step 0 (call `run-file triage`; `resume` → step 5, `new` → start), and step 4's commit text; edit cleanup's step 0/3 the same way. Keep every `rule` marker.
- [ ] **Proof:** `bash tests/run.sh triage-skill` and `bash tests/run.sh cleanup-skill` → `all cases passed`. (Needs `skill:triage` and `skill:cleanup`.)

### Task 6: `/codeo:issue` and `/codeo:close` call the new verbs

**Files:** `skills/issue/SKILL.md`, `skills/close/SKILL.md`, `tests/issue-skill.test.sh`, `tests/close-skill.test.sh`

- [ ] Guards: issue names `intake.sh" draft-dir`, `new-<slug>.<login>` in steps 3 and 8, and says `--drop` removes only the caller's own draft; close names `scripts/archive.sh" <N>` at step 4 and `archive.sh" --undo <N>` at each un-archive, and `must_lack 'git mv .codeo/done/<N> .codeo/<N>'` and `must_lack 'git mv .codeo/<N> .codeo/done/<N>'`.
- [ ] Run `bash tests/run.sh issue-skill` and `bash tests/run.sh close-skill` — expected: the new guards FAIL.
- [ ] Edit issue steps 3 and 8 (`DRAFT=$(… draft-dir <slug>)` replaces every `new-<slug>`), and every `git mv` in close (`git grep -n 'git mv' skills/close/SKILL.md` lists them: step 4, the conflict and review-feedback un-archives, the resume after the archive push, the stash). A refusal from `archive.sh` is a stop that names the directory in the way. Keep every `rule` marker (`close-17` included).
- [ ] **Proof:** `bash tests/run.sh issue-skill` and `bash tests/run.sh close-skill` → `all cases passed`. (Needs `skill:issue` and `skill:close`.)

### Task 7: documentation — `docs/dossier.md` and `docs/skills.md`

**Files:** `docs/dossier.md`, `docs/skills.md`

- [ ] `docs/dossier.md → Intake`: the draft is `.codeo/intake/new-<slug>.<login>/`, renamed to `<N>/` at filing; run files are `triage/<date>.<login>.md`; the commit takes only the caller's own files; the ledger rule in one sentence (weak never over firm, `deferred` and `fix named`); unowned old files are left alone; "every writer owns a directory no other writer touches" becomes "a file". `→ Where`'s `done/<N>` paragraph says the archive is made by `scripts/archive.sh`, which refuses an existing destination.
- [ ] `docs/skills.md`: the triage, cleanup, issue and close entries name the owned file names and `archive.sh`.
- [ ] **Proof:** `bash tests/run.sh skills-doc` and `bash tests/run.sh readme` → `all cases passed` (the documentation builds and its tests still agree).

### Task 8: the inventory pin and the changelog fragment

**Files:** `docs/skills-inventory.md`, `tests/fixtures/skills-inventory.rules.sha256`, `changelog.d/198.md`

- [ ] Where Tasks 5-6 changed the text of a `rule` sentence (`triage-01`, `close-17`, and any `issue-*` or `cleanup-*` rule they touched), update its line in `docs/skills-inventory.md`, then `bash tests/inventory.test.sh --update` and commit the fixture.
- [ ] `changelog.d/198.md`: header lines `Shared state:` (`names under .codeo/intake/ change: run files carry the author's login and counter, drafts are new-<slug>.<login>; files already on codeo/intake are left as they are`) and `Safe to bump mid-workflow:` (`no — a workflow mid-triage or mid-issue keeps its old-named file; finish or restart it first`), then one bullet per fix: run files, drafts, the ledger, the archive (#198).
- [ ] **Proof:** `bash tests/run.sh inventory` and `bash tests/run.sh changelog` → `all cases passed`.

### Task 9: the whole suite

- [ ] **Proof:** `bash tests/run.sh` → every file `all cases passed`, exit 0. Then `bash scripts/dossier-check.sh .codeo/198` reports nothing new from this plan's files.

## Acceptance criteria → proof

| Criterion | Task, case |
|---|---|
| Two logins running triage the same day produce two run files | 2, `two_logins_the_same_day_make_two_run_files` |
| A `deferred` row cannot replace `filed #N` | 3, `deferred_cannot_replace_filed` |
| Two drafts with one slug do not overwrite each other | 1, `two_drafts_with_one_slug_do_not_overwrite` |
| Archiving into an existing `done/<N>` fails clearly | 4, `archive_refuses_when_done_n_exists` |
| Tests cover each case | Tasks 1-6 |

---

## Round 2 — send-back from `qc.md` round 1 (F1, F2, F3, F4, F5, F6, F7)

Decisions (`.codeo/198/plan.md` Q8-Q11, all the recommended option):

- **Open run (Q8).** A run file is open while it holds a `### Q` heading and its `## Outcome` is empty or still starts `_Pending`. Answers filled in do not close it; step 6 writing the outcome does. A run with no `### Q` (a cleanup run, or a triage run that found nothing) is never open.
- **Any day (Q9).** `run-file` resumes the caller's newest open run whatever its date (date, then counter). The next free name for a new run is counted over today's files only.
- **Login (Q10).** `me()` refuses a login that is not `^[A-Za-z0-9-]+$`, before any name is built.
- **Small findings (Q11).** F3 (counter read in base 10) and F6 (stale wording) are fixed; F5 (an old draft whose slug holds a dot) is documented as a limit.
- **Footprint (F7).** `README.md` and `tests/cleanup.test.sh` join `files:`.

Global Constraints for this round: the names, the ledger rule, the archive rule and the lease set above are unchanged. `run-file`'s output format (`resume<TAB><path>` / `new<TAB><path>`) is unchanged, so the skills' calls stay as they are; only what makes a run "open" and which days count change. Documentation moved: `docs/dossier.md` (Intake), `docs/skills.md` (triage and cleanup entries), `skills/triage/SKILL.md`, `skills/cleanup/SKILL.md`, `changelog.d/198.md` where a bullet says "open run". `docs/handoff.md` moves no page. No shared environment is configured: no task needs one.

```mermaid
flowchart TD
    A[run-file triage] --> B[caller's run files, any day]
    B --> C{has a ### Q and Outcome empty or _Pending?}
    C -- yes --> D[resume the newest by date, then counter]
    C -- no --> E[new: next counter over today's files only]
```

### Task 10: `run-file` resumes an unfinished run, from any day

**Files:** `scripts/intake.sh`, `tests/intake.test.sh`

- [ ] Fix the fixtures first. `done_run` (a `### Q` answered, no `## Outcome`) now reads as open, so give it `## Outcome` and a result line (`Filed #4.`). `open_run` stays: an empty answer and no outcome.
- [ ] Failing cases beside `run_file_resumes_only_the_callers_open_run`: `run_file_resumes_an_answered_unfinished_run` (every `**Answer:**` filled, `## Outcome` `_Pending — written at the hand-off._`: `resume`, QC F1); `run_file_does_not_resume_a_finished_run` (the same file with a written outcome: `new`); `run_file_does_not_resume_a_run_with_no_questions` (a `## Log` only run, and a cleanup run file: `new`); `run_file_resumes_an_earlier_days_open_run` (`2026-11-28.alice.md` open, today 2026-11-29: `resume …2026-11-28.alice.md`, QC F2); `run_file_resumes_the_newest_open_run` (an open `2026-11-28.alice.md` and an open `2026-11-29.alice.md`: today's; an open run of yesterday and a finished one of today: yesterday's); `run_file_names_a_new_run_from_todays_files_only` (finished `2026-11-28.alice.2.md` and no file today: `new …2026-11-29.alice.md`); `run_file_reads_a_zero_padded_counter_in_base_10` (`<today>.alice.08.md` finished: `new …alice.9.md`, no octal error, QC F3). Existing cases stay and must still pass.
- [ ] Run `bash tests/run.sh intake` — expected: the new cases FAIL (answered run prints `new`; yesterday's run ignored; `.08` aborts).
- [ ] Implement in `scripts/intake.sh`: rewrite `run_is_open` to read the whole file on stdin and exit 0 only when it has a line `### Q…` and the `## Outcome` section (the lines up to the next `## ` heading or the end) has no non-blank line, or its first non-blank line starts `_Pending`. In `run_file`, collect the caller's run files of every date (`is_run_file_of "$name" "$who"` with no date), pick the open one with the greatest `<date>` then counter, and count the next free counter over today's names only; read every counter with `10#`. Update the header comment ("today" only for the counter) and the comment above `run_is_open`.
- [ ] **Proof:** `bash tests/run.sh intake` → `all cases passed`.

### Task 11: `me()` refuses a login that cannot name a file

**Files:** `scripts/intake.sh`, `tests/intake.test.sh`

- [ ] Failing cases: `me_refuses_a_login_with_a_dot` (a hosted web session with `CLAUDE_CODE_REMOTE=true`, `GH_STUB_USER=FAIL` and `CODEO_GITHUB_LOGIN=Bob.Smith`: `run-file triage` and `draft-dir fix-it` each exit 1 with one `codeo:` line naming the login and `CODEO_GITHUB_LOGIN`); `me_refuses_a_login_with_a_slash`; `me_accepts_a_hyphenated_login` (`Bob-Smith` named in the output). QC F4.
- [ ] Run `bash tests/run.sh intake` — expected: the dot and slash cases FAIL.
- [ ] Implement in `me()`: after `codeo_whoami`, `[[ $login =~ ^[A-Za-z0-9-]+$ ]]` or `die` with `intake: "<login>" cannot name a file: a login holds letters, digits and hyphens (set CODEO_GITHUB_LOGIN to your GitHub login)`. The comment above `guard_draft` already says logins hold no dot; keep it true.
- [ ] **Proof:** `bash tests/run.sh intake` → `all cases passed`.

### Task 12: the skills and pages say what `run-file` does

**Files:** `skills/triage/SKILL.md`, `skills/cleanup/SKILL.md`, `docs/dossier.md`, `docs/skills.md`, `changelog.d/198.md`, `tests/triage-skill.test.sh`, `tests/cleanup-skill.test.sh`

- [ ] Add guards (single-line needles, proven to hit the old text first, as in Task 5): triage step 0 says a run is open while it has a question and no written `## Outcome` and that an answered run resumes, from any day; triage lines 84 and 199 say `new-<slug>.<login>/`; cleanup step 0 says cleanup has no open run (`run-file cleanup` prints `new`) and drops "on `resume` step 3 appends"; `docs/skills.md`'s cleanup entry no longer says `resumes the caller's own open run`.
- [ ] Run `bash tests/run.sh triage-skill` and `bash tests/run.sh cleanup-skill` — expected: the new guards FAIL.
- [ ] Edit `skills/triage/SKILL.md` step 0 (the open-run definition, any day), lines 84 and 199 (`new-<slug>.<login>/`), and the run-file bullet. Edit `skills/cleanup/SKILL.md` step 0 and step 3 (every run is `new`; the record goes to the printed path). Edit `docs/dossier.md` Intake: `run-file` resumes the caller's newest open triage run, from any day (open: a question and no written outcome), and a cleanup run is always new; drop "still" from the old-draft sentence; the `archive.sh` refusal "names the path in the way" (the existing destination, or the untracked source); a draft whose slug holds a dot reads as owned by the text after its first dot, so `commit` refuses it for anyone else and the engineer renames it by hand (QC F5, a limit). Edit `docs/skills.md` (cleanup entry; triage entry says an unfinished run resumes). Edit `changelog.d/198.md`'s triage bullet to "resumes the caller's own unfinished run, from any day".
- [ ] **Proof:** `bash tests/run.sh triage-skill`, `bash tests/run.sh cleanup-skill`, `bash tests/run.sh skills-doc`, `bash tests/run.sh readme`, `bash tests/run.sh changelog` and `bash tests/run.sh inventory` → `all cases passed`. (Needs `skill:triage` and `skill:cleanup`.)

### Task 13: the whole suite

- [ ] **Proof:** `bash tests/run.sh` → every file `all cases passed`, exit 0. Then `bash scripts/dossier-check.sh .codeo/198` reports nothing new from this plan's files.

| Finding | Task |
|---|---|
| F1 an answered run starts a second run | 10 |
| F2 only today's run resumes | 10 |
| F3 octal counter | 10 |
| F4 login with a dot or slash | 11 |
| F5 dotted legacy draft slug | 12 (documented) |
| F6 stale wording | 12 |
| F7 footprint | the `### Footprint` below, both files added |
