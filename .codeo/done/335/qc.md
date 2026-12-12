# Issue #335 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/335 |
| Branch | `fix/335-tests-serve-live-sh-prints` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Round 1 is graded and clear; nothing is open. The next step is `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-12 — F1 below (the macOS wording of the host-key message) is non-blocking and left for the engineer to file or ignore; the other review remarks and the implement dossier's deferred minors (an untested whitespace/control-character login, a host key that is not a regular file) are recapped there too, not raised.

## Outcome

### Round 1 — 2026-12-12

Graded base: 89255cffc2f576b1c8c3e74e27a744cb51c6a635

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0, no merge, no `Behind:` line). `overlap.sh 335`: no output, exit 0.

**Scope.** `git diff origin/main...HEAD --stat`: 7 files, 385 insertions, 24 deletions: `.codeo/335/{implement,init,plan}.md`, `changelog.d/335.md`, `docs/plans/2026-12-12-serve-live-preconditions-335.md`, `tests/host-launch.test.sh`, `tests/serve-live.sh`. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths `.codeo/335/*` and `changelog.d/335.md`, so the suite is needed); no `deploy=` line (no environment configured). `overlap.sh --outside 335`: no output, exit 0 — the branch changed nothing outside its footprint.

**Build.** `shell` suite `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh` (the `shell` suite's `test`, run whole): `all cases passed`, `real 25m23.633s`, exit 0. The review's mutation run (host-key line replaced by `true`) made `t_serve_live_fails_once_without_sshd` fail with "not exactly one FAIL line", and the cascade from the issue came back, so the new cases can fail.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | On a host with an invalid `gh` token the script prints one `FAIL precondition:` line naming the fix and stops. | met | `tests/serve-live.sh` `need "gh has no usable login (gh api user printed none); run 'gh auth login' …"` after `login=$(gh api user -q .login …) \|\| login=""`, before `init_names`; `t_serve_live_fails_once_without_a_gh_login` asserts exit 1, exactly one `FAIL`, no `ok preconditions`, no `serve install`, `platform:` first, `summary: 0 ok, 1 FAIL` last; `t_serve_live_fails_once_without_gh` and `t_serve_live_reports_gh_first` cover the neighbours |
| 2 | On a host with no `sshd` it does the same. | met | `tests/serve-live.sh` `[[ -r "$hostkey" && -f "$hostkey" ]] \|\| need "the host key $hostkey is not readable; install sshd …"` for `${CODEO_SSHD_KEY:-/etc/ssh/ssh_host_ed25519_key.pub}`; `t_serve_live_fails_once_without_sshd` |

**Rules and footprint.** No invariants file is configured and the overlay has no further rules (`overlay.sh qc invariants-extra` exit 3). The plan's footprint (`tests/serve-live.sh`, `tests/host-launch.test.sh`, `changelog.d/335.md`, the plan) matches what the branch changed.

**Documentation.** The plan says no page moves. Checked: `docs/setting-up.md:103`, `docs/quickstart.md:168` and `.devcontainer/README.md:385-386` say the script "has run" on each platform and name no precondition or owner rule, so none is made untrue; `docs/troubleshooting.md` mentions of `CODEO_OWNER` describe the service and launcher, not this script. The script's own header says what the code does (`Needs`, owner, exit status) and `changelog.d/335.md` has the shape of the other entries.

**Review (Claude, `opus`).** Both criteria met and tested; the owner change matches the service's `owner_raw` and `owner_slug`; the header matches the code. It ran `bash tests/host-launch.test.sh` (all cases passed) and one mutation. One finding, F1. Reviewer's own conclusion, quoted in plain text: ready to merge.

**Findings.**

- F1 — non-blocking, `/codeo:implement`'s if ever taken up: `tests/serve-live.sh:307` tells a Mac with Remote Login never turned on to "install sshd (openssh-server)"; on macOS sshd is built in and the fix is to turn on Remote Login (`.devcontainer/README.md:385`). The `gh` line above it already carries a macOS hint, so a parallel "(on a Mac: turn on Remote Login)" would match. The reviewer was not certain macOS makes the keys only at first start and did not verify it on a Mac.
- Recapped, not raised: the implement dossier's deferred minors (a login with whitespace or control characters and a host key that is not a regular file are not pinned by a test).

No issue was filed for this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-12 — round 1: clear · cost: codeo 1.1.1 · 26m · opus-5-5 247k in + 1.6M cached / 9k out · sonnet-5-5 34k in + 1.1M cached / 3k out · time: model 24m16s · tools 0m14s · network 0m00s · engineer 1m34s · idle 0m00s · wall 26m04s · on linux-x86_64
