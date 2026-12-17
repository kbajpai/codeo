# Issue #403 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/403 |
| Branch | `feat/403-auto-fast-forward-home-checkout` |
| Updated | 2026-12-17 |

## Where this stands

Round 1 is done: all six tasks of `docs/plans/2026-12-17-home-checkout-auto-fast-forward-403.md` are built, reviewed and committed, and the build step is green. Nothing is open; the next step is `/codeo:qc`.

## Questions

None.

## Notes

- Subagents ran on the configured model (`sonnet`), as the project requires; no task was escalated.
- Deferred minors (reviewed, none blocking): the `bounded_under_load` case in `tests/home-sync.test.sh` passes trivially because its `timeout` stub exits 124 at once; the launcher's no-script notice prints for any failed `test -f`, not only an absent script; `CODEO_HOME_SYNC*` also reach the issue containers' `shell` and start-script execs; `done` has no clone-mode sync case and there is no off-with-script-present case; ssh `BatchMode` hardening was left out as outside the brief.

## Outcome

**Built.** Tasks 1-6 of the plan, round 1:

1. `.devcontainer/scripts/home-sync.sh` (new, managed script) and `tests/home-sync.test.sh`: acts only in the `home` role, never stashes, resets or rebases, fast-forwards only a clean checkout that is strictly behind `origin/<base>`, prints one `home:` line, always exits 0. A moved `plugin.ref` or `plugin.sha` runs `plugins.sh` in the container.
2. `codeo-container.sh`: `codeo home` syncs with `--no-plugins` before the start script; `shell home` and `open home` sync with plugins; a new `sync home` verb; `CODEO_HOME_SYNC` and `CODEO_HOME_SYNC_TIMEOUT` are forwarded into the container execs when set.
3. `codeo go` and `codeo done` sync once per command (stderr only, stdout unchanged), through the container verb or directly in a host clone.
4. The `## role-guard` sections of the `init`, `triage`, `wiki`, `cleanup` and `issue` overlays and the four seeds run `home-sync.sh` after the role check; `tests/home-sync-overlays.test.sh` pins it.
5. Documentation and changelog (below).
6. Stamps: `home-sync.sh` rev 1, `codeo` 132, `codeo.1` 58, `codeo-container.sh` 47; manifest regenerated.

Also fixed along the way: the executable bit on `home-sync.sh`; the octal-looking `CODEO_HOME_SYNC_TIMEOUT` values (`08`, `010`) now fall back to 10; the manifest count in `tests/containers.test.sh` (18 to 19); both variables added to the `codeo-container.sh` help ENVIRONMENT.

**Documentation changed:** `docs/home-checkout.md` (new section, the two `git pull` lines), `.devcontainer/README.md`, `docs/troubleshooting.md`, the `codeo` help text and `codeo.1` with its embedded copy, `changelog.d/403.md`.

**Build result:** the `shell` suite's build command is `true`: exit 0. `bash scripts/containers.sh --check`, `bash tools/man-embed.sh --check` and `bash tools/shellcheck.sh` exit 0. The whole suite, run once for information (qc grades it), failed only `tests/review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (exit 127 instead of 15), which fails the same way on a clean `origin/main` in this container.

**Deviations from the plan:** troubleshooting rows are one entry inside "During a workflow", not a new section, because `tests/readme.test.sh` pins the page's three groups; the two variables appear in the main `codeo` help ENVIRONMENT and the man page, not in the `go` and `done` lists, which `tests/codeo-help.test.sh` ties to what `codeo` itself reads. A fix wave before the stamps closed seven review minors. No overlap came up at `sync-main.sh` (the branch already held `origin/main`) or `overlap.sh`.

## Log

- 2026-12-17 — implemented: plan tasks 1-6, build green · cost: codeo 1.3.0 · 85m · sonnet-5-5 983k in + 30.5M cached / 149k out · time: model 81m19s · tools 3m55s · network 0m03s · engineer 0m00s · idle 0m00s · wall 85m17s · on linux-x86_64
