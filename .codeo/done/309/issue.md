# Issue #309 — issue

Filed as #309 on 2026-12-07 from triage run 2026-12-07.kbajpai Q6 (scope: all of F13, F16–F21; priority low, per the engineer's "go with your picks"); body as filed:

### Description

#298's QC recorded non-blocking wording notes that the round fixes did not take. Each is a doc sentence that is incomplete or slightly wrong against the code; none changes behaviour.

### Motivation / Context

`close.md` for #298 says "wording notes F13 and F16-F21 are recorded in `qc.md` for a follow-up issue". Without an issue they are out of sight once the dossier is archived.

### Key Requirements

- F13/F16: `docs/troubleshooting.md:58` names the message prefixes completely: `home`, `issue` and `shell` print `codeo-container: cannot tell who you are`; `rm <N>` and `shell <N>` with a non-empty `pool.conf` print `pool:` (`codeo-pool.sh:414`). The rewrite is checked against `pool_holder`, which swallows a holder failure in several branches (`.devcontainer/codeo:1243-1250`).
- F17: the `issue` qualifier ("does not ask when `codeo default sandbox` saved the sandbox") is exact when `--container` is passed, and `home`, `issue` and `shell` are said to fail on a missing `docker` before asking `gh`; or the plan records that the looseness is accepted.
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

- `.codeo/done/298/qc.md` (F13, F16–F21) and `.codeo/done/298/implement.md` (rounds 4–6, "left for a later issue"); `.codeo/done/298/close.md` ("wording notes F13 and F16-F21 are recorded in `qc.md` for a follow-up issue").
- Triage run `.codeo/intake/triage/2026-12-07.kbajpai.md`, Q6.
- Related: #298 (merged as #306), #301.
