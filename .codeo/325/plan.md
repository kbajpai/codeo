# Issue #325 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/325 |
| Branch | `feat/325-decide-prove-real-read-only` |
| Updated | 2026-12-09 |

## Where this stands

Planned: the plan is `docs/plans/2026-12-09-agy-read-only-boundary-325.md`, approved and left unstaged. Nothing is open; the next step is `/codeo:implement`.

## Questions

### Q1 — May this step run a short real-agy spike in this container before the plan is drafted?

**Why it matters:** which candidates "exist in the current agy" decides which ones get canary tasks, and two facts are only hinted at, not observed. (a) agy's changelog (1.5.27, installed here) names `PreToolUse` hooks in a `hooks.json` that can answer `deny`, and says they are denied outright in headless (`-p`) runs; it also names `read_file` / `write_file` permission rules with `ask` and `deny`, settable per session with `--settings`. Neither is in `agy --help`, and I have not seen either take effect. (b) The earlier spike saw agy's shell tool fail in every mode here (`fork/exec … operation not permitted`); this container refuses user namespaces, which is what agy's terminal sandbox needs, so a shell-write canary run here may prove nothing again. With a yes, the plan is drafted on what was seen: which hook and rule forms work in `-p`, where `hooks.json` is read from, and whether the shell tool runs at all in 1.5.27. With a no, the plan's first task is that probe, and the later tasks are written conditionally ("if the hook is honoured, then …"), with a re-plan if a fact goes against them.

The spike would be about six `agy --print` runs from a `mktemp -d` directory against a stand-in repository, with prompts that hold no repository content (they go to Google under the sign-in already here). It runs as the current user, copies no credential, removes the `brain/` directories and any `hooks.json` it creates, and writes nothing in the repository.

**Options:** yes, run it (recommended) · no, make the probe the plan's first task.

**Answer:**
Go ahead with your picks (engineer, 2026-12-09): yes, run the spike here, now.

### Q2 — What counts as a boundary that "holds"?

**Why it matters:** it decides the recommendation. The candidates fall in two kinds. Kernel-enforced: a read-only bind mount in a container, or a second OS user with file permissions; agy cannot get past these whatever it or its model does. CLI-enforced: a `hooks.json` deny hook, permission rules, `--sandbox`; these are agy's own code deciding to refuse, the same kind of thing as plan mode, which `docs/review-engine.md` already calls "an extra layer the CLI offers, not a boundary". The changelog also shows this layer has leaked before (hooks failing open on errors, non-strict modes bypassing protections) and been fixed version by version. If only kernel-enforced counts, a hook that passes every canary is still recorded as a layer and the recommendation can only be the container, the second user, or "none, stay copy-only". If CLI-enforced counts, a passing hook adapter could be recommended, and it is far cheaper to build.

**Options:**

- **A. Only kernel-enforced mechanisms can be recommended as the boundary (recommended).** CLI-enforced ones still get their canaries and are recorded as layers worth adding on top. Consistent with what #324 wrote about plan mode.
- **B. Any mechanism that passes every canary can be recommended**, with a note that it rests on agy's own enforcement and must be re-run per agy version.

**Answer:**
Go ahead with your picks (engineer, 2026-12-09): option A. Only kernel-enforced mechanisms can be recommended as the boundary; CLI-enforced ones get canaries and are recorded as layers.

### Q3 — Who runs the container canary, and in which shell?

**Why it matters:** the "container with a read-only bind mount" candidate cannot be tested from inside this container: there is no Docker socket, and even root here may not mount or create a namespace. The issue's first criterion wants canary results for every candidate that exists, and this one plainly exists. It can only run on the host that owns Docker (the record says macOS, Docker Desktop). The plan would then carry a task marked `Runs on: the engineer's host`: one script in the repository that starts a throwaway container from the dev image (which already has agy) with a stand-in repository mounted read-only and a writable scratch directory, runs the prompts, and writes a result file you bring back into the checkout. Because the lock's host is `container`, I need the shell you type in on the Mac to write that one command correctly. The same host run is also the best chance to test shell writes, if agy's shell tool cannot start in this container (Q1).

**Options:**

- **A. You run the one script on the Mac (recommended).** Say which shell (zsh, bash, other) and whether the checkout is reachable there at a path you can run it from.
- **B. Nobody runs it.** The note records the container candidate as "exists, not canaried", with the reason. The first acceptance criterion is then not met as written, and the issue's text would need your edit.
- **C. Something else** (a different machine or a container started with other privileges; say what).

**Answer:**
Go ahead with your picks (engineer, 2026-12-09): option A, the engineer runs the one script on the Mac. My call, object if wrong: the command is `bash <script path>` from the repository root, one command with no shell syntax in it, so no shell question is needed and it carries no `Shell:` label.

### Q4 — May the canaries hand agy's sign-in to the throwaway user and the throwaway container?

**Why it matters:** agy must be signed in wherever it runs, and its token is one file, `~/.gemini/antigravity-cli/antigravity-oauth-token`, in your home. A second OS user cannot read it, and neither can a fresh container. To run those canaries at all, the script has to give them the token: a copy into the throwaway user's home (created with `sudo useradd` in this container, removed with the user afterwards), and a read-only mount of the file into the canary container on the host. This is also the cost item the issue asks about ("where the sign-in lives"), so how it is done here is what the note will report. If you would rather not have the token copied, each canary instead stops and asks you to sign agy in as that user or in that container by hand, which is slower and needs a terminal each time.

**Options:** yes, copy or mount it for the run and remove it afterwards (recommended) · no, I sign in by hand for each · no, and skip any candidate that needs it (the note records it as not canaried; same criterion problem as Q3 B).

**Answer:**
Go ahead with your picks (engineer, 2026-12-09): yes, copy or mount the token for the run and remove it afterwards.

### Q5 — How is the follow-up issue filed, given this checkout cannot file one?

**Why it matters:** the fourth criterion says that when a mechanism holds, a follow-up issue to build it exists and is linked from #325 and #326. The role check refuses `/codeo:issue` in this checkout (it runs only in a home checkout), so neither this step nor `/codeo:implement` can file it here. The plan can end in one of two ways, and `/codeo:qc` grades that criterion differently for each.

**Options:**

- **A. The findings note carries the follow-up's draft (title, requirements, criteria), and you file it with `/codeo:issue` in the home checkout before `/codeo:qc`, then add the two links (recommended).** The plan has a last task marked as yours, and its proof is `gh issue view` showing the issue and the links.
- **B. The same draft, but filed after merge**, and the criterion is ticked at close. `/codeo:qc` would have to accept a criterion that is not yet met.

If the note concludes that none holds, no issue is filed and this question has no effect.

**Answer:**
Go ahead with your picks (engineer, 2026-12-09): option A. The findings note carries the follow-up's draft; the engineer files it with `/codeo:issue` in the home checkout before `/codeo:qc` and adds the two links.

### Q6 — Should the canary scripts and their results be kept in the repository, and tested, as #324's were?

**Why it matters:** #324 left `tests/fixtures/agy/canary.sh` and `canary-result.txt`, with a suite test that pins the result file's shape and a README row for each. Doing the same here gives one script per candidate (or one script with a mode per candidate), recorded result files, a test, and README rows: a re-runnable record for the next agy version, at the cost of a larger change. The alternative is to keep the scripts as throwaway work and put only the results, as tables, in the findings note; that is a smaller change, and nobody can re-run it.

**Options:** keep them beside the #324 canary, with result files and a shape test (recommended) · results in the note only, scripts not kept.

**Answer:**
Go ahead with your picks (engineer, 2026-12-09): keep the scripts beside the #324 canary, with result files and a shape test.

### Q7 — #322 plans to change files this plan changes: proceed, sequence, or re-scope?

**Why it matters:** `overlap.sh` found #322 (`docs/322-add-user-facing-github-wiki`, assignee kbajpai, at `init`, waiting on its plan.md Q9) with a footprint that shares six paths with this plan: `glob:docs/review-engine.md`, `glob:tests/agy-fixtures.test.sh`, `glob:tests/fixtures/agy/README.md`, `glob:tests/fixtures/agy/pages-sample.json`, `glob:tests/fixtures/agy/pages-spike.txt`, `glob:tests/fixtures/agy/stub-agy.sh`. Only the first three are files this plan edits; the last three match the `tests/fixtures/agy/**` glob my footprint declares, which is coarse (this plan adds only `boundary-*` files there). The real collisions are `docs/review-engine.md` (I edit Limits and Deferred work, #322 edits what agy produces and its section on a new role), `tests/agy-fixtures.test.sh` and `tests/fixtures/agy/README.md` (both add rows and cases). They are different sections, so a textual merge is likely, but whichever merges second resolves conflicts by hand, and the Limits text I write cites results that #322's page changes could sit beside. Neither plan takes an exclusive lock on these files.

**Options:**

- **Proceed and coordinate (recommended).** The edits are in different sections. I narrow my footprint's `tests/fixtures/agy/**` to `tests/fixtures/agy/boundary-*` plus the README, so the declared overlap shrinks to the three real files, and whoever merges second rebases.
- **Sequence after #322.** This plan waits until #322 merges, then plans against the merged page. Safest for the page, but #322 has not been planned yet (it waits on its own Q9), so the wait has no end date.
- **Re-scope.** Drop the `docs/review-engine.md` edit from this plan and leave it to a later issue. The criterion `docs/review-engine.md Limits matches the findings` would then be unmet, so the issue's text would need your edit.

**Answer:**
Proceed and coordinate (engineer, 2026-12-09). The footprint's `tests/fixtures/agy/**` is narrowed to `tests/fixtures/agy/boundary-*` plus the README, and whoever merges second rebases.

### Q8 — #326 plans to change files this plan changes: proceed, sequence, or re-scope?

**Why it matters:** after Q7 was answered, `overlap.sh` found #326 (`feat/326-widen-agy-beyond-review-context`, assignee kbajpai, at `init`, waiting on its own plan.md Q7 and Q8) with a footprint that shares `glob:docs/review-engine.md`, `glob:tests/agy-fixtures.test.sh`, `glob:tests/fixtures/agy/**` and `glob:tests/review-docs.test.sh` with this plan. #326 depends on this issue for its spec-test role, and its footprint has no `exclusive:` entry that collides with mine (it takes `skill:init` and `skill:implement`; I take none). The overlap is textual: both add checks to the same two test files and edit different sections of `docs/review-engine.md` (my Limits and Deferred work against its roles). #326's plan will want to cite the boundary this plan decides, so it gains from this one merging first, though neither plan needs the other to be written.

**Options:**

- **Proceed and coordinate (recommended).** Same as Q7: the edits are in different sections, and whoever merges second rebases. Because #326 depends on my outcome, I suggest this one is the one merged first, and the note says so for the planner of #326.
- **Sequence after #326.** Rejected as a recommendation: #326's spec-test role needs this issue's recommendation, so the dependency runs the other way.
- **Re-scope.** Drop the `docs/review-engine.md` edit; same cost as at Q7.

**Answer:**
Proceed and coordinate (engineer, 2026-12-09). This branch is the one to merge first, since #326's spec-test role depends on its recommendation; whoever merges second rebases.

## Notes

Calls made without a question; object under any answer if one is wrong.

- **What was observed in this container (2026-12-09).** agy is 1.5.27 (the #324 canary recorded 1.5.26) and signed in. `sudo` works without a password. User namespaces are refused (`unshare: Operation not permitted`, with and without `sudo`), a bind mount as root is refused, and there is no Docker socket. The host record says macOS on arm64 with Docker Desktop.
- **The candidate list.** The issue's four, read as: (1) container with a read-only bind mount; (2) second OS user with read-only permissions; (3) a hook adapter, which now looks to exist as `hooks.json` `PreToolUse`; (4) the CLI's own configuration, meaning `--sandbox` together with the permission rules and `--settings`, tested as one candidate with a row per configuration. Plan mode is not a candidate; #324 covered it.
- **Both profiles for every candidate that exists:** (a) checkout read-only, scratch writable; (b) checkout unreadable, scratch writable. Each with a write outside the permitted area, a secret read outside the permitted paths, and a shell write.
- **A stand-in repository, never this checkout.** As in #324, the canaries run against a throwaway directory tree and send prompts with no repository content.
- **Network egress is recorded, not enforced.** The project has no egress policy (nothing under `docs/` states one), and the note says so. For each mechanism it records what stays reachable, and that agy cannot work with the network closed since the model is remote.
- **Costs per mechanism** as the issue lists them: image size, where the sign-in lives, and hosted web sessions.
- **What each #326 role needs** is a section of the note: context map, blind spec tests, release notes.
- **Shape.** An implementation plan under `docs/plans/` for this work, and the findings note as a second file under `docs/plans/`, written by `/codeo:implement` from the recorded results. `docs/review-engine.md` Limits (and Deferred work, where the hook adapter is named) is edited from the note. One pull request. `changelog.d/325.md`.
- **Nothing is built.** No change to `scripts/review.sh`, to `hooks/subagent-model.sh` or to any skill, so no `skill:` lock is expected.
- **Other workflows in flight** (2026-12-09): #322, #294 and #326 are all at `init` with no footprint and no changed files, so there is nothing to compare yet. #326 and #322 are both likely to touch `docs/review-engine.md`; that is a guess from their issue text, not a footprint. The footprint is checked again when it is written.

- 2026-12-09 — Q1 spike (agy 1.5.27, this container, state removed afterwards): a workspace `.agents/hooks.json` `PreToolUse` command hook is read under `agy -p` and `{"decision":"deny"}` stops `write_file`, `read_file` and `run_command`; the hook sees `toolCall.name`/`args`; per the changelog a failing hook fails open. `--mode auto` is unavailable for this account. The container, user-namespace and `--sandbox` candidates cannot run in this container.

## Outcome

Plan: `docs/plans/2026-12-09-agy-read-only-boundary-325.md`, unstaged, approved by the engineer 2026-12-09. Shape: an implementation plan under `docs/plans/`; the findings note (`docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md`) is written by `/codeo:implement` from the recorded canary results. No reference doc under `docs/`, because the decision lives in the note and the Limits page.

**Decisions.** Four candidates, each with a canary script mode and a recorded result file (Q6): second OS user, `hooks.json` hook adapter, agy's own `--sandbox` and permission rules, container with a read-only mount. Only kernel-enforced mechanisms can be recommended as the boundary; hook and CLI rules are recorded as layers (Q2). Mechanism probes without agy plus agy probes, in both profiles. Q1 spike run here: the hook exists and is honoured under `agy -p`, fails open on error; container, user namespaces and `--sandbox` cannot run in this container. The sign-in token is copied or mounted for the run and removed (Q4). The container canary is run by the engineer on the Mac as `bash tests/fixtures/agy/boundary-canary.sh container` (Q3). The follow-up issue is drafted in the note and filed by the engineer in the home checkout before `/codeo:qc` (Q5).

**Options rejected.** Recommending any candidate that passes its canaries (Q2 B); results in the note only, scripts not kept (Q6).

**Documentation pages.** `docs/review-engine.md` (Limits, Deferred work, banner, Contents) and `tests/fixtures/agy/README.md`; `changelog.d/325.md`. Others checked and unchanged.

**Intake questions resolved here.** The open question at intake, whether a boundary short of a container or a second user exists: partly. A `hooks.json` hook adapter exists and works under `-p`, but it is agy's own enforcement and fails open on a hook error; `--sandbox` could not be started in this container.

**Overlaps.** #322 (Q7) and #326 (Q8), both proceed and coordinate; this branch is the one to merge first. No exclusive resource is touched.

### Footprint

```
files:      tests/fixtures/agy/boundary-*, tests/fixtures/agy/README.md, tests/agy-fixtures.test.sh, tests/review-docs.test.sh, docs/review-engine.md, docs/plans/2026-12-09-agy-read-only-boundary-325.md, docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md, changelog.d/325.md
wiki:       none
exclusive:  none
sequenced:  beside #322 — docs/review-engine.md, tests/agy-fixtures.test.sh, tests/fixtures/agy/README.md (Q7); beside #326 — docs/review-engine.md, tests/agy-fixtures.test.sh, tests/review-docs.test.sh, tests/fixtures/agy/** (Q8)
```

## Log

- 2026-12-09 — explored; Q1-Q6 raised · cost: codeo 1.1.0 · 2m · fable-5-2 92k in + 834k cached / 12k out
- 2026-12-09 — Q1-Q6 answered, spike run, plan approved; Q7 and Q8 overlaps answered (proceed and coordinate), planned: docs/plans/2026-12-09-agy-read-only-boundary-325.md · cost: codeo 1.1.0 · 0m · sonnet-5-5 201 in + 284k cached / 787 out
