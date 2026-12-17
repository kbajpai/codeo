# Issue #455 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/455 |
| Branch | `feat/455-add-cross-cutting-agy-pr` |
| Updated | 2026-12-16 |

## Where this stands

Plan approved and written to `docs/plans/2026-12-17-agy-pr-review-point-455.md` (unstaged). Nothing is open. Next: `/codeo:implement`.

## Questions

### Q1 — Does `pr` stage its own inputs, take them as files, or both?

**Why it matters:** every point today is `run <point> <file>...` with at least one file, and the caller makes the files. The first acceptance criterion writes the call bare, `bash scripts/review.sh manifest pr`, while the requirements say "stage the full branch diff … or accept explicit diff/file inputs". The answer decides the argument parser, the usage line, what #457's `gate.prReview` has to pass, and what the "input-guard refusal" test refuses.
**Options:**
- **(a) Self-staging, with an optional `--base <ref>` and optional extra files (recommended).** `review.sh manifest|run pr [--base <ref>] [<file>...]`. The script writes `diff.patch` (`git diff <base>...HEAD`) and `files.txt` (`git diff --name-status <base>...HEAD`) into the scratch `input/` itself and runs the header guard on both; `<base>` defaults to `origin/<baseBranch>`. Extra files (a pull request description, say) go through the same path, name and header guard as at any other point; one named `diff.patch` or `files.txt` is refused with exit 2 as a duplicate. The bare call of the criterion works, and a caller needs no temp directory.
- **(b) Self-staging only.** As (a) without extra files: any file argument is a usage error. Smallest surface; the input-guard test can then only show a dossier header line inside the diff being refused.
- **(c) Explicit files only.** `run pr diff.patch files.txt`, the caller runs `git diff`. No parser change, but the bare call in the criterion fails with a usage error, and the size cap (Q2) and the empty-diff rule (Q3) move to every caller.

**Answer:**
Option (a) (the engineer, in the conversation, 2026-12-17): self-staging with optional `--base <ref>` and optional extra files. `diffstat.txt` is reserved beside `diff.patch` and `files.txt` as a duplicate-name refusal (always, not only when cut); `git diff` runs with `--no-ext-diff`; `plansDir` is read from config (default `docs/plans`) for the exclusion pathspec beside `.codeo`.

### Q2 — What is the size cap on the diff, and what happens above it?

**Why it matters:** the issue asks for "a clear size guard/cap and diffstat summary if large" and gives neither a number nor the behaviour. The repository copy is at `HEAD`, so agy can still read every changed file whole; the cap only bounds the diff text. The answer decides whether a large pull request is reviewed in a reduced form or refused, and whether the config schema changes (a new key touches `docs/configuration.md`, the schema and doctor's `config-keys` check).
**Options:**
- **(a) Cut at a fixed 400000 bytes, add `diffstat.txt`, no config key (recommended).** Up to the cap `diff.patch` is the whole diff. Above it, `diff.patch` is cut at the cap and ends with a line `[cut: N more bytes]`, a third input `diffstat.txt` (`git diff --stat <base>...HEAD`) is added, the manifest says `diff.patch  400000 bytes (cut from N)`, and the prompt tells agy to read the changed files under `repo/` for what the cut removed. The number is a constant in the script; `CODEO_REVIEW_PR_DIFF_MAX` overrides it for the tests only, as `CODEO_REVIEW_TIMEOUT_GRACE` does for the grace period.
- **(b) The same, with a config key** `review.agy.prDiffMaxBytes` (default 400000). A project can tune it; costs a seventh `review.agy` key, a `settings` line, the schema and the configuration page.
- **(c) Refuse above the cap.** Exit 15 `refused input — diff.patch: larger than N bytes`. Simple and loud, but the largest pull requests, the ones most in need of a wide review, get none.
- **(d) Above the cap, send no diff at all:** only `files.txt` and `diffstat.txt`, and agy reads the files from `repo/`. It then sees the new state but not what changed.

A different number is welcome with any option; 400000 bytes is roughly 100k tokens of diff, and the largest recent pull request here (#449) was well under it.

**Answer:**
Option (a) (the engineer, in the conversation, 2026-12-17): fixed 400000-byte cap, `diffstat.txt` above it, `CODEO_REVIEW_PR_DIFF_MAX` as a test seam, no config key. The `[cut: N more bytes]` trailer starts on its own line in case the cut lands mid-line, and the manifest total counts the actual staged bytes.

### Q3 — What does `pr` do when the diff is empty?

**Why it matters:** the fourth criterion wants "empty-diff handling" tested and does not say what it is. A branch with no commit past `<base>`, or whose only changes are under `.codeo/`, has nothing to review. The answer is the exit code #457's gate will read.
**Options:**
- **(a) Exit 0, no agy call, an empty findings document (recommended).** `manifest pr` prints `review: nothing to send to agy (pr): no changes between <base> and HEAD` and exits 0. `run pr` prints that line on stderr and, on stdout, `{"summary": "No changes between <base> and HEAD; agy was not called.", "findings": []}`; nothing is appended to `agy-runs.jsonl`. A caller that reads exit 0 and no blocking finding as "clear" gets the right answer, and the summary says in words that no review took place.
- **(b) Exit 2 with `codeo: nothing to review: no changes between <base> and HEAD`.** Never prints a findings document agy did not write, which is the stricter reading of "an answer of any other shape is a failure, never an empty no-findings". Every caller then has to tell this exit 2 from a bad setting.
- **(c) A new exit code** (16, `nothing to review`). Unambiguous for a gate; adds a seventh cause to the exit table, the docs and troubleshooting.

**Answer:**
Option (a) (the engineer, in the conversation, 2026-12-17): exit 0, empty findings JSON, no agy call, nothing written to `agy-runs.jsonl`. The input guard runs on any extra files before the empty-diff short-circuit, so a refused input still exits 15.

### Q4 — Does any skill call `pr` in this issue?

**Why it matters:** the issue says the point runs "once, on demand (before `/codeo:close` or from the local merge-queue gatekeeper)" and its criteria name only the script, its help text and `docs/review-engine.md`. If `/codeo:close` (or `/codeo:qc`) gained a step or a cue for it, the plan would add tasks under `skills/**`, take the exclusive `skill:<name>` lease, and change `tests/agy-cue.test.sh`, which today asserts that `/codeo:close` has no review point. `pr` always sends the whole committed tree to Google, so who gives the yes also depends on this.
**Options:**
- **(a) No skill calls it; the engineer runs it by hand, and #457 wires its own call (recommended).** `docs/review-engine.md` gets a section for the `pr` point saying it has no cue and no host skill, shows the two commands (`manifest pr`, then `run pr`), and says that running the command is the engineer's consent to the send, with `manifest pr` as the way to see the files and bytes first. Nothing under `skills/**` changes.
- **(b) Add an optional step to `/codeo:close`,** on the words `agy pr`, before the pull request is opened: manifest, explicit yes, run in the background, findings shown and recorded in `close.md`. A real feature of its own; I would file it with `/codeo:issue` and keep it out of this plan.

**Answer:**
Option (a) (the engineer, in the conversation, 2026-12-17): no skill calls `pr` in this issue; on-demand use is documented in `docs/review-engine.md`, and skill integration, if wanted, is separate from #455 and #457. The Notes calls are accepted.

## Notes

What the change touches, as read from the code:

- `scripts/review.sh`: the header comment (lines 4-29), `usage` (58), `point_parts` (294-312; the `*)` arm already gives `prompt-pr.txt` with `findings.schema.json` and `valid_findings`), and `run` (630-865): the point list at 637, the `[[ $# -ge 2 ]]` arity check at 634, the forced `repo_context` lines at 741-744, and the staging loop at 767-775.
- `lib/review/prompt-pr.txt` is new. `tests/review.test.sh:822-837` already requires every `lib/review/prompt-*.txt` to forbid shell commands, and each prompt that can get a copy to name `repo-files.txt`.
- The three places that spell the point list in full and are asserted by tests: `review.sh:58` with `tests/review.test.sh:1178`, and `review.sh:638` with `tests/review-wiki.test.sh:221`.
- `docs/review-engine.md`: the status banner, the Contents table, "What agy receives" (the per-point table and the sentence on which points get the copy), "The manifest", "Privacy" and "What is recorded of a run" (the `point` field's examples).
- `changelog.d/455.md` is new (`CONTRIBUTING.md` → Changelog entries).

Calls I made myself; say so at the approval gate if any is wrong:

- **The findings schema stays as it is** (`title`, `severity`, `where`, `detail`). The issue's "path/line, claim, suggested fix" map onto `where` and `detail`, and the prompt asks for the claim and the fix in `detail`. A new schema would break "the same structured findings JSON".
- **The diff is committed work only,** `<base>...HEAD`, matching the repository copy at `HEAD`; uncommitted changes are not in it.
- **`.codeo/` and the plans directory are left out of the diff,** by pathspec, as they are left out of the repository copy; a dossier never reaches agy and the plan document is not what this review is for.
- **No fetch.** `review.sh` makes no network call of its own today; `<base>` is read as the local ref stands. A `<base>` that does not resolve is `codeo: cannot diff against <base>` and exit 1.
- **`pr` forces `repoContext` on** in the same three-line block that forces it for `map`, and never reads `mapRepos`.
- **Recording is unchanged:** `codeo_agy_record pr …` through the existing line, so the `point` field reads `pr`.

Out of scope and not filed: nothing found so far.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-17-agy-pr-review-point-455.md` (unstaged, awaiting commit) |
| Shape | an executable plan under `docs/plans/`, six TDD tasks; no reference doc |

**Decisions (Q1-Q4, all the recommended options):** `pr` stages its own inputs with an optional `--base <ref>` (default `origin/<baseBranch>`) and optional extra files; `diffstat.txt` is a reserved name, `git diff` runs with `--no-ext-diff`, and the plans directory is read from config. The diff is cut at 400000 bytes (`CODEO_REVIEW_PR_DIFF_MAX` for tests only, no config key) with the trailer on its own line and the manifest counting staged bytes. An empty diff exits 0 with empty findings, no agy call and no record, after every input guard. No skill calls `pr` in this issue.

**Rejected:** self-staging only; explicit files only; a config key for the cap; refusing or dropping the diff above the cap; exit 2 or a new exit code for an empty diff; an optional `/codeo:close` step (a separate issue if wanted); a new findings schema.

**Documentation the plan changes:** `docs/review-engine.md` (new `The PR review` section and six existing sections) and the `review.agy.repoContext` row of `docs/configuration.md`. No wiki module.

**Intake questions resolved:** none. **Overlap:** `overlap.sh 455` printed nothing; #456 and #457 are at `init` with no footprint. No exclusive resource, so no lease.

### Footprint

```
files:      scripts/review.sh, lib/review/prompt-pr.txt, tests/review-pr.test.sh, tests/review.test.sh, tests/review-wiki.test.sh, tests/review-docs.test.sh, docs/review-engine.md, docs/configuration.md, changelog.d/455.md, docs/plans/2026-12-17-agy-pr-review-point-455.md
wiki:       none
exclusive:  none
sequenced:  none
```


## Log

- 2026-12-16 — Q1-Q4 raised · cost: codeo 1.2.0 · 2m · fable-5-2 133k in + 632k cached / 10k out · time: model 1m42s · tools 0m08s · network 0m01s · engineer 0m00s · idle 0m00s · wall 1m51s · on linux-x86_64
- 2026-12-17 — Q1-Q4 answered; plan drafted, awaiting approval · cost: codeo 1.2.0 · 24m · fable-5-2 138k in + 785k cached / 11k out · sonnet-5-5 164k in + 1M cached / 20k out · time: model 4m10s · tools 0m12s · network 0m04s · engineer 19m08s · idle 0m00s · wall 23m34s · on linux-x86_64
- 2026-12-17 — planned: docs/plans/2026-12-17-agy-pr-review-point-455.md · cost: codeo 1.2.0 · 27m · fable-5-2 138k in + 785k cached / 11k out · sonnet-5-5 168k in + 1.6M cached / 24k out · time: model 4m23s · tools 0m12s · network 0m25s · engineer 21m35s · idle 0m00s · wall 26m35s · on linux-x86_64
