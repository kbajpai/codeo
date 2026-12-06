# Issue #290 — issue

Filed from `/codeo:triage` 2026-12-06 (consolidated from several questions; the engineer chose "go with your picks & file them"), no question pass beyond that. Body:

### Description

Close the authorization and audit gaps that the multi-engineer work (#194, #199) recorded and left open, and remove the legacy fallbacks it promised to remove after v1.1.0.

### Motivation / Context

#194's QC and implement notes, and #199's QC and implement notes, list findings marked "recorded for `/codeo:triage`" or "promised under Notes", plus three audit findings (C9, C10, C14) whose filing task was refused by the role check in that checkout. None has an issue. Release #286 waits on #194 and is now unblocked, and the legacy fallbacks are "after v1.1.0", so this is the follow-up.

### Key Requirements

**From #194**
- Hosted `lease release`, `take` and `steal` do not trust `CODEO_GITHUB_LOGIN` without `verify` (only `release-all` and `wait` are gated today).
- Pool `codeo rm`/`shell`/`done` on a macOS host whose `gh` token is in a locked keychain no longer refuses with the misleading `cannot tell who you are: sign in with gh auth login`.
- Doctor's board row does not fail a project whose non-gate synced project lacks a Status option, since `board.sh set` skips it.
- `ruleset-claims` honours `exclude`, wildcard includes and `required_signatures`; `codeowners_covers` models last-match-wins and an ownerless line.
- After v1.1.0, remove the legacy fallbacks: the OS-user label fallback (`owner_is_mine`, which lets engineers sharing one OS user act on each other's older containers), the no-owner pass in `lock.sh verify`, an unlabelled container or volume, a lease `by:` email match, a draft name with no dot.
- Triage the findings #194's Notes (c) deferred from child dossiers: #196 F22, F25, F27, F28, F31, F33, F35, F37, F38; #198 F2–F6; #199 F4, F8–F13, C9, C10, C14; #197 F2.

**From #199**
- C9: pin and verify downloads and base images. C10: document the role-guard overrides `CLAUDE_CODE_REMOTE`, `CODEO_DOCKERENV` and `CODEO_CONTAINERENV` as trust boundaries. C14: make the hooks that fail open say so in their output.
- A VS Code container with no owner label cannot be removed by anyone's `codeo rm` (suggested: `--label=codeo.owner=${localEnv:USER}` in `runArgs`) (F17).
- Credentials in `CODEO_REPO_URL` (`https://user:TOKEN@github.com/o/n.git`) never reach the `codeo.repo` label or messages; equivalent spellings of one repository give one label (F9/F21).
- The sandbox origin check runs before `sbx create` (F8/F24); `codeo rm --force` passes `volume_gate` before removing a volume (F25/F30); `owner_slug` runs `tr` under `LC_ALL=C` in all three copies (F23).
- Misleading messages and docs: F28 (the foreign-volume refusal invites deleting someone else's data), F29, F31–F34, F10, F11, F22, F27, F4 (decide: document the limit or fix).

### Acceptance Criteria

- [ ] Each requirement above is either implemented with a test, or closed in this issue's plan with a reason recorded.
- [ ] A hosted `lease take` or `steal` with an unverified login is refused.
- [ ] A `CODEO_REPO_URL` carrying credentials produces no label or message containing them.
- [ ] After the legacy fallbacks are removed, an unlabelled container or volume is refused or reported, and the docs say so.
- [ ] #194's deferred child findings each have a recorded decision.
- [ ] The suite passes.

### Out of Scope

Making `CODEO_OWNER` an authentication mechanism; owners of two logins with the same 24-character slug sharing credential volumes; sandboxes carrying an owner. All three are recorded as known limits in #194 and #199.

### Reference

Surfaced by `/codeo:triage` 2026-12-06 Q2, Q6, Q7. Sources: `origin/main:.codeo/done/194/{qc,implement}.md` (G1–G6, Notes (a)–(c)) and `.codeo/done/199/{qc,implement}.md` (F4, F8–F11, F15, F17, F21–F34, C9, C10, C14). This is large; `/codeo:plan` may split it into rounds.

## Outcome

Filed as #290, board Backlog.
