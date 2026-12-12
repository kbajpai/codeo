# Issue #355 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/355 |
| Branch | `fix/355-fix-review-sh-status-reporting` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Branch `fix/355-fix-review-sh-status-reporting` cut off `main` at `193c57a9b96ec44790e202cda76213f83556b5cb`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-12 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/355 — Fix review.sh status reporting sign-in=unknown on macOS when timeout is missing |
| State | open · labels `bug`, `priority: medium`, `agy` |
| Branch | `fix/355-fix-review-sh-status-reporting` off `main` at `193c57a` |
| Board | Ready → In progress |

**Problem.** `review.sh status` probes sign-in with `timeout 20 "$command" usage` (`scripts/review.sh:129`) without checking that `timeout` exists. On stock macOS the probe exits 127, which `status` reads as "could not run", so it always prints `sign-in=unknown` even when `agy` is signed in, and `/codeo:doctor` treats a signed-in `agy` as unverified. `review.sh run` guards with `command -v timeout` (line 623) but has no `gtimeout` fallback, and `scripts/doctor.sh` (lines 789-792) wraps `status` with a bare `timeout 40` and carries a stale macOS exit-127 comment. `docs/review-engine.md` must state which timeout binaries are used.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With no `timeout` or `gtimeout` on `PATH` and an `agy` stub exiting 0, `review.sh status` prints `sign-in=yes`.
- [ ] With no timeout binary and an `agy` stub exiting 1, `review.sh status` prints `sign-in=no`.
- [ ] With only `gtimeout` on `PATH`, `review.sh status`, `review.sh run`, and `doctor.sh`'s `agy` check all use it (and `doctor.sh` reports `sign-in yes` for a signed-in stub).
- [ ] With `timeout` on `PATH`, behaviour is unchanged, including `sign-in=unknown` on exit 124.
- [ ] `bash tests/run.sh` passes with new cases for the above, and `shellcheck` is clean.

**Out of scope.** Stripping host environment variables or passing `--disable-slash-commands` to `agy` (#357); the `brain/` cleanup race and accumulating `conversations/*.db` files (left to #342); the `claude-model` check when `review.agy.model` is unset.

**Open at intake.** None.

## Log

- 2026-12-12 — initialized: branch fix/355-fix-review-sh-status-reporting off main at 193c57a9b96ec44790e202cda76213f83556b5cb · codeo 1.1.1 · 0m · sonnet-5-5 23k in + 190k cached / 2k out ·  · time: model 0m14s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m21s · on linux-x86_64
