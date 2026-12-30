# Issue #735 — plan

| | |
|---|---|
| Issue | [#735](https://github.com/kbajpai/codeo/issues/735) — docs: complete the doctor warning rows and two related statements |
| Branch | `docs/735-docs-complete-doctor-warning-rows` |
| Updated | 2026-12-30 |

## Where this stands

Plan approved and saved at `docs/plans/735-doctor-warning-rows.md`, not committed. Ready for `/codeo:implement` once it is reviewed and committed.

## Questions

### Q1 — Should `docs/skills.md` also introduce the rows its ⚠️ list will now name?

**Why it matters:** the ⚠️ list will gain eleven rows: `ruleset`, `ruleset-base`, `ruleset-branches`, `ruleset-tags`, `git-identity`, `commit-signing`, `secret-scanning`, `team-config`, `team-org-2fa`, `team-members` and `team-token-scopes`. Six of them (`commit-signing`, `secret-scanning` and the four `team-*` rows) appear nowhere else under `## doctor`: the paragraph counts "twenty-one checks … plus twelve that print only in some places" and names none of them, nor `team-codeowners`, `qc-config` or `home-guard`. `docs/troubleshooting.md` describes all of them. The issue's criterion covers only the ⚠️ list.
**Options:**
- *list only (recommended)* — add the eleven rows to the ⚠️ list, each with its reason in parentheses, and point to [Checks from /codeo:doctor](troubleshooting.md#checks-from-codeodoctor) for the rows the paragraph does not describe. The missing inventory is filed as its own issue with `/codeo:issue`.
- *list and inventory* — also correct the counts and add the missing rows to the inventory in this change. Wider than the issue, and the counts need checking against every `report` call in the script.
- *list only, no new issue* — as the first, and the inventory gap is left alone.

**Answer:**
list only. Update the ⚠️ list only, pointing to `docs/troubleshooting.md` for those rows, and file the stale `## doctor` row inventory and counts as a separate issue.

### Q2 — Should the reasons for rows already in the ⚠️ list be completed too?

**Why it matters:** the list gives a reason in parentheses for each row, and four existing reasons leave out a case `scripts/doctor.sh` reports: `ruleset-review` and `ruleset-bypass` are also ⚠️ when rulesets are unavailable on the repository's GitHub plan (HTTP 403) under the local gate, and `host-service` and `image` are also ⚠️ with `not checked: working-tree … differs from origin/<base>; pass --run-probes to run`. The same paragraph says `git-identity` "is `ok` … and fails", with no mention of its two ⚠️ cases (email does not match a verified GitHub email; email cannot be verified). The criterion asks that the list name every row, not every reason.
**Options:**
- *complete them (recommended)* — a few words per row in the same sentence, and one clause on the `git-identity` sentence, so the list does not need a third pass.
- *leave them* — add only the missing rows; the existing reasons stay as they are.

**Answer:**
complete them. Complete the missing ⚠️ reasons for `ruleset-review`, `ruleset-bypass`, `host-service`, `image` and `git-identity` in the same edit.

### Q3 — How should this plan sit beside #734, which also edits `docs/troubleshooting.md`?

**Why it matters:** it sets the footprint's `sequenced:` line, and whether this work waits for #734. #734 (`fix/734-fix-doctor-plugin-allow-lookup`, assignee `kbajpai`, step `init (working)`, footprint pushed) makes the `plugin-allow` lookup honor `core.sshCommand`. The overlap is `docs/troubleshooting.md`. Its footprint does not say which lines it edits; if it is the **plugin-allow.** entry, which is one long line, the second branch to merge gets a conflict there. The sentences this plan adds stay true after #734's chosen approach.
**Options:** *proceed and coordinate (recommended)* — the addition is two sentences and easy to re-apply · *sequence after #734* — no conflict, but this waits on a bug fix that is not yet planned through · *re-scope* — drop the troubleshooting edit, which leaves an acceptance criterion unmet.

**Answer:**
proceed and coordinate ("go with both").

### Q4 — How should this plan sit beside #733 and #734, which also claim `glob:changelog.d/**`?

**Why it matters:** the same `sequenced:` line. #733 (`fix/733-fix-ui-ui-spin-stop`, assignee `kbajpai`, step `plan (working)`) and #734 (`fix/734-fix-doctor-plugin-allow-lookup`, assignee `kbajpai`, step `init (working)`) each list `glob:changelog.d/**`. This plan only creates `changelog.d/735.md`.
**Options:** *proceed and coordinate (recommended)* — each issue adds its own file, so they merge cleanly · *sequence after them* · *re-scope* — drop the changelog entry, against `CONTRIBUTING.md`.

**Answer:**
proceed and coordinate ("go with both").

### Q5 — Do the Q3 and Q4 answers cover #734's `glob:docs/troubleshooting.md` and `glob:changelog.d/734.md`?

**Why it matters:** `overlap.sh` prints these two spellings for #734 (`fix/734-fix-doctor-plugin-allow-lookup`, assignee `kbajpai`). They are the overlaps of Q3 and Q4.
**Options:** proceed and coordinate, as in Q3 and Q4 · decide again.

**Answer:**
proceed and coordinate. Carried over by the plan step from the engineer's answer to Q3 and Q4 ("go with both"); not asked again.

## Notes

- `docs/skills.md` already says `plugin-allow` is ⚠️ when `origin`'s default branch lookup timed out or did not answer; only `docs/troubleshooting.md` lacks it (`scripts/doctor.sh:571`, `:575`).
- `scripts/doctor.sh` reports 23 rows as `unverified`; the ⚠️ list has 12. `ruleset-claims` and `team-codeowners` are never `unverified`.
- No test pins the wording of the three passages. `tests/links.test.sh` and `tests/skills-doc.test.sh` read the pages.
- Not asked, decided from the project's conventions: one pull request, and a `changelog.d/735.md` fragment as `CONTRIBUTING.md → Changelog entries` requires.
- Follow-up issue to file: the `## doctor` row inventory and check counts in `docs/skills.md` are out of date; the paragraph does not describe `commit-signing`, `secret-scanning`, `team-config`, `team-org-2fa`, `team-members`, `team-token-scopes`, `team-codeowners`, `qc-config` or `home-guard`. The engineer asked for it to be filed separately (Q1). `/codeo:issue` refuses in this checkout (role `issue:735`), so it is filed from a home checkout.
- Follow-up issue to file: `docs/troubleshooting.md` (**plugin-allow.**) and `docs/skills.md` (`## doctor`) treat `plugin.sha` as optional ("when set", "counts as unset", "remove the key"), while `scripts/doctor.sh` fails `plugin-allow` with `plugin.sha is required when plugin.ref is set`.

## Outcome

- **Plan file:** `docs/plans/735-doctor-warning-rows.md`
- **Shape:** scoped, executable plan under `docs/plans/`, two tasks. Approved by the engineer.
- **Decisions:** add to the ⚠️ list only, pointing to `docs/troubleshooting.md` (Q1); complete the existing reasons for `ruleset-review`, `ruleset-bypass`, `host-service`, `image` and `git-identity` (Q2); proceed beside #733 and #734 (Q3-Q5).
- **Rejected:** correcting the `## doctor` row inventory and counts in this change; waiting for #734.
- **Documentation pages that change:** `docs/skills.md`, `docs/troubleshooting.md`, `CONTRIBUTING.md`; changelog fragment `changelog.d/735.md`. No wiki pages, no diagrams.
- **To file later:** the two follow-ups under `## Notes`; no issue number exists for either.

### Footprint

```
files:      CONTRIBUTING.md, docs/skills.md, docs/troubleshooting.md, changelog.d/**, docs/plans/735-doctor-warning-rows.md
wiki:       none
exclusive:  none
sequenced:  beside #734 — docs/troubleshooting.md (Q3); beside #733 — glob:changelog.d/** (Q4); beside #734 — glob:changelog.d/** (Q4, Q5)
```

## Log

- 2026-12-30 — Q1-Q2 raised · cost: codeo 1.14.0 · 1m · fable-5-2 91k in + 933k cached / 7k out · time: model 1m07s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m11s · on macos-arm64
- 2026-12-30 — Q3-Q4 raised; `/codeo:issue` refused by the role check, nothing filed · cost: codeo 1.14.0 · 19m · fable-5-2 97k in + 1.3M cached / 9k out · sonnet-5-6 143k in + 820k cached / 11k out · time: model 2m36s · tools 0m10s · network 0m22s · engineer 16m20s · idle 0m00s · wall 19m28s · on macos-arm64
- 2026-12-30 — Q3-Q4 answered, draft presented for approval · cost: codeo 1.14.0 · 28m · fable-5-2 97k in + 1.3M cached / 9k out · sonnet-5-6 151k in + 1.3M cached / 16k out · time: model 3m04s · tools 0m10s · network 0m08s · engineer 25m07s · idle 0m00s · wall 28m29s · on macos-arm64
- 2026-12-30 — planned: docs/plans/735-doctor-warning-rows.md · cost: codeo 1.14.0 · 29m · fable-5-2 97k in + 1.3M cached / 9k out · sonnet-5-6 154k in + 1.8M cached / 18k out · time: model 3m21s · tools 0m19s · network 0m15s · engineer 25m16s · idle 0m00s · wall 29m11s · on macos-arm64
