# Issue #194 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/194 |
| Branch | `feat/194-make-codeo-safe-several-engineers` |
| Updated | 2026-12-05 |

## Where this stands

Waiting on #268. Tasks 1-8, 12, 13 and 14 of `docs/plans/2026-12-05-verify-multi-engineer-safety-194.md` are built, reviewed and committed, and the whole-branch review found no code defect. Tasks 9, 10 and 11 (the container scripts: `codeo-track.sh override`, the owner gate by GitHub login, render/stamp/man) are held, as the plan's footprint says (`sequenced: after #268`): #268 changes the same scripts and restamps the same templates and has not merged. Re-run `/codeo:implement` once it has. Task 15 is the engineer's own host step after the pull request merges. Task 16 was refused by the role check in this checkout (see Notes).

## Questions

None open.

## Notes

- Task 16 promised work, to file with `/codeo:issue` in the home checkout, which the role check here refuses: (a) remove the legacy fallbacks (no-owner pass in `lock.sh verify`, an unlabelled container or volume, a lease `by:` email match, a draft name with no dot) after v1.1.0; (b) the default repository `kbajpai/codeo` in `codeo-track.sh`, `codeo-container.sh` and `codeo-sandbox.sh`; (c) the deferred multi-engineer findings from the child dossiers (#196 F22, F25, F27, F28, F31, F33, F35, F37, F38; #198 F2-F6; #199 F4, F8-F13, C9, C10, C14; #197 F2, the tracking comment's missing compare-and-swap; `board.sh set` without `--from`), plus the `skills/cleanup/SKILL.md` wording for the `left for <login>: <branch>` and unreadable-login note rows, and the `skills/close`, `skills/implement` and `skills/plan` steps that tell a hosted web session to run `lease release-all` and `lease wait`, which it is now refused (it fails closed; the way out is the held override, or rewording those steps).
- Deferred minors from the task reviews, none needing a fix before merge: `inflight`/`qc-verdict` shim fails two git reads together; `queue_rows` and `holder_live` unreadable branches are untested; no test for `board.gateProject` being checked and de-duplicated; `holder()` reads any `cat-file` failure as "no such file"; the `config` troubleshooting entry omits `ruleset-tags` and `ruleset-claims` from the rows it lists as skipped.

## Outcome

_Pending_

## Log

- 2026-12-05 — Tasks 1-8, 12-14 built; 9-11 held for #268; final review: no code defect · cost: codeo 1.0.14 · 150m · sonnet-5-5 1.7M in + 53.8M cached / 227k out
