# Issue #735 — plan

| | |
|---|---|
| Issue | [#735](https://github.com/kbajpai/codeo/issues/735) — docs: complete the doctor warning rows and two related statements |
| Branch | `docs/735-docs-complete-doctor-warning-rows` |
| Updated | 2026-12-30 |

## Where this stands

Explored `scripts/doctor.sh` and the three pages. Two scope questions are open (Q1, Q2); the plan is drafted once they are answered.

## Questions

### Q1 — Should `docs/skills.md` also introduce the rows its ⚠️ list will now name?

**Why it matters:** the ⚠️ list will gain eleven rows: `ruleset`, `ruleset-base`, `ruleset-branches`, `ruleset-tags`, `git-identity`, `commit-signing`, `secret-scanning`, `team-config`, `team-org-2fa`, `team-members` and `team-token-scopes`. Six of them (`commit-signing`, `secret-scanning` and the four `team-*` rows) appear nowhere else under `## doctor`: the paragraph counts "twenty-one checks … plus twelve that print only in some places" and names none of them, nor `team-codeowners`, `qc-config` or `home-guard`. `docs/troubleshooting.md` describes all of them. The issue's criterion covers only the ⚠️ list.
**Options:**
- *list only (recommended)* — add the eleven rows to the ⚠️ list, each with its reason in parentheses, and point to [Checks from /codeo:doctor](troubleshooting.md#checks-from-codeodoctor) for the rows the paragraph does not describe. The missing inventory is filed as its own issue with `/codeo:issue`.
- *list and inventory* — also correct the counts and add the missing rows to the inventory in this change. Wider than the issue, and the counts need checking against every `report` call in the script.
- *list only, no new issue* — as the first, and the inventory gap is left alone.

**Answer:**

### Q2 — Should the reasons for rows already in the ⚠️ list be completed too?

**Why it matters:** the list gives a reason in parentheses for each row, and four existing reasons leave out a case `scripts/doctor.sh` reports: `ruleset-review` and `ruleset-bypass` are also ⚠️ when rulesets are unavailable on the repository's GitHub plan (HTTP 403) under the local gate, and `host-service` and `image` are also ⚠️ with `not checked: working-tree … differs from origin/<base>; pass --run-probes to run`. The same paragraph says `git-identity` "is `ok` … and fails", with no mention of its two ⚠️ cases (email does not match a verified GitHub email; email cannot be verified). The criterion asks that the list name every row, not every reason.
**Options:**
- *complete them (recommended)* — a few words per row in the same sentence, and one clause on the `git-identity` sentence, so the list does not need a third pass.
- *leave them* — add only the missing rows; the existing reasons stay as they are.

**Answer:**

## Notes

- `docs/skills.md` already says `plugin-allow` is ⚠️ when `origin`'s default branch lookup timed out or did not answer; only `docs/troubleshooting.md` lacks it (`scripts/doctor.sh:571`, `:575`).
- `scripts/doctor.sh` reports 23 rows as `unverified`; the ⚠️ list has 12. `ruleset-claims` and `team-codeowners` are never `unverified`.
- No test pins the wording of the three passages. `tests/links.test.sh` and `tests/skills-doc.test.sh` read the pages.
- Not asked, decided from the project's conventions: one pull request, and a `changelog.d/735.md` fragment as `CONTRIBUTING.md → Changelog entries` requires.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-30 — Q1-Q2 raised · cost: codeo 1.14.0 · 1m · fable-5-2 91k in + 933k cached / 7k out · time: model 1m07s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m11s · on macos-arm64
