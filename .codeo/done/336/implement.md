# Issue #336 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/336 |
| Branch | `fix/336-tracking-comment-not-updated-after` |
| Updated | 2026-12-11 |

## Where this stands

All six tasks of the plan are done and committed; the suite's build command and the whole test suite pass. Nothing is open. Next step: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-11 — the plan contradicted itself in two places, found by the pre-flight scan and ruled before dispatch: (1) its generic `token <x>` redaction rule would have turned "personal access token (HTTP 403)" into "token <redacted>", destroying the cause the issue asks to show — dropped, only the `ghp_`/`gho_`/`ghu_`/`ghs_`/`ghr_`/`github_pat_` prefixes and `Bearer <value>` are redacted; (2) real `gh` stderr starts with `gh: `, so `gh_cause` strips one leading `gh: ` (otherwise the line would read `(gh: gh: …)`). Tasks 2 and 3 went in as one commit, as the plan itself required (the red tests cannot be committed alone).
- 2026-12-11 — deferred minors from the reviews: no test for the `cmd_override` login cause, and none that a success after a failure clears the cause (the stub ends the run at a failure, so it cannot be set up); the 200-character cut applies to gh's message, the permission hint is appended after it.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-11-tracking-comment-cause-336.md` |
| Build | the `shell` suite's build command (`true`) exits 0; `bash tests/run.sh` exits 0, "all cases passed" |
| Deployed | no shared environment is configured |

**Built.** `.devcontainer/codeo-track.sh` and its template copy (revision stamp 6 → 7, `templates/containers.manifest` rewritten by `containers.sh --stamp`): `gh_call` keeps `gh`'s stderr in one scratch file and clears it on success; `gh_cause` turns the first line into ` (gh: <message>)` with credentials replaced by `<redacted>`, cut at 200 characters, and adds `; a fine-grained token needs Issues: Read and write` for a refused write. Every `gh` call goes through `gh_call`, and every failure line of `add`, `mark`, `confirm`, `holder` and `override` carries the cause; with no cause the lines are as before. `tests/track.test.sh`: the stub gains `errtext` and `failpatch`; new cases for the resumed `add` against an existing comment (three `PATCH`es to the comment, no `POST`), the cause on a failed update (403, 404, 500), redaction and length, and the cause on every read, `confirm` and `holder`, including no stale cause after a malformed table.

**Documentation changed.** `.devcontainer/README.md` and `docs/home-checkout.md` (the tracker paragraph), `docs/troubleshooting.md` (a new Symptom / Cause / Fix entry; the group count 39 → 40), and the fragment `changelog.d/336.md`. No wiki module.

**Deviations from the plan.** The two rulings above. The reads in `cmd_override`'s login call and `find_comment`/`read_body` were converted as the plan intended; the `gh api user` conversion in `cmd_override` has no test of its own.

**Commits.** acbfd37 (test pin), 2e4d1b1 (update cause), dbb7a38 (read causes, template, stamp), 0e9a16e (docs), e8e9bbf (changelog fragment), each reviewed clean; the final whole-branch review was clear.

## Log

- 2026-12-11 — implemented: docs/plans/2026-12-11-tracking-comment-cause-336.md · cost: codeo 1.1.1 · 28m · sonnet-5-5 560k in + 12.1M cached / 62k out · time: model 28m05s · tools 0m14s · network 0m00s · engineer 0m00s · idle 0m00s · wall 28m19s · on linux-x86_64
