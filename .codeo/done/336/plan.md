# Issue #336 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/336 |
| Branch | `fix/336-tracking-comment-not-updated-after` |
| Updated | 2026-12-11 |

## Where this stands

Round 1 answered (Q1-Q4). Cause: the host token could not write; plan is "name the cause on every failed `gh` call, prove it with fake-`gh` tests, document it". Draft written to `plan-draft.md`, awaiting the agy review gate and approval.

## Questions

### Q1 — Did the Linux host's `gh` token change between 2026-12-09 and today?

**Why it matters:** it settles the cause. On 2026-12-09 the Linux host's three `PATCH` calls on comment 7564788841 failed after the reads had succeeded. Today the same host wrote this issue's own image, container and volume rows (Host `Linux`, 19:15:54Z-19:15:59Z) into an existing comment with the same code. If the token was replaced or its permissions widened in between (a fine-grained token needs **Issues: Read and write**; on a public repository the reads succeed without it and only the writes answer 403), the cause is the token and the code change is to say so. If the token is the same one, the cause is still unknown and the plan needs a task that reproduces it on that host before anything is fixed.
**Options:** yes, it was replaced or regranted · no, the same token · not sure (then the plan adds a reproduction on the host, see Q4).

**Answer:**
Yes, it was replaced or regranted (the engineer, 2026-12-11). So the cause on 2026-12-09 was the host's fine-grained token, which could read the public repository's comments but not write them; the tracker's edit logic is not at fault and the fix is to name the cause.

### Q2 — Is the run's verbatim output kept anywhere, in particular the `could not read the tracking comment` line?

**Why it matters:** the issue says a read failed too, but `.codeo/done/294/implement.md` only paraphrases it, and the tracker has three different lines that fit: `could not read the tracking comment for #333; not going on` (`confirm`, which stops the start, yet the container started), `could not read tracking comment <id> on #333` (a failed body read) and `could not read the comments of #333` (a failed list). Which one it was, and which script printed it (the home container's or the host's), says whether there is a second failure to plan for or one line from a different login.
**Options:** paste the output here · it is gone (then the plan treats the read line as unexplained and relies on Q3's cause text to explain the next one).

**Answer:**
Not sure; the verbatim output is not kept. Go with your picks (the engineer, 2026-12-11). The read line stays unexplained, and every failed call prints its cause after this change, so the next occurrence explains itself.

### Q3 — Print `gh`'s cause on every failed call of the tracker, or only on the failed update?

**Why it matters:** acceptance criterion 2 wants the rows "with the cause". Every `gh` call in `codeo-track.sh` ends in `2>/dev/null`, so no failure names its cause: list, read, create, update, delete, verify, and `confirm`'s refusal. Covering all of them is one helper and one line format; covering only the update leaves the read line of Q2 as blind as it was. Proposed format, still one `track:` line: `track: could not update tracking comment <id> on #<n> (gh: Resource not accessible by personal access token (HTTP 403)); add this row by hand: | … |`, with `gh`'s message cut to its first line and with any token-like text removed. A 403 or 404 on a write would also add `a fine-grained token needs Issues: Read and write`.
**Options:** every call, with the 403 hint (recommended) · every call, no hint · only create, update and delete.

**Answer:**
Every call (the engineer, 2026-12-11), with the 403 hint (my pick, taken as approved by "every call").

### Q4 — How is criterion 1 proved: by a test with a fake `gh`, or also by a live resume on the Linux host?

**Why it matters:** `tests/track.test.sh` can prove that `add` puts image, container and volume rows into a comment another host created (the resume case), and that a refused `PATCH` prints the row and the cause. It cannot prove the real host's token writes. A live check is a task marked `Runs on: the engineer's host` that resumes a scratch issue there and reads its comment; it costs a scratch issue and your time, and with a `host: container` lock its command has to be one a shell passes through unchanged. Needed in any case when Q1's answer is "no" or "not sure".
**Options:** fake `gh` tests only (recommended when Q1 is "yes") · tests and a live resume on the Linux host · tests, and `gh api -X PATCH` of a scratch comment on that host as a cheaper live check.

**Answer:**
Go with your picks (the engineer, 2026-12-11): fake `gh` tests only, since Q1 is "yes". No live resume task; the live check of a real token stays outside this plan.

## Notes

- 2026-12-11 — evidence gathered while exploring, all read-only:
  - Repository `kbajpai/codeo` is public, so listing and reading comments needs no Issues permission; editing does.
  - Comment 7564788841 on #333 is by `kbajpai` (`OWNER`), created 2026-12-09T20:28:37Z on host `studio`, 638 characters, well-formed table, LF line ends, no row for the Linux host. Nothing in its body can trip `parse_body` or the body comparison in `save`.
  - This container's `gh` login is an OAuth token with the `repo` scope, not the host's fine-grained token, so the manual `PATCH` "from inside the container" did not test the login that failed.
  - `codeo-serve.sh:369` runs `codeo-container.sh` on the host, which calls `track add` three times (`codeo-container.sh:696-698`) with the host's login; the three `could not update` lines are `codeo-track.sh:352-353`, reached only after `find_comment` and two body reads succeeded.
  - `templates/containers/.devcontainer/codeo-track.sh` is the same file with `@REPO_SLUG@` and `@CODENAME@` placeholders; any change is made in both.
- 2026-12-11 — agy not run: unusable output (exit 14, twice); the engineer chose to go on without agy.
- 2026-12-11 — other workflows in flight: #338 (`fix/338-tests-home-launch-test-sh`, kbajpai) is at `init` with no footprint and no changed files yet, so there is nothing to compare; the overlap check runs again once this plan has a footprint.

- 2026-12-11 — plan approved by the engineer.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-11-tracking-comment-cause-336.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `docs/plans/`, six checkbox tasks each with its proof command; no reference doc |

**Decisions.** The cause of #336 was the Linux host's fine-grained token, which could read but not write the public repository's comments (Q1); the edit logic is not at fault. The fix is `gh_call`/`gh_cause` in `codeo-track.sh`: every failed `gh` call names its cause (first line, credentials removed, 200 characters), a refused write adds the *Issues: Read and write* hint, and messages without a cause are unchanged (Q3). Proved with fake-`gh` tests only (Q4).

**Rejected.** Naming the cause only on the failed update (leaves the read failure blind); a live resume task on the Linux host (the token has since been fixed, so it proves nothing about this change).

**Documentation the plan changes.** `.devcontainer/README.md`, `docs/home-checkout.md`, `docs/troubleshooting.md`, and the fragment `changelog.d/336.md`. No wiki module.

**Open.** The verbatim `could not read the tracking comment` line of 2026-12-09 is lost (Q2) and stays unexplained. agy not run: unusable output (twice); the engineer went on without it. No intake question was resolved, no `/codeo:issue` filed, no optional skill missing.

### Footprint

```
files:      .devcontainer/codeo-track.sh, templates/containers/.devcontainer/codeo-track.sh, templates/containers.manifest, tests/track.test.sh, .devcontainer/README.md, docs/home-checkout.md, docs/troubleshooting.md, changelog.d/336.md, docs/plans/2026-12-11-tracking-comment-cause-336.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-11 — Q1-Q4 raised · cost: codeo 1.1.1 · 2m · fable-5-2 89k in + 914k cached / 10k out · time: model 1m51s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m58s · on linux-x86_64
- 2026-12-11 — planned: docs/plans/2026-12-11-tracking-comment-cause-336.md · cost: codeo 1.1.1 · 15m · fable-5-2 93k in + 1M cached / 11k out · sonnet-5-5 128k in + 3.4M cached / 20k out · time: model 4m57s · tools 2m27s · network 0m00s · engineer 7m09s · idle 0m00s · wall 14m33s · on linux-x86_64
