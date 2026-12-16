# Issue #450 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/450 |
| Branch | `chore/450-release-v1-2-0-once` |
| Owner | kbajpai |
| Updated | 2026-12-16 |

## Where this stands

Round 6 graded the branch at `63b4706` and is clear: F12 is fixed, the build and the whole suite pass, and no blocking finding remains. The release-time criteria (3 and 5 to 8) are for the release pull request and `publish`, after the merge. Round 5 graded the branch at `5addf33`: round 4's F10 and F11 are fixed, the build and the whole suite pass, and one blocking finding remains (F12, the shared `Safe to bump` step in five fragments omits the commit and push that `codeo update` depends on in an adopted project). Round 4 graded the branch at `667bf0b`: round 3's F6 to F9 are fixed, the build and the whole suite pass, and one blocking finding remains (F10, `changelog.d/381.md` names `codeo serve add` without its arguments) with one cheap wording fix (F11) for the same round. Round 3 graded the branch at `7351edc`: round 2's F3, F4 and F5 are fixed, the build and the whole suite pass, and two blocking documentation findings remain (F6, `docs/setting-up.md:79` misstates `doctor.sh`'s arguments; F7, the `codeo open` sentences omit the pool-host refusal) with two cheap fixes (F8, F9) for the same round. Round 2 graded the branch at `b7cdaf8`: round 1's F1 and F2 are fixed, the build and the whole suite pass, and one blocking finding remains (F3, `changelog.d/381.md` tells Mac workers to run `codeo serve install`, which a worker refuses) with two cheap documentation fixes (F4, F5) for the same round. Round 1 graded the branch at `26fa1f0` and sent it back to `/codeo:implement`: one blocking finding (F1, the `Shared state:` line of `changelog.d/359.md` omits a Log-line convention that `scripts/clock.sh run` reads back) and one cheap non-blocking documentation fix (F2) to make in the same round. The build and the whole suite pass. Criteria 3 and 5-8 belong to the release pull request and to `publish`, which come after the merge.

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

### Round 2 — 2026-12-16

Graded base: 9c30fbf5a2b9c96ca54974d2e3945af4f67bb971

Sync: `sync-main: the branch already contains origin/main` (exit 0, no `Behind:` line). `overlap.sh 450` and `overlap.sh --outside 450`: no output, exit 0.

**Scope.** `git diff origin/main...HEAD --shortstat`: 34 files changed, 509 insertions(+), 62 deletions(-). `scope.sh origin/main HEAD`: `suite.shell=true`.

**Build.** The `shell` suite's build is `true`; it exited 0.

**Suite.** `bash tests/run.sh` on HEAD `b7cdaf8`: `all cases passed`, `suite exit=0`. `bash tools/pins.sh check`: exit 0. `gh issue view 402`: `CLOSED`. `git ls-remote --tags origin v1.2.0`: no output.

| Criterion | Verdict | Settled by |
|---|---|---|
| #402 (PR #449) is merged and closed before the release pull request opens | met — #402 `CLOSED` (PR #449 merged, round 1 evidence unchanged) | `gh issue view 402` |
| `bash tools/pins.sh check` passes | met — exit 0 | `bash tools/pins.sh check` |
| The `release/v1.2.0` pull request is merged: versions, `plugin.ref`, changelog section, fragments removed, `SHA256SUMS` | not yet checkable — plan Task 9; the assembled section is what F3 concerns | `tools/changelog.sh assemble v1.2.0 2026-12-16` on a copy (reviewer) |
| `README.md` and `docs/` match what v1.2.0 does | not met — F4 (`docs/uninstalling.md:55`) says less than the code does; round 1's F2 is fixed | reviewer, each finding checked here against the file |
| `bash tools/release.sh publish v1.2.0` completes | not yet checkable — the engineer's, after the merge (plan Task 11); the suite passes on this tree and, per the reviewer, `tests/host-launch.test.sh` passes on an assembled tree | — |
| `git ls-remote --tags origin` lists `v1.2.0` at the release commit | not yet checkable — no tag yet (plan Task 12) | — |
| `gh release view v1.2.0` shows the release built from the changelog section, with `SHA256SUMS` | not yet checkable — no release yet (plan Task 12) | — |
| After a rebuild the installed codeo command and plugin report `1.2.0` | not yet checkable — after the release (plan Task 13) | — |

**Documentation check.** Round 1's F2 fix is in (`docs/setting-up.md` says ✅ for `sign-in yes` or `sign-in no`, ⚠️ when it cannot be verified, matching `scripts/doctor.sh:1039`). The `codeo open` sentences match `cmd_open`. One sentence says less than the code does (F4), one hand-edit instruction is wider than its need (F5).

**Findings:**

- F1 (blocking in round 1) — fixed by 317a8fc: `changelog.d/359.md` now names the agy Log-line groups, `clock.sh run` counting them and `agyLines`. F2 (non-blocking in round 1) — fixed by 4216040.
- **F3 — blocking — `/codeo:implement`'s.** `changelog.d/381.md:2`: the bump step `run codeo serve install on every Mac pool host after codeo update` is false for an enrolled worker. `templates/containers/.devcontainer/codeo-serve.sh:877` makes `cmd_install` refuse on a worker with a name (`this host is a worker (<name>) of another controller's pool: run codeo serve remove <name> on that controller, or codeo serve uninstall here, before codeo serve install`), and `serve check` gives the worker's real fix (`codeo-serve.sh:1226`: `codeo serve uninstall` here, then `codeo serve remove <name>` and `codeo serve add` on the controller); `codeo-pool.sh:402` makes `add` refuse a name already in the pool. The plan kept the step as written and named no wording, so the fix needs no plan change. Fix: say what a Mac controller runs and what each Mac worker runs, in one clause beginning `yes, with a step:`.
- **F4 — non-blocking — `/codeo:implement`'s.** `docs/uninstalling.md:55`: `the six scripts install.sh writes there (a project's own command keeps its scripts and sandbox clones in ~/<codename> instead)` reads as if codeo's own command keeps only six scripts in `~/codeo`; `templates/containers/.devcontainer/codeo:169` shows `CODEO_HOME` also holds the sandbox clones, and `:181` `serve.conf` and `pool.conf`. Fix: say `${CODEO_HOME:-~/codeo}` holds the six scripts and the command's sandbox clones (`~/<codename>` for a project's own command).
- **F5 — non-blocking — `/codeo:implement`'s.** `docs/quickstart.md:146` tells every reader to add `Google.google-antigravity` to a project's `devcontainer.json` by hand, but `.devcontainer/devcontainer.json:21` and the seed `templates/containers/.devcontainer/devcontainer.json:21` already list it; only a `devcontainer.json` written before this release needs the edit. Fix: narrow the sentence to such a project.
- Nit (not blocking, no route): `tests/host-launch.test.sh:616-620` and `:715-719` hand-write an if/else where `CONTRIBUTING.md:75` prefers `bash tools/changelog.sh cat`; it works on both trees.
- Noted again, unchanged under `## Notes`: the `405.md` seed-overlay note and the `every pool host` wording (the reviewer reads it the same way, suggesting `every host that runs codeo, each pool host included`).

Declined to judge (the reviewer's list, adopted): criteria 1-3 and 5-8 as engineer steps after this branch; `docs/release-checklist.md` and `tools/release.sh`; the next `assemble` needing a `Config schema:` fragment (documented in `CONTRIBUTING.md:77`); not listing seed-overlay changes as a bump step; fragment bullet wording beyond the header lines; `.codeo/450/` and `docs/plans/`; pages this diff did not touch beyond a spot check.

#### Review

The independent review ran on `opus`, given the criteria verbatim and a one-line description. It assembled the changelog on a copy (exit 0, every fragment parsing), checked every new `Shared state:` clause against the code (359, 377, 381, 382, 416 true), and found no other test that reads a fragment a release commit lacks. Its verdict was "With fixes": F3 Important, F4 and F5 minor.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-16

Graded base: 9c30fbf5a2b9c96ca54974d2e3945af4f67bb971

Sync: `sync-main: the branch already contains origin/main` (exit 0, no `Behind:` line). `overlap.sh 450` and `overlap.sh --outside 450`: no output, exit 0.

**Scope.** `git diff origin/main...HEAD --shortstat`: 34 files changed, 566 insertions(+), 62 deletions(-). `scope.sh origin/main HEAD`: `suite.shell=true`.

**Build.** The `shell` suite's build is `true`; it exited 0.

**Suite.** `bash tests/run.sh` on HEAD `7351edc`: `all cases passed`, `suite exit=0`. `bash tools/pins.sh check`: exit 0. `gh issue view 402`: `CLOSED`. `git ls-remote --tags origin v1.2.0`: no output.

| Criterion | Verdict | Settled by |
|---|---|---|
| #402 (PR #449) is merged and closed before the release pull request opens | met — #402 `CLOSED` | `gh issue view 402` |
| `bash tools/pins.sh check` passes | met — exit 0 | `bash tools/pins.sh check` |
| The `release/v1.2.0` pull request is merged: versions, `plugin.ref`, changelog section, fragments removed, `SHA256SUMS` | not yet checkable — plan Task 9; the assembled section parses and its header lines are true (reviewer's scratch assembly, exit 0) | `tools/changelog.sh assemble v1.2.0 2026-12-16` on a copy |
| `README.md` and `docs/` match what v1.2.0 does | not met — F6 (`docs/setting-up.md:79`), F7 (`docs/quickstart.md:146`, `docs/setting-up.md:195`, `docs/first-workflow.md:105`) | reviewer, each finding checked here against the file |
| `bash tools/release.sh publish v1.2.0` completes | not yet checkable — the engineer's, after the merge (plan Task 11); the suite passes on this tree and `tests/host-launch.test.sh` passes on an assembled tree (reviewer) | — |
| `git ls-remote --tags origin` lists `v1.2.0` at the release commit | not yet checkable — no tag yet (plan Task 12) | — |
| `gh release view v1.2.0` shows the release built from the changelog section, with `SHA256SUMS` | not yet checkable — no release yet (plan Task 12) | — |
| After a rebuild the installed codeo command and plugin report `1.2.0` | not yet checkable — after the release (plan Task 13) | — |

**Documentation check.** Round 2's F3, F4 and F5 are fixed and hold; the reviewer traced the Mac-worker step end to end (`uninstall` forgets the worker, `remove` frees the name, `add` runs `authorize`, which ends in `write_conf … worker` and rewrites the config with `auths`). Two documentation statements are false about v1.2.0 (F6, F7) and two render badly on GitHub (F8, F9).

**Findings:**

- F3 (blocking in round 2) — fixed by ebd9629. F4 and F5 (non-blocking in round 2) — fixed by d9f999f and 6f556b1.
- **F6 — blocking — `/codeo:implement`'s.** `docs/setting-up.md:79` says `Any other argument prints usage: doctor.sh [--markdown] on stderr and exits 2`. `scripts/doctor.sh:61-63` prints the help on stdout and exits 0 for `-h` and `--help`, and only any other argument prints the usage line and exits 2. The page is one this branch edits and its footprint covers, and the acceptance criterion says the documentation matches what v1.2.0 does; `implement.md` had promised this under `## Notes` for triage, but a false sentence on a graded page is the criterion's, not triage's. Fix: say `-h` or `--help` prints the help on stdout and exits 0, and any other argument prints the usage line on stderr and exits 2.
- **F7 — blocking — `/codeo:implement`'s.** The `codeo open` sentences this branch added (`docs/quickstart.md:146`, `docs/setting-up.md:195` area, `docs/first-workflow.md:105` area) sit beside text saying `codeo go` starts the container on a pool host, but `templates/containers/.devcontainer/codeo:1735` makes `cmd_open` refuse a container held by a pool host (`@CODENAME@-<N> is on pool host <host>; open does not support pool hosts`), where `codeo shell` forwards to the host; `.devcontainer/README.md:220` says so and the pages drop it. Fix: each of the three sentences says a container on another pool host is refused and is opened on that host.
- **F8 — non-blocking — `/codeo:implement`'s.** `docs/setting-up.md:73`: the table cell `<name> <email>` renders empty on GitHub (read as HTML tags); `scripts/doctor.sh:945` prints `Name <email>`. Fix: a real-looking value in backticks, such as `Jane Doe <jane@example.com>`.
- **F9 — non-blocking — `/codeo:implement`'s.** Placeholders in the new header lines are bare (`<model>` in `changelog.d/359.md:1`, `scan:<N>` in `377.md:2`, `<name>` in `381.md:2`), and `publish` builds the Release body from the assembled section, where GitHub strips them. Fix: wrap those commands and tokens in backticks.
- Nits (no route): the first step on a Mac worker (`serve uninstall` on the worker) is redundant with `serve remove` but matches `serve check` and `.devcontainer/README.md:382`; `tests/host-launch.test.sh` hand-writes the fallback where `CONTRIBUTING.md:75` prefers `changelog.sh cat`.
- Noted again, unchanged under `## Notes`: the `405.md` seed-overlay note and the `every pool host` wording.

Declined to judge (the reviewer's list, adopted): dropped template-revision numbers in 336/368/371/387; the `wifi=none` value in 416's Shared state line; the repeated `yes, with a step:` prefix (the tool's format); `docs/release-checklist.md` and `tools/release.sh`; the release-time criteria; `.codeo/450/` and `docs/plans/` beyond a spot check.

#### Review

The independent review ran on `opus`, given the criteria verbatim and a one-line description. It assembled the changelog on a copy (exit 0), ran `tests/host-launch.test.sh` on the branch and on an assembled tree (both pass), found no test that needs a fragment on a release commit, and checked the Mac-worker step and every new header clause against the code. Its verdict was "With fixes": F6 and F7 Important, F8 to F9 minor.

**Verdict: back to `/codeo:implement`.**

### Round 4 — 2026-12-16

Graded base: 9c30fbf5a2b9c96ca54974d2e3945af4f67bb971

Sync: `sync-main: the branch already contains origin/main` (exit 0, no `Behind:` line). `overlap.sh 450` and `overlap.sh --outside 450`: no output, exit 0.

**Scope.** `git diff origin/main...HEAD --shortstat`: 34 files changed, 626 insertions(+), 63 deletions(-). `scope.sh origin/main HEAD`: `suite.shell=true`.

**Build.** The `shell` suite's build is `true`; it exited 0.

**Suite.** `bash tests/run.sh` on HEAD `667bf0b`: `all cases passed`, `suite exit=0`. `bash tools/pins.sh check`: exit 0. `gh issue view 402`: `CLOSED`. `git ls-remote --tags origin v1.2.0`: no output.

| Criterion | Verdict | Settled by |
|---|---|---|
| #402 (PR #449) is merged and closed before the release pull request opens | met — #402 `CLOSED` | `gh issue view 402` |
| `bash tools/pins.sh check` passes | met — exit 0 | `bash tools/pins.sh check` |
| The `release/v1.2.0` pull request is merged: versions, `plugin.ref`, changelog section, fragments removed, `SHA256SUMS` | not yet checkable — plan Task 9; the assembled section parses, carries all 60 bullets and renders without losing text (reviewer's scratch assembly, exit 0); F10 concerns one header step | `tools/changelog.sh assemble v1.2.0 2026-12-16` on a copy |
| `README.md` and `docs/` match what v1.2.0 does | met — round 3's F6 to F9 are fixed and the reviewer found no other false statement on the pages it checked; the minors below are wording | reviewer, each finding checked here against the file |
| `bash tools/release.sh publish v1.2.0` completes | not yet checkable — the engineer's, after the merge (plan Task 11); the suite passes on this tree and `tests/host-launch.test.sh` passes on an assembled tree (reviewer) | — |
| `git ls-remote --tags origin` lists `v1.2.0` at the release commit | not yet checkable — no tag yet (plan Task 12) | — |
| `gh release view v1.2.0` shows the release built from the changelog section, with `SHA256SUMS` | not yet checkable — no release yet (plan Task 12) | — |
| After a rebuild the installed codeo command and plugin report `1.2.0` | not yet checkable — after the release (plan Task 13) | — |

**Documentation check.** Round 3's F6, F7, F8 and F9 are fixed and hold: the `doctor.sh` argument sentence matches `scripts/doctor.sh:46-68`, the `codeo open` pool-host refusal matches `templates/containers/.devcontainer/codeo:1735`, and the assembled header lines hold no text outside backticks that GitHub would strip. The docs pages carry no other false statement the reviewer could find; this pass did not audit every page.

**Findings:**

- F6 and F7 (blocking in round 3) — fixed by 06dae35 and b6a2be6. F8 and F9 (non-blocking in round 3) — fixed by d0608c5 and 7546700.
- **F10 — blocking — `/codeo:implement`'s.** `changelog.d/381.md:2`: the Mac-worker step `codeo serve remove <name> and codeo serve add on the controller` cannot be run as written. `templates/containers/.devcontainer/codeo-pool.sh:374-381` (`cmd_add <name> <user>@<address>[:<port>]`) requires both arguments and `die`s without them, so the bare `codeo serve add` prints usage and exits non-zero; `docs/setting-up.md:106` gives the full form. The order also needs a check: `serve remove` (`codeo-pool.sh:466-468`) warns that the worker `did not take the removal` and says to run `codeo serve deauthorize …` there when the worker was already uninstalled, which sends the reader to a step that is no longer needed, and `codeo serve deauthorize` on the worker already runs `forget_worker` when its last key goes (`codeo-serve.sh:985-992`). Fix: write the add with its arguments, `codeo serve add <name> <user>@<address>[:<port>]`, and choose the worker-side order from the code (a `remove` first, which deauthorizes the worker and clears its `serve.conf` and `docker-config`, so the `uninstall` step may be redundant); the step must be runnable on a worker as written and leave a Docker config with `auths`.
- **F11 — non-blocking — `/codeo:implement`'s.** `docs/setting-up.md:83`: the host-service clause says `unverified` when no host answers; `scripts/doctor.sh:10-12` has the status `unverified`, printed as `ok` in plain text and marked ⚠️ in the table, so a reader of either output never sees the word. Fix: say the row is ⚠️ (plain text `ok`) when no host answers.
- Minors (no route, recorded): the shared Safe line says `codeo update on every pool host` (already a promise under `## Notes`); the `405.md` seed-overlay note (already a promise); `changelog.d/359.md`'s Shared state line does not name `agy-runs.jsonl` though its bullet does; the table's `git-identity` value is in backticks while `doctor.sh` prints it bare (a deliberate choice so GitHub does not autolink it); `tests/host-launch.test.sh:619,718` hand-writes the fallback where `CONTRIBUTING.md:75` prefers `changelog.sh cat` (works on both trees). The reviewer's note that `docs/setting-up.md:11` lists the checks that do not read the config without `git-identity` and `host-service` was not found at that line in this pass and is not carried as a finding.

Declined to judge (the reviewer's list, adopted): the release-time criteria; `.codeo/450/` and `docs/plans/` beyond a spot check; `docs/release-checklist.md` and `tools/release.sh`; a full criterion-4 sweep of every page; the repetition in the assembled Safe line (the tool's format); the doctor table's `<email>` autolink in `/codeo:doctor` output (existing behaviour).

#### Review

The independent review ran on `opus`, given the criteria verbatim and a one-line description. It assembled the changelog on a copy (exit 0, 60 bullets), checked every `Shared state:` clause against `git diff v1.1.1..9c30fbf`, ran `tests/host-launch.test.sh` on the branch and on an assembled tree (both pass), and found no other test that needs a fragment on a release commit. Its verdict was "With fixes": F10 Important, the rest minor.

**Verdict: back to `/codeo:implement`.**

### Round 5 — 2026-12-16

Graded base: 9c30fbf5a2b9c96ca54974d2e3945af4f67bb971

Sync: `sync-main: the branch already contains origin/main` (exit 0, no `Behind:` line). `overlap.sh 450` and `overlap.sh --outside 450`: no output, exit 0.

**Scope.** `git diff origin/main...HEAD --shortstat`: 34 files changed, 680 insertions(+), 63 deletions(-). `scope.sh origin/main HEAD`: `suite.shell=true`. The round-5 delivery since round 4 is two lines, in `changelog.d/381.md` and `docs/setting-up.md`.

**Build.** The `shell` suite's build is `true`; it exited 0.

**Suite.** `bash tests/run.sh` on HEAD `5addf33`: `all cases passed`, `suite exit=0`. `bash tools/pins.sh check`: exit 0. `gh issue view 402`: `CLOSED`. `git ls-remote --tags origin v1.2.0`: no output. `changelog.sh assemble v1.2.0 2026-12-16` on a scratch copy: exit 0; line 7 holds `codeo serve add <name> <user>@<address>[:<port>]` once.

| Criterion | Verdict | Settled by |
|---|---|---|
| #402 (PR #449) is merged and closed before the release pull request opens | met — #402 `CLOSED` | `gh issue view 402` |
| `bash tools/pins.sh check` passes | met — exit 0 | `bash tools/pins.sh check` |
| The `release/v1.2.0` pull request is merged: versions, `plugin.ref`, changelog section, fragments removed, `SHA256SUMS` | not yet checkable — plan Task 9; the fragments assemble and the headers are true against the code, bar F12 | scratch `assemble`, reviewer |
| `README.md` and `docs/` match what v1.2.0 does | met — F10 and F11 are fixed and the reviewer found no false statement in the pages this diff changes | reviewer, spot checks here |
| `bash tools/release.sh publish v1.2.0` completes | not yet checkable — the engineer's, after the merge (plan Task 11); `tests/host-launch.test.sh` passes on an assembled tree (reviewer) | — |
| `git ls-remote --tags origin` lists `v1.2.0` at the release commit | not yet checkable — no tag yet (plan Task 12) | — |
| `gh release view v1.2.0` shows the release built from the changelog section, with `SHA256SUMS` | not yet checkable — no release yet (plan Task 12) | — |
| After a rebuild the installed codeo command and plugin report `1.2.0` | not yet checkable — after the release (plan Task 13) | — |

**Documentation check.** `docs/setting-up.md`'s `host-service` row now reads as `doctor.sh` prints it (F11 fixed). The reviewer checked the pages this diff changes against `doctor.sh`, `cmd_open`, `install.sh` and `docs/skills.md` and found them true. This pass did not audit every page.

**Findings:**

- F10 (blocking in round 4) — fixed by 7904a6e: the Mac-worker step names `codeo serve remove <name>` then `codeo serve add <name> <user>@<address>[:<port>]`. The reviewer traced it through `cmd_remove`, `cmd_deauthorize`, `forget_worker`, `cmd_add` and `write_conf`: a Mac worker ends with a Docker config holding `auths`. F11 (non-blocking in round 4) — fixed by 0414d83.
- **F12 — blocking — `/codeo:implement`'s.** The shared `Safe to bump mid-workflow:` line of `changelog.d/336.md`, `368.md`, `371.md`, `382.md` and `387.md` (line 1 of each; identical, so the assembled section prints it once) reads `yes, with a step: run containers.sh --force to refresh the managed container files, and codeo update on every pool host`. In a project that adopted codeo, `codeo update` downloads the scripts from the project's base branch (`templates/containers/.devcontainer/codeo`, `upd_resolve`, the `branch` mode), so a reader who follows the step as written refreshes the files in their checkout and runs `codeo update` before they reach the base branch: the hosts stay on the old scripts, and the 381, 382 and 405 steps that follow never take effect. `docs/updating.md:128` and `docs/setting-up.md:97` give the order (`containers.sh --force`, commit and push the refreshed files to the base branch, then `codeo update`). Fix: say it in the line, in the same words in all five fragments so `assemble` still prints it once, with the path the docs use (`bash <plugin>/scripts/containers.sh --force`, in backticks) and `on every host` for `on every pool host` (the `readlink -f` and `codeo-track.sh` changes apply to any machine with the `codeo` command); then re-run the scratch `assemble` and confirm `containers.sh --force` still appears once in the Safe line.
- Non-blocking, recorded and routed to `/codeo:triage` (no route back here): `changelog.d/377.md`'s Shared state names the `scan:<N>` rows but not that archived `.codeo/done/<N>/` dossiers may now be pruned, which `docs/dossier.md` says; `docs/setting-up.md:73` wraps the git-identity example in backticks that `doctor.sh --markdown` never prints (a deliberate choice, already recorded); `docs/setting-up.md:150-170`'s transcript carries the labels `plugin pin v1.0.14` beside the new `ok git-identity` line, and the labels predate this branch; the `405.md` seed-overlay note and `tests/host-launch.test.sh`'s fallback against `changelog.sh cat` (already promised under `## Notes`).

Declined to judge (the reviewer's list, adopted): the release-time criteria; the full `tests/run.sh` on a prepared release commit (this pass ran it on the branch); `codeo open <N> --sandbox` and a pool host that does not answer `pool_holder`; a container on a Mac worker briefly missing from the pool during the 381 remove-then-add; an older `/codeo:triage` reading `scan:<N>` rows; `docs/skills-inventory.md` (deferred by the plan); plan wording and `.codeo/` contents beyond a spot check.

#### Review

The independent review ran on `opus`, given the criteria verbatim and a one-line description. It assembled the changelog on a scratch copy, checked every `Shared state:` clause against the code, ran `tests/host-launch.test.sh` before and after the fragments were assembled away (passes), and ran `tests/readme.test.sh`, `tests/links.test.sh` and `tests/changelog.test.sh` (pass). Its verdict was "With fixes": one Important finding, which this round carries as F12 after checking it against `upd_resolve` and the two doc pages.

**Verdict: back to `/codeo:implement`.**

### Round 6 — 2026-12-16

Graded base: 9c30fbf5a2b9c96ca54974d2e3945af4f67bb971

Sync: `sync-main: the branch already contains origin/main` (exit 0, no `Behind:` line). `overlap.sh 450` and `overlap.sh --outside 450`: no output, exit 0.

**Scope.** `git diff origin/main...HEAD --shortstat`: 34 files changed, 732 insertions(+), 63 deletions(-). `scope.sh origin/main HEAD`: `suite.shell=true`. The round-6 delivery since round 5 is five one-line fragment edits (e4e0c40).

**Build.** The `shell` suite's build is `true`; it exited 0.

**Suite.** `bash tests/run.sh` on HEAD `63b4706`: `all cases passed`, `suite exit=0`. `bash tools/pins.sh check`: exit 0. `gh issue view 402`: `CLOSED`. `git ls-remote --tags origin v1.2.0`: no output. `changelog.sh assemble v1.2.0 2026-12-16` on a scratch copy: exit 0; `containers.sh --force` appears once on line 7; lines 5-7 hold no angle-bracket text outside backticks.

| Criterion | Verdict | Settled by |
|---|---|---|
| #402 (PR #449) is merged and closed before the release pull request opens | met — #402 `CLOSED` | `gh issue view 402` |
| `bash tools/pins.sh check` passes | met — exit 0 | `bash tools/pins.sh check` |
| The `release/v1.2.0` pull request is merged: versions, `plugin.ref`, changelog section, fragments removed, `SHA256SUMS` | not yet checkable — plan Task 9, after this branch merges; the fragments assemble, the three header lines are true against the code and runnable in order, and the changelog-sensitive tests pass on an assembled tree with the fragments deleted (reviewer) | scratch `assemble`, reviewer |
| `README.md` and `docs/` match what v1.2.0 does | met — the reviewer found every changed page true against `doctor.sh`, `cmd_open`, `install.sh` and `docs/skills.md`; this pass did not audit every page | reviewer, spot checks here |
| `bash tools/release.sh publish v1.2.0` completes | not yet checkable — the engineer's, after the merge (plan Task 11); the suite passes on this tree | — |
| `git ls-remote --tags origin` lists `v1.2.0` at the release commit | not yet checkable — no tag yet (plan Task 12) | — |
| `gh release view v1.2.0` shows the release built from the changelog section, with `SHA256SUMS` | not yet checkable — no release yet (plan Task 12) | — |
| After a rebuild the installed codeo command and plugin report `1.2.0` | not yet checkable — after the release (plan Task 13) | — |

**Documentation check.** The pages this diff changes (`docs/setting-up.md`, `docs/quickstart.md`, `docs/first-workflow.md`, `docs/uninstalling.md`) match the code the reviewer traced; the plan names no other page. This pass did not audit every page.

**Findings:**

- F12 (blocking in round 5) — fixed by e4e0c40: the shared Safe step now says `bash <plugin>/scripts/containers.sh --force`, then commit and push in a project that adopted codeo, then `codeo update` on every host; identical in all five fragments, so the assembled section prints it once. F10 (blocking in round 4) and F11 (non-blocking in round 4) and every earlier finding are fixed and recapped in their rounds.
- No blocking finding. The reviewer returned no Critical or Important finding and its verdict is "Yes".
- Non-blocking, `/codeo:implement`'s, recorded and routed to `/codeo:triage` (wording; none sends the branch back): `changelog.d/405.md`'s Safe line does not tell adopters to refresh their seed `.codeo/overlays/init.md` (already a promise under `implement.md`'s `## Notes`) and says `pull it there` without naming `git pull` in the home container's clone; `changelog.d/379.md`'s hand edit of `devcontainer.json` is never said to be committed and pushed, and in the assembled line it follows the commit-and-push step; `docs/setting-up.md:73` backticks the git-identity example that `doctor.sh --markdown` prints bare (a deliberate choice, recorded in round 5). Plan drift: `docs/plans/2026-12-16-release-v1-2-0-450.md` Task 3 still lists the Safe texts that F3, F10 and F12 replaced, which the dossier records; nobody runs that task after the merge.

Declined to judge (the reviewer's list, adopted): the release-time criteria; the full `tests/run.sh` on a prepared release commit (this pass ran it on the branch); changelog bullet text this diff did not change; whether `Shared state:` should list host-local files (an earlier convention); the plan's deferred group C pages (`.devcontainer/README.md`, `docs/skills-inventory.md`). The reviewer's criterion 1 was not checked by it; this pass checked it.

#### Review

The independent review ran on `opus`, given the criteria verbatim and a one-line description. It assembled the changelog on a scratch copy, checked every header clause against the code, and ran the changelog-sensitive tests on an assembled tree with the fragments deleted (all pass). Its verdict was "Ready to merge: Yes", with three optional one-line fragment edits.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-16 — qc round 1: back to implement (F1 blocking) · cost: codeo 1.1.1 · 10m · opus-5-5 400k in + 5.1M cached / 22k out · sonnet-5-5 43k in + 1.4M cached / 8k out · time: model 6m12s · tools 4m10s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m22s · on linux-x86_64
- 2026-12-16 — qc round 2: back to implement (F3 blocking) · cost: codeo 1.1.1 · 9m · opus-5-5 496k in + 5.7M cached / 23k out · sonnet-5-5 164k in + 1.3M cached / 6k out · time: model 8m48s · tools 0m08s · network 0m00s · engineer 0m00s · idle 0m00s · wall 8m56s · on linux-x86_64
- 2026-12-16 — qc round 3: back to implement (F6, F7 blocking) · cost: codeo 1.1.1 · 16m · opus-5-5 369k in + 6M cached / 26k out · sonnet-5-5 33k in + 1.2M cached / 6k out · time: model 5m40s · tools 10m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 15m45s · on linux-x86_64
- 2026-12-16 — qc round 4: back to implement (F10 blocking) · cost: codeo 1.1.1 · 9m · opus-5-5 457k in + 6.1M cached / 24k out · sonnet-5-5 35k in + 1.9M cached / 6k out · time: model 5m06s · tools 3m45s · network 0m00s · engineer 0m00s · idle 0m00s · wall 8m51s · on linux-x86_64
- 2026-12-16 — qc round 5: back to implement (F12 blocking) · cost: codeo 1.1.1 · 9m · opus-5-5 327k in + 7.3M cached / 29k out · sonnet-5-5 187k in + 434k cached / 5k out · time: model 5m42s · tools 3m15s · network 0m00s · engineer 0m00s · idle 0m00s · wall 8m57s · on linux-x86_64
- 2026-12-16 — qc round 6: clear, forward to close · cost: codeo 1.1.1 · 10m · opus-5-5 390k in + 5.6M cached / 24k out · sonnet-5-5 31k in + 1M cached / 4k out · time: model 10m18s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m23s · on linux-x86_64
