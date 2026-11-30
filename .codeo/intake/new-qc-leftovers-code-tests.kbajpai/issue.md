# Issue (draft) — Close the #239 and #243 code and test QC leftovers: WSL2 LAN note, meta paragraph, two test gaps

## Questions

### Q1 — Approve the draft below (title, body, labels, priority)?
**What:** the engineer asked for the triage items 1-5 to be consolidated into as few issues as possible; this is issue A (code and tests). Documentation wording is issue B, filed separately.
**Why it matters:** filing is visible to every engineer.
**Options:** approve · change (say what) · reject

**Answer:**

## Draft

**Title:** Close the #239 and #243 code and test QC leftovers: WSL2 LAN note, meta paragraph, two test gaps

**Labels:** `bug`. **Priority:** `priority: low` — rubric line "polish, cleanup, or a follow-up nobody is waiting on". **Issue Type:** none (the repository has no Issue Types).

### Description

Four small defects found as non-blocking `/codeo:qc` findings on #239 and #243 were accepted for those pull requests and never filed. Each is real on `main` today. Fix all four together.

### Motivation / Context

- **WSL2 LAN note.** In `fact_lan` (`.devcontainer/codeo-host.sh:363`, and the same line in `templates/containers/.devcontainer/codeo-host.sh:363`) every WSL2 `lan_ip` gets `(WSL2 VM, <distro>)` appended, while the three READMEs say that under `networkingMode=mirrored` the address is the Windows machine's. `/codeo:meta` can therefore say the LAN IP belongs to the VM when it does not. (#239 QC F3, accepted there because the engineer chose a wording-only change.)
- **`/codeo:meta` paragraph.** On a late record `scripts/meta.sh:83-84` prints the heading and the `Captured after creation: yes — …` line on adjacent lines with no blank line, so a Markdown renderer merges them into one paragraph. (#243 QC F5, present before #243.)
- **Stale exit assertion.** `tests/live-signal.test.sh:333-334`: `run_settings` runs in a subshell, so `assert_eq "exit" 0 "$rc"` reads the value an earlier case left in `rc` and can pass without testing anything. (#239 QC F4, accepted every round.)
- **Untested comment half.** `.claude/hooks/session-start.sh:5-6` says that with two `superpowers@*` entries, the first disabled, the hook skips and `install` enables the first. `tests/install.test.sh` pins only the hook half. (#239 QC F8.)

### Key Requirements

- Under mirrored WSL2 networking `lan_ip` carries no "WSL2 VM" note; under NAT networking it keeps the note. The repository's own `codeo-host.sh` and the template copy stay identical.
- A late `/codeo:meta` record prints a blank line between the heading and the `Captured after creation` line.
- The live-signal test's exit assertion reads the exit of the case it sits in.
- A test pins the "`install` enables the first" half of the `session-start.sh` comment, or the comment is changed to say only what is tested.

### Acceptance Criteria

- [ ] A test with a mirrored-networking WSL2 fixture shows `lan_ip` without the `(WSL2 VM, …)` note; a NAT fixture shows it.
- [ ] `bash tests/run.sh` passes, including the template-equals-own-copy check.
- [ ] The text `/codeo:meta` prints for a late record has an empty line between the heading and `Captured after creation: yes — …`, asserted by a test.
- [ ] Changing the case at `tests/live-signal.test.sh:333` so the command exits non-zero makes that test fail.
- [ ] `tests/install.test.sh` has a case for two `superpowers@*` entries with the first disabled, or `session-start.sh:5-6` no longer claims behavior that no test covers.

### Out of Scope

- The documentation wording leftovers (issue B).
- The `lan_note "WSL2 VM, …"` call at `.devcontainer/codeo-host.sh:207`, which belongs to `host_memory`, not to `lan_ip`.
- Any other `fact_*` change.

### Open questions

- How `fact_lan` can tell mirrored from NAT networking from inside the WSL2 distro (the setting lives in the Windows `.wslconfig`). Nobody has shown a way yet; `/codeo:plan` decides, and a conservative answer (say "address may be the Windows machine's") is acceptable if no reliable read exists.

### Reference

- `.codeo/done/239/qc.md` (F3, F4, F8), `.codeo/done/243/qc.md` (F5); triage run `.codeo/intake/triage/2026-11-30.kbajpai.2.md` Q1, Q2, Q5.
