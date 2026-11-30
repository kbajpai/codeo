# Issue #249 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/249 |
| Branch | `feat/249-add-python-this-repo-s` |
| Updated | 2026-11-29 |

## Where this stands

Round 2 (send-back from `/codeo:qc` round 1): the plan is approved and written at `docs/plans/2026-11-30-python-devcontainer-249-round-2.md`, the footprint overlap checks are clean, and the outcome is written. Next: `/codeo:implement`.

## Questions

### Q1 — How is "after rebuilding the container, `python3 --version` succeeds as `dev`" proved?

**Why it matters:** the image can only be built on your host: this container has no Docker. `codeo issue 249 --rebuild` builds from the pushed branch (`codeo-container.sh` uses `<repo>#<branch>:.devcontainer` as the build context), but it removes the container this workflow's session runs in, so `/codeo:implement` would have to stop, wait for you to rebuild and be resumed. A throwaway image built from the same pushed Dockerfile proves the same thing without touching the running container. Either way the task is marked `Runs on: the engineer's host`.
**Options:**
- A. Throwaway image. You run three commands on the host after the Dockerfile change is pushed: `docker build -t codeo-249-proof https://github.com/kbajpai/codeo.git#feat/249-add-python-this-repo-s:.devcontainer`, then `docker run --rm codeo-249-proof python3 --version` (the image's user is `dev`), then `docker rmi codeo-249-proof`. The container `codeo-249` keeps running; it gets Python whenever you next rebuild it.
- B. Real rebuild. You run `codeo issue 249 --rebuild`, then `docker exec codeo-249 python3 --version`. The session ends at the rebuild and is resumed afterwards (the clone and `/workspaces/.claude` are on the volume and are kept).
- C. No build before the merge. The plan proves only that `python3` is in the toolchain section; you rebuild after the merge and the criterion is read then.

**My recommendation:** A. It is the same Dockerfile and the same user, and the workflow is not interrupted.

**Answer:**
A — the throwaway image. (Engineer, 2026-11-29: "Go with your picks", which took my recommendation.)

### Q2 — Does the change get a test, and how far does it go?

**Why it matters:** the plan's tasks are written test-first where a test exists. The issue puts "an automated check that enforces the plain-bash rule" out of scope, but a test that pins what this change wrote is a different thing. A test on the Dockerfile catches Python being dropped from this repository's image or copied into the template; a test on the two documentation sentences only catches a reword, and breaks on one.
**Options:**
- A. Dockerfile only. One new case in `tests/containers.test.sh`: this repository's toolchain section installs `python3`, and `templates/containers/.devcontainer/Dockerfile` does not name Python at all. The `CONTRIBUTING.md` and `docs/container-templates.md` tasks are proved by a `grep` the plan names, plus the whole suite.
- B. Dockerfile and both documents. As A, and the case also fails when `CONTRIBUTING.md` loses the plain-bash rule or `docs/container-templates.md` loses the Python suggestion.
- C. No new test. Every task is proved by a named `grep` and the whole suite.

**My recommendation:** A.

**Answer:**
A — Dockerfile only. (Engineer, 2026-11-29: "Go with your picks", which took my recommendation.)

## Notes

- Decided without a question, shown again in the draft:
  - The package is `python3` alone, added to the existing `apt-get install --no-install-recommends` line of the toolchain section (`issue.md` Q3: full `python3`). No `pip`, no `venv`, no VS Code Python extension: nobody asked for them, and `tests/containers.test.sh` pins the extension list to the template's plus `timonwong.shellcheck`.
  - The comment inside the toolchain section (`codeo is plain bash; its one extra tool is shellcheck`) is reworded to say Python is there as a tool for the session and nothing committed uses it.
  - The Dockerfile's header comment ("no language runtimes") stays: it is outside the markers, and the test above requires it to equal the template's.
  - `.devcontainer/README.md` is not touched. Its "The Dockerfile has no language runtime" (line 308) is addressed to a project adopting the template, which is still true.
  - The `CONTRIBUTING.md` rule covers everything committed that runs: `scripts/`, `lib/`, `hooks/`, `tools/`, `templates/`, `install.sh` and `tests/`. Using Python in a session for a one-off bulk edit is what it is there for; committing a file that needs it is what the rule forbids.
  - The change gets a changelog fragment, `changelog.d/249.md` (`CONTRIBUTING.md`, *Changelog entries*).
- `/codeo:plan`'s `plan-shape`, `proof-of-done` and `wiki-rules` overlay points are not defined in this project (exit 3), so the generic shape and the default proof apply. The `shell` suite has no `filter`, so a task with a test is proved by `bash tests/run.sh containers` and the whole suite.
- Other workflows in flight (`inflight.sh --except 249`): `#243` (`feat/243-show-codeo-meta-s-host`, kbajpai, at plan). Its footprint shares no file with this change and this change touches no skill, so no overlap question is raised.

## Outcome

**Plan file:** `docs/plans/2026-11-29-python-devcontainer-249.md` (approved by the engineer 2026-11-29; left unstaged for them to commit).
**Shape:** a plan under `docs/plans/`, five checkbox tasks, each with its own proof command; no separate reference doc, the one decision is in the plan's *Decision* table.

**Decisions.**
- `python3` (full, not `python3-minimal`) goes into this repository's own toolchain section only, as a session tool (`issue.md` Q1: B, Q3). The shipped template and the sbx image stay as they are.
- Q1 (A): criterion 1 is proved by a throwaway image built on the engineer's host from the pushed branch (Task 5, `Runs on: the engineer's host`, three single commands), not by rebuilding the running container.
- Q2 (A): one new case in `tests/containers.test.sh` pins `python3` inside the markers and no Python in the template Dockerfile or `templates/containers/.sbx`; the two documentation tasks are proved by a `grep` and the suite.
- Rejected: Python in the template or the sbx image, `python3-minimal`, a check that enforces the plain-bash rule (out of scope), a real `--rebuild` for the proof.

**Documentation the plan changes.** `docs/container-templates.md` (*Adding your toolchain*, Task 2) and `CONTRIBUTING.md` (a new section, Task 3). `.devcontainer/README.md` stays: its "no language runtime" sentence is about the template.

**Intake questions resolved.** None; `init.md` left none open.


### Round 2

2026-11-30
(send-back from qc.md round 1)

**Plan file:** `docs/plans/2026-11-30-python-devcontainer-249-round-2.md` (approved by the engineer 2026-11-30; left unstaged for them to commit). **Shape:** an executable plan under `docs/plans/`, three checkbox tasks, each with its own proof command; round 1's plan stands for everything this round does not change.

**Decisions.** F1 (blocking, `qc.md` Q2 answered A): the `CONTRIBUTING.md` rule drops its directory list and says "Every script this repository commits, its tests included, is plain bash and does not require Python" (Task 2). F4 (Task 1): the test matches `python3` as a whole package name, so `python3-minimal` no longer passes. F2 (Task 3): `docs/container-templates.md` says codeo's container installs `python3` in its toolchain section instead of "does exactly that". F5 goes with F1's rewrite. No new question was raised.

**Rejected / left out.** F3 (`.devcontainer/README.md:308`) is left for `/codeo:triage`: its sentence is addressed to template adopters and #243's footprint lists that file. A test that scans committed files for Python is out of scope in the issue.

**Documentation pages the plan changes.** `CONTRIBUTING.md` (Task 2) and `docs/container-templates.md` (Task 3). `.devcontainer/Dockerfile` is not changed, so the host run in `qc.md` Q1 (`Python 3.14.4`) stands for criterion 1; the plan has no host task.

**Intake questions resolved.** None.

### Footprint

```
files:      .devcontainer/Dockerfile, tests/containers.test.sh, docs/container-templates.md, CONTRIBUTING.md, changelog.d/249.md, docs/plans/2026-11-29-python-devcontainer-249.md, docs/plans/2026-11-30-python-devcontainer-249-round-2.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-11-29 — Q1-Q2 raised · cost: 1m · fable-5-2 78k in + 560k cached / 9k out
- 2026-11-29 — Q1-Q2 answered; planned: docs/plans/2026-11-29-python-devcontainer-249.md · cost: 8m · fable-5-2 82k in + 766k cached / 10k out · sonnet-5-5 97k in + 924k cached / 11k out
- 2026-11-30 — round 2 (send-back from qc.md round 1): no question raised; round 2 planned: docs/plans/2026-11-30-python-devcontainer-249-round-2.md · cost: 2m · fable-5-2 224k in + 762k cached / 7k out · sonnet-5-5 24k in + 725k cached / 3k out
