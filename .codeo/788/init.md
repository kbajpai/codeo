# Issue #788 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/788 |
| Branch | `fix/788-fix-release-subshell-can-kill` |
| Owner | kbajpai |
| Updated | 2027-01-02 |

## Where this stands

Initialized branch `fix/788-fix-release-subshell-can-kill` off `origin/main` at `5b5d2b819ee8413cbdfe953999395581780851eb`, claimed `#788`, and handed off to `/codeo:plan`.

## Questions

None.

## Notes

- 2027-01-02 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/788 — fix(release): a subshell can kill the parent's progress watcher |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/788-fix-release-subshell-can-kill` off `main` at `5b5d2b819ee8413cbdfe953999395581780851eb` |
| Board | Ready → In progress |

**Problem.** The progress watcher in `scripts/release.sh` records its process id (`_rel_watch_pid`) without tracking which shell started it, so a subshell that runs `rel_dry_test_watch_stop` can kill the parent's watcher. Following #760's fix for the spinner in `lib/ui.sh` (`_ui_spin_owner`), only the shell that started the watcher should be able to stop it, while keeping `scripts/release.sh` Bash 3.2 and BSD safe.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Calling `rel_dry_test_watch_stop` from a subshell leaves the parent's watcher running.
- [ ] The parent still stops its watcher and restores the cursor, on normal exit and on interrupt.
- [ ] A test covers both.

**Out of scope.** None stated in the issue (preventive fix scoped to the release progress watcher in `scripts/release.sh`; `lib/ui.sh` was addressed in #760).

**Open at intake.** None.

## Log

- 2027-01-02 — initialized: branch fix/788-fix-release-subshell-can-kill off main at 5b5d2b819ee8413cbdfe953999395581780851eb · cost: codeo 1.14.1 · 1m · gemini-4-neon-high 55k in + 415k cached / 7k out · time: model 0m10s · tools 0m53s · network 0m17s · engineer 0m00s · idle 0m00s · wall 1m20s · on linux-x86_64
