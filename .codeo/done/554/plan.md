# Issue #554 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/554 |
| Branch | `fix/554-skip-host-only-gate-probes` |
| Updated | 2026-12-22 |

## Where this stands

Plan approved and written at `docs/plans/2026-12-22-doctor-skip-host-only-gate-probes-554.md`, unstaged for the engineer to commit. Q1 answered. Footprint clean. Next: `/codeo:implement`.

## Questions

### Q1 — Inside a container, does the `gate` row skip every host probe, or only the `ssh` probe?

**Why it matters:** it decides what the row can say inside a container and how much of it changes. Besides `ssh`, the row checks that `flock`, `setsid`, `git`, `gh`, `jq`, `shellcheck` (and `tar` with a Mac) are on the PATH, that `setsid --wait` works, and that the installed `shellcheck` matches the `tools/shellcheck.sh` pin. All of these describe the machine that runs `codeo gate`, which is the Linux host, never the container. The issue leaves this to the plan.

**Options:**
- *Skip every host probe* (recommended): inside a container the row runs only the config validation (`gate.sh config get mode`, the mode value, `gate.sh settings`), which still fails (`❌`) on an invalid mode, an invalid setting or an unusable user file. Otherwise it is always `unverified` (⚠️, plain `ok`), whatever `gate.macMode` is, with one fixed message along the lines of `local; settings valid; host probes skipped inside a container (codeo gate runs on the host: run doctor there)`. A container image whose `shellcheck` differs from the pin, or that lacks `flock`, no longer fails a row about a gatekeeper that does not run there; a pinned-`shellcheck` mismatch in the image stays visible through `bash tools/shellcheck.sh` and the `tools` row. One branch in the code, one message in the docs.
- *Skip only `ssh`:* the tool, `setsid --wait` and pin probes still run and still fail the row inside a container. The row is `unverified` only when `gate.macMode` is not `off` (the skipped `ssh`), and a plain `ok` with `no Mac` when it is `off`. This keeps a signal about the container's own tools, but that signal says nothing about the host, and a container without `flock` or with another `shellcheck` goes on showing a false `❌`: the same defect as the one this issue reports, for a different probe.
- *Skip `ssh` and the pin, keep the PATH probes:* a middle form; I see no reason for it, since the PATH probes are as host-only as the rest.

**Answer:**
Skip every host probe (engineer, in the conversation, 2026-12-22). Validate the gate config and the user `gate.json`, then report `unverified` (⚠️ / plain `ok`) inside a container or sandbox with one fixed message: `codeo gate` runs on the host and the host probes were skipped.

## Notes

Decisions this step made itself, to be confirmed with the draft:

- **What counts as "inside a container".** Any of `CODEO_DOCKERENV` (default `/.dockerenv`), `CODEO_CONTAINERENV` (default `/run/.containerenv`) or `CODEO_SANDBOX_MARK` (default `${HOME}/.codeo-sandbox`) exists (engineer's tweak, 2026-12-22: the sandbox marker is added to the issue's two). A test case covers each marker.
- **Tests.** `tests/fixtures/doctor-lib.sh` already points all three markers at absent paths by default (engineer, 2026-12-22), so the existing host gate cases stay isolated and need no change. New cases set one marker to an existing file and use the logging `ssh` stub: its log must stay empty.
- **Shape.** One implementation plan under `docs/plans/`, one pull request, no reference doc: no architectural choice is being made.
- **Docs the change moves.** `docs/gate.md`, `docs/troubleshooting.md` (**gate.**), `docs/setting-up.md`, `docs/skills.md`, `docs/configuration.md` (`gate.mode`), the `scripts/doctor.sh` header comment, and and a changelog fragment `changelog.d/554.md` (`CONTRIBUTING.md` says a plan's changelog task writes the fragment, never `CHANGELOG.md`). `doctor_gate_docs_name_the_row` pins a phrase in `docs/skills.md`'s doctor section (`and \`gate\`, printed only when the effective gate mode is \`local\` (your own setting, else \`gate.mode\`)`), so that text stays as it is.

## Outcome

**Plan:** `docs/plans/2026-12-22-doctor-skip-host-only-gate-probes-554.md` (unstaged, for the engineer to commit). Shape: one implementation plan, 11 tasks, one pull request; no reference doc, since no architectural choice is being made.

**Decisions.**
- Q1 (engineer): inside a container or sandbox the `gate` row validates the settings and user `gate.json`, then is always `unverified` (⚠️ / plain `ok`) with one fixed message; every host probe is skipped (`ssh`, tool PATH checks, `setsid --wait`, `shellcheck` pin, `tar`).
- Container test: `CODEO_DOCKERENV`, `CODEO_CONTAINERENV` or `CODEO_SANDBOX_MARK` present (engineer added the sandbox marker); one test case per marker. The fixture already isolates host cases.
- Implementation: one `elif` in the row's chain after `gate.sh settings`, so invalid-config failures are untouched.

**Rejected.** Skip only `ssh` (keeps a false ❌ for a missing `flock` or other `shellcheck` in the container); skip `ssh` and the pin only; a message varying with `macMode`; editing `CHANGELOG.md` directly.

**Documentation the plan changes.** `docs/gate.md`, `docs/troubleshooting.md` (**gate.**), `docs/setting-up.md`, `docs/skills.md` (doctor section), `docs/configuration.md` (`gate.mode`), the `scripts/doctor.sh` header comment, and a new `changelog.d/554.md`. No diagram changes. No intake question was resolved here; no `/codeo:issue` was filed; the optional `engineering` skills were not used (no new component or technology choice).

### Footprint

```
files:      scripts/doctor.sh, tests/doctor-3.test.sh, docs/gate.md, docs/troubleshooting.md, docs/setting-up.md, docs/skills.md, docs/configuration.md, changelog.d/**, docs/plans/2026-12-22-doctor-skip-host-only-gate-probes-554.md
wiki:       none
exclusive:  none
sequenced:  none
```


## Log

- 2026-12-22 — Q1 raised · cost: codeo 1.6.0 · 1m · fable-5-2 86k in + 491k cached / 4k out · time: model 1m01s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 1m05s · on macos-arm64
- 2026-12-22 — planned: docs/plans/2026-12-22-doctor-skip-host-only-gate-probes-554.md · cost: codeo 1.6.0 · 6m · fable-5-2 95k in + 709k cached / 7k out · sonnet-5-5 120k in + 905k cached / 16k out · time: model 2m51s · tools 0m06s · network 0m15s · engineer 3m01s · idle 0m00s · wall 6m13s · on macos-arm64
