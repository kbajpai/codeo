# Issue #335 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/335 |
| Branch | `fix/335-tests-serve-live-sh-prints` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Branch `fix/335-tests-serve-live-sh-prints` cut off `main` at `89255cffc2f576b1c8c3e74e27a744cb51c6a635`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-12 — approved in advance by the command that started this run
- 2026-12-12 — the issue was filed without `/codeo:issue`, so there is no intake dossier to adopt.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/335 — tests/serve-live.sh prints ok preconditions without a gh login or sshd |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/335-tests-serve-live-sh-prints` off `main` at `89255cf` |
| Board | Ready → In progress |

**Problem.** `bash tests/serve-live.sh` prints `ok preconditions` on a host where `gh` has no usable login, or where `sshd` is not installed, and then fails the checks that follow (`serve install`, `check`, `uninstall`, the ping, the key checks) with five or six FAILs that share one missing prerequisite. Found in #294's live checks: an expired `gh` token gave `serve: cannot tell who you are` three times, and a WSL2 distribution without `sshd` gave `the host key /etc/ssh/ssh_host_ed25519_key.pub is not readable` plus five more FAILs. The script's header lists `gh` signed in and a running `sshd` as prerequisites, but its precondition step checks only the image and the engine. The precondition step should fail once, with one line, when `gh api user --jq .login` prints no login, and once when `sshd` is not installed (no `/etc/ssh/ssh_host_ed25519_key.pub`).

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] On a host with an invalid `gh` token the script prints one `FAIL precondition:` line naming the fix and stops.
- [ ] On a host with no `sshd` it does the same.

**Out of scope.** Installing either for the engineer.

**Open at intake.** None. Reference: #294 (`tests/serve-live.sh` header; `.codeo/294/implement.md`, Tasks 2-4).

## Log

- 2026-12-12 — initialized: branch fix/335-tests-serve-live-sh-prints off main at 89255cffc2f576b1c8c3e74e27a744cb51c6a635 · cost: codeo 1.1.1 · 0m · sonnet-5-5 21k in + 346k cached / 3k out · time: model 0m16s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m24s · on linux-x86_64
