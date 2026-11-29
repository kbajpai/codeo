# Issue #234 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/234 |
| Branch | `docs/234-release-v1-0-13-once` |
| Updated | 2026-11-29 |

## Where this stands

Round 1 is written: the verdict is **clear, forward to `/codeo:close`**. Nothing is open. Criteria 6 and 7 are `not yet checkable` until the pin pull request merges and the container is rebuilt; `/codeo:close` opens that pull request. Two non-blocking findings are recorded under `## Notes`.

## Questions

None.

## Notes

How this pass reviewed the change: the release reached `main` through #241 before this pass, so `git merge-base origin/main HEAD` is the release commit and the branch's own diff is the pin, the plan and the dossiers. The independent review (`QC review:`, on `opus`) was given the acceptance criteria, the checklist's step 6 and the range from `c3d483f`, never `implement.md`'s account; a first dispatch was stopped before it reported and was run again. It found no Critical issue and two others, both non-blocking, and it confirmed the version moves, the tag, the Release body, the README sentences against the code and `Config schema: 1 (unchanged)`.

Later work, for `/codeo:triage` (no issue number: `/codeo:issue` runs in a home checkout, and this is an issue checkout). File with `/codeo:issue` in a home checkout:
- Later work: the v1.0.13 `Shared state:` line names only the `.codeo/intake/` renames; `intake.sh run-file` now reads a run file's `### Q` line and `## Outcome` (`run_is_open`) and the ledger merge reads the decision column's weak and firm tiers (`merge_ledger`), so an older `intake.sh` on another clone can still let a `deferred` row replace a firmer decision. Say so in a correction fragment for the next release and, if wanted, in the published Release notes (`gh release edit v1.0.13 --notes-file <section>`); the tag is never moved (F1).
- Later work: the README says `archive.sh --undo` runs "on a send-back or a stash" and omits abandon, which un-archives through the same path (`skills/close/SKILL.md`, the abandon step); add it in the `/codeo:close` bullet and its `archive:` Troubleshooting entry (F2).

## Outcome

### Round 1 — 2026-11-29

**Lock and ownership.** `role.sh --check qc` exited 0. `lock.sh verify`: `lock: verified #234 as kbajpai`.

**Sync and scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0; no `also changed on main:` lines).

Graded base: 63de7343fc5e250a053b4cab919bb5d4c689920a

`overlap.sh 234` printed nothing (exit 0). `overlap.sh --outside 234` printed nothing (exit 0). `git diff origin/main...HEAD --stat`: `.codeo/234/{implement,init,plan}.md`, `.codeo/config.json` (1 line), `docs/plans/2026-11-29-release-v1-0-13.md`; 5 files, 402 insertions, 1 deletion.

```
scope: suite shell needed for unclassified paths:
  .codeo/234/implement.md
  .codeo/234/init.md
  .codeo/234/plan.md
  .codeo/config.json
suite.shell=true
```

**Build.** `shell`'s build is `true`: exit 0.

**Suite.** `shell`'s test, `bash tests/run.sh`, on `HEAD`: `all cases passed`. Also in a fresh clone checked out at `63de7343fc5e250a053b4cab919bb5d4c689920a` (`git status --short` empty): `all cases passed`.

**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #233 is closed before the release PR is opened | met | `gh issue view 233`: `CLOSED 2026-11-29T14:23:40Z`; `gh pr view 241`: `createdAt 2026-11-29T15:04:15Z`. |
| 2 | `plugin.json` says `1.0.13`; `## v1.0.13 — <date>` replaces `## Unreleased`; merged through a PR | met | `git show origin/main:.claude-plugin/plugin.json` → `1.0.13`; `origin/main:CHANGELOG.md` has `3:## v1.0.13 — 2026-11-29` and no `## Unreleased`; PR #241 `MERGED` into `main` as `63de734`. |
| 3 | `bash tests/run.sh` in a clean clone of the merged commit ends `all cases passed` | met | The clean clone above, `63de7343fc5e250a053b4cab919bb5d4c689920a`: `all cases passed`. |
| 4 | `git ls-remote --tags origin` lists `v1.0.13` at the merged commit | met | `63de7343fc5e250a053b4cab919bb5d4c689920a	refs/tags/v1.0.13`; no `^{}` line (lightweight). |
| 5 | `gh release view v1.0.13` shows a release for the tag | met | `["v1.0.13","v1.0.13",false,false,"2026-11-29T15:20:31Z"]` (tag, name, draft, prerelease, published). |
| 6 | `plugin.ref` is `v1.0.13`, merged through its own pull request | not yet checkable — the pin is on this branch (`jq -r .plugin.ref .codeo/config.json` → `v1.0.13`) but `origin/main` still has `v1.0.12` and no pull request exists for this branch yet | `/codeo:close` opens it. |
| 7 | After a rebuild or restart, the installed plugin reports v1.0.13 | not yet checkable — `claude plugin list` still shows `codeo@codeo` `Version: 1.0.12` at user and project scope; the rebuild is the engineer's, after the pin merges | Task 12 of the plan. |

**Documentation.** The change moves `README.md` (in the release PR) and `docs/updating.md` (version numbers only). The reviewer and this pass checked every new README sentence against the code: how `codeo update` ends (`cmd_update`), `--help` and the exit-2 usage line, the `archive:` refusals (`scripts/archive.sh`), the per-login run files (`scripts/intake.sh`, `skills/triage/SKILL.md`); none is contradicted. The plan's claim that `.devcontainer/README.md` and `docs/quickstart.md` need no edit holds (they already say it).

**Findings.**
- F1 (non-blocking, `/codeo:implement`'s wording, outside this plan's scope) — `CHANGELOG.md:6`: the `Shared state:` line names only the `.codeo/intake/` renames. `run_is_open` (`scripts/intake.sh:384-391`) and `merge_ledger`'s weak and firm tiers (`scripts/intake.sh:317-341`) read existing forms more strictly, so an older `intake.sh` on another clone can still let a `deferred` row replace a firmer decision. No new on-disk form was added, `Safe to bump mid-workflow: no` already warns, and earlier releases named only the forms they changed (v1.0.10: `none`). Recorded for a correction fragment.
- F2 (non-blocking, `/codeo:implement`'s) — `README.md` (the `/codeo:close` *It writes* bullet and the `archive:` Troubleshooting entry) omits abandon from the paths that un-archive. Nothing it says is false.
- The reviewer's Declined-to-judge list was read: the `t_latest_is_highest_release` ordering stub moved `v1.0.13` to `v1.0.14` (history keeps it one above the latest), the `install.sh` help example moved to `v1.0.13`, the `tests/quickstart.test.sh` case now asserts a `(#233).` bullet plus `codeo(1)` through `changelog.sh cat` (not weaker), and the `.TH` date already equals the release date; each stands.

**Issues filed this pass:** none (see `## Notes`).

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-11-29 — round 1: build, suite, clean clone, criteria, QC review · verdict clear · cost: 10m · opus-5-5 435k in + 7.9M cached / 34k out · sonnet-5-5 217k in + 988k cached / 4k out
