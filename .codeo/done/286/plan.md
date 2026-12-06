# Issue #286 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/286 |
| Branch | `chore/286-release-v1-1-0-once` |
| Owner | kbajpai |
| Updated | 2026-12-06 |

## Where this stands

Planned. All five questions answered, no overlap with any other workflow, no lock taken (no exclusive resource). Next: commit the plan file, then `/codeo:implement`.

## Questions

### Q1 — Which pull request carries the documentation fixes, and in what order?

**Why it matters:** the acceptance criteria want the README and `docs/` to match v1.1.0 before the tag. The release pull request changes only what `prepare` writes, and `release-checklist.md` says it carries no dossier. `publish` also refuses to tag unless `origin/main`'s tip is the release commit, so anything merged after the release PR needs `--commit`.
**Options:**
- (a) *docs first*: this branch's PR (the documentation fixes, with the dossier) merges to `main`; then the release PR is cut from that `main`; then `publish`. Nothing lands after the release commit. Recommended.
- (b) *docs inside the release PR*: put the fixes on `release/v1.1.0` beside `prepare`'s output, as the v1.0.14 plan did for two README corrections. One fewer PR, but the release PR is larger and the fixes are not graded by `/codeo:qc`.
- (c) *release first, docs later*: the tag would ship docs that are wrong. Rejected unless you say otherwise.

**Answer:** (a) docs first: this branch's PR merges, then the release PR is cut from that `main`. (Engineer: "Go with your picks", 2026-12-06.)

### Q2 — Which audit findings go into this change?

**Why it matters:** it sets the number of documentation tasks. Findings are listed in the order of the audit. Proposed scope: every wrong statement (group A) and the omissions a new engineer or a second engineer would hit (group B); the rest filed with `/codeo:issue` as later work.

*Group A, wrong or stale (all verified against the code):*
1. `docs/handoff.md:337` and `docs/skills.md:268` say `/codeo:cleanup` deletes every login's live branches; it covers the caller's own, the one-segment shape and the claim, and notes other logins' branches as `left for <login>`.
2. `docs/quickstart.md:23,117,148`, `docs/container-templates.md:31,144` and `docs/home-checkout.md:120-127,141` name containers, images and volumes without the owner (`codeo-<owner>-home`, `codeo-<owner>-<N>`, `<codename>-gh-<owner>`); quickstart step 2 omits the `cannot tell who you are` failure.
3. `docs/setting-up.md:52-71,136-152` lacks the `ruleset-claims` doctor row and sample line.
4. `docs/setting-up.md:118,131` says 24 written + 1 kept (29 templates now: 28 written + 1 kept).
5. `docs/troubleshooting.md:12` says 17 entries in "During a workflow"; it has 20.
6. `docs/updating.md:204` (`-q` still prints two completion notes) and `docs/updating.md:176-181` (an identical-files run can print completion and plugin lines).
7. `docs/home-checkout.md:135`: the Host column is the pool name when the host service started the container.
8. `docs/setting-up.md:99` and `docs/container-templates.md:224`: local build context only applies to `codeo issue` when the clone is on the issue's branch; `CODEO_CONTEXT` wins.
9. `docs/troubleshooting.md:52` names a `codeo pool` command that does not exist (`codeo serve add|remove|hosts`, prefix `pool:`).

*Group B, omissions:*
- B-a. `docs/troubleshooting.md`: entries for `lock.sh verify` exit 3 (live in another session, `--confirm-live`), for a second `/codeo:init` refused by the claim, and for a refused `lease take` / when to `lease steal`; one sentence in `docs/first-workflow.md`.
- B-b. `docs/updating.md`: after moving to v1.1.0, run `containers.sh --force` then rebuild (seven fragments say so), and what `--force` does not refresh.
- B-c. The host service and pool on the pages a new engineer starts from (`README.md`, `docs/quickstart.md` or `docs/setting-up.md`): a short section linking to the `.devcontainer/README.md` anchors, plus one README paragraph on shared-repository use.
- B-d. `docs/uninstalling.md`: the host side (`codeo serve uninstall`, `serve remove`, the authorized key).
- B-e. Sandbox name-check refusals (`.sbx/codeo-sandbox.sh:430-439`) in `docs/troubleshooting.md`.
- B-f. `docs/container-templates.md` placeholder table rows for `codeo-serve.sh` and `codeo-pool.sh`; `docs/installing.md:54` completions mention.

**Options:** all of group A plus B-a, B-b, B-c, B-d · all of A and B · only group A · other.
**My recommendation:** all of A plus B-a to B-d; B-e and B-f are low-value and go to a filed issue.

**Answer:** All of group A plus B-a, B-b, B-c, B-d; B-e and B-f go to a filed issue. (Engineer: "Go with your picks".)

### Q3 — What should the changelog's `Config schema:` line say?

**Why it matters:** every fragment that names a schema says `none`, so `tools/changelog.sh assemble` writes `Config schema: none`, where every earlier release writes `1 (unchanged)` or `1 (adds …)`. `docs/release-checklist.md` tells the engineer to read that line against the release's real schema, and `docs/updating.md` says a project's config must not be newer than the plugin understands. The schema number is still 1, but `lib/config-keys.tsv` gained `tools`, `tools.[]`, `plugin.sha`, `plugin.allow` and `plugin.allow.[]` since v1.0.14, all optional.
**Options:**
- (a) a fragment naming `Config schema: 1 (adds the optional `tools`, `plugin.sha` and `plugin.allow` keys; a config without them is unchanged)`, as v1.0.12-style sections did. Fragments disagreeing on the line is a refusal, so this means changing the `none` lines in the existing fragments too. Recommended.
- (b) leave `none` as assembled.
- (c) edit `CHANGELOG.md` by hand after `prepare` (not allowed: only `changelog.sh assemble` edits it).

**Answer:** (a) fragments name `Config schema: 1 (adds the optional `tools`, `plugin.sha` and `plugin.allow` keys; a config without them is unchanged)`. (Engineer: "Go with your picks".)

### Q4 — Is a changelog fragment wanted for the documentation fixes themselves?

**Why it matters:** every other change in this release has one, and the section is built from them. A docs-only fix to existing pages adds a bullet but moves no shared state.
**Options:** add `changelog.d/286.md` with one bullet and `Safe to bump mid-workflow: yes` · no fragment (a docs correction is not a change to what v1.1.0 does). Recommended: no fragment.

**Answer:** No fragment for the documentation fixes. (Engineer: "Go with your picks".)

### Q5 — `tests/host-launch.test.sh` fails on the release commit; how is it fixed?

**Why it matters:** the dry run of `prepare v1.1.0` followed by `bash tests/run.sh` in a scratch clone failed one case: `t_readme_documents_the_pool` requires `changelog.d/268.md` to exist and name #268 (`tests/host-launch.test.sh:521-522`), and `prepare` deletes every fragment. `publish` runs the whole suite in a clean clone of the release commit and refuses on any failure, so v1.1.0 cannot be published until this test stops reading a fragment. Every other case passed.
**Options:**
- (a) change the test to look for the pool entry in `CHANGELOG.md` when the fragment is gone (it must still pass before release, when the fragment exists). Ships on this branch's pull request, ahead of the release PR. Recommended.
- (b) drop that assertion; the README check beside it stays.
- (c) put the fix inside the release pull request (not recommended: it changes `tests/`, which `prepare` does not touch, and the checklist says the release PR changes only what `prepare` writes).

This is a change to `tests/`, not to `tools/release.sh`, so it is inside this issue's scope.

**Answer:** (a) the test looks in `CHANGELOG.md` when the fragment is gone. (Engineer: "Go with your picks".)

## Notes

- The `.codeo/overlays/cleanup.md` seed still says the owner slug comes from "your login or of CODEO_OWNER", which the scripts no longer read. The release checklist's `COVERED` list has nine files where one fragment says six. Neither is in scope (out of scope: changing `tools/release.sh` or the checklist); to be filed with `/codeo:issue` once Q2 is answered, not here.
- Later tasks the engineer runs on their own host (`prepare` is run by the engineer per the checklist; `publish`, the tag push and the container rebuild are the engineer's own actions) will be marked `Runs on: the engineer's host`. The lock's `host` is `container`, so whether a command can be neutral across shells is decided at drafting; if a command cannot be, a question about the shell is raised then.

## Outcome

Plan: `docs/plans/2026-12-06-release-v1-1-0-286.md` (unstaged, awaiting your commit). Shape: an executable plan under `docs/plans/`, no standalone reference doc (nothing here is a standing decision).

**Decisions (Q1-Q5, all answered "Go with your picks" = the recommended option):**
- Q1: docs first. This branch's PR (test fix, fragments, documentation fixes, dossier) merges, then the release PR is cut from `release/v1.1.0` off `origin/main`. Rejected: docs inside the release PR; release first. Consequence, my call: Part 2 runs after `/codeo:close`, and the PR says `Refs #286` so the issue stays open until the tag, Release and rebuild are proved.
- Q2: all wrong or stale statements, plus the troubleshooting entries, the "refresh container files" step, the host service and pool paragraphs, the shared-repository README paragraph and the host-side uninstall notes. The rest are promises under `## Notes` of `implement.md`, not filed issues.
- Q3: every fragment with a schema line says `Config schema: 1 (adds the optional tools, plugin.sha and plugin.allow keys; a config without them is unchanged)`.
- Q4: no fragment for the documentation fixes.
- Q5: `tests/host-launch.test.sh` falls back to `CHANGELOG.md` when the fragment is gone (it failed on a dry-run release commit).

**Documentation pages the plan changes:** README.md, docs/handoff.md, skills.md, quickstart.md, container-templates.md, home-checkout.md, setting-up.md, updating.md, troubleshooting.md, first-workflow.md, uninstalling.md.

**Intake questions resolved:** none open at intake.

### Footprint

```
files:      README.md, docs/handoff.md, docs/skills.md, docs/quickstart.md, docs/container-templates.md, docs/home-checkout.md, docs/setting-up.md, docs/updating.md, docs/troubleshooting.md, docs/first-workflow.md, docs/uninstalling.md, docs/plans/2026-12-06-release-v1-1-0-286.md, tests/host-launch.test.sh, changelog.d/*.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-06 — Q1-Q4 raised · cost: codeo 1.0.14 · 6m · fable-5-2 99k in + 1.2M cached / 13k out · sonnet-5-5 516k in + 14.9M cached / 57k out
- 2026-12-06 — Q5 raised (the dry-run suite failed on the release commit) · cost: codeo 1.0.14 · 7m · fable-5-2 99k in + 1.2M cached / 13k out · sonnet-5-5 523k in + 15.7M cached / 59k out
- 2026-12-06 — Q1-Q5 answered ("Go with your picks"); plan drafted to .codeo/286/plan-draft.md, awaiting review · cost: codeo 1.0.14 · 11m · fable-5-2 99k in + 1.2M cached / 13k out · sonnet-5-5 536k in + 16.4M cached / 77k out
- 2026-12-06 — planned: docs/plans/2026-12-06-release-v1-1-0-286.md · cost: codeo 1.0.14 · 12m · fable-5-2 99k in + 1.2M cached / 13k out · sonnet-5-5 550k in + 16.9M cached / 79k out
