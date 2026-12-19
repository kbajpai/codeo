# Issue #495 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/495 |
| Branch | `fix/495-stop-doctor-skipping-base-branch` |
| Owner | kbajpai |
| Updated | 2026-12-19 |

## Where this stands

Branch `fix/495-stop-doctor-skipping-base-branch` cut off `main` at `cdd3cd2e030be8611b3c62b6f3461114416f935e`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-19 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/495 — Stop doctor skipping the base-branch ruleset checks when one person is local over a github default |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/495-stop-doctor-skipping-base-branch` off `main` at `cdd3cd2` |
| Board | Ready → In progress |

**Problem.** `scripts/doctor.sh` reads the *effective* gate mode (a person's own setting, else the committed `gate.mode`). When that is `local` it prints `ruleset` and the six `ruleset-*` rows as `not checked, gate.mode is local` and reads no ruleset. Since #489/#492 one person can be `local` over a repository whose committed default is `github`: the rulesets still protect everyone else, but that person's doctor stops looking at them. `docs/gate.md` and `docs/configuration.md` over-reach the same way, saying an effective `local` mode means nothing server-side protects the base branch.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With the committed `gate.mode` `github` and a user layer of `local`, `doctor` judges the base-branch ruleset rows (or marks them informational with a reason that names the committed mode), and a missing or weakened base-branch ruleset is reported.
- [ ] With the committed `gate.mode` `local`, the six `ruleset-*` rows are unchanged (`not checked`).
- [ ] With an unusable user file, the ruleset rows still follow the committed mode.
- [ ] `docs/gate.md` and `docs/configuration.md` no longer say that an effective `local` mode means nothing server-side protects the base branch.
- [ ] Each case above has a test in the doctor test files.
- [ ] `bash tests/run.sh` shows no new failure beyond the known container-only `review.test.sh` case.

**Out of scope.** The `ruleset-claims` check under `local` (#491), and the `plugin-pin` gap in it; moving this repository's committed `gate.mode` to `github`; any change to how the gate itself merges in either mode; the behaviour defects (#493) and wording leftovers (#494) from the same dossier.

**Open at intake.** None left unresolved by the issue. It asks that this be planned together with, or sequenced after, #491, so the two do not edit the same branch of `doctor.sh` independently.

## Log

- 2026-12-19 — initialized: branch fix/495-stop-doctor-skipping-base-branch off main at cdd3cd2e030be8611b3c62b6f3461114416f935e · cost: codeo 1.4.0 · 1m · sonnet-5-5 59k in + 414k cached / 4k out · time: model 0m22s · tools 0m00s · network 0m22s · engineer 0m00s · idle 0m00s · wall 0m44s · on linux-x86_64
