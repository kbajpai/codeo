# Issue #345 — issue

### Q1. Consolidated from triage run 2026-12-10 — file as drafted?
Filed from `/codeo:triage` findings; the engineer approved all four drafts at the review gate (consolidated A-D).
**Answer:** approved, filed as #345: Fix the leftovers from the container owner and lease work (#290)

## Draft

### Description

Four small defects found while building #290:

1. `hooks/subagent-model.sh` exits non-zero when `jq` is missing. Claude Code treats that as a non-blocking error, so the hook fails open with no notice and the subagent model pin silently does not apply.
2. A foreign or unlabelled legacy-named `codeo-N` container is hidden from `codeo list` and from `rm` and `shell` kind detection. They say "no container found" while `codeo issue N` refuses with the owner's name.
3. `cmd_rm` runs `container_check` before `rm_volume_gate` (`templates/containers/.devcontainer/codeo`, near lines 1963 and 2020). A refused `rm` has already restarted or started the container, which ends a shell or agent session, and the message still says nothing was touched.
4. `not_holder_line` in `scripts/intake.sh` says "take it over with steal" for an old lease held by another login, and `check_volume` words the caller's own volume of another repository as "ask <you>".

### Motivation / Context

Found by `/codeo:qc` and the implementation of #290 and left unfiled. Item 1 weakens a cost control silently; item 3 ends a live session on a refused command.

### Key Requirements

- The hook reports a missing `jq` instead of failing open silently.
- `list`, `rm` and `shell` agree with `codeo issue N` about a legacy-named container held by someone else.
- A refused `rm` leaves the container as it was, and its message is true.
- The two wordings in item 4 say who holds what.

### Acceptance Criteria

- [ ] A missing `jq` is reported by the hook.
- [ ] `list`, `rm` and `shell` agree with `codeo issue N` for a legacy-named container held by someone else.
- [ ] A refused `rm` does not start or restart a container.
- [ ] The lease and volume messages in item 4 name the right holder.

### Out of Scope

`scripts/doctor.sh` judging `/.github/` through sample files (accepted from the base version).

### Reference

`.codeo/done/290/qc.md` (F1, F8), `.codeo/done/290/implement.md`

## Outcome
Filed as #345, board Backlog.

## Log
2026-12-10 — filed #345
