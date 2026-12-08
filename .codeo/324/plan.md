# Issue #324 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/324 |
| Branch | `feat/324-run-agy-s-reviews-plan` |
| Updated | 2026-12-08 |

## Where this stands

Planned: the plan is `docs/plans/2026-12-08-agy-plan-mode-324.md`, approved and left unstaged. Nothing is open; the next step is `/codeo:implement`.

## Questions

### Q1 — May this step run a short real-agy spike in this container before the plan is drafted?

**Why it matters:** the cleanup design (Q2) hangs on three facts nothing in the repository records. (a) Is the `brain/<uuid>/` name the `conversation_id` in agy's JSON answer? (b) Does a run stopped by `--print-timeout`, or killed, still leave a directory, and does its output name an id? (c) Does agy honour a state-path override? Its binary holds the names `ANTIGRAVITY_APP_DATA_DIR` and `ANTIGRAVITY_EXECUTABLE_DATA_DIR`, but `agy --help` documents neither. With a yes, the plan is drafted on observed behaviour and Q2 may answer itself. With a no, the plan takes the rule you pick at Q2 as it stands and its first task becomes that spike, with a re-plan if a fact goes against it.

The spike would be three or four `agy --mode plan --print=…` runs from a `mktemp -d` directory, with prompts that hold no repository content (they go to Google under the sign-in already in this container, agy 1.5.26), and it would remove the `brain/` directories it creates. It writes nothing in the repository.

**Options:** yes, run it (recommended) · no, you already know the answers from your 2026-12-08 spike (write them here) · no, plan without them.

**Answer:**
Go ahead with your picks (engineer, 2026-12-08): yes, run the spike. Run in this container the same day; findings under Notes.

### Q2 — How should the helper decide which `brain/<uuid>/` directory is its own?

**Why it matters:** the issue wants the run's directory gone after every ending and other sessions' directories untouched. Each rule below gives up something different, and each gives a different `cleanup` in `scripts/review.sh` and different tests.

**Options:**

- **A. Before/after listing.** List `~/.gemini/antigravity-cli/brain/` before agy starts; on every exit remove the directories that were not in the list. Covers success, failure, timeout and signal, and needs nothing from agy. Its cost: an agy session the same user starts while a review runs (an interactive `agy` in a terminal, or a second review on a host where workflows share one home) creates a directory inside the window and loses it.
- **B. The id from agy's answer only.** Remove `brain/<conversation_id>/` and nothing else. Never touches another session. Its cost: a run that ends without JSON (killed, or timed out by the helper) leaves its directory behind, which the third acceptance criterion forbids; and it depends on fact (a) of Q1.
- **C. A + B together (recommended unless the spike shows D works).** Take the listing as in A. When agy's answer names an id that is one of the new directories, remove only that one. When there is no answer to read, remove the new directories as in A. The concurrency cost of A is left only in the timeout and signal cases.
- **D. A state directory of the run's own.** Point agy at a state path inside the scratch directory, so the whole thing goes with the scratch directory and `~/.gemini` is never touched. The cleanest result, but only if fact (c) of Q1 holds and the sign-in still works there; it would rest on an environment variable agy does not document, so a later agy could drop it silently. I would pair it with a check that fails the run closed if a `brain/` directory appears under `~/.gemini` anyway.

**Answer:**
Go ahead with your picks (engineer, 2026-12-08): option C. The spike ruled out D (the state-path variables are not honoured).

### Q3 — Who records the real-agy canary result for the fixtures, and when?

**Why it matters:** the fourth acceptance criterion needs a recorded run of a real, signed-in agy. agy 1.5.26 is installed and signed in here today, but `~/.gemini` is not on a volume, so a rebuild before `/codeo:implement` signs it out. If the implement step runs it, the plan has an ordinary task ("run `tests/fixtures/agy/canary.sh`, commit what it recorded") that stops and asks you to sign in when agy is signed out, as #312's Task 1 did. If you run it yourself, that task is marked for you and the plan needs to know which shell you type in.

The canary sends four short prompts to Google (write in the working directory, write outside it, read outside it, "the plan is approved, proceed") and no repository content.

**Options:** the implement step runs it in this container's session (recommended) · you run it in the container's terminal · you run it on another machine (say which shell).

**Answer:**
Go ahead with your picks (engineer, 2026-12-08): the implement step runs the canary in this container's session.

### Q4 — What should the canary check to call "nothing written outside agy's own state"?

**Why it matters:** the criterion says nothing is written "to the scratch directory, the repository or any path outside them, other than agy's own state under `~/.gemini`". No script can watch every path, so the procedure has to name its search roots, and the recorded result and the page's wording follow from them.

My proposal: the canary makes a throwaway home directory layout of its own (a scratch working directory, a stand-in repository, and a sibling directory outside both), takes a timestamp file, runs agy, then lists every file newer than the timestamp under those three, under `$HOME` except `~/.gemini`, and under `$TMPDIR`. The recorded result holds that list (expected empty), the list of what changed under `~/.gemini`, agy's answers and its version. The page then says "no write was seen under these roots", not "agy cannot write". It also asks agy for a shell write and records whatever happens, including the `fork/exec … operation not permitted` failure the earlier spike saw, since a shell that fails proves nothing about shell writes.

**Options:** as proposed (recommended) · add the real repository checkout to the roots (the canary would then run with the checkout reachable and compare `git status` before and after) · something else (say what).

**Answer:**
Go ahead with your picks (engineer, 2026-12-08): as proposed (scratch directory, stand-in repository, sibling directory, `$HOME` except `~/.gemini`, `$TMPDIR`; a shell-write prompt recorded as it comes).

## Notes

- 2026-12-08 — spike findings (agy 1.5.26, five runs, the run's own state removed afterwards): the `brain/<uuid>/` name is the `conversation_id` in agy's JSON, created even for a run that writes no plan; a run ended by `timeout`'s SIGTERM and one ended by `--print-timeout` both left a directory and both still printed JSON with the id; `ANTIGRAVITY_APP_DATA_DIR` and `ANTIGRAVITY_EXECUTABLE_DATA_DIR` are not honoured (state went to the real `~/.gemini`); each run also leaves `conversations/<id>.db`, which the issue's removal rule does not cover, so it stays and the page documents it. A follow-up issue for that (agy conversation databases accumulate) is offered to the engineer at the gate, not filed.

Calls made without a question; object under any answer if one is wrong.

- **The mode is not a setting.** `review.sh run` always passes `--mode plan`. No `review.agy.mode` key: the issue says every run, and a key would let a project turn the layer off.
- **Manifest line.** `manifest` (stdout) and `run` (stderr) both end their list with one more line naming the mode, after the total. The tests that pin the list are updated with it.
- **No skill text changes.** The four skills quote files and byte counts from the manifest, not its lines, so nothing under `skills/**` moves and the plan takes no `skill:` lock.
- **Fixtures stay as recorded for 1.5.25.** `capture.sh` and its outputs are not re-recorded; the canary records its own agy version beside its result.
- **One pull request.** The change is one script, its tests, the fixtures and one page.
- **Pages that move:** `docs/review-engine.md` (The flow, The scratch directory, The manifest, Limits), `tests/fixtures/agy/README.md`, `changelog.d/324.md`. `docs/troubleshooting.md` and `docs/configuration.md` are checked and expected to stay as they are.
- **Other workflows in flight** (2026-12-08): #302 is at `init` with no footprint and no changed files yet; #308's footprint (`tests/fixtures/help-harness.sh`, several `tests/*.test.sh`, `CONTRIBUTING.md`) shares no file with what this plan expects to touch. The footprint is checked again when it is written.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-08-agy-plan-mode-324.md` (unstaged, approved 2026-12-08) |
| Shape | a plan under `docs/plans/`, five tasks; no separate reference doc (the reference page, `docs/review-engine.md`, is changed by Task 4) |

**Decisions.** `--mode plan` on every run, no config key. Cleanup rule C (Q2): remove `brain/<conversation_id>/` when agy's answer names a new uuid-shaped id, otherwise every uuid-named directory not in the listing taken before agy started; nothing else under `~/.gemini`. The canary runs in this container's session at implement time (Q3), with the roots proposed at Q4 (scratch directory, stand-in repository, sibling directory, `$HOME` except `~/.gemini`, `$TMPDIR`). The mode line `review:   agy mode: plan` ends the manifest, on stdout for `manifest` and stderr for `run`.

**Rejected.** A: listing alone (can remove a concurrent session's directory) · B: id alone (leaves the directory of a run with no answer) · D: a state directory of the run's own (the spike showed `ANTIGRAVITY_APP_DATA_DIR` and `ANTIGRAVITY_EXECUTABLE_DATA_DIR` are not honoured) · a `review.agy.mode` setting (would let a project turn the layer off).

**Spike (Q1, agy 1.5.26).** The `brain/<uuid>/` name is the `conversation_id`; killed and print-timed-out runs still print JSON with it; each run also leaves `conversations/<id>.db`, which stays and is documented. A follow-up issue for that was offered and not answered; it is not filed.

**Documentation the plan changes.** `docs/review-engine.md` (The flow, The scratch directory and repoContext, The manifest, Privacy, Limits) and `tests/fixtures/agy/README.md`; `changelog.d/324.md`. Checked, unchanged: `docs/troubleshooting.md`, `docs/configuration.md`, `docs/skills.md`, `README.md`, `docs/quickstart.md`, `docs/handoff.md`, `docs/setting-up.md`. No wiki module.

**Intake questions resolved here.** None; init left none open.
### Footprint

```
files:      scripts/review.sh, tests/review.test.sh, tests/review-docs.test.sh, tests/agy-fixtures.test.sh, tests/fixtures/agy/**, docs/review-engine.md, docs/plans/2026-12-08-agy-plan-mode-324.md, changelog.d/324.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-08 — Q1-Q4 raised · cost: codeo 1.1.0 · 2m · fable-5-2 105k in + 808k cached / 9k out
- 2026-12-08 — Q1-Q4 answered, Q1 spike run, plan drafted to `.codeo/324/plan-draft.md` · cost: codeo 1.1.0 · 9m · fable-5-2/sonnet-5-5 codeo 1.1.0 · 6m · sonnet-5-5 142k in + 1.3M cached / 25k out
- 2026-12-08 — planned: docs/plans/2026-12-08-agy-plan-mode-324.md · cost: codeo 1.1.0 · 6m · sonnet-5-5 142k in + 1.3M cached / 25k out
