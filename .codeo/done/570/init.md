# Issue #570 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/570 |
| Branch | `fix/570-quiet-output-can-hide-real` |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Initialized. Branch `fix/570-quiet-output-can-hide-real` off `main` at `0bf4a838560d291c63e1e223b77d25bbaa42e555`. Next: `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-23 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/570 — Quiet output can hide the real reason a start failed |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/570-quiet-output-can-hide-real` off `main` at `0bf4a838560d291c63e1e223b77d25bbaa42e555` |
| Board | Ready → In progress |

**Problem.** Quiet output (#556) can hide why a start failed. In `codeo-container.sh`, a failing
`docker rm -f`, `docker volume create` or `chown` exec after a build has no `die`, so the captured
build log is dumped after its error and a BuildKit line is reported as the reason. In
`devcontainer-start.sh`, the "fix what it printed" TODO can point at output a launcher hid.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With `docker rm -f`, `docker volume create` or the `chown` exec stubbed to fail after a build, the last stderr line names that step, not a BuildKit line.
- [ ] A quiet launcher start where `plugins.sh` fails without a `plugins:` line shows its error, or the TODO says how to see it.
- [ ] The `window-title.sh` TODO is accurate wherever it can print.

**Out of scope.** The other quiet-output polish notes from #556.

**Open at intake.** The issue lists no unresolved questions; neither failure has been reproduced.

## Log

- 2026-12-23 — initialized: branch fix/570-quiet-output-can-hide-real off main at 0bf4a838560d291c63e1e223b77d25bbaa42e555 · cost: codeo 1.7.0 · 0m · sonnet-5-6 56k in + 340k cached / 3k out ·  · time: model 0m20s · tools 0m00s · network 0m09s · engineer 0m00s · idle 0m00s · wall 0m29s · on linux-x86_64
