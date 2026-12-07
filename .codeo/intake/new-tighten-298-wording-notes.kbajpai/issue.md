# Issue draft — Tighten the wording notes left over from the #298 doc corrections

| | |
|---|---|
| Draft | tighten-298-wording-notes |
| Updated | 2026-12-07 |

## Where this stands

Drafted from `.codeo/done/298/qc.md` (branch `docs/298-correct-stale-doc-statements-left`): the non-blocking wording notes F13 and F16–F21, which `close.md` records "for a follow-up issue". No existing issue covers them (searched "wording", "298"). Two questions open; the draft below is ready for the gate once they are answered.

## Questions

### Q1 — Which notes belong in the issue?
All eight are non-blocking and wording-only. F13/F16 are one sentence (`docs/troubleshooting.md:58`, the `pool:` and `codeo-container:` prefixes) and need a verified rewrite because `pool_holder` swallows holder failures (`.devcontainer/codeo:1243-1250`). F17 is a qualifier the reviewer thought unlikely to mislead.
Options: (a) all of F13, F16–F21 (recommended); (b) all but F17; (c) only F18–F21, the ones with a ready wording.
**Answer.**

### Q2 — Priority
`issue.priority` is on. Proposed `priority: low` — rubric line "polish, cleanup, or a follow-up nobody is waiting on". Agree?
**Answer.**

## Draft

**Title:** Tighten the wording notes left over from the #298 doc corrections

**Labels:** `documentation` if it exists, else none · **Priority:** `priority: low` · **Type:** none (repository has no Issue Types)

### Description

#298's QC recorded non-blocking wording notes that the round fixes did not take. Each is a doc sentence that is incomplete or slightly wrong against the code; none changes behaviour.

### Motivation / Context

`close.md` for #298 says "wording notes F13 and F16-F21 are recorded in `qc.md` for a follow-up issue". Without an issue they are out of sight once the dossier is archived.

### Key Requirements

- F13/F16: `docs/troubleshooting.md:58` names the message prefixes completely: `home`, `issue` and `shell` print `codeo-container: cannot tell who you are`; `rm <N>` and `shell <N>` with a non-empty `pool.conf` print `pool:` (`codeo-pool.sh:414`). The rewrite is checked against `pool_holder`, which swallows a holder failure in several branches (`.devcontainer/codeo:1243-1250`).
- F17: the `issue` qualifier ("does not ask when `codeo default sandbox` saved the sandbox") is exact when `--container` is passed, and says that `home`, `issue` and `shell` fail on a missing `docker` before asking `gh`, or the doc accepts the looseness.
- F18: the race Fix bullet in `docs/troubleshooting.md` qualifies the lost-checkout resume with "when you are the issue's assignee"; anyone else is stopped at `/codeo:init` step 3, naming the assignee.
- F19: the `--claimed` bullet says the second `/codeo:init` stops, without "at the same line, whoever runs it"; another assignee stops at step 3 with a different line.
- F20: `docs/setting-up.md` step 3 says `serve check` prints a login line only when the login is missing or differs (`codeo-serve.sh:702-709`).
- F21: the README and `docs/quickstart.md` say what `serve uninstall` leaves: the volume and `serve.known_hosts` (`codeo-serve.sh:672-689`).

### Acceptance Criteria

- [ ] Each sentence named above reads correctly against the code it describes, with the code location checked.
- [ ] No behaviour changes; only docs, the man page template if it carries the sentence, and any test that pins a changed sentence.
- [ ] `bash tests/run.sh` passes apart from failures that exist on the base commit.

### Out of Scope

- Changing how `pool_holder` or the `die` prefixes behave.
- The `init.test.sh` host-image failure (F4 of #298).
- The #298 items already fixed.

### Reference

- `.codeo/done/298/qc.md` (F13, F16–F21), `.codeo/done/298/implement.md` (rounds 4–6, "left for a later issue"), `.codeo/done/298/close.md`
- Related: #298, #301
