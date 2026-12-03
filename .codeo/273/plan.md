# Issue #273 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/273 |
| Branch | `feat/273-build-dev-container-image-local` |
| Updated | 2026-12-03 |

## Where this stands

Q1-Q9 answered. The plan is approved and written (unstaged) at `docs/plans/2026-12-03-local-build-context-273.md`; the footprint is committed and `overlap.sh` finds nothing new. Next: `/codeo:implement`.

## Questions

### Q1 — Which clone counts as "the local checkout"?

**Why it matters:** the issue says "runs from, or is pointed at, a codeo clone". There are two ways the script is run, and they find a clone differently.

- By hand from a clone: `bash .devcontainer/codeo-container.sh home --rebuild`. The script sits in the clone's `.devcontainer/`, so a `Dockerfile` beside the script is the clone's.
- Through the `codeo` command: `codeo home --rebuild`. The script that runs is the copy in `~/codeo`, which has no `Dockerfile` beside it, and `codeo` changes directory to `~/codeo` before it runs the script (`.devcontainer/codeo:684-690`). So the script cannot see the clone you were standing in unless `codeo` passes it on.

**Options:**

- **A. Only the script's own directory.** A `Dockerfile` beside the script is the default context. `codeo home --rebuild` keeps building from the remote. Changes `codeo-container.sh` and its template only.
- **B. A, and `codeo` passes on the clone it was started in (my recommendation).** When `codeo home` or `codeo issue` starts inside a git checkout whose `origin` is the repository `codeo` works on (`CODEO_REPO_URL` or the default) and that has `.devcontainer/Dockerfile`, `codeo` hands that directory to the script. The `origin` check stops `codeo home`, run from some other project that happens to have a `.devcontainer/Dockerfile`, from building that project's image. `codeo` already needs `git`. Without B the usual command, `codeo home --rebuild` from the `codeo-home` clone, does not meet the first criterion. Cost: it also changes `.devcontainer/codeo`, its template and `tests/codeo-command.test.sh`, which #262 and #263 are both editing (Q5, Q6).
- **C. B, and `CODEO_HOME_CLONE` too.** When `CODEO_HOME_CLONE` is set, that clone is used ahead of the current directory, as `codeo go` and `codeo done` already read it.

**Answer:**
B. `codeo` passes on the clone it was started in, when its `origin` is this repository. Chosen by the engineer: "Go with your picks" (2026-12-03).

### Q2 — Does an issue container build from the local checkout too?

**Why it matters:** today `issue <N> <branch>` builds from the branch's own `.devcontainer` on the remote. If the local checkout becomes the default for `issue` as well, a home clone on `main` supplies the Dockerfile for every issue container. A branch that changes the Dockerfile (as #249 did) would then be rebuilt from `main`'s file, which is the same kind of surprise this issue is about.

**Options:**

- **A. Local for `home` and `issue` alike.** Simplest rule. The surprise above is possible; the new output line would show it.
- **B. Local for `home` only.** `issue` keeps building from the branch on the remote unless `CODEO_CONTEXT` is set. No git needed in the script. An engineer who edits the Dockerfile in a host clone that is on the issue's branch must push it, or set `CODEO_CONTEXT`, before a rebuild sees it.
- **C. Local for `home`; for `issue` only when the checkout is on that branch (my recommendation).** The script asks `git branch --show-current` in the clone, where git is usable (it already has that test, `git_is_usable`). On the same branch: local. On another branch, or with no usable git: the remote branch, and the output line says why. `examples/csharp-angular/scripts/host-run.sh` keeps working as it is, because its work clone stays on `main` while the issue runs on `host-run/1`.

**Answer:**
C. Local for `home`; for `issue` only when the checkout is on that branch. Chosen by the engineer: "Go with your picks".

### Q3 — When `CODEO_REPO_URL` is set, does a clone beside the script still win?

**Why it matters:** `CODEO_REPO_URL` names another repository to build from and clone. With a local default, running a codeo clone's script with `CODEO_REPO_URL` set would build codeo's image and then clone the other repository into it. (Under Q1 B the `codeo` command's `origin` check already covers its side; this is about the script run by hand.)

**Options:** an explicit `CODEO_REPO_URL` means the remote, unless `CODEO_CONTEXT` is set (my recommendation; the output line says so) · the local clone still wins · no preference, you pick.

**Answer:**
An explicit `CODEO_REPO_URL` means the remote, unless `CODEO_CONTEXT` is set. Chosen by the engineer: "Go with your picks".

### Q4 — #201 (`feat/201-add-server-side-backstop-issue`, kbajpai, step init, waiting on /codeo:plan) shares `glob:templates/containers.manifest`. How do we proceed?

**Why it matters:** this plan changes the template `templates/containers/.devcontainer/codeo-container.sh`, raises its revision stamp from 1 to 2 and restamps the manifest (`bash scripts/containers.sh --stamp`). #201 restamps the manifest for `.devcontainer/scripts/plugins.sh`. The lines differ, and the file is regenerated, so whoever merges second re-runs `--stamp` after rebasing. If the `host-run.sh` note at line 183 needs new wording (it names the remote build context), `glob:examples/csharp-angular/scripts/host-run.sh` is shared too; `overlap.sh` will report it once the footprint is written.

**Options:** *proceed and coordinate* (my recommendation) · *sequence after #201* · *re-scope*.

**Answer:**
Proceed and coordinate. Chosen by the engineer: "Go with your picks".

### Q5 — #262 (`feat/262-add-codeo-update-dry-run`, kbajpai, step plan, waiting on /codeo:implement) shares `glob:templates/containers.manifest` and `glob:.devcontainer/README.md`. How do we proceed?

**Why it matters:** the manifest is regenerated as in Q4. In the README this plan rewrites the `CODEO_CONTEXT` rows (lines 97 and 178) and adds the order of the three sources; #262 edits the `codeo update` paragraphs. Under Q1 B or C this plan also changes `glob:.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo` and `glob:tests/codeo-command.test.sh`, and possibly `glob:.devcontainer/codeo.1` with its template, all of which #262 changes in `cmd_update`. This plan's edit would sit in `cmd_home`, `cmd_issue` and one new function, so the conflict should be textual. Since #264 the template `codeo` carries a copy of `codeo.1`, so a `codeo.1` edit here means running `tools/man-embed.sh` again after a rebase.

**Options:** *proceed and coordinate* (my recommendation: this change is small; whoever merges second rebases and restamps) · *sequence after #262* · *re-scope*.

**Answer:**
Proceed and coordinate. Chosen by the engineer: "Go with your picks".

### Q6 — #263 (`feat/263-ship-bash-zsh-completions-codeo`, kbajpai, step qc, round 2 sent back to /codeo:implement) shares `glob:templates/containers.manifest` and `glob:.devcontainer/README.md`. How do we proceed?

**Why it matters:** the same picture as Q5. #263's branch has already changed the manifest, the README, `.devcontainer/codeo`, `.devcontainer/codeo.1`, their templates, `tests/codeo-command.test.sh` and `docs/quickstart.md`. Under Q1 B or C this plan shares the `codeo` files and the test file as well; `docs/quickstart.md` is shared only if its `CODEO_CONTEXT` troubleshooting row (line 173) needs a new sentence. #263 is the furthest along and will most likely merge first, so this branch would rebase on it.

**Options:** *proceed and coordinate* (my recommendation) · *sequence after #263* · *re-scope*.

**Answer:**
Proceed and coordinate. Chosen by the engineer: "Go with your picks".

### Q7 — #201 (`feat/201-add-server-side-backstop-issue`, kbajpai, step init) shares `glob:docs/container-templates.md` and `glob:docs/setting-up.md`. How do we proceed?

**Why it matters:** Q4 covered only the manifest. This plan changes one sentence in each page (the image is built from the clone's own `.devcontainer` when there is one, else the Git URL: `docs/setting-up.md:93`, `docs/container-templates.md:216`). #201 edits both pages for the backstop. Different sentences, so a textual conflict at worst.

**Options:** *proceed and coordinate* (my recommendation) · *sequence after #201* · *re-scope* (drop the two sentences and leave them wrong).

**Answer:**
Proceed and coordinate. Chosen by the engineer: "Proceed & Coordinate" (2026-12-03).

### Q8 — #262 (`feat/262-add-codeo-update-dry-run`, kbajpai, step plan, waiting on /codeo:implement) shares `glob:docs/container-templates.md`, `glob:docs/setting-up.md` and `glob:templates/containers/.devcontainer/codeo.1`. How do we proceed?

**Why it matters:** Q5 covered the manifest and the README. The two pages are as in Q7. For `codeo.1` this plan changes the `CODEO_CONTEXT` entry (Task 4) and #262 adds the `update` flags; separate entries, but the template copy is embedded in `codeo`, so whoever merges second reruns `bash tools/man-embed.sh` and `bash scripts/containers.sh --stamp`.

**Options:** *proceed and coordinate* (my recommendation) · *sequence after #262* · *re-scope*.

**Answer:**
Proceed and coordinate. Chosen by the engineer: "Proceed & Coordinate" (2026-12-03).

### Q9 — #263 (`feat/263-ship-bash-zsh-completions-codeo`, kbajpai, step qc, round 2 back to /codeo:implement) shares `docs/container-templates.md`, `docs/setting-up.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:docs/container-templates.md`, `glob:docs/setting-up.md`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:tests/codeo-command.test.sh`, `templates/containers/.devcontainer/codeo` and `templates/containers/.devcontainer/codeo.1`. How do we proceed?

**Why it matters:** Q6 covered the manifest and the README. #263 has already changed all of these on its branch. This plan's edits are in `cmd_home`, `cmd_issue` and a new `local_checkout` in `codeo`, the `CODEO_CONTEXT` help lines and man entry, and new cases in `tests/codeo-command.test.sh`; #263 adds completions. #263 is furthest along and will likely merge first; this branch would rebase on it and rerun `man-embed.sh` and `--stamp`.

**Options:** *proceed and coordinate* (my recommendation) · *sequence after #263* · *re-scope*.

**Answer:**
Proceed and coordinate. Chosen by the engineer: "Proceed & Coordinate" (2026-12-03).


## Notes

- 2026-12-03 — my calls, to be stated in the plan unless you object: (1) the local context is the working tree, uncommitted edits included, which is what the first criterion asks for; (2) the source is announced in one line before `docker build`, on stderr like the script's other notes, in the form `codeo-container: building <image> from <source> (<why>)`, where `<why>` is `CODEO_CONTEXT`, `the local checkout` or `the remote: no local checkout`; (3) the order is `CODEO_CONTEXT`, then the local checkout, then the remote, and `--help`, the script header, both README tables and `codeo.1` say so; (4) an image that already exists is still reused without `--rebuild`, as today.
- 2026-12-03 — `tests/cmd-mode.test.sh` runs the script from this repository's `.devcontainer/`, which has a `Dockerfile` beside it, so every existing case that expects the remote build line would change. The plan will run those cases from a copy of the script in the scratch directory and add cases that put a `Dockerfile` beside the copy.
- 2026-12-03 — no invariants document, no shared environment and no `wiki` module are configured. The one suite is `shell` (`bash tests/run.sh`, no single-test filter).

## Outcome

Plan: `docs/plans/2026-12-03-local-build-context-273.md`, a scoped executable plan with six tasks (the script, its template, `codeo`, help and man page, documentation, the whole suite). No separate reference doc: the decision is in the plan's *Decision* section.

**Decisions (Q1-Q3, the engineer's picks).**
- The order is `CODEO_CONTEXT`, then the local checkout's `.devcontainer`, then the remote. The line `codeo-container: building <image> from <source> (<reason>)` goes to stderr when a build happens.
- The local checkout is the script's own directory, plus the clone `codeo` was started in, passed as `CODEO_CHECKOUT` when its `origin` is this repository.
- `home` builds locally whatever branch the clone is on; `issue` only when the checkout is on the issue's branch.
- An explicit `CODEO_REPO_URL` means the remote unless `CODEO_CONTEXT` is set.

**Rejected.** Script-directory only (`codeo home --rebuild` would still build from the remote). Local for every `issue` (a home clone on `main` would rebuild a branch's changed Dockerfile from `main`'s). `CODEO_HOME_CLONE` as a source.

**Documentation the plan changes.** `.devcontainer/README.md`, `docs/setting-up.md`, `docs/container-templates.md`, the script's header and `--help`, `codeo`'s help lines, the man page, and `changelog.d/273.md`. `docs/quickstart.md:173` stays true and is not changed.

**Overlaps (Q4-Q9, all proceed and coordinate).** #201, #262 and #263 share the manifest, the README or docs pages; #262 and #263 also share `codeo`, `codeo.1` and `tests/codeo-command.test.sh`. Whoever merges second rebases, runs `bash tools/man-embed.sh` and `bash scripts/containers.sh --stamp`. No exclusive resource and no lease.

**Intake questions resolved.** None; intake left none open.

### Footprint

```
files:      .devcontainer/codeo-container.sh, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, tests/cmd-mode.test.sh, tests/codeo-command.test.sh, docs/setting-up.md, docs/container-templates.md, changelog.d/273.md, docs/plans/2026-12-03-local-build-context-273.md
wiki:       none
exclusive:  none
sequenced:  beside #201 — templates/containers.manifest (Q4), docs/setting-up.md and docs/container-templates.md, different sentences (Q7); beside #262 — the manifest and README (Q5), the two docs pages and codeo.1 (Q8); beside #263 — the manifest and README (Q6), the codeo files, the two docs pages and tests/codeo-command.test.sh (Q9)
```



## Log

- 2026-12-03 — Q1-Q6 raised · cost: codeo 1.0.14 · 2m · fable-5-2 98k in + 823k cached / 13k out
- 2026-12-03 — plan approved and written; footprint committed; Q7-Q9 raised from overlap.sh · cost: codeo 1.0.14 · 9m · fable-5-2 104k in + 944k cached / 14k out · sonnet-5-5 123k in + 972k cached / 20k out
- 2026-12-03 — planned: docs/plans/2026-12-03-local-build-context-273.md · cost: codeo 1.0.14 · 11m · fable-5-2 104k in + 944k cached / 14k out · sonnet-5-5 127k in + 1.4M cached / 23k out
