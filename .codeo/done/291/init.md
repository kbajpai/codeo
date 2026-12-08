# Issue #291 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/291 |
| Branch | `fix/291-fix-open-findings-host-launch` |
| Owner | kbajpai |
| Updated | 2026-12-08 |

## Where this stands

Branch `fix/291-fix-open-findings-host-launch` cut off `main` at `0cded90d491a89efcf5a0f5d62c68726da52443b`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/291 — Fix the open findings of the host launch service and the host pool (#267, #268) |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/291-fix-open-findings-host-launch` off `main` at `0cded90` |
| Board | Ready → In progress |

**Problem.** The host launch service (#267) and the host pool (#268) shipped with QC findings left open, two rated Important: no automated test that a caller without the key is refused (#267 F34), and a hang when a pool host's sshd answers but its Docker does not (#268 F39). The rest are bugs in key handling (`drop_line` on a symlinked `authorized_keys`, same-codename installs with different `CODEO_HOME` sharing a volume or key), a race between concurrent `start` requests, ownership and legacy-name lookup that disagree between `local_has`, `codeo` and `holds`, and wrong docs and tests. The issue lists them by finding number; `/codeo:plan` may split it into a #267 half and a #268 half.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A pool host whose Docker never answers is abandoned within a stated timeout, and the start continues with the next host.
- [ ] A test refuses a caller without the key.
- [ ] `drop_line` on a symlinked `authorized_keys` leaves the symlink in place.
- [ ] Two same-codename installs with different `CODEO_HOME` keep separate keys.
- [ ] `codeo rm N` for a container held here and for one on a pool host reaches the right holder, including a legacy-named one.
- [ ] The doc corrections listed are made and `bash tests/run.sh` passes on a host without `hostname` and `pgrep`.

**Out of scope.** The live checks on a real Linux, macOS and WSL2 host (tracked in the live-checks issue filed alongside this one). Non-atomic `write_conf`, no lock on concurrent `add`, and sequential `status` calls (deliberately left in #268's task reviews).

**Open at intake.** Decisions the issue leaves to the work: the key line's `from=<docker bridge subnet>` restriction (F4), the hard-coded `chown 1000:1000` against `USER_UID` (#267 round 1 F8), and whether `lock_taken` should check that `.codeo/active` names issue N (round 1 F9).

**Adopted.** `.codeo/291/issue.md`, from `codeo/intake`.

**Footprint note (for `/codeo:plan`).** Sources for the findings: `origin/main:.codeo/done/267/{qc,implement}.md` and `.codeo/done/268/{qc,implement,close}.md`. No other workflow is in flight and no lease is held or awaited.

## Notes

- 2026-12-08 — approved by the engineer at the review gate ("Approved")

## Log

- 2026-12-08 — initialized: branch fix/291-fix-open-findings-host-launch off main at 0cded90 · cost: unavailable
