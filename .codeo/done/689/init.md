# Issue #689 — init

| | |
|---|---|
| Issue | [#689](https://github.com/kbajpai/codeo/issues/689) — gate: post codeo/gate as a GitHub App so gate.appId can be pinned |
| Step | init |
| Branch | `feat/689-gate-post-codeo-gate-github` |
| Owner | `kbajpai` |
| Base | `main` at `2c10db40847f291b3805015726f404b1dc6e9d0d` |
| Started | 2026-12-27 |
| Board | In progress |

## Where this stands

Initialized on branch `feat/689-gate-post-codeo-gate-github` off `main` at `2c10db40847f291b3805015726f404b1dc6e9d0d`.

## Questions

None.

## Notes

- 2026-12-27 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** `gate.appId` pins the `codeo/gate` required check to a GitHub App: `scripts/rulesets.sh` and `tools/rulesets.sh` write it into the ruleset, and `/codeo:doctor` verifies it. But `scripts/gate.sh` and `scripts/release.sh` post the status with the operator's own `gh` login, and nothing in codeo can post it as an App. Setting `gate.appId` would therefore leave the required check unsatisfiable and block merges.
- **Acceptance Criteria:**
  - [ ] With `gate.appId` set and a valid key, every `codeo/gate` status from `codeo gate` and `codeo release` is posted with the App's token, and no other call uses it.
  - [ ] A run longer than the token's lifetime still posts its final status.
  - [ ] With `gate.appId` unset, no key is read and statuses are posted as before.
  - [ ] Each unusable-token case stops before any suite or merge, names the cause and posts nothing with the operator's login.
  - [ ] A key file with group or other permissions is refused.
  - [ ] Host, container, Linux SSH and Mac SSH suites receive no key, key location or token.
  - [ ] `codeo gate` and `/codeo:doctor` warn for `gate.appId` with a local host-runner suite, and not without one.
  - [ ] `docs/gate.md` and `docs/configuration.md` cover the items above.
  - [ ] Tests cover these cases.
- **Out of Scope:** - Running host suites as a separate OS user. - Running `codeo release` with the pin from a machine other than the gatekeeper. - A setting that only silences the doctor warning.
- **Unresolved Questions:** None.
- **Branch:** `feat/689-gate-post-codeo-gate-github` off `origin/main` (`2c10db40847f291b3805015726f404b1dc6e9d0d`).
- **Adopted Intake Dossier:** `.codeo/689/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-27 — initialized: branch feat/689-gate-post-codeo-gate-github off main at 2c10db40847f291b3805015726f404b1dc6e9d0d · cost: unavailable · time: unavailable
