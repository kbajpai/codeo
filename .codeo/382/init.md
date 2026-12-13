# Issue #382 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/382 |
| Branch | `feat/382-enforce-single-controller-worker-only` |
| Owner | kbajpai |
| Updated | 2026-12-13 |

## Where this stands

Branch `feat/382-enforce-single-controller-worker-only` cut off `main` at `56e65be26ae9b3493419c6466d3bc9bc7bec2b9b`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-13 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/382 — Enforce single-controller and worker-only roles in the host pool |
| State | open · labels `enhancement`, `priority: high` |
| Branch | `feat/382-enforce-single-controller-worker-only` off `main` at `56e65be` |
| Board | Ready → In progress |

**Problem.** The host pool already has one controller in practice, but `codeo serve` and `codeo` do not enforce roles. `serve install` on an enrolled worker deletes the controller's authorized key; `serve authorize` on a controller overwrites `name=local`; `serve check` on a healthy worker fails by demanding the controller-only volume and home container; `serve add` on a worker misleads the engineer into running `install`; `home`, `go` and `done` can run on a worker. The change adds three roles (`unconfigured`, `controller`, `worker`; recorded as `role=` in `serve.conf`, with legacy files detected), guards every transition and controller-only command, and makes `serve check` role-aware. It must stay bash 3.2 and BSD compatible, and the controller stays in rotation as `local`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Running `codeo serve install` on an enrolled `worker` exits `1`, leaves `~/.ssh/authorized_keys` and `serve.conf` untouched, and explains how to remove the worker first.
- [ ] Running `codeo serve authorize` on a `controller` exits `1` and leaves `serve.conf` and `~/.ssh/authorized_keys` untouched.
- [ ] Running `codeo serve authorize` on a `worker` with a different controller's key exits `1` and touches nothing; re-authorizing the same key and name remains idempotent.
- [ ] Running `codeo serve add`, `remove`, `hosts`, `codeo home`, `codeo go`, or `codeo done` on a `worker` exits `1` with a message directing the user to the controller.
- [ ] Running `codeo serve check` on a healthy `worker` prints `role: worker (<name>)` and exits `0` without requiring a home container or `codeo-serve-<owner>` volume.
- [ ] Removing a worker via `codeo serve remove <name>` (or `codeo serve uninstall` locally on the worker, even without `gh` or Docker available) returns the host cleanly to `unconfigured` so it can be re-enrolled or installed fresh.
- [ ] Existing `controller` (`kind=installed`) and `worker` (authorize-only) `serve.conf` files are recognized without breaking upgrades, and the controller remains in issue-container rotation as `local`.
- [ ] Unit tests cover all role transitions, refusals, legacy `serve.conf` detection, and `serve check` for both roles; `bash tests/run.sh`, `containers.sh --check`, and `man-embed.sh --check` pass.

**Out of scope.**
- Making the controller opt out of running issue containers (the controller is always in the rotation as `local`).
- macOS Docker Desktop `docker-config` CLI-plugin preservation and the Docker/`gh` readiness checks in `codeo serve check` (#381).
- Pool-aware `codeo list` (#383), and host-side `codeo issue`/`codeo go` rotation across workers.

**Open at intake.** None. Ordering with #381 is stated in the issue: whichever lands first, the other wires the Docker and `gh` readiness checks into both the controller and worker paths of `serve check`.

## Log

- 2026-12-13 — initialized: branch feat/382-enforce-single-controller-worker-only off main at 56e65be26ae9b3493419c6466d3bc9bc7bec2b9b · cost: codeo 1.1.1 · 0m · sonnet-5-5 23k in + 315k cached / 3k out · time: model 0m15s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m22s · on linux-x86_64
