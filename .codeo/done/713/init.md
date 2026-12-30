# Issue #713 — init

| | |
|---|---|
| Issue | [#713](https://github.com/kbajpai/codeo/issues/713) — fix(gate): git fails with "dubious ownership" in a container suite when the user IDs differ |
| Branch | `fix/713-fix-gate-git-fails-dubious` |
| Owner | kbajpai |
| Updated | 2026-12-29 |

## Where this stands

Branch `fix/713-fix-gate-git-fails-dubious` cut from `origin/main` at `2703e490`. `/codeo:plan` is next.

## Questions

None.

## Notes

- 2026-12-29 — approved in advance by the user's `/goal` request to pick up every open issue (except #339) in dependency order.
- Adopted intake dossier `.codeo/intake/713/issue.md` into `.codeo/713/issue.md`.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/713 — fix(gate): git fails with "dubious ownership" in a container suite when the user IDs differ |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/713-fix-gate-git-fails-dubious` off `main` at `2703e490` |
| Board | Ready → In progress |

**Problem.** A `runner: "container"` suite fails with `fatal: detected dubious ownership` from `git` whenever the container's user ID differs from the host checkout owner (both with an image running as `root` and when the gatekeeper/worker UID differs from the image user's). Both local `scripts/gate.sh` and remote Linux worker `scripts/gate-linux.sh` mount the host-owned checkout into `/workspaces/<repo>` without configuring `safe.directory`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With the image running as root, a container suite running `git status` in its checkout passes.
- [ ] With a gatekeeper user ID that differs from the image user's, the same suite passes.
- [ ] The gate leaves no checkout behind after either run.
- [ ] A test covers the differing-owner case and fails on today's scripts.
- [ ] `docs/gate.md` describes the behaviour, including any case that still does not work.

**Out of scope.** Suites that need to write files when the user IDs differ, beyond what `git` needs to run; the `host` and `macos` runners.

**Open at intake.** Whether `scripts/gate-linux.sh` is affected too (confirmed: yes, lines 496–505 have the identical `docker run` mount without `safe.directory`).

## Log

- 2026-12-29 — initialized: branch fix/713-fix-gate-git-fails-dubious off main at 2703e490 · cost: unavailable · time: unavailable
