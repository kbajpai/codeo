# Issue #201 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/201 |
| Branch | `feat/201-add-server-side-backstop-issue` |
| Owner | kbajpai |
| Updated | 2026-12-03 |

## Where this stands

Implement round 4 answers the conflict with `main` (#281); the merge is committed and the build passes. Waiting for `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-03 — the plan's own Task 9 (`bash tools/rulesets.sh apply`, then `check` and `doctor`) runs on the engineer's host after the merge; `/codeo:qc` grades criterion 1 on configuration evidence (plan Q8).

## Outcome

**Plan.** `docs/plans/2026-12-03-server-side-backstop-201.md`, Tasks 1-8, run through `superpowers:subagent-driven-development` with every dispatch on `sonnet`. No shared environment is configured, so no lease was taken and nothing was deployed. `skill:close` stayed leased to #201 from `/codeo:plan`.

**What was built.**
- Task 1 (935e3c5): `.github/CODEOWNERS`, the four ruleset files in `.github/rulesets/`, `tools/rulesets.sh` (`check`, `apply`), `tests/rulesets.test.sh`.
- Task 2 (a7b00b1, bd17411): `.github/workflows/qc-verdict.yml`, a `pull_request_target` workflow that runs the base branch's `scripts/qc-verdict.sh` and fetches the head as data, with the token passed to the fetch alone.
- Task 3 (84bfa7a): `doctor` rows `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, and the integration-id check inside `ruleset`.
- Task 4 (939fc3e, 0d81841): `.devcontainer/scripts/plugins.sh` reads `plugin.allow` from origin's default branch, accepts `vN.N.N` or a 40-hex ref, checks `plugin.sha`, matches the repo exactly and fails closed when the base cannot be fetched or read; keys `plugin.allow`, `plugin.sha`; template stamp 3 and manifest.
- Task 5 (ea857ed): `doctor`'s `plugin-allow` row, `codeo_pin_sha`, `setup --containers` writes `plugin.sha` with the ref it writes; shared fixture `tests/plugin-allow.tsv`.
- Task 6 (ebbf2e0, fa6b08a): `/codeo:close` treats a ruleset refusal of the branch deletion as not a failure (admin command printed, lock released); `skills/doctor/SKILL.md` names the new rows.
- Task 7 (6aeae03, 8a05cae): documentation, the example's accepted-failure pattern (narrow `plugin-allow: cannot read origin/...` alternative), `changelog.d/201.md`.
- Task 8: the whole suite and `containers.sh --check` green on the head; the whole-branch review came back clean (0 Critical, 0 Important).

**Documentation pages changed.** `docs/configuration.md`, `docs/release-checklist.md`, `docs/handoff.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/skills.md`, `skills/doctor/SKILL.md`, `skills/close/SKILL.md`, `changelog.d/201.md`.

**Build result.** The shell suite's build is `true`: exit 0. Full suite: `bash tests/run.sh` exits 0 and `bash scripts/containers.sh --check` exits 0, both run on the head after the last commit.

**Deviations from the plan, and why.**
- Task 2 step 4 asked for `bash scripts/qc-verdict.sh origin/main HEAD` to exit 0 locally; it exits 1 while `.codeo/201/` is a live dossier, which is the script failing closed by design. The proof used is `bash tests/run.sh rulesets`. This is a plan defect, not a code defect.
- Test files the plan's File Structure does not name were edited, because the new rows and keys moved them: `tests/init.test.sh` (counts), `tests/env.test.sh` (header regex), `tests/readme.test.sh` (known keys, doctor check list), `tests/example.test.sh` (a case pinning the example's regex), `tests/containers.test.sh` (the setup pin cases live there, not in `setup.test.sh`), and the new `tests/plugin-allow.tsv`. **The footprint in `plan.md` does not list these six paths; `/codeo:qc` or a `/codeo:plan` round has to add them to `files:` or `qc-verdict` will name them.**
- `examples/csharp-angular/scripts/host-run.sh` accepts one `plugin-allow` failure, `cannot read origin/<branch>:.codeo/config.json`: the example's wizard runs before the first push, so the base has no config yet. Any other `plugin-allow` failure stays fatal.
- The plan said `setup` writes `plugin.sha` and `doctor` validates its format; `plugins.sh` also verifies it against the tag. A 40-hex `plugin.ref` combined with `plugin.sha` is accepted by `doctor` and refused by `plugins.sh`; setup never writes that combination.
- `/codeo:cleanup` was not changed, as the plan's Q2 note records.

**Base branch.** Step 2a merged `origin/main` (one commit) before any task.

**Rulings I made.**
- T6 does not edit `docs/skills.md`; Task 7 does, to avoid two edits to one paragraph. Cost if wrong: none.
- Task 2's local `qc-verdict.sh` run is not a valid proof while the dossier is live; the proof is `bash tests/run.sh rulesets`. Cost if wrong: none; the workflow is exercised by CI on the next pull request.
- Task 4's two security-hardening findings (exact repo membership against a newline injection; fail closed on a failed fetch) were fixed in a follow-up dispatch before Task 5, because Task 5 copies the rule into `doctor`. Cost if wrong: one small extra commit.
- `docs/handoff.md:70` ("a release or deletion that failed keeps it") moved to Task 7's brief, its file, rather than Task 6's. Cost if wrong: none.

**Parked Minors, none blocking** (the final review triaged each as "leave"): `tools/rulesets.sh check` matches context names by substring and does not check the CODEOWNERS owner; `ruleset-branches` needs deletion and non-fast-forward in one ruleset and an exact glob, and does not paginate past 30 rulesets; `doctor` is stricter than `plugins.sh` on a null or empty `plugin.sha` and on non-string repo or ref; a half pin prints `ok plugin-allow: not pinned` (the `containers` row flags it); the `plugin-allow` message reads `origin/HEAD` when it is unset, with no `git remote set-head origin -a` hint. New, from the final review: `/lib/version.sh` and `/scripts/inflight.sh` are sourced or called by `overlap.sh`, which the base's `qc-verdict.sh` runs, but are not in `.github/CODEOWNERS` or `tools/rulesets.sh`'s required paths; add both before relying on the backstop (cheap, not merge-blocking).


### Round 2 — 2026-12-03

(send-back from qc.md round 1)

**What the round answers.** QC round 1 sent the change back for F1 and F2 (both blocking); each was checked against the code first, and both held.

**Fixed.**
- F1 (e4438c5): `docs/handoff.md` and `changelog.d/201.md` now say the new `pull_request_target` workflow runs the base branch's script and that `ci.yml`'s head-run `qc-verdict` job stays until a follow-up removes it, so the guarantee holds once it is gone.
- F2 (7c7853c): `plugins.sh` asks for `refs/tags/<ref>` and `refs/tags/<ref>^{}` and prefers the peeled commit, as `codeo_pin_sha` does; a 40-hex `plugin.ref` must equal `plugin.sha` with no lookup; an offline lookup says `the tag <ref> could not be looked up`. `doctor`'s `plugin-allow` applies the same rule; `tests/plugin-allow.tsv` gained a fifth `plugin.sha` column and two rows; the stub `git ls-remote` in `tests/devcontainer.test.sh` now matches exact refnames as real git does, with an annotated-tag case accepted on the commit and refused on the tag object (checked against a real annotated tag in a scratch repo). The template stamp is 4 and `templates/containers.manifest` is re-stamped.
- F5 (7006c48, 68ec42f): the single-collaborator lockout sentence is in `docs/configuration.md` and `docs/troubleshooting.md`.
- F6 (6c9b2aa): `.github/CODEOWNERS` and `tools/rulesets.sh`'s `required_paths` gain `/lib/version.sh`, `/scripts/inflight.sh`, `/hooks/`, `/.claude/settings.json`, `/.claude-plugin/` and `/install.sh`.
- F7, partly (7c7853c, 30e3d51): `plugins.sh`'s header no longer says a refusal uninstalls codeo, and `skills/close/SKILL.md` step 14 says the deletion refusal is expected only for a non-admin closer.
- Stale pages the scoped re-review found: `docs/troubleshooting.md`, `docs/skills.md`, `docs/configuration.md` and `docs/handoff.md` name the commit-pin rule, the two new refusal reasons and the conditional close wording.

**Documentation pages changed.** `docs/handoff.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `skills/close/SKILL.md`, `changelog.d/201.md`.

**Build result.** The shell suite's build is `true`: exit 0. After the last commit `bash tests/run.sh` exits 0 ("all cases passed") and `bash scripts/containers.sh --check` exits 0.

**Not done, and why.**
- F3 (`doctor` resolves the base config from `origin/HEAD` without fetching; `plugins.sh` also fetches and asks origin): left. It needs a decision on whether `doctor` may fetch, and no acceptance criterion depends on it.
- F4 (no `doctor` row for the `release tags` ruleset or for CODEOWNERS existence): the plan chose these rows; `/codeo:plan`'s.
- F7's remainder: `"plugin.sha": ""` still fails in `doctor` and is treated as unset by `plugins.sh` (fail-safe); `ruleset-bypass` ignores `exempt`; `ruleset-branches` ignores `ref_name.exclude`; `rulesets.sh check` matches contexts by substring; the workflow's trigger omits `edited`.
- F8: the six test paths remain outside `plan.md`'s footprint; `/codeo:plan` amends `files:`.

**Review.** The fixes were made by one sonnet subagent and checked by a scoped sonnet re-review (fixes sound, no Critical or Important). Rulings: F3, F4 and the F7 remainder were parked rather than fixed, cost if wrong: a later issue.


### Round 3 — 2026-12-03

(send-back from qc.md round 2)

**Plan.** `docs/plans/2026-12-03-server-side-backstop-201.md`, Round 2 block, Tasks 10-16, run through `superpowers:subagent-driven-development` (every dispatch on `sonnet`). No shared environment is configured, so nothing was deployed. `skill:doctor` is leased to #201 from `/codeo:plan`.

**What was built.**
- Task 10 (2f83d70): the three unlisted `plugins_*` tests are listed in `tests/devcontainer.test.sh`, and a case `every_plugins_test_is_listed` fails any unlisted one (qc F2).
- Task 11 (ace0fe8): `plugin.ref` is a `vN.N.N` tag only in `plugins.sh` and `doctor`; `tests/plugin-allow.tsv` holds the commit-ref refusals; the existence check before `marketplace remove` runs for every pin; template stamp 5 (qc F4, F5).
- Task 12 (1d2998e): `doctor` resolves the tag with `codeo_pin_sha` and fails a `plugin.sha` that does not match (`ok … cannot verify` when the lookup fails); `tools/release.sh prepare` removes `plugin.sha`; `docs/updating.md`, the `plugin-pin` message and the other pages say it moves with the ref (qc F3).
- Task 13 (3cc6a6f, 59a1c96): `issue-branches.json` covers `chore/**`; `doctor`'s `ruleset-branches` requires `chore` plus each `labelTypes` value (the defaults for an absent or empty map), matched by exact string (qc F1).
- Task 14 (f97a2e1): a `ruleset-tags` row and a CODEOWNERS-file check in `ruleset-review`; `doctor` prints nineteen rows (qc F6).
- Task 15 (70788d0): every owner merge is a recorded bypass while there is one collaborator; `docs/configuration.md` lists the new checks (qc F9).
- Whole-round review fixes (7dd27b3): the schema comment in `lib/env.sh` says a tag only, and `release prepare` dies when `plugin.sha` cannot be removed.

**Documentation pages changed.** `docs/updating.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/handoff.md`, `docs/release-checklist.md`, `docs/setting-up.md`, `docs/container-templates.md`, `skills/doctor/SKILL.md`, `skills/close/SKILL.md`, `changelog.d/201.md`.

**Build result.** The shell suite's build is `true`: exit 0. `bash tests/run.sh` exits 0 ("all cases passed") on the tree at 70788d0; the two later edits (a comment and a `|| die`) were checked with `bash tests/run.sh env`, `release` and `readme`, each `all cases passed`, and `bash scripts/containers.sh --check` exits 0. Task 16's proof: both of those passed.

**Deviations from the plan, and why.**
- Task 12 changed one of the two `plugin-pin` messages, not both: only the "pin is behind" message tells the engineer to set `plugin.ref`; the other is an install command that moves no pin.
- Task 14 needed no change to `examples/csharp-angular/scripts/host-run.sh`'s pattern (`ruleset(-[a-z]+)?` already accepts `ruleset-tags`); only its comments and `tests/example.test.sh` changed. `docs/skills-inventory.md` and its fixture hash did not change.
- The plan said Task 11 deletes `plugins_refuses_a_commit_ref_that_is_not_plugin_sha`; it did, and added `plugins_refuses_a_commit_ref`.
- A `labelTypes` map with no string values falls back to the defaults in `doctor`, as `branch-name.sh` does (found by Task 13's review).

**Rulings I made.**
- The one stale clause in `docs/skills.md` after Task 11 was folded into Task 12's brief rather than a separate fix round. Cost if wrong: one stale clause between two commits.
- Task 13's scoped re-review was the controller reading the 20-line fix diff, not a new dispatch. Cost if wrong: a missed edge in one jq filter, which the next QC pass would catch.
- The final review's two small findings were fixed directly (7dd27b3) rather than through a fix wave. Cost if wrong: none.

**Parked Minors, none blocking:** `doctor` has no test for a tag ruleset whose `enforcement` is not `active` or for a CODEOWNERS read that fails with something other than 404; an include of `refs/tags/*` does not satisfy `ruleset-tags`; an empty `plugin.sha` is read differently by `doctor` and `plugins.sh`; `doctor` reads a possibly stale `origin/<base>`; `ruleset-bypass` ignores `exempt` and wildcard includes. Round 1's parked list still stands.

**Also changed on origin/main.** None: `sync-main.sh` printed `the branch already contains origin/main`.

### Round 4 — 2026-12-03

(send-back from close.md round 2)

PR #282 conflicted with `main` after #281 (#272, the `tools` check) merged. `sync-main.sh` exited 2 on four files; each was resolved by keeping this branch's text and adding #281's `tools` check, commit a0bbd15:

- `docs/configuration.md`: the doctor-checks sentence keeps the `plugin-allow` and `ruleset-tags` names and adds `tools` (printed only in a dev container, and only when the config lists tools).
- `docs/troubleshooting.md`: the checks summary now reads 22 entries; the config entry keeps this branch's `plugin-allow` and `ruleset-*` skip list.
- `scripts/doctor.sh`: the header `# Checks:` line lists `tools` after `suites`.
- `tests/readme.test.sh`: `known_keys` gains `tools`, `doctor_checks` gains `tools`, and the count wording is twenty-two.

Also changed on `main` and merged cleanly: `.devcontainer/README.md`, `.devcontainer/scripts/devcontainer-start.sh`, `docs/container-templates.md`, `lib/config-keys.tsv`, `lib/env.sh`, `templates/containers.manifest`, `tests/devcontainer.test.sh`, `tests/doctor.test.sh`. None touches this branch's logic beyond the `tools` row.

Build: the `shell` suite's build (`true`) passes. `tests/readme.test.sh`, `tests/doctor.test.sh` and `tests/devcontainer.test.sh` pass after the merge; the full suite is `/codeo:qc`'s. `scripts/doctor.sh` here shows `fail tools: not installed in this container: python3` (#281's check, this container) and the ruleset failures that remain until the owner applies the rulesets.

Deviations: none.

## Log

- 2026-12-03 — implemented: Tasks 1-8 of docs/plans/2026-12-03-server-side-backstop-201.md · cost: codeo 1.0.14 · 164m · sonnet-5-5 1.2M in + 45.4M cached / 261k out
- 2026-12-03 — implemented round 2: QC round 1's F1, F2, F5, F6 and part of F7 fixed (7c7853c..) · cost: codeo 1.0.14 · 23m · sonnet-5-5 148k in + 4.3M cached / 29k out
- 2026-12-03 — implemented round 3: Tasks 10-16 of docs/plans/2026-12-03-server-side-backstop-201.md (answers qc.md round 2) · cost: codeo 1.0.14 · 81m · sonnet-5-5 679k in + 25M cached / 110k out
- 2026-12-03 — implemented round 4: merged origin/main (#281), resolved four conflicts (answers close.md round 2) · cost: codeo 1.0.14 · 3m · sonnet-5-5 22k in + 1.3M cached / 5k out
