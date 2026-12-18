# Issue #433 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/433 |
| Branch | `fix/433-redact-generic-credential-forms-api` |
| Updated | 2026-12-17 |

## Where this stands

Round 3 is done: `main` is merged in and the manifest conflict resolved; Q1 is answered (proceed and coordinate). Nothing is open; the next step is `/codeo:qc`.

## Questions

### Q1 — #473 also changes `scripts/review.sh`, `docs/review-engine.md`, `docs/troubleshooting.md` and `tests/review-docs.test.sh`: proceed and coordinate, sequence after #473, or re-scope?

`overlap.sh` printed `473	docs/review-engine.md`, `473	docs/troubleshooting.md`, `473	scripts/review.sh`, `473	tests/review-docs.test.sh` and the `glob:` form of each. #473 is on `fix/473-fix-real-hardware-defects-codeo`, assignee kbajpai, at step `plan` (working). Its footprint's `sequenced:` line already says `beside #433 — scripts/review.sh, docs/review-engine.md, docs/troubleshooting.md, tests/review-docs.test.sh, disjoint functions and paragraphs`, so #473 has chosen to proceed beside this issue; this branch has not answered. This round's changes to those files are `redact_credentials`, `redact_text` and the redaction paragraphs; nothing else in them changes.

**Why it matters:** with *proceed and coordinate*, this round carries on and whichever branch merges second resolves any textual conflict; with *sequence after #473*, this issue waits for #473 to merge first; with *re-scope*, the work moves out of the shared files.

**Options:** proceed and coordinate (recommended, as #473 chose) · sequence after #473 · re-scope.

**Answer:**
go with your picks

## Notes

- 2026-12-18 — Q1 was answered by the engineer in the session chat as `go with your picks`, which takes the recommended option, *proceed and coordinate*; the skill transcribed it under **Answer:**.
- 2026-12-17 — later work, no issue yet: `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` in `tests/review.test.sh` fails with exit 127 (want 15) in this container; it fails the same way on the base commit `823a06a`, so it is not from this change. File it with `/codeo:issue`.
- 2026-12-17 — deferred minors from the reviews, left as they are: the tracking-comment entry in `docs/troubleshooting.md` lists the redacted forms as if complete (it opens with "the same rules as the exit-14 log"); the changelog bullet names only some keywords; no test asserts the known-limits sentence; a value that holds `,` or `;` stops there and the docs name only the space case; a keyword that is not the end of a name (`password_hash=`, `passwords=`) is not redacted.
- 2026-12-18 — round 2 whole-round review found three redaction gaps beyond the approved rules, left as they are (the plan fixed the rules; a change is a plan round): (1) medium — an unquoted value that starts with an escaped quote, e.g. `{"cmd":"export PASSWORD=\"abc def\""}`, redacts only the backslash and leaks `abc def`; (2) low — a value quoted differently from its key (`"password":'abc def'`) leaks; (3) low — an escaped quote inside a plain-quoted value (`"password": "pa\"ss word"`) leaks the text after it. None is tested. For `/codeo:qc` to grade and the engineer to route; the docs say "to the closing quote" without these limits.

## Outcome

**Built (4 tasks, commits `00a7756`, `ba3b2c4`, `754bd77`):**
- Task 1 (`00a7756`): failing rows first, in `tests/review.test.sh` (`run_unusable_output_redacts_every_credential_form` and its unchanged-lines loop) and `tests/track.test.sh` (`cause_redacts_every_credential_form`). RED: 37 review and 12 track failures, all on the new credential rows. Deviation: the track `url-code` row expects the whole line, `https://x.com/cb?code=<redacted>&state=1`, because `redact_row` asserts `(gh: <whole cause>)`; the plan's shorter text could not match.
- Task 2 (`ba3b2c4`): three rules added to `redact_credentials` after the `token` rule — a `Cookie`/`Set-Cookie` line to its end; the value after `api_key`/`api-key`/`apikey`/`password`/`passwd`/`secret`/`secret_key`/`secret_access_key` (stopping at `]`, `}`, space, quotes, `,`, `;`, `&`); and the `code`, `access_token`, `refresh_token`, `id_token`, `key` parameters of a URL query. The function and its comment are identical in `scripts/review.sh`, the template `codeo-track.sh` and `.devcontainer/codeo-track.sh`; `containers.sh --stamp` took the template to revision 16 and `--force` refreshed the own copy. Each rule was removed in turn from `scripts/review.sh` (and the `secret_access_key` alternative alone): `bash tests/run.sh review.test` failed with the rule's own rows each time, and the file was restored. Added beyond the plan (ruling): rows for `my-api-key`, `apikey`, hyphenated `secret-key`/`secret-access-key`, `&code=` and two secrets on one line.
- Task 3 (`754bd77`): `docs/review-engine.md` (the redaction sentence, and the known limits: a bare `key`, a `code` outside a URL query, a quoted value with a space, a `Cookie` without a colon), `docs/troubleshooting.md` (the unusable-output entry and the tracking-comment cause entry), `tests/review-docs.test.sh` (asserts, red first), and `changelog.d/433.md` (the directory did not exist; created).
- Task 4: `shellcheck -S warning` on the six changed scripts and tests exits 0; `bash scripts/containers.sh --check` exits 0; `bash tests/run.sh` has one failing case, the unrelated one in Notes.

**Documentation changed:** `docs/review-engine.md`, `docs/troubleshooting.md`, `changelog.d/433.md`; no wiki module.

**Build result:** the `shell` suite's `build` is `true` and exits 0. The full suite was not graded here (that is `/codeo:qc`); the one failure above predates the branch.

**Deviations from the plan:** the track `url-code` expected text (above); the extra rows and the limits sentence in the docs (rulings); the three commits were made by the controller because the implementers' sandbox had no git identity.

**Rulings made:** pre-flight scan clean, none needed; add the extra rows in Task 2 (cost if wrong: none, they are test-only); state the limits in the docs (cost if wrong: none).

### Round 2

2026-12-18
(send-back from qc.md round 1)

**Base sync:** `sync-main.sh` merged origin/main (1 commit, #451: `usage.sh`, `clock.sh`, `lib/agy-runs.sh` and their tests); none of this branch's files is among `also changed on main`. No overlap raised; #403 is at close and its overlap is the answered `qc.md` Q1/Q2.

**Built (4 tasks, commits `f556214`, `11a994f`, `a32a255`; Task 8 is verification only):**
- Task 5 (`f556214`): failing rows in `tests/review.test.sh` and `tests/track.test.sh`: quoted values with `, ; &` inside, unclosed quotes, empty quotes kept, unquoted stop set, escaped forms (two fields on one line included), `#` fragment, the OAuth-URL regression row, and a valid-JSON replacement for `json-unquoted`. 28 and 8 failures, each row red for its own reason.
- Task 6 (`11a994f`): the nine rule lines in `redact_credentials` in all three copies (byte-identical), the comment, `redact_text` with the OAuth-URL rule first, stamp 16 → 17 and manifest. Deleting each rule in turn fails its rows (mutation table in the implementer's message).
- Task 7 (`a32a255`): `docs/review-engine.md`, `docs/troubleshooting.md` (tracking-comment entry now says the shared credential rules), `tests/review-docs.test.sh` asserts, `changelog.d/433.md`; plus a `sq-unclosed` row, because the unclosed single-quote rule had no row of its own (ruling below).
- Task 8: `shellcheck -S warning` on the six scripts and tests exits 0; `bash scripts/containers.sh --check` exits 0; the `shell` suite's `build` is `true` and exits 0; `bash tests/run.sh` has one failing case, the unrelated one in Notes.

**Documentation changed:** `docs/review-engine.md`, `docs/troubleshooting.md`, `changelog.d/433.md`; no wiki module.

**Deviations from the plan:** the `sq-unclosed` row was added in Task 7's dispatch (test-only). The second changelog bullet says the OAuth URL's query "cannot expose" the rest, to keep history out of the page.

**Rulings made:** none needed at pre-flight; add the `sq-unclosed` row (cost if wrong: none, test-only); leave the three whole-round gaps in Notes rather than widen the approved rules (cost if wrong: a leak in the three shapes until a plan round adds them).

### Round 3

2026-12-18
(send-back from qc.md round 2)

**Base sync (step 2a):** `sync-main.sh` merged `origin/main` with one conflict, `templates/containers.manifest`. `main`'s `b9dffa6` (#403) restamped `.devcontainer/codeo` (131 → 132), `codeo-container.sh` (45 → 47) and `codeo.1` (57 → 58) and added a `home-sync.sh` line; this branch changed the `.devcontainer/codeo-track.sh` line. **Resolved** by taking `main`'s file and running `bash scripts/containers.sh --stamp` and `--force`: the manifest now differs from `main` only in the `codeo-track.sh` line (`17 9902b14c…`, template stamp 17, unchanged by the merge). `containers.sh --check` exits 0. Merge commit `7a5dda5`.

**Also changed on main (re-checked against this branch):** #403's files (`.devcontainer/codeo*`, `home-sync.sh`, `docs/home-checkout.md`, `docs/troubleshooting.md`, the overlays, `tests/cmd-mode.test.sh`, `tests/containers.test.sh`, `tests/fixtures/codeo-command-lib.sh`, new home-sync tests). Only `docs/troubleshooting.md` is shared with this branch; git merged it without conflict and the two entries are disjoint. No code change was needed beyond the manifest.

**Overlap:** #473 shares `scripts/review.sh`, `docs/review-engine.md`, `docs/troubleshooting.md`, `tests/review-docs.test.sh`; Q1 answered *proceed and coordinate*.

**Build result:** the `shell` suite's `build` is `true` and exits 0. Suites, criteria and the round-1 findings are `/codeo:qc`'s to re-grade on the merged tree.

**Deviations from the plan:** none. The three round-2 gaps recorded in Notes stand.

### Round 4

2026-12-18
(after plan.md round 3)

**Base sync (step 2a):** `sync-main.sh` merged `origin/main` cleanly (one commit, #421: the doctor and intake-lease test splits under `tests/`, `CONTRIBUTING.md`, `changelog.d/421.md`; no file this branch changes). `overlap.sh 433` printed nothing.

**Built (plan Tasks 9-12):** Task 9 (`139954d`): failing rows in `tests/review.test.sh` (`mixed-dq-sq`, `mixed-sq-dq`, `mixed-dict`, `mixed-two`, `escaped-after-eq`, `escaped-after-eq-tail`, `dq-inner-escape`, `dq-escaped-backslash`; the last already held, a guard) and `tests/track.test.sh` (`mixed-dq-sq`, `escaped-after-eq`, `dq-inner-escape`). Task 10 (`7a98e03`): the nine rule lines of the plan's "Rule text (replaces round 2's nine lines)" in `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh` and `scripts/review.sh`, byte-identical, with the comment updated; stamp 17 → 18; `templates/containers.manifest` differs from `main` only in the `codeo-track.sh` line. The controller restored the one-line parity pointer the task had dropped above the function in `scripts/review.sh`. Task 11 (`b31b3ab`, `6f25b83`): `docs/review-engine.md` (name quoted or not in either quote, value quote independent, a double-quoted value ends at its closing quote with an escaped quote inside it included, a single-quoted one at its next single quote, one level of JSON escaping; limits: text escaped more than once, and an escaped quote inside a single-quoted value), the `'one level'` assert in `tests/review-docs.test.sh`, and `changelog.d/433.md`. `docs/troubleshooting.md` is unchanged, as the plan says. Task 12: verification only.

**Reviews (sonnet):** Task 9 clean; Task 10 clean (one minor, the dropped pointer line, restored); Task 11 found one Important (the docs claimed an escaped quote inside a single-quoted value is handled; the code ends the value at the next single quote), fixed in one round by narrowing the sentence and naming the limit. A whole-round review of about 75 lines found no regression against round 2 and no Critical or Important defect.

**Known limits left (non-blocking, not in this plan):** a value opening with an escaped single quote (`PASSWORD=\'abc def\'`) leaks its later words, as in round 2; text escaped more than once leaks a fragment (documented as the one-level limit, F14). Later work for `/codeo:issue`: a JSON `access_token` under 20 characters is not redacted (the old `token` rule's floor, F15, outside this diff).

**Build result:** the `shell` suite's `build` is `true` and exits 0. `shellcheck -S warning` on the six scripts and tests exits 0; `bash scripts/containers.sh --check` exits 0; the full `bash tests/run.sh` leaves only `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127, want 15; fails the same on the merge base, recorded in Notes). These are this skill's own proof of done; grading is `/codeo:qc`'s.

**Deviations from the plan:** none in the code or docs. Task 10's report went in its hand-back message, not a file.

### Round 5

2026-12-18
(after plan.md round 4)

**Base sync (step 2a):** `sync-main.sh` reported `the branch already contains origin/main` (#421 was merged in round 4). `overlap.sh 433` printed nothing.

**Built (plan Tasks 13-16):** Task 13 (`10c46af`): failing rows in `tests/review.test.sh` (`escaped-inner-quote`, `escaped-inner-quote-json`, `escaped-inner-backslash` (a guard), `tab-separator`, `arrow-separator`, `double-equals`, `colon-equals`, `escaped-sq-first`) and `tests/track.test.sh` (`escaped-inner-quote`, `arrow-separator`, `escaped-sq-first`). Task 14 (`3c6e1e8`): the nine rule lines of the plan's "Rule text (replaces round 3's nine lines)" in `templates/containers/.devcontainer/codeo-track.sh`, `.devcontainer/codeo-track.sh` and `scripts/review.sh`, byte-identical, with the comment updated and the `# Copied byte for byte …` pointer kept; `templates/containers.manifest` differs from `main` only in the `codeo-track.sh` line. Task 15 (`9109449`, `1216a49`): `docs/review-engine.md` (any whitespace or tabs around `=` or `:`, `==` and `=>` included; a single-quoted value may open with an escaped quote; the separator after an unquoted value is lost; text escaped more than once is not covered) and the `'=>'` assert in `tests/review-docs.test.sh`; `changelog.d/433.md` and `docs/troubleshooting.md` unchanged. Task 16: verification only.

**Deviations from the plan (all recorded, none silent):**
1. `tab-separator-kept` expects a space, not a tab: the exit-14 line flattens non-printable characters to a space after redaction (`scripts/review.sh` line 440), so the plan's expected line was wrong; the redaction check (`LEAK40` gone) is unchanged. Corrected in commit `3c6e1e8`.
2. The whole-round review found a regression the plan's rule text introduced: a secret whose first character is `>` after a separator (`password=>>abc`, `secret=>>>xyz&a=1`) was no longer redacted, because the unquoted rule excluded `>` as the value's first character. Dropping `>` from that class made `"password" => "LEAK43"` redact the `>` as a one-character value, so line 8's value class is `(\\[^"']|>[^ "'&]|[^[:space:]"'&=:>\\])` instead of the plan's `(\\[^"']|[^[:space:]"'&=:>\\])`: a leading `>` is the value's first character only when another non-space character follows it. Row `gt-first-value` (`password=>>LEAK58` → `password=><redacted>`) in both test files. Commit `c71716a`. **The plan's rule block no longer matches the code on this one line**; QC and the engineer should read line 8 of `redact_credentials`, not the plan, for it.
3. The stamp is 21, not 19: the implementer stamped twice while correcting line 8. `containers.sh --check` exits 0; the number is a counter.
4. Task 15 reworded one sentence after the review (whitespace alone is not a separator) in `1216a49`.

**Reviews (sonnet):** Task 13 clean; Task 14 clean; Task 15 covered by the whole-round review, which found the `>` leak (Important, fixed) and the wording (Minor, fixed); the scoped re-review of the fix found no regression. **Known limits left (non-blocking, not in this plan):** `password=>>'abc'` and `password=>>"q"` (an extra `>` before a quoted value) leave the quoted value unredacted, as in round 3; `password: >= 5 chars` and `password=>>` now redact an innocuous tail (over-redaction, the safe side); text escaped more than once (F14, documented); the short JSON `access_token` (F15, outside this diff).

**Build result:** the `shell` suite's `build` is `true` and exits 0. `shellcheck -S warning` on the six scripts and tests exits 0; `bash scripts/containers.sh --check` exits 0; the full `bash tests/run.sh` leaves only `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127, want 15; fails the same on the merge base, recorded in Notes). These are this skill's own proof of done; grading is `/codeo:qc`'s.

## Log

- 2026-12-17 — implemented: docs/plans/2026-12-17-redact-generic-credential-forms-433.md, 4 tasks · cost: codeo 1.3.0 · 46m · sonnet-5-5 446k in + 10.5M cached / 56k out · time: model 43m13s · tools 2m17s · network 0m02s · engineer 0m00s · idle 0m00s · wall 45m32s · on linux-x86_64
- 2026-12-18 — implemented (round 2): docs/plans/2026-12-17-redact-generic-credential-forms-433.md, tasks 5-8 · cost: codeo 1.3.0 · 53m · sonnet-5-5 565k in + 10.8M cached / 49k out · time: model 52m54s · tools 0m20s · network 0m04s · engineer 0m00s · idle 0m00s · wall 53m18s · on linux-x86_64
- 2026-12-18 — Q1 raised (overlap with #473); main merged, manifest conflict resolved · cost: codeo 1.3.0 · 1m · sonnet-5-5 47k in + 936k cached / 3k out · time: model 0m25s · tools 0m07s · network 0m11s · engineer 0m00s · idle 0m00s · wall 0m43s · on linux-x86_64
- 2026-12-18 — implemented (round 3): merged main, resolved the manifest conflict · cost: codeo 1.3.0 · 1m · sonnet-5-5 49k in + 1.4M cached / 5k out · time: model 0m41s · tools 0m07s · network 0m22s · engineer 0m23s · idle 0m00s · wall 1m33s · on linux-x86_64
- 2026-12-18 — implemented (round 4): docs/plans/2026-12-17-redact-generic-credential-forms-433.md, tasks 9-12 · cost: codeo 1.3.0 · 23m · sonnet-5-5 508k in + 11.2M cached / 45k out · time: model 11m02s · tools 12m18s · network 0m05s · engineer 0m00s · idle 0m00s · wall 23m25s · on linux-x86_64
- 2026-12-18 — implemented (round 5): docs/plans/2026-12-17-redact-generic-credential-forms-433.md, tasks 13-16 · cost: codeo 1.3.0 · 26m · sonnet-5-5 379k in + 13.8M cached / 59k out · time: model 15m02s · tools 10m57s · network 0m05s · engineer 0m00s · idle 0m00s · wall 26m04s · on linux-x86_64
