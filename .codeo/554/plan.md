# Issue #554 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/554 |
| Branch | `fix/554-skip-host-only-gate-probes` |
| Updated | 2026-12-22 |

## Where this stands

Explored `scripts/doctor.sh` (the `gate` row, lines 1017–1069), the gate cases in `tests/doctor-3.test.sh` and the five doc pages the issue lists. One question is open: Q1, the probe scope the issue left to this step. The draft waits for it. No other workflow is in flight (`inflight.sh --except 554`), so there is no overlap to raise yet.

## Questions

### Q1 — Inside a container, does the `gate` row skip every host probe, or only the `ssh` probe?

**Why it matters:** it decides what the row can say inside a container and how much of it changes. Besides `ssh`, the row checks that `flock`, `setsid`, `git`, `gh`, `jq`, `shellcheck` (and `tar` with a Mac) are on the PATH, that `setsid --wait` works, and that the installed `shellcheck` matches the `tools/shellcheck.sh` pin. All of these describe the machine that runs `codeo gate`, which is the Linux host, never the container. The issue leaves this to the plan.

**Options:**
- *Skip every host probe* (recommended): inside a container the row runs only the config validation (`gate.sh config get mode`, the mode value, `gate.sh settings`), which still fails (`❌`) on an invalid mode, an invalid setting or an unusable user file. Otherwise it is always `unverified` (⚠️, plain `ok`), whatever `gate.macMode` is, with one fixed message along the lines of `local; settings valid; host probes skipped inside a container (codeo gate runs on the host: run doctor there)`. A container image whose `shellcheck` differs from the pin, or that lacks `flock`, no longer fails a row about a gatekeeper that does not run there; a pinned-`shellcheck` mismatch in the image stays visible through `bash tools/shellcheck.sh` and the `tools` row. One branch in the code, one message in the docs.
- *Skip only `ssh`:* the tool, `setsid --wait` and pin probes still run and still fail the row inside a container. The row is `unverified` only when `gate.macMode` is not `off` (the skipped `ssh`), and a plain `ok` with `no Mac` when it is `off`. This keeps a signal about the container's own tools, but that signal says nothing about the host, and a container without `flock` or with another `shellcheck` goes on showing a false `❌`: the same defect as the one this issue reports, for a different probe.
- *Skip `ssh` and the pin, keep the PATH probes:* a middle form; I see no reason for it, since the PATH probes are as host-only as the rest.

**Answer:**

## Notes

Decisions this step made itself, to be confirmed with the draft:

- **What counts as "inside a container".** `CODEO_DOCKERENV` (default `/.dockerenv`) or `CODEO_CONTAINERENV` (default `/run/.containerenv`) exists, as the issue's first criterion says. The sandbox marker does not exempt a sandbox: the issue names "every dev container and sandbox", and `codeo gate` does not run in a sandbox either.
- **Tests.** The suite itself runs inside a dev container (`/.dockerenv` exists here), so today's gate cases in `tests/doctor-3.test.sh` would all take the new container branch. The plan points both markers at absent paths for the existing host cases (in `gate_run` and the gate cases that call `run` directly) and adds container cases with a marker present and an `ssh` stub that logs: the log must stay empty.
- **Shape.** One implementation plan under `docs/plans/`, one pull request, no reference doc: no architectural choice is being made.
- **Docs the change moves.** `docs/gate.md`, `docs/troubleshooting.md` (**gate.**), `docs/setting-up.md`, `docs/skills.md`, `docs/configuration.md` (`gate.mode`), the `scripts/doctor.sh` header comment, and a `CHANGELOG.md` entry if the project's convention asks for one on a fix.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-22 — Q1 raised · cost: codeo 1.6.0 · 1m · fable-5-2 86k in + 491k cached / 4k out · time: model 1m01s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m05s · on macos-arm64
