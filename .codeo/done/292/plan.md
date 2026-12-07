# Issue #292 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/292 |
| Branch | `fix/292-fix-open-findings-local-build` |
| Updated | 2026-12-07 |

## Where this stands

Round 2 (send-back from qc.md round 1) is planned: tasks 9 and 10 are appended (unstaged) to `docs/plans/2026-12-07-fix-open-findings-local-build-292.md`. Q1-Q8 are answered, the footprint covers the branch, and `overlap.sh 292` is clean. Next: the engineer commits the plan file, then `/codeo:implement`.

## Questions

### Q1 — What does `home` do when the local checkout is not on the base branch?

**Why it matters:** this is the F1 decision the issue leaves to the plan. Today `choose_context` (`.devcontainer/codeo-container.sh:421-423`) builds `home` from the local checkout whatever branch it is on, so after `gh pr checkout <n>` a `codeo home --rebuild` builds that pull request's Dockerfile into the container that mounts `codeo-gh-<owner>` and `codeo-git-<owner>`. The answer decides the code in `choose_context`, the tests, and the sentence "whatever branch it is on" in `.devcontainer/README.md:122` and `docs/setting-up.md:97`.

**Options:**

- **A. Build from the remote base branch and say why (my recommendation).** `home` uses the local checkout only when it is on the base branch, exactly as `issue` uses it only on the issue's branch. On any other branch, on a detached HEAD, or with git unusable, it builds `<repo URL>#main:.devcontainer` and prints `(the remote branch main: the local checkout is on <branch>)`. One rule for both commands, nothing is refused, and the line names the branch, which meets the first criterion. Cost: an engineer who wants to try a Dockerfile change in the home container from a feature branch sets `CODEO_CONTEXT=<clone>/.devcontainer`, which still wins over everything.
- **B. Refuse.** On another branch `home` (when it would build) exits 1 with one line naming the branch and the two ways on: check out the base branch, or set `CODEO_CONTEXT`. Safest against a silent surprise, but `codeo home` then fails in a clone that merely sits on a feature branch whenever no image exists yet.
- **C. Keep building locally, name the branch.** The reason becomes `(the local checkout, on <branch>)`. Smallest change; the pull request's Dockerfile is still built, the output only says so.

**Answer:**
A. Build from the remote base branch and say why. Chosen by the engineer with the question tool: "Remote base branch (Recommended)" (2026-12-07).

### Q2 — Where Docker cannot export a remote context: fix the `unverifiable`, or document the limit?

**Why it matters:** #271's F5. With the legacy builder, or an engine without `-o type=local`, `record_of` builds from the remote and records no Dockerfile hash, so a later Dockerfile edit reads `unverifiable` (a TODO, `ok` in doctor), never `mismatch`. The issue allows either a fix or a documented limit; the answer decides whether the plan has a code task or a sentence.

**Options:**

- **A. Document the limit (my recommendation).** One sentence in `.devcontainer/README.md` (*What the image records*) and in the `image` entry of `docs/troubleshooting.md`: on such an engine every remote build is `unverifiable`, and a rebuild from a local checkout or `CODEO_CONTEXT` records the hash. No code. The real export on a host is the live-checks issue's, so a fix here could not be proven on a real engine anyway.
- **B. Fix it with a second fetch.** When the export fails and git is usable, fetch the branch's `.devcontainer/Dockerfile` with `git` into a temporary directory and hash that. The hash is then of a second read, not of what was built (a branch that moves in between gives a wrong record), and it adds a network call.

**Answer:**
A. Document the limit. Chosen by the engineer with the question tool: "Document the limit (Recommended)" (2026-12-07).

### Q3 — How is "the man page is rendered once" met?

**Why it matters:** this container has `man` but neither `nroff` nor `mandoc`, and no `sudo`, so `tests/manpage.test.sh`'s `case_renders_when_a_renderer_exists` prints `skip: no man renderer` here, as it did in #273. The answer decides whether the plan changes the Dockerfile, adds a task you run yourself, or leaves the item out.

**Options:**

- **A. Add a renderer to the dev container image (my recommendation).** `mandoc` joins the `apt` line of `.devcontainer/Dockerfile` and its template, so the existing test case runs in every container built after it and in each later change to `codeo.1`. This container's image is not rebuilt mid-workflow, so in this workflow the case still skips until you rebuild; the plan would say so and `/codeo:qc` would grade the Dockerfile line, not a render.
- **B. You render it once on your host.** A task marked `Runs on: the engineer's host`: `man -l .devcontainer/codeo.1`, no warning printed. If you pick this, say which shell and OS you type in (the session's shell says nothing about your machine, and Windows has no `man`).
- **C. Leave it out.** The page is checked as text by `tests/manpage.test.sh`; the render stays unproven and the plan records that under Global Constraints.

**Answer:**
A. Add `mandoc` to the dev container image. Chosen by the engineer with the question tool: "Add mandoc to the image (Recommended)" (2026-12-07).

### Q4 — #293 (`fix/293-fix-open-doctor-ruleset-documentation`, kbajpai, step plan, waiting on /codeo:implement) overlaps this plan in seven places. How do we proceed?

**Why it matters:** both plans edit the same files, so whichever merges second resolves conflicts, and two of them are generated: `templates/containers.manifest` is rewritten by `scripts/containers.sh --stamp`, and the pages in `docs/` carry prose both plans change. The overlaps, as `overlap.sh` printed them for #293:

- `glob:.devcontainer/scripts/devcontainer-start.sh` — this plan writes the image TODO once and adds the `unverifiable` lead-in (Task 3, lines 281-292); #293's change to that script is not in its plan's prose I can see, so the lines may not collide.
- `glob:templates/containers.manifest` — both restamp it; the second to merge re-runs `bash scripts/containers.sh --stamp` after rebasing.
- `glob:tests/devcontainer.test.sh` — this plan edits two image-check cases (lines 1162 and 1174); #293 edits the file elsewhere.
- `glob:tests/doctor.test.sh` — this plan tightens the four `image` cases (lines 714-740); #293's `doctor` ruleset cases are elsewhere in the file.
- `glob:docs/troubleshooting.md` — this plan edits the `image` entry (line 306); #293 edits the doctor ruleset entries.
- `glob:docs/setting-up.md` — this plan edits lines 97 and 116; #293's section is not those lines as far as its footprint shows.
- `glob:docs/container-templates.md` — this plan edits line 224; #293 edits another part of the page.

Every shared file is one where the two plans change different passages, so the conflicts should be mechanical: only the manifest needs a regeneration.

**Options:** *proceed and coordinate* (my recommendation: whoever merges second rebases and re-runs `--stamp`) · *sequence after #293* (it is already at `plan`, so this would hold #292 back by a full cycle) · *re-scope* (drop Task 3's start-script change, which would still leave six overlaps).

**Answer:**
Proceed and coordinate. Chosen by the engineer: "Proceed & Coordinate" (2026-12-07).

### Q5 — #289 (`fix/289-harden-codeo-update-refuse-any`, kbajpai, step plan, waiting on /codeo:implement) overlaps this plan in seven places. How do we proceed?

**Why it matters:** #289's footprint was written after Q4 was answered and already says `beside #292` (its Q6), so it is waiting on this answer only to be consistent. The shared files, as `overlap.sh` printed them: `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:templates/containers.manifest`, `glob:tests/codeo-command.test.sh` and `glob:.devcontainer/README.md`. This plan edits only the `CODEO_CONTEXT` help entries and the ENVIRONMENT sentence of `codeo` and `codeo.1` (Task 6), one new case in `tests/codeo-command.test.sh` (Task 3) and the *Which Dockerfile a build uses* part of the README (Task 7); #289 hardens `codeo update`, a different part of the same files. The man page also carries an embedded copy inside `codeo` (`bash tools/man-embed.sh`), so the second to merge regenerates that and the manifest.

**Options:** *proceed and coordinate* (my recommendation, matching #289's own `sequenced:` line: the second to merge rebases, re-runs `bash tools/man-embed.sh` and `bash scripts/containers.sh --stamp --force`) · *sequence after #289* · *re-scope* (drop Task 6, the help and man page text).

**Answer:**
Proceed and coordinate. Chosen by the engineer with the question tool: "Proceed and coordinate (Recommended)" (2026-12-07).

### Q6 — #299 (`fix/299-codeo-serve-authorize-refuses-pool`, kbajpai, step plan) overlaps this plan in eight places. How do we proceed?

**Why it matters:** the same shape as Q4 and Q5. Shared, as `overlap.sh` printed them: `glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:docs/setting-up.md`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1` and `glob:tests/codeo-command.test.sh`. This plan changes only the build-context help text, one test case and the *Which Dockerfile a build uses* passages; the conflicts are mechanical, and only `codeo`'s embedded man page and the manifest need regenerating by the second to merge.

**Options:** *proceed and coordinate* (my recommendation) · *sequence after #299* · *re-scope*.

**Answer:**
Proceed and coordinate. Chosen by the engineer with the question tool: "Proceed and coordinate (Recommended)" (2026-12-07).

### Q7 — #299 (`fix/299-codeo-serve-authorize-refuses-pool`, kbajpai, step qc, sent back to /codeo:implement) overlaps round 2 of this plan at `docs/quickstart.md` and `glob:docs/quickstart.md`. How do we proceed?

**Why it matters:** round 2 (QC F1) must change one parenthesis in `docs/quickstart.md:168`. #299's branch already changes the same line, in another part of the sentence, and keeps the words "whatever branch it is on". The line is one long paragraph, so git will report a conflict for whichever branch merges second, although the two edits do not touch the same words.

**Options:** *proceed and coordinate* (my recommendation: the second to merge keeps both edits when it resolves the line) · *sequence after #299* · *re-scope* (leave the sentence untrue, which QC marked blocking).

**Answer:**
Proceed and coordinate. Chosen by the engineer with the question tool: "Proceed and coordinate (Recommended)" (2026-12-07).

### Q8 — #289 (`fix/289-harden-codeo-update-refuse-any`, kbajpai, step plan, waiting on /codeo:implement) overlaps round 2 of this plan at `glob:docs/updating.md`. How do we proceed?

**Why it matters:** round 2 (QC F2) changes one command in `docs/updating.md:126`. #289's footprint names the page; its branch has not changed it yet, so which passage it will edit is not known.

**Options:** *proceed and coordinate* (my recommendation: a one-command edit, the second to merge rebases) · *sequence after #289* · *re-scope* (drop F2, which is non-blocking).

**Answer:**
Proceed and coordinate. Chosen by the engineer with the question tool: "Proceed and coordinate (Recommended)" (2026-12-07).

## Notes

My calls for the draft, each open to correction at the review gate:

- **CDPATH (#273 F6):** `dir=$(CDPATH= cd -- "$dir" 2>/dev/null && pwd)`.
- **Reason text (#273 F4):** the git-unusable reason becomes `the remote branch <ref>: git is not usable, so the local checkout's branch is unknown`; `(no branch)` stays `the local checkout is on (no branch)`.
- **`changelog.d/273.md` (#273 F2):** the fragment was assembled into `CHANGELOG.md` at v1.1.0 and no longer exists. `CHANGELOG.md` is edited only by `tools/changelog.sh assemble` (CONTRIBUTING), so the released line stays and `changelog.d/292.md` states the conditions.
- **`core.sshCommand`, `GIT_SSH` (#271 F4):** `remote_ref` builds its ssh command from `GIT_SSH_COMMAND`, else `git config core.sshCommand`, else `ssh`, and appends `-oBatchMode=yes`; when only `GIT_SSH` is set it sets no `GIT_SSH_COMMAND` at all, so git uses `GIT_SSH` as it would without the script.
- **Export-directory trap (#271 F3):** an `EXIT`/`INT`/`TERM` trap removes the export directory; the test interrupts the stubbed build.
- **`.dockerignore` (#271 F6):** an export with no `Dockerfile` is removed, the build goes on from the remote with a note, and the image carries no hash.
- **Worktree (#271 F7):** `image-check.sh` takes the folder name from the main work tree (`git rev-parse --git-common-dir`), so a worktree names the container's own rebuild command.
- **Sandbox default (#271 F9):** the issue form becomes `codeo issue <N> --container --rebuild`, in both places `image-check.sh` prints it.
- **`cannot verify, ` (#271 F8):** `image-check.sh`'s `unverifiable` and `other-route` texts drop their own "so it cannot be checked against this clone's Dockerfile", which doctor's `cannot verify, ` prefix already says; the start script's TODO adds that clause itself.
- One pull request for the whole issue, on this branch.
- **`mandoc` (Q3):** it goes into codeo's own section of `.devcontainer/Dockerfile` only. The question's option said "and its template"; that was wrong: the template Dockerfile is the base image of adopting projects, and `tests/containers.test.sh:108` fails a tool of codeo's that leaks into it. The container's `man` is Ubuntu's minimised stub, so the render case calls `mandoc` itself.

Other workflows in flight (`inflight.sh --except 292`, 2026-12-07): #289, #293 and #299 are all at `init` with no footprint and no changed files, so there is nothing to compare yet; `overlap.sh` runs again once this footprint is written.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-07-fix-open-findings-local-build-292.md` (unstaged until the engineer commits it) |
| Shape | an executable plan under `docs/plans/`, eight tasks, each test first; no reference doc |

**Decisions.**
- Q1: `home` uses the local checkout only on the base branch, as `issue` does on its branch; otherwise it builds the base branch from the remote and the reason names the checkout's branch. `CODEO_CONTEXT` still wins. Rejected: refusing, and keeping local while naming the branch.
- Q2: the export limit (no hash where Docker cannot export a remote context) is documented, not fixed. Rejected: a second fetch with git.
- Q3: `mandoc` joins codeo's own section of `.devcontainer/Dockerfile` (not the template Dockerfile). Rejected: a host task, and leaving the render out.
- Q4-Q6: proceed and coordinate beside #293, #289 and #299; the second to merge re-runs `tools/man-embed.sh` and `containers.sh --stamp --force`. Rejected: sequencing, re-scoping.
- My calls, recorded under Notes: `CDPATH= cd --`, the git-unusable reason text, `changelog.d/292.md` instead of the released `changelog.d/273.md`, the `core.sshCommand` and `GIT_SSH` handling, the export trap, the worktree folder, `--container` in the fix text, the shorter `cannot verify` texts.

**Documentation the plan changes.** `.devcontainer/README.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, `codeo`'s help text, `codeo.1`, `changelog.d/292.md`.

**Intake questions resolved.** None.

### Round 2

2026-12-07
(send-back from qc.md round 1)

| | |
|---|---|
| Plan | `docs/plans/2026-12-07-fix-open-findings-local-build-292.md`, section *Round 2* (unstaged until the engineer commits it) |
| Shape | two more tasks (9 and 10) appended to the same plan; no reference doc |

**Decisions.**
- F1 (blocking) and F2: `docs/quickstart.md:168` states the branch rule and `docs/updating.md:126` names `codeo issue <N> --container --rebuild`; both pages join the footprint.
- F3, F4: the two `unverifiable` cause sentences gain the no-Dockerfile export; the changelog bullet loses the origin clause, which described behaviour that already existed.
- F5, F6: the doctor test picks its expected fix text with the script's regex; the interrupt test probes whether SIGINT can be trapped and skips its INT half with a `skip:` line when it cannot. Rejected: `setsid`, which is not on every host the suite runs on.
- F7 is not this change's and is not planned here; `qc.md`'s Notes promise it for `/codeo:issue`.
- Q7, Q8: proceed and coordinate beside #299 (`docs/quickstart.md`) and #289 (`docs/updating.md`). Rejected: sequencing, re-scoping.
- No template or managed script changes in this round, so no stamp and no manifest change.

**Documentation the plan changes.** `docs/quickstart.md`, `docs/updating.md`, `.devcontainer/README.md`, `docs/troubleshooting.md`, `changelog.d/292.md`.

**Intake questions resolved.** None.

### Footprint

```
files:      templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo-container.sh, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/scripts/image-check.sh, .devcontainer/scripts/devcontainer-start.sh, .devcontainer/Dockerfile, .devcontainer/README.md, examples/csharp-angular/scripts/host-run.sh, tests/cmd-mode.test.sh, tests/image-check.test.sh, tests/devcontainer.test.sh, tests/doctor.test.sh, tests/codeo-command.test.sh, tests/example.test.sh, tests/manpage.test.sh, tests/codeo-help.test.sh, docs/setting-up.md, docs/container-templates.md, docs/troubleshooting.md, docs/quickstart.md, docs/updating.md, docs/plans/2026-12-07-fix-open-findings-local-build-292.md, changelog.d/292.md
wiki:       none
exclusive:  none
sequenced:  beside #293 — shares the manifest, start script, two test files and three pages, on different passages; the second to merge rebases and re-runs containers.sh --stamp (Q4); beside #289 — shares codeo, codeo.1, their templates, the manifest, tests/codeo-command.test.sh and .devcontainer/README.md on different passages; the second to merge re-runs tools/man-embed.sh and containers.sh --stamp (Q5); beside #299 — shares codeo, codeo.1, their templates, the manifest, tests/codeo-command.test.sh, .devcontainer/README.md and docs/setting-up.md on different passages; same coordination (Q6); beside #299 — tests/codeo-help.test.sh, which this branch leaves unchanged (qc.md Q1); beside #299 — docs/quickstart.md line 168, another part of the sentence; the second to merge keeps both edits (Q7); beside #289 — docs/updating.md, one command on line 126; the second to merge rebases (Q8)
```

## Log

- 2026-12-07 — Q1-Q3 raised · cost: codeo 1.1.0 · 2m · fable-5-2 129k in + 966k cached / 9k out
- 2026-12-07 — Q1-Q3 answered with the question tool; draft written to `.codeo/292/plan-draft.md` for review; `engineering:system-design` and `engineering:architecture` are not installed, so the decision table was written directly · cost: codeo 1.1.0 · 8m · fable-5-2 161k in + 2.1M cached / 38k out
- 2026-12-07 — plan approved and written to `docs/plans/2026-12-07-fix-open-findings-local-build-292.md`; footprint committed; Q4 raised (overlap with #293) · cost: codeo 1.1.0 · included in the lines above
- 2026-12-07 — planned: docs/plans/2026-12-07-fix-open-findings-local-build-292.md; overlaps with #293, #289 and #299 answered beside (Q4-Q6) · cost: codeo 1.1.0 · 20m · fable-5-2 182k in + 2.3M cached / 39k out · sonnet-5-5 183k in + 2.4M cached / 11k out
- 2026-12-07 — round 2 planned (send-back from qc.md round 1): tasks 9 and 10 in docs/plans/2026-12-07-fix-open-findings-local-build-292.md; overlaps with #299 and #289 answered beside (Q7, Q8) · cost: codeo 1.1.0 · 27m · fable-5-2 144k in + 1.1M cached / 9k out
