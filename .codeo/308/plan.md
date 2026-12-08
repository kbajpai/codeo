# Issue #308 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/308 |
| Branch | `feat/308-keep-host-tools-out-path` |
| Updated | 2026-12-08 |

## Where this stands

Q1-Q5 answered, the plan approved on 2026-12-08 and saved, unstaged, as `docs/plans/2026-12-08-keep-host-tools-out-path-308.md`. No overlap with #302 or #324. Next step: `/codeo:implement`.

## Questions

### Q1 — Where should the mirror live, now that ten files need it?

**Why it matters:** it decides what every PATH line in the files above becomes, and whether `sb_mirror` moves out of `tests/sandbox.test.sh`.
**Options:**
- **A — one shared fixture (my pick).** `sb_mirror` moves to a new `tests/fixtures/system-mirror.sh` as `system_mirror <dest> <hidden-name>...`, with `/usr/bin` and `/bin` as its default sources. `tests/sandbox.test.sh` sources it and keeps `sandbox_hidden` and its case `sb_mirror_leaves_out_the_hidden_names` (pointed at the fixture). Every other file builds one mirror per run and writes `PATH="<stubs>:$mirror"`. The fixture is then the only test file that names the system directories. Cost: about 500 links once per file, as in #297.
- **B — reuse `tests/fixtures/path-without.sh`.** No new file, but it mirrors every directory on the caller's PATH. In this container that adds `~/.local/bin`, `/usr/local/bin` and the `sbin` directories, so cases that today run under `env -i` with a bare system PATH would start seeing programs they do not see now (an installed `codeo` or `claude`, for one). That changes what the cases test.
- **C — a copy of `sb_mirror` in each file.** No shared file to source, but nine copies of one helper to keep alike.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-08): A — one shared fixture, `tests/fixtures/system-mirror.sh`.

### Q2 — Which names should the mirror hide in the other files?

**Why it matters:** it sets what `system_mirror` is called with in each file, and so what "cannot be affected" means for criterion 1. The scripts under test probe `sbx`, `sbx.exe`, `docker`, `git.exe`, `code` (`.sbx/codeo-sandbox.sh`, `.devcontainer/codeo`), `ssh` (`home-launch.sh:134`) and `docker`, `ssh-keygen` (`codeo-serve.sh`).
**Options:**
- **One list everywhere (my pick):** the `sandbox_hidden` list as it stands (`sbx sbx.exe git.exe code docker xcode-select ssh.exe cmd.exe`), the default of the fixture. A file whose case needs another program absent passes extra names. Each of these files stubs the programs it expects to be called (`docker`, `ssh`, `sbx`, `git`), and the stub directory leads the PATH, so hiding the real one changes no result.
- **A list per file:** each file hides only what its own script probes. Tighter, but five short lists to keep in step with the scripts.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-08): One list everywhere (the `sandbox_hidden` list as the fixture's default).

### Q3 — Should the guard cover every test file, or stay inside `tests/sandbox.test.sh`?

**Why it matters:** it decides whether the fix can come undone in the eight files, what the three tool lookups become, and what `CONTRIBUTING.md` says. In either option the guard fails any line that puts a system directory into a PATH: as a colon-separated part (`"$dir/bin:/usr/bin"`, `/usr/bin:/bin`) or straight after `PATH=`. Shebangs and `exec /usr/bin/uname` are not PATHs and still pass. I would count `/usr/bin`, `/bin`, `/usr/sbin`, `/sbin`, `/usr/local/bin` and `/opt/homebrew/bin` as system directories.
**Options:**
- **A — every test file (my pick).** A new `tests/system-path.test.sh` scans `tests/*.sh` and `tests/fixtures/*.sh` and exempts only `tests/fixtures/system-mirror.sh`; the case in `tests/sandbox.test.sh` goes, replaced by it. The three lookups (`PATH=/usr/bin:/bin command -v "$t"`) would then fail it, so they change to read the tool from the mirror, which gives the same links. `CONTRIBUTING.md` states the rule for all tests.
- **B — `tests/sandbox.test.sh` only.** Its case gets the wider pattern and nothing else is guarded. The three lookups stay as they are, with the reason recorded (a fixed list of plain tools cannot bring in a host-only one). `CONTRIBUTING.md` keeps the rule scoped to that file. A new `…:/usr/bin` in any other file would go unnoticed.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-08): A — every test file, through a new `tests/system-path.test.sh`; the three lookups read from the mirror.

### Q4 — Fix the four sites the issue does not list?

**Why it matters:** it sets the file list, and criterion 1 cannot hold for `codeo-help` and `completion` without the first of them.
**Options:**
- **The three PATH sites, not `release.test.sh` (my pick).** `tests/fixtures/help-harness.sh:34` is the PATH `codeo-help` and `completion` (and four more files) really run under; `tests/codeo-command.test.sh:1930` and `:2013` are the same leak in a file already being changed. `tests/release.test.sh:730` already hides `gh` with its own mirror and writes no PATH from the system directories, so it stays as it is.
- **All four.** `release.test.sh` also moves to the shared fixture: one helper fewer, one more file touched.
- **None.** Only the lines the issue counted; the three PATH sites go to a follow-up issue through `/codeo:issue`. With Q3 A the guard would need an exemption for each until then.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-08): The three PATH sites, not `release.test.sh`.

### Q5 — How should "passes on a host with a real `sbx`, `docker` or `code` in `/usr/bin`" be proved?

**Why it matters:** it decides whether the plan has a task you run on your own machine. This container has none of the three in `/usr/bin`, and `sudo` works here.
**Options:**
- **In this container only (my pick),** as #297 did: the last task puts placeholder `sbx`, `docker` and `code` files in `/usr/bin` with `sudo`, runs each changed file and then `bash tests/run.sh`, and removes the placeholders. The placeholders exit 1 and print a marker line, so a test that reaches one fails loudly. The same run is done once before the change, to record which files fail today.
- **Also on your host.** The same, plus a final task marked `Runs on: the engineer's host` that runs `bash tests/run.sh` on a machine with the real tools. That needs one more answer: which shell you type in there.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-08): In this container only, with `sudo` placeholders, run before and after the change.

## Notes

- Not questions, stated so they can be corrected: one pull request; the plan is a `docs/plans/2026-12-08-…-308.md` implementation plan with no reference doc; no script under test is edited (the issue rules it out); the two comments in `tests/sandbox.test.sh` (lines 5-6 and 44-45) are reworded to "names a case deletes or needs absent" and "without the programs a case needs absent"; `CONTRIBUTING.md`'s Tests section is the one page that moves; the entry is `changelog.d/308.md`.
- The issue's counts were taken at `c075be9`; `tests/home-launch.test.sh` now has four PATH lines, not three.

## Outcome

**Plan:** `docs/plans/2026-12-08-keep-host-tools-out-path-308.md`, approved 2026-12-08 and left unstaged. Shape: an executable plan under `docs/plans/` with no reference doc; eight tasks (baseline, guard, fixture and `sandbox.test.sh`, help harness, launch and serve tests, lookups and `codeo-command`, documentation, proof with placeholders in `/usr/bin`).

**Decisions.**
- One shared fixture, `tests/fixtures/system-mirror.sh` (`system_mirror`, `system_hidden`), replaces `sb_mirror` in `tests/sandbox.test.sh`; every affected file builds one mirror per run and writes `PATH="<stubs>:$mirror"` (Q1 A, Q2 one list everywhere). The list is named `system_hidden`, not `sandbox_hidden`.
- A new `tests/system-path.test.sh` guards every test file against a system directory as a whole PATH element, `"$dir/bin:/usr/bin"` included; the sandbox test's own guard case goes; the three `command -v` lookups read from the mirror (Q3 A).
- Fixed beyond the issue's list: `tests/fixtures/help-harness.sh` and `tests/codeo-command.test.sh:1930,2013`; `tests/release.test.sh` stays (Q4). `PATH="$scratch/bin:$PATH"` lines in `tests/serve.test.sh` inherit the host PATH and are left, a possible follow-up.
- Proof is in this container with `sudo` placeholders for `sbx`, `docker` and `code`, before and after; no task runs on the engineer's host (Q5).
- The two `tests/sandbox.test.sh` comments are reworded and `CONTRIBUTING.md` states the guard's rule; no script under test changes.

**Options rejected.** Reusing `path-without.sh` (it would add the caller's whole PATH), a copy of the helper per file, a per-file hidden list, a guard inside `sandbox.test.sh` only, fixing none or all four unlisted sites, a task on the engineer's host.

**Documentation pages changed.** `CONTRIBUTING.md` (Tests section). No wiki module is configured.

**Intake questions resolved.** None; `init.md` left none open.

### Footprint

```
files:      tests/fixtures/system-mirror.sh, tests/fixtures/help-harness.sh, tests/system-path.test.sh, tests/sandbox.test.sh, tests/host-launch.test.sh, tests/home-launch.test.sh, tests/codeo-help.test.sh, tests/completion.test.sh, tests/serve.test.sh, tests/host.test.sh, tests/codeo-command.test.sh, tests/meta.test.sh, CONTRIBUTING.md, changelog.d/308.md, docs/plans/2026-12-08-keep-host-tools-out-path-308.md
wiki:       none
exclusive:  none
sequenced:  none
```


## Log

- 2026-12-08 — Q1-Q5 raised · cost: codeo 1.1.0 · 2m · fable-5-2 90k in + 773k cached / 5k out
- 2026-12-08 — planned: docs/plans/2026-12-08-keep-host-tools-out-path-308.md · cost: codeo 1.1.0 · 3m · sonnet-5-5 124k in + 786k cached / 20k out
