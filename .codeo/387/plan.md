# Issue #387 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/387 |
| Branch | `fix/387-close-remaining-gaps-codeo-track` |
| Updated | 2026-12-13 |

## Where this stands

Explored and brainstormed; Q1-Q5 are open. Nothing is drafted until they are answered.

## Questions

### Q1 — When is the text after `Authorization:` left alone?

**Why it matters:** the issue wants `authorization: required for this endpoint` printed unchanged, and also wants redaction whenever a rule cannot tell. Today everything after `Authorization:` is replaced. The rule that decides "this is prose, not a credential" is the one place this change can start leaking, so its width is the engineer's call. It also decides which test rows the plan writes: the existing `auth-prose` row flips from `authorization: <redacted>` to the unchanged line under every option.
**Options:**
- **(a) A shape rule (recommended).** The text is left alone only when everything after the colon, to the end of the line, is three or more words of lowercase letters only, optionally followed by ` (HTTP nnn)`. A header value is one word, or a scheme and one word, or holds digits, capitals or punctuation, so it never has that shape. Tried with GNU `sed -E`: the issue's line and the same line with ` (HTTP 401)` stay; `Authorization: s3cr3tvalue`, `Authorization: abcdefXYZ rejected`, `authorization: basic hunter`, `authorization: hawk abcdef` and the `Digest` line are still redacted. What would leak: a credential made of three or more all-lowercase words separated by spaces.
- **(b) A closed word list.** The text is left alone only when every word after the colon is on a short list written in the code (`required`, `missing`, `header`, `is`, `not`, `for`, `this`, `endpoint`, `invalid`, `failed`, `denied`, …). Nothing can leak through it, but any message whose wording is not on the list is still redacted, and the list has to be kept up.
- **(c) Only the issue's exact line.** The narrowest: that one sentence (any letter case, optional ` (HTTP nnn)`) is left alone and nothing else.

**Answer:**
(a) A shape rule, as recommended: the text after `Authorization:` is left alone only when it is three or more all-lowercase words to the end of the line, optionally followed by ` (HTTP nnn)`. (The engineer, 2026-12-13, in the conversation.)

### Q2 — How wide is the URL rule, and what do the pages say?

**Why it matters:** the first acceptance criterion needs `https://user:pa/ss@github.com/x` redacted, so the rule has to cross a `/`. How it crosses decides which credential-free URLs lose their host, and what `.devcontainer/README.md` and `docs/home-checkout.md` then say in place of "the user, and the password when there is one". Today's rule (`://` up to the next `@`, with no `/` or space between) already hides more than a user and password: `https://github.com?q=a@b.com` becomes `https://<redacted>@b.com`.
**Options:**
- **(a) A `/` is allowed only after a `:` (recommended).** From `://`: a run with no `/`, `@` or space, then optionally `:` and a run with no `@` or space, then `@`. Tried: `https://user:pa/ss@github.com/x` is redacted; `ssh://git@github.com/x/y.git` and the two existing URL rows behave as today; `https://github.com/x/y?q=a@b.com` is unchanged. Over-redacted, on the safe side: a URL with a port and a later `@` (`https://github.com:443/x?q=a@b.com` becomes `https://<redacted>@b.com`), and the `?q=a@b.com` line above as today. The pages say: "everything between `://` and the next `@` of a URL when no `/` comes before a `:` in it, which is the user and password, and can also be a host, port and path when an `@` comes later in the URL".
- **(b) Everything from `://` to the last `@` before a space.** The simplest rule and it cannot miss a password, but any URL with an `@` anywhere in its path or query loses its host and path (`https://github.com/x/y?q=a@b.com` becomes `https://<redacted>@b.com`).
- **(c) As (a), and a numeric port is not taken for a password.** `host:443/…@…` keeps its host; a password that is digits followed by `/` (`https://user:443/x@host`) would leak. Narrower over-redaction at the cost of a leak the rule can no longer rule out.

**Answer:**
(a) A `/` is allowed only after a `:` in the URL rule, as recommended; `.devcontainer/README.md` and `docs/home-checkout.md` document the exact behaviour. (The engineer, 2026-12-13, in the conversation.)

### Q3 — The fifth criterion names a fixture, `marker-cut-long`, that no longer exists: what satisfies it?

**Why it matters:** the criterion comes from finding F3 of #371's first QC round. Commit `a01a7c8` of #371 already answered it: the fixture now holds 195 `x` and a space before the 40-hex secret, so the `<redacted>` marker crosses the 200-character cut, and the assertions are named `marker-cut` and `marker-cut-secret`. The criterion looks met on `main` already. `/codeo:qc` grades the criteria as written, so the plan has to say what proves this one.
**Options:**
- **(a) Keep the fixture, add one assertion named `marker-cut-long`, and prove it can fail (recommended).** The new assertion checks that the printed cause is exactly 200 characters long, which fails if the fixture ever stops reaching the cut. The task also swaps redaction and cut in a scratch copy and records that `marker-cut` and `marker-cut-secret` then fail. One line of test code.
- **(b) No change; record the evidence only.** The plan's task runs the swap in a scratch copy and records the failures in the dossier. QC grades the criterion from that record.
- **(c) Rewrite the fixture.** A longer line and new assertions. More than the criterion asks.

**Answer:**
(a) Keep the existing fixture, add an assertion named `marker-cut-long` that the printed cause is exactly 200 characters, and prove it can fail. (The engineer, 2026-12-13, in the conversation.)

### Q4 — `templates/containers.manifest` is also in #367's footprint: proceed, sequence after #367, or re-scope?

**Why it matters:** `codeo-track.sh` is a managed container template, so any change to it re-stamps its line in `templates/containers.manifest` (revision 10 to 11 and a new hash). #367 (`feat/367-use-gtimeout-fallback-across-all`, assignee kbajpai, step `plan` done, waiting for `/codeo:implement`) lists `templates/containers.manifest` in its footprint for its own lines (`.devcontainer/codeo` and `.devcontainer/codeo-serve.sh`). The manifest has one line per file and the lines differ, so git merges the two cleanly unless they are adjacent in a conflict hunk; whichever merges second runs `containers.sh --stamp` again if it does conflict. No other file of this plan is in #367's footprint.
**Options:**
- **proceed and coordinate (recommended).** Both go on. The second to merge resolves a conflict in the manifest, if there is one, by re-running the stamp; `/codeo:close` routes that.
- **sequence after #367.** This plan is implemented after #367 merges. No conflict, at the cost of waiting, and #373 waits behind this issue in turn.
- **re-scope.** Not possible without dropping the fix: the rules live in the template.

**Answer:**
Proceed and coordinate with #367, as recommended: different lines in `templates/containers.manifest`, and not waiting keeps #373 unblocked. (The engineer, 2026-12-13, in the conversation.)

### Q5 — #373 copies these rules into `review.sh`: does #387 merge first?

**Why it matters:** #373 (`feat/373-review-sh-surface-cause-exit`, assignee kbajpai, step `init`, its plan waiting on its own Q4, no footprint and no changed files yet) has decided to copy the `gh_cause` rules into `scripts/review.sh` and pin the copy with a parity test, because `codeo-track.sh` runs in containers without the plugin and cannot be sourced. No file overlaps, so `overlap.sh` will not flag the pair; the coupling is the copied text. If #387 merges first, this plan touches nothing of #373's. If #373 merges first, this plan must also update the copy in `scripts/review.sh` and its parity test, which adds both files to the footprint and a task to the plan.
**Options:**
- **#387 first (recommended; it is what #373's Q4 recommends from its side).** This plan changes only the tracker, its template, its tests and the two pages. It puts the rules in one function with nothing else in it, so #373 copies one block.
- **#373 first.** This plan gains a task that updates `scripts/review.sh` and the parity test, and is drafted once #373's branch shows what the copy looks like.
- **whichever is ready.** The plan carries the `review.sh` task as conditional on the copy being on `main` when the work starts.

**Answer:**
#387 merges first, as recommended and matching #373's Q4: the rules go into a standalone stdin-to-stdout function so #373 can copy one clean block. (The engineer, 2026-12-13, in the conversation.)

## Notes

- 2026-12-13 — explored read-only: `gh_cause` in `.devcontainer/codeo-track.sh` (lines 200-222, six `sed -E` rules, redact then cut at 200) and its template `templates/containers/.devcontainer/codeo-track.sh` (same code, placeholders for the repository name; manifest line `10 <sha> .devcontainer/codeo-track.sh`); `tests/track.test.sh` (`cause_redacts_every_credential_form`, 28 `redact_row` rows, and `cause_cut_never_splits_a_secret`); the one sentence the two pages share (`.devcontainer/README.md` line 732, `docs/home-checkout.md` line 160); `changelog.d/371.md` as the fragment's form; #371's `plan.md` and `qc.md` under `.codeo/done/371/`; #373's `plan.md` on its branch.
- 2026-12-13 — candidate rules tried with GNU `sed -E` on the issue's five lines and thirteen others: the four leaking shapes are redacted, the prose line is unchanged, and the existing behaviours checked (`token: /home/…`, "personal access token (HTTP 403)", `ssh://git@…`, `Digest`) hold. The results are quoted in Q1 and Q2.
- 2026-12-13 — my calls, each open to the engineer at the gate: (1) the JSON-quoted and space-before-colon headers are matched by allowing an optional quote and spaces between the name and the colon and an optional quote after it, and the value is still redacted to the end of the line; (2) a quote is added to the separators after `token`, so `token "…"` and `"token":"…"` are redacted and the quote is kept; (3) the rules move into one function of their own (stdin to stdout, nothing else in it) that `gh_cause` calls, which is the "one shared piece of code" #373 copies; (4) only constructs both GNU and BSD `sed -E` accept; (5) one pull request, a `changelog.d/387.md` fragment, template revision 11.
- 2026-12-13 — no invariants document, no shared environment and no `wiki` module are configured; the one suite is `shell` (`bash tests/run.sh`, no `filter`). No `CLAUDE.md` in the repository.
- 2026-12-13 — skills: `superpowers:brainstorming` used.
- 2026-12-13 — other workflows in flight (`inflight.sh --except 387`): #367 has a footprint and shares `templates/containers.manifest` (Q4). #373 shares no file but copies the rules (Q5). #366, #379 and #381 are at `init` with questions open, no footprint and no changed files, so there is nothing to compare yet; that is not the same as touching nothing. Draft footprint: `.devcontainer/codeo-track.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `templates/containers.manifest`, `tests/track.test.sh`, `.devcontainer/README.md`, `docs/home-checkout.md`, `changelog.d/387.md`, the plan file; no wiki page; no exclusive resource.
- 2026-12-13 — no agy review asked for in this invocation.

- 2026-12-13 — plan approved by the engineer at the review gate; saved, unstaged, as `docs/plans/2026-12-13-close-redaction-gaps-387.md`. The answers to Q1-Q5 were given in the conversation and recorded here by the skill, attributed to the engineer.

### Footprint

```
files:      .devcontainer/codeo-track.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers.manifest, tests/track.test.sh, .devcontainer/README.md, docs/home-checkout.md, changelog.d/387.md, docs/plans/2026-12-13-close-redaction-gaps-387.md
wiki:       none
exclusive:  none
sequenced:  beside #367 — templates/containers.manifest, different lines (Q4); #387 merges before #373, which copies redact_credentials (Q5)
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-13 — Q1-Q5 raised · cost: codeo 1.1.1 · 2m · fable-5-2 94k in + 566k cached / 14k out · time: model 2m18s · tools 0m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m28s · on linux-x86_64
