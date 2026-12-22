# Issue #555 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/555 |
| Branch | `fix/555-only-require-unlocked-macos-login` |
| Owner | kbajpai |
| Updated | 2026-12-22 |

## Where this stands

Initialized. Branch `fix/555-only-require-unlocked-macos-login` cut off `main` at `7ec2cf5b`. Next: `/codeo:plan`, in the issue's container.

## Questions

None.

## Notes

- 2026-12-22 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/555 — Only require an unlocked macOS login keychain in `codeo go` and `codeo done` when host keychain access is needed |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/555-only-require-unlocked-macos-login` off `main` at `7ec2cf5b876726cb0b16dd57329830cc6242fcef` |
| Board | Ready → In progress |

**Problem.** On macOS, `codeo go` and `codeo done` run `keychain_check` before `home_pick` and refuse when
the login keychain is locked, which is the default over SSH. In container home mode (the default)
neither runs host `claude`, and `done` pulls no images, so the guard (older than #405 and #381) blocks
remote use for no reason, and its message wrongly says host `claude` reads the keychain. The code is
in `templates/containers/.devcontainer/codeo`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] On macOS with a locked `login.keychain-db`, `codeo done <N>` in container mode (`hm_mode=container`) succeeds without failing on `keychain_check`.
- [ ] On macOS with a locked `login.keychain-db`, `codeo go <N>` in container mode succeeds when host Docker does not depend on the macOS keychain (for example, a credential-free `DOCKER_CONFIG` or the pool/serve path), and fails with an accurate message when host keychain access is actually required.
- [ ] On macOS with a locked `login.keychain-db` and `CODEO_HOME_CLONE` (`hm_mode=clone`), `codeo go <N>` still refuses before running host `claude`.
- [ ] Managed templates are re-stamped and re-rendered (`bash scripts/containers.sh --check` passes), and the docs and man page match the new behaviour.
- [ ] `tests/codeo-command-go-done-serve.test.sh`, `tests/mac-check.sh`, `tools/shellcheck.sh` and `bash tests/run.sh` pass.

**Out of scope.** Changing macOS keychain settings or unlocking the keychain automatically; changing
`gh` authentication on macOS.

**Open at intake.** Whether `codeo done` in clone mode needs the keychain, and the exact condition
under which Docker in `codeo go` depends on it (both left to `/codeo:plan` by the issue).

## Log

- 2026-12-22 — initialized: branch fix/555-only-require-unlocked-macos-login off main at 7ec2cf5b · cost: codeo 1.6.0 · 0m · sonnet-5-6 59k in + 393k cached / 3k out · time: model 0m18s · tools 0m02s · network 0m04s · engineer 0m00s · idle 0m00s · wall 0m24s · on macos-arm64
