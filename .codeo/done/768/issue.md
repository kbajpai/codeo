# Issue #768 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/768 |
| Branch | none |
| Updated | 2027-01-01 |

## Where this stands

Filed as #768.

## Questions

### Q1 — When `gh` cannot answer, does the update succeed with a note, or fail with a reason?

**Why it matters:** sets the first three acceptance criteria: exit status and how the controller counts the worker.
**Options:** succeed with a note, as the documentation says for other home sync failures (recommended) · exit 1 with the reason.

**Answer:**
Succeed with a note.

### Q2 — Should a real update honour a worker's `path=` (F17), or should the documentation state the limit?

**Why it matters:** a code change, or a documentation line only.
**Options:** make the real update find it, as `--check` does (recommended) · document the limit.

**Answer:**
Make the real update find it.

### Q3 — Fix F19 (function or alias run) and F21 (logout script) in code, or document them?

**Why it matters:** two behaviour criteria, or two documentation lines.
**Options:** fix both (recommended) · document both.

**Answer:**
Fix both.

## Notes

- F22 reproduced 2027-01-01 with stubbed gh and docker on origin/main and the #767 branch: gh failing gives exit 1, empty stderr, release installed, CODEO_HOME_CLONE not synced; `--check` exits 1 too. Control with gh working: exit 0, synced.
- F17, F19 and F21 were reproduced by the #757 reviewer, not again here. F18, F20 and F23 are by reading.
- No duplicate found; #761 is related (home container naming in `codeo go`).
- PR #767 was still open when this was drafted.

### Draft

Title: fix(update): codeo update stops silently when gh cannot answer, and the #757 leftovers

Issue Type: none (the repository has none). Labels: bug, documentation, priority: medium.
Priority reason: there is a workaround (sign gh in on the worker and rerun).

### Description

`codeo update` stops partway, without a word, on a host that has a running home container when `gh` cannot say who the caller is. The new release is installed, then the run exits 1 with no error, before the host plugin update and the home checkout sync. Running it again does the same. On a pool worker the controller can only report `failed: codeo update exited 1`.

**Steps to reproduce**

1. On a host with a running home container (`codeo-<owner>-home`) and an older codeo, make `gh api user` fail (signed out, or a macOS login keychain that is locked over ssh).
2. Run `codeo update`, or `codeo update -q` as a pool controller does.

**Expected:** the steps that do not need the GitHub login still run, and the one that does is reported as not done.

**Observed:** exit 1 and empty stderr. The new `codeo` is installed; a `CODEO_HOME_CLONE` checkout is not synced, although syncing it needs no login. `codeo update --check` also exits 1 with no error, where it should exit 100 when something would change.

Reproduced with stubbed `gh` and `docker` on `main` and on the #767 branch; with a working `gh` the same run exits 0 and syncs the checkout.

**Cause:** `upd_find_running_home` calls `need_login` as an `if` condition with stderr dropped. `need_login` ends the process with `exit 1` instead of returning a failure, so the branch for a failed login is never reached and its message is lost.

The #757 quality checks left six smaller gaps in the same command, included here:

- **Custom `path=` (F17).** A worker whose only `codeo` is in a `path=` directory of its `serve.conf` fails a real update with `codeo not found on its PATH`, while `--check` finds it. The documentation says `path=` is always searched first.
- **`-q` wording (F18).** `docs/updating.md` and the `-q` entry in `codeo.1` say notes are silenced and a successful run prints nothing. On a controller, a worker's failed-step notes still print.
- **Functions and aliases (F19).** The documentation says a shell function or alias named `codeo` on a worker is passed over. When the worker has no `codeo` file, it is run.
- **First update (F20).** Nothing says that the run which installs a new `codeo` on the controller still updates the workers with the old code.
- **Logout script (F21).** After a failed update, the worker's login shell runs `~/.bash_logout`, which can change the reported reason. The worker is still reported as failed.
- **Unusable home clone (F23).** When `CODEO_HOME_CLONE` names a missing directory, or a checkout without `home-sync.sh`, the sync is skipped without a note and the host or worker counts as updated.

### Motivation / Context

`gh` failing over ssh is an ordinary state for a worker, above all on macOS. Such a worker keeps an old plugin and home checkout on every update, and nothing says why. #757 makes the controller's report trustworthy; these are the cases it left.

### Key Requirements

- A failed GitHub login lookup never ends `codeo update` early or silently, on a worker or on any other host.
- A step skipped for that reason, or for an unusable `CODEO_HOME_CLONE`, is reported as a note that also reaches the controller under `-q`. It leaves the exit status and the worker's count unchanged, like the other failed home sync steps.
- A real update and `--check` find the same `codeo` on a worker.
- The documentation matches what the command does.

### Acceptance Criteria

- [ ] With a running home container and a `gh` that cannot answer, `codeo update` still runs the host plugin update and the `CODEO_HOME_CLONE` sync, prints one note that the home container was not synced and why, and exits 0 when nothing else failed.
- [ ] In the same state, `codeo update --check` exits 100 when something would change and 0 when nothing would.
- [ ] A controller updating such a worker counts it as updated or unchanged and shows the note, under `-q` too.
- [ ] A worker whose only `codeo` is in a `path=` directory of its `serve.conf` is updated by a real run, as `--check` reports.
- [ ] A worker with no `codeo` file, only a shell function or alias of that name, is reported as `codeo not found on its PATH`, and the function or alias is not run.
- [ ] A worker's `~/.bash_logout` does not change the reason reported for a failed update.
- [ ] A `CODEO_HOME_CLONE` that is missing, or has no `home-sync.sh`, gives a note that reaches the controller, under `-q` too.
- [ ] `docs/updating.md` and `codeo.1` say what `-q` still prints on a controller, and that the update which installs a new `codeo` on the controller runs the old code for the workers.
- [ ] Automated tests cover each changed behaviour.

### Out of Scope

- The worker reporting changes in #757 themselves.
- Workers on older releases: they run their own installed `codeo`, so they keep the old behaviour until updated.
- Finding pre-hash home containers in `codeo go` (#761).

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

- #757, PR #767. F17 to F21 describe code and text that PR changes, so this work starts after it merges.
- `.codeo/done/757/qc.md`, rounds 3 and 4: F17 to F23 (on `main` once #767 merges).
- `.devcontainer/codeo`: `upd_find_running_home`, `need_login`, `upd_sync_homes`, `upd_remote`, `upd_worker`
- `docs/updating.md`, "Updating a pool"; `tests/update-live.sh`

## Outcome

Filed as #768: https://github.com/kbajpai/codeo/issues/768. Draft approved by the engineer with the recommended answers.

## Log

- 2027-01-01 — Q1-Q3 raised, draft written · cost: not recorded
- 2027-01-01 — approved and filed as #768 · cost: not recorded
