### Description

`codeo serve authorize` refuses a host that has no login recorded in `serve.conf`, but the README describes enrolling a pool host that has no service of its own.

**Observed:** on a machine with no `serve.conf` login, `authorize` writes nothing and exits 1 with `serve: no login recorded: run codeo serve install` (`request_login`, `.devcontainer/codeo-serve.sh:631`, asserted by `tests/serve.test.sh:1003`). The code comment says only `install` writes `owner=`, because `authorize` runs over a non-interactive ssh login where `gh` may not answer.

**Documented:** `.devcontainer/README.md:488-490` talks about "a machine that was only authorized (a pool host with no service of its own)" and says a pool host should not also run `install`. A reader enrolling a pool host from that text hits the refusal, and following the refusal's advice (`install`) is what the README says not to do.

### Motivation / Context

Found by `/codeo:triage` (run 2026-12-06.kbajpai.2, Q4) in the #286 QC notes. It is a contradiction between documented and actual behaviour in a setup path, so it needs a decision, not just a wording fix.

### Key Requirements

- Decide which is right: `authorize` accepts a host with no recorded login, or the README says a login must be recorded first. Either way the code, the README, the man page and the test agree afterwards.
- If `authorize` accepts such a host, it must still say whose containers the host serves, since `owner=` comes from the recorded login.
- The refusal message, if kept, must not send the reader to a step the README says to avoid.

### Acceptance Criteria
- [ ] A reader following `.devcontainer/README.md` to enrol a pool host reaches a working host, or the README states the login prerequisite before the step that needs it.
- [ ] The behaviour of `authorize` on a host with no recorded login is covered by a test that matches the documented behaviour.
- [ ] The README, the man page and the `authorize` help say the same thing.

### Out of Scope
- Redesigning how pool hosts are enrolled beyond this one case.
- The other `authorize` and pool fixes already in #291.

### Open questions
- Which outcome is right? Not decided here; `/codeo:plan` decides.

### Reference
- `.devcontainer/codeo-serve.sh:631`, `tests/serve.test.sh:1003`, `.devcontainer/README.md:488-490`
- `.codeo/done/286/qc.md`
- Triage run `.codeo/intake/triage/2026-12-06.kbajpai.2.md`, Q4
- Related: #291
