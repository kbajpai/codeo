# Issue #373 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/373 |
| Branch | `feat/373-review-sh-surface-cause-exit` |
| Updated | 2026-12-13 |

## Where this stands

Q1-Q3 answered (all option (a)); no follow-up raised. The plan is drafted at `.codeo/373/plan-draft.md` and waits at the review gate.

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

## Notes

- 2026-12-13 — explored read-only: `scripts/review.sh` (`agy_failure_cause` and `agy_failure_detail` at 325-362: exit 14 prints one fixed sentence; `cleanup` at 414-432 removes `out_file` and `err_file_global`; `run` classifies at 740-750), `tests/review.test.sh` (cases on one `for c in …` line; exit 14 pinned by the `garbage` and `wrong-shape` stub modes and the map/tests limit cases), `tests/fixtures/agy/stub-agy.sh` (a `reply` mode prints any file as stdout, but no mode writes stderr or a denied action), `.devcontainer/codeo-track.sh` `gh_cause` (the #371 redaction, a `sed -E` list), `docs/review-engine.md` (When agy does not run), `docs/troubleshooting.md` (the unusable-output entry), `tests/review-docs.test.sh` (pins doc wording), `changelog.d/`, and the plan for #372 as the house form.
- 2026-12-13 — what a real denied run prints (recorded in `.codeo/done/372/issue.md`, agy 1.5.30): exit 0, `"status":"SUCCESS"`, `"response":""`, no `structured_output`, `"denied_actions":[{"action":"command","display_name":"Bash"}]`, and on stderr `jetski: no output produced — a tool required the "command" permission that headless mode cannot prompt for, so it was auto-denied...`.
- 2026-12-13 — decisions taken without a question, each open to the engineer at the gate: only exit 14 keeps a log (exits 10-13 and 15 already print agy's own message or need none, and the issue scopes this to 14); each stream is cut at 65536 bytes in the log with a line saying how many bytes were dropped; the log opens with a short header (date, point, agy's exit code, the cause line) so it stands alone; when the log cannot be written the run still exits 14 and the line ends `; log: not kept (<why>)`; a denied action is printed as `<display_name> (<action>)`, at most 5 of them, each stripped to printable characters; the stub gains one mode for the denied run (stdout and stderr as recorded above) and a way to put a planted secret on each stream; one pull request.
- 2026-12-13 — not in scope, from the issue: why agy tries a shell command (#372, merged); logging on successful runs.
- 2026-12-13 — skills: `superpowers:brainstorming` used. `engineering:system-design` and `engineering:architecture` are not installed here and no new component or technology choice calls for them.
- 2026-12-13 — other workflows in flight (`inflight.sh --except 373`): #366 (`feat/366-run-shellcheck-ci-add-macos`, kbajpai) is at `init` with questions open, no footprint and no changed files, so there is nothing to compare yet; that is not the same as touching nothing. #367 (`feat/367-use-gtimeout-fallback-across-all`, kbajpai) has a footprint and none of its files is one this plan would change (it has `changelog.d/367.md` and `docs/handoff.md`; this plan has `scripts/review.sh`, `tests/review.test.sh`, `tests/review-docs.test.sh`, `tests/fixtures/agy/stub-agy.sh`, `docs/review-engine.md`, `docs/troubleshooting.md`, `changelog.d/373.md` and the plan file). No overlap question so far; `overlap.sh` runs once the footprint is written.
- 2026-12-13 — no agy review asked for in this invocation.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-13 — Q1-Q3 raised · cost: codeo 1.1.1 · 2m · fable-5-2 102k in + 876k cached / 9k out · time: model 1m30s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m37s · on linux-x86_64
