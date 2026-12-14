# Issue #387 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/387 |
| Branch | `fix/387-close-remaining-gaps-codeo-track` |
| Updated | 2026-12-13 |

## Where this stands

Plan round 2 (send-back from `qc.md` round 1) is written and approved; the plan file is amended in place and left unstaged. Nothing is open; the next step is to commit the plan file and run `/codeo:implement`.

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

### Q6 — #366 also changes both copies of `codeo-track.sh` and `templates/containers.manifest`: proceed, sequence after #366, or re-scope?

**Why it matters:** #366 (`feat/366-run-shellcheck-ci-add-macos`, assignee kbajpai, at `plan` with its plan done) lists `.devcontainer/codeo-track.sh`, `templates/containers/.devcontainer/codeo-track.sh` and `templates/containers.manifest` in its footprint; `overlap.sh` printed `glob:.devcontainer/codeo-track.sh`, `glob:templates/containers/.devcontainer/codeo-track.sh` and `glob:templates/containers.manifest`. Its edits to `codeo-track.sh` are unused-variable fixes at lines 444 and 515 (its plan's SC2034 row), far from `gh_cause` at 200-222, so a text merge of the script should be clean. Both plans re-stamp the same manifest line and the same `# codeo-template:` line of the script (10 to 11 here), so whichever merges second hits a conflict in those two lines, fixed mechanically by `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `--force`. Sequencing would make this plan wait for #366's implementation and QC.
**Options:** *proceed and coordinate* (recommended) · *sequence after #366* · *re-scope* (not possible without dropping the fix: the rules live in this file).

**Answer:**
Proceed and coordinate with #366, as recommended: its edits in `codeo-track.sh` (lines 444 and 515) are far from `gh_cause` (200-222), and whoever merges second resolves the stamp and manifest conflict mechanically with `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `--force`. (The engineer, 2026-12-13, in the conversation.)

### Q7 — #379 also changes `.devcontainer/README.md` and `templates/containers.manifest`: proceed, sequence after #379, or re-scope?

**Why it matters:** #379 (`feat/379-make-codeo-open-attach-vs`, assignee kbajpai, at `plan` with its plan done) lists `.devcontainer/README.md` and `templates/containers.manifest`; `overlap.sh` printed `glob:.devcontainer/README.md` and `glob:templates/containers.manifest`. #379 edits the command table, the cmd-mode paragraph, the environment table and adds a new section; this plan edits the one tracker paragraph (line 732), so the hunks are apart and the README should merge cleanly. The manifest lines are different ones (`codeo`, `codeo-container.sh` there, `codeo-track.sh` here), so a conflict there is unlikely.
**Options:** *proceed and coordinate* (recommended) · *sequence after #379* · *re-scope* (not possible without dropping the documentation criterion).

**Answer:**
Proceed and coordinate with #379, as recommended: different sections of `.devcontainer/README.md` and different rows of `templates/containers.manifest`. (The engineer, 2026-12-13, in the conversation.)

### Q8 — #367 and `glob:templates/containers.manifest`: the overlap Q4 settled, restated in the form `overlap.sh` reads

**Why it matters:** Q4 answered *proceed and coordinate* for #367 (`feat/367-use-gtimeout-fallback-across-all`, assignee kbajpai, at `plan`, waiting for `/codeo:implement`), but it named the file in prose and `overlap.sh` still prints `glob:templates/containers.manifest` for #367, because only a question that quotes the token verbatim counts as raising it. Nothing new overlaps with #367. Answering here keeps the footprint's `sequenced:` line complete; the recommendation is the one the engineer already gave in Q4.
**Options:** *proceed and coordinate* (recommended; Q4's answer) · *sequence after #367* · *re-scope*.

**Answer:**
Proceed and coordinate with #367, as recommended, confirming Q4 for `glob:templates/containers.manifest`. (The engineer, 2026-12-13, in the conversation.)

### Q9 — #381 also changes `.devcontainer/README.md` and `templates/containers.manifest`: proceed, sequence after #381, or re-scope?

**Why it matters:** #381 (`fix/381-preserve-docker-desktop-cli-plugins`, assignee kbajpai, at `init` with its footprint now published and questions of its own open) lists `.devcontainer/README.md` and `templates/containers.manifest`; `overlap.sh` printed `glob:.devcontainer/README.md` and `glob:templates/containers.manifest`. #381 edits the README sections on the keychain over SSH on macOS, starting an issue's container from the home container, and the macOS per-platform notes; this plan edits only the tracker paragraph (line 732). The manifest rows differ (`codeo-serve.sh` there, `codeo-track.sh` here), so a conflict is unlikely.
**Options:** *proceed and coordinate* (recommended; the same answer as Q7) · *sequence after #381* · *re-scope* (not possible without dropping the documentation criterion).

**Answer:**
Proceed and coordinate with #381, as recommended and matching #381's Q11: different sections of `.devcontainer/README.md` (the tracker paragraph at line 732 against the macOS sections) and different rows of `templates/containers.manifest` (`codeo-track.sh` against `codeo-serve.sh`). (The engineer, 2026-12-13, in the conversation.)

## Notes

- 2026-12-14 — plan round 2 (send-back from qc.md round 1, F1-F4): the round-1 footprint block moved here from `## Outcome`; the plan file `docs/plans/2026-12-13-close-redaction-gaps-387.md` was amended in place (Task 3 added), approved by the engineer 2026-12-14. No new file is touched, so the footprint and the answers to Q4-Q9 stand.


- 2026-12-13 — explored read-only: `gh_cause` in `.devcontainer/codeo-track.sh` (lines 200-222, six `sed -E` rules, redact then cut at 200) and its template `templates/containers/.devcontainer/codeo-track.sh` (same code, placeholders for the repository name; manifest line `10 <sha> .devcontainer/codeo-track.sh`); `tests/track.test.sh` (`cause_redacts_every_credential_form`, 28 `redact_row` rows, and `cause_cut_never_splits_a_secret`); the one sentence the two pages share (`.devcontainer/README.md` line 732, `docs/home-checkout.md` line 160); `changelog.d/371.md` as the fragment's form; #371's `plan.md` and `qc.md` under `.codeo/done/371/`; #373's `plan.md` on its branch.
- 2026-12-13 — candidate rules tried with GNU `sed -E` on the issue's five lines and thirteen others: the four leaking shapes are redacted, the prose line is unchanged, and the existing behaviours checked (`token: /home/…`, "personal access token (HTTP 403)", `ssh://git@…`, `Digest`) hold. The results are quoted in Q1 and Q2.
- 2026-12-13 — my calls, each open to the engineer at the gate: (1) the JSON-quoted and space-before-colon headers are matched by allowing an optional quote and spaces between the name and the colon and an optional quote after it, and the value is still redacted to the end of the line; (2) a quote is added to the separators after `token`, so `token "…"` and `"token":"…"` are redacted and the quote is kept; (3) the rules move into one function of their own (stdin to stdout, nothing else in it) that `gh_cause` calls, which is the "one shared piece of code" #373 copies; (4) only constructs both GNU and BSD `sed -E` accept; (5) one pull request, a `changelog.d/387.md` fragment, template revision 11.
- 2026-12-13 — no invariants document, no shared environment and no `wiki` module are configured; the one suite is `shell` (`bash tests/run.sh`, no `filter`). No `CLAUDE.md` in the repository.
- 2026-12-13 — skills: `superpowers:brainstorming` used.
- 2026-12-13 — other workflows in flight (`inflight.sh --except 387`): #367 has a footprint and shares `templates/containers.manifest` (Q4). #373 shares no file but copies the rules (Q5). #366, #379 and #381 are at `init` with questions open, no footprint and no changed files, so there is nothing to compare yet; that is not the same as touching nothing. Draft footprint: `.devcontainer/codeo-track.sh`, `templates/containers/.devcontainer/codeo-track.sh`, `templates/containers.manifest`, `tests/track.test.sh`, `.devcontainer/README.md`, `docs/home-checkout.md`, `changelog.d/387.md`, the plan file; no wiki page; no exclusive resource.
- 2026-12-13 — no agy review asked for in this invocation.

- 2026-12-13 — plan approved by the engineer at the review gate; saved, unstaged, as `docs/plans/2026-12-13-close-redaction-gaps-387.md`. The answers to Q1-Q5 were given in the conversation and recorded here by the skill, attributed to the engineer.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-close-redaction-gaps-387.md` (committed `5765b79`, round 1; round 2 amends it in place, unstaged) |
| Shape | An executable plan with checkbox tasks and a Mermaid flow; no reference doc (a bug fix; the reasoning is in the plan and this dossier) |
| Tasks | 1. `redact_credentials` and its failing rows first (`tests/track.test.sh`, the template and `.devcontainer/` copy, the manifest stamp 10 → 11); 2. the two pages, `changelog.d/387.md` and the whole suite |

**Decisions.** The six `sed -E` rules move into one function, `redact_credentials` (standard input to standard output, nothing else), which `gh_cause` calls before the cut; #387 merges before #373 so #373 copies that one block (Q5). Rule 3 accepts a quote or spaces around the `Authorization` colon and redacts to the end of the line, except a tail of three or more lowercase words, optionally followed by ` (HTTP nnn)` (Q1); the exemption applies only when no `au` precedes the header name. Rule 4 allows a quote after `token`. Rule 5 allows a `/` only after a `:` in a URL's userinfo (Q2). `marker-cut-long` is a new assertion that the cause is exactly 200 characters, shown able to fail in a scratch copy (Q3). Nine of the new or changed rows fail before the change.
**Rejected.** A closed word list or only the issue's exact sentence for the prose exemption; redacting everything up to the last `@`, or a numeric-port exemption, in the URL rule; rewriting the `marker-cut` fixture; sequencing after #366, #367, #379 or #381 (Q4, Q6-Q9: all *proceed and coordinate*; the second to merge re-runs `bash scripts/containers.sh --stamp` and `--force`).
**Accepted limits, written in the pages.** A credential written as three or more lowercase words after `Authorization:` is printed; a URL with a port and a later `@` loses its host.
**Documentation the plan changes.** `.devcontainer/README.md` (line 732), `docs/home-checkout.md` (line 160), `changelog.d/387.md`. `docs/troubleshooting.md` stays true. No wiki module; no diagram changes.
**Intake questions resolved.** None open at intake. Out-of-scope work filed: none.
**Optional skills.** `engineering:system-design` and `engineering:architecture` were not used (no new component or technology choice); `superpowers:brainstorming` and `superpowers:writing-plans` were.

### Round 2 — 2026-12-14
(send-back from qc.md round 1)

**Plan.** `docs/plans/2026-12-13-close-redaction-gaps-387.md`, amended in place (left unstaged, approved by the engineer 2026-12-14): a header note on the rounds, Tasks 1 and 2 ticked, the revised rule table (rules 3 and 5), five round-2 decisions, five Review Focus lines and Task 3.

**Decisions.** F1: rule 5 runs to the last `@` again, with a `/` allowed only after a `:` (Q2's answer stands), so a user or password holding an `@` is redacted as before this issue; the accepted over-redaction grows to a URL with a `:` before its first `/` and any later `@`. F2 and F3: the prose exemption needs the name `authorization` once on the line, with no prefix class (the glued `metaAuthorization: … authorization: …` leak is closed, and `unauthorized: authorization: required for this endpoint` is kept, so the pages' sentence is true). F4: a tail that starts `bearer `, `basic ` or `token ` is redacted. F5: single-quote rows added; the `=`-for-colon form and the `)` assumption of `marker-cut-long` are not taken. F6 (the `wiki-fingerprint` timing failure) is not this change's; Task 3 says how to report it. No question was raised: the issue's rule "where a rule cannot tell, it keeps redacting" settles each, and Q1 and Q2 stand.

**Tasks.** 3: eleven rows in `tests/track.test.sh` (seven fail before the change), the rule 3 branch lines and rule 5 in the template, stamp 11 to 12 and refresh, the two clauses of the pages' sentence, the fragment's revision, the whole suite.

**Documentation pages the plan changes.** `.devcontainer/README.md`, `docs/home-checkout.md` (the same sentence); `changelog.d/387.md`. No others.

**Checks.** The round-2 program was run with GNU `sed -E` on the 28 rows that predate this issue, round 1's rows and round 2's rows, all pass; BSD `sed` was not run (POSIX labels and branches only). `overlap.sh --outside 387` and `overlap.sh 387` print nothing, so the footprint and the answers to Q4-Q9 stand.

**agy.** Not asked for. No `/codeo:issue` filed; optional `engineering` skills not used.

### Footprint

```
files:      .devcontainer/codeo-track.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers.manifest, tests/track.test.sh, .devcontainer/README.md, docs/home-checkout.md, changelog.d/387.md, docs/plans/2026-12-13-close-redaction-gaps-387.md
wiki:       none
exclusive:  none
sequenced:  beside #367 — templates/containers.manifest, different lines (Q4, Q8); beside #366 — .devcontainer/codeo-track.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers.manifest (Q6); beside #379 — .devcontainer/README.md, templates/containers.manifest (Q7); beside #381 — .devcontainer/README.md, templates/containers.manifest (Q9); #387 merges before #373, which copies redact_credentials (Q5)
```


## Log

- 2026-12-13 — Q1-Q5 raised · cost: codeo 1.1.1 · 2m · fable-5-2 94k in + 566k cached / 14k out · time: model 2m18s · tools 0m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m28s · on linux-x86_64
- 2026-12-13 — plan approved and saved: docs/plans/2026-12-13-close-redaction-gaps-387.md; Q6-Q8 raised (overlaps with #366, #379, #367) · cost: codeo 1.1.1 · 9m · fable-5-2 100k in + 680k cached / 15k out · sonnet-5-5 133k in + 1.4M cached / 25k out · time: model 5m31s · tools 0m37s · network 0m00s · engineer 2m31s · idle 0m00s · wall 8m39s · on linux-x86_64
- 2026-12-13 — Q6-Q8 answered; Q9 raised (overlap with #381) · cost: codeo 1.1.1 · 10m · fable-5-2 100k in + 680k cached / 15k out · sonnet-5-5 143k in + 2.1M cached / 30k out · time: model 5m55s · tools 0m54s · network 0m00s · engineer 3m33s · idle 0m00s · wall 10m22s · on linux-x86_64
- 2026-12-13 — planned: docs/plans/2026-12-13-close-redaction-gaps-387.md (Q9 answered, overlaps settled) · cost: codeo 1.1.1 · 14m · fable-5-2 100k in + 680k cached / 15k out · sonnet-5-5 146k in + 2.6M cached / 32k out · time: model 6m16s · tools 1m07s · network 0m00s · engineer 6m29s · idle 0m00s · wall 13m52s · on linux-x86_64
- 2026-12-14 — planned round 2: docs/plans/2026-12-13-close-redaction-gaps-387.md (send-back from qc.md round 1) · cost: codeo 1.1.1 · 6m · fable-5-2 310k in + 1.3M cached / 14k out · sonnet-5-5 35k in + 931k cached / 4k out · time: model 2m35s · tools 0m46s · network 0m00s · engineer 2m45s · idle 0m00s · wall 6m06s · on linux-x86_64
