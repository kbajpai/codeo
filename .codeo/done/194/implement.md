# Issue #194 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/194 |
| Branch | `feat/194-make-codeo-safe-several-engineers` |
| Updated | 2026-12-05 |

## Where this stands

Round 2 is built: every task of `docs/plans/2026-12-05-multi-engineer-safety-round-2-194.md` (after `plan.md` round 2) is built, reviewed and committed, and the build passes. Next: `/codeo:qc` round 2. Task 15 of the round-1 plan is still the engineer's own host step after merge; the promised issues under Notes are to file from the home checkout.

## Questions

None open.

## Notes

- Task 16 promised work, to file with `/codeo:issue` in the home checkout, which the role check here refuses: (a) remove the legacy fallbacks (no-owner pass in `lock.sh verify`, an unlabelled container or volume, a lease `by:` email match, a draft name with no dot) after v1.1.0; (b) the default repository `kbajpai/codeo` in `codeo-track.sh`, `codeo-container.sh` and `codeo-sandbox.sh`; (c) the deferred multi-engineer findings from the child dossiers (#196 F22, F25, F27, F28, F31, F33, F35, F37, F38; #198 F2-F6; #199 F4, F8-F13, C9, C10, C14; #197 F2, the tracking comment's missing compare-and-swap; `board.sh set` without `--from`), plus the `skills/cleanup/SKILL.md` wording for the `left for <login>: <branch>` and unreadable-login note rows, and the `skills/close`, `skills/implement` and `skills/plan` steps that tell a hosted web session to run `lease release-all` and `lease wait`, which it is now refused (it fails closed; the way out is the held override, or rewording those steps).
- Withdrawn: the `local -A found=()` item that stood here was wrong — `codeo` needs bash 4.3 or later, so it is not a defect (`qc.md` round 1 Notes). Do not file it.
- Added to (c): `doctor`'s `ruleset-claims` matches only the exact includes `~ALL`, `refs/heads/**` and `refs/heads/codeo-{claim,live}/**`, ignores `exclude`, and ignores `pull_request` and `required_signatures` rules (`qc.md` round 1 F6, deferred by `plan.md` Q14). The (c) clause on hosted `lease release-all`/`lease wait` is settled by round 2's `--recorded-override` and drops out.
- Round 2 deferred minors: the recorded-override matcher does not track code fences inside `## Notes`; the intake-lease stub matches the override line loosely (the real matcher is tested in lock-verify); `doctor`'s CODEOWNERS owner test is any field containing `@`; a pattern-only CODEOWNERS line with CRLF fails closed, untested; `codeo serve check` stops before its `no login recorded` line when `gh` cannot answer (fails closed). A pool `start` that creates a container still runs the tracker's confirm step, which needs `gh` authentication under `sshd` — as on `main`, documented in `.devcontainer/README.md` (`gh auth login --insecure-storage`).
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

### Round 2 — 2026-12-05

(after plan.md round 2)

Built, in the plan's order, each task reviewed on its own (fix rounds noted):

- Task 1 (F1): `lock.sh verify --recorded-override` passes a hosted session's unverified login when the issue's `init.md` `## Notes` already holds `override: <login> over unverified:` for the same login; it lifts nothing else and writes nothing. `own_issue_or_die` uses it, so `lease release-all` and `lease wait` work in a hosted session after its override (5393d6b; tests for another heading and a version refusal, d7efcd4).
- Task 2 (F2): `doctor`'s `ruleset-branches` wants `chore/**` and the label prefixes, not `issue/**` (3fd609d).
- Task 3 (F5): `doctor`'s `ruleset-review` accepts CODEOWNERS lines that already cover `/.github/` and `/.codeo/config.json` (567d055; review fix: patterns were glob-expanded against the working directory, ce67612).
- Task 4 (F3): `codeo serve`'s `start`, `status` and `holds` use the login `install` recorded in `serve.conf`; `check` fails when it differs from `gh`'s (4e7829d). Review fix (2e6f021): `start` runs `codeo-container.sh issue … --login-from-serve`, which takes the login from `serve.conf`, and `authorize` keeps the recorded login and refuses when none is recorded.
- Task 5 (F4, F7, hint): `cleanup.sh`'s loop over other logins is safe on bash 4.3; the `codeo-container.sh` header names `gh`; `codeo … --override` names `codeo update` when the tracker refuses the `override` command (bb9f005, wording 679c276).
- Task 6 (docs): docs/handoff.md (the recorded override, its flowchart edge, three `Legacy fallbacks` rows), docs/troubleshooting.md, docs/skills.md, docs/release-checklist.md, `.devcontainer/README.md`, changelog.d/194.md (824c7fb, 825433c).
- F9 was corrected by `plan.md` round 2; F10 is in the round-2 footprint; F6 is promised work under Notes.

Build: suite `shell`, `build` is `true`, exit 0. Base: the branch already contained origin/main (`sync-main.sh`), and `overlap.sh 194` and `overlap.sh --outside 194` printed nothing.

Deviations from the plan:
- Task 4 changes `codeo-container.sh` too. The plan routed only the request path to the recorded login, but `start` runs the launcher, which asked `gh` for the login and so still failed under `sshd` on macOS; `authorize` also overwrote the recorded login with an empty one when `gh` failed over SSH. The engineer chose the fix: an internal `--login-from-serve` option, carrying no login, that reads `serve.conf`. `conf_value` and `request_login` are shared by the launcher and `codeo-serve.sh` and pinned by `helper_parity`.
- `codeo-pool.sh` is unchanged: none of its verbs runs inside the forced command.
- Task 6 also corrected `docs/release-checklist.md` (it said `ruleset-branches` wants `issue/**`), which is in the footprint.

## Log

- 2026-12-05 — Tasks 1-8, 12-14 built; 9-11 held for #268; final review: no code defect · cost: codeo 1.0.14 · 150m · sonnet-5-5 1.7M in + 53.8M cached / 227k out
- 2026-12-05 — #268 merged; Tasks 9-11 built; outcome written; handed to qc · cost: codeo 1.0.14 · 78m · opus-5-5 92k in + 13.2M cached / 30k out · sonnet-5-5 757k in + 23.5M cached / 149k out
- 2026-12-05 — round 2 (after plan.md round 2): Tasks 1-6 built, Task 4 review deviation chosen by the engineer; handed to qc · cost: codeo 1.0.14 · 117m · opus-5-5 126k in + 15.4M cached / 42k out · sonnet-5-5 1.4M in + 14.4M cached / 101k out
