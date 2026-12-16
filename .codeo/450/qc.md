# Issue #450 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/450 |
| Branch | `chore/450-release-v1-2-0-once` |
| Owner | kbajpai |
| Updated | 2026-12-16 |

## Where this stands

Round 1 graded the branch at `26fa1f0` and sends it back to `/codeo:implement`: one blocking finding (F1, the `Shared state:` line of `changelog.d/359.md` omits a Log-line convention that `scripts/clock.sh run` reads back) and one cheap non-blocking documentation fix (F2) to make in the same round. The build and the whole suite pass. Criteria 3 and 5-8 belong to the release pull request and to `publish`, which come after the merge.

## Questions

None.

## Notes

- 2026-12-16 — promised, not filed (for `/codeo:triage`): `changelog.d/405.md` does not say that the seed overlays `.codeo/overlays/init.md` (the `home-launch: left to the caller` handling under `codeo go`) and `close.md` (`codeo done`) changed and that `containers.sh --force` does not refresh seeds, so a project that bumps keeps the old text, as `changelog.d/379.md` says for `devcontainer.json` (the reviewer's finding; not re-checked in this pass).
- 2026-12-16 — promised, not filed: the shared `Safe to bump mid-workflow:` clause says `codeo update` on every pool host, while `docs/updating.md` has every project with containers run `codeo update` on the host after a plugin update, so a single-host reader may skip it; true but narrower than the code.

## Outcome

### Round 1 — 2026-12-16

Graded base: 9c30fbf5a2b9c96ca54974d2e3945af4f67bb971

Sync: `sync-main: the branch already contains origin/main` (exit 0, no `Behind:` line). `overlap.sh 450` and `overlap.sh --outside 450`: no output, exit 0.

**Scope.** `git diff origin/main...HEAD --shortstat`: 33 files changed, 429 insertions(+), 61 deletions(-). `scope.sh origin/main HEAD`: `suite.shell=true` (every path is "unclassified" by the suite's globs: `changelog.d/**` and `.codeo/**`, plus the docs and test files; the suite is needed).

**Build.** The `shell` suite's build is `true`; it exited 0.

**Suite.** `bash tests/run.sh` on HEAD `26fa1f0`: `all cases passed`, exit 0. `bash tools/pins.sh check`: exit 0. `gh issue view 402`: `CLOSED 2026-12-16T16:34:54Z`; `gh pr view 449`: `MERGED 2026-12-16T16:34:52Z`. `git ls-remote --tags origin v1.2.0`: no output (no tag yet).

| Criterion | Verdict | Settled by |
|---|---|---|
| #402 (PR #449) is merged and closed before the release pull request opens | met — #402 `CLOSED`, PR #449 `MERGED`, both on 2026-12-16 before any release branch exists | `gh issue view 402`, `gh pr view 449` |
| `bash tools/pins.sh check` passes | met — exit 0 on this tree; plan Task 9 repeats it on the release worktree after `refresh` | `bash tools/pins.sh check` |
| The `release/v1.2.0` pull request is merged: versions, `plugin.ref`, changelog section from the fragments, fragments removed, `SHA256SUMS` | not yet checkable — the release pull request is plan Task 9; a scratch `assemble` shows the section it will contain, and F1 says one header line understates it | `tools/changelog.sh assemble v1.2.0 2026-12-16` on a copy |
| `README.md` and `docs/` match what v1.2.0 does | not met — F2 (`docs/setting-up.md:83`) | independent review, each finding checked here against the file |
| `bash tools/release.sh publish v1.2.0` completes | not yet checkable — `publish` is the engineer's, after the merge (plan Task 11); the suite on a prepared release commit passed in `/codeo:implement` and the host-launch cases that failed there are fixed (`tests/host-launch.test.sh`) | — |
| `git ls-remote --tags origin` lists `v1.2.0` at the release commit | not yet checkable — no tag yet (plan Task 12) | — |
| `gh release view v1.2.0` shows the release built from the changelog section, with `SHA256SUMS` | not yet checkable — no release yet (plan Task 12) | — |
| After a rebuild the installed codeo command and plugin report `1.2.0` | not yet checkable — after the release (plan Task 13) | — |

**Documentation check.** The four pages the plan named carry their hunks, and the claims were checked against the code: `scripts/doctor.sh:935-948` (`git-identity` between `deps` and `overlays`), `:263` (`host-service`), the transcript block counts 30 lines; `codeo open` against `.devcontainer/README.md:220`; `docs/uninstalling.md` against `install.sh` (`${CODEO_HOME:-$HOME/codeo}`, six scripts, `--cli-only`). No wiki module is configured. One sentence is not exact (F2). No changed line talks about the issue or says "now".

**Findings** (each checked against the file in this pass):

- **F1 — blocking — `/codeo:implement`'s.** `changelog.d/359.md:2`: `Shared state: new record file under the git common directory` omits the Log-line convention #359 adds. A dossier Log line's cost part may carry `agy <model> <in> in + <cached> cached / <out> out (…)` groups (`docs/dossier.md:295`); `scripts/clock.sh run` reads them back (`scripts/clock.sh:133-155`), adds the tokens of a line that has no clock and only agy groups to its step and the Total, and `--json` gains `agyLines` (`scripts/clock.sh:39,205`); init's context-map line now carries only agy groups (`usage.sh init --agy-only`). `docs/release-checklist.md` has the `Shared state:` line name every convention a script reads back, and the issue asks for it checked for everything merged since v1.1.0. Task 2's step 1 of the plan told the implementer to read the dossier diff since v1.1.1; the Log-line convention is in it and was missed. A project mid-workflow keeps working (older lines read as before), so the harm is an understated release note. Fix: extend `359.md`'s `Shared state:` line to name the agy groups in a Log line's cost part, that `clock.sh run` counts them for a line with no clock, the `agyLines` count in the clock comment, and that a line without them reads as before.
- **F2 — non-blocking — `/codeo:implement`'s.** `docs/setting-up.md:83` says the `agy` row's installed, signed-in and model facts "are reported and stay `ok`". `scripts/doctor.sh:1039` reports `unverified` when sign-in cannot be read, which the `--markdown` table this paragraph describes shows as ⚠️ (`doctor.sh:13-14`; `docs/troubleshooting.md:448` says so); only the plain form prints it as `ok`. Fix: say the row is ✅ for `sign-in yes` or `sign-in no` and ⚠️ when the sign-in cannot be verified. Worth fixing in the same round.
- Noted, not findings (non-blocking, recorded under `## Notes` as promises, no issue filed): the `405.md` seed-overlay note, and the `every pool host` wording of the shared `Safe to bump` clause.

Declined to judge (the reviewer's list, adopted): changelog bullet wording beyond the header lines; `.devcontainer/README.md` "Attach to the new container" and `docs/skills-inventory.md:3` (the plan deferred both to triage); `docs/setting-up.md:121` and `docs/container-templates.md:38` naming `codeo rm <N>` (partly true: a stash still prints it); plan Part 2; `docs/release-checklist.md` and `tools/release.sh` (out of scope).

#### Review

The independent review ran on `opus` (the config's `models.reviewer`), given the criteria verbatim and a one-line description, never the plan or `implement.md`. It assembled the changelog on a copy, found every fragment parsing, no instruction lost from `Safe to bump mid-workflow:` besides template revision numbers, ran `tests/host-launch.test.sh` on the branch and on an assembled tree (both `all cases passed`), and found no other test that needs a fragment on the release commit. Its verdict was "With fixes": F1 and F2 above, plus the two noted items.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-16 — qc round 1: back to implement (F1 blocking) · cost: codeo 1.1.1 · 10m · opus-5-5 400k in + 5.1M cached / 22k out · sonnet-5-5 43k in + 1.4M cached / 8k out · time: model 6m12s · tools 4m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m22s · on linux-x86_64
