# Issue #336 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/336 |
| Branch | `fix/336-tracking-comment-not-updated-after` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Branch `fix/336-tracking-comment-not-updated-after` cut off `main` at `b575258f2d26c7b917a772490edf713eea5436e9`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-11 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/336 — The tracking comment is not updated after a resumed /codeo:init |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/336-tracking-comment-not-updated-after` off `main` at `b575258` |
| Board | Ready → In progress |

**Problem.** After `/codeo:init #333` resumed an issue whose container had been removed, the container started but the tracking comment on #333 was not updated: `track: could not update tracking comment 7564788841 on #333` named the image, container and volume rows to add by hand, and an earlier `could not read the tracking comment` line appeared in the same run. A `gh api -X PATCH` of that comment from inside the container succeeded, so the login can write it; the failure is in how `codeo-track.sh` reads or edits the comment on this path.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A resumed `/codeo:init #N` on a host with an existing tracking comment leaves the new image, container and volume rows in it.
- [ ] A failure still prints the rows to add, with the cause.

**Out of scope.** Backfilling #333's comment.

**Open at intake.** None. Found by #294 (dossier `.codeo/294/implement.md`, Task 2); the Linux host's `gh` login was a fine-grained token stored with `--insecure-storage`.

## Log

- 2026-12-11 — initialized: branch fix/336-tracking-comment-not-updated-after off main at b575258f2d26c7b917a772490edf713eea5436e9 · cost: codeo 1.1.1 · 0m · sonnet-5-5 27k in + 843k cached / 3k out · time:  · time: model 0m15s · tools 0m09s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m24s · on linux-x86_64
