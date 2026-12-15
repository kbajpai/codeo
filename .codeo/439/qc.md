# Issue #439 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/439 |
| Branch | `fix/439-fix-image-verify-test-sh` |
| Updated | 2026-12-15 |

## Where this stands

Round 1 is written and the verdict is clear: no blocking finding. Next: `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-15 — Pre-existing, outside this diff: `scripts/inflight.sh:128` has the same hazard the guard now catches in tests (`printf '%s\n' "$text" | awk '… exit'` under `set -euo pipefail`, over a dossier's text). Promised later work, no issue number: file it with `/codeo:issue` ("make inflight.sh's `touched_of` read its dossier text without a closing pipe").

## Outcome

### Round 1 — 2026-12-15

Graded base: e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad

`sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main`; no `Behind:` line. `overlap.sh 439` printed nothing (exit 0); `overlap.sh --outside 439` printed nothing (exit 0), so the branch changed nothing outside the plan's footprint.

**Scope** (`scope.sh origin/main HEAD`, exit 0): `suite shell needed for unclassified paths: .codeo/439/*.md, CONTRIBUTING.md, changelog.d/439.md`, `suite.shell=true`. No environment is configured, so there is no `deploy=` line and no `#### Environment` block.

**Build.** `shell` suite `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh` (the `shell` suite, whole): exit 1, one case failed, in one file: `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]` / `1 case(s) failed` / `failed: wiki-fingerprint.test.sh`. That file is unchanged on this branch (`git diff origin/main...HEAD -- tests/wiki-fingerprint.test.sh` is empty), and `bash tests/run.sh wiki-fingerprint` run alone printed `all cases passed` (exit 0); it is the timing flake #420 names (F3). Every other file passed. `bash tests/pipefail-safe.test.sh` and `bash tests/readme.test.sh` print `all cases passed`. 200 runs of `tests/image-verify.test.sh`, 16 at a time (`seq 200 | xargs -P16 … | wc -l`): `0` failures.

| Criterion | Verdict | Settled by |
|---|---|---|
| `tests/image-verify.test.sh` passes 200 runs in a row under parallel load | met | 200 runs, 16 at a time, 0 failures this pass. The unfixed file also passes on an idle machine, so the proof the race is gone is structural: `agy_comment` (`tests/image-verify.test.sh:79-81`) is one `awk` over the file with no pipe, and `:168` reads `gpg`'s whole output; the guard finds no `producer \| awk … exit` left |
| `agy_comment` returns the same comment lines as before for the three Dockerfiles | met | the reviewer ran the old and the new function on the three Dockerfiles: the same 6 lines in the same order each; the implement round's byte comparison against its pre-change baseline was identical |
| A test or a scan fails if a `producer \| awk … exit` pipe is added to a test file that runs under `pipefail` | met | `tests/pipefail-safe.test.sh` runs `tests/fixtures/pipefail-safe/hits.awk` (`only=hard`) over every test file: self-check sample (11 flagged, 6 clean), fixtures `flagged.sh` (7) and `clean.sh` (0), and the suite scan; it printed `all cases passed` |
| The CI run on `main` after the fix is green | not yet checkable — it needs the CI run on `main` after the merge; `/codeo:close` records it | — |

**Documentation.** The change moves one page: `CONTRIBUTING.md`'s pipefail paragraph (line 39), which now names `awk '… exit …'` and `sed '…q'` beside `grep -q`, says what to write instead, and says `| head` and `grep -m` are not scanned. It matches the code. The `Limits:` comments in `hits.awk`, `tests/pipefail-safe.test.sh` and `tests/readme.test.sh` agree with each other and with the code. No page under `docs/` describes the guard; the plan said so and the diff leaves none stale. `changelog.d/439.md` has the form of its neighbours. No wiki module.

**Review** (opus, `QC review:`, given the acceptance criteria and the issue title only; no dossier or plan text). Critical: none. Important: none. Its verdict: ready to merge. Its minors:
- F1 — non-blocking; `/codeo:implement`'s. `tests/fixtures/pipefail-safe/hits.awk`, `marks()`: a quoted `sed` program that contains the word `exit` gets the awk marker and never the sed one, so `p | sed '/exit/q'` and `p | sed -n '/exit/{p;q}'` are not flagged (reproduced this pass; `p | sed '/x/q'` is). A false negative only for `sed` programs that mention `exit`; the Limits do not say so. Fix: build both markers and add the case to the self-check sample.
- F2 — non-blocking; `/codeo:implement`'s. `hits.awk`, `early()`: a consumer behind an environment assignment (`p | LC_ALL=C awk '{ exit }'`) is not seen (reproduced) and the Limits do not list it, as they list `command grep`. Fix: say so in the Limits, or skip leading `NAME=value` words.
- F3 — non-blocking; neither skill's. `tests/wiki-fingerprint.test.sh` fails under whole-suite load, here and in the implement round: the timing flake #420, which this issue rules out of scope; the file is untouched.
- Pre-existing and outside the diff, recorded under `## Notes`: `scripts/inflight.sh:128`.
- Already recorded at implement: the `| {awk}`, `| (awk)`, `| env awk` wrappers; BSD awk and gawk were not run here (the `macos` CI job runs `hits.awk` on BSD awk).

**Routing.** No blocking finding: the three non-blocking findings are recorded and do not send the change back. The criterion that cannot be read yet is the post-merge CI run, which `/codeo:close` owns. No `/codeo:issue` was filed in this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-15 — round 1: clear · cost: codeo 1.1.1 · 31m · opus-5-5 304k in + 1.6M cached / 13k out · sonnet-5-5 36k in + 1.9M cached / 6k out · time: model 16m47s · tools 1m38s · network 0m00s · engineer 13m03s · idle 0m00s · wall 31m28s · on linux-x86_64
