# Issue #256 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/256 |
| Branch | `fix/256-close-239-243-code-test` |
| Owner | kbajpai |
| Updated | 2026-11-30 |

## Where this stands

Branch `fix/256-close-239-243-code-test` cut off `main` at f8d43bc and pushed. Nothing is open. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-11-30 — started by the engineer's `/codeo:init` command after the card was marked Ready by `/codeo:triage`; nothing in this file is open.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/256 — Close the #239 and #243 code and test QC leftovers: WSL2 LAN note, meta paragraph, two test gaps |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/256-close-239-243-code-test` off `main` at f8d43bc |
| Board | Ready → In progress |

**Problem.** Four non-blocking QC findings from #239 and #243 were accepted and never filed: `fact_lan` labels every WSL2 `lan_ip` as the VM's even under mirrored networking, `/codeo:meta` prints a late record's heading and its `Captured after creation` line with no blank line between them, `tests/live-signal.test.sh:333-334` asserts an exit code from a stale `rc`, and the "`install` enables the first" half of the `session-start.sh` comment has no test. Fix all four.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A test with a mirrored-networking WSL2 fixture shows `lan_ip` without the `(WSL2 VM, …)` note; a NAT fixture shows it.
- [ ] `bash tests/run.sh` passes, including the template-equals-own-copy check.
- [ ] The text `/codeo:meta` prints for a late record has an empty line between the heading and `Captured after creation: yes — …`, asserted by a test.
- [ ] Changing the case at `tests/live-signal.test.sh:333` so the command exits non-zero makes that test fail.
- [ ] `tests/install.test.sh` has a case for two `superpowers@*` entries with the first disabled, or `session-start.sh:5-6` no longer claims behavior that no test covers.

**Out of scope.** The documentation wording leftovers (#257). The `lan_note` call at `.devcontainer/codeo-host.sh:207`, which belongs to `host_memory`. Any other `fact_*` change.

**Open at intake.** How `fact_lan` can tell mirrored from NAT networking from inside WSL2 (the setting lives in the Windows `.wslconfig`) is unknown; `/codeo:plan` decides, and a conservative wording is acceptable if no reliable read exists.

## Log

- 2026-11-30 — initialized: branch fix/256-close-239-243-code-test off main at f8d43bc · cost: unavailable
