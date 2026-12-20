# Issue #342 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/342 |
| Branch | `feat/342-run-agy-throwaway-second-os` |
| Owner | kbajpai |
| Updated | 2026-12-19 |

## Where this stands

Branch `feat/342-run-agy-throwaway-second-os` cut off `main` at `545109a2f5f17a669183470104032e1a54bbec7a`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-19 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/342 — Run agy as a throwaway second OS user so it can read the live checkout and write only to a scratch directory |
| State | open · labels `enhancement`, `priority: medium`, `agy` |
| Branch | `feat/342-run-agy-throwaway-second-os` off `main` at `545109a` |
| Board | Ready → In progress |

**Problem.** #325 showed that running agy as a second OS user is a kernel-enforced read-only boundary for agy 1.5.27 in the dev container: writes into the checkout, the home directory and outside the tree were denied, the scratch directory was writable, and a restricted secret file was unreadable, in both profiles (checkout readable to that user, profile a, or unreadable, profile b). Nothing in codeo builds this yet, so agy still runs as the engineer's own user on copies only. Build it: codeo runs agy as a throwaway OS user, created for one run and removed afterwards, that can read the checkout (or not, by profile) and write only to a scratch directory. The #326 roles (context map, blind spec tests, release-note drafts) need agy to read the live checkout without changing it.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A canary run against the built mechanism shows, in both profiles, that agy running as the second user cannot write into the checkout, the home directory or anywhere outside the scratch directory, and cannot read a secret file with restrictive permissions.
- [ ] The scratch directory is writable by the second user, and a file agy writes there is readable by the invoking user.
- [ ] After a run that succeeds, fails or is interrupted, no token copy, second user, its home directory or agy state remains.
- [ ] When the boundary cannot be set up (no passwordless `sudo`, the user not created, or a checkout write not refused), agy runs copy-only and the skill output says which check failed.
- [ ] `docs/review-engine.md` Limits describes the boundary as built, says the network is not restricted, and lists hosted web sessions, macOS and `--network none` as untested.

**Out of scope.** The #326 roles themselves; switching the existing agy reviews (`/codeo:qc`, `/codeo:plan`, `/codeo:issue`, `/codeo:triage`) from copies to the live checkout; running whole skills on agy; restricting network egress; a dedicated, persistent second user; a container-based mechanism (ranked second in #325's findings).

**Open at intake.** The issue leaves nothing open. Reference material: #325's findings note `docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md` (Canary results, Costs, Recommendation), #326, and `docs/review-engine.md` (Limits, Deferred work).

## Log

- 2026-12-19 — initialized: branch feat/342-run-agy-throwaway-second-os off main at 545109a2f5f17a669183470104032e1a54bbec7a · cost: codeo 1.4.0 · 0m · sonnet-5-5 27k in + 997k cached / 3k out · time: model 0m21s · tools 0m01s · network 0m07s · engineer 0m00s · idle 0m00s · wall 0m29s · on linux-x86_64
