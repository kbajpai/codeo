# Issue #336 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/336 |
| Branch | `fix/336-tracking-comment-not-updated-after` |
| Updated | 2026-12-11 |

## Where this stands

Explored, not drafted. The code was read (`.devcontainer/codeo-track.sh`, its template copy, and its callers `codeo-container.sh`, `codeo-serve.sh`, `codeo-pool.sh`); nothing in the edit path differs between a fresh start and a resume, and the failure could not be reproduced in this container. The evidence under `## Notes` points at the host's `gh` token, not at the edit logic, and at one real defect in the tracker: it discards `gh`'s error text, so the cause was never printed. Q1-Q4 decide whether the plan is "print the cause, test the resume path" or also "find a second defect on the host". Blocked on Q1-Q4.

## Questions

### Q1 — Did the Linux host's `gh` token change between 2026-12-09 and today?

**Why it matters:** it settles the cause. On 2026-12-09 the Linux host's three `PATCH` calls on comment 7564788841 failed after the reads had succeeded. Today the same host wrote this issue's own image, container and volume rows (Host `Linux`, 19:15:54Z-19:15:59Z) into an existing comment with the same code. If the token was replaced or its permissions widened in between (a fine-grained token needs **Issues: Read and write**; on a public repository the reads succeed without it and only the writes answer 403), the cause is the token and the code change is to say so. If the token is the same one, the cause is still unknown and the plan needs a task that reproduces it on that host before anything is fixed.
**Options:** yes, it was replaced or regranted · no, the same token · not sure (then the plan adds a reproduction on the host, see Q4).

**Answer:**

### Q2 — Is the run's verbatim output kept anywhere, in particular the `could not read the tracking comment` line?

**Why it matters:** the issue says a read failed too, but `.codeo/done/294/implement.md` only paraphrases it, and the tracker has three different lines that fit: `could not read the tracking comment for #333; not going on` (`confirm`, which stops the start, yet the container started), `could not read tracking comment <id> on #333` (a failed body read) and `could not read the comments of #333` (a failed list). Which one it was, and which script printed it (the home container's or the host's), says whether there is a second failure to plan for or one line from a different login.
**Options:** paste the output here · it is gone (then the plan treats the read line as unexplained and relies on Q3's cause text to explain the next one).

**Answer:**

### Q3 — Print `gh`'s cause on every failed call of the tracker, or only on the failed update?

**Why it matters:** acceptance criterion 2 wants the rows "with the cause". Every `gh` call in `codeo-track.sh` ends in `2>/dev/null`, so no failure names its cause: list, read, create, update, delete, verify, and `confirm`'s refusal. Covering all of them is one helper and one line format; covering only the update leaves the read line of Q2 as blind as it was. Proposed format, still one `track:` line: `track: could not update tracking comment <id> on #<n> (gh: Resource not accessible by personal access token (HTTP 403)); add this row by hand: | … |`, with `gh`'s message cut to its first line and with any token-like text removed. A 403 or 404 on a write would also add `a fine-grained token needs Issues: Read and write`.
**Options:** every call, with the 403 hint (recommended) · every call, no hint · only create, update and delete.

**Answer:**

### Q4 — How is criterion 1 proved: by a test with a fake `gh`, or also by a live resume on the Linux host?

**Why it matters:** `tests/track.test.sh` can prove that `add` puts image, container and volume rows into a comment another host created (the resume case), and that a refused `PATCH` prints the row and the cause. It cannot prove the real host's token writes. A live check is a task marked `Runs on: the engineer's host` that resumes a scratch issue there and reads its comment; it costs a scratch issue and your time, and with a `host: container` lock its command has to be one a shell passes through unchanged. Needed in any case when Q1's answer is "no" or "not sure".
**Options:** fake `gh` tests only (recommended when Q1 is "yes") · tests and a live resume on the Linux host · tests, and `gh api -X PATCH` of a scratch comment on that host as a cheaper live check.

**Answer:**

## Notes

- 2026-12-11 — evidence gathered while exploring, all read-only:
  - Repository `kbajpai/codeo` is public, so listing and reading comments needs no Issues permission; editing does.
  - Comment 7564788841 on #333 is by `kbajpai` (`OWNER`), created 2026-12-09T20:28:37Z on host `studio`, 638 characters, well-formed table, LF line ends, no row for the Linux host. Nothing in its body can trip `parse_body` or the body comparison in `save`.
  - This container's `gh` login is an OAuth token with the `repo` scope, not the host's fine-grained token, so the manual `PATCH` "from inside the container" did not test the login that failed.
  - `codeo-serve.sh:369` runs `codeo-container.sh` on the host, which calls `track add` three times (`codeo-container.sh:696-698`) with the host's login; the three `could not update` lines are `codeo-track.sh:352-353`, reached only after `find_comment` and two body reads succeeded.
  - `templates/containers/.devcontainer/codeo-track.sh` is the same file with `@REPO_SLUG@` and `@CODENAME@` placeholders; any change is made in both.
- 2026-12-11 — other workflows in flight: #338 (`fix/338-tests-home-launch-test-sh`, kbajpai) is at `init` with no footprint and no changed files yet, so there is nothing to compare; the overlap check runs again once this plan has a footprint.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-11 — Q1-Q4 raised · cost: codeo 1.1.1 · 2m · fable-5-2 89k in + 914k cached / 10k out · time: model 1m51s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m58s · on linux-x86_64
