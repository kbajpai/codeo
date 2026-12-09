# Issue #290 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/290 |
| Branch | `fix/290-close-authorization-audit-gaps-left` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Branch `fix/290-close-authorization-audit-gaps-left` cut off `main` at `f95d3213ce1a2b31ca32afcd2438b5202e2e1b51`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-08 — approved in advance by the command that started this run
- 2026-12-08 — `init` read the leases: #302 holds `skill:issue`. Information only.
- 2026-12-08 — acceptance criteria and requirements are taken from the live issue body, not from the intake copy `issue.md`.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/290 — Close the authorization and audit gaps left by the multi-engineer work (#194, #199) |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/290-close-authorization-audit-gaps-left` off `main` at `f95d321` |
| Board | Ready → In progress |

**Problem.** The multi-engineer work (#194, #199) recorded findings it left open ("recorded for `/codeo:triage`", "promised under Notes", and audit findings C9, C10, C14) and promised to remove legacy fallbacks after v1.1.0. None has an issue. This closes them: hosted `lease release`/`take`/`steal` trusting `CODEO_GITHUB_LOGIN` without `verify`; pool `codeo rm`/`shell`/`done` misreporting a locked macOS keychain; doctor's board row and `ruleset-claims`/`codeowners_covers` gaps; the legacy owner/label fallbacks; credentials leaking from `CODEO_REPO_URL` into labels and messages; the sandbox origin check order, `rm --force` volume gate, `owner_slug` locale; and misleading messages and docs (F4, F10, F11, F22, F27–F34). #194's deferred child findings each need a recorded decision. The issue says it is large and `/codeo:plan` may split it into rounds.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Each requirement above is either implemented with a test, or closed in this issue's plan with a reason recorded.
- [ ] A hosted `lease take` or `steal` with an unverified login is refused.
- [ ] A `CODEO_REPO_URL` carrying credentials produces no label or message containing them.
- [ ] After the legacy fallbacks are removed, an unlabelled container or volume is refused or reported, and the docs say so.
- [ ] #194's deferred child findings each have a recorded decision.
- [ ] The suite passes.

**Out of scope.** Making `CODEO_OWNER` an authentication mechanism; owners of two logins with the same 24-character slug sharing credential volumes; sandboxes carrying an owner. All three are recorded as known limits in #194 and #199.

**Open at intake.** None.

## Log

- 2026-12-08 — initialized: branch fix/290-close-authorization-audit-gaps-left off main at f95d3213ce1a2b31ca32afcd2438b5202e2e1b51 · cost: unavailable
