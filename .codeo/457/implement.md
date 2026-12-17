# Issue #457 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/457 |
| Branch | `feat/457-add-codeo-gate-local-serialized` |
| Updated | 2026-12-17 |

## Where this stands

Round 1 is complete: all ten tasks of the plan are built, reviewed and committed, the build passes, and the work is ready for `/codeo:qc`.

## Questions

None.

## Notes

- Deferred minors and the pre-existing flake are listed in the Outcome below, for `/codeo:qc` and `/codeo:triage`.
- A pre-existing flake not caused by this branch: `tests/doctor.test.sh` writes the shared `GIT_CONFIG_GLOBAL` when the environment sets it (since commit `254a5935`). Needs a separate issue; file it with `/codeo:issue`.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-17-codeo-gate-local-merge-queue-457.md` |
| Tasks | 10 of 10 complete; each reviewed (spec and quality), 5 had one fix round (tasks 2, 3, 4, 6, 7); one final whole-branch review and one fix wave, re-reviewed clean |
| Build | the `shell` suite's `build` is `true`: exit 0. Nothing else is run here (the suites are `/codeo:qc`'s). |
| Deployed revision | none (no shared environment is configured) |

**Built.** `scripts/gate.sh` (`run <PR#> [--dry-run|--no-merge]`, `next`, `watch [--interval s] [--once]`, `status`, `settings`): a flock-serialized local merge queue that vets the PR (closed, draft, wrong base, fork, author without write access: refused), builds a trusted `origin/main` worktree and a trial-merge worktree, runs `qc-verdict.sh`, `containers.sh --check`, `tools/shellcheck.sh` and `tests/run.sh`, runs `tests/mac-check.sh` on a Mac over ssh (complete git bundle plus the gatekeeper's own `scripts/gate-mac.sh` in one tar stream), optionally the agy PR review, re-fetches the base and the PR head, then merges with `gh pr merge --squash --delete-branch --match-head-commit` and posts a proof comment. Exit codes 0, 1, 2, 3, 4, 75. It never pushes to origin. `scripts/gate-mac.sh` is the stateless Mac worker. Config keys `gate.mode`, `gate.macHost`, `gate.macMode`, `gate.prReview`, `gate.queueLabel` and `CODEO_GATE_MAC_HOST`; `scripts/doctor.sh` accepts `gate.mode: local`, skips the ruleset API reads (seven `not checked` rows) and prints a conditional `gate` row. `codeo gate` in the host command (template, man page, regenerated copies, manifest and stamps).
Tests: `tests/gate.test.sh`, `tests/gate-mac.test.sh`, `tests/fixtures/gate-lib.sh`, extended `doctor`, `readme`, `codeo-help`, `manpage` and `codeo-command` tests.

**Documentation pages changed:** new `docs/gate.md`; `docs/configuration.md`, `docs/skills.md`, `docs/troubleshooting.md`, `README.md`, `.devcontainer/README.md`; `changelog.d/457.md` (new directory on this branch).

**Deviations from the plan, and why.**
- `watch` also sleeps `--interval` after exit 2, not only after 3, 4 and 75: without it a persistently refused PR is a hot loop.
- Help text and `settings` output do not start with `codeo gate: ` (the prefix applies to every other message).
- `review.sh` runs from the gatekeeper's installed plugin copy, not from the `main-<sha>` worktree: the plan's constraints say the installed copy, and a project's tree may lack `scripts/review.sh`.
- Mac infrastructure statuses are exactly ssh 255, remote 3 and timeout 124. The first build classed 127, 129, 137 and 143 as infrastructure too; review found that a PR that deletes or breaks `tests/mac-check.sh` would then never be told, so those are PR failures now.
- Under `gate.prReview: required`, every `review.sh` failure other than a validated blocking finding is infrastructure (exit 4, label kept); the first build blamed the PR for some of them.
- Added beyond the plan, from review: `setsid --wait` is a prerequisite (process-group kill on TERM); one shared comment-body helper (code fence longer than any backtick run, 60000-byte cap) used by the proof, failure and review comments, with `@`, `<` and `#N` neutralised in all text derived from PRs or the review; ssh keepalive options; doctor also checks `setsid`, `tar` and `shellcheck`.
- `tests/env-docs.test.sh` needed no `tests/env-allow.tsv` row: `CODEO_GATE_MAC_HOST` is documented. `SHA256SUMS` is not edited (the release does it).
- Overlap with #455, #456 and #463 (answered Q11-Q13, "proceed and coordinate"): the `gate*` rows sit before #463's in `docs/configuration.md`, after `review.agy.mapRepos` in `lib/config-keys.tsv`, after the `review{…}` bullet in `lib/env.sh`, and mid-list in `tests/readme.test.sh`. The host-command edits are small and contiguous. No unresolved overlap.

**Not proven, for `/codeo:qc` and the first real run.** The whole suite was not run here (implement builds only). In this container `tests/doctor.test.sh` fails on the `git-identity` row (no global git `user.email`) and `tests/review.test.sh` fails on `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (an `rm` shim versus the harness's rm guard); both fail the same way at HEAD without this branch's files, and doctor passes with a scratch `GIT_CONFIG_GLOBAL`. No test runs on a real Mac: `ssh` is stubbed, so the remote command under zsh and the dropped-connection cleanup are unproven. `review.sh run pr` is #455's and does not exist yet; only a stub exercises it. `gh pr merge --delete-branch` with `--repo` should be checked on the first real run.

**Deferred minors (all can ship):** a TERM landing between starting a background `sleep` and recording its pid in `watch` is fixed but untested (non-deterministic); multi-line failure text lacks the `codeo gate: ` prefix after its first line on stderr; `docs/gate.md` calls `tar` Mac-only while doctor fails without it; `gate.sh` does not probe `tar` itself; `gh` calls in `pr_load` and `pr_trust` lack `9>&-` (short-lived); `gate.macMode: advisory` with no host is accepted; a multibyte character can be cut at the 60000-byte boundary; `status` is described as printing settings and lock holder while it also prints the queue; `watch --once` prints an extra `next exited N` line for some statuses; the doctor fix-wave cases were not seen failing first; a PR's own `mac-check` exiting 3, 124 or 255 reads as infrastructure (fails safe, but can hold the queue); head-of-line blocking is documented.

## Log

- 2026-12-17 — implemented: 10 tasks, built, final review clean after one fix wave · cost: codeo 1.2.0 · 206m · sonnet-5-5 2.5M in + 55.5M cached / 467k out · time: model 204m02s · tools 0m22s · network 0m08s · engineer 1m26s · idle 0m00s · wall 205m58s · on linux-x86_64
