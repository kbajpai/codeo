# Issue #705 — init

| | |
|---|---|
| Issue | [#705](https://github.com/kbajpai/codeo/issues/705) — fix(gate): the Mac worker discards standard error after the first suite |
| Branch | `fix/705-fix-gate-mac-worker-discards` |
| Owner | kbajpai |
| Updated | 2026-12-29 |

## Where this stands

Branch `fix/705-fix-gate-mac-worker-discards` cut from `origin/main` at `91099943`. `/codeo:plan` is next.

## Questions

None.

## Notes

- 2026-12-29 — approved in advance by the user's `/goal` request to pick up every open issue (except #339) in dependency order.
- Adopted intake dossier `.codeo/intake/705/issue.md` into `.codeo/705/issue.md`.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/705 — fix(gate): the Mac worker discards standard error after the first suite |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/705-fix-gate-mac-worker-discards` off `main` at `91099943` |
| Board | Ready → In progress |

**Problem.** `scripts/gate-mac.sh` closes the suite lock FD 8 with `exec 8>&- 2> /dev/null || true`. Because bare `exec` applies redirections to the shell permanently, `2> /dev/null` discards standard error for the remainder of the script, dropping both `gate-mac: suite <name> FAIL (exit <rc>)` and stderr of all subsequent Mac suites.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With two Mac suites where the first passes and the second writes to standard error and fails, the output holds the second suite's text and its `gate-mac: suite <name> FAIL` line.
- [ ] With one failing Mac suite, the `gate-mac: suite <name> FAIL` line is written.
- [ ] A test in `tests/gate-mac.test.sh` covers this and fails on today's script.
- [ ] Exit codes are unchanged.

**Out of scope.** `scripts/gate-linux.sh`; the mapping of suite exit codes.

**Open at intake.** Nothing.

## Log

- 2026-12-29 — initialized: branch fix/705-fix-gate-mac-worker-discards off main at 91099943 · cost: unavailable · time: unavailable
