# Issue #335 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/335 |
| Branch | `fix/335-tests-serve-live-sh-prints` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Round 1 is done: all three tasks of `docs/plans/2026-12-12-serve-live-preconditions-335.md` are built and committed, and nothing is open. The next step is `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-12 — rulings made while implementing: the plan's `_without_gh` case would not have removed `gh` (the system mirror carries `/usr/bin/gh`), so that case builds its own mirror with `gh` hidden; the plan's optional third argument of `sl_run` (extra env words) became the fourth, because Task 1 had already used the third for the mirror directory. Each costs a rewrite of one test helper if wrong.
- 2026-12-12 — deferred minors, none blocking: a login with whitespace or control characters, a host key that exists but is not a regular file, and the host-key line's order before the image check are not pinned by a test (the final review mutated each and the suite did not notice); the host-key message says "install sshd" even when only non-ed25519 keys exist, as the service does.
- 2026-12-12 — `bash tests/run.sh` was not run here (it took about 28 minutes in this container and is `/codeo:qc`'s); `bash tests/host-launch.test.sh` printed `all cases passed` after every task.

## Outcome

**Built.** `tests/serve-live.sh` now fails once, with one `FAIL precondition:` line naming the fix and the summary, before `ok preconditions`, when `gh` is not installed, when `gh api user -q .login` prints no usable login, or when the host key (`${CODEO_SSHD_KEY:-/etc/ssh/ssh_host_ed25519_key.pub}`) is not readable. The owner is the `gh` login, as in the service (`owner_raw` removed). The header's `Needs`, owner and exit-status paragraphs say so. `changelog.d/335.md` records it. Five stubbed cases in `tests/host-launch.test.sh` pin it (`t_serve_live_fails_once_without_a_gh_login`, `…_without_gh`, `…_without_sshd`, `…_reports_gh_first`, `t_serve_live_owner_is_the_gh_login`) and one pins the header and changelog.

**Commits.** `80cf616` (Task 1), `b881097` (Task 2), `f5e4654` and `b019fa9` (Task 3 and its one fix round: the exit-status line).

**Documentation pages.** None under `docs/`; the script's header and the changelog entry only, as planned.

**Build.** `true` (the `shell` suite's `build`) exit 0.

**Deviations.** The two helper rulings in Notes; nothing else.

## Log

- 2026-12-12 — implemented: 3 tasks, build ok · cost: codeo 1.1.1 · 35m · sonnet-5-5 361k in + 8.6M cached / 43k out · time: model 34m52s · tools 0m23s · network 0m00s · engineer 0m00s · idle 0m00s · wall 35m15s · on linux-x86_64
