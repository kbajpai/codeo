# Issue #735 — implement

| | |
|---|---|
| Issue | [#735](https://github.com/kbajpai/codeo/issues/735) |
| Branch | `docs/735-docs-complete-doctor-warning-rows` |
| Updated | 2026-12-30 |

## Where this stands

Both plan tasks are done and reviewed. Next: `/codeo:qc`.

## Questions

None.

## Notes

- Follow-up issue to file: `docs/troubleshooting.md` leaves out ⚠️ cases in its `image`, `host-service`, `git-identity` and `commit-signing` entries; the `host-service` sentence in `docs/skills.md` omits the working-tree-differs case too. `/codeo:issue` refuses in this checkout.
- The `plugin.sha` follow-up under `plan.md`'s Notes also covers the `plugin-pin` message text quoted in `docs/troubleshooting.md` and the stale comment in `scripts/doctor.sh`; which behavior is intended (`plugins.sh` was not checked) is part of it.

## Outcome

- **Built:** both tasks of `docs/plans/735-doctor-warning-rows.md`, in commits `45ba2a33`..`2b23fd01`.
- **Documentation pages changed:** `docs/skills.md`, `docs/troubleshooting.md`, `CONTRIBUTING.md`; new `changelog.d/735.md`. No code changes.
- **Build:** every configured suite's `build` command (`true`) exits 0. The Task 2 subagent ran `bash tests/run.sh` to `all cases passed` at `0c778797`; after the last wording commit only `links`, `skills-doc` and `readme` ran.
- **Deviations from the plan's verbatim text**, each because the text did not match `scripts/doctor.sh` or `tests/run.sh`:
  - both `git-identity` phrases in `docs/skills.md` now exclude the cases the script reports `ok`;
  - the **plugin-allow** remedy names origin's default branch (not `baseBranch`), says `set-head` needs no network, and names what is left unchecked; the older `cannot read` remedy in that entry names the default branch too;
  - the `CONTRIBUTING.md` sentence also names `env -i`.

## Log

- 2026-12-30 — implemented Tasks 1-2 with subagent review · cost: codeo 1.14.0 · 10m · sonnet-5-6 536k in + 10.5M cached / 50k out · time: model 9m41s · tools 0m03s · network 0m00s · engineer 0m00s · idle 0m00s · wall 9m44s · on macos-arm64
