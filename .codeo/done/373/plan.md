# Issue #373 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/373 |
| Branch | `feat/373-review-sh-surface-cause-exit` |
| Updated | 2026-12-13 |

## Where this stands

Q1-Q3 answered (all option (a)). The plan is drafted at `.codeo/373/plan-draft.md` (not committed), but Planned and approved: `docs/plans/2026-12-13-review-exit14-diagnostics-373.md` (unstaged). No overlap found. Sequenced after #387: next is `/codeo:implement`, once #387 has merged.

## Questions

### Q1 — Where does the exit-14 diagnostic log live, and who removes it?

**Why it matters:** `cleanup` removes everything `review.sh` makes today, and the calling skill removes its own `mktemp -d` directory after the run, so the log needs a place neither of them deletes. The place decides the file's name, its permissions, whether old logs pile up, and what the docs tell the engineer to do with it.
**Options:**
- **(a) A file of its own in the temporary directory, never removed by codeo (recommended).** `mktemp "${TMPDIR:-/tmp}/codeo-agy-unusable.XXXXXX"`, mode 600, outside the repository (the run already refuses a `TMPDIR` inside it). One file per failed run; the docs say it is the engineer's to delete, and the system's own temp cleaning takes the rest. Nothing in the repository or `.codeo/` changes.
- **(b) As (a), and each run first deletes `codeo-agy-unusable.*` files older than 7 days.** No pile-up, at the cost of `review.sh` deleting files a run did not make.
- **(c) One fixed file under the repository's state, `.codeo/agy-unusable.log`, overwritten by each failure.** Easy to find and never piles up, but it puts agy's raw answer (which can quote the diff or the committed tree) inside the checkout, needs an ignore rule so it is never committed, and the input guard and `export_copy` already treat `.codeo` as off limits.

**Answer:**
(a) A file of its own in `${TMPDIR:-/tmp}` (`codeo-agy-unusable.XXXXXX`, mode 600), outside the repo, never deleted by codeo (the system's temp cleaning, or the engineer, removes it).

### Q2 — Which redaction rules apply, and what does "sensitive paths" mean?

**Why it matters:** the issue asks for "the repository's existing secret-redaction standards" and for redacting "sensitive paths", and the two are not the same list. The only redaction code today is `gh_cause` in `.devcontainer/codeo-track.sh` (#371): GitHub token prefixes, the word after `Bearer`, everything after `Authorization:`, 20 or more token characters after `token`, the userinfo of a URL, and any run of 40 or more hex digits. It has no rule for a path and none for Google's credentials, which are the ones an agy run can print (`ya29.` access tokens, `1//` refresh tokens, `AIza` API keys, the query string of an `accounts.google.com/o/oauth2` sign-in URL, which `tests/fixtures/agy/capture.sh` already replaces by hand). `codeo-track.sh` is a managed container template that runs without the plugin, so `review.sh` cannot source it.
**Options:**
- **(a) The #371 rules copied into `review.sh`, plus the four Google forms, plus the home directory written as `~` (recommended).** One function, applied line by line to both streams before anything is written to the log or to the stderr line. "Sensitive paths" is read as: the engineer's home directory (which carries the login) becomes `~`; other paths stay, because the scratch path and `input/…` names are what make the log useful. A test pins that the #371 rules in the two files stay the same text.
- **(b) The #371 rules only, copied unchanged.** Exactly the existing standard and nothing else; a Google token in agy's output would reach the log, and no path is touched.
- **(c) As (a), and every absolute path is replaced by its base name.** Hides the most, and makes the log much harder to use for the diagnosis it exists for.

**Answer:**
(a) Copy the #371 rules from `codeo-track.sh` into `review.sh` (with a parity test), add the four Google credential forms (`ya29.`, `1//`, `AIza`, and `accounts.google.com/o/oauth2` query strings), and replace `$HOME` with `~` (guarding against an empty or `/` `$HOME` so it does not rewrite bare slashes).

### Q3 — Is the log's path part of the one `codeo: agy not run:` line, and do the skills' texts change?

**Why it matters:** the skills that call `review.sh` (`plan`, `issue`, `triage`, `qc`, `wiki`, `init`, `implement`) read that one stderr line and show it as the warning. If the path is inside the line, they relay it with no change to any skill. A separate line, or an instruction in each skill to mention the log, means editing files under `skills/**`, which is an exclusive resource: this plan would then take a lease per skill and wait behind any other workflow that holds one.
**Options:**
- **(a) Inside the line, no skill text changes (recommended).** `codeo: agy not run: unusable output — agy denied: Bash (command); jetski: no output produced … ; log: /tmp/codeo-agy-unusable.Ab12Cd`. The denied actions come first, then the first line of stderr when `response` is empty (redacted, at most 300 characters, as the `agy error` detail is cut today), then the path. With neither a denied action nor an empty response, the sentence printed today stays and only `; log: <path>` is added. Only `scripts/review.sh`, its tests and the two doc pages change.
- **(b) A second stderr line, `codeo: agy log: <path>`, no skill text changes.** Keeps the first line short; a skill that shows only the `agy not run` line would drop the path.
- **(c) As (a) or (b), and each calling skill's text says to tell the engineer where the log is.** Seven skills edited and seven `skill:<name>` leases taken.

**Answer:**
(a) Include `; log: <path>` inside the single `codeo: agy not run:` stderr line, with no skill text changes.

### Q4 — #387 is rewriting the redaction rules this plan copies: proceed, sequence after it, or re-scope?

**Why it matters:** Q2's answer copies the six `gh_cause` rules of `.devcontainer/codeo-track.sh` into `review.sh` and pins them with a parity test. Issue #387 (`fix/387-close-remaining-gaps-codeo-track`, assignee kbajpai, at `plan`, no footprint yet, no changed files) closes five gaps in those same rules (JSON-quoted and space-before-colon `Authorization`, a quoted `token` value, a URL password with `/`, and `authorization: required for this endpoint` losing its words), and says in its own text that #373 "is meant to reuse the same rules, so the gaps should be closed before it builds on them". Nothing in either workflow's files overlaps today, so `overlap.sh` would not flag it; the coupling is the copied text. Whichever merges second has a failing parity test, or a copy of rules that are already out of date.
**Options:**
- **sequence after #387 (recommended).** #373 is implemented once #387 has merged, copies the rules as they then stand, and the parity test pins them. Costs waiting for #387's plan, implementation and merge; the plan text stays as drafted (Task 1's rule list is read from the file at that time, not fixed here).
- **proceed and coordinate.** #373 copies today's rules now. The parity test fails in #387's branch the moment it edits `gh_cause`, so its implementer updates `review.sh`'s copy in the same pull request (a file this plan also changes). Costs a merge conflict risk in `scripts/review.sh` and a note on #387.
- **re-scope.** #373 drops the copied rules and the parity test: the redaction function carries only the Google forms and `~`, and the six #371 rules are added by a follow-up after #387. Fastest, but the first release of the log would not redact `Bearer`, `ghp_` and the rest, which fails the issue's third criterion as written.

**Answer:**
Sequence after #387. Wait for #387 to merge before implementing #373, so `review.sh` copies the fixed redaction rules directly from `codeo-track.sh` (especially the JSON-quoted `Authorization`/`token` fixes, which matter for agy's JSON stdout) and the parity test stays green without forcing #387 to touch `scripts/review.sh`.

## Notes

- 2026-12-13 — explored read-only: `scripts/review.sh` (`agy_failure_cause` and `agy_failure_detail` at 325-362: exit 14 prints one fixed sentence; `cleanup` at 414-432 removes `out_file` and `err_file_global`; `run` classifies at 740-750), `tests/review.test.sh` (cases on one `for c in …` line; exit 14 pinned by the `garbage` and `wrong-shape` stub modes and the map/tests limit cases), `tests/fixtures/agy/stub-agy.sh` (a `reply` mode prints any file as stdout, but no mode writes stderr or a denied action), `.devcontainer/codeo-track.sh` `gh_cause` (the #371 redaction, a `sed -E` list), `docs/review-engine.md` (When agy does not run), `docs/troubleshooting.md` (the unusable-output entry), `tests/review-docs.test.sh` (pins doc wording), `changelog.d/`, and the plan for #372 as the house form.
- 2026-12-13 — what a real denied run prints (recorded in `.codeo/done/372/issue.md`, agy 1.5.30): exit 0, `"status":"SUCCESS"`, `"response":""`, no `structured_output`, `"denied_actions":[{"action":"command","display_name":"Bash"}]`, and on stderr `jetski: no output produced — a tool required the "command" permission that headless mode cannot prompt for, so it was auto-denied...`.
- 2026-12-13 — decisions taken without a question, each open to the engineer at the gate: only exit 14 keeps a log (exits 10-13 and 15 already print agy's own message or need none, and the issue scopes this to 14); each stream is cut at 65536 bytes in the log with a line saying how many bytes were dropped; the log opens with a short header (date, point, agy's exit code, the cause line) so it stands alone; when the log cannot be written the run still exits 14 and the line ends `; log: not kept (<why>)`; a denied action is printed as `<display_name> (<action>)`, at most 5 of them, each stripped to printable characters; the stub gains one mode for the denied run (stdout and stderr as recorded above) and a way to put a planted secret on each stream; one pull request.
- 2026-12-13 — not in scope, from the issue: why agy tries a shell command (#372, merged); logging on successful runs.
- 2026-12-13 — skills: `superpowers:brainstorming` used. `engineering:system-design` and `engineering:architecture` are not installed here and no new component or technology choice calls for them.
- 2026-12-13 — other workflows in flight (`inflight.sh --except 373`): #366 (`feat/366-run-shellcheck-ci-add-macos`, kbajpai) is at `init` with questions open, no footprint and no changed files, so there is nothing to compare yet; that is not the same as touching nothing. #367 (`feat/367-use-gtimeout-fallback-across-all`, kbajpai) has a footprint and none of its files is one this plan would change (it has `changelog.d/367.md` and `docs/handoff.md`; this plan has `scripts/review.sh`, `tests/review.test.sh`, `tests/review-docs.test.sh`, `tests/fixtures/agy/stub-agy.sh`, `docs/review-engine.md`, `docs/troubleshooting.md`, `changelog.d/373.md` and the plan file). No overlap question so far; `overlap.sh` runs once the footprint is written.
- 2026-12-13 — second pass: `inflight.sh --except 373` now also lists #366, #379, #381 (at `init`, questions open) and #387 (at `plan`), none with a footprint or changed files, and #367, whose files share nothing with this plan. #387 is the one that matters (Q4). Draft footprint: `scripts/review.sh`, `tests/review.test.sh`, `tests/review-docs.test.sh`, `tests/fixtures/agy/stub-agy.sh`, `docs/review-engine.md`, `docs/troubleshooting.md`, `changelog.d/373.md`, `docs/plans/2026-12-13-review-exit14-diagnostics-373.md`; no wiki page; no exclusive resource.
- 2026-12-13 — no agy review asked for in this invocation.
- 2026-12-13 — plan approved by the engineer.
- 2026-12-14 — #387 merged (PR #419, `b830b4c`); the branch was brought up to date with `main`. #387 moved the rules into a standalone `redact_credentials` function in `codeo-track.sh`, so Task 1 of the plan now copies that function and the parity test compares the function body (a mechanical adaptation within Q4's answer; no scope change).


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-13-review-exit14-diagnostics-373.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `docs/plans/`, three checkbox tasks each with its proof command; no reference doc |

**Decisions.** Q1: the log is `${TMPDIR:-/tmp}/codeo-agy-unusable.XXXXXX`, mode 600, never deleted by codeo. Q2: `review.sh` copies the `gh_cause` rules from `codeo-track.sh` (parity test), adds `ya29.`, `1//`, `AIza` and OAuth query strings, and writes `$HOME` as `~` (skipped when empty or `/`). Q3: `; log: <path>` sits inside the one `codeo: agy not run:` line, no skill text changes. Q4: sequenced after #387, so the copied rules are the fixed ones. Own calls: only exit 14 keeps a log; redact before cut (300 characters in the line, 65536 bytes per stream in the log); stderr quoted only when the response is empty or stdout is not JSON; at most 5 denied actions; a log that cannot be written leaves exit 14 and says `not kept`; one stub variable, `AGY_STUB_STDERR`.

**Rejected.** A 7-day prune; a log under `.codeo/`; the #371 rules alone; cutting paths to base names; a second stderr line; editing seven skills; proceeding without #387; dropping the copied rules; a stub mode per scenario.

**Documentation the plan changes.** `docs/review-engine.md`, `docs/troubleshooting.md`, `changelog.d/373.md`, pinned in `tests/review-docs.test.sh`. No wiki module.

**Open.** Nothing in the plan. `/codeo:implement` must wait until #387 has merged. No intake question resolved here, no `/codeo:issue` filed; `engineering:system-design` and `engineering:architecture` are not installed and were not needed. No agy review requested.

### Footprint

```
files:      scripts/review.sh, tests/review.test.sh, tests/review-docs.test.sh, tests/fixtures/agy/stub-agy.sh, docs/review-engine.md, docs/troubleshooting.md, changelog.d/373.md, docs/plans/2026-12-13-review-exit14-diagnostics-373.md
wiki:       none
exclusive:  none
sequenced:  after #387 — #387 rewrites the gh_cause rules this plan copies; implement once it has merged (Q4)
```

## Log

- 2026-12-13 — Q1-Q3 raised · cost: codeo 1.1.1 · 2m · fable-5-2 102k in + 876k cached / 9k out · time: model 1m30s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m37s · on linux-x86_64
- 2026-12-13 — Q4 raised (draft written, held back) · cost: codeo 1.1.1 · 12m · fable-5-2 107k in + 997k cached / 10k out · sonnet-5-5 144k in + 862k cached / 23k out · time: model 4m41s · tools 0m18s · network 0m00s · engineer 7m21s · idle 0m00s · wall 12m20s · on linux-x86_64
- 2026-12-13 — planned: docs/plans/2026-12-13-review-exit14-diagnostics-373.md · cost: codeo 1.1.1 · 17m · fable-5-2 107k in + 997k cached / 10k out · sonnet-5-5 150k in + 1.7M cached / 30k out · time: model 5m24s · tools 0m28s · network 0m00s · engineer 11m07s · idle 0m00s · wall 16m59s · on linux-x86_64
