# Issue #769 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/769 |
| Branch | none |
| Updated | 2027-01-01 |

## Where this stands

Filed as #769.

## Questions

None. The request gave the cause, the suggested fix and the impact, and the code agrees.

## Notes

- Reproduced 2027-01-01 by giving the plugins result the marker's time: plugins is not-recorded, the other five recorded. 0 of 300 runs failed without forcing it. Two files written back to back had equal times in 2 of 1000 tries.
- Not reproduced on the WSL host itself. The gate comment on #767 shows agy-spike-fixtures.test.sh failed there; its log tail does not show which case, which comes from the engineer.
- No duplicate found.

### Draft

Title: fix(tests): spike-capture run_all reports a result as missing when its time equals the start marker

Issue Type: none (the repository has none). Labels: bug, priority: blocker.
Priority reason: work in flight cannot continue (the gate for PR #767 is red).

### Description

`tests/agy-spike-fixtures.test.sh` can fail its case "all prints one 'recorded' line per item, in order, without running the interactive item" although every item wrote its result. It failed in the `codeo gate` run for PR #767 on the WSL host, and the gate is red because of it.

**Cause:** `run_all` in `tests/fixtures/agy/spike-capture.sh` creates a marker file when it starts, and accepts an item's result file only when it is strictly newer than the marker (`-nt`). File times advance in steps, so a result written right after the marker can carry the same time. That result is then reported as missing. The first item, `plugins`, is the most exposed: the test's stub items finish almost at once.

**Steps to reproduce**

1. Run `run_all` with stub items that each write `status: recorded`, as the test does.
2. Give the `plugins` result the same modification time as the marker (`touch -r "$work/all-start" "$dir/spike-plugins-result.txt"`).

**Expected:** six `<item>: recorded` lines.

**Observed:** `plugins: not-recorded — the item wrote no result`, and five `recorded` lines.

Without step 2 the failure depends on timing. It did not occur in 300 runs in a Linux dev container, where two files written back to back shared a time in 2 of 1000 tries. How often it occurs on the WSL host was not measured.

### Motivation / Context

PR #767 does not touch these files, yet its gate fails on them. Any pull request whose gate runs on that host can fail the same way.

### Key Requirements

- A result written during the run counts as this run's result, also when its time equals the marker's.
- A result left by an earlier run is still not reported as this run's.
- The check works in Bash 3.2 and with BSD tools.

Suggested by the reporter: treat a result as stale only when the marker is newer than it.

### Acceptance Criteria

- [ ] `run_all` reports `recorded` for an item whose result has the same modification time as the start marker.
- [ ] `run_all` still reports `not-recorded — the item wrote no result` for an item that leaves an older result file untouched, and for one with no result file.
- [ ] A test sets the two times equal on purpose, so it fails on the current code on every host.
- [ ] `tests/agy-spike-fixtures.test.sh` passes on the WSL gate host.

### Out of Scope

- The captured agy fixtures and the spike's findings.
- The changes in PR #767.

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

- PR #767: the `codeo gate` comment of 2027-01-01 (`tests` failed on wsl)
- `tests/fixtures/agy/spike-capture.sh`, `run_all`; `tests/agy-spike-fixtures.test.sh`, `all_run`, `all_summary` and `all_stale`
- The check dates from #362 (PR #504).

## Outcome

Filed as #769: https://github.com/kbajpai/codeo/issues/769. Draft approved by the engineer.

## Log

- 2027-01-01 — draft written · cost: not recorded
- 2027-01-01 — approved and filed as #769 · cost: not recorded
