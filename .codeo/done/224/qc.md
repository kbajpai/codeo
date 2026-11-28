# Issue #224 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/224 |
| Branch | `feat/224-release-v1-0-12-main` |
| Updated | 2026-11-28 |

## Where this stands

Round 2 is written: the verdict is **clear, forward to `/codeo:close`**. Nothing is open. Round 1 (back to `/codeo:plan`) is below as written; its blocking findings F1 and F2 are fixed in round 2's documentation commits (`171525c`, `d1d906a`). The four non-blocking findings of round 2 are under `## Notes`. Criterion 2 is met on this branch and not in the `v1.0.12` tag; criterion 7 is met when `/codeo:close's pull request merges. The release is shipped and sound (pull request #228 merged as `c6b4deb`, tag `v1.0.12`, the GitHub Release, the plugin at 1.0.12), but two statements the release pull request put in the README are false (F1, F2), so criterion 2 ("every mismatch … is fixed in the release PR") is not met. The tag is never moved, so the fix is a documentation correction on this branch's pull request, and it touches `docs/container-templates.md`, which the footprint does not name; only a new plan round can add that file. F1's wrong claim came from the plan, F2's inverted lead from this workflow's own edit.

## Questions

None.

## Notes

How this pass reviewed the change: the release reached `main` through #228 before this pass, so `git merge-base origin/main HEAD` is the release commit and the branch's own diff is the pin, the plan and the dossiers. The independent review (`QC review:`, on `opus`) was given the acceptance criteria and the range `c6b4deb..HEAD`, and read the release commit's own content for criterion 2, since that is where the README changes live. I re-read every finding against the code before classifying it.

Later work, for `/codeo:triage` (no issue number: `/codeo:issue` runs in a home checkout, and this is an issue checkout). File with `/codeo:issue` in a home checkout:
- Later work: the README omissions Q1 left out (the older ones; the #217 and #207 ones are in the release) as one issue for a later release.
- Later work: `.devcontainer/README.md:106` says the home-directory stop covers "every command that reads the home directory" but omits `go` and a sandbox's `done`; make it match the list in the paragraph at line 290 (F6). File with `/codeo:issue` in a home checkout, or fold it into `/codeo:close`'s pull request.
- Later work: a missing `jq` on the host also surfaces as `codeo-root: no installed codeo@codeo …` for `codeo go` and `codeo done` (`codeo-root.sh` hides it); name that line in Troubleshooting (F7). Reword `changelog.d/224.md` ("listed `open` without saying only a sandbox's `open` stops") and say a container's `open` fails with "is a container" rather than "does not stop" (F8, F9).

## Outcome

### Round 1 — 2026-11-28

**Lock and ownership.** `role.sh --check qc` exited 0. `lock.sh verify`: `lock: verified #224 as kbajpai`.

**Sync and scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0; no `also changed on main:` lines).

Graded base: c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb

`overlap.sh 224` printed nothing (exit 0). `git diff origin/main...HEAD --stat`: `.codeo/224/{implement,init,issue,plan}.md`, `.codeo/config.json` (1 line), `docs/plans/2026-11-28-release-v1-0-12.md`; 6 files, 488 insertions, 1 deletion.

```
scope: suite shell needed for unclassified paths:
  .codeo/224/implement.md
  .codeo/224/init.md
  .codeo/224/issue.md
  .codeo/224/plan.md
  .codeo/config.json
suite.shell=true
```

**Build.** `shell`'s build is `true`: exit 0.

**Suite.** `shell`'s test, `bash tests/run.sh`, on `HEAD`: `all cases passed` (exit 0). Also, in a fresh clone checked out at `c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb`: `git rev-parse HEAD` printed that SHA, `jq -r .version .claude-plugin/plugin.json` printed `1.0.12`, `bash tests/readme.test.sh` ended `all cases passed` and `bash tests/run.sh` ended `all cases passed`.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #223 is closed before the release pull request is opened | met | `gh issue view 223`: `CLOSED 2026-11-28T20:39:37Z`; `gh pr view 228`: `createdAt 2026-11-28T21:21:21Z`. |
| 2 | Every README/code mismatch fixed in the release PR; `bash tests/readme.test.sh` passes | not met | The test passes (clean clone, above). But two statements the release PR wrote are false (F1: `codeo done` "needs neither" `claude` nor `jq`; F2: the clone "is at `~/<codename>`" under a list of conditions that must hold), and F3's twin sentences are still in two pages. The five mismatches the plan named (M1-M5) are otherwise corrected, each checked against the code by the reviewer and me. |
| 3 | `plugin.json` 1.0.12; `## v1.0.12 — <date>` replaces `## Unreleased`, an entry for each of #181, #207, #217, #223; merged through a PR | met | `git show c6b4deb:.claude-plugin/plugin.json` → `1.0.12`; `## Unreleased` count 0; `3:## v1.0.12 — 2026-11-28`; bullets ending `(#181).` 1, `(#207).` 4, `(#217).` 1, `(#223).` 4; `changelog.d/` empty at that commit; merged as #228. |
| 4 | `bash tests/run.sh` in a clean clone of the merged commit ends `all cases passed` | met | The clean clone above, `c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb`: `all cases passed`. |
| 5 | `git ls-remote --tags origin` lists `v1.0.12` at the merged commit | met | `c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb	refs/tags/v1.0.12`; no `^{}` line (lightweight). |
| 6 | `gh release view v1.0.12` shows a release for the tag | met | `["v1.0.12","v1.0.12",false,false,"2026-11-28T21:31:20Z"]`; body's first line `Config schema: 1 (unchanged)`. |
| 7 | `.codeo/config.json` `plugin.ref` is `v1.0.12`, merged through its own pull request | not yet checkable | Met on the branch (`jq -r .plugin.ref .codeo/config.json` → `v1.0.12`; `origin/main` → `v1.0.11`); it is merged by `/codeo:close`'s pull request. |
| 8 | After a dev container rebuild or restart, the installed plugin reports v1.0.12 | met | `claude plugin list` in this session, after the rebuild: `codeo@codeo` `Version: 1.0.12` at `Scope: user` and at `Scope: project`. |

**Rules and footprint.** `overlay.sh qc invariants-extra` exit 3 (no further rules); no invariants file. `overlap.sh --outside 224` printed nothing (exit 0): the branch stays inside its footprint. `plan.md` has no `### Round 2`.

**Documentation.** `overlay.sh qc wiki-rules` exit 3; no wiki module. The branch's own diff moves no page (the pin is configuration). The release commit's pages were checked: `README.md`, `.devcontainer/README.md` and `docs/updating.md`; the findings below are what that check found false.

**Independent review** (`QC review:`, on `opus`, range `c6b4deb..HEAD` plus the release commit's content, given only the acceptance criteria). It said "Ready to merge? With fixes": no Critical; two Important (F1, F2); three Minor (F3-F5). It confirmed M1's command list, M2's 16 + 8 = 24 files, M4's rule close-18 and M5's `lib/extension-points.tsv`, the quoted messages of the three new Troubleshooting entries, the `--approved` text and the `codeo update` script list against the code, and that no test lost an assertion. It declined to judge criteria 7 and 8 (not rebuildable by it) and the lightweight tag; I settled both above.

**Findings.**
- F1 — blocking; plan's. `README.md:306` and `.devcontainer/README.md:148` (at `c6b4deb`) say `codeo go` needs `claude` and `jq` and `codeo done` "needs neither". `codeo done` runs `.devcontainer/scripts/role.sh` (through `home_clone`; `jq` at its line 53, to read `baseBranch`), `codeo-root.sh` (through `plugin_root`) and `cleanup.sh prove` (`jq` at lines 111, 117 and 119), so it needs `jq`, and without it fails with a misleading `not a codeo home checkout` or `could not prove`; only `claude` is `go`'s alone. The plan's M3 row and Task 3 step 4 said `cmd_done` "calls neither" after reading its body alone, and the implementer wrote what the plan said. The release PR therefore replaced a true statement ("both need `claude` and `jq`", true for `jq`) with a false one, and criterion 2 is not met. The release is tagged, so the fix ships on this branch's pull request and the next release's changelog, not in `v1.0.12`.
- F2 — blocking; implement's. `README.md:248` (at `c6b4deb`) reads "**The project's clone is at `~/<codename>`.**" under "Four more conditions decide whether the result works:", where each bold lead is a condition that must hold. It was "is not at" in v1.0.11. The subagent first wrote "is at `~/codeo`", and the controller's restoring edit (`c1bb560`) rewrote the whole lead and kept "is at"; the body still says to keep the clone elsewhere. Fix: restore "is not at `~/<codename>`".
- F3 — non-blocking; plan's (the footprint). M1's old sentence ("makes every `codeo` command stop") is still in `.devcontainer/README.md:290` and `docs/container-templates.md:164`; `.devcontainer/README.md:106` already says `help` and a container's `rm` do not stop. `docs/container-templates.md` is not in the plan's footprint, so a correction needs it added.
- F4 — non-blocking; implement's. `README.md:248` lists `open` unqualified among the commands that stop with "is a git checkout"; `cmd_open` dies with "is a container; open works on sandboxes only" (`templates/containers/.devcontainer/codeo:407`) before it reaches the home directory for a container. Say the sandbox forms of `open`, `rm` and `done`.
- F5 — non-blocking; implement's. The Troubleshooting entry for `codeo go`'s init/verify failure says the headless init "stopped before it pushed the branch" for every symptom; for `jq is not installed`, `claude -p` never ran. Reword the Cause.

No issue was filed by this pass (`/codeo:issue` runs in a home checkout); the one loose end is a `## Notes` line.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-11-28

**Lock and ownership.** `role.sh --check qc` exited 0. `lock.sh verify`: `lock: verified #224 as kbajpai`.

**Sync and scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0; no `also changed on main:` lines).

Graded base: c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb

`overlap.sh 224` printed nothing (exit 0); `overlap.sh --outside 224` printed nothing (exit 0), so the round-2 footprint covers the branch (`plan.md` has a `### Round 2`, so this was blocking). `git diff origin/main...HEAD --stat`: 12 files, 728 insertions, 7 deletions: the `.codeo/224/` dossiers, `.codeo/config.json`, the two plan files, and the round's documentation (`.devcontainer/README.md` 4, `README.md` 6, `docs/container-templates.md` 2, `changelog.d/224.md` 1); no `CHANGELOG.md`, `plugin.json` or `CODEO_VERSION` line.

```
scope: suite shell needed for unclassified paths:
  .codeo/224/implement.md
  .codeo/224/init.md
  .codeo/224/issue.md
  .codeo/224/plan.md
  .codeo/224/qc.md
  .codeo/config.json
  README.md
  changelog.d/224.md
suite.shell=true
```

**Build.** `shell`'s build is `true`: exit 0.

**Suite.** `shell`'s test, `bash tests/run.sh`, on `HEAD` (`6407d30`): `all cases passed` (exit 0); `bash tests/readme.test.sh`: `all cases passed`. In a fresh clone checked out at `c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb`, `bash tests/run.sh`: `all cases passed`.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #223 is closed before the release pull request is opened | met | `gh issue view 223`: `CLOSED 2026-11-28T20:39:37Z`; `gh pr view 228`: `createdAt 2026-11-28T21:21:21Z`. |
| 2 | Every README/code mismatch fixed in the release PR; `bash tests/readme.test.sh` passes | met on this branch, not in the `v1.0.12` tag | `bash tests/readme.test.sh` ends `all cases passed`. On `HEAD`, the five round-1 phrases count 0 in `README.md`, `.devcontainer/README.md` and `docs/container-templates.md` (`needs neither`, `clone is at`, ``makes every `codeo` command stop``, ``Both need `claude` and `jq` ``, `22 written, 1 kept`); `clone is not at` is in `README.md` once and ``` `codeo done` needs `jq` ``` once in each of the two READMEs. The tag's own README keeps the two false sentences (F1, F2 of round 1), because a pushed tag is never moved: the engineer accepted the correction on this branch, reaching `main` with the pin PR (plan Q3), with `changelog.d/224.md` recording it. The independent review traced every changed sentence against the code and found none false. One sentence on a page this diff did not change is false (F6 below, non-blocking). |
| 3 | `plugin.json` 1.0.12; `## v1.0.12 — <date>` replaces `## Unreleased`, an entry for each of #181, #207, #217, #223; merged through a PR | met | `git show c6b4deb:.claude-plugin/plugin.json` → `1.0.12`; `## Unreleased` count 0; `## v1.0.12 — 2026-11-28`; bullets ending `(#181).` 1, `(#207).` 4, `(#217).` 1, `(#223).` 4; merged as #228. |
| 4 | `bash tests/run.sh` in a clean clone of the merged commit ends `all cases passed` | met | The fresh clone above at `c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb`: `all cases passed`. |
| 5 | `git ls-remote --tags origin` lists `v1.0.12` at the merged commit | met | `c6b4deb0b5d5ac9e9cc9d97dc2261eaf12fef8cb	refs/tags/v1.0.12`; no `^{}` line (lightweight). |
| 6 | `gh release view v1.0.12` shows a release for the tag | met | `v1.0.12	v1.0.12	false	false` (tag, name, draft, prerelease). |
| 7 | `.codeo/config.json` `plugin.ref` is `v1.0.12`, merged through its own pull request | not yet checkable | Met on the branch (`jq -r .plugin.ref .codeo/config.json` → `v1.0.12`; `origin/main` → `v1.0.11`); it is merged by `/codeo:close`'s pull request. |
| 8 | After a dev container rebuild or restart, the installed plugin reports v1.0.12 | met | `claude plugin list` in this session: `codeo@codeo` `Version: 1.0.12` at user scope and at project scope. |

**Rules and footprint.** `overlay.sh qc invariants-extra` exit 3 (no further rules); no invariants file.

**Documentation.** `overlay.sh qc wiki-rules` exit 3; no wiki module. The three pages changed this round were checked against `templates/containers/.devcontainer/codeo`, `codeo-root.sh`, `cleanup.sh` and `skills/*`; the added sentences are in the present tense with no issue number and no "now" (`grep` for `#224`, `no longer` and ` now ` in the three pages printed nothing). The reviewer ran the container's `codeo` with a git checkout at `~/<codename>` and confirmed which commands stop (`default`, `list`, `update`, `shell`, and a sandbox's `open` and `rm`) and which do not (`help`, `--version`, a container's `open`), matching the three pages.

**Independent review** (`QC review:`, on `opus`, range `c6b4deb..HEAD`, given only the acceptance criteria). It said "Ready to merge? With fixes": no Critical; one Important (F6), three Minor (F7-F9). It confirmed the corrected command lists, "`codeo done` needs `jq`", the "is not at" lead, and that `changelog.d/224.md` fits the fragment form.

**Findings.**
- F1 (blocking in round 1) — fixed by `171525c` (`codeo done` needs `jq`, in `README.md` and `.devcontainer/README.md`), re-checked against `home_clone`, `plugin_root`, `codeo-root.sh` and `cleanup.sh prove`.
- F2 (blocking in round 1) — fixed by `d1d906a` (the lead reads "is not at `~/<codename>`").
- F3, F4, F5 (non-blocking in round 1) — fixed by `d1d906a` (the twin sentences in `.devcontainer/README.md` and `docs/container-templates.md`, `open` qualified to its sandbox form) and `c0f6834` (the `codeo go` troubleshooting cause).
- F6 — non-blocking; plan's. `.devcontainer/README.md:106` says the stop "covers every command that reads the home directory: `home`, `issue`, `shell`, `list`, `default`, `update`, and `rm` or `open` of a sandbox"; `go` (`home_dir` at the template's `cmd_go`) and a sandbox's `done` also stop, so "every command" is false and the page now has two lists, one of them wrong. The sentence was written before this branch and round 2's plan named no task for it (the implementer reported it as a plan gap); the criterion concerns `README.md`. It is not blocking, and a one-clause fix belongs in the next release or `/codeo:close`'s pull request.
- F7 — non-blocking; implement's. `README.md:542-544`: a missing `jq` makes `codeo go` stop before the headless run, as written, but unless `CODEO_ROOT` is set a host without `jq` fails earlier, because `plugin_root` runs `codeo-root.sh`, whose `jq … 2>/dev/null || true` (line 36) reads a missing `jq` as no registry entry, so the reader sees `codeo-root: no installed codeo@codeo … install it or set CODEO_ROOT`. Nothing written is false; the symptom a reader meets is missing.
- F8 — non-blocking; implement's. `changelog.d/224.md` says the README "listed `open` among the commands that stop"; the corrected text lists `open` in its sandbox form, so the error was listing it unqualified. A later reword.
- F9 — non-blocking; implement's. "A container's `rm`, `open` and `done` do not" stop is true only of the checkout message: a container's `open` always fails with "is a container; open works on sandboxes only". A later reword.

No issue was filed by this pass (`/codeo:issue` runs in a home checkout); the findings are `## Notes` lines.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-11-28 — round 1: build and suites pass on the branch and in a clean clone of `c6b4deb`; criteria 1, 3-6 and 8 met, 7 not yet checkable, 2 not met (F1, F2); back to `/codeo:plan` · cost: 7m · opus-5-5 402k in + 5.1M cached / 23k out · sonnet-5-5 37k in + 850k cached / 7k out
- 2026-11-28 — round 2: build and suites pass on the branch and in a clean clone of `c6b4deb`; criteria 1-6 and 8 met, 2 on this branch not in the tag, 7 not yet checkable; four non-blocking findings; clear, forward to `/codeo:close` · cost: 4m · opus-5-5 464k in + 2.8M cached / 13k out · sonnet-5-5 27k in + 775k cached / 2k out
