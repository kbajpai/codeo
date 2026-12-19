# Issue #494 — issue

| | |
|---|---|
| Updated | 2026-12-19 |

## Where this stands

Delegated by `/codeo:triage` (run 2026-12-19.kbajpai.3, Q2; engineer answered *file it*). Draft below awaits approval at the review gate. No question is open.

## Questions

None.

## Notes

Proposed: title "Close the documentation wording and test-strength leftovers from #489"; no Issue Type; labels `documentation`, `priority: low` (rubric: low, cleanup nobody is waiting on). The F4, F7, `stat -c` and test-name claims were checked against current main; the rest is quoted from the dossier. agy not asked for.

## Outcome

Filed as #494, approved by the engineer at the review gate.

## Log

- 2026-12-19 — draft written

## Draft body

### Description

Documentation wording and test-strength leftovers from #489 (the per-user gate-mode switch, merged as #492). Its QC round 1 recorded each as non-blocking and none was filed. They are small, in docs and tests, and none changes how the gate behaves.

**Documentation**
- **F4** `CONTRIBUTING.md` (the gate paragraph): says a checkout that is not the gatekeeper "can run `codeo gate config set mode github` so its doctor stops printing `fail gate`", then says "every macOS host checkout of this repository gets `fail gate` and `doctor` exits 1 there". The second no longer holds for a macOS checkout that switched.
- **F7** `docs/troubleshooting.md` (the `gate` row): names `user settings <path>: invalid JSON` as the message for both bad JSON and "the wrong shape", where the code reports the wrong shape as `expected an object`. Separately, the man page synopsis (`.devcontainer/codeo.1`: `codeo gate next|status|settings [--sources]`) reads as if `next --sources` were accepted; only `settings` takes `--sources`.

**Tests**
- **F5** weak assertions: in `t_two_users_coexist_on_one_repository` (`tests/gate-user.test.sh`) `alice run 7 --dry-run` never refuses on mode and its exit code is not checked; `doctor_gate_row_takes_macmode_and_host_from_the_user_layer` (`tests/doctor-3.test.sh`) puts only `macMode` in the user layer, though its name says host too.
- `tests/gate-user.test.sh` uses `stat -c %a`, which is GNU-only and fails on macOS.
- No test for `config unset colour`; no doctor test for a user layer holding `"mode":"bogus"`.

**Small behaviour wording** (from `.codeo/done/489/implement.md`, parked minors)
- A user file whose root is `null`, `false` or empty is reported as "invalid JSON" instead of "expected an object".
- `config get` with a missing `repo.owner` or `repo.name` returns "absent".
- Doctor's `config get mode` call merges stderr into the value and ignores exits other than 0, 1 and 2.

### Motivation / Context

None of this breaks anything today. F4 contradicts itself for a macOS reader, F7 gives the wrong message for one case, and the GNU-only `stat` fails the macOS CI job that runs `tests/gate-user.test.sh`. The rest is weak assertions and error wording. The messages in the last group are in code, so each is a small change to a message or an exit check, not to what is accepted.

### Key Requirements

- `CONTRIBUTING.md` says which macOS checkouts get `fail gate` after the user-layer switch, consistently within the paragraph.
- `docs/troubleshooting.md` names both messages (`invalid JSON` and `expected an object`) correctly, and the man page and help synopsis show that only `settings` takes `--sources`.
- The two named tests assert what their names say (the dry-run's exit code and refusal; both `macMode` and host from the user layer).
- `tests/gate-user.test.sh` has no GNU-only `stat`; it passes on macOS and Linux.
- A test covers `config unset colour` and a doctor test covers a user layer with `"mode":"bogus"`.
- The `null`/`false`/empty-root message, the missing-`repo.*` "absent" and the merged-stderr call in doctor are corrected, or each is recorded as intended with the reason.

### Acceptance Criteria

- [ ] The `CONTRIBUTING.md` gate paragraph no longer says every macOS checkout fails the `gate` row.
- [ ] `docs/troubleshooting.md` distinguishes `invalid JSON` from `expected an object`; the man page and `codeo` help show `--sources` only on `settings`.
- [ ] `t_two_users_coexist_on_one_repository` checks the dry-run's exit code; the doctor test's name and content agree.
- [ ] `grep -n 'stat -c' tests/gate-user.test.sh` prints nothing, and the macOS test job runs the file without failing.
- [ ] New cases cover `config unset colour` and a user layer with `"mode":"bogus"`.
- [ ] Each parked minor in the last group is fixed or recorded as intended.
- [ ] `bash tests/run.sh` shows no new failure beyond the known container-only `review.test.sh` case.

### Out of Scope

- The three behaviour defects from the same dossier (relative `XDG_CONFIG_HOME`, user-file error path, `gate watch` restart): #493.
- The ruleset-skip under a `local` user and the default-mode change.
- The documentation leftovers from #487 (#490) and the doctor gaps in #491.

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

- Surfaced in `.codeo/done/489/qc.md` round 1 (F4, F5, F7) and `.codeo/done/489/implement.md` parked minors; #489 merged as #492.
- Files: `CONTRIBUTING.md`, `docs/troubleshooting.md`, `.devcontainer/codeo.1`, `.devcontainer/codeo`, `tests/gate-user.test.sh`, `tests/doctor-3.test.sh`, `scripts/doctor.sh`, `lib/gate-user.sh`.
- Found by `/codeo:triage`, run `2026-12-19.kbajpai.3`, Q2.
- 2026-12-19 — filed #494
