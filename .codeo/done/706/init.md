# Issue #706 — init

| | |
|---|---|
| Issue | [#706](https://github.com/kbajpai/codeo/issues/706) — docs: correct the branch-ruleset and doctor descriptions that are out of date |
| Branch | `docs/706-docs-correct-branch-ruleset-doctor` |
| Owner | kbajpai |
| Updated | 2026-12-29 |

## Where this stands

Branch `docs/706-docs-correct-branch-ruleset-doctor` cut from `origin/main` at `597efb17`. `/codeo:plan` is next.

## Questions

None.

## Notes

- 2026-12-29 — approved in advance by the user's `/goal` request to pick up every open issue (except #339) in dependency order.
- Adopted intake dossier `.codeo/intake/706/issue.md` into `.codeo/706/issue.md`.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/706 — docs: correct the branch-ruleset and doctor descriptions that are out of date |
| State | open · labels `documentation`, `priority: medium` |
| Branch | `docs/706-docs-correct-branch-ruleset-doctor` off `main` at `597efb17` |
| Board | Ready → In progress |

**Problem.** Four documentation pages (`CONTRIBUTING.md`, `docs/setting-up.md`, `docs/skills.md`, and `docs/troubleshooting.md`) describe this repository's ruleset protection, `/codeo:doctor`'s `ruleset-review` and local-mode ruleset behavior, or `/codeo:docs`'s wiki step inaccurately or incompletely.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `CONTRIBUTING.md` states the review requirement and bypass that `.github/rulesets/default-branch.json` declares, and which doctor rows run under `local`.
- [ ] `docs/setting-up.md` mentions the solo exception or links to it where it says `ruleset-review` fails.
- [ ] `docs/skills.md` lists `ruleset-review` among the rows that can be ⚠️.
- [ ] `docs/troubleshooting.md` says when `gate.requireApproval: false` clears the `ruleset-review` row.
- [ ] `docs/skills.md` says what happens to the wiki step when the docs branch is abandoned.
- [ ] The repository's test and containers checks pass.

**Out of scope.** Changing any ruleset, or what `/codeo:doctor` checks; the GitHub wiki, which is refreshed from the docs.

**Open at intake.** Nothing.

## Log

- 2026-12-29 — initialized: branch docs/706-docs-correct-branch-ruleset-doctor off main at 597efb17 · cost: unavailable · time: unavailable
