# Issue #303 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/303 |
| Branch | `feat/303-make-tools-release-sh-check` |
| Updated | 2026-12-07 |

## Where this stands

Explored `tools/release.sh`, `tests/release.test.sh`, `scripts/containers.sh` and #265's QC findings F7 and F8. Nothing is drafted yet: Q1-Q4 decide how stamp support is detected, how the two keys are counted and edited, how the "same result as before" criterion is proved, and whether the change gets a changelog entry. #298 and #301 are in flight; neither footprint names `tools/release.sh`, `tests/release.test.sh` or `changelog.d/303.md`, so no overlap question is raised.

## Questions

### Q1 — What should count as `scripts/containers.sh` supporting `--stamp`?

**Why it matters:** it is the one line that replaces `grep -q -- '--stamp'` at `tools/release.sh:197`, and it decides what the test's stub must contain to count as supporting. The existing case `prepare_runs_stamp_only_when_supported` marks its stub as supporting with the comment `# supports --stamp` (`tests/release.test.sh:369`), which the first criterion now says must not count, so that stub changes under every option.
**Options:**
- **A — a `case` arm that names the option (my pick).** Support means a line that is a `case` pattern containing `--stamp`: optional indentation, then `--stamp)`, alone or among alternatives such as `-s | --stamp)`. That is how `containers.sh` exposes it today (`scripts/containers.sh:45`, `--stamp) stamp=1 ;;`). A comment line starts with `#` and a usage or error message starts with `echo`, so neither matches. The test stub gains a real `case` with a `--stamp)` arm, and a second stub with only the comment proves the criterion.
- **B — any line that is not a comment.** Drop lines starting with `#`, then look for `--stamp` anywhere. Meets the criterion's words, but the usage line `echo "usage: containers.sh … | --stamp"` (`scripts/containers.sh:33`) would still count, and the issue names "an unrelated message" as a false match.
- **C — ask the script.** Run `containers.sh` with a bad argument and look for `--stamp` in the usage it prints. It reads what the script says it accepts, not its code, but it executes the script once more during `prepare`, usage text is still only text, and every test stub would have to print a usage line.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, a `case` arm that names the option.

### Q2 — How should `move_versions` count the key and make the edit?

**Why it matters:** it decides which files the refusal catches and how the edit is written. The issue asks that a missing key or a second one refuses, and that only the intended key changes. Under either option the count happens for both files before the first write, the refusal is one `release:` line on stderr with exit 1 naming the file, the key and the count, and the read-back at `tools/release.sh:131-133` stays.
**Options:**
- **A — count with `jq`, write with `jq` (my pick).** Count every object in the parsed file that has a `version` key (`plugin.json`) or a `ref` key (`config.json`), at any depth; refuse unless it is exactly one and it is `.version` or `.plugin.ref`. Then set that path with `jq`. The count does not depend on how the file is laid out, and the write cannot touch another key. `jq` rewrites the whole file in its own layout; I checked that both files are already in that layout today (`jq .` gives them back byte for byte), so today's release diff is unchanged, and `move_versions` already rewrites `config.json` this way when `plugin.sha` is present (`tools/release.sh:126-128`). A hand-formatted file would be re-laid-out at the next release.
- **B — count lines, keep the `sed`.** Count the lines the existing `sed` pattern matches; refuse unless exactly one, then run the `sed` as now. Smallest change and it never re-lays-out a file, but it sees only keys that start a line: a second key written inside a one-line object is neither counted nor rewritten, and a file that is all on one line is reported as "0 keys".

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, count with `jq` and write with `jq`.

### Q3 — What is the "real release dry run" of the third criterion, and how is it proved?

**Why it matters:** it decides the plan's last task. `publish --dry-run` is the only thing the script calls a dry run, but it cannot run on the unmodified tree: `v1.1.0` is already tagged, and the two changed spots are in `prepare`, which `publish` does not run.
**Options:**
- **A — `prepare` before and after, in two scratch clones (my pick).** The last task clones this checkout twice outside the repository, puts `main`'s `tools/release.sh` in one and the branch's in the other, runs `prepare v99.0.0 --date 2026-12-07` on a `release/v99.0.0` branch in each (against a local bare origin, as the tests do), and requires the two `git status --porcelain` listings and the two `git diff` outputs to be identical, with exit 0 from both. A one-off check recorded in `implement.md`; it leaves nothing in the repository. The suite's existing cases already run `prepare` against the real `scripts/containers.sh` on every run.
- **B — the suite alone.** Treat `bash tests/release.test.sh` passing as the proof, since its cases run `prepare` on copies of the real files. No extra task, but nothing compares against the behaviour before the change.
- **C — something else you meant** (say what).

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, `prepare` before and after in two scratch clones.

### Q4 — Should this change carry a changelog entry, `changelog.d/303.md`?

**Why it matters:** it decides whether the plan has a third file and a documentation task. `CONTRIBUTING.md` says an issue's entry is `changelog.d/<issue>.md`, and #297, also a change nobody outside this repository sees, added one. The issue puts "any change outside `tools/release.sh` and `tests/release.test.sh`" out of scope.
**Options:**
- **Add it (my pick):** one bullet saying `release.sh prepare` now refuses when `plugin.json` has no `version` key or more than one, or `config.json` has no `ref` key or more than one, and runs `containers.sh --stamp` only when that script has the option; header `Safe to bump mid-workflow: yes`. I read the issue's out-of-scope line as being about code. No page under `docs/` changes: `docs/release-checklist.md:113` already says "when that script supports it", which stays true.
- **No entry:** the two files only, and the plan says under Global Constraints that nothing is documented, on purpose.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): add it.

## Notes

- Not questions, stated so they can be corrected: the plan is a `docs/plans/2026-12-07-…-303.md` implementation plan with no reference doc; each of the two changes is written test first, in `tests/release.test.sh`; the missing-key refusal the issue's Key Requirements ask for gets a test case too, beside the second-key one; no task runs on your host and none needs a lease; `tests/release.test.sh` is not under the `skill` resource, so the footprint's `exclusive:` is `none`.


## Outcome

**Plan:** `docs/plans/2026-12-07-release-check-stamp-and-keys-303.md`, approved 2026-12-07 and left unstaged. Shape: an executable plan under `docs/plans/` with no reference doc.

**Decisions.**
- `tools/release.sh` gets `containers_supports_stamp`, which matches a `case` arm naming `--stamp` (alternatives allowed), so a comment or usage message no longer counts (Q1 A).
- `move_versions` counts `version` in `plugin.json` and `ref` in `config.json` with `jq` at any depth, requires exactly one at `.version` / `.plugin.ref` in both files before the first write, and sets it with `jq` (Q2 A). `jq .` returns both files unchanged today, so the release diff does not move. A missing key is already refused earlier by `check_agreement`, so it has no case of its own.
- The "same result as before" criterion is proved by running `prepare` with `main`'s and the branch's `release.sh` in two scratch clones and comparing (Q3 A); then the whole `tests/release.test.sh` and `tests/run.sh`.
- `changelog.d/303.md` is added; no page under `docs/` moves (Q4).
- Four tasks: stamp detection, key edits, changelog fragment, the before/after proof. None needs the engineer's host or a lease.

**Options rejected.** A non-comment `grep` for `--stamp` (the usage `echo` still matches); asking `containers.sh` for its usage; a line-counting `sed` (misses keys inside one-line objects); the suite alone as proof of "same result"; no changelog entry.

### Footprint

```
files:      tools/release.sh, tests/release.test.sh, changelog.d/303.md, docs/plans/2026-12-07-release-check-stamp-and-keys-303.md
wiki:       none
exclusive:  none
sequenced:  none
```


## Log

- 2026-12-07 — Q1-Q4 raised · cost: codeo 1.1.0 · 1m · fable-5-2 85k in + 481k cached / 5k out
- 2026-12-07 — planned: docs/plans/2026-12-07-release-check-stamp-and-keys-303.md · cost: codeo 1.1.0 · 20m · fable-5-2 91k in + 800k cached / 11k out · sonnet-5-5 103k in + 596k cached / 9k out
