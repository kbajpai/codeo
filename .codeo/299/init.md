# Issue #299 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/299 |
| Branch | `fix/299-codeo-serve-authorize-refuses-pool` |
| Owner | kbajpai |
| Updated | 2026-12-07 |

## Where this stands

Branch `fix/299-codeo-serve-authorize-refuses-pool` cut off `main` at `c075be9`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/299 — `codeo serve authorize` refuses a pool host with no recorded login, which the README describes as enrollable |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/299-codeo-serve-authorize-refuses-pool` off `main` at `c075be9` |
| Board | Ready → In progress |

**Problem.** `codeo serve authorize` exits 1 with `serve: no login recorded: run codeo serve install` on a host with no login in `serve.conf` (`request_login`, `.devcontainer/codeo-serve.sh:631`, asserted at `tests/serve.test.sh:1003`). `.devcontainer/README.md:488-490` describes enrolling a pool host with no service of its own and says it should not also run `install`. The refusal sends the reader to the step the README says to avoid. Code, README, man page and test must agree afterwards.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A reader following `.devcontainer/README.md` to enrol a pool host reaches a working host, or the README states the login prerequisite before the step that needs it.
- [ ] The behaviour of `authorize` on a host with no recorded login is covered by a test that matches the documented behaviour.
- [ ] The README, the man page and the `authorize` help say the same thing.

**Out of scope.** Redesigning how pool hosts are enrolled beyond this one case. The other `authorize` and pool fixes already in #291.

**Open at intake.** Which outcome is right: `authorize` accepts a host with no recorded login, or the README says a login must be recorded first. Not decided here; `/codeo:plan` decides. If it accepts, it must still say whose containers the host serves.

**Adopted.** `.codeo/299/issue.md`, from `codeo/intake`.

## Log

- 2026-12-07 — initialized: branch fix/299-codeo-serve-authorize-refuses-pool off main at c075be9 · cost: codeo 1.1.0 · 185m · sonnet-5-5 227k in + 5.8M cached / 29k out
