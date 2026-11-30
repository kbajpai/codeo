# Claim per issue, and fail-closed shared-state checks and board moves Implementation Plan (#197)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `init`'s claim atomic per issue, make `inflight.sh`, `overlap.sh` and the tracking comment fail closed, and make board moves conditional on the status the caller saw.

**Architecture:** The claim push becomes one atomic push of the branch plus a create-only per-issue ref, `refs/heads/codeo-claim/<N>`, which points at an empty-tree commit whose message names the claimant and the branch (a heads ref, because a hosted web session's proxy refuses `refs/codeo/*`; the same family as `codeo-live/`). `inflight.sh` and `overlap.sh` exit 1 with one line when origin cannot be read. The tracker matches its comment by marker and author association, merges concurrent edits by re-reading before it writes, and `confirm` refuses on an unreadable comment. `board.sh set` gains `--from`, an optional list of statuses, and refuses with exit 4 when the gate project's card is in none of them.

**Tech Stack:** bash (4.3+ under `scripts/` and `tests/`; the tracker stays bash 3.2 and macOS portable, no `jq`), `git`, `gh`, `jq` in `scripts/`. Tests are `tests/*.test.sh`, run with `bash tests/run.sh <pattern>`.

**Spec:** [`.codeo/197/plan.md`](../../.codeo/197/plan.md) (Q1-Q10 and their answers) and issue #197 (`.codeo/197/issue.md`). Parent tracker: #194. No separate `$DOCS` reference doc: the choices are recorded under *Decisions* below.

## Global Constraints

- **Plain bash.** No committed file requires Python. `scripts/` and `tests/` may use `jq`; `.devcontainer/codeo-track.sh` and its `templates/containers/` copy may not, and must keep working on bash 3.2 (no `mapfile`, no associative arrays, no `${var,,}`).
- **Tests.** A test that runs real `git` sets `GIT_CONFIG_GLOBAL=/dev/null`, `GIT_CONFIG_NOSYSTEM=1` and `XDG_CONFIG_HOME=<scratch>`. No `producer | grep -q` in a test (`tests/pipefail-safe.test.sh`): write `grep -q X <(producer)` or `grep -q X <<<"$v"`. A test that bounds time uses a bound well above idle time.
- **Skill text.** A skill calls a script only as `bash "${CLAUDE_PLUGIN_ROOT}/scripts/<name>.sh"`. A changed `<!-- rule: <id> -->` rule needs its `docs/skills-inventory.md` bullet changed to match, then `bash tests/inventory.test.sh --update`, committing `tests/fixtures/skills-inventory.rules.sha256`. Several tests pin skill wording (`tests/init-skill.test.sh`, `close-skill.test.sh`, `triage-skill.test.sh`, `issue-skill.test.sh`, `overlap-stop.test.sh`, `closing-exits.test.sh`): when a task changes a pinned sentence, it changes the pin in the same task, test first.
- **Paired files.** `.devcontainer/codeo-track.sh`, `codeo-container.sh`, `codeo`, `.sbx/codeo-sandbox.sh` and `.codeo/overlays/{init,close}.md` each have a copy under `templates/containers/` that differs only by `@CODENAME@` placeholders. Change both in one task and say so in the commit.
- **Board moves never gate a step.** A failed or refused card move is reported with `#<N>` and the status to move it to by hand, and the step carries on. Exit 4 (the new refusal) is reported as `board: skipped — #<N> is <current>` and is not a failure line.
- **Out of scope** (issue): changing the branch naming scheme, a separate status service, locking the project board. The check in `--from` and the write stay two calls on an unlocked board; the plan says so in the docs rather than claiming atomicity.
- **Invariants:** no invariants document is configured (`.invariants` is absent), so there is no invariants check.
- **Documentation:** this change moves `docs/handoff.md` (claim, board, who-else-is-in-flight bullets), `docs/home-checkout.md` and `.devcontainer/README.md` (tracking comment), `README.md` (init walk-through and the card troubleshooting entry), `docs/skills.md` and `docs/skills-inventory.md`; Task 12 owns them. The changelog fragment is `changelog.d/197.md`, never `CHANGELOG.md`.
- **Order.** Tasks are ordered board, then fail-closed checks and tracker, then claim, then docs (Q10). Every task is provable by `bash tests/run.sh` in this checkout; the project has no shared environment, so no task carries a lease marker and none runs on the engineer's host.

## Decisions

| Question | Decision | Rejected |
|---|---|---|
| Where the claim lives (Q1) | `refs/heads/codeo-claim/<N>`, pushed atomically with the branch | `refs/codeo/claim/<N>` (a web session cannot push it); both namespaces |
| Claim lifetime (Q2) | Kept through a stash; released at close after the merge, at abandon, and by leftover cleanup; `--resume` creates it for older branches | never auto-release |
| Failed fetch (Q3) | `inflight.sh` exits 1 in every human, `--tsv` and `--branches` mode; `overlap.sh` passes it through; `init` stops; `triage` reports it and skips in-flight classification | `--offline` flag; `triage` stopping |
| Tracker identity (Q4) | marker starts the body and `author_association` is `OWNER`, `MEMBER` or `COLLABORATOR`; the oldest match wins | oldest-author rule; issue-author/assignee rule |
| Concurrent adds (Q5) | re-read before the write, re-merge and retry (5 tries) | one comment per row; a git-ref lock |
| Tracker failures (Q6) | `add`/`mark` stay exit 3 and never block, but every caller reports the `track:` line; `confirm` refuses an unreadable comment, `--yes` included | blocking creation; `--yes` overriding |
| `--from` (Q7) | optional list, gate-project status, exit 4, `none` and `unset` allowed; `close`'s Done stays unconditional | conditional Done |
| Triage re-check (Q8) | `--from` the status it classified with, plus `inflight.sh --tsv` and the assignee, right before the move | `--from` alone |
| `unavailable` in a web session (Q9) | `init` stops until the engineer says in so many words the card is Ready; recorded under `## Notes` | continue with a louder row; refuse |
| Shape (Q10) | one plan, one pull request | follow-up issues |

**My calls, not asked:** the claim commit is deterministic (author, committer and dates taken from the branch tip) so re-running the same claim from the same worktree is still exit 0; the claim commit's tree is empty, so no scan for dossiers (`inflight.sh`, `cleanup.sh`) sees it as a workflow; the atomic push through a hosted-session proxy cannot be tested here, so `init` fails closed on any push failure with git's own message and never falls back to an unguarded claim.

```mermaid
sequenceDiagram
    participant A as init (engineer A)
    participant B as init (engineer B, after a retitle)
    participant O as origin
    A->>O: push --atomic feat/7-old + codeo-claim/7 (both create-only)
    O-->>A: both created
    B->>O: push --atomic feat/7-new + codeo-claim/7 (both create-only)
    O-->>B: rejected, nothing written (claim exists)
    B->>O: fetch codeo-claim/7
    B-->>B: "claim: #7 is already claimed by A on feat/7-old"
```

```mermaid
flowchart LR
    init[init: atomic claim] --> held[(codeo-claim/N on origin)]
    held -- stash --> held
    held -- resume of an older branch --> held
    held -- close after merge --> rel[claim.sh --release]
    held -- abandon --> rel
    rel -- web session cannot delete --> left[cleanup prints the delete command]
```

## File Structure

| File | Change |
|---|---|
| `scripts/board.sh` | `set <N> <status> [--from <s>[,<s>...]]`, exit 4 |
| `scripts/inflight.sh`, `scripts/overlap.sh` | exit 1 with one line when origin cannot be read |
| `scripts/claim.sh` | atomic claim with `codeo-claim/<N>`; `--claimed`, `--release`; `--resume` ensures the claim |
| `scripts/cleanup.sh` | leftover command also names `codeo-claim/<N>` |
| `.devcontainer/codeo-track.sh`, `templates/containers/.devcontainer/codeo-track.sh` | match, merge, `confirm` |
| `.devcontainer/codeo-container.sh`, `.devcontainer/codeo`, `.sbx/codeo-sandbox.sh` and their templates | report a failed record |
| `.codeo/overlays/init.md`, `close.md` and their templates | report a failed record |
| `skills/init/SKILL.md`, `skills/close/SKILL.md`, `skills/triage/SKILL.md` | board `--from`, fail-closed reads, claim wiring, `unavailable` |
| `tests/board.test.sh`, `inflight.test.sh`, `overlap.test.sh`, `claim.test.sh`, `track.test.sh`, `cleanup.test.sh`, `script-help.test.sh`, `init-overlay.test.sh`, `init-skill.test.sh`, `close-skill.test.sh`, `triage-skill.test.sh`, `tests/fixtures/skills-inventory.rules.sha256` | cases for every acceptance criterion; pins updated |
| `docs/handoff.md`, `docs/skills.md`, `docs/skills-inventory.md`, `docs/home-checkout.md`, `.devcontainer/README.md`, `README.md`, `changelog.d/197.md` | documentation (Task 12) |

### Footprint

```
files:      scripts/board.sh, scripts/inflight.sh, scripts/overlap.sh, scripts/claim.sh, scripts/cleanup.sh, .devcontainer/codeo-track.sh, .devcontainer/codeo-container.sh, .devcontainer/codeo, .devcontainer/README.md, .sbx/codeo-sandbox.sh, templates/containers/**, .codeo/overlays/init.md, .codeo/overlays/close.md, skills/init/**, skills/close/**, skills/triage/**, tests/board.test.sh, tests/inflight.test.sh, tests/overlap.test.sh, tests/claim.test.sh, tests/track.test.sh, tests/cleanup.test.sh, tests/script-help.test.sh, tests/init-overlay.test.sh, tests/init-skill.test.sh, tests/close-skill.test.sh, tests/triage-skill.test.sh, tests/fixtures/skills-inventory.rules.sha256, docs/handoff.md, docs/skills.md, docs/skills-inventory.md, docs/home-checkout.md, README.md, changelog.d/**
wiki:       none
exclusive:  skill:init, skill:close, skill:triage
sequenced:  none
```

## Review Focus

- A hosted-session proxy refuses the two-ref atomic push: `init` must stop with git's message and leave neither ref (Task 9 pins that a rejected atomic push writes neither).
- A branch pushed before this change has no claim ref: `--resume` creates it, and is refused when the ref names a different branch (Task 10).
- `--from` with a card on no board at all (`none`), on a board with no Status (`unset`), and with a status name containing a space (`In progress`) (Task 1).
- A claim, release or tracker call when origin or GitHub is unreachable or the comment list is empty: each ends with one line and a defined exit, never a silent success (Tasks 3, 5, 7, 10).
- A foreign comment that merely quotes the marker, and two first creations racing (Task 5).

---

### Task 1: `board.sh set --from`

**Files:**
- Modify: `scripts/board.sh` (usage line, argument parsing before line 115, a check after `rows=$(lookup "$n")`, header comment)
- Test: `tests/board.test.sh`

**Interfaces:**
- Produces: `board.sh set <N> <status> [--from <s>[,<s>...]]`. Each `<s>` is an option name, a logical key (`ready`, `backlog`, `inProgress`, `inReview`, `done`, resolved as `<status>` is), or `none` (the issue is not on the gate project) or `unset` (on it with no Status). The comparison is with the gate project's card only. On a mismatch: exit 4, nothing written on any project, one stderr line `board.sh: #<N> is <current>, not <s1, s2> — nothing moved`. Exit 3 (no board) and the web-session exit 1 are unchanged; `status` rejects `--from` as a usage error.

- [ ] **Step 1: Write the failing cases in `tests/board.test.sh`**, in the file's stub-`gh` style, with the gate project's row set through `GH_STUB_ROWS`:
  - `from_mismatch`: card `In progress`; `set 7 ready --from backlog` gives rc 4, `$err` contains `#7 is In progress, not Backlog`, and `$GH_STUB_LOG` has no `item-edit`.
  - `from_match`: card `Backlog`; `set 7 ready --from backlog` gives rc 0 and an `item-edit` line.
  - `from_list_and_keys`: card `In review`; `--from inProgress,inReview` writes; `--from "Ready,Backlog"` is refused.
  - `from_none_unset`: an issue on no project with `--from none` writes; a card with empty Status with `--from unset` writes and with `--from backlog` is refused showing `unset`.
  - `from_usage`: `set 7 ready --from` (no value), `set 7 ready extra`, and `status 7 --from x` all print usage, rc 1.
  - `from_web`: with `CLAUDE_CODE_REMOTE=true`, `set 7 ready --from backlog` keeps the `unavailable in a web session` line and rc 1.
- [ ] **Step 2: Run, expect failure**

Run: `bash tests/run.sh board`
Expected: FAIL (the `from_*` cases; `--from` is rejected as usage).

- [ ] **Step 3: Implement.** Strip `--from <list>` from `"$@"` before the `[[ $# -ge 2 ]]` check into `from_arg`; keep `set` at exactly three remaining arguments; resolve each list entry through the existing logical-key mapping (a helper beside `default_status`); the check runs for `set` after the issue lookup, reading the gate project's row exactly as `status` does (`none` / `unset` / name). Document the flag and exit 4 in the header comment, and the usage line.
- [ ] **Step 4: Run, expect pass**

Run: `bash tests/run.sh board`
Expected: `all cases passed`

- [ ] **Step 5: Commit** `feat(board): set --from refuses a move when the card is no longer where the caller saw it (#197)`.

**Proof of done:** `bash tests/run.sh board` → `all cases passed`.

### Task 2: Skills pass `--from` on every card move except Done

**Files:**
- Modify: `skills/init/SKILL.md` (resume step ~270-278 and step 9 ~341-352), `skills/close/SKILL.md` (In review ~313, send-back ~474, stash ~718, abandon ~761; Done ~523 stays as is), `skills/triage/SKILL.md` (~315-336), `docs/skills-inventory.md` only if a rule bullet's text changes
- Test: `tests/init-skill.test.sh`, `tests/close-skill.test.sh` (pins near 244, 256, 412-413), `tests/triage-skill.test.sh`

**Interfaces:**
- Consumes: Task 1's `--from` and exit 4.
- Produces (the exact calls the skills print):
  - `init`, fresh claim: `board.sh set <N> "$IN_PROGRESS" --from "$READY"`; `init`, resume: `--from "$READY,$BACKLOG,$IN_PROGRESS"`.
  - `close`: In review `--from "$IN_PROGRESS,$IN_REVIEW"`; send-back `--from "$IN_REVIEW,$IN_PROGRESS"`; stash `--from "$IN_PROGRESS,$IN_REVIEW,$READY"`; abandon `--from "$IN_PROGRESS,$IN_REVIEW,$BACKLOG"`; Done unchanged (the verified merge is the truth).
  - `triage`: every `set` passes `--from <status>` where `<status>` is what `board.sh status <N>` printed when the item was classified (`none` and `unset` included).
  - Exit 4 is read as `board: skipped — #<N> is <current>` (the stderr line), never as `board: failed`; the step carries on and the closing message says to check the card by hand.

- [ ] **Step 1: Change the pins first.** In each of the three skill tests, change the pinned `board.sh" set …` strings to the calls above and add one pin per skill that the text names exit 4 and `board: skipped`.
- [ ] **Step 2: Run, expect failure**

Run: `bash tests/run.sh skill`
Expected: FAIL in `init-skill`, `close-skill` and `triage-skill` (the text has no `--from`).

- [ ] **Step 3: Edit the three skills** to the calls above; `triage` gets one sentence under its *mark Ready* and *leave in backlog* items that the move passes `--from` the classified status and that a refusal means the card moved since the run file was written. Update any rule bullet in `docs/skills-inventory.md` whose text you changed, then `bash tests/inventory.test.sh --update`.
- [ ] **Step 4: Run, expect pass**

Run: `bash tests/run.sh skill && bash tests/run.sh inventory`
Expected: `all cases passed` twice.

- [ ] **Step 5: Commit** `feat(skills): every card move but Done is conditional on the status the skill saw (#197)`.

**Proof of done:** `bash tests/run.sh skill` → `all cases passed`.

### Task 3: `inflight.sh` and `overlap.sh` fail closed

**Files:**
- Modify: `scripts/inflight.sh` (the `git fetch` at line 86; header comment), `scripts/overlap.sh` (the process substitution at the end of the file, line 276; header comment)
- Test: `tests/inflight.test.sh`, `tests/overlap.test.sh`

**Interfaces:**
- Produces: when `git fetch -q --prune origin` fails, `inflight.sh` (default, `--tsv`, `--branches`; not `--live`, which has its own fetch) prints nothing on stdout and exactly one stderr line, `inflight: cannot read origin — <last line of git's message>`, and exits 1. `overlap.sh <N>` and `overlap.sh --outside` keep their contracts; when `inflight.sh --branches` exits non-zero, `overlap.sh <N>` prints one stderr line, `overlap: cannot list the workflows in flight — <that line without its "inflight: " prefix>`, nothing on stdout, and exits 1.

- [ ] **Step 1: Write the failing cases.** `tests/inflight.test.sh`: add a runner that keeps stderr; `fetch_fails` points the clone's `origin` at a path that does not exist and asserts rc 1, empty stdout and one stderr line starting `inflight: cannot read origin`, for the default, `--tsv` and `--branches` modes; `live_unchanged` asserts `--live` still reports through `live.sh`. `tests/overlap.test.sh`: `inflight_unreadable` does the same for `overlap.sh 7` with one `overlap:` line and rc 1; a second case asserts a skew warning on `inflight`'s stderr is still not shown when the run succeeds.
- [ ] **Step 2: Run, expect failure**

Run: `bash tests/run.sh inflight; bash tests/run.sh overlap`
Expected: FAIL in the new cases (today both exit 0 with a stale read).

- [ ] **Step 3: Implement.** In `inflight.sh` capture the fetch's stderr and, on failure, print the one line and `exit 1` before any output (keep the existing `2>/dev/null` behaviour for success). In `overlap.sh` replace `done < <(bash …inflight.sh --branches … 2>/dev/null || true)` with a captured `branches_out=$(… 2>"$errfile")` whose failure prints the one line and exits 1, then `done <<<"$branches_out"`. Update both header comments.
- [ ] **Step 4: Run, expect pass**

Run: `bash tests/run.sh inflight; bash tests/run.sh overlap`
Expected: `all cases passed` for both.

- [ ] **Step 5: Commit** `fix(inflight,overlap): an unreadable origin is an error, not "nothing in flight" (#197)`.

**Proof of done:** `bash tests/run.sh inflight && bash tests/run.sh overlap` → `all cases passed`.

### Task 4: Skills refuse on an unreadable origin; `unavailable` stops `init`

**Files:**
- Modify: `skills/init/SKILL.md` (step 3's `inflight.sh` paragraph ~96-110, step 6's `--branches` read ~172-181, rule `init-06` ~139-153), `skills/triage/SKILL.md` (the `inflight.sh` read ~127-130), `docs/skills-inventory.md` (`init-06` and any bullet whose wording changes)
- Test: `tests/init-skill.test.sh`, `tests/triage-skill.test.sh`

**Interfaces:**
- Consumes: Task 3's exit 1 and its one line.
- Produces: `init` prints that one line and stops when `inflight.sh` (step 3) or `inflight.sh --branches` (step 6) exits non-zero — "nothing can be said about who has the issue". `triage` reports it once under the run's `## Notes`, skips its in-flight classification and carries on. `init-06`: a board `status` of `unavailable` stops `init`, which asks the engineer whether the card is Ready; it continues only on the engineer's words in so many words, recorded under `## Notes` as `- <date> — board unavailable: engineer confirmed the card is Ready: "<words>"`, and `## Outcome`'s Board row reads `unavailable — Ready confirmed by the engineer`.

- [ ] **Step 1: Change the pins first:** `init-skill.test.sh` expects the stop sentence for both reads and the new `init-06` wording (the sentence `A script failure … stops the skill too` stays; the `unavailable` exception text is replaced), `triage-skill.test.sh` expects the report-and-skip sentence.
- [ ] **Step 2: Run, expect failure**

Run: `bash tests/run.sh skill`
Expected: FAIL in `init-skill` and `triage-skill`.

- [ ] **Step 3: Edit the skills and the inventory bullet** (`init-06` keeps its id and marker); `bash tests/inventory.test.sh --update`.
- [ ] **Step 4: Run, expect pass**

Run: `bash tests/run.sh skill && bash tests/run.sh inventory`
Expected: `all cases passed` twice.

- [ ] **Step 5: Commit** `fix(skills): init stops on an unreadable origin or an unverified Ready; triage reports it (#197)`.

**Proof of done:** `bash tests/run.sh skill` → `all cases passed`.

### Task 5: The tracker finds its own comment, and two first creations become one

**Files:**
- Modify: `.devcontainer/codeo-track.sh` (`find_comment` ~line 145, `save` ~221) and `templates/containers/.devcontainer/codeo-track.sh` (same edit)
- Test: `tests/track.test.sh`

**Interfaces:**
- Produces: `find_comment` selects comments whose body starts with `$marker` and whose `author_association` is `OWNER`, `MEMBER` or `COLLABORATOR`, oldest first, and takes the first. After a `POST` that created a comment, `save` looks the list up again; when the oldest matching id is not the one it created, it merges its rows into that comment (as the `PATCH` path does) and deletes its own with `gh api -X DELETE repos/<slug>/issues/comments/<id>`; a failure there is `fail_record`'s exit 3.

- [ ] **Step 1: Extend the stub `gh` and write the failing cases.** The stub's per-issue list rows become `<id> <association>`; it honours the association and `startswith` conditions itself (the stub does no jq) and also fails the case when the `--jq` program text lacks `author_association` or `startswith`; it supports `-X DELETE`. Cases: `foreign_marker_ignored` (a `CONTRIBUTOR` comment quoting the marker, no real tracker: `add` creates a new comment rather than editing it); `marker_not_at_start_ignored`; `oldest_wins` (two valid comments: the older is edited); `create_race_merges` (after the stub's `POST`, a second valid older comment appears: the final older comment holds both rows and the stub's `calls` log shows a `DELETE` of the newer).
- [ ] **Step 2: Run, expect failure**

Run: `bash tests/run.sh track`
Expected: FAIL in the four new cases.

- [ ] **Step 3: Implement in both copies** (bash 3.2: no `mapfile`; write the id/association filter into the `--jq` expression, e.g. `select((.body|startswith("<marker>")) and (.author_association=="OWNER" or … ))`).
- [ ] **Step 4: Run, expect pass**

Run: `bash tests/run.sh track`
Expected: `all cases passed`

- [ ] **Step 5: Commit** `fix(track): the tracker comment is matched by marker and author association, and a creation race converges (#197)`.

**Proof of done:** `bash tests/run.sh track` → `all cases passed`.

### Task 6: Concurrent tracker edits both survive

**Files:**
- Modify: `.devcontainer/codeo-track.sh` (`cmd_add`, `cmd_mark`, `save`) and its template copy
- Test: `tests/track.test.sh`

**Interfaces:**
- Produces: `add` and `mark` run an attempt loop of at most 5: `load` (remembering the body it read), apply the change to `rows`, then re-read the body immediately before the `PATCH`; when it differs from the body loaded, start the attempt again from the fresh body; after 5 differing attempts `fail_record "tracking comment <id> on #<n> kept changing; not recorded; <hint>"` (exit 3). Behaviour with no race is unchanged.

- [ ] **Step 1: Write the failing cases.** The stub gets a `race` file: before it serves the comment body for the second time it appends the row in that file to the body and deletes `race`. `simultaneous_adds`: `add 7 container a` with a race row for container `b` ends with both rows in the final body. `simultaneous_mark_and_add`. `race_exhausted`: the stub races on every re-read; rc 3 with the `kept changing` line, and the comment still holds the other writer's rows.
- [ ] **Step 2: Run, expect failure**

Run: `bash tests/run.sh track`
Expected: FAIL in the three new cases (the second writer's row is lost today).

- [ ] **Step 3: Implement in both copies**, keeping `load`/`save` names so the callers and `confirm` are untouched.
- [ ] **Step 4: Run, expect pass**

Run: `bash tests/run.sh track`
Expected: `all cases passed`

- [ ] **Step 5: Commit** `fix(track): re-read before writing, so simultaneous adds both survive (#197)`.

**Proof of done:** `bash tests/run.sh track` → `all cases passed`.

### Task 7: `confirm` refuses an unreadable comment

**Files:**
- Modify: `.devcontainer/codeo-track.sh` (`cmd_confirm`, and the `EXIT STATUS` and `DESCRIPTION` help text) and its template copy
- Test: `tests/track.test.sh`, `tests/script-help.test.sh` (only if it pins the exit-status text)

**Interfaces:**
- Produces: when `confirm` cannot read the tracking comment (no `gh`, a failed list, a failed body read, an unrecognisable table) it prints `track: could not read the tracking comment for #<n>; not going on` and returns 1, whatever `--yes` and `--local` say. A readable comment is unchanged. The existing exit-status block says so.

- [ ] **Step 1: Write the failing cases:** `confirm_unreadable` (stub `failread`) with and without `--yes` and with `--local` gives rc 1 and the line; the existing cases that asserted the old `could not read … carries on` behaviour (around lines 205, 253, 259 of the file) are rewritten to the new line and rc.
- [ ] **Step 2: Run, expect failure**

Run: `bash tests/run.sh track`
Expected: FAIL.

- [ ] **Step 3: Implement in both copies** and extend the `EXIT STATUS` text.
- [ ] **Step 4: Run, expect pass**

Run: `bash tests/run.sh track; bash tests/run.sh script-help`
Expected: `all cases passed` for both.

- [ ] **Step 5: Commit** `fix(track): confirm refuses when the tracking comment cannot be read (#197)`.

**Proof of done:** `bash tests/run.sh track && bash tests/run.sh script-help` → `all cases passed`.

### Task 8: Callers report a failed record

**Files:**
- Modify: `.codeo/overlays/init.md` (line 12), `.codeo/overlays/close.md` (line 27), `.devcontainer/codeo-container.sh` (`track()` ~124), `.devcontainer/codeo` (`track_mark` ~1058), `.sbx/codeo-sandbox.sh` (`track()` ~38), and the five `templates/containers/` copies
- Test: `tests/init-overlay.test.sh` (line 22) and the test file that already stubs the tracker for each wrapper (find them with `grep -ln codeo-track tests/*.test.sh`)

**Interfaces:**
- Produces: each wrapper keeps `|| true` semantics (a failed record never fails a creation or a removal) but, when the tracker exits non-zero, prints one stderr line `note: the tracking comment was not updated (track <subcommand> exited <rc>); see the track: line above`. The overlay text no longer says "carry on whatever its exit status" without more: it says to relay any `track:` line in the closing message as `Tracking: not recorded — <line>; add the row by hand`, then carry on.

- [ ] **Step 1: Write the failing assertions:** `init-overlay.test.sh` pins the new sentence in both overlay copies; each wrapper's test makes its tracker stub exit 3 and asserts the note on stderr and an unchanged exit status of the creation.
- [ ] **Step 2: Run, expect failure**

Run: `bash tests/run.sh overlay; bash tests/run.sh container; bash tests/run.sh sandbox; bash tests/run.sh codeo-command`
Expected: FAIL in the new assertions.

- [ ] **Step 3: Implement** in the originals and their templates (placeholders untouched).
- [ ] **Step 4: Run, expect pass**

Run: `bash tests/run.sh overlay; bash tests/run.sh container; bash tests/run.sh sandbox; bash tests/run.sh codeo-command; bash tests/run.sh devcontainer`
Expected: `all cases passed` for each.

- [ ] **Step 5: Commit** `fix(track): a failed tracking-comment record is reported by every caller (#197)`.

**Proof of done:** the Step 4 commands each end `all cases passed`.

### Task 9: `claim.sh` claims the issue, not just the branch

**Files:**
- Modify: `scripts/claim.sh` (fresh-claim path ~285-318; header comment; new `--claimed` mode)
- Test: `tests/claim.test.sh`

**Interfaces:**
- Produces:
  - `claim.sh <issue> <branch> <worktree> [<login>]` pushes `--atomic` with `--force-with-lease=refs/heads/<branch>:` and `--force-with-lease=refs/heads/codeo-claim/<issue>:`, the second refspec `<claim-commit>:refs/heads/codeo-claim/<issue>`. The claim commit has the empty tree, author and committer `codeo-claim <codeo-claim@invalid>`, both dates the branch tip's committer date (so the same inputs give the same commit), and the message `codeo-claim #<N>` + blank line + `Issue: <N>`, `Branch: <branch>`, `Claimant: <login or unknown>`. Success prints `claim: #<N> claimed <branch>`, exit 0.
  - Refusal is exit 2 and writes neither ref. When origin has `codeo-claim/<N>`, one stderr line: `claim: #<N> is already claimed by <claimant> on <branch>, since <YYYY-MM-DD>; resume it there, or delete <branch> and codeo-claim/<N> on origin to start over`. When there is no claim ref but the branch exists, the existing "already exists on origin" line is kept. A non-rejection push failure is exit 1 with git's stderr.
  - `claim.sh --claimed <issue> <repo>` (the caller has fetched): reads `origin/codeo-claim/<issue>` in `<repo>`; exit 0 prints `claim: #<N> is claimed by <claimant> on <branch> since <date>`; exit 3 prints `claim: #<N> has no claim`; exit 1 when the ref's message does not parse.

- [ ] **Step 1: Write the failing cases** in the file's `case_desc` style, with real git and a scratch `origin`: `claim_creates_both_refs` (both heads exist; the claim ref's tree is empty and its message names branch and claimant); `retitle_second_refused` (two worktrees, same issue, branch names `feat/7-old` and `feat/7-new`; the second is exit 2, stderr names `feat/7-old` and the claimant, `feat/7-new` is not on origin, the claim ref is unchanged); `concurrent_one_wins` (two claims started with `&` and `wait`, repeated 5 times with fresh origins: exactly one exit 0 each time); `rerun_identical_is_zero` (the existing re-run case still passes with the claim ref present); `claimed_reads` (`--claimed` exits 0, 3 and 1 as above).
- [ ] **Step 2: Run, expect failure**

Run: `bash tests/run.sh claim`
Expected: FAIL in the new cases.

- [ ] **Step 3: Implement.** Build the commit with `git commit-tree`, the empty tree from `git hash-object -t tree /dev/null`, identity and dates passed per command (no git config read, as `live.sh` does).
- [ ] **Step 4: Run, expect pass**

Run: `bash tests/run.sh claim`
Expected: `all cases passed`

- [ ] **Step 5: Commit** `feat(claim): a per-issue claim ref, pushed atomically with the branch (#197)`.

**Proof of done:** `bash tests/run.sh claim` → `all cases passed`.

### Task 10: `--resume` ensures the claim; `--release` removes it

**Files:**
- Modify: `scripts/claim.sh` (`--resume` mode ~272-314, a new `--release` mode, header comment)
- Test: `tests/claim.test.sh`

**Interfaces:**
- Produces:
  - `claim.sh --resume <issue> <branch> <worktree> <seen-sha> [<login>]`: before pushing, `git ls-remote --heads origin refs/heads/codeo-claim/<issue>`. Absent: one atomic push of the branch (lease `<seen-sha>`) and the claim ref (create-only), same commit rules as Task 9. Present and naming this branch: the push the mode does today. Present and naming another branch: exit 2 and nothing pushed, with Task 9's `already claimed` line. `ls-remote` failing: exit 1 with git's message.
  - `claim.sh --release <issue> <repo>`: absent claim ref: exit 0, `claim: #<N> has no claim`. Present: `git push -q --no-verify origin --delete refs/heads/codeo-claim/<N>`, exit 0, `claim: #<N> released`. With `CLAUDE_CODE_REMOTE=true` it deletes nothing, prints `claim: a hosted session cannot delete branches — delete codeo-claim/<N> on origin by hand` and exits 0. A failed delete is exit 1 with git's message.

- [ ] **Step 1: Write the failing cases:** `resume_creates_missing_claim`; `resume_claim_names_other_branch_refused` (exit 2, origin's branch tip unchanged); `resume_with_matching_claim`; `resume_race_still_one_winner` (the existing simultaneous-resume cases keep passing with claim refs); `release_deletes`, `release_absent_ok`, `release_web_prints_command` (`CLAUDE_CODE_REMOTE=true`), `release_unreachable_exit_1`.
- [ ] **Step 2: Run, expect failure**

Run: `bash tests/run.sh claim`
Expected: FAIL in the new cases.

- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run, expect pass**

Run: `bash tests/run.sh claim`
Expected: `all cases passed`

- [ ] **Step 5: Commit** `feat(claim): --resume creates a missing claim, --release deletes it (#197)`.

**Proof of done:** `bash tests/run.sh claim` → `all cases passed`.

### Task 11: Wire the claim into `init`, `close`, `cleanup` and `triage`

**Files:**
- Modify: `skills/init/SKILL.md` (step 3's assignee read, step 6 derive/claim, step 9's claim call ~329-352), `skills/close/SKILL.md` (step 16's command ~578-590, the abandon lock release ~765, step 17's leftover paragraph ~609-625), `skills/triage/SKILL.md` (~196: the branch families that are not workflows), `scripts/cleanup.sh` (the leftover function ~188-196), `docs/skills-inventory.md` for any changed rule bullet
- Test: `tests/init-skill.test.sh`, `tests/close-skill.test.sh`, `tests/triage-skill.test.sh`, `tests/cleanup.test.sh`, `tests/inflight.test.sh`

**Interfaces:**
- Consumes: Tasks 9-10.
- Produces:
  - `init`, no row for the issue: before deriving a name run `git fetch origin '+refs/heads/codeo-claim/<N>:refs/remotes/origin/codeo-claim/<N>'` (absent is fine) and `claim.sh --claimed <N> .`; exit 0 stops the skill quoting its line (the issue has a claim whatever its title is now); exit 3 goes on; exit 1 stops.
  - `init` re-reads the assignees (`github.sh issue view <N>`) immediately before the claim push, stops on any other login, and passes the login: `claim.sh <N> <branch> <scratch> <login>`; resume: `claim.sh --resume <N> <branch> <scratch> "$seen" <login>`. Exit 2 names the claimant from the script's line (as today). A push failure is exit 1: report git's message and stop, never claim without the ref.
  - `close` step 16's one command becomes `live.sh clear; live.sh sweep; claim.sh --release <N> .; rm -f .codeo/active` on the merge path and the abandon release; a stash does not release. Step 17's leftover paragraph also names `codeo-claim/<N>` when `--release` printed the hosted-session line.
  - `cleanup.sh`'s leftover line for an issue names every `codeo-live/<N>/*` and `codeo-claim/<N>` branch still on origin, one `git push origin --delete <branch>` each, exact names only.
  - `triage` does not treat a `codeo-claim/<N>` branch as a parked workflow; `inflight.sh` does not list it (its commit has an empty tree, so it carries no dossier).

- [ ] **Step 1: Write the failing tests first:** pins for the new `init`, `close` and `triage` sentences; in `cleanup.test.sh` a case with a finished issue whose origin still has `codeo-claim/<N>` prints its delete command (and a malformed name prints none); in `inflight.test.sh` a case with a `codeo-claim/7` ref on origin shows no workflow in the default, `--tsv` and `--branches` outputs.
- [ ] **Step 2: Run, expect failure**

Run: `bash tests/run.sh skill; bash tests/run.sh cleanup; bash tests/run.sh inflight`
Expected: FAIL in the new cases.

- [ ] **Step 3: Edit the three skills and `cleanup.sh`**; update inventory bullets for changed rules and run `bash tests/inventory.test.sh --update`.
- [ ] **Step 4: Run, expect pass**

Run: `bash tests/run.sh skill; bash tests/run.sh cleanup; bash tests/run.sh inflight; bash tests/run.sh inventory`
Expected: `all cases passed` for each.

- [ ] **Step 5: Commit** `feat(init,close): claim per issue — checked before a name is derived, released at close (#197)`.

**Proof of done:** the Step 4 commands each end `all cases passed`.

### Task 12: Documentation and changelog

**Files:**
- Modify: `docs/handoff.md`, `docs/skills.md`, `docs/home-checkout.md`, `.devcontainer/README.md`, `README.md`, `docs/skills-inventory.md` (non-rule text only; rule bullets were done with their tasks)
- Create: `changelog.d/197.md`
- Test: `tests/readme.test.sh`, `tests/skills-doc.test.sh`, `tests/inventory.test.sh`, `tests/changelog.test.sh`

**Interfaces:**
- Produces, per page:
  - `docs/handoff.md`, *Parallel workflows → The claim* (line ~175): the claim is the atomic push of the branch and `codeo-claim/<N>`; a refused claim names the branch and owner; the assignee is re-read before and set after (GitHub cannot add it atomically); the Mermaid sequence above; the claim's lifetime (kept through a stash, released at close after the merge and at abandon, by cleanup for a hosted close). *The board* (~184-208): `set --from`, exit 4, which moves carry it, that Done does not, that the check and the write are two calls on an unlocked board, and that `unavailable` in a web session stops `init` until the engineer confirms. *Who else is in flight* (~216): an unreadable origin is an error for `inflight.sh` and `overlap.sh`.
  - `docs/home-checkout.md` *The tracking comment* (~114-143) and `.devcontainer/README.md` *The tracking comment* (~401-409): matched by marker at the start of the body and author association; the oldest wins; edits re-read and retry, so simultaneous adds both survive; `confirm` refuses an unreadable comment; a failed record is reported by the caller. Remove the sentence that admits two first creations can leave two.
  - `README.md` *2. /codeo:init* (~350-357) and *A card that is not Ready* (~574-578): the claim ref, and `unavailable`. `docs/skills.md` *init*, *close*, *triage* "Reads and writes": the claim ref, `--from`, the fail-closed reads.
  - `changelog.d/197.md`: headers `Shared state: new branch family codeo-claim/<N> on origin; claims by older codeo versions have none and are given one on resume`, `Safe to bump mid-workflow: no — a workflow claimed before the bump has no claim ref until it is resumed`, then bullets for the three groups ending `(#197).`

- [ ] **Step 1: Write the failing check** — none to write: `tests/readme.test.sh` already fails on a stale path or anchor. Run it first to see the baseline.

Run: `bash tests/run.sh readme; bash tests/run.sh skills-doc; bash tests/run.sh changelog`
Expected: `all cases passed` (baseline).

- [ ] **Step 2: Edit the pages** as listed; any new `scripts/`, `docs/` path you backtick must exist.
- [ ] **Step 3: Write `changelog.d/197.md`** in the form `CONTRIBUTING.md → Changelog entries` gives.
- [ ] **Step 4: Run, expect pass**

Run: `bash tests/run.sh readme; bash tests/run.sh skills-doc; bash tests/run.sh changelog; bash tests/run.sh inventory`
Expected: `all cases passed` for each.

- [ ] **Step 5: Run the whole suite and the dossier check**

Run: `bash tests/run.sh`
Expected: `all cases passed`

- [ ] **Step 6: Commit** `docs: claim per issue, fail-closed checks and conditional board moves (#197)`.

**Proof of done:** `bash tests/run.sh` → `all cases passed`.

## Self-review

- **Acceptance criteria → proof.** Retitle refused, one of two concurrent `init`s succeeds, `--resume` works: Tasks 9-10 (`retitle_second_refused`, `concurrent_one_wins`, `resume_*`). Remote unreachable → overlap and start refuse with one line: Tasks 3-4. Simultaneous tracker adds survive; a foreign marker is ignored: Tasks 5-6. `--from` refusal shows the current status; triage does not move a started card: Tasks 1-2. Tests cover each: each task's first step.
- **Types and names.** `codeo-claim/<N>`, `claim.sh --claimed|--release`, `board.sh --from`, exit 4 and the stderr lines are spelled identically in the tasks that produce and consume them.
- **Proportion.** Twelve tasks for three groups of behaviour across seven scripts, three skills and the docs; the plan names signatures, exits, lines and test names and leaves bodies to the implementer.
