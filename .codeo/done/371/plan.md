# Issue #371 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/371 |
| Branch | `fix/371-redact-token-x-bare-40` |
| Updated | 2026-12-12 |

## Where this stands

Round 3 written after the send-back in `qc.md` round 2; the amended plan is approved and left unstaged. Next: `/codeo:implement` (Task 4).

## Questions

### Q1 — How narrow is the `token <x>` rule?

**Why it matters:** a plain `token <word>` rule turns `gh`'s own "Resource not accessible by personal access token (HTTP 403)" into "token <redacted> 403)", which is why #336 dropped it (`.codeo/done/336/implement.md`, Notes). The answer decides the `sed` rule and which lines the tests pin as unchanged.
**Options:** header + long value: the value after `Authorization: <scheme>` always, and elsewhere 20 or more token characters after `token` (recommended) · any word after `token` unless it starts with `(` · the `Authorization:` header only.

**Answer:**
Header + long value (the engineer, 2026-12-12, asked in the conversation with the question tool).

### Q2 — The pages say more than the `Authorization:` rule redacts (qc.md round 1, F1): widen the rule or narrow the pages?

**Why it matters:** `.devcontainer/README.md` and `docs/home-checkout.md` say the value of an `Authorization:` header is redacted, but rule 3 fires only after a scheme word, so `Authorization: s3cr3tvalue` passes through in clear. The answer decides whether the code changes again (template revision 8 to 9) or only the two pages.
**Options:** widen the rule: the word after `Authorization:` is always redacted, and `Bearer`, `Basic` and `token` are kept as the scheme with the word after them redacted (recommended; cost: `authorization: required for this endpoint` reads `authorization: <redacted> for this endpoint`) · narrow the pages only, a scheme-less value stays a documented limit · redact the rest of the line after `Authorization:`.

**Answer:**
Widen the rule (the engineer, 2026-12-12, asked in the conversation with the question tool).

### Q3 — The widened `Authorization:` rule prints the credential of any other scheme (qc.md round 2, F6): which rule?

**Why it matters:** round 2's rule knows only `Bearer`, `Basic` and `token`, so `Authorization: Negotiate YIIsecret` becomes `Authorization: <redacted> YIIsecret`; round 1's rule redacted that value but let a scheme-less one through. A scheme-less value and an unknown scheme cannot be told apart by the first word, so the rule has to give something up: the tail of the line, a third word, or the scheme keyword.
**Options:** keep `Bearer`, `Basic` or `token` (any letter case) as the scheme and redact everything after it, or after `Authorization:` when there is none, to the end of the line (recommended; cost: text after the value is lost, and `authorization: required for this endpoint` reads `authorization: <redacted>`) · redact the next two words (a third word, such as a `Digest` parameter, still passes) · redact everything after `Authorization:`, scheme word included.

**Answer:**
Keep the scheme, redact the rest of the line (the engineer, 2026-12-12, asked in the conversation with the question tool).

## Notes

- 2026-12-12 — my calls, stated in the draft's Decisions: redact then cut (the code's order today; resolves the question left open at intake); 40 *or more* hex digits so a 64-digit hash leaves no tail; a URL keeps `<redacted>@host`, and a user with no password is redacted too; `Bearer` is kept as a keyword; `TOKEN` in any letter case, so `GH_TOKEN=<value>` is covered; `docs/troubleshooting.md` is not changed (its sentence stays true).
- 2026-12-12 — the candidate rules were tried on the issue's five lines and on "personal access token (HTTP 403)" and "token authentication failed" with GNU `sed -E`: the five are redacted, the two prose lines are unchanged.
- 2026-12-12 — other workflows in flight (`inflight.sh`): #357 (`feat/357-strip-host-credentials-agy-s`, kbajpai, plan) lists `scripts/review.sh`, `tests/review.test.sh`, `tests/review-docs.test.sh`, `tests/fixtures/agy/stub-agy.sh`, `docs/review-engine.md`, `changelog.d/357.md` and its plan file: no path in common with this draft. #335 and #363 are at `init` with no footprint and no changed files, so there is nothing to compare yet.
- 2026-12-12 — steps 6 and 7 (`engineering:system-design`, `engineering:architecture`) not used: no new component, boundary or technology choice.

- 2026-12-12 — agy not run: unusable output (exit 14, three times: the first run and both retries the engineer asked for, same draft and criteria, 14,163 and 559 bytes). The engineer chose to go on with Claude alone after the second retry. For `/codeo:triage`, to be filed with `/codeo:issue` (no issue number yet): the installed `agy` is 1.5.30 and the fixtures in `tests/fixtures/agy/` were captured from 1.5.25; a change in agy's answer shape since then is a possible cause (not verified: `review.sh` discards the raw answer, so the session could not see what agy returned). Exit 14 also hit #336's plan review on 2026-12-11, so it is not one session's accident. Worth an issue: make `review.sh` keep the unusable answer (redacted) in a log so the cause can be read.

- 2026-12-12 — plan approved by the engineer.
- 2026-12-12 — round 2, my calls on the non-blocking findings of `qc.md` round 1, stated in the draft's Decisions. F2: taken. The widened rule 3 turns the prose line into `authorization: <redacted> for this endpoint` (one word lost, pinned by a test as the accepted cost), and rule 4's value may no longer start with `/`, `.` or `~`, so a file path after `token:` is left alone. F3: taken as a test step of the new task (the second cut case asserts the cut marker itself). F4: not taken. Letting rule 5 run past `/` would redact credential-free URLs with `@` in the path (`https://registry.npmjs.org/@scope/pkg`); git requires a `/` in a password to be percent-encoded. F5 (upper-case `BEARER`): pre-existing and outside the issue's forms; it stays with the `/codeo:triage` note in `qc.md`.
- 2026-12-12 — round 2: the candidate rules 3 and 4 were tried with GNU `sed -E` on the 11 rows of the existing test, the two prose lines, QC's lines for F1 and F2, and a base64 value holding `/`: the secrets are redacted, the paths and the two prose lines are unchanged.
- 2026-12-12 — round 2, other workflows in flight (`inflight.sh`): #357, #335 and #363 are all at `close` with a pull request open; none lists or has changed a path of this plan.

- 2026-12-12 — round 3, my calls on the non-blocking findings of `qc.md` round 2, stated in the draft's Decisions. F5 (upper-case `BEARER`): taken, since rule 3 now reads the scheme words in any letter case and rule 2 would otherwise be the odd one out; this settles the `BEARER` half of the `/codeo:triage` note in `qc.md`. F7 (a tab before the value): taken, a tab becomes a space before the other control characters are dropped. F8 (`ssh://git@host`): the behaviour stays (a token is often passed as the user), and the pages' wording is made to say so. F4: unchanged, not taken, for the reason given in round 2. The header's name is matched in any letter case as well.
- 2026-12-12 — round 3: the candidate program was tried with GNU `sed -E` on the rows of the existing test, QC's lines for F6 and F7, and the usual credential-free lines of `gh`: the secrets are redacted, and the credential-free lines other than the two `Authorization:` prose ones are unchanged.

## Outcome

**Plan.** `docs/plans/2026-12-12-redact-cause-credentials-371.md` (left unstaged, approved by the engineer 2026-12-12). Shape: an executable plan with checkbox tasks, no reference doc (a bug fix; the reasoning is in the plan's Decisions).

**Decisions.** `gh_cause` redacts with six `sed -E` rules in one program: the GitHub prefixes (as now), `Bearer <x>`, the value after `Authorization: <scheme>`, 20 or more token characters after `token` (any letter case, so `GH_TOKEN=` too), the userinfo of a URL, and any run of 40 or more hex digits. Q1: the `token <x>` rule is narrow, so "personal access token (HTTP 403)" and "token authentication failed" stay readable; a bare `token` followed by fewer than 20 characters, outside a header, passes through (accepted). Redaction runs before the 200-character cut, as the code already does, which settles the issue's open question: a cut can split only the `<redacted>` marker. Keywords (`Bearer`, `token`) and a URL's host are kept. Rejected: any word after `token` (damages prose), the header only (misses `token glpat-…`), cutting first (can leave a partial secret), exactly 40 hex (leaves a SHA-256 tail).

**Tasks.** 1: two failing test cases in `tests/track.test.sh`, the `sed` change in the template, then `man-embed`, `containers.sh --stamp` (revision 7 to 8) and `--force`. 2: the tracker paragraph in `.devcontainer/README.md` and `docs/home-checkout.md`, `changelog.d/371.md`, the whole suite.

**Documentation pages the plan changes.** `.devcontainer/README.md`, `docs/home-checkout.md`. `docs/troubleshooting.md` is unchanged (its sentence stays true).

**Intake question resolved.** Whether the cut runs before or after the redaction: after.

**agy.** Requested by the engineer; not run, unusable output (exit 14) on the first run and both retries; the engineer chose to go on with Claude alone. Cause recorded under Notes for `/codeo:triage`. No `/codeo:issue` filed. Optional skills `engineering:system-design` and `engineering:architecture` not used (no new component or technology choice).

### Round 2 — 2026-12-12
(send-back from qc.md round 1)

**Plan.** `docs/plans/2026-12-12-redact-cause-credentials-371.md`, amended in place (left unstaged, approved by the engineer 2026-12-12): a header note on the rounds, the revised rules table, three round 2 Decisions, three Review Focus lines, and a new Task 3. Tasks 1 and 2 are marked done. Shape unchanged.

**Decisions.** Q2 (answered by the engineer): rule 3 widens, so the word after `Authorization:` is always redacted, and `Bearer`, `Basic` and `token` are kept as the scheme with the word after them redacted (F1). Rejected: narrowing the pages only, and redacting the rest of the line. F2 taken: rule 4's value may not start with `/`, `.` or `~`, so a path after `token:` is left alone; the prose line after `authorization:` loses one word, pinned by a test as the accepted cost. F3 taken as a test step: the second cut case asserts the marker itself. F4 not taken (rule 5 past `/` would redact credential-free URLs with `@` in the path). F5 left to `/codeo:triage` (pre-existing, noted in `qc.md`). Accepted limits: a base64 value starting with `/` after `token`; the parameters of a scheme outside the three.

**Tasks.** 3: eight new rows and a stronger cut assertion in `tests/track.test.sh`, the two rules in the template, stamp 8 to 9 and refresh, the sentence in both pages, the revision in `changelog.d/371.md`, the whole suite.

**Documentation pages the plan changes.** `.devcontainer/README.md`, `docs/home-checkout.md` (the same sentence); `changelog.d/371.md`. No others.

**agy.** Not asked for this round. No `/codeo:issue` filed; optional `engineering` skills not used.

### Round 3 — 2026-12-12
(send-back from qc.md round 2)

**Plan.** `docs/plans/2026-12-12-redact-cause-credentials-371.md`, amended in place (left unstaged, approved by the engineer 2026-12-12): the rounds note, the rules table (rules 2 and 3), four round 3 Decisions, four Review Focus lines, and a new Task 4. Tasks 1-3 are marked done. Shape unchanged.

**Decisions.** Q3 (answered by the engineer): after `Authorization:` everything to the end of the line is redacted, with a `Bearer`, `Basic` or `token` scheme word kept, and the header name and the scheme words read in any letter case (F6). Rejected: the next two words, and the whole header with the scheme word. Accepted costs: the text after an `Authorization:` value is lost (an `(HTTP 401)` at the end of that line too), and so is prose after `authorization:`; the 403/404 hint still appears. F5 taken (rule 2 reads `Bearer` in any case). F7 taken (a tab becomes a space before the control characters are dropped). F8 stays as the plan chose it, with the pages' wording made to say it. F4 not taken, as in round 2.

**Tasks.** 4: three changed and nine new rows in `tests/track.test.sh`, the tab step and rules 2 and 3 in the template, stamp 9 to 10 and refresh, the sentence in both pages, the revision in `changelog.d/371.md`, the whole suite.

**Documentation pages the plan changes.** `.devcontainer/README.md`, `docs/home-checkout.md` (the same sentence); `changelog.d/371.md`. No others.

**agy.** Not asked for this round. No `/codeo:issue` filed; optional `engineering` skills not used.

### Footprint

```
files:      .devcontainer/codeo-track.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers.manifest, tests/track.test.sh, .devcontainer/README.md, docs/home-checkout.md, changelog.d/371.md, docs/plans/2026-12-12-redact-cause-credentials-371.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log
- 2026-12-12 — planned: docs/plans/2026-12-12-redact-cause-credentials-371.md · cost: codeo 1.1.1 · 8m · fable-5-2 118k in + 1.4M cached / 19k out · sonnet-5-5 119k in + 1.8M cached / 7k out · time: model 4m31s · tools 0m37s · network 0m00s · engineer 3m00s · idle 0m00s · wall 8m08s · on linux-x86_64
- 2026-12-12 — planned (round 2): docs/plans/2026-12-12-redact-cause-credentials-371.md · cost: codeo 1.1.1 · 5m · fable-5-2 164k in + 1.5M cached / 22k out · sonnet-5-5 157k in + 374k cached / 3k out · time:  · time: model 3m43s · tools 0m27s · network 0m00s · engineer 0m50s · idle 0m00s · wall 5m00s · on linux-x86_64
- 2026-12-12 — planned (round 3): docs/plans/2026-12-12-redact-cause-credentials-371.md · cost: codeo 1.1.1 · 11m · fable-5-2 294k in + 1.3M cached / 16k out · sonnet-5-5 30k in + 580k cached / 2k out · time:  · time: model 2m36s · tools 0m09s · network 0m00s · engineer 8m50s · idle 0m00s · wall 11m35s · on linux-x86_64
