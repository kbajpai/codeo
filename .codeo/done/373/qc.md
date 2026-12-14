# Issue #373 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/373 |
| Branch | `feat/373-review-sh-surface-cause-exit` |
| Updated | 2026-12-14 |

## Where this stands

Round 2 is done and the verdict is clear: nothing blocking. Round 1's non-blocking findings F1-F6 stand, and round 2 adds F7 and F8, also non-blocking. The CI failure that sent the branch back (round 1's test depended on SIGPIPE) is fixed by `c2cfafa`. No question is open. Next: `/codeo:close`.

## Questions

### Q1 — Overlap with #379 on `glob:docs/troubleshooting.md`: proceed beside it, sequence after it, or re-scope?

**Why it matters:** `overlap.sh 373` printed `379 docs/troubleshooting.md` and `379 glob:docs/troubleshooting.md`. #379 (`feat/379-make-codeo-open-attach-vs`, assignee kbajpai, step `close`, its latest qc verdict "round 4 — clear — forward to /codeo:close") also changes `docs/troubleshooting.md`. Its change is in the `codeo list` / `home` / `open` … **Symptom** line of a container entry. This branch changes only the `agy did not run: unusable output.` entry. The two hunks are in different entries, so a textual conflict is unlikely, and neither branch changes the `(N entries)` count line on its own account. #379's own footprint already records `beside #373 — docs/troubleshooting.md (Q8)`. #379 is about to merge, and whichever lands second merges the other through its sync.
**Options:** proceed and coordinate (recommended: the edits are in different entries; if #379 merges first, this branch's next sync picks it up, and the qc-verdict and close steps re-check) · sequence after #379 · re-scope.

**Answer:**
Proceed and coordinate.

## Notes

- 2026-12-14 — `sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))` (`35e07b3 feat: run shellcheck in CI and add a macOS portability job (#366) (#423)`); no `also changed on main:` lines. Graded base will be `35e07b36b8c336d0e6afafef50d3f5fb11105c9d` if the round goes on from this tree.
- 2026-12-14 — `scope.sh origin/main HEAD`: `suite.shell=true` (also: `scope: suite shell needed for unclassified paths: .codeo/373/{implement,init,issue,plan}.md, changelog.d/373.md`). No `deploy=` line; no shared environment is configured.
- 2026-12-14 — `overlap.sh --outside 373` printed `tests/agy-roles.test.sh`, `tests/fixtures/wiki-lib.sh`, `tests/review-wiki.test.sh`. These are files the branch changed outside its footprint; the finding is classified when the round is written.
- 2026-12-14 — Widen `review.sh`'s redaction beyond `codeo-track.sh` parity to cover generic `api_key`/`x-api-key`/`password`/`Cookie`/`client_secret` values, `GOCSPX-`, `sk-` keys and the OAuth `code=` parameter, in both `review.sh` and `codeo-track.sh` together (QC round 1, F1).

## Outcome

### Round 1 — 2026-12-14

Graded base: 35e07b36b8c336d0e6afafef50d3f5fb11105c9d

Behind: merged 1 commit(s) from origin/main before grading

Graded tree: `9212fee` (product code identical to `20a4109`, the implement hand-off; only dossier commits and the sync followed). `overlap.sh 373` printed `379 docs/troubleshooting.md`; Q1 answered "Proceed and coordinate". No `also changed on main:` lines.

#### Commands and output

- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: `.codeo/373/*.md`, `changelog.d/373.md`). No `deploy=` line; no shared environment is configured, so step 9 does not apply.
- Build, `shell` suite `build` = `true`: exit 0.
- Full suite, `bash tests/run.sh`, run whole because the diff alters `scripts/review.sh`, which the criteria depend on: `all cases passed`, `rc=0`. No `codeo-agy-unusable.*` file was left in the real `/tmp` afterwards (0 found).
- `bash tools/shellcheck.sh` (the CI gate, new on main with #366): exit 0 over its whole scope, which includes `scripts/review.sh`.
- End to end against the stub (`AGY_STUB_MODE=reply`, empty `response`, `denied_actions` `Bash (command)`, a `ya29.` token, a `ghp_` token, `$HOME` in stdout, `Authorization: Bearer abc123def456` on stderr), scratch `TMPDIR`: exit 14, stderr `codeo: agy not run: unusable output — agy denied: Bash (command); jetski: no output produced — … Authorization: Bearer <redacted>; log: <TMPDIR>/codeo-agy-unusable.hlO5X1`. The log is mode `-rw-------`, header with cause and redaction note, `== stdout ==` showing `"note":"<redacted> <redacted> ~/x"`, `== stderr ==` redacted. The same stub in `ok` mode: exit 0, scratch `TMPDIR` empty.
- Parity: the reviewer diffed `redact_credentials` against both `codeo-track.sh` copies: identical.

#### Acceptance criteria

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | exit 0, no `structured_output`, non-empty `.denied_actions`: the denied action(s) are in the stderr message | `tests/review.test.sh` `run_unusable_output_names_the_denied_actions`; `scripts/review.sh` `unusable_detail`; the end-to-end run above | met |
| 2 | exit 14 keeps a redacted log of agy's unusable stdout/stderr and prints its path on stderr | `run_unusable_output_keeps_a_redacted_log`, `…bounds_the_log`, `…without_a_complete_log_is_not_kept`; `write_unusable_log` and `log_stream`; the end-to-end run | met |
| 3 | secrets redacted before they reach the log and before the stderr detail | `run_unusable_output_redacts_every_credential_form`, `…redacts_before_it_cuts`, `…rewrites_only_the_home_directory`, `review_redaction_keeps_the_codeo_track_rules`; the end-to-end run | met for the forms Q2 named (the repository's `redact_credentials` rules, the four Google forms, `$HOME`). Generic `api_key=`, `password=`, `Cookie:`, `client_secret` and `code=` forms are not covered: F1, non-blocking |
| 4 | successful runs leave no log | `run_other_endings_leave_no_log` (exit codes 0, 11, 12, 13 and a status error, each asserted); the end-to-end `ok` run | met |
| 5 | `tests/review.test.sh` covers `denied_actions`, log creation and path, redaction in the log, no log on success | the cases named in rows 1-4, all in `tests/review.test.sh` | met |
| 6 | `docs/review-engine.md` and `docs/troubleshooting.md` document the log and auto-denied tool behaviour | `docs/review-engine.md` (the exit-14 lead-in under When agy does not run, the auto-denied paragraph, the Privacy sentence); `docs/troubleshooting.md` unusable-output entry; `tests/review-docs.test.sh` `diagnostics` pin | met |

#### Documentation check

Both pages describe what the code does: the line's detail (denied actions at most five then `and N more`, first stderr line), `log: <path>` or `log: not kept (<why>)`, `${TMPDIR:-/tmp}/codeo-agy-unusable.`, mode 600 (the log is "written only on this machine"), 65536 bytes per stream, only exit 14 keeps a log, never deleted by codeo, and the auto-denied tool explanation. No issue number, "now" or "no longer" in the added text. No diagram is involved. `docs/troubleshooting.md`'s `(N entries)` count is untouched, as Q1 of the implement dossier settled. The pre-existing `wiki-lib.sh` shellcheck notes are not in the diff's scope and `tests/` is outside the CI gate's roots.

#### Review

An independent review on opus (no invariants file and no further overlay rules are configured; criteria from `init.md`; the dossiers and the plan were not shown to it). Its verdict: ready to merge with fixes; no critical or blocking defect. Its findings are F1-F5 below; F6 is mine.

#### Findings

- **F1 — non-blocking, `/codeo:plan`'s.** `scripts/review.sh` `redact_text` (`redact_credentials`, copied verbatim): generic API-key and password forms pass through. I ran the function on each: `api_key=sk-ant-api03-…`, `x-api-key: sk-ant-api03-…`, `password=hunter2hunter2`, `Cookie: SID=abcdef123456`, `"client_secret":"GOCSPX-…"` and `https://x.com/cb?code=4/0Af…&state=1` all came back unchanged. Only `token`-named values, Bearer/Authorization values, `ghp_`-family tokens, URL credentials, 40+ hex strings and the four Google forms are caught. Cause: the code does what the approved plan says (Q2: the repository's rules plus the four named Google forms, and a parity test that forbids diverging the shared function); the rule set itself is what the plan chose. The criterion's wording ("tokens/secrets") reads wider than Q2's list, and the reviewer rates it important but non-blocking, since the stderr line is copied into dossiers that are pushed. The docs already call redaction best effort. It is not fixed here. Recorded below as promised later work.
- **F2 — non-blocking, `/codeo:implement`'s.** `scripts/review.sh` `write_unusable_log` with the `EXIT`/`INT`/`TERM` traps: a SIGINT or SIGTERM arriving after the log is created leaves a log although the run did not end with exit 14, against the docs line that only exit 14 keeps one. A narrow window; `cleanup` could remove the log unless the status is 14.
- **F3 — non-blocking, `/codeo:implement`'s.** `redact_credentials`'s `Authorization` rule redacts to the end of the line, so one `"Authorization":"…"` inside agy's one-line JSON stdout also hides `denied_actions`, which the troubleshooting Fix tells the reader to look for in `== stdout ==`. Over-redaction, not a leak. The stderr line is unaffected because the denied actions are extracted before redaction.
- **F4 — non-blocking, `/codeo:implement`'s, unverified.** `redact_text`'s `esc` escapes `/` although the delimiter is `#`; GNU sed accepts it, and a BSD/macOS sed may not. A failure would be safe (nothing unredacted escapes) but would empty the detail. The new macOS CI job will show; dropping `/` from the escape set would remove the doubt. I could not run macOS here.
- **F5 — non-blocking, `/codeo:implement`'s.** `log_stream` reads a whole stream into a shell variable before cutting it (memory and time on a very large stream; NUL bytes are dropped). The log itself is bounded as required.
- **F6 — non-blocking (first-round plan), `/codeo:plan`'s.** `overlap.sh --outside 373` prints `tests/agy-roles.test.sh`, `tests/fixtures/wiki-lib.sh` and `tests/review-wiki.test.sh`: files the branch changed that the plan's footprint lacks. The work needs them (each gets a scratch `TMPDIR` so a suite reaching exit 14 stops leaving logs in the real `/tmp`; the final review found 300), so reverting is wrong and only a new plan round can add them. This is non-blocking on a first-round plan; it becomes blocking if a `### Round 2` ever appears under `plan.md`'s `## Outcome`, and `qc-verdict` fails the pull request on those paths in that case. Said to the engineer below.
- **Coordination, no finding:** #379 (at close, its own QC clear) also edits `docs/troubleshooting.md` in a different entry; per Q1 whichever merges second re-syncs.
- No issue was filed by this pass (the role check was not asked; F1 is recorded below instead).

**Verdict: clear — forward to `/codeo:close`.**

### Round 2 — 2026-12-14

Graded base: 80595bbcbd5116682f97887c9a71d3a03d960b38

Behind: merged 1 commit(s) from origin/main before grading

`sync-main.sh --abort-on-conflict` exit 0: `sync-main: merged origin/main (1 commit(s))`; `sync-main: also changed on main: docs/troubleshooting.md` (80595bb, #424, `open home` added to the `codeo-container:` prefix list in the `cannot tell who you are` entry). Re-checked: that is a different entry from ours, and the section header still reads `(44 entries)`; our unusable-output entry (line 246) is intact and this branch adds no entry. `overlap.sh 373` printed nothing, exit 0. `overlap.sh --outside 373` printed `tests/agy-roles.test.sh`, `tests/fixtures/wiki-lib.sh`, `tests/review-wiki.test.sh` (round 1's F6, unchanged: plan.md has no `### Round 2`, so non-blocking). This round answers close.md round 2 (PR #426 CI failure) and implement.md round 2 (`c2cfafa`).

#### Commands and output

- `scope.sh origin/main HEAD`: `changelog.d/373.md` listed, `suite.shell=true`. No environment configured: no step 9, no lease.
- Build (`true`): exit 0.
- Full suite `bash tests/run.sh`: `all cases passed`, `rc=0`. No `/tmp/codeo-agy-unusable.*` left behind (count 0).
- Not in this pass's own runs but reproduced by the reviewer: `tests/review.test.sh` and `review-docs`, `review-wiki`, `agy-roles` pass with SIGPIPE ignored (`trap -p` printed `trap -- '' SIGPIPE`); `tools/shellcheck.sh` exit 0.
- Overlay rules (`qc invariants-extra`, `qc wiki-rules`): none (exit 3); no invariants file configured.

#### Acceptance criteria

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | exit 0, no `structured_output`, non-empty `.denied_actions`: the denied action(s) are in the stderr message | `run_unusable_output_names_the_denied_actions`, `…survives_odd_denied_actions` | met |
| 2 | exit 14 keeps a redacted log and prints its path on stderr | `run_unusable_output_keeps_a_redacted_log` (one log, mode `-rw-------`, line ends `; log: <path>`), `…bounds_the_log`, `…keeps_the_log_when_sigpipe_is_ignored`, `…without_a_writable_log_still_exits_14`, `…without_a_complete_log_is_not_kept` | met |
| 3 | secrets redacted before the log and before the stderr detail | `…redacts_every_credential_form`, `…redacts_before_it_cuts`, `…rewrites_only_the_home_directory`, `review_redaction_keeps_the_codeo_track_rules` | met |
| 4 | successful runs leave no log | `run_other_endings_leave_no_log` (ok, 10, 11, 12, 13, status error, 15 each leave an empty `TMPDIR`) | met |
| 5 | `tests/review.test.sh` covers the four cases | the cases above, all in `tests/review.test.sh` and all in its `for c in …` list | met |
| 6 | `docs/review-engine.md` and `docs/troubleshooting.md` document the log and auto-denied tools | `docs/review-engine.md` lines 180-205 (the exit-14 line and log, plan-mode auto-denial, the log never sent anywhere); `docs/troubleshooting.md` lines 246-250 | met |

The CI failure that sent the branch back: `run_unusable_output_bounds_the_log` failed on `shard 4/6` because `log_stream` piped into `head -c`, and under GitHub Actions SIGPIPE is ignored, so the writer returned 1 and the log was dropped. `c2cfafa` cuts with a bash substring under `LC_ALL=C` and no longer pipes into an early-closing reader; the new case `run_unusable_output_keeps_the_log_when_sigpipe_is_ignored` pins it. The reviewer re-ran the suite with SIGPIPE ignored and it passes. close.md's `macos` failures (`serve-portable.test.sh`, `cmd-mode.test.sh`) are not in this diff and fail on main too; not a finding against this change.

#### Documentation check

The two pages the plan named say what the code does: the exit-14 line, the five-action cap with `and N more`, `log: not kept (<why>)`, the mode-600 `codeo-agy-unusable.XXXXXX` file in `${TMPDIR:-/tmp}`, the 65536-byte per-stream cut, and that codeo never deletes the log. No issue number, "now" or "no longer" in the new text. The merged #424 edit does not touch our entry. No diagram involved.

#### Review

Independent review by opus (no agy cue): no Critical, no Important. Verdict quoted in plain text: ready to merge. It verified the byte-exact cut on multibyte text and that nothing on the exit-14 path pipes into an early-closing reader. Two minors, below.

#### Findings

All non-blocking, and none sends the change back.

- F1-F6 from round 1 stand as recorded there (F1 redaction coverage beyond `codeo-track.sh` parity, F2 a signal mid-write leaves a log, F3 `Authorization` blanks a JSON line, F4 `$HOME` escape on macOS `sed`, F5 whole stream in memory, F6 three files outside the footprint).
- F7 (non-blocking, `/codeo:implement`'s): one `Authorization:` in agy's one-line JSON stdout blanks the rest of that line in the log, `denied_actions` included, which `docs/troubleshooting.md:250` tells the reader to read there; a 40-hex string such as a commit id also becomes `<redacted>`. It over-redacts (the safe side) and the stderr line still names the denied actions. This is F3 seen from the doc's promise: a doc caveat or per-field rules would close it. Evidence: reviewer's reproduction on `log_stream`.
- F8 (non-blocking, `/codeo:plan`'s if filed, outside this diff): `tests/mac-check.sh:25` does not list `review.test.sh`, so `redact_credentials` and the `$HOME` escape never run under BSD tools in CI (this is F4's evidence gap). Any failure there is graceful: `log_stream` fails and the line says `log: not kept (…)`, with nothing unredacted written.

Everything round 1 promised for `/codeo:triage` still stands. No issue filed by this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-14 — Q1 raised (overlap with #379) · cost: codeo 1.1.1 · 1m · opus-5-5 333k in + 1.1M cached / 3k out · time: model 0m26s · tools 0m15s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m41s · on linux-x86_64
- 2026-12-14 — round 1: build exit 0, full suite passed, six non-blocking findings, verdict clear · cost: codeo 1.1.1 · 11m · opus-5-5 420k in + 2.5M cached / 21k out · sonnet-5-5 200k in + 4.8M cached / 16k out · time: model 8m29s · tools 2m08s · network 0m00s · engineer 0m43s · idle 0m00s · wall 11m20s · on linux-x86_64
- 2026-12-14 — round 2: merged origin/main (#424), build exit 0, full suite passed, opus review clean, verdict clear · cost: codeo 1.1.1 · 10m · opus-5-5 628k in + 2.7M cached / 22k out · sonnet-5-5 195k in + 662k cached / 4k out · time: model 10m02s · tools 0m11s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m13s · on linux-x86_64
