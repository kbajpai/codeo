# Issue #289 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/289 |
| Branch | `fix/289-harden-codeo-update-refuse-any` |
| Owner | kbajpai |
| Updated | 2026-12-07 |

## Where this stands

Branch `fix/289-harden-codeo-update-refuse-any` cut off `main` at `c075be9`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/289 — Harden codeo update: refuse on any SHA256SUMS fetch failure but 404, stop running the current directory's script, add timeouts |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/289-harden-codeo-update-refuse-any` off `main` at `c075be9` |
| Board | Ready → In progress |

**Problem.** `codeo update` installs files it did not verify and can run a script from the current directory. Any failure fetching `SHA256SUMS` (5xx, timeout) is read as "none published", so the update installs unverified; the plugin-version line runs `.devcontainer/scripts/codeo-root.sh` from the current directory, `--check` included. Also: no `curl` timeouts, a Ctrl-C in the final `mv` exits 1, `--check` misses a missing or stale completion file, the `CODEO_RAW_URL` branch behaviour is undecided, and two doc wording defects remain from #262.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With the `SHA256SUMS` fetch returning 404, `codeo update` proceeds with the note; returning 500 or timing out, it exits non-zero with "nothing changed" and installs nothing.
- [ ] `codeo update` and `codeo update --check`, run from a directory holding a `.devcontainer/scripts/codeo-root.sh`, never execute that file.
- [ ] A fetch that hangs ends within the timeout.
- [ ] A signal during the last `mv` leaves every installed file unchanged and exits 130.
- [ ] `--check` exits 100 when a completion file is missing or stale.
- [ ] `docs/updating.md` and `changelog.d/262.md` no longer contain the two wording defects above.
- [ ] The documented behaviour of `CODEO_RAW_URL` matches what the code does for a branch.
- [ ] The suite passes.

**Out of scope.** Concurrent `codeo update` runs, signing `SHA256SUMS`, pre-release tags for `--version`, symlinked installed scripts (all set aside by #262's reviewer).

**Open at intake.** Nothing.

**Adopted.** `.codeo/289/issue.md`, from `codeo/intake`.

## Log

- 2026-12-07 — initialized: branch fix/289-harden-codeo-update-refuse-any off main at c075be9 · cost: codeo 1.1.0 · 1m · sonnet-5-5 21k in + 1.1M cached / 5k out
