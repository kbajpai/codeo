# Issue #489 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/489 |
| Branch | `feat/489-support-reversible-per-user-switch` |
| Owner | kbajpai |
| Updated | 2026-12-19 |

## Where this stands

Branch `feat/489-support-reversible-per-user-switch` cut off `main` at `03884071aa6407e1eec1001e3cdcd2ad646c3c7a`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-19 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/489 — Support a reversible, per-user switch between GitHub CI and local (+ macOS) testing |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/489-support-reversible-per-user-switch` off `main` at `0388407` |
| Board | Ready → In progress |

**Problem.** `gate.mode` (and `gate.macMode`, `gate.prReview`, `gate.queueLabel`) live only in the committed `.codeo/config.json`; only `gate.macHost` has an environment override. Switching to `local` therefore changes the setting for every user of the repository, and `docs/gate.md` expects the user to disable GitHub workflows globally. Two engineers cannot work at once with one on GitHub CI and the other on local + macOS testing. The issue asks for a non-destructive, reversible, per-user switch that `codeo gate` and `/codeo:doctor` both honour, with repo-wide `gate.*` defaults kept as the fallback.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A user can switch from GitHub CI to local (+ macOS) testing and switch back to GitHub CI without removing or modifying `.github/workflows/` or committed shared configuration.
- [ ] Two users on the same repository can simultaneously use different modes (one in GitHub CI mode, one in local + macOS mode) without config conflicts or broken `/codeo:doctor` / `codeo gate` behavior.
- [ ] `codeo gate settings`, `codeo gate status`, `codeo gate run|next|watch`, and `/codeo:doctor` all reflect the active user's selected mode and macOS settings.
- [ ] Existing repo-level `gate.*` settings in `.codeo/config.json` remain backward-compatible as defaults.
- [ ] Documentation (`docs/gate.md`, `docs/configuration.md`, and doctor/troubleshooting docs) covers switching modes, switching back, and concurrent multi-user operation.
- [ ] Automated tests cover per-user switching, switching back, concurrent coexistence, and backward compatibility.

**Out of scope.** Removing `.github/workflows/ci.yml` or `.github/workflows/qc-verdict.yml`; redesigning the underlying `codeo gate` trial-merge or `scripts/gate-mac.sh` runner mechanics.

**Open at intake.** The issue leaves the mechanism to `/codeo:plan`: where the per-user setting lives (environment, a git-ignored file, or git config), how `/codeo:doctor` decides which ruleset checks apply to a user, and how a local-mode and a GitHub-CI-mode user coexist on one pull request.

## Log

- 2026-12-19 — initialized: branch feat/489-support-reversible-per-user-switch off main at 03884071aa6407e1eec1001e3cdcd2ad646c3c7a · cost: codeo 1.4.0 · 0m · sonnet-5-5 22k in + 668k cached / 3k out · time: model 0m14s · tools 0m01s · network 0m07s · engineer 0m00s · idle 0m00s · wall 0m22s · on linux-x86_64
