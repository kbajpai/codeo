# Issue #566 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/566 |
| Branch | `feat/566-enforce-local-codeo-gate-results` |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Initialized on `feat/566-enforce-local-codeo-gate-results`, cut from `main` at
`0bf4a838560d291c63e1e223b77d25bbaa42e555`. Nothing is open; next is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-23 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/566 — Enforce local `codeo gate` results with a `codeo/gate` commit status and a required status check ruleset |
| State | open · labels `enhancement`, `priority: high` |
| Branch | `feat/566-enforce-local-codeo-gate-results` off `main` at `0bf4a838560d291c63e1e223b77d25bbaa42e555` |
| Board | Ready → In progress |

**Problem.** Under `gate.mode: "local"`, nothing on GitHub's side stops a pull request from being
merged before, during or after a failed `codeo gate` run. `codeo gate` only comments and toggles the
`ready-to-merge` label. `scripts/gate.sh` should post a `codeo/gate` commit status on the exact head
SHA, and a ruleset with no bypass should require it on `main`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] On a PR whose head SHA has not passed `codeo gate` (unchecked, `pending`, `failure`, or newly pushed after a previous pass), GitHub blocks merging when the `codeo/gate` ruleset is active; adding `ready-to-merge` or any other label does not allow merging.
- [ ] `codeo gate run` / `next` / `watch` posts `pending` on start, `failure` on gate failure, and `success` only after all gates and the final head/`origin/main` re-check pass, immediately before merging.
- [ ] `codeo gate run --dry-run` makes no GitHub status writes.
- [ ] `tools/rulesets.sh check` / `apply` supports and validates the `codeo/gate` required status check ruleset on `kbajpai/codeo`.
- [ ] The docs say how to switch the ruleset when the repo moves between `gate.mode: "local"` and `"github"`.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

**Out of scope.** A dedicated GitHub App; enforcing rulesets on private GitHub Free repositories;
activating the live ruleset on `kbajpai/codeo` (`bash tools/rulesets.sh apply` is an explicit
post-merge step); making the GitHub Actions path post `codeo/gate`.

**Open at intake.** Left to `/codeo:plan`: whether the context is configurable (`gate.statusContext`)
or fixed; whether `codeo gate queue` posts `pending`; whether `--no-merge` posts `success`; how a
status-API failure is handled; whether `/codeo:doctor` verifies the required check under
`gate.mode: "local"`; which ruleset file carries the check.

## Log

- 2026-12-23 — initialized: branch feat/566-enforce-local-codeo-gate-results off main at 0bf4a838560d291c63e1e223b77d25bbaa42e555 · cost: codeo 1.7.0 · 1m · sonnet-5-6 64k in + 423k cached / 4k out ·  · time: model 0m24s · tools 0m00s · network 0m07s · engineer 0m00s · idle 0m00s · wall 0m31s · on linux-x86_64
