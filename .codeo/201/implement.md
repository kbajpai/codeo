# Issue #201 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/201 |
| Branch | `feat/201-add-server-side-backstop-issue` |
| Owner | kbajpai |
| Updated | 2026-12-03 |

## Where this stands

Round 1 is built and waits for `/codeo:qc`: Tasks 1-8 of the plan are done and reviewed. The build passes (`true`, exit 0) and the whole suite passes (`bash tests/run.sh` exit 0, `bash scripts/containers.sh --check` exit 0). Task 9 is the engineer's own step after the merge and is not part of this branch.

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

## Log

- 2026-12-03 — implemented: Tasks 1-8 of docs/plans/2026-12-03-server-side-backstop-201.md · cost: codeo 1.0.14 · 164m · sonnet-5-5 1.2M in + 45.4M cached / 261k out
