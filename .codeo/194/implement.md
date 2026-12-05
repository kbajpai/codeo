# Issue #194 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/194 |
| Branch | `feat/194-make-codeo-safe-several-engineers` |
| Updated | 2026-12-05 |

## Where this stands

Implemented: every task of `docs/plans/2026-12-05-verify-multi-engineer-safety-194.md` that runs in this session is built, reviewed and committed, and the build passes. Next: `/codeo:qc`. Task 15 is the engineer's own host step after the pull request merges; Task 16's three issues are promised work under Notes, to file from the home checkout.

## Questions

None open.

## Notes

- Task 16 promised work, to file with `/codeo:issue` in the home checkout, which the role check here refuses: (a) remove the legacy fallbacks (no-owner pass in `lock.sh verify`, an unlabelled container or volume, a lease `by:` email match, a draft name with no dot) after v1.1.0; (b) the default repository `kbajpai/codeo` in `codeo-track.sh`, `codeo-container.sh` and `codeo-sandbox.sh`; (c) the deferred multi-engineer findings from the child dossiers (#196 F22, F25, F27, F28, F31, F33, F35, F37, F38; #198 F2-F6; #199 F4, F8-F13, C9, C10, C14; #197 F2, the tracking comment's missing compare-and-swap; `board.sh set` without `--from`), plus the `skills/cleanup/SKILL.md` wording for the `left for <login>: <branch>` and unreadable-login note rows, and the `skills/close`, `skills/implement` and `skills/plan` steps that tell a hosted web session to run `lease release-all` and `lease wait`, which it is now refused (it fails closed; the way out is the held override, or rewording those steps).
- Also to file: `codeo`'s `container_read` uses `local -A found=()`, an associative array that macOS bash 3.2 rejects; it came from main (#268), not this branch, so it is reported, not fixed here.
- Deferred minors from the task reviews, none needing a fix before merge: `inflight`/`qc-verdict` shim fails two git reads together; `queue_rows` and `holder_live` unreadable branches are untested; no test for `board.gateProject` being checked and de-duplicated; `holder()` reads any `cat-file` failure as "no such file"; the `config` troubleshooting entry omits `ruleset-tags` and `ruleset-claims` from the rows it lists as skipped.

## Outcome

Built, in the plan's order, each task reviewed on its own and the branch reviewed as a whole:

- Tasks 1-8: `qc-verdict.sh` refuses when a git read fails; `inflight.sh`/`overlap.sh` fetch every branch; an unreadable lease record refuses every `intake.sh lease` verb; `claim.sh` refuses an empty login and `--release` needs the branch; `lease release-all` and `lease wait` need the issue's verified owner; `github.sh ref put|delete` act only under the caller's login; `cleanup.sh` prints deletes only for the caller's own live branches; an unverified web-session login never satisfies `lock.sh verify` without `--override`.
- Tasks 9-11 (after #268 merged, Q9/Q10): `codeo-track.sh override` records `- <date> — override: <login> over <owner>: "<words>"` in the tracking comment; the container owner is the GitHub login in `codeo`, `codeo-container.sh`, `codeo-serve.sh`, `codeo-pool.sh` and `codeo-sandbox.sh`; `rm`, `shell` and `issue` refuse another owner's container unless `--override "<words>"` is recorded first; `CODEO_OWNER` selects nothing.
- Tasks 12-13: `doctor` checks `issue/**` coverage, the CODEOWNERS paths, rulesets that block codeo's claim and live refs (`ruleset-claims`) and the board's `Status` options.
- Documentation (Tasks 11, 14): docs/handoff.md (the unverified-login override, `Legacy fallbacks`), docs/troubleshooting.md, docs/release-checklist.md, docs/skills.md (the doctor check count), the container man page, `.devcontainer/README.md`, `.sbx/README.md`, changelog.d/194.md.
- Not done here: Task 15 (apply the live rulesets) is the engineer's, on their host, after merge. Task 16 was refused by the role check in this checkout; its three issues are under Notes.

Build: suite `shell`, `build` is `true`, exit 0. Base merged at the start of this round: origin/main (1 commit, #268); also changed on main: docs/release-checklist.md, docs/troubleshooting.md — both re-checked, and this branch's later edits to each sit on the merged text.

Deviations from the plan, each recorded as a ruling:
- The container scripts are rendered and stamped in Tasks 9 and 10, not only in Task 11: the tests run the rendered copies, so neither task could prove itself otherwise. Task 11 kept the documentation and a final render.
- Task 10 also covers `codeo-pool.sh` and `tests/codeo-pool.test.sh`, which #268 added after the plan was written; its owner follows the same login rule as `codeo-serve.sh`.
- Task 10 adds no owner gate to sandboxes: a sandbox carries no owner, and `--override` on one is a usage error.
- `lib/identity.sh` (a header comment, Task 8) and `docs/skills.md` (the doctor check count, Task 14) changed outside the plan's file list, as consequences of in-scope changes.
- A hosted web session's `lease release-all` and `lease wait` are refused (they fail closed), while the close, implement and plan skills still tell it to run them; skills are outside this plan, so it is recorded under Notes.

## Log

- 2026-12-05 — Tasks 1-8, 12-14 built; 9-11 held for #268; final review: no code defect · cost: codeo 1.0.14 · 150m · sonnet-5-5 1.7M in + 53.8M cached / 227k out
- 2026-12-05 — #268 merged; Tasks 9-11 built; outcome written; handed to qc · cost: codeo 1.0.14 · 78m · opus-5-5 92k in + 13.2M cached / 30k out · sonnet-5-5 757k in + 23.5M cached / 149k out
