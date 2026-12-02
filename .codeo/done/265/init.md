# Issue #265 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/265 |
| Branch | `feat/265-add-release-script-that-bumps` |
| Owner | kbajpai |
| Updated | 2026-12-01 |

## Where this stands

Branch `feat/265-add-release-script-that-bumps` cut off `main` at `91240f96ec673f35331f3c3a67d016e929b3f1b7`. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container. #259 (template stamps and the `containers` check) and #261 (README) are in flight; the script's template-stamp step relies on #259's stamp format, so `/codeo:plan` should check that overlap and decide whether the stamp step waits for #259.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/265 — Add a release script that bumps the version, plugin.ref and template stamps and publishes SHA256SUMS |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/265-add-release-script-that-bumps` off `main` at `91240f96ec673f35331f3c3a67d016e929b3f1b7` |
| Board | Ready → In progress |

**Problem.** A release needs several coordinated edits by hand, and a missed one causes version skew (#259). One script should bump the version, `plugin.ref` and the template stamps together, publish a `SHA256SUMS` file with the release (for the checksum check in #260), and check that the `containers` check is green after the bump.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A release run produces the tag, `SHA256SUMS` and the `plugin.ref` bump in one PR.
- [ ] `SHA256SUMS` verifies against the released files.
- [ ] It refuses when the version and `plugin.ref` disagree.

**Out of scope.** None stated in the issue.

**Open at intake.** None. (How the stamps are encoded depends on #259's design, and which files `SHA256SUMS` covers is `/codeo:plan`'s call.)

## Log

- 2026-12-01 — initialized: branch `feat/265-add-release-script-that-bumps` off `main` at `91240f96ec673f35331f3c3a67d016e929b3f1b7` · cost: unavailable
