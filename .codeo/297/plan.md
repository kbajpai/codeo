# Issue #297 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/297 |
| Branch | `fix/297-tests-sandbox-test-sh-fails` |
| Updated | 2026-12-06 |

## Where this stands

Explored `tests/sandbox.test.sh` and `.sbx/codeo-sandbox.sh`. Nothing is drafted yet: Q1-Q3 decide how the test's PATH is built, which names it hides, and how the acceptance criteria are proved. No other workflow is in flight, so no overlap question is raised.

## Questions

### Q1 — How should the test keep the host's `sbx` off the PATH?

**Why it matters:** it decides what every one of the eleven PATH lines in `tests/sandbox.test.sh` becomes, and whether the test can break on a host with an unusual tool layout.
**Options:**
- **A — a mirror directory (my pick).** Once per run, the test builds one scratch directory of links to everything in `/usr/bin` and `/bin` except the hidden names (Q2). Every PATH becomes `<stubs>:<mirror>`; `/usr/bin:/bin` appears nowhere else. This is what `open_on_macos_without_code_is_one_line` already does for `code` (`tests/sandbox.test.sh:1228-1235`), made into one helper and built once instead of per case. A deleted stub is then really absent, whatever the host has. Cost: about 500 links, once per run (the run takes about 19 s today).
- **B — a short list of allowed tools.** The mirror holds only the tools the script is known to use (`cat`, `grep`, `tr`, `mktemp`, and so on). Smaller, but the list must grow with every new command the script or a stub calls, and a missing name fails in a way that is hard to read.
- **C — stubs that pretend to be absent.** Not possible: `pick_sbx` uses `command -v`, which finds any executable file, so a stub cannot stand for "not installed".

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-06): option A, the mirror directory.

### Q2 — Hide only `sbx` and `sbx.exe`, or every host program the script looks for?

**Why it matters:** it sets the helper's hidden-name list and how many guard cases the plan adds. The issue names only `sbx` and `sbx.exe`, and puts other test files out of scope, but says nothing about other names in this file. The same leak exists for them here: the script also probes `git.exe` (`.sbx/codeo-sandbox.sh:302`), `code` (`:498`) and `docker` (`:82`). Cases delete the stub `git.exe` (`tests/sandbox.test.sh:358`) and `code` (`:1258`), and no stub `docker` exists, so on a host with Docker the script runs the real `docker ps -a` during the test.
**Options:**
- **Every probed or stubbed name (my pick):** `sbx`, `sbx.exe`, `git.exe`, `code`, `docker`, `xcode-select`, `ssh.exe`, `cmd.exe`. One list in one helper; the one-off `code` workaround at `:1228-1235` is replaced by it.
- **Only `sbx` and `sbx.exe`:** the smallest change that meets the four criteria; the other names stay as they are, and any that prove to leak become a follow-up issue through `/codeo:issue`.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-06): every probed or stubbed name.

### Q3 — How should the criteria about a host with a real `sbx` be proved?

**Why it matters:** it decides whether the plan has a task you run on your own machine. Criteria 1, 2 and 4 describe a host with `sbx` or `sbx.exe` in `/usr/bin`, and criterion 4 names `release.sh publish`, which only runs at a release.
**Options:**
- **In this container only (my pick).** Two new cases in the suite need no root and run everywhere, CI included: one builds the mirror from a scratch "system" directory that holds `sbx` and `sbx.exe` and checks that neither is linked; one fails if any line outside the helper still builds a PATH from `/usr/bin:/bin`. The plan's last task then repeats what intake did: with `sudo`, put a placeholder `/usr/bin/sbx` in place, run `bash tests/sandbox.test.sh`, repeat with `/usr/bin/sbx.exe`, and run `bash tests/run.sh` in a fresh clone of the branch with the placeholder present (the command `release.sh publish` runs in its clean clone), then remove the placeholders. Criterion 4 is graded on that clean-clone run.
- **Also on your host.** The same, plus a final task marked `Runs on: the engineer's host`: `bash tests/sandbox.test.sh` on the machine that has the real `sbx`. That needs one more answer: which shell you type in there.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-06): in this container only.

## Notes

- Not questions, stated so they can be corrected: the plan is a `docs/plans/2026-12-06-…-297.md` implementation plan with no reference doc; only `tests/sandbox.test.sh` changes among code files; `CONTRIBUTING.md`'s Tests section gains a paragraph on the mirror, and the entry is `changelog.d/297.md`, as #220 did for the git-configuration isolation; `.sbx/codeo-sandbox.sh` is not edited.

## Outcome

**Plan:** `docs/plans/2026-12-06-sandbox-test-hides-host-tools-297.md`, approved 2026-12-06 and left unstaged. Shape: an executable plan under `docs/plans/` with no reference doc.

**Decisions.**
- `tests/sandbox.test.sh` builds one mirror directory of `/usr/bin` and `/bin` without the hidden names (`sbx sbx.exe git.exe code docker xcode-select ssh.exe cmd.exe`), and every PATH it hands the script uses it (Q1 A, Q2 every probed or stubbed name). The script and `pick_sbx` are not changed.
- Proof is in this container: a placeholder `sbx`, then `sbx.exe`, under `/usr/bin` via `sudo`, then a fresh-clone `bash tests/run.sh` (Q3). No task runs on the engineer's host.
- Four tasks: the helper, the PATH switch with a guard case, `CONTRIBUTING.md` and `changelog.d/297.md`, then the real-`sbx` proof.

**Options rejected.** A short allow-list of tools (grows with every command the script uses); stubs that pretend to be absent (`command -v` finds any executable); hiding only `sbx` and `sbx.exe`; a task on the engineer's host.

**Documentation.** `CONTRIBUTING.md` (Tests section) only; no wiki module.

**Issues resolved at plan.** None from intake; none filed. Other test files with the same host leak are a follow-up if Task 4 finds any.

### Footprint

```
files:      tests/sandbox.test.sh, CONTRIBUTING.md, changelog.d/**, docs/plans/2026-12-06-sandbox-test-hides-host-tools-297.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-06 — Q1-Q3 raised · cost: codeo 1.1.0 · 2m · fable-5-2 78k in + 764k cached / 8k out
- 2026-12-06 — planned: docs/plans/2026-12-06-sandbox-test-hides-host-tools-297.md; Q1-Q3 answered; optional engineering skills not used (no new components or technology choice) · cost: codeo 1.1.0 · 23m · fable-5-2 81k in + 863k cached / 9k out · sonnet-5-5 95k in + 571k cached / 11k out
