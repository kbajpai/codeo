# Issue #273 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/273 |
| Branch | `feat/273-build-dev-container-image-local` |
| Updated | 2026-12-03 |

## Where this stands

Round 1 graded `d851703` (the branch with `origin/main` merged in). The build and the whole suite pass, every criterion is met, and the independent review found nothing blocking. Seven non-blocking findings are recorded; F1 deserves a decision from the engineer after the merge. Verdict: clear, forward to `/codeo:close`.

## Questions

None.

## Notes

- No shared environment is configured: no lease was checked and no environment evidence was read.
- No invariants file and no `wiki` module are configured, and the project's overlay has no further QC rules or documentation rules (`overlay.sh qc invariants-extra` and `qc wiki-rules` both exit 3).

## Outcome

### Round 1 — 2026-12-03

**Sync.** `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`, exit 0. No `Behind:` line.

Graded base: 0082fb8747e79451db5a9e7341181fd74022d345

**Overlap and footprint.** `overlap.sh 273` and `overlap.sh --outside 273` printed nothing, exit 0.

**Diff.** `git diff origin/main...HEAD --stat`: 18 files, 938 insertions, 54 deletions. Under `.codeo/` and `docs/plans/` the files are workflow records. The product files are `.devcontainer/{README.md,codeo,codeo-container.sh,codeo.1}`, their four templates and `templates/containers.manifest`, `docs/{setting-up,container-templates}.md`, `changelog.d/273.md`, `tests/cmd-mode.test.sh` and `tests/codeo-command.test.sh`.

**Scope.** `scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/273/implement.md … changelog.d/273.md … templates/containers.manifest … templates/containers/.devcontainer/codeo …
suite.shell=true
```

**Build.** The suite `shell` has `build` = `true`; it exited 0 (`build exit=0`).

**Suite.** `bash tests/run.sh` on `d851703`: `all cases passed`, `suite exit=0`, no failing file.

**Acceptance criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| Rebuilding inside a clone with an edited Dockerfile uses the edited file. | met | `tests/cmd-mode.test.sh` `home_builds_from_the_dockerfile_beside_the_script` (a `--rebuild` with an edited `Dockerfile` builds from the same directory); `choose_context`, `.devcontainer/codeo-container.sh:171-209`; `codeo home --rebuild` reaches it through `local_checkout`, `tests/codeo-command.test.sh` `home_passes_the_clone_it_was_started_in` |
| With no clone, the build uses the remote and the output says so. | met | `tests/cmd-mode.test.sh` `home_says_the_remote_when_there_is_no_local_checkout` (stderr holds `codeo-container: building codeo-dev:codeo-home from https://github.com/kbajpai/codeo.git#main:.devcontainer (the remote: no local checkout)`) |
| `CODEO_CONTEXT` wins when set. | met | `tests/cmd-mode.test.sh` `codeo_context_wins_over_a_local_checkout`; it is the first branch of `choose_context`, `.devcontainer/codeo-container.sh:174` |
| README and `--help` describe the order of the three sources. | met | the script's header and `--help` ENVIRONMENT (`.devcontainer/codeo-container.sh:12-13`, `:83-86`), `codeo`'s overview, `home` and `issue` helps (`.devcontainer/codeo:155-158`, `:223-226`, `:266-269`), `.devcontainer/codeo.1` ENVIRONMENT, and the README's *Which Dockerfile a build uses* (`.devcontainer/README.md:101-126`); `tests/cmd-mode.test.sh` `docs_readme_states_the_order_of_the_three_sources` |

**Documentation check.** The pages the plan named were changed: `.devcontainer/README.md` (the three variable rows, the new subsection with its flowchart, the build-flow diagram, the public-repository paragraph), `docs/setting-up.md:93`, `docs/container-templates.md:216`, `codeo`'s help text and `codeo.1`. I read each claim against `choose_context` and `local_checkout`: the order, the five reason strings, the stderr format, the reuse of an existing image and `home` building whatever branch the clone is on all match the code. The prose has no issue numbers, "now" or "no longer". The Mermaid flowchart's logic equals the order; no render tool exists here, so the diagram's syntax was read, not rendered. `docs/quickstart.md:173` stays true. Findings F2, F3 and F7 below concern documentation text.

**Independent review.** Dispatched on opus, `QC review:`, over `0082fb8..d851703`, with the four criteria and no account of the change. It ran `tests/cmd-mode.test.sh` and `tests/codeo-command.test.sh` itself (both `all cases passed`). Its verdict, in its words: no Critical issues, all four criteria met, ready to merge with fixes, on one Important finding and six Minor ones. It declined to judge six behaviours, each with a reason; none changes the verdict.

**Findings.**

- F1 — non-blocking, `/codeo:plan`'s. `home` builds from whatever branch the clone has checked out (`.devcontainer/codeo-container.sh:202-205`, the `fresh_only=0` branch). After `gh pr checkout <n>` the clone's `origin` is still this repository, so `codeo home --rebuild` builds the `codeo-home` image from that PR's Dockerfile, and that container mounts the `codeo-gh` and `codeo-git` volumes (`:246-247`). The reviewer rated it Important. The code does what the plan says: Q2's answer was "local for `home` whatever branch the clone is on", and the plan's Decision table and the README say so, so the finding is the plan's, and a change to it is a new plan round. It is not blocking because the engineer chose it knowingly, a developer who runs the script from a checkout already runs that checkout's code, and the output names the source. Worth a decision after the merge; the reviewer's fix is to require the base branch for `home`, as `issue` requires its branch, or at least to name the branch in the reason.
- F2 — non-blocking, `/codeo:implement`'s. The lead-in sentence in `docs/setting-up.md:93`, `docs/container-templates.md:216` and `.devcontainer/README.md:361` says the build uses "a clone with a Dockerfile". For `issue` that holds only on the issue's branch, and for `codeo` only when the clone's origin is this repository; `changelog.d/273.md:5` omits the origin condition. The README subsection states all three conditions.
- F3 — non-blocking, `/codeo:implement`'s. `.devcontainer/README.md:98` says `codeo` sets `CODEO_CHECKOUT`; it always overwrites or unsets it (`t_an_inherited_codeo_checkout_is_dropped`), so a value exported by hand works only when the script is run directly.
- F4 — non-blocking, `/codeo:implement`'s. `.devcontainer/codeo-container.sh:191-193`: with git unusable the reason reads "the local checkout is on git is not usable".
- F5 — non-blocking, `/codeo:implement`'s. `examples/csharp-angular/scripts/host-run.sh:28-30,60` unsets the `CODEO_*` variables that could redirect its run but not `CODEO_CHECKOUT`. The file is outside this plan's footprint by decision.
- F6 — non-blocking, `/codeo:implement`'s. `.devcontainer/codeo-container.sh:183`: `dir=$(cd "$dir" 2>/dev/null && pwd)` captures `cd`'s own output when `CDPATH` is exported and the path is relative; the build then falls back to the remote with the reason "no local checkout". Fix: `CDPATH= cd -- "$dir"`.
- F7 — non-blocking, `/codeo:implement`'s. The example line in the README's new subsection uses `/home/me/codeo/.devcontainer`, a clone at `~/codeo`, a path the docs warn against for `codeo` users.

No finding of my own beyond the reviewer's. No issue was filed. F1 and the unfixed items belong in `/codeo:triage`'s next pass.

**Environment.** None configured; nothing was read or released.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-03 — qc round 1: clear, 7 non-blocking findings · cost: codeo 1.0.14 · 8m · opus-5-5 391k in + 3.4M cached / 21k out · sonnet-5-5 300k in + 677k cached / 2k out
