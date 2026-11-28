# Issue #223 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/223 |
| Branch | `feat/223-record-host-container-runs-show` |
| Owner | kbajpai |
| Updated | 2026-11-28 |

## Where this stands

Branch `feat/223-record-host-container-runs-show` cut off `main` at `497f9ae8da549e4002bcdf88f208a29caba83346`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/223 — Record the host a container runs on and show it with /codeo:meta |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/223-record-host-container-runs-show` off `main` at `497f9ae` |
| Board | Ready → In progress |

**Problem.** A codeo container cannot tell which machine or network it runs on: `hostname` prints the container's own name and the kernel is the Docker VM's, and neither launch path (the `codeo` host command, the VS Code dev container) passes host details in. Each container should record the host's facts once, at creation, and a new read-only skill, `/codeo:meta`, should display them with a note that the record is a snapshot and some facts may be stale.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A container started by the `codeo` host command has the record, and `/codeo:meta` prints each captured fact and the capture time.
- [ ] A container started by the VS Code dev container and an sbx sandbox do the same, or `/codeo:meta` says which facts are unknown there and why.
- [ ] The output states that the record is a snapshot from creation and names the facts most likely to be stale.
- [ ] The public IP address does not appear in the record.
- [ ] `/codeo:meta` works in `home` with no issue and no lock.
- [ ] Tests cover the capture and the display, including a fact the host cannot supply.

**Out of scope.** Refreshing or live-querying the host; using the record in the live-session signal, dossier log lines, session titles or `/codeo:doctor`; public IP or location lookup; container ownership and naming (#199).

**Open at intake.** None. The one unknown, whether each launch path can supply every fact, is a design question for `/codeo:plan`; the second acceptance criterion covers it.

## Log

- 2026-11-28 — initialized: branch feat/223-record-host-container-runs-show off main at 497f9ae8da549e4002bcdf88f208a29caba83346 · cost: unavailable
