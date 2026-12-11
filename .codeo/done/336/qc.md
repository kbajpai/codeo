# Issue #336 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/336 |
| Branch | `fix/336-tracking-comment-not-updated-after` |
| Updated | 2026-12-11 |

## Where this stands

Round 1 graded `fe939d7`. No blocking finding; the verdict is clear and the change goes to `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-11 — `home-guard.test.sh` fails in the full `bash tests/run.sh` in this container and passes alone; it fails the same way on the unmodified base commit `b575258` (details in round 1). It is not this change's. Later work, no issue number yet: file the `home-guard.test.sh` full-suite failure with `/codeo:issue`, next to #338, which covers the same kind of failure in `home-launch.test.sh`.
- 2026-12-11 — agy not asked for; the review is Claude's alone.

## Outcome

### Round 1 — 2026-12-11

Graded base: b575258f2d26c7b917a772490edf713eea5436e9

**Scope.** `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`, exit 0. `overlap.sh 336`: nothing printed, exit 0. `overlap.sh --outside 336`: nothing printed, exit 0 (no file outside the footprint). `git diff origin/main...HEAD --stat`: 12 files, 557 insertions, 54 deletions. `scope.sh origin/main HEAD` printed `suite.shell=true` (needed for unclassified paths: `.codeo/336/*`, `changelog.d/336.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-track.sh`); no `deploy=` line, no environment configured.

**Build.** The `shell` suite's build command is `true`: exit 0.

**Suites.** `bash tests/track.test.sh`: `all cases passed`. `bash tests/run.sh` (whole `shell` suite), three full runs: the implementer's own run on this branch, `all cases passed`, exit 0; QC's run on this branch, `failed: home-guard.test.sh`, exit 1; QC's second run on this branch, `failed: home-guard.test.sh`, exit 1. `bash tests/run.sh home-guard` and `bash tests/home-guard.test.sh` three times: `all cases passed`, exit 0 each. The same full suite on the unmodified base commit `b575258`, in a scratch worktree: `failed: home-guard.test.sh`, exit 1. So `home-guard.test.sh` fails in the full suite with or without this change, passes alone, and does not reference the tracker (`grep -c track tests/home-guard.test.sh` prints 0); it is load-dependent and pre-existing, as #294's dossier recorded (`home-guard.test.sh failed once` on an unmodified tree). `bash tests/run.sh` otherwise lists no other failing file.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | A resumed `/codeo:init #N` on a host with an existing tracking comment leaves the new image, container and volume rows in it | `tests/track.test.sh` case `resume_after_a_lost_container` (line 730): three `add 333` calls on host `box1` against a comment holding `studio`'s removed rows leave three `box1 \| active` rows, the four old rows unchanged, three `PATCH` and no `POST`; passes | met — the edit path was never at fault; the cause of the original failure was the host's fine-grained token (plan Q1), which the engineer confirmed was replaced; the case guards the path and was green before the change as the plan says. Not proved on a real host (Q4) |
| 2 | A failure still prints the rows to add, with the cause | `failed_update_names_its_cause` (line 750), `failed_update_404_gets_the_hint` (line 791), `failed_reads_name_their_cause` (line 797): the line ends `(gh: <cause>)`, a refused write adds the `Issues: Read and write` hint, and `add this row by hand: \| … \|` is still printed, exit 3; pass | met |

**Documentation.** The plan's pages changed: `.devcontainer/README.md`, `docs/home-checkout.md` (the tracker paragraph) and `docs/troubleshooting.md` (a new Symptom / Cause / Fix entry, the group count 39 → 40, which the reviewer and a grep both confirm); the changelog fragment `changelog.d/336.md` is valid (`tools/changelog.sh cat` prints its bullet). No page uses an issue number, "now" or "no longer" about the change; no diagram changed. `wiki-rules` overlay: none; the pages follow the conventions of the existing ones. Findings F3 and F4 below are small inaccuracies in them.

#### Review

Independent review by Claude on `opus` (`QC review:`), from the acceptance criteria and the diff alone, no dossier. Verdict: Ready to merge, no Critical or Important finding. It checked both script copies differ only at the placeholder lines, every `gh` call goes through `gh_call`, the manifest hash matches the template without its stamp line, `bash tests/track.test.sh` and `bash tests/template-manifest.test.sh` pass, and the Bash 3.2 constructs used are portable.

**Findings.**

- F1 — non-blocking, `/codeo:plan`'s. The redaction covers only the `ghp_`/`gho_`/`ghu_`/`ghs_`/`ghr_`/`github_pat_` prefixes and `Bearer <x>`, not `token <x>`, unprefixed 40-hex tokens or `user:pass@` in a URL, though the plan's Global Constraints list `token <x>` and the pages say credentials are replaced. The implementer dropped `token <x>` deliberately (implement.md Notes: the rule would turn "personal access token (HTTP 403)" into "token <redacted>"), so the plan contradicted its own expected message. `gh` does not echo a token in the first line of an error, so the exposure is low. Cause: the plan.
- F2 — non-blocking, nobody's (a note for the pull request). Criterion 1 is met on the diagnosis (Q1) plus a regression guard, not by a live resume, and the earlier `could not read the tracking comment` line of the report stays unexplained (Q2); both are decisions the engineer took.
- F3 — non-blocking, `/codeo:plan`'s. `.devcontainer/README.md:711` and `docs/home-checkout.md:160` quote `confirm`'s refusal as `track: could not read the tracking comment for #<n>; not going on`; with a cause the line reads `… for #<n> (gh: <cause>); not going on`, and the new sentence does not name `confirm`. The plan's Task 5 asked only for the sentence beside the `add`/`mark` text.
- F4 — non-blocking, `/codeo:implement`'s. The new sentence says that with no `gh` message the line has no parentheses; the override line `could not read your GitHub login (gh api user failed)` always has them.
- F5, F6 — non-blocking, cosmetic, accepted. A 404 on a write that someone else's delete caused still gets the token hint; `tr -d '\000-\037'` strips ESC but leaves the rest of an ANSI sequence.
- F7 — non-blocking, nobody's. `home-guard.test.sh` fails in the full suite here, on this branch and on the base alike (see Suites); no test of this change fails.

No issue was filed in this pass.

**Routing.** Everything non-blocking is recorded; none of it sends the change back.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-11 — qc round 1: clear · cost: codeo 1.1.1 · 51m · opus-5-5 323k in + 2.1M cached / 13k out · sonnet-5-5 255k in + 2.8M cached / 7k out · time: model 49m19s · tools 1m42s · network 0m00s · engineer 0m00s · idle 0m00s · wall 51m01s · on linux-x86_64
