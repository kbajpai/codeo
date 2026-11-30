# Issue #251 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/251 |
| Branch | `feat/251-release-v1-0-14-main` |
| Updated | 2026-11-30 |

## Where this stands

Round 1 is clear: forward to `/codeo:close`. Criteria 1-5 hold on `main` and GitHub; 6 and 7 cannot be checked until this branch's pull request merges and you rebuild the container. Two non-blocking README wording findings (F1, F2) are recorded for `/codeo:triage`.

## Questions

None.

## Notes

- Later work, no issue yet (collected by `/codeo:triage`): the sentence in `README.md` that says when a usage error prints `Try 'codeo --help'` (F1 below) names `help` as a command with no help page, which is wrong, and leaves out `--version` and `-h` with extra arguments; `.devcontainer/README.md:135` has the accurate list. File it with `/codeo:issue`; the fix ships in a later release.
- Later work, no issue yet: the same sentence says a usage error is followed by the `Try` line without saying that `short_usage` can print one more `codeo: <message>` line after it (F2 below).
- The reviewer's own scoping note: the two findings concern a sentence that is already on `main` through release PR #254, not this branch's diff (which is the pin, the plan and the dossier).

## Outcome

### Round 1 — 2026-11-30

**Lock and ownership.** `role.sh --check qc` exited 0. `lock.sh verify`: `lock: verified #251 as kbajpai`.

**Sync and scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0; no `also changed on main:` lines).

Graded base: ff7d6907466c28dcc04e0b629932a3e07273ce04

`overlap.sh 251` printed nothing (exit 0). `overlap.sh --outside 251` printed nothing (exit 0). `git diff origin/main...HEAD --stat`: `.codeo/251/{implement,init,issue,plan}.md`, `.codeo/config.json` (1 line), `docs/plans/2026-11-30-release-v1-0-14.md`; 6 files, 451 insertions, 1 deletion.

```
scope: suite shell needed for unclassified paths:
  .codeo/251/implement.md
  .codeo/251/init.md
  .codeo/251/issue.md
  .codeo/251/plan.md
  .codeo/config.json
suite.shell=true
```

**Build.** `shell`'s build is `true`: exit 0.

**Suite.** `shell`'s test, `bash tests/run.sh`, on `HEAD` (`3f23836`): `all cases passed`. Also in a fresh clone of `https://github.com/kbajpai/codeo.git` checked out at `ff7d6907466c28dcc04e0b629932a3e07273ce04`: `jq -r .version .claude-plugin/plugin.json` → `1.0.14`; `bash tests/run.sh` → `all cases passed`.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | `plugin.json` says `1.0.14`; `CHANGELOG.md` has `## v1.0.14 — <date>` built from the fragments, fragments removed, merged through a PR | met | PR #254 `MERGED` into `main` as `ff7d690`; `git show origin/main:.claude-plugin/plugin.json` → `1.0.14`; `git show ff7d690:CHANGELOG.md` has `3:## v1.0.14 — 2026-11-30` above `40:## v1.0.13 — 2026-11-29`; `git ls-tree --name-only ff7d690 changelog.d/` prints nothing. |
| 2 | The README matches what `/codeo:doctor` and `/codeo:meta` print | met | `bash scripts/doctor.sh --markdown` prints the `Check | Status | Detail` table the README (`:216-232`) shows; the README's example checks match the check names and detail strings in `scripts/doctor.sh` (the reviewer compared each); `bash scripts/doctor.sh --bogus` → `usage: doctor.sh [--markdown]`, exit 2, as README `:232` says; `bash scripts/meta.sh` prints the `Fact | Value | Likely stale` table with ⚠️ on Host OS, Engine, LAN IP and Wi-Fi and the snapshot note, as README `:304` describes; `bash tests/readme.test.sh` → `all cases passed` (the reviewer's run). |
| 3 | `bash tests/run.sh` in a clean clone of the merged commit ends `all cases passed` | met | The clean clone above, `ff7d6907466c28dcc04e0b629932a3e07273ce04`: `all cases passed`. |
| 4 | `git ls-remote --tags origin` lists `v1.0.14` at the merged commit | met | `git ls-remote --tags origin v1.0.14 'v1.0.14^{}'` → `ff7d6907466c28dcc04e0b629932a3e07273ce04	refs/tags/v1.0.14`; no `^{}` line (lightweight). |
| 5 | `gh release view v1.0.14` shows a release for the tag | met | `["v1.0.14","v1.0.14",false,false,"https://github.com/kbajpai/codeo/releases/tag/v1.0.14"]` (tag, name, draft, prerelease, url); marked Latest above v1.0.13. |
| 6 | `plugin.ref` is `v1.0.14`, merged through its own pull request | not yet checkable — the pin is on this branch (`jq -r .plugin.ref .codeo/config.json` → `v1.0.14`) but `origin/main` still has `v1.0.13` and no pull request exists for this branch yet | `/codeo:close` opens it. |
| 7 | After a rebuild or restart, the installed plugin reports v1.0.14 | not yet checkable — `claude plugin list` still shows `codeo@codeo` `Version: 1.0.13` at user and project scope; the rebuild is the engineer's, after the pin merges | Task 10 of the plan; `.devcontainer/scripts/plugins.sh` reads `plugin.ref` and checks the tag exists before it replaces codeo (the tag does). |

**Documentation.** The release moved `README.md` (two sentences) and `docs/updating.md` (version numbers only), both in #254. The reviewer and this pass checked each new README sentence against the code: doctor's flag, exit statuses and bad-flag exit 2 (`scripts/doctor.sh`), and the usage-error line (`short_usage`, run against nine bad invocations by the reviewer). The doctor sentence is true. The usage-error sentence has the two wording gaps in F1 and F2; nothing else is untrue. `.claude/settings.json` has no `extraKnownMarketplaces`, so there is no second pin to move.

**Findings.**
- F1 (non-blocking, `/codeo:implement`'s wording) — `README.md:316` says `Try 'codeo --help'` appears "when the command has no help page of its own: an unknown command, none, or `help`". `help` has its own page (`bash templates/containers/.devcontainer/codeo help help` prints `NAME  codeo help - show help…`, exit 0); `short_usage` gives `help` the generic line because a bad `help` call (`help rm x`, run: `Try 'codeo --help'`) has no single command to name. The list also leaves out `--version` and `-h` with extra arguments. The implementer shortened `.devcontainer/README.md:135`'s accurate wording ("… or `--version`, which is not a command, or `help` followed by extra words"). The behaviour the sentence describes is right and the plan said to match line 135; only the stated rule is off. It is on `main` since #254, so it ships with v1.0.14 and is fixed in a later release.
- F2 (non-blocking, `/codeo:implement`'s) — `README.md:316` says the `Try` line follows the usage; `short_usage` can print one more `codeo: <message>` line after it (`.devcontainer/README.md:130`). An omission, not a falsehood.
- The reviewer's Declined-to-judge list was read: criteria 3, 6 and 7 are settled by this pass's own commands above; the `plugin-pin` note (it passes from a checkout and fails against the installed 1.0.13 until the rebuild) is explained in `implement.md`; the accuracy of the 30 changelog bullets is the assembly tool's output, verified byte-identical to a fresh run by the task reviewer; `meta.sh`'s "Host that created this container" heading in a sandbox predates this change; the plan's O2-O5 omissions were left out by the engineer's choice (plan Q1).

**Issues filed this pass:** none (see `## Notes`).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-11-30 — round 1: build, suite, clean clone, criteria, QC review · verdict clear · cost: 8m · opus-5-5 335k in + 3.6M cached / 15k out · sonnet-5-5 239k in + 26k cached / 498 out
