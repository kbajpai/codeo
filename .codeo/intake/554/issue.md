# Issue #554 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/554 |
| Updated | 2026-12-22 |

## Where this stands

Draft ready for the review gate. The engineer's brief (written in a `role stray` checkout) answered scope, done and out-of-scope; no question is open. Reproduced on main 7ec2cf5 inside the home container: `fail gate: studio.lan does not answer ssh (macMode required)`. No duplicate: every related issue (#457, #476, #483, #487, #489, #491) is closed.

## Questions

_None open. The brief settled the problem, scope, done and constraints. Whether the flock/setsid/tar/shellcheck probes also skip inside a container is deliberately left to /codeo:plan, as the brief asks._

## Notes

### Draft for the review gate

**Title:** Skip the host-only gate probes in /codeo:doctor when it runs inside a container
**Issue Type:** none (user-owned repository, no Issue Types)
**Labels:** `bug`, `priority: medium`
**Priority:** medium. The `medium` rubric line: there is a workaround (ignore the row, or point `CODEO_DOCKERENV`/`CODEO_CONTAINERENV` elsewhere) and the effect is limited to a false ❌ on one doctor row inside containers.

### Description

When a repository commits `gate.mode: "local"` with `gate.macMode: "required"` and a `gate.macHost` (as this repository does since #529: `studio.lan`), `/codeo:doctor` fails the `gate` row (`❌`) inside every dev container and sandbox. `scripts/doctor.sh` runs `ssh -o BatchMode=yes -o ConnectTimeout=5 <macHost> true` from inside the container (`scripts/doctor.sh:1057`), and the container cannot reach the Mac.

Dev containers intentionally do not hold host SSH keys or a `~/.ssh/known_hosts` entry for the Mac worker (and `~/.ssh` does not survive a rebuild). `codeo gate` runs on the Linux host, not inside a container.

**Steps to reproduce** (on `main` at 7ec2cf5, inside the home dev container: `/.dockerenv` present, no `~/.ssh`):

1. Commit `.codeo/config.json` with `"gate": {"mode": "local", "macHost": "studio.lan", "macMode": "required"}`.
2. Run `bash scripts/doctor.sh`.

**Observed:** `fail gate: studio.lan does not answer ssh (macMode required)`. doctor exits non-zero.
**Expected:** inside a container the gate config is still validated, but the host-only runtime probes are skipped. The row is `unverified` (⚠️) and does not fail the run.

### Motivation / Context

Every `/codeo:doctor` run inside a home or issue container reports this false failure on the `gate` row. That pushes engineers to weaken container isolation by copying Mac SSH keys or `known_hosts` into containers. `scripts/doctor.sh` already detects containers (`CODEO_DOCKERENV`, default `/.dockerenv`; `CODEO_CONTAINERENV`, default `/run/.containerenv`) for the `host-service`, `tools` and `image` rows, and the host-only `gate` runtime probes should be handled the same way.

### Key Requirements

- When `/codeo:doctor` runs **inside a container** (either container marker present) with effective `gate.mode: "local"`:
  - It still validates the `gate.*` config keys and the user `gate.json` through `scripts/gate.sh settings`, and still fails (`❌`) on an invalid mode, an invalid setting or an unusable user file.
  - It skips the host-only gatekeeper runtime probes: the `ssh <macHost>` probe always. `/codeo:plan` decides whether the `flock`, `setsid --wait`, `tar` and `shellcheck` pin probes are skipped too, since the gatekeeper runs on the host.
  - It reports the `gate` row as `unverified` (⚠️ in markdown, `ok` in plain text, exit status untouched), with a message saying that `codeo gate` runs on the host and the host probes were skipped inside a container.
- When `/codeo:doctor` runs **on the host** (no container marker), every existing `gate` check is unchanged: `flock`, `setsid --wait`, `git`, `gh`, `jq`, `tar`, the `shellcheck` pin match, and `ssh -o BatchMode=yes <macHost> true`.
- Every description of the `gate` row matches the new container-versus-host behaviour: `docs/gate.md`, `docs/troubleshooting.md` (the `gate.` entry), `docs/setting-up.md`, `docs/skills.md`, `docs/configuration.md` (`gate.mode`), and the header comment of `scripts/doctor.sh`.

### Acceptance Criteria

- [ ] Inside a container (`CODEO_DOCKERENV` or `CODEO_CONTAINERENV` present) with `gate.mode: "local"`, `gate.macMode: "required"` and an unreachable `gate.macHost`, `scripts/doctor.sh` never invokes `ssh`, reports the `gate` row as plain-text `ok` / markdown `⚠️` saying the host-only check was skipped inside a container, and exits 0 when every other check passes.
- [ ] Inside a container with an invalid `gate.mode`, an invalid `gate.*` setting or an unusable user `gate.json`, `scripts/doctor.sh` still reports `fail gate` (`❌`).
- [ ] On the host (no container marker), `scripts/doctor.sh` still runs the full `gate` check including the `ssh` probe, and fails the row when `gate.macMode` is `required` and `<macHost>` does not answer.
- [ ] The docs and the `doctor.sh` header comment listed above describe the container-versus-host behaviour of the `gate` row.
- [ ] Tests in `tests/doctor*.test.sh` cover valid and invalid `gate` configs inside a container and the unchanged host behaviour, and `bash tests/run.sh` and `bash tools/shellcheck.sh` pass.

### Out of Scope

- Mounting `~/.ssh` or `known_hosts` into dev containers.
- Running `codeo gate` from inside a dev container.
- Changing the runtime behaviour of `scripts/gate.sh` on the host.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- `scripts/doctor.sh`: the `gate` row (lines 1017–1069, ssh probe at 1057); existing container detection at lines 316, 1099 and 1393; the row's description in the header comment (lines 33–35).
- `docs/gate.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/configuration.md`, `tests/doctor*.test.sh`
- Related: #457, #476, #529

## Outcome

Filed as #554 (bug, priority: medium). No questions were left open; the flock/setsid/tar/shellcheck probe scope is carried into the issue for /codeo:plan.

## Log

- 2026-12-22 — draft presented at the review gate · cost: codeo 1.5.0 · 1m · opus-5-5 64k in + 648k cached / 7k out
