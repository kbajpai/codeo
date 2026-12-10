### Description

#325 found that running agy as a second OS user is a kernel-enforced read-only boundary for agy 1.5.27 in the dev container. Writes into the checkout, the home directory and outside the tree were denied. The scratch directory was writable, a secret file with restrictive permissions could not be read, and shell writes were denied. All of this held in both profiles: the checkout readable to that user (profile a) and the checkout unreadable to it (profile b). Nothing in codeo builds this boundary yet, so agy still runs as the engineer's own user and is given only copies.

Build it: codeo runs agy as a throwaway OS user, created for one run and removed afterwards, that can read the checkout (or not, by profile) and can write only to a scratch directory.

### Motivation / Context

- The roles in #326 (a context map at `/codeo:init`, blind spec tests and release-note drafts) need agy to read the live checkout without being able to change it. #325 recommended the second OS user for that and ranked a container with a read-only bind mount second.
- `docs/review-engine.md` Limits says agy runs as the same user with no sandbox and can read and write anything that user can. This issue is what changes that statement.

### Key Requirements

- codeo can run agy as a throwaway second OS user, with the checkout readable (profile a) or unreadable (profile b) to that user, and a scratch directory that user can write and the invoking user can read.
- agy's sign-in reaches that user for the run only. No token copy, no user, no home directory and no agy state are left behind on any exit: success, failure or interruption.
- Before running, codeo checks that the boundary is really in place: passwordless `sudo` is available, the user was created, and a write into the checkout as that user is refused. When any check fails, agy stays copy-only, as it is today, and the skill says why.
- The egress statement stays honest: this mechanism does not restrict the network, and the docs say so.
- What #325 left untested is documented as untested: hosted web sessions, macOS, and Docker's `--network none`.

### Acceptance Criteria

- [ ] A canary run against the built mechanism shows, in both profiles, that agy running as the second user cannot write into the checkout, the home directory or anywhere outside the scratch directory, and cannot read a secret file with restrictive permissions.
- [ ] The scratch directory is writable by the second user, and a file agy writes there is readable by the invoking user.
- [ ] After a run that succeeds, fails or is interrupted, no token copy, second user, its home directory or agy state remains.
- [ ] When the boundary cannot be set up (no passwordless `sudo`, the user not created, or a checkout write not refused), agy runs copy-only and the skill output says which check failed.
- [ ] `docs/review-engine.md` Limits describes the boundary as built, says the network is not restricted, and lists hosted web sessions, macOS and `--network none` as untested.

### Out of Scope

- The #326 roles themselves.
- Switching the existing agy reviews (`/codeo:qc`, `/codeo:plan`, `/codeo:issue`, `/codeo:triage`) from copies to the live checkout.
- Running whole skills on agy.
- Restricting network egress.
- A dedicated, persistent second user.
- A container-based mechanism (ranked second in #325's findings).

### Reference

- #325, findings note `docs/plans/2026-12-09-agy-read-only-boundary-325-findings.md` (Canary results, Costs, Recommendation).
- #326, the roles that need this boundary.
- `docs/review-engine.md`, Limits and Deferred work.
