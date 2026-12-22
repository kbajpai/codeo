# Issue #554 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/554 |
| Branch | `fix/554-skip-host-only-gate-probes` |
| Owner | kbajpai |
| Updated | 2026-12-22 |

## Where this stands

Branch `fix/554-skip-host-only-gate-probes` off `main` at `7ec2cf5`. Next: `/codeo:plan`.

## Questions

None.

## Notes

- 2026-12-22 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/554 — Skip the host-only gate probes in /codeo:doctor when it runs inside a container |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/554-skip-host-only-gate-probes` off `main` at `7ec2cf5` |
| Board | Ready → In progress |

**Problem.** With `gate.mode: "local"`, `gate.macMode: "required"` and a `gate.macHost` committed,
`/codeo:doctor` fails the `gate` row inside every dev container and sandbox, because it runs `ssh`
to the Mac, which containers cannot reach and hold no keys for. `codeo gate` runs on the Linux host.
Inside a container the config should still be validated, the host-only runtime probes skipped, and
the row reported `unverified`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Inside a container (`CODEO_DOCKERENV` or `CODEO_CONTAINERENV` present) with `gate.mode: "local"`, `gate.macMode: "required"` and an unreachable `gate.macHost`, `scripts/doctor.sh` never invokes `ssh`, reports the `gate` row as plain-text `ok` / markdown `⚠️` saying the host-only check was skipped inside a container, and exits 0 when every other check passes.
- [ ] Inside a container with an invalid `gate.mode`, an invalid `gate.*` setting or an unusable user `gate.json`, `scripts/doctor.sh` still reports `fail gate` (`❌`).
- [ ] On the host (no container marker), `scripts/doctor.sh` still runs the full `gate` check including the `ssh` probe, and fails the row when `gate.macMode` is `required` and `<macHost>` does not answer.
- [ ] The docs and the `doctor.sh` header comment listed above describe the container-versus-host behaviour of the `gate` row.
- [ ] Tests in `tests/doctor*.test.sh` cover valid and invalid `gate` configs inside a container and the unchanged host behaviour, and `bash tests/run.sh` and `bash tools/shellcheck.sh` pass.

**Out of scope.** Mounting `~/.ssh` or `known_hosts` into dev containers; running `codeo gate` from
inside a dev container; changing the runtime behaviour of `scripts/gate.sh` on the host.

**Open at intake.** `/codeo:plan` decides whether the `flock`, `setsid --wait`, `tar` and
`shellcheck` pin probes are skipped inside a container too.

## Log
- 2026-12-22 — initialized: branch fix/554-skip-host-only-gate-probes off main at 7ec2cf5 · cost: codeo 1.6.0 · 0m · sonnet-5-6 57k in + 330k cached / 3k out · time: model 0m21s · tools 0m00s · network 0m02s · engineer 0m00s · idle 0m00s · wall 0m23s · on macos-arm64
