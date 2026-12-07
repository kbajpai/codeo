# Issue #303 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/303 |
| Branch | `feat/303-make-tools-release-sh-check` |
| Updated | 2026-12-07 |

## Where this stands

Round 1 graded; one blocking finding, `/codeo:implement`'s: a key written twice in the same object is not caught. Nothing is open as a question.

## Questions

None.

## Notes

- `init.test.sh` fails inside `bash tests/run.sh` on the `codeo doctor` rows `image`, `ruleset-*` and `plugin-pin`, which depend on this container's image and on GitHub. It failed the same way at `472c62d` in a clean clone when `/codeo:implement` checked, and nothing in this diff touches `doctor` or `init`; it is not graded against this change.

## Outcome

### Round 1 — 2026-12-07

Graded base: 3299d5ae5f1a953e43e641187673286c49dc6860

Behind: merged 1 commit(s) from origin/main before grading

`sync-main` merged #301's commit (`3299d5a`, `docs: document every CODEO_* variable …`); none of its 20 files is `tools/release.sh`, `tests/release.test.sh` or `changelog.d/303.md`, so no re-check against this branch's work was needed. `overlap.sh 303` printed nothing (exit 0); `overlap.sh --outside 303` printed nothing (exit 0), so every changed path is inside the footprint.

**Scope.** `scope.sh origin/main HEAD` (exit 0): `suite shell needed for unclassified paths: .codeo/303/implement.md, init.md, issue.md, plan.md, changelog.d/303.md, tools/release.sh` and `suite.shell=true`. No `deploy=` line; no shared environment is configured.

**Build.** The `shell` suite's build is `true`: exit 0.

**Suite.** `bash tests/run.sh`: every file passes except `init.test.sh` (see Notes); `release.test.sh` is not among the failures. The reviewer also ran `bash tests/release.test.sh` whole, nested run included: `all cases passed`, exit 0.

**Before and after.** On the graded base's tree (`3299d5a`) plus the fixture changelog fragment, in two scratch clones, `prepare v99.0.0 --date 2026-12-07` with the base's `release.sh` and with this branch's: both exit 0, `git status --porcelain` 12 lines each and equal, `git diff HEAD` 188 lines each and equal, stdout, stderr and `SHA256SUMS` equal. `jq .` returns `.claude-plugin/plugin.json` and `.codeo/config.json` byte for byte as they are. The new pattern matches only `scripts/containers.sh:45` (`--stamp) stamp=1 ;;`).

| Criterion | Verdict | Settled by |
|---|---|---|
| A `scripts/containers.sh` that mentions `--stamp` only in a comment is treated as not supporting it. A test covers this. | met | `tests/release.test.sh:403-414` (comment and usage-line stub: calls are `--force`, `--check`, no `--stamp`); `tools/release.sh:200-202` |
| A `plugin.json` or `config.json` with a second matching key makes `move_versions` refuse. A test covers this. | not met — a second key inside another object refuses (`tests/release.test.sh:137-158`), but the same key written twice in one object does not: F1 | `tools/release.sh:122-129`, reproduced below |
| A real release dry run gives the same result as before on the unmodified tree. | met | the before-and-after comparison above |
| `bash tests/release.test.sh` passes. | met | the reviewer's whole-file run and `tests/run.sh` above |

**Documentation.** The plan says no page under `docs/` moves; checked: `docs/release-checklist.md:113` says the stamp runs "when that script supports it", still true, and `CONTRIBUTING.md` names neither check. `changelog.d/303.md` is present and in the project's form. No finding.

**Review.** An independent review on opus, given the acceptance criteria and the issue's key requirements only. Its verdict, quoted: "Ready to merge: With fixes." It found no Critical issue and one Important.

**Findings.**
- F1 — blocking — `/codeo:implement`'s. `tools/release.sh:122-129` (`check_single_key`) counts keys in the parsed JSON, and `jq` keeps only the last of two same-named keys in one object. Reproduced here with jq 1.8.1: for `{"version": "1.0.0", "version": "1.1.0"}` the filter `[.. | objects | select(has($k))] | length` prints `1`, and `.version = "9"` then writes a file with a single `"version": "9"`. So a literal second key passes the check and is rewritten away, where the issue says "if the key … appears more than once, the edit refuses instead of rewriting", and where the old `sed` would at least have changed both lines. The code does what the plan says (Q2 A counts the parsed file), so this is an implementation gap against the issue's wording, not a plan error: the plan's own test adds the second key under `.extra`, a different object, which hides it. Needed: also count the key in the file's text (a `grep -c`, or `jq --stream`), refuse on more than one, and add a test with a literal duplicate in the same object, in each file.
- F2 — non-blocking — `tests/release.test.sh:149` asserts only that stderr contains a `2`; `has 2 "$key" keys` would pin the message.
- F3 — non-blocking — `tests/release.test.sh:151-158` repeats the loop's `ref` pass, and its label "rc plugin untouched" claims more than it proves, since `restore_tree` makes the tree clean either way.
- F4 — non-blocking — `tools/release.sh:124-126`: a single key at the wrong path, or not a string, prints "has 1 \"ref\" keys, expected exactly one at .plugin.ref", which reads as a contradiction.
- F5 — non-blocking — `tools/release.sh:131`: `set_key` leaves `<file>.new` behind when `jq` itself fails (the EXIT trap's `git clean` removes it, so no harm).
- F6 — non-blocking — `tools/release.sh:200-202`: the pattern would also match an indented `--stamp)` line inside a help heredoc; nothing like that exists in `containers.sh` today.

**Routing.** One blocking finding, the implementer's. F2-F6 are polish that can ride the same round (F2 and F3 are the natural fix of the new test); on their own they would not send the change back. No `/codeo:issue` was filed in this pass.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-07 — graded round 1: build and suite pass (init.test.sh fails as at base); back to implement (F1) · cost: codeo 1.1.0 · 7m · opus-5-5 249k in + 2.4M cached / 10k out · sonnet-5-5 195k in + 456k cached / 4k out
