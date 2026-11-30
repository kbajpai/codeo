# Issue #243 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/243 |
| Branch | `feat/243-show-codeo-meta-s-host` |
| Updated | 2026-11-30 |

## Where this stands

Round 2 graded clear: round 1's three blocking findings are fixed, all ten criteria are met, and three non-blocking wording items (F6-F8) are recorded. Nothing is open. Next: `/codeo:close`.

## Questions

None.

## Notes

- `plan.md` has no `### Round 2`, so the two paths outside the footprint (F4) are not blocking by rule and need no new plan round; they are noted so the engineer hears about the gap.

## Outcome

### Round 1 — 2026-11-30

Graded base: 0d9592f25c560b4080a61926cadc03aefca4f75a

**Sync.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. No `Behind:` line. `overlap.sh 243`: nothing printed (no other workflow in flight).

**Scope.** `scope.sh origin/main HEAD` printed `scope: suite shell needed for unclassified paths:` (`.codeo/243/*.md`, `README.md`, `changelog.d/243.md`) and `suite.shell=true`. No environment is configured, so no `deploy=` line and no environment step.

**Build.** `shell` suite `build` = `true`, exit 0.

**Tests.** `shell` suite `test` = `bash tests/run.sh` (full, 77 test files): exit 0, output `all cases passed`, 72 s. Run whole, not narrowed.

**Checked against the scripts directly** (a hand-written record, the base copy of each script from `git archive 0d9592f`):
- `meta.sh` on a normal record prints the heading, a blank line, `| Fact | Value | Likely stale |`, `|---|---|---|`, 13 rows in the old order with `Captured` first, a blank line and one note. `⚠️` is on exactly Host OS, Engine, LAN IP and Wi-Fi. A host name `a|b\c` prints as `a\|b\\c` in one cell.
- A late record prints `Host record, written after this container was created`, the `Captured after creation: yes — …` line, a blank line, then the table with a `Recorded by` row and no `Created by` row. The word `Most likely stale` appears nowhere.
- The three `No host record:` messages and the unreadable-record message are byte-identical to the base script's (compared with `diff`), and print no table.
- `doctor.sh` without the flag: output and exit code identical to the base copy (13 lines, rc 0). `scripts/codeo-init.sh` is unchanged and still calls `doctor.sh` with no argument (line 263).
- `doctor.sh --markdown` prints 13 rows with ✅; with `codename` set to `a|b` it prints `| codename | ❌ | "a\|b" is not valid: … |` and exits 1, as the plain form does. `doctor.sh --bogus` prints `usage: doctor.sh [--markdown]` and exits 2.

**Criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| `/codeo:meta` shows a `Fact \| Value \| Likely stale` table with all 13 facts in today's order | met | direct run above; `tests/meta.test.sh` `prints_every_fact_and_the_capture_time` |
| LAN IP, Wi-Fi, Host OS and Engine are marked, no other row | met | direct run (`grep '⚠️'` lists exactly those four); `stale_column_marks_exactly_four_rows` |
| The staleness paragraph is gone, a one-line snapshot note remains | met | direct run; the note is one line, no `Most likely stale` text |
| A late record keeps heading and warning outside the table and shows `Recorded by` as a row | met | direct run on a late record; `late_record_*` cases, including the layout pin |
| The no-record and unreadable-record cases print their current messages unchanged, no table | met | `diff` against the base script's output for all four; `no_record_cases_print_no_table` |
| `/codeo:doctor` shows a `Check \| Status \| Detail` table, ✅ per passing check and ❌ per failing one | met | direct run of `doctor.sh --markdown`; `skills/doctor/SKILL.md:11` passes the flag |
| `doctor.sh` without the flag prints the same `ok\|fail` lines, `codeo-init.sh` output unchanged | met | `diff` against the base copy: identical; `scripts/codeo-init.sh` not in the diff |
| `doctor.sh` exits non-zero when a check fails, with or without the flag | met | direct run: rc 1 plain and rc 1 `--markdown` with a failing `codename` |
| A meta value or a doctor detail containing `\|` renders as one cell | met | direct runs: `a\|b\\c` in meta, `"a\|b"` in doctor; `a_pipe_or_backslash_stays_in_one_cell`, `doctor_markdown_keeps_a_pipe_in_one_cell` |
| The three named tests pass, and `docs/skills.md`, `README.md` and the changelog describe the tables where they describe the output | not met — the tests pass, but the README still describes `/codeo:doctor`'s output as plain lines in three places (F1, F2) | `README.md:212-230`, `README.md:312`, `docs/home-checkout.md:9` |

**Documentation check.** `docs/skills.md` (`## doctor`, `## meta`), `README.md` lines 298 and 570, `.devcontainer/README.md`, `.sbx/README.md` and `changelog.d/243.md` say what the code does, in the present tense, with no issue number outside the changelog. Not clean: F1 to F3.

**Independent review** (`QC review:` on `$REVIEWER_MODEL`, opus; given the criteria and the diff only): no Critical issue. Its verdict was "With fixes", for F1 and F2 below. Its other findings are F3 and F5; it also noted the `doctor.sh` rows are held until the end of a run (no abort path found) and the two out-of-footprint paths were already known.

**Findings**

- **F1 — blocking, `/codeo:implement`'s.** `README.md:212-228`, *3. Run /codeo:doctor*: "it prints:" is followed by a block of plain `ok config: …` lines, and line 230 quotes `fail ruleset: main does not require: …`. `/codeo:doctor` now passes `--markdown` and shows a table. The plan named only README lines 298 and 570; the code does what the plan said, and the README page it named still has stale sentences, so the implementer's search for readers of the old format stopped short. Fix: show the block as a table (or say it is `bash scripts/doctor.sh` without the flag), and reword line 230.
- **F2 — blocking, `/codeo:implement`'s.** `README.md:312` ("`/codeo:doctor` reports `fail ruleset`") and `docs/home-checkout.md:9` ("`/codeo:doctor` prints `fail config: config.json: invalid JSON …` first") name the old line text as what the skill shows. Reword both in terms of the row (`the ruleset row fails`), or attribute the quoted text to `doctor.sh`. `README.md:269-286` (the setup wizard's transcript, where `codeo-init.sh` runs `doctor.sh` without the flag) is correct and stays.
- **F3 — non-blocking, `/codeo:implement`'s.** `README.md:298` says the table marks "the LAN IP, the Wi-Fi name and the OS version" with ⚠️; it also marks the engine. Fix while in the file.
- **F4 — non-blocking, noted.** `overlap.sh --outside 243` prints `.sbx/README.md` and `tests/devcontainer.test.sh`, which the plan's footprint `files:` line lacks. Both changes are needed (see `implement.md`, deviation 1). Not blocking: `plan.md` has no `### Round 2`. If a later send-back reaches `/codeo:plan`, its new footprint must list both.
- **F5 — non-blocking, noted.** `scripts/meta.sh`: on a late record the heading and the `Captured after creation` line are adjacent, so a Markdown renderer merges them into one paragraph. Already so before this change; a blank line after the heading would fix it. Left alone, not this change's.

**Not found:** nothing else in the repo reads `meta.sh`'s or `doctor.sh`'s output in the old format (searched README, docs, `.devcontainer/`, `.sbx/`, `skills/`, `tests/`).

**Lease.** No shared environment is configured; the `skill:doctor` and `skill:meta` leases stay held until the clear verdict.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-11-30

Graded base: 0d9592f25c560b4080a61926cadc03aefca4f75a

Graded tree: `daa525f` (round 2 of `implement.md`, a fix for F1-F3 of round 1, commit `5409c02`).

**Sync.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`. No `Behind:` line. `overlap.sh 243`: nothing printed.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the `.codeo/243/*.md` dossiers, `README.md`, `changelog.d/243.md`). No environment configured, so no environment step.

**Build.** `shell` suite `build` = `true`, exit 0.

**Tests.** `shell` suite `test` = `bash tests/run.sh`, whole: exit 0, `all cases passed`, 71 s.

**Re-checked against the scripts directly in this pass** (a hand-written record; the base scripts from `git archive 0d9592f`): the meta table has 13 rows in the old order, ⚠️ on exactly Host OS, Engine, LAN IP and Wi-Fi, `a|b\c` prints as `a\|b\\c` in one cell, one snapshot note and no `Most likely stale` text; a late record prints its heading, the warning line, a blank line, then the table with a `Recorded by` row; the three `No host record:` messages and the unreadable-record message equal the base script's output; plain `doctor.sh` output and exit code equal the base's (rc 0/0, identical); `doctor.sh --markdown` prints 13 ✅ rows; with `codename` = `a|b` plain and `--markdown` both exit 1 and the row reads `| codename | ❌ | "a\|b" is not valid: … |`; `doctor.sh --x` exits 2; `scripts/codeo-init.sh` is not in the diff.

**Criteria**

| Criterion | Verdict | Settled by |
|---|---|---|
| `/codeo:meta` shows a `Fact \| Value \| Likely stale` table with all 13 facts in today's order | met | direct run above; `tests/meta.test.sh` `prints_every_fact_and_the_capture_time` |
| LAN IP, Wi-Fi, Host OS and Engine are marked, no other row | met | direct run (`grep '⚠️'` lists exactly those four); `stale_column_marks_exactly_four_rows` |
| The staleness paragraph is gone, a one-line snapshot note remains | met | direct run; one note line, no `Most likely stale` |
| A late record keeps heading and warning outside the table and shows `Recorded by` as a row | met | direct run; the late-record cases, including the layout pin |
| The no-record and unreadable-record cases print their current messages unchanged, no table | met | equality with the base script's output for all four; `no_record_cases_print_no_table` |
| `/codeo:doctor` shows a `Check \| Status \| Detail` table, ✅ per passing check and ❌ per failing one | met | direct run of `doctor.sh --markdown`; `skills/doctor/SKILL.md:11` passes the flag |
| `doctor.sh` without the flag prints the same `ok\|fail` lines, `codeo-init.sh` output unchanged | met | identical to the base copy's output and exit code; `scripts/codeo-init.sh` not in the diff |
| `doctor.sh` exits non-zero when a check fails, with or without the flag | met | direct run: rc 1 plain and rc 1 `--markdown` |
| A meta value or a doctor detail containing `\|` renders as one cell | met | direct runs (`a\|b\\c`, `"a\|b"`); `a_pipe_or_backslash_stays_in_one_cell`, `doctor_markdown_keeps_a_pipe_in_one_cell` |
| The three named tests pass, and `docs/skills.md`, `README.md` and the changelog describe the tables where they describe the output | met — the tests pass; round 1's F1-F3 are fixed, and what is left is wording (F6-F8 below) | `bash tests/run.sh` exit 0; `README.md:214-228` is now a table; `README.md:572`, `docs/skills.md`, `changelog.d/243.md` |

**Documentation check.** The README's "Run /codeo:doctor" block is a table (blank line before it, header and separator, no code fence) with the same eleven checks as the old block; `README.md:314`, `README.md:300` and `docs/home-checkout.md:9` speak of rows and the four marked facts. Left: F6-F8.

**Independent review** (`QC review:` on opus, given the criteria and the diff only): no Critical or Important issue; it ran the scripts itself and its checks agree with the above. Its verdict was "With fixes", for four minor wording items, three of which are F6-F8.

**Findings**

- F1, F2, F3 (blocking in round 1) — fixed by `5409c02`. F4 and F5 stand as recorded in round 1 (F4 now covers `.sbx/README.md`, `docs/home-checkout.md` and `tests/devcontainer.test.sh`; still not blocking, since `plan.md` has no `### Round 2`).
- **F6 — non-blocking, `/codeo:implement`'s.** `README.md:504` says *Checks from /codeo:doctor* "covers the lines `/codeo:doctor` prints"; the skill shows rows. Wording: "the checks `/codeo:doctor` reports".
- **F7 — non-blocking, `/codeo:implement`'s.** `README.md:576-636`, the *Checks from /codeo:doctor* examples, are fenced `fail <check>: …` lines, which is `doctor.sh`'s plain output; `README.md:572` says so in the section intro, so only the shape differs from the ❌ row an engineer saw.
- **F8 — non-blocking, `/codeo:implement`'s.** `docs/container-templates.md:47` ("runs the same check in its `containers` line") and `.devcontainer/README.md:256` (the meta output "names" the LAN IP, Wi-Fi, OS version and engine, now by the ⚠️ column) have wording that predates the table; both still true in substance.

Not blocking, so no further round: three polish items on their own never send a change back, and each is a one-line wording edit the engineer can make at review, or `/codeo:triage` can collect from this dossier.

**Lease.** No shared environment is configured. The `skill:doctor` and `skill:meta` leases are released by `/codeo:close`, which releases everything this issue holds.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-11-30 — qc round 1: build ok, suite ok, 9 of 10 criteria met, 2 blocking and 3 non-blocking findings, back to implement · cost: 6m · opus-5-5 325k in + 3.6M cached / 15k out · sonnet-5-5 243k in + 26k cached / 567 out
- 2026-11-30 — qc round 2: build ok, suite ok, 10 of 10 criteria met, F1-F3 fixed, 3 non-blocking wording findings, clear · cost: 4m · opus-5-5 382k in + 2.2M cached / 12k out
