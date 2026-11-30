# Issue #256 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/256 |
| Branch | `fix/256-close-239-243-code-test` |
| Updated | 2026-11-30 |

## Where this stands

Round 1 done: plan approved and saved at `docs/plans/2026-11-30-close-code-test-qc-leftovers-256.md`. Nothing is open. Next: `/codeo:implement`.

## Questions

### Q1 — How does `fact_lan` tell mirrored from NAT networking?

**What:** `init.md` left this open. WSL ships a command for it inside the distro: `wslinfo --networking-mode` prints the mode in effect (`nat`, `mirrored`, and on some setups `virtioproxy` or `none`). It arrived in the same WSL releases that introduced mirrored mode, so a WSL without `wslinfo` cannot be mirrored. I know this from Microsoft's WSL documentation; no WSL exists in this container, so it was not run here.
**Why it matters:** with the probe, the `(WSL2 VM, <distro>)` note is dropped from `lan_ip` only when `wslinfo` prints exactly `mirrored`, and kept for every other answer, a missing `wslinfo` and a failing one; acceptance criterion 1 is met as written, with a stubbed `wslinfo` in `tests/host.test.sh`. With conservative wording there is no probe, every WSL2 `lan_ip` carries one softer note, and criterion 1 ("a mirrored fixture shows `lan_ip` without the note") cannot be met as written and would be recorded as changed.
**Options:** probe with `wslinfo --networking-mode`, drop the note only on `mirrored` (recommended) · conservative wording, no probe: every WSL2 address reads `(WSL2, <distro>: the VM's address unless networking is mirrored)` · something else, say what.
Not offered: reading the Windows `.wslconfig` through `/mnt/c`. It needs the Windows profile path, fails when automount is off, and holds the mode that was asked for, not the one in effect (Windows falls back to NAT when it cannot mirror).

**Answer:**
Probe with `wslinfo --networking-mode`, drop the note only on `mirrored` (engineer, in the conversation, 2026-11-30: "Go with your picks", the recommended option).

### Q2 — Is the probe checked on a real WSL2 machine before the pull request, or stub-tested only?

**What:** applies only if Q1 chooses the probe. The tests can only stub `wslinfo`; they prove what the script does with each answer, not that a real WSL prints `mirrored` in that spelling.
**Why it matters:** with a real check, the plan gets one last task marked `Runs on: the engineer's host`, on a WSL2 machine: run `wslinfo --networking-mode`, then `bash .devcontainer/codeo-host.sh capture --name t --image t --source host-command`, and paste both outputs into `implement.md` (in NAT mode, and in mirrored mode if that machine can switch). Without it, the three READMEs say the mode is read with `wslinfo` and the pull request says it was not run on WSL.
**Options:** stub-tested only, said so in the pull request · add the host task, I have a WSL2 machine to run it on.

**Answer:**
Stub-tested only, said so in the pull request (engineer, in the conversation, 2026-11-30: "Go with your picks"; no WSL2 machine was offered).

## Notes

Calls I made without asking. Say so in an answer above if any is wrong.

- **Criterion 5 is already met on `main`.** `tests/install.test.sh:550`, `t_two_superpowers_entries_first_disabled_enables_the_first`, seeds `superpowers@a` disabled and `superpowers@b` enabled and expects `plugin enable superpowers@a --scope user`; it is listed at `:1723` and came in with #239's own pull request (0d9592f). The plan adds no test and changes no comment for it; it names the case so `/codeo:qc` can map the criterion.
- **The stale `rc` is fixed at every site, not only `:333`.** `tests/live-signal.test.sh:316`, `:324`, `:333` and `:363` all call `run_settings` inside `( … )`, so each `assert_eq "exit" 0 "$rc"` after them reads an older `rc`. Same defect, same file; `run_settings` will hand its exit out of the subshell (a file under `$scratch_root`), and each case reads that.
- **`/codeo:meta` late record.** `scripts/meta.sh:84` gets an empty line before `Captured after creation`. `tests/meta.test.sh:96-100` pins that line as line 2 and an empty line 3; it changes to empty line 2, the late line on 3, empty line 4.
- **The READMEs follow the code.** `README.md:304`, `.devcontainer/README.md:230` and `.sbx/README.md:171` each say the mirrored address is the Windows machine's "(not checked)". If Q1 chooses the probe that sentence is wrong at merge, so each gets a documentation task. #257 (wording leftovers) names none of these three sentences, so nothing is taken from it.
- **Both copies of `codeo-host.sh` change together** (`.devcontainer/` and `templates/containers/.devcontainer/`), and a `changelog.d/256.md` entry is written.
- **Shape:** one plan under `docs/plans/`, no reference doc. Small change, four independent fixes, each test-first.
- **Other workflows:** only #196 is in flight (`feat/196-own-expire-shared-environment-leases`, kbajpai, at `init`, no footprint yet, nothing changed). Nothing to compare until it plans. No exclusive resource: nothing under `skills/**` or `tests/*-skill.test.sh` is touched.

## Outcome

**Plan:** `docs/plans/2026-11-30-close-code-test-qc-leftovers-256.md`, approved by the engineer 2026-11-30, left unstaged. Shape: one plan under `docs/plans/`, no reference doc (four small independent fixes).

**Decisions.**
- Q1: `fact_lan` runs `wslinfo --networking-mode` and drops the `(WSL2 VM, <distro>)` note only when it exits 0 and prints exactly `mirrored`; a missing, failing or other answer keeps it. Rejected: conservative wording with no probe (cannot meet criterion 1), and reading `.wslconfig` through `/mnt/c` (profile path, automount, requested rather than effective mode).
- Q2: stub-tested only; the pull request says it was not run on a real WSL2 machine.
- Criterion 5 is already met by `tests/install.test.sh:550`; no task.
- The stale `rc` is fixed at all four `run_settings` call sites (`tests/live-signal.test.sh:316`, `:324`, `:333`, `:363`), not only `:333`.
- `host_memory`'s note (`.devcontainer/codeo-host.sh:207`) is unchanged: the VM's in both modes.

**Documentation moved:** the mirrored sentence in `README.md`, `.devcontainer/README.md` and `.sbx/README.md`; `changelog.d/256.md`. No `docs/` page, no wiki module.

**Intake question resolved:** how `fact_lan` can tell mirrored from NAT: `wslinfo --networking-mode` (Q1).

**Overlap:** `overlap.sh 256` printed nothing; #196 is at `init` with no footprint. No exclusive resource, no lease taken.

### Footprint

```
files:      .devcontainer/codeo-host.sh, templates/containers/.devcontainer/codeo-host.sh, scripts/meta.sh, tests/host.test.sh, tests/meta.test.sh, tests/live-signal.test.sh, README.md, .devcontainer/README.md, .sbx/README.md, changelog.d/256.md, docs/plans/2026-11-30-close-code-test-qc-leftovers-256.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-11-30 — Q1-Q2 raised · cost: codeo 1.0.14 · 2m · fable-5-2 115k in + 785k cached / 9k out
- 2026-11-30 — Q1-Q2 answered, draft written to plan-draft.md for review · cost: codeo 1.0.14 · 17m · fable-5-2 119k in + 1.1M cached / 10k out · sonnet-5-5 123k in + 314k cached / 8k out
- 2026-11-30 — planned: docs/plans/2026-11-30-close-code-test-qc-leftovers-256.md · cost: codeo 1.0.14 · 18m · fable-5-2 119k in + 1.1M cached / 10k out · sonnet-5-5 127k in + 919k cached / 12k out
