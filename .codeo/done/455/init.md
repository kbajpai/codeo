# Issue #455 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/455 |
| Branch | `feat/455-add-cross-cutting-agy-pr` |
| Owner | kbajpai |
| Updated | 2026-12-16 |

## Where this stands

Branch `feat/455-add-cross-cutting-agy-pr` cut off `main` at `f9532ee2e10b34de6b7c319687da61f07f1d9b47`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-16 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/455 — Add cross-cutting agy PR-diff review point (pr) to scripts/review.sh |
| State | open · labels `enhancement`, `priority: high` |
| Branch | `feat/455-add-cross-cutting-agy-pr` off `main` at `f9532ee` |
| Board | Ready → In progress |

**Problem.** Copilot PR review is an extra paid subscription whose auto-review fires on every push; its value is a wider lens than `/codeo:qc` (the full `base...HEAD` diff checked against callers outside the plan), not a different capability. The issue adds a `pr` review point to `scripts/review.sh` (`manifest pr` and `run pr`) that stages the branch diff (`git diff <base>...HEAD`, size-guarded, with diffstat when large) and the `--name-status` list through the existing input guard, always includes `repoContext` (committed tree and `repo-files.txt` in scratch), and uses a dedicated prompt for cross-cutting risks: stale external callers/hooks/doctor remedies/docs, macOS/BSD portability, security and verification invariants, and test fixture env isolation. It returns the same structured findings JSON, logs usage via `lib/agy-runs.sh`, keeps `--mode plan`, `--disable-slash-commands`, credential stripping and timeouts, and is documented in `docs/review-engine.md` and the help text. It runs once, on demand.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `bash scripts/review.sh manifest pr` stages the PR diff, file status list, and committed repo copy (`repo-files.txt`), enforces the input guard, cleans up scratch, and exits 0 without invoking `agy`.
- [ ] `bash scripts/review.sh run pr` runs `agy` with the cross-cutting PR review prompt, returns structured findings JSON on stdout, logs token/duration usage via `lib/agy-runs.sh`, and cleans up scratch.
- [ ] `scripts/review.sh` usage/help text and `docs/review-engine.md` document the `pr` point accurately.
- [ ] Tests cover `manifest pr`, `run pr` (with stubbed `agy`), input-guard refusal, empty-diff handling, and `repoContext` inclusion, and `bash tests/run.sh` + `tools/shellcheck.sh` pass.

**Out of scope.** Running `review.sh run pr` automatically on every push (it is one-shot / on-demand, or invoked once by the merge-queue gatekeeper); changing GitHub Copilot repository settings; private-repo authentication (#456) and the local merge-queue orchestrator (#457).

**Open at intake.** None stated in the issue. #457's optional `gate.prReview` calls `review.sh run pr`, so it depends on this issue.

**Footprint note (for `/codeo:plan`).** #456 and #457 are in flight (both at init, no footprint yet). #457 invokes `review.sh run pr` and may touch `scripts/review.sh` consumers and `scripts/doctor.sh`; `/codeo:plan` raises any overlap through `overlap.sh`.

## Log

- 2026-12-16 — initialized: branch feat/455-add-cross-cutting-agy-pr off main at f9532ee · cost: codeo 1.2.0 · 0m · sonnet-5-5 23k in + 266k cached / 836 out  · time: model 0m08s · tools 0m00s · network 0m08s · engineer 0m00s · idle 0m00s · wall 0m16s · on linux-x86_64
