# Issue #576 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/576 |
| Branch | `fix/576-url-credential-redaction-can-delete` |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Initialized on `fix/576-url-credential-redaction-can-delete`, cut from `main` at `70ff944f5344e5a7e5b267beaca835860dca473d`. Nothing is open; next is `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-23 — started unattended overnight per engineer's `/goal` instruction to finish all Ready issues.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/576 — URL credential redaction can delete text across spaces |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/576-url-credential-redaction-can-delete` off `main` at `70ff944f5344e5a7e5b267beaca835860dca473d` |
| Board | Ready → In progress |

**Problem.** The URL credential redaction pattern `s#://[^/]*@#://#g` crosses whitespace, so a URL without a trailing `/` followed by `@` on the same line (such as `see https://github.com for codeo@codeo`) deletes all text between them.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] In all five files, `see https://github.com for codeo@codeo` comes through unchanged.
- [ ] In all five files, `https://user:token@host/path` still comes out as `https://host/path`.
- [ ] A test covers both cases.

**Out of scope.** A password holding an unencoded `/`, which is not removed today; such a URL is malformed.

**Open at intake.** None.

## Log

- 2026-12-23 — initialized: branch fix/576-url-credential-redaction-can-delete off main at 70ff944f5344e5a7e5b267beaca835860dca473d · cost: unavailable · time: unavailable
