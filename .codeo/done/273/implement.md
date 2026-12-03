# Issue #273 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/273 |
| Branch | `feat/273-build-dev-container-image-local` |
| Updated | 2026-12-03 |

## Where this stands

All six tasks of `docs/plans/2026-12-03-local-build-context-273.md` are done, reviewed and committed, and the branch has `origin/main` merged in (it brought #263). `bash tests/run.sh` passes on the merged tree. Next: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-03 — every subagent ran on sonnet (`models.subagent` unset), one implementer and one reviewer per task, a fix round on tasks 2 and 5, and one final whole-branch review with one fix wave and its scoped re-review.
- 2026-12-03 — no shared environment is configured, so no lease was taken and nothing was deployed.

## Outcome

**Built.**
- Task 1: `.devcontainer/codeo-container.sh` picks the build context with `choose_context`: `CODEO_CONTEXT`, then the local checkout's `.devcontainer` (a `Dockerfile` there, `CODEO_REPO_URL` not set, and for `issue` the clone on the issue's branch), then the remote. It prints `codeo-container: building <image> from <source> (<reason>)` on stderr when it builds. Seven new cases in `tests/cmd-mode.test.sh`, which now runs the script from a scratch copy. (`8a41559`)
- Task 2: the same change in `templates/containers/.devcontainer/codeo-container.sh`, stamp raised, manifest restamped; the checked-in script's stamp raised to match. (`db2ccff`, `6844bb2`)
- Task 3: `codeo` computes the clone it was started in (`local_checkout`, origin compared by `owner/repo`) and exports it as `CODEO_CHECKOUT` for the container kind, unsetting it otherwise. Six new cases in `tests/codeo-command.test.sh`. (`5d8064d`)
- Task 4: `codeo`'s help text and `codeo.1` state the order; templates, embedded man page and manifest refreshed. (`b1e1943`)
- Task 5: documentation and the changelog fragment; a fix round for two stale README spots. (`d50bd59`, `fbaa145`)
- Task 6: the whole suite.
- Final fix wave: the `CODEO_REPO_URL` exception and the `CODEO_CHECKOUT` default stated wherever the order is described, a case-insensitive origin match, one assertion and one fence tag. (`a1f2836`)

**Documentation pages changed.** `.devcontainer/README.md` (both `CODEO_CONTEXT` rows, new `CODEO_CHECKOUT` row, the *Which Dockerfile a build uses* subsection with its flowchart, the build-flow diagram and the public-repository paragraph), `docs/setting-up.md`, `docs/container-templates.md`, `codeo`'s help text, `codeo.1`, and `changelog.d/273.md`. `docs/quickstart.md` was left alone, as the plan says.

**Build result.** The configured suite's `build` command is `true`; it exited 0. `bash tests/run.sh` exited 0 with "all cases passed", at `fbaa145` and again on the merged tree (`c49ac54`). Grading is `/codeo:qc`'s.

**Merge of `origin/main` (`c49ac54`).** `origin/main` had moved by `0082fb8`, #263's completions. It changed `.devcontainer/codeo`, `.devcontainer/codeo.1`, their templates, the manifest, `.devcontainer/README.md`, `docs/quickstart.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/updating.md`, `docs/home-checkout.md` and several tests. `codeo`, the README, the docs and the tests merged without conflicts and were re-checked by the full suite. Conflicts: `.devcontainer/codeo.1` and its template (both sides had raised the stamp: main 6, this branch 4) and `templates/containers.manifest`. Resolved by keeping both sides' text, setting the merged page's stamp to 7 and the merged `codeo`'s to 8 (neither side's content is the merged content), running `tools/man-embed.sh` and `scripts/containers.sh --stamp`, and `scripts/containers.sh --check`, which passes. `overlap.sh 273` and `overlap.sh --outside 273` print nothing.

**Deviations from the plan.**
- The checked-in `.devcontainer/codeo-container.sh`, `codeo` and `codeo.1` carry the same `codeo-template` stamp as their templates, and the drift check fails otherwise; the plan said only the templates' stamps are raised. The checked-in copies' stamps were raised too (final: `codeo-container.sh` 3, `codeo` 8, `codeo.1` 7).
- `t_issue_with_branch` asserted that git is never called; it now asserts that no clone, `for-each-ref` or fetch runs, because `local_checkout` runs `git rev-parse` and `git remote get-url`.
- The test checkout directory in `tests/cmd-mode.test.sh` is `$cm_dir/checkout`, not `clone` as the plan says: the docker stub treats `$cm_dir/clone` as its "clone exists" marker.
- Two existing cases in `tests/cmd-mode.test.sh` that assert exact stderr now expect the `building` line first.
- The sequence diagram and the public-repository paragraph in `.devcontainer/README.md` were not in the plan's list; both were wrong after the change and were corrected.
- Not done, by decision: tests for the `(no branch)` and `git is not usable` reasons and for a checkout path with a space; the host in the origin match is ignored; the man page was never rendered, because neither `groff` nor `mandoc` is installed here; the `codeo shell` and `codeo go` helps give only the override sentence.

## Log

- 2026-12-03 — implemented: docs/plans/2026-12-03-local-build-context-273.md, 6 tasks, build ok, suite ok on the merged tree · cost: codeo 1.0.14 · 69m · sonnet-5-5 771k in + 24.2M cached / 134k out
