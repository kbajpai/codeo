# Issue #286 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/286 |
| Branch | `chore/286-release-v1-1-0-once` |
| Owner | kbajpai |
| Updated | 2026-12-06 |

## Where this stands

Round 11 is clear. F59, F60 and F61 are fixed and the opus review found no Critical or Important defect; the suite and the build are green. What is left is non-blocking: F69 to F77 below, F62 to F68 from round 10 and F49 to F58 from round 9. F69 and F70 are the ones worth a last wording pass if you want one before the pull request: the older-launcher sentence says `main` where an adopted project's launcher downloads from its own base branch, and the host-service steps say to push to the base branch without saying that a base branch that requires a pull request needs the merge before the next step. F11 and the stale owner sentence in `changelog.d/199.md` remain your call before `prepare`.

## Questions

### Q1 — Does a pool host really need only `codeo` installed and updated?

**Why it matters:** `docs/setting-up.md:102` (new text) says "The host needs `codeo` installed and `codeo update` run on it" before `codeo serve add`, and `docs/quickstart.md` ("More hosts join with `codeo serve add …`") says the same in short. The code does not agree. `codeo serve add` runs `codeo serve authorize` on the pool host; `cmd_authorize` (`.devcontainer/codeo-serve.sh:631`) calls `request_login`, which dies with `serve: no login recorded: run codeo serve install` when the host's `serve.conf` has no `owner=` line, and only `install` writes that line. `tests/serve.test.sh:1003` asserts that refusal, so it is intended. A host with only `codeo` has no `serve.conf`, so `add` fails with `could not authorize the key on … (… codeo must be installed there)`. The workaround, `codeo serve install` on the pool host, needs that host's home image, and `.devcontainer/README.md:490` says a pool host "should not also run `install`". Whether the intended design lets a bare host be enrolled (then the code is wrong, and `.devcontainer/README.md:488` reads as if it does) or needs a login recorded first (then the docs are incomplete) is not shown by the diff, and the answer decides if v1.1.0 can say "the docs match" and ship as is. The page text was written for this issue; the code (#194, #268) was not.
**Options:**
- (a) Document what a pool host really needs now (a recorded login, from `codeo serve install` there), keep the release as planned, and note the code and README gap for `/codeo:triage`. Docs-only, fits this branch. Recommended: the release is not delayed, the pages stop saying something false, and the engineer decides the code question on its own.
- (b) Fix the code first: treat the pool-host case in `authorize` (a separate issue, a new plan round, and a release that waits for it).
- (c) Leave the text and ship, knowing the pages overstate it. Not recommended.

**Answer:**
(a) Docs-only fix: the docs say what a pool host really needs (a recorded login, from `codeo serve install` there); the release goes ahead as planned; the code and README gap is parked for `/codeo:triage`. (Engineer, 2026-12-06.)

## Notes

- Non-blocking items from round 3 (F13 to F16) are for the same send-back round if cheap, else `/codeo:triage`; F11 (the contradictory `Safe to bump mid-workflow:` headline from `changelog.d/194.md`) is the engineer's call before `prepare`.
- Promised later work, no issue number: the shipped man page (`templates/containers/.devcontainer/codeo:2884`) still lists `pool` among the commands that print `cannot tell who you are`; the `docs/troubleshooting.md` claim-refusal Fix line says to resume with `/codeo:init #<N>`, which in the same home checkout hits the same refusal (the text predates this branch; the claimant's checkout or container is where it resumes); `docs/setting-up.md` and `docs/quickstart.md` say "not verified on real machines yet" (temporal wording, pinned by a test).
- Promised later work with no issue number (the implementer's own list in `implement.md` stands; the reviewer also noted `changelog.d/199.md` says the owner is `CODEO_OWNER`, else `id -un`, which `changelog.d/194.md` in the same release corrects).
- Round 4 findings (now written into the round as F17 to F22), as first noted: the port-change sentence in `docs/setting-up.md` reads uninstall, install, remove, add, while `.devcontainer/README.md:493` gives remove, uninstall, install, add (after a reinstall `serve remove` derives the new key, so the old authorized line stays as debris); `docs/quickstart.md` tells a quick-start reader, whose project is codeo's own repository, to add `openssh-client` to a Dockerfile that already has it, and says "commit" where `docs/setting-up.md` says "commit it to the base branch"; `docs/setting-up.md` and `docs/uninstalling.md` give `~/codeo` for `serve.conf`, `pool.conf` and the scripts, true only for codename `codeo` (the templates use `$HOME/@CODENAME@`); `docs/setting-up.md` still lists only part of what `codeo serve check` reports; `docs/quickstart.md` has version-history phrasing ("the older names", "made before containers had owners"). Next release, not this one: `Config schema: 1 (adds …)` does not match the regex at `tools/changelog.sh:126`, so the release after v1.1.0 needs a fragment that states `Config schema:`.
- Promised later work, no issue number (Q1's answer): `codeo serve authorize` refuses a pool host with no `serve.conf` login (`request_login`, `.devcontainer/codeo-serve.sh:631`, asserted by `tests/serve.test.sh:1003`), while `.devcontainer/README.md:488-490` reads as if a host with no service of its own can be enrolled and says a pool host should not also run `install`. Decide whether `authorize` should accept such a host or the README should say a login must be recorded first.
- Round 5 non-blocking findings for `/codeo:triage` or a last docs pass before `/codeo:close` (F23 to F30 below), plus the unchanged `changelog.d/199.md` text ("The owner is `CODEO_OWNER`, else `id -un`") that will land in the v1.1.0 release notes and is contradicted by the current code and by `changelog.d/194.md`.
- Round 9 non-blocking findings for `/codeo:triage` or a last docs pass before `/codeo:close` (F48 to F58 in qc.md), plus F11, the stale owner sentence in `changelog.d/199.md`, the man page line (`.devcontainer/codeo:2884`) that still lists `pool`, and the `close.md` overlay pattern `^@CODENAME@-[0-9]+$` that owner-named volumes no longer match.

## Outcome

### Round 1 — 2026-12-06

Graded base: 8dfaa96c896dc85f28e893fcbb973db1447fa0a3

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 286`: no output, exit 0. `overlap.sh --outside 286`: no output, exit 0 (nothing outside the footprint).

`scope.sh origin/main HEAD` (exit 0):

```
scope: suite shell needed for unclassified paths:
  .codeo/286/implement.md ... README.md changelog.d/256.md ... changelog.d/273.md
suite.shell=true
```

No `deploy=` line and no `$ENV_RESOURCE` is configured, so there is no environment step. No invariants file, no `qc/invariants-extra` or `qc/wiki-rules` overlay (both exit 3): the standard is the criteria, the diff and the existing page conventions.

**Build.** Suite `shell`: `build` is `true`, exit 0.

**Suite.** `bash tests/run.sh` (the whole suite, since the diff changes a test and the pages it pins): ended `all cases passed`, exit 0.

**Prerequisite state.** `gh issue view`: #194 CLOSED 2026-12-05T22:55:28Z, #267 CLOSED 2026-12-05T01:33:47Z, #268 CLOSED 2026-12-05T16:45:49Z. `plugin.json` still says `1.0.14` and `plugin.ref` is `v1.0.14`; `git ls-remote --tags origin v1.1.0` prints nothing: the release has not been cut, as expected before Part 2.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #194, #267 and #268 are closed before the release PR opens | met | `gh issue view` above: all three CLOSED, and the release PR does not exist yet |
| 2 | Release PR merged: `plugin.json` 1.1.0, `plugin.ref` v1.1.0, `## v1.1.0 — <date>` section, fragments removed | not yet checkable — Part 2, after this branch merges. The groundwork holds: the reviewer ran `tools/changelog.sh assemble v1.1.0 2026-12-06` in a scratch worktree at the branch tip (exit 0, section written, fragments removed) and the `Config schema:` lines of all 12 fragments are byte-identical | reviewer's scratch run; `changelog.d/*.md` |
| 3 | The README and `docs/` match what v1.1.0 does | not met — F1 and F2 | diff of `README.md` and `docs/`, checked against the scripts |
| 4 | `publish v1.1.0` completes: clean-clone suite passes, `SHA256SUMS` checks pass | not yet checkable — the engineer's action in Part 2. The blocker found at planning (`t_readme_documents_the_pool` read a deleted fragment) is fixed: the suite passed on a scratch `prepare` commit and, per the reviewer, `tests/host-launch.test.sh`, readme, links, quickstart, meta-skill, cmd-mode and issue-skill pass in the assembled state | `tests/host-launch.test.sh` |
| 5 | `git ls-remote --tags origin` lists `v1.1.0` at the release commit | not yet checkable — Part 2 | — |
| 6 | `gh release view v1.1.0` shows a release from the changelog section with `SHA256SUMS` | not yet checkable — Part 2 | — |
| 7 | After a rebuild or restart the installed plugin reports v1.1.0 | not yet checkable — Part 2, the engineer's rebuild | — |

#### Independent review

Dispatched on `opus` (`QC review:`), given the acceptance criteria and the SHA range only. Its report found no Critical defects. Verified true by the reviewer against the code: the schema line and its keys, template counts (19 + 10 = 29, 28 written and 1 kept), the 29-line sample, "23 entries", doctor row text and order, container and volume names, the live-session, claim, lease and cleanup messages, `serve uninstall`, anchors, and the `host-launch` test in both states (fragment present and fragment removed).

#### Documentation check

The diff touches `README.md` and ten `docs/` pages and adds no issue numbers and no "now" or "no longer" statements about the work (scanned). Pages the plan names are all touched. The plan's claim that no new fragment is needed for docs-only fixes stands. Open: the defects below.

#### Findings

F1 — **blocking**, `/codeo:implement`'s. `docs/updating.md:126` says `--force` "does not refresh the `.codeo/overlays/init.md` overlay or the `openssh-client` line of the Dockerfile", which reads as the whole list. `git diff --stat v1.0.14 HEAD -- templates/containers/.codeo/overlays/` shows `cleanup.md` (2 lines) and `close.md` (2 lines) changed too, besides `init.md`. A project that follows the page keeps a cleanup fallback naming the pre-owner container. The code did what the plan asked; the plan named only `init.md`, but the fix is a wording change on a page already in the footprint. Fix: name all three overlays, or say "the overlays under `.codeo/overlays/`, among them `init.md`, `cleanup.md` and `close.md`".

F2 — **blocking**, `/codeo:implement`'s. `docs/troubleshooting.md:52` says `cannot tell who you are` comes from `codeo serve add`, `remove` and `hosts` with the `pool:` prefix. `cmd_hosts` (`.devcontainer/codeo-pool.sh:399-407`) calls only `pool_lines` and `local_entry` and never reads the login (confirmed here). Only `add` and `remove` reach it. Fix: drop `hosts` from that list.

F3 — non-blocking, `/codeo:implement`'s. `docs/troubleshooting.md:91-94` ("A second `/codeo:init` refused by the claim") shows only the race-time `claim: #<N> is already claimed by …` refusal (exit 2). The usual path is `skills/init/SKILL.md:193-199` running `claim.sh --claimed`, which prints `claim: #<N> is claimed by <claimant> on <branch> since <date>` (`scripts/claim.sh:279`, exit 0) and stops. Adding that line to the Symptom would help; the entry is not untrue.

F4 — non-blocking, `/codeo:implement`'s. `docs/troubleshooting.md:96`: "`intake.sh lease steal` stops with A, B, or C" reads as the full list. `steal` has further refusals (`intake.sh:1183`, `:1188`, `:1192`: not stale, could not read origin, no sign of life before the limit). Say "among others" or list them.

F5 — non-blocking, `/codeo:implement`'s. `tests/readme.test.sh:478` comment still says "the 24 files written … the 25th file" while the assertion beside it pins 28 written and 1 kept. Comment only.

Outside the diff, pre-existing and already parked in `implement.md`: the `CODEO_OWNER` wording in the cleanup overlay and its template. No issue was filed in this pass.

**Verdict: back to `/codeo:implement`.**

Fix F1 and F2 (blocking), and F3 to F5 if cheap; then re-run `/codeo:qc`, which starts a full pass and a new round.

### Round 2 — 2026-12-06

Graded base: 8dfaa96c896dc85f28e893fcbb973db1447fa0a3

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 286`: no output, exit 0. `overlap.sh --outside 286`: prints `tests/readme.test.sh`, exit 0. That file is outside the plan's footprint (plan round 1, so not blocking by rule); it was the implementer's recorded, justified deviation (the pin moved to 28 written, 1 kept) and is non-blocking. `scope.sh origin/main HEAD`: `suite.shell=true`, exit 0 (no `deploy=` line, no environment configured).

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`, whole: `all cases passed`, `exit=0`.

**Prerequisites.** `gh issue view`: #194 CLOSED 2026-12-05T22:55:28Z, #267 CLOSED 2026-12-05T01:33:47Z, #268 CLOSED 2026-12-05T16:45:49Z. `plugin.json` and `plugin.ref` are still 1.0.14 / v1.0.14 and no `v1.1.0` tag exists: the release is Part 2.

**Independent review** (`QC review:`, opus, given the criteria and the SHA range only). It built a scratch release commit by hand (`changelog.sh assemble v1.1.0`, version bumps, man page, `containers.sh --stamp/--force/--check`) and ran `bash tests/run.sh` on it: `all cases passed`; `tests/host-launch.test.sh` passed with the fragment present and with it removed. It confirmed the assembled `Config schema:` line is true (`lib/config-keys.tsv` adds exactly `tools`, `tools.[]`, `plugin.sha`, `plugin.allow`, `plugin.allow.[]` since v1.0.14), all counts (28 written, 1 kept; 29 lines; 23 entries), message texts, exit codes, defaults and anchors against the code. No Critical findings.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #194, #267 and #268 closed before the release PR opens | met | `gh issue view` above; no release PR exists yet |
| 2 | Release PR merged, versions, `## v1.1.0 — <date>` section, fragments removed | not yet checkable — Part 2. Groundwork holds: the reviewer's scratch `assemble` exits 0 and passes the suite | reviewer's scratch run |
| 3 | The README and `docs/` match what v1.1.0 does | not met — F6 | `docs/uninstalling.md:53-57` against `codeo-serve.sh` and `codeo-pool.sh` |
| 4 | `publish v1.1.0` completes | not yet checkable — the engineer's action in Part 2. The obstacle is cleared: the suite passes on a simulated release commit | `tests/host-launch.test.sh` |
| 5 | `git ls-remote --tags origin` lists `v1.1.0` | not yet checkable — Part 2 | — |
| 6 | `gh release view v1.1.0` shows the release with `SHA256SUMS` | not yet checkable — Part 2 | — |
| 7 | After a rebuild the plugin reports v1.1.0 | not yet checkable — Part 2 | — |

#### Documentation check

No issue numbers were added to pages under `docs/`, and no "now" / "no longer" statements about this work (grep of the added lines: two hits, both ordinary present-tense uses). The round-1 fixes read correctly against the code.

#### Findings

F1 (blocking in round 1) — fixed by 41e240f: `docs/updating.md` now names the seed overlays.

F2 (blocking in round 1) — fixed by 41e240f: `serve hosts` is no longer listed as printing `cannot tell who you are`.

F3, F4, F5 (non-blocking in round 1) — fixed by 41e240f.

F6 — **blocking**, `/codeo:implement`'s. `docs/uninstalling.md:53-57` says to run `codeo serve uninstall` first and then `codeo serve remove <name>` for each pool host, "which takes the key off that host". `cmd_uninstall` removes (or empties) the `codeo-serve-<owner>` volume that holds `id_ed25519`; `cmd_remove` (`.devcontainer/codeo-pool.sh:367-368`) calls `public_key`, which runs `ssh-keygen -y` on that volume and dies with `cannot read the key on the volume …; run codeo-serve.sh install first` (`:266-267`). Followed in the written order, the pool hosts keep the forced-command key authorized, the leftover the page warns about. The plan's plan asked for the uninstall notes; the page got the order wrong, so it is the implementer's. Fix: run `codeo serve remove <name>` for each pool host first, then `codeo serve uninstall`, then delete the files.

F7 — non-blocking, `/codeo:implement`'s. `docs/home-checkout.md:135`: the `serve.conf` fallback is wider than "a pool name in `serve.conf`" suggests: `this_host`/`conf_name` (`codeo-track.sh:166-179`) use the `serve.conf` name for any row written on a machine whose name is not `local`, including a hand-run `codeo issue`. The text is incomplete, not untrue.

F8 — non-blocking, `/codeo:implement`'s. `tests/readme.test.sh:39`: the header comment says README.md counts "28 written, 1 kept"; the assertion (`:517`) greps `docs/setting-up.md`. The wording predates the diff, and the line was edited.

F9 — non-blocking, pre-existing, not in this diff: the shipped man page (`templates/containers/.devcontainer/codeo:2884`, embedded in `codeo.1`) still lists `pool` among the commands that print `cannot tell who you are`, which the troubleshooting page now corrects. Added to the Notes for `/codeo:triage`.

F10 — non-blocking, pre-existing: "not verified on real machines yet" in `docs/setting-up.md` and `docs/quickstart.md` is temporal wording, pinned by an existing test. Not raised against this diff.

F11 — non-blocking, for the engineer's attention before `prepare`: the assembled `Safe to bump mid-workflow:` line starts `no — …` and then folds in the `yes — a workflow begun on 1.0.14 keeps working: …` text of `changelog.d/194.md` (line 2), so the release notes read as self-contradictory. `changelog.d/*.md` is inside the footprint; rewording that line is a call for the engineer, not a defect of this diff.

No issue was filed in this pass.

**Verdict: back to `/codeo:implement`.**

Fix F6 (blocking), and F7 and F8 if cheap; the engineer decides on F11. Then `/codeo:qc` starts a full third round.

### Round 3 — 2026-12-06

Graded base: 8dfaa96c896dc85f28e893fcbb973db1447fa0a3

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 286`: no output, exit 0. `overlap.sh --outside 286`: prints `tests/readme.test.sh`, exit 0 (the recorded, justified deviation; non-blocking). `scope.sh origin/main HEAD`: `suite.shell=true`, exit 0, no `deploy=` line, no environment configured.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`, whole: `all cases passed`, `exit=0`.

**Prerequisites.** `gh issue view`: #194 CLOSED 2026-12-05T22:55:28Z, #267 CLOSED 2026-12-05T01:33:47Z, #268 CLOSED 2026-12-05T16:45:49Z. `plugin.json` and `plugin.ref` are still 1.0.14 and no `v1.1.0` tag exists: Part 2.

**Independent review** (`QC review:`, opus; criteria and SHA range only). In a scratch clone it ran `bash tools/release.sh prepare v1.1.0 --date 2026-12-06` (exit 0; `containers.sh --check` green; `SHA256SUMS` written; the 18 fragments deleted), committed, and ran `bash tests/run.sh` on that commit: exit 0, no FAIL lines. `tests/host-launch.test.sh` passes with the fragment present, and with it removed and `CHANGELOG.md` assembled; it fails, as intended, with the fragment removed and no assembled changelog. It confirmed the `Config schema:` lines (13 fragments, byte-identical; the assembled line is true against `lib/config-keys.tsv`), the counts, the message texts, the uninstall order fix and the anchors against the code. No Critical findings.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #194, #267 and #268 closed before the release PR opens | met | `gh issue view` above; no release PR exists yet |
| 2 | Release PR merged, versions, `## v1.1.0 — <date>` section, fragments removed | not yet checkable — Part 2. Groundwork holds: the reviewer's scratch `prepare` exits 0 and the suite passes on its commit | reviewer's scratch run |
| 3 | The README and `docs/` match what v1.1.0 does | not met — F12 | `docs/setting-up.md:104` against `.devcontainer/codeo-pool.sh` and `.devcontainer/README.md:490-493` |
| 4 | `publish v1.1.0` completes | not yet checkable — the engineer's action in Part 2. The obstacle is cleared: the suite passes on a simulated release commit | `tests/host-launch.test.sh` |
| 5 | `git ls-remote --tags origin` lists `v1.1.0` | not yet checkable — Part 2 | — |
| 6 | `gh release view v1.1.0` shows the release with `SHA256SUMS` | not yet checkable — Part 2 | — |
| 7 | After a rebuild the plugin reports v1.1.0 | not yet checkable — Part 2 | — |

#### Documentation check

Of the lines this diff adds under `README.md` and `docs/`, two match `now` / `no longer` / an issue number in a grep: both are ordinary present-tense uses (`right now`, `no longer want the command`). No issue numbers.

#### Findings

F6 (blocking in round 2) — fixed by 2917591: `docs/uninstalling.md` now removes pool hosts before uninstalling the service; the reviewer re-derived the order from `cmd_remove` and `public_key` and agrees.

F7 (non-blocking in round 2) — fixed by 2917591. F8 (non-blocking in round 2) — fixed by 2917591.

F12 — **blocking**, `/codeo:implement`'s. `docs/setting-up.md:104` (added by this diff) says "After changing the port, run `codeo serve uninstall` and then `codeo serve install`." It sits straight after the paragraph on enrolling pool hosts. `uninstall` removes or empties the `codeo-serve-<owner>` volume, so `install` makes a new key, and every pool host still authorizes the old one, so `/codeo:init` starts on those hosts fail. `.devcontainer/README.md:490` says exactly this ("A reinstall that makes a new key leaves every pool host authorizing the old one: run `codeo serve remove` and `codeo serve add` for each host again") and `:493` gives the order. Same class as F6: a written order that ends in the state the page warns about. Fix: name the order, remove each pool host with `codeo serve remove`, then uninstall and install, then `codeo serve add` each host again, or say so for a project with no pool.

F13 — non-blocking, `/codeo:implement`'s. `docs/home-checkout.md:135`: when `serve.conf`'s name is `local`, the service sets `CODEO_TRACK_HOST` to the machine's host name (`codeo-track.sh` comment at 161-163), not a pool name, so "the host's pool name when the host service started the container" is slightly narrow. Say "pool name, or the host name for the local machine".

F14 — non-blocking, `/codeo:implement`'s. `docs/setting-up.md:133-162`: the transcript is introduced as the output of a run but mixes `plugin pin v1.0.14` and `this plugin is 1.0.14` with v1.1.0 facts (28 written, the `ruleset-claims` row), so no single codeo version prints it. Label it as an example, or regenerate it after the release.

F15 — non-blocking, `/codeo:implement`'s. `docs/uninstalling.md:54` quotes `cannot read the key on the volume`; the full message is `pool: cannot read the key on the volume codeo-serve-<owner>; run codeo-serve.sh install first`, and `serve remove` also needs the home image (`need_docker`). Not wrong in the order written.

F16 — non-blocking, already parked in `implement.md`: `docs/setting-up.md:100` lists only part of what `codeo serve check` reports.

Pre-existing and not findings against this diff, recorded under Notes: the man page's `pool` mention; the claim-refusal Fix line in `docs/troubleshooting.md` (the text is unchanged from the base, count 1 there and 0 in the diff); the "yet" wording.

No issue was filed in this pass.

**Verdict: back to `/codeo:implement`.**

Fix F12 (blocking), and F13 to F15 if cheap; F11 stays the engineer's call. Then `/codeo:qc` starts a full fourth round.

### Round 4 — 2026-12-06

Graded base: 8dfaa96c896dc85f28e893fcbb973db1447fa0a3

Re-run after Q1 was answered (the tree is the one graded before the question, 49d2253, plus `qc.md` only: `git diff 49d2253..HEAD --stat` shows `.codeo/286/qc.md` alone). `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 286`: no output, exit 0. `overlap.sh --outside 286`: `tests/readme.test.sh`, exit 0 (the recorded deviation; non-blocking). `scope.sh origin/main HEAD`: `suite.shell=true`.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`, whole: `all cases passed`, exit 0.

**Prerequisites.** From this round's first pass: #194, #267 and #268 CLOSED (2026-12-05T22:55:28Z, 2026-12-05T01:33:47Z, 2026-12-05T16:45:49Z); no `v1.1.0` tag; `plugin.json` and `plugin.ref` still 1.0.14.

**Independent review** (`QC review:`, opus; criteria and SHA range only, at 49d2253). It ran `tools/changelog.sh assemble v1.1.0 2026-12-06` in a worktree (exit 0, the 18 fragments deleted, `## v1.1.0 — 2026-12-06` with the schema line) and the whole `bash tests/run.sh` passed there; `tests/host-launch.test.sh` passes with the fragment present and with it removed. It ran `scripts/containers.sh` in a fresh repo with a Dockerfile: 28 `wrote`, 1 `skip`. It confirmed the message texts, the `ruleset-claims` row, the uninstall order and the anchors against the code. No Critical findings.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #194, #267 and #268 closed before the release PR opens | met | `gh issue view` this round; no release PR exists yet |
| 2 | Release PR merged, versions, `## v1.1.0 — <date>` section, fragments removed | not yet checkable — Part 2. Groundwork holds: the reviewer's scratch `assemble` exits 0 and the suite passes on it | reviewer's scratch run |
| 3 | The README and `docs/` match what v1.1.0 does | not met — F17 | `docs/setting-up.md:102`, `docs/quickstart.md` against `.devcontainer/codeo-serve.sh:631` and `tests/serve.test.sh:1003` |
| 4 | `publish v1.1.0` completes | not yet checkable — the engineer's action in Part 2. The obstacle is cleared: the suite passes on an assembled release state | `tests/host-launch.test.sh` |
| 5 | `git ls-remote --tags origin` lists `v1.1.0` | not yet checkable — Part 2 | — |
| 6 | `gh release view v1.1.0` shows the release with `SHA256SUMS` | not yet checkable — Part 2 | — |
| 7 | After a rebuild the plugin reports v1.1.0 | not yet checkable — Part 2 | — |

#### Documentation check

No issue numbers in the added lines under `docs/` and `README.md`. Two added lines carry version-history wording (F22). The rest is below.

#### Findings

F12 (blocking in round 3) — fixed by 213ecba, but see F18 for the order it gives. F13, F14, F15 (non-blocking in round 3) — fixed by 213ecba.

F17 — **blocking**, `/codeo:implement`'s (Q1 answered (a)). `docs/setting-up.md:102` says a pool host "needs `codeo` installed and `codeo update` run on it", and `docs/quickstart.md` says more hosts join with `codeo serve add`. `codeo serve add` runs `codeo serve authorize` on the host, whose `request_login` (`.devcontainer/codeo-serve.sh:159-166`, called at `:631`) dies with `serve: no login recorded: run codeo serve install` without a `serve.conf` `owner=` line, which only `install` writes (asserted by `tests/serve.test.sh:1003`). The home machine then prints `could not authorize the key on … (… codeo must be installed there)`. Fix: say what a pool host needs before `serve add`: `codeo` installed and updated, and a login recorded there by `codeo serve install` (which needs the host's home image), and say the same in the quick start's sentence.

F18 — non-blocking, `/codeo:implement`'s. `docs/setting-up.md` port-change sentence (from 213ecba) reads uninstall, install, then remove and add each pool host. After a reinstall `serve remove` derives the new key (`public_key`), so the old line stays on each host as debris (its private half is gone with the volume, so no exposure). `.devcontainer/README.md:493` gives the order: remove each host, uninstall, install, add each host. Spell that order out.

F19 — non-blocking, `/codeo:implement`'s. `docs/quickstart.md` tells the quick-start reader, whose project is codeo's own repository, to add `openssh-client` to `.devcontainer/Dockerfile`, which already has it (line 13), and says "commit it" where `docs/setting-up.md` says "commit it to the base branch". Say it applies to a Dockerfile without it, or drop it from the quick start.

F20 — non-blocking, `/codeo:implement`'s. `docs/setting-up.md` and `docs/uninstalling.md` give `~/codeo` for `serve.conf`, `pool.conf` and the scripts; for an adopted project the templates use `$HOME/@CODENAME@` (`templates/containers/.devcontainer/codeo-pool.sh:101`, `codeo-serve.sh:146`). Say `~/<codename>` (`~/codeo` for codeo itself).

F21 — non-blocking, already parked in `implement.md`: `docs/setting-up.md` lists only part of what `codeo serve check` reports.

F22 — non-blocking, `/codeo:implement`'s. `docs/quickstart.md` added lines carry version-history wording: "the bare `codeo-home` and `codeo-<N>` are the older names" and "plus any made before containers had owners". Describe them as names without an owner, which `codeo list` also shows.

For the record, not this release: `Config schema: 1 (adds …)` does not match the regex at `tools/changelog.sh:126`, so the release after v1.1.0 needs a fragment that states `Config schema:`. The code and README gap behind F17 is under Notes for `/codeo:triage`. F11 stays the engineer's call before `prepare`.

No issue was filed in this pass.

**Verdict: back to `/codeo:implement`.**

Fix F17 (blocking), and F18 to F20 and F22 if cheap. Then `/codeo:qc` starts a full fifth round.

### Round 5 — 2026-12-06

Graded base: 8dfaa96c896dc85f28e893fcbb973db1447fa0a3

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 286`: no output, exit 0. `overlap.sh --outside 286`: `tests/readme.test.sh`, exit 0 (the recorded, justified deviation; non-blocking). `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line and no environment configured.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`, whole: `all cases passed`, `exit=0`.

**Prerequisites.** `gh issue view`: #194 CLOSED 2026-12-05T22:55:28Z, #267 CLOSED 2026-12-05T01:33:47Z, #268 CLOSED 2026-12-05T16:45:49Z. `plugin.json` and `plugin.ref` are still 1.0.14 / v1.0.14 and no `v1.1.0` tag exists: Part 2.

**Independent review** (`QC review:`, opus; criteria and SHA range only, at 908a85e). It ran `tools/changelog.sh assemble v1.1.0 2026-12-06` in a worktree (every fragment deleted) and the whole `bash tests/run.sh` ended `all cases passed` with no FAIL line; `tests/host-launch.test.sh` passes with the fragment present. It confirmed against the code: the 12 `Config schema:` lines are byte-identical and true (`lib/config-keys.tsv` adds exactly `tools`, `plugin.sha`, `plugin.allow` since v1.0.14); 28 written, 1 kept (`scripts/containers.sh` run in a scratch repo); the 29-line block; 23 entries; the `ruleset-claims` row; that `cmd_authorize` needs a recorded login; the port-change order (remove each pool host, uninstall, install, add each host); the uninstall order; the `~/<codename>` default of `CODEO_SERVE_HOME`; every anchor. No Critical and no Important finding. It did not run the full `release.sh prepare`; the plan's own scratch `prepare` commit did, in the implementing session, and the reviewer's assembled state is the part of it that touches the tests.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #194, #267 and #268 closed before the release PR opens | met | `gh issue view` this round; no release PR exists yet |
| 2 | Release PR merged, versions, `## v1.1.0 — <date>` section, fragments removed | not yet checkable — Part 2. Groundwork holds: the reviewer's scratch `assemble` exits 0 and the suite passes on it | reviewer's scratch run |
| 3 | The README and `docs/` match what v1.1.0 does | met for every line this diff changes, as checked against the code; the gaps below are incomplete wording, not false statements or failing steps | reviewer's line-by-line check; F23 to F30 |
| 4 | `publish v1.1.0` completes | not yet checkable — the engineer's action in Part 2. The obstacle is cleared: the suite passes on an assembled release state | `tests/host-launch.test.sh` |
| 5 | `git ls-remote --tags origin` lists `v1.1.0` | not yet checkable — Part 2 | — |
| 6 | `gh release view v1.1.0` shows the release with `SHA256SUMS` | not yet checkable — Part 2 | — |
| 7 | After a rebuild the plugin reports v1.1.0 | not yet checkable — Part 2 | — |

#### Documentation check

Of the lines this diff adds under `README.md` and `docs/`, a grep for `now`, `no longer`, issue numbers and history wording finds only ordinary present-tense uses and the items under F30. The pages the plan names are all touched.

#### Findings

F17 (blocking in round 4) — fixed by 7e36aa5: `docs/setting-up.md` and `docs/quickstart.md` now name the recorded login a pool host needs. F18, F19, F20 and F22 (non-blocking in round 4) — fixed by 7e36aa5.

F23 — non-blocking, `/codeo:implement`'s. `docs/setting-up.md:96` ("Run `codeo update`, so the host has the current scripts") and the matching sentence in `docs/quickstart.md`, and the paragraph at `docs/updating.md:126`, leave out that for a project other than codeo itself `codeo update` downloads from the project's base branch (`templates/containers/.devcontainer/codeo:876`, `:2038`), so the files must first be refreshed with `containers.sh --force` and committed there (`.devcontainer/README.md:363`). Failures are loud, so Minor; worth fixing before merge.

F24 — non-blocking, `/codeo:implement`'s. `docs/setting-up.md:97` says to add `openssh-client` unconditionally while `docs/quickstart.md` says "when it is not there"; the seed Dockerfile already has it (`templates/containers/.devcontainer/Dockerfile:13`). Harmless; make the two pages agree.

F25 — non-blocking, `/codeo:implement`'s. `docs/setting-up.md:102`: "(which needs its home image; `codeo serve add` stops with `could not authorize the key` on a host without one)" reads as blaming the missing image, but `cmd_authorize` "needs no volume and no home image" and dies on `request_login`; the cause is no recorded login. Reword so the failure is tied to the missing login. Worth fixing before merge.

F26 — non-blocking, `/codeo:implement`'s. `docs/setting-up.md:102` and `docs/quickstart.md` leave out that `add` runs `bash -lc 'codeo serve …'` on the pool host, so `~/.local/bin` must be on the login shell's `PATH` (`.devcontainer/README.md`, "What `add` needs"). Both pages link there; incomplete, not false.

F27 — non-blocking, `/codeo:implement`'s. `docs/uninstalling.md:57-58` removes pool hosts from the pool but does not say to run `codeo serve uninstall` on each pool host, where `docs/setting-up.md` requires `codeo serve install`; each leaves its own forced-command key line, `serve.conf` and volume. Low risk (a restricted key whose private half is on that host's own volume). Worth fixing before merge.

F28 — non-blocking, `/codeo:implement`'s. `docs/quickstart.md` says "The host's `sshd` must run: on macOS turn on Remote Login, and on WSL2 install the container engine inside the distribution"; the WSL2 clause is about the engine, not `sshd`, which also has to run there.

F29 — non-blocking, already parked in `implement.md`: `docs/setting-up.md` lists only part of what `codeo serve check` reports.

F30 — non-blocking, `/codeo:implement`'s. Mild history phrasing on added lines: `docs/quickstart.md` "are still found by `codeo`", "not verified on real machines yet" in `docs/setting-up.md` and `docs/quickstart.md`, and "files from before the stamp" in `docs/updating.md:126`.

For the record, none of it this release: `Config schema: 1 (adds …)` does not match the regex at `tools/changelog.sh:126`, so the release after v1.1.0 needs a fragment that states `Config schema:`; the man page's `pool` mention and the code and README gap behind Q1 are under Notes. F11 (the contradictory `Safe to bump mid-workflow:` headline from `changelog.d/194.md`, and the stale owner sentence in `changelog.d/199.md`) remains the engineer's call before `prepare`.

No issue was filed in this pass.

**Verdict: clear — forward to `/codeo:close`.**

### Round 6 — 2026-12-06

Graded base: 8dfaa96c896dc85f28e893fcbb973db1447fa0a3

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 286`: no output, exit 0. `overlap.sh --outside 286`: `tests/readme.test.sh`, exit 0 (the recorded, justified deviation; non-blocking). `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line and no environment configured.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`, whole: `all cases passed`, `exit=0`.

**Prerequisites.** `gh issue view`: #194 CLOSED 2026-12-05T22:55:28Z, #267 CLOSED 2026-12-05T01:33:47Z, #268 CLOSED 2026-12-05T16:45:49Z.

**Independent review** (`QC review:`, opus; criteria and SHA range only, at 2feac34). It assembled the release state in a worktree (`tools/changelog.sh assemble v1.1.0 2026-12-06`, fragments deleted) and `host-launch`, `readme`, `links`, `release`, `changelog` and `meta-skill` printed `all cases passed` before and after. It confirmed the 12 `Config schema:` lines are identical and true (`lib/config-keys.tsv` adds exactly `tools`, `plugin.sha`, `plugin.allow` since v1.0.14), the 28 written, 1 kept and 29-line counts, the `ruleset-claims` row, and the host-service and pool steps against `codeo-serve.sh` and `codeo-pool.sh` (install needs the home image; `authorize` dies on `request_login` without a recorded login; `remove` needs the key on the volume; a port change needs uninstall then install; the uninstall order on the home machine and on each pool host). It found one Important defect (F31) and five Minor ones.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #194, #267 and #268 closed before the release PR opens | met | `gh issue view` this round; no release PR exists yet |
| 2 | Release PR merged, versions, `## v1.1.0 — <date>` section, fragments removed | not yet checkable — Part 2. Groundwork holds: the reviewer's scratch `assemble` exits 0 and the suites pass on it | reviewer's scratch run |
| 3 | The README and `docs/` match what v1.1.0 does | not met — `docs/setting-up.md:96` says `codeo update` downloads from the project's base branch with no exception for codeo itself, where it downloads the newest release tag (F31) | `.devcontainer/codeo` `upd_mode` (1981), `upd_resolve` (2029-2037), man page line 619 |
| 4 | `publish v1.1.0` completes | not yet checkable — the engineer's action in Part 2. The obstacle is cleared: the suites pass on an assembled release state | `tests/host-launch.test.sh` |
| 5 | `git ls-remote --tags origin` lists `v1.1.0` | not yet checkable — Part 2 | — |
| 6 | `gh release view v1.1.0` shows the release with `SHA256SUMS` | not yet checkable — Part 2 | — |
| 7 | After a rebuild the plugin reports v1.1.0 | not yet checkable — Part 2 | — |

#### Documentation check

A grep of the lines this diff adds under `README.md` and `docs/` for `now`, `no longer` and issue numbers finds only the history-flavoured phrases already recorded as F30. The round-6 lines were each read against the code.

#### Findings

F23 to F25, F27 and F28 (non-blocking in round 5) — fixed by 246dcf4, with F23's wording the cause of F31 below.

F31 — blocking, `/codeo:implement`'s. `docs/setting-up.md:96` (step 1 of "Running on the host"): "Run `codeo update` … It downloads them from the project's base branch, so in a project other than codeo itself, first run …". The first sentence is true only for an adopted project. In codeo's own repository `upd_mode` is `releases` and `codeo update` downloads from the highest `vX.Y.Z` tag, "never from main" (`.devcontainer/codeo:619`, `upd_mode` at `:1981`, `upd_resolve` at `:2029`). A codeo developer following the page after it reaches `main` but before v1.1.0 is tagged gets v1.0.14 scripts without `codeo-serve.sh` or `codeo-pool.sh`, and step 3 fails. `docs/quickstart.md` scopes the same sentence correctly. Fix: scope the sentence to adopted projects and say codeo's own command downloads the newest release.

F32 — non-blocking, `/codeo:implement`'s. `docs/setting-up.md` (step 3 and the pool paragraph) and `docs/uninstalling.md` name the volume `codeo-serve-<owner>`; in an adopted project it is `<codename>-serve-<owner>` (`templates/containers/.devcontainer/codeo-serve.sh:387`). Predates round 6 for most of these lines.

F33 — non-blocking, `/codeo:implement`'s. The `docs/container-templates.md:28` row lists the names `codeo-container.sh` takes from `@CODENAME@` but omits the `<codename>-serve-<owner>` volume (`codeo-container.sh:627`). True but incomplete.

F34 — non-blocking, `/codeo:implement`'s. `docs/quickstart.md` says a pool host needs `codeo`, `codeo update` and `codeo serve install`, and leaves out the home image and a running `sshd`, which `install` needs. The script's own error names the fix.

F35 — non-blocking, already parked as F29: the `codeo serve check` list in `docs/setting-up.md` and the quick start is partial.

F36 — non-blocking, cosmetic: all 12 fragments carry the same `Config schema:` line, including those that added no key, while #201 and #265 carry none. Only the assembled line ships.

Not this diff's, recorded for triage in Notes: `Config schema: 1 (adds …)` does not match the regex at `tools/changelog.sh:126`, so the release after v1.1.0 needs a fragment that states the schema (which also differs from `docs/release-checklist.md:136`). F11 and the stale owner sentence in `changelog.d/199.md` remain the engineer's call before `prepare`.

No issue was filed in this pass.

**Verdict: back to `/codeo:implement`.**

### Round 7 — 2026-12-06

Graded base: 8dfaa96c896dc85f28e893fcbb973db1447fa0a3

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 286`: no output, exit 0. `overlap.sh --outside 286`: `tests/readme.test.sh`, exit 0 (the recorded, justified deviation; non-blocking). `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line and no environment configured.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`, whole: `all cases passed`, `exit=0`.

**Prerequisites.** `gh issue view`: #194 CLOSED 2026-12-05T22:55:28Z, #267 CLOSED 2026-12-05T01:33:47Z, #268 CLOSED 2026-12-05T16:45:49Z.

**Independent review** (`QC review:`, opus; criteria and SHA range only, at a72a2ed). In a scratch worktree it ran `tools/changelog.sh assemble v1.1.0 2026-12-06`: `changelog.d/` ended empty, the section opens `Config schema: 1 (adds the optional …)`, and `host-launch`, `readme`, `quickstart`, `meta-skill`, `live-signal` and `issue-skill` printed `all cases passed`; with the fragments present `host-launch` and `readme` pass too. It confirmed the 12 `Config schema:` lines are byte-identical and true, the counts (28 written, 1 skipped; the 29-line block; 23 entries; `ruleset-claims`), the exact messages against `lock.sh`, `claim.sh`, `intake.sh`, `codeo-pool.sh` and `cleanup.sh`, rebuild-before-install, the two download sources of `codeo update` (`upd_mode`, `upd_resolve`), the port-change and uninstall orders, and every anchor. It found one Important defect and six Minor ones.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #194, #267 and #268 closed before the release PR opens | met | `gh issue view` this round; no release PR exists yet |
| 2 | Release PR merged, versions, `## v1.1.0 — <date>` section, fragments removed | not yet checkable — Part 2. Groundwork holds: the reviewer's scratch `assemble` exits 0 and the suites pass on it | reviewer's scratch run |
| 3 | The README and `docs/` match what v1.1.0 does | not met — the host-service steps in `docs/setting-up.md` and `docs/quickstart.md` promise that `/codeo:init` starts the container on the host, which is false for an already-adopted project that has not refreshed its seed `init.md` (F37) | `templates/containers/.codeo/overlays/init.md` ("Try the host service first", 6 `home-launch` mentions; none in `v1.0.14`), `.devcontainer/README.md:369` step 7, `changelog.d/268.md:9` |
| 4 | `publish v1.1.0` completes | not yet checkable — the engineer's action in Part 2. The obstacle is cleared: the suites pass on an assembled release state | `tests/host-launch.test.sh` |
| 5 | `git ls-remote --tags origin` lists `v1.1.0` | not yet checkable — Part 2 | — |
| 6 | `gh release view v1.1.0` shows the release with `SHA256SUMS` | not yet checkable — Part 2 | — |
| 7 | After a rebuild the plugin reports v1.1.0 | not yet checkable — Part 2 | — |

#### Documentation check

The lines this diff adds under `README.md` and `docs/` were read against the code, and the reviewer's checks are above. The history-flavoured phrases are F43.

#### Findings

F31 (blocking in round 6) — fixed by 555089e: `docs/setting-up.md` step 1 now says that codeo's own `codeo update` downloads the newest release tag and another project's downloads its base branch.

F37 — blocking, `/codeo:implement`'s. `docs/setting-up.md:92-98` ("On the host, in this order") and `docs/quickstart.md:168` address an already-adopted project and promise that `/codeo:init` run in the home container starts the issue's container on the host. The instruction that makes `/codeo:init` call `home-launch.sh` lives only in the seed `.codeo/overlays/init.md` (the "Try the host service first" paragraph; `templates/containers/.codeo/overlays/init.md` has six `home-launch` mentions, the `v1.0.14` template none), and `containers.sh --force` never rewrites a seed. A reader who completes the steps gets a working service while `/codeo:init` keeps printing the manual commands. `.devcontainer/README.md:369` (step 7) and `changelog.d/268.md:9` say so; neither page does. Fix: add a step to both pages for a project that already has `.codeo/overlays/init.md`: delete it and run `containers.sh` again (keeping a copy of any edits), or copy the paragraph by hand.

F38 — non-blocking, `/codeo:implement`'s; fix with F37. `docs/setting-up.md:93-94` ("commit the refreshed files there", "commit it to the base branch") and `docs/quickstart.md:168` say commit and never push, while `codeo update` downloads from `raw.githubusercontent.com/<slug>/<base>`, so a local-only commit gives stale scripts or a failed download. `docs/container-templates.md` says "commit … and push" for the same idea.

F39 — non-blocking: the serve volume is named `codeo-serve-<owner>` on `docs/setting-up.md` and `docs/uninstalling.md`, `<codename>-serve-<owner>` in an adopted project (`templates/containers/.devcontainer/codeo-serve.sh:387`); `docs/container-templates.md:31` omits it from the `@CODENAME@` names (F32 and F33 of round 6).

F40 — non-blocking: pool-host prerequisites omit how to get the home image on a pool host (`codeo home`, with `gh auth login`) and, in the quick start, the image and login altogether (F34 of round 6). `install` dies with "run codeo home --rebuild first".

F41 — non-blocking: `docs/troubleshooting.md:52` says the `pool:` prefix comes only from `codeo serve add` and `remove`; with a non-empty `pool.conf`, `codeo shell`, `rm` and `done` also reach `pool_holder` and print `pool: cannot tell who you are…` (`codeo-pool.sh:414`, `.devcontainer/codeo:1233-1250`), and `done` is missing from the symptom's command list.

F42 — non-blocking: the "example" doctor output at `docs/setting-up.md:133-146` pairs `plugin pin v1.0.14` and `this plugin is 1.0.14` with 28 written files and an `ok ruleset-claims` row that no 1.0.14 run produces. It is labelled an example.

F43 — non-blocking: temporal phrasing on system pages: "not verified on real machines yet" (`docs/setting-up.md:100`, `docs/quickstart.md:168`) and "are still found by `codeo`" (`docs/quickstart.md:23`) (F30).

F44 — non-blocking: `docs/quickstart.md:150` says `codeo list` shows "your own … sandboxes", but `cmd_list` lists every `codeo-<N>` sandbox; sandboxes are not owner-named.

For the record, none of it this release: `Config schema: 1 (adds …)` does not match the regex at `tools/changelog.sh:126`, so the release after v1.1.0 needs a fragment that states the schema. `.devcontainer/README.md:363` gives the order `codeo update` then `--force`, the reverse of `docs/setting-up.md`. F11 and the stale owner sentence in `changelog.d/199.md` remain the engineer's call before `prepare`.

No issue was filed in this pass.

**Verdict: back to `/codeo:implement`.**

### Round 8 — 2026-12-06

Graded base: 8dfaa96c896dc85f28e893fcbb973db1447fa0a3

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 286`: no output, exit 0. `overlap.sh --outside 286`: `tests/readme.test.sh`, exit 0 (the recorded, justified deviation; non-blocking). `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line and no environment configured.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`, whole: `all cases passed`, `exit=0`.

**Prerequisites.** `gh issue view`: #194 CLOSED 2026-12-05T22:55:28Z, #267 CLOSED 2026-12-05T01:33:47Z, #268 CLOSED 2026-12-05T16:45:49Z.

**Independent review** (`QC review:`, opus; criteria and SHA range only, at 8a6c5a5). In a scratch worktree it ran `tools/changelog.sh assemble v1.1.0 2026-12-06` (exit 0, `Config schema: 1 (adds …)`, every fragment deleted): `tests/host-launch.test.sh` and `tests/readme.test.sh` pass, and the whole `bash tests/run.sh` ended `all cases passed`, rc 0. With the fragments present `release`, `changelog` and `meta-skill` pass. It confirmed the 12 identical `Config schema:` lines and that `lib/config-keys.tsv` adds exactly `tools`, `tools.[]`, `plugin.sha`, `plugin.allow` and `plugin.allow.[]` since `v1.0.14`, the counts (28 written, 1 kept; the 29-line block; 23 entries; the `ruleset-claims` row), the exact messages against the scripts, the download sources of `codeo update`, the port-change and uninstall orders, and every anchor. It graded three findings Important. I checked the two procedural ones against the code: `ensure_clone` (`.devcontainer/codeo-container.sh:646`) clones only when `/workspaces/<folder>/.git` is absent and otherwise keeps the clone, `.devcontainer/scripts/devcontainer-start.sh` has no `git pull` or `fetch`, and `run_script` (`.devcontainer/codeo:1216`) runs `$(home_dir)/<script>`, the copy only `codeo update` refreshes.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #194, #267 and #268 closed before the release PR opens | met | `gh issue view` this round; no release PR exists yet |
| 2 | Release PR merged, versions, `## v1.1.0 — <date>` section, fragments removed | not yet checkable — Part 2. Groundwork holds: the reviewer's scratch `assemble` exits 0 and the suite passes on it | reviewer's scratch run |
| 3 | The README and `docs/` match what v1.1.0 does | not met — two procedures promise a result their steps do not reach: step 4 of "Running on the host" (F45) and the refresh paragraph in `docs/updating.md:126` (F46) | `.devcontainer/codeo-container.sh:646` (`ensure_clone`), `.devcontainer/scripts/devcontainer-start.sh`, `.devcontainer/codeo:1216` (`run_script`), `.devcontainer/codeo-container.sh:601` and `:610` (the `codeo.dockerfile.sha256` label) |
| 4 | `publish v1.1.0` completes | not yet checkable — the engineer's action in Part 2. The obstacle is cleared: the suites pass on an assembled release state | `tests/host-launch.test.sh` |
| 5 | `git ls-remote --tags origin` lists `v1.1.0` | not yet checkable — Part 2 | — |
| 6 | `gh release view v1.1.0` shows the release with `SHA256SUMS` | not yet checkable — Part 2 | — |
| 7 | After a rebuild the plugin reports v1.1.0 | not yet checkable — Part 2 | — |

#### Documentation check

The lines this diff adds were read against the code and the reviewer's checks are above. The history-flavoured phrases are F48.

#### Findings

F37 and F38 (blocking in round 7 for F37) — fixed by 36145af: `docs/setting-up.md` has the seed `init.md` step and both pages say "commit and push".

F45 — blocking, `/codeo:implement`'s. Step 4 of "Running on the host" in `docs/setting-up.md`, and the sentence in `docs/quickstart.md` that points to it, tell the reader to delete `.codeo/overlays/init.md` and run `containers.sh`, and stop. `/codeo:init` runs in the home container and reads the overlay from that container's clone, which comes from origin; `ensure_clone` keeps an existing clone and nothing pulls. So a reader who follows the step still gets the manual commands, the result the step promises to fix. The step needs to say to commit and push the file to the base branch and then pull it in the home container's clone. The same holds for the managed files of step 1 (for example `.devcontainer/scripts/home-launch.sh`) when a home container already exists.

F46 — blocking, `/codeo:implement`'s. `docs/updating.md:126` gives the refresh as `containers.sh --check`, `--force`, then `codeo home --rebuild` or `codeo issue <N> --rebuild` "so the image check can verify the rebuilt image". The rebuild runs `$(home_dir)/codeo-container.sh`, the copy that writes the `codeo.dockerfile.sha256` label, and only `codeo update` refreshes it; in an adopted project `codeo update` downloads from the base branch, so the refreshed files must be committed and pushed first. Without those two steps the rebuild uses the old launcher and the image check stays unverifiable, and the paragraph contradicts step 1 of `docs/setting-up.md`.

F47 — non-blocking, `/codeo:implement`'s; cheapest fixed with F45 and F46. `docs/setting-up.md` (step 3) and `docs/uninstalling.md` name the volume `codeo-serve-<owner>`; in an adopted project it is `<codename>-serve-<owner>` (`templates/containers/.devcontainer/codeo-serve.sh:387`, `codeo-container.sh:627`). The failure is loud, `docker volume rm` of a name that does not exist, so I keep it non-blocking as in rounds 6 and 7 (F32, F39). The same pages already say `~/<codename>`.

F48 — non-blocking: version-history wording on added lines: "are still found by `codeo`" (`docs/quickstart.md:23`), "not verified on real machines yet" (`docs/setting-up.md`, `docs/quickstart.md`), "the older `codeo-<N>`" (`docs/home-checkout.md`) (F30, F43).

F49 — non-blocking: the pool-host prerequisites are spread over two pages and omit how to get the home image on a pool host (`codeo home`, with `gh auth login` there); `install` dies with "run codeo home --rebuild first" (F34, F40).

F50 — non-blocking: the `codeo serve check` list is partial; it also reports the recorded login against `gh` and whether the home container mounts the volume (F29, F35).

F51 — non-blocking: `docs/handoff.md` and `docs/skills.md` say `left for <login>`, while `cleanup.sh` prints the branch's login label (`${label%%/*}`); the two are usually the same.

For the record, none of it this release: `Config schema: 1 (adds …)` does not match the regex at `tools/changelog.sh:126`, so the release after v1.1.0 needs a fragment that states the schema. `.devcontainer/README.md` step 1 gives `codeo update` before `--force`, the reverse of `docs/setting-up.md`; F11 and the stale owner sentence in `changelog.d/199.md` remain the engineer's call before `prepare`.

No issue was filed in this pass.

**Verdict: back to `/codeo:implement`.**

### Round 9 — 2026-12-06

Graded base: 8dfaa96c896dc85f28e893fcbb973db1447fa0a3

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 286`: no output, exit 0. `overlap.sh --outside 286`: `tests/readme.test.sh`, exit 0 (the recorded, justified deviation; non-blocking). `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line and no environment configured.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`, whole: `all cases passed`, `exit=0`.

**Prerequisites.** `gh issue view`: #194 CLOSED 2026-12-05T22:55:28Z, #267 CLOSED 2026-12-05T01:33:47Z, #268 CLOSED 2026-12-05T16:45:49Z.

**Independent review** (`QC review:`, opus; criteria and SHA range only, at d933637, told to walk each changed procedure end to end for codeo's own repository and an adopted project, with and without a home container). In a scratch worktree it ran `tools/changelog.sh assemble v1.1.0 2026-12-06` (every fragment deleted, `## v1.1.0 — 2026-12-06` written with the `Config schema: 1 (adds …)` line): `tests/host-launch.test.sh` and `tests/readme.test.sh` pass with the fragments present and after the assembly, and by grep no other test reads `changelog.d/<N>.md`. It confirmed the 12 identical `Config schema:` lines and that `lib/config-keys.tsv` adds exactly `tools`, `tools.[]`, `plugin.sha`, `plugin.allow` and `plugin.allow.[]` since `v1.0.14`; the counts (19 templates plus 10 scripts, 28 written, 1 kept; the 29-line block; 23 entries; the `ruleset-claims` row); the exact messages against `lock.sh`, `claim.sh`, `intake.sh`, `cleanup.sh`, `codeo-pool.sh` and the completion notes; that the host-service steps run in the order written for each reader (`upd_mode` and `upd_resolve` for both download sources, `codeo home --rebuild` before `serve install`, the pull of the kept clone, the port-change order, the uninstall order); and `choose_context` against the rewritten "repository is public" bullets. It found no Critical and no Important defect and six Minor items. It did not run the whole `tests/run.sh` after the assembly; this pass ran it on the branch as it stands.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #194, #267 and #268 closed before the release PR opens | met | `gh issue view` this round; no release PR exists yet |
| 2 | Release PR merged, versions, `## v1.1.0 — <date>` section, fragments removed | not yet checkable — Part 2. Groundwork holds: the reviewer's scratch `assemble` exits 0 and the touched tests pass on it | reviewer's scratch run |
| 3 | The README and `docs/` match what v1.1.0 does | met for every line this diff changes, checked against the code; the gaps below are incomplete wording, not false statements or failing steps | reviewer's line-by-line and end-to-end check; F48 to F58 |
| 4 | `publish v1.1.0` completes | not yet checkable — the engineer's action in Part 2. The obstacle is cleared: the touched tests pass on an assembled release state | `tests/host-launch.test.sh` |
| 5 | `git ls-remote --tags origin` lists `v1.1.0` | not yet checkable — Part 2 | — |
| 6 | `gh release view v1.1.0` shows the release with `SHA256SUMS` | not yet checkable — Part 2 | — |
| 7 | After a rebuild the plugin reports v1.1.0 | not yet checkable — Part 2 | — |

#### Documentation check

The lines this diff adds under `README.md` and `docs/` were read against the code, and the reviewer walked each changed procedure. The history-flavoured phrases are F57.

#### Findings

F45 and F46 (blocking in round 8) — fixed by 2ea95eb: step 4 of "Running on the host" in `docs/setting-up.md` ends with commit and push to the base branch and a pull in the home container's clone, and `docs/updating.md` gives the order `--check`, `--force`, commit and push, `codeo update`, then the rebuild. F47 (non-blocking in round 8) — fixed by 2ea95eb: the volume is `<codename>-serve-<owner>` where the pages speak for any project.

F48 — non-blocking, `/codeo:implement`'s. `docs/setting-up.md` step 1 and the quick start say `codeo update` gives the host the current scripts. A host upgrading from `v1.0.14` fetches only the container, sandbox, host, track and `codeo` scripts with its first `codeo update`; `codeo-serve.sh` and `codeo-pool.sh` arrive through `ensure_home` on the first `codeo serve …`, from `raw_base`, which is `main` in codeo's own repository and is not checked against `SHA256SUMS`. The steps work; the "never from `main`" sentence is not true of those two files. Running `codeo update` twice closes it.

F49 — non-blocking: the pool-host prerequisites omit that `serve install` there also needs `codeo home` run there (or an image built), a signed-in `gh`, `ssh-keygen` and a readable `sshd` host key; each is a `cmd_install` die condition (F34, F40, F49 of rounds 6 to 8).

F50 — non-blocking: step 4 ties the pull of the home container's clone to "a project that already has `.codeo/overlays/init.md`", so a reader whose overlay is already current may skip it and keep an outdated `home-launch.sh`; the step's last sentence partly covers it.

F51 — non-blocking: the example block at `docs/setting-up.md` shows "28 written, 1 kept" next to `plugin pin v1.0.14` and `this plugin is 1.0.14`, which no 1.0.14 run produces. It is labelled an example (F42).

F52 — non-blocking: `docs/uninstalling.md` does not mention `serve.known_hosts` and `pool.known_hosts`, or that `codeo home --rebuild`, suggested for the image, starts a home container that then holds the serve volume.

F53 — non-blocking: the `codeo serve check` list is partial (F29, F35, F50 of earlier rounds).

F54 — non-blocking: `docs/troubleshooting.md` and the man page: the man page at `.devcontainer/codeo:2884` still lists `pool` among the commands that print the identity error, while troubleshooting says there is no `codeo pool` command. The man page is outside this diff; recorded for triage.

F55 — non-blocking: `changelog.d/268.md` body says "`pool.conf` in `~/codeo` (written to the `codeo-serve-<owner>` volume)"; unchanged text, and it will appear in the v1.1.0 notes next to the `<codename>` form the docs now use.

F56 — non-blocking: the `close.md` overlay matches the lock's `volume:` against `^@CODENAME@-[0-9]+$`, which owner-named volumes such as `codeo-alice-12` no longer match; product behaviour outside this diff.

F57 — non-blocking: version-history wording on added lines: "are still found by `codeo`" (`docs/quickstart.md:250`), "not verified on real machines yet" (`docs/setting-up.md`, `docs/quickstart.md`) (F30, F43, F48 of earlier rounds).

F58 — non-blocking: `Config schema: 1 (adds …)` does not match the regex at `tools/changelog.sh:126`, so the release after v1.1.0 needs a fragment that states the schema.

F11 (the `Safe to bump mid-workflow:` headline from `changelog.d/194.md` that contradicts itself) and the stale owner sentence in `changelog.d/199.md` remain the engineer's call before `prepare`.

No issue was filed in this pass.

**Verdict: clear — forward to `/codeo:close`.**

### Round 10 — 2026-12-06

Graded base: 8dfaa96c896dc85f28e893fcbb973db1447fa0a3

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 286`: no output, exit 0. `overlap.sh --outside 286`: `tests/readme.test.sh`, exit 0 (the recorded, justified deviation; non-blocking). `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line and no environment configured.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`, whole: `all cases passed`, `exit=0`.

**Prerequisites.** `gh issue view`: #194 CLOSED 2026-12-05T22:55:28Z, #267 CLOSED 2026-12-05T01:33:47Z, #268 CLOSED 2026-12-05T16:45:49Z.

**Independent review** (`QC review:`, opus; criteria and SHA range only, at 95978fe, told to walk each changed procedure for each reader, including a host whose launcher is older than the host service). In a scratch worktree it ran `tools/changelog.sh assemble v1.1.0 2026-12-06`: `tests/host-launch.test.sh` passes with the fragments present and after the assembly, and after it `readme`, `quickstart`, `changelog`, `meta-skill`, `live-signal`, `issue-skill` and `cmd-mode` pass too. It confirmed the 12 identical `Config schema:` lines and that `lib/config-keys.tsv` adds exactly `tools`, `plugin.sha` and `plugin.allow` since `v1.0.14`, the counts (29 files, 28 written, 1 kept; the 29-line block; 23 entries), the exact messages against the scripts, the uninstall order, the pool-host prerequisite and the port-change order. It found one Important defect and six Minor items. I checked the Important one against the code: `local_checkout` (`.devcontainer/codeo:1205`) only requires a `.devcontainer/Dockerfile` and a matching origin, and `choose_context` (`.devcontainer/codeo-container.sh:421`) uses that directory for `home` (`fresh_only` 0) without looking at its branch.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #194, #267 and #268 closed before the release PR opens | met | `gh issue view` this round; no release PR exists yet |
| 2 | Release PR merged, versions, `## v1.1.0 — <date>` section, fragments removed | not yet checkable — Part 2. Groundwork holds: the reviewer's scratch `assemble` exits 0 and the touched tests pass on it | reviewer's scratch run |
| 3 | The README and `docs/` match what v1.1.0 does | not met — step 2 of "Running on the host" leads to an image without `ssh` when the host checkout the rebuild runs in is stale, and `codeo serve check` still passes (F59) | `.devcontainer/codeo:1205` (`local_checkout`), `.devcontainer/codeo-container.sh:421` (`choose_context`) |
| 4 | `publish v1.1.0` completes | not yet checkable — the engineer's action in Part 2. The obstacle is cleared: the touched tests pass on an assembled release state | `tests/host-launch.test.sh` |
| 5 | `git ls-remote --tags origin` lists `v1.1.0` | not yet checkable — Part 2 | — |
| 6 | `gh release view v1.1.0` shows the release with `SHA256SUMS` | not yet checkable — Part 2 | — |
| 7 | After a rebuild the plugin reports v1.1.0 | not yet checkable — Part 2 | — |

#### Documentation check

The lines this diff adds were read against the code and the reviewer walked each changed procedure. The history-flavoured phrases were recorded in earlier rounds (F57 of round 9).

#### Findings

F48 and F50 (non-blocking in round 9) — fixed by 5ea5a57: step 1 says a launcher that predates the host service learns the two scripts on its second `codeo update`, and the pull of the home container's clone is its own step 5 for every project.

F59 — blocking, `/codeo:implement`'s. Step 2 of "Running on the host" in `docs/setting-up.md`, and the sentence in `docs/quickstart.md`, say to add `openssh-client` to the Dockerfile, commit and push it to the base branch, then run `codeo home --rebuild`. `codeo home` builds from the local checkout whenever it runs inside a clone of the repository that has `.devcontainer/Dockerfile`, whatever branch that clone is on and however stale: `local_checkout` checks only the Dockerfile and the origin slug, and `choose_context` uses the directory for `home` with no branch or freshness check. A project whose rulesets require a pull request on `main` cannot push directly, so the clone the engineer runs `codeo` from does not have the change until it is pulled; the rebuilt image then has no `ssh`, `codeo serve check` still passes because it does not look inside the container, and `/codeo:init` keeps printing the manual commands because `home-launch.sh` needs `ssh`. Steps 1 and 5 do not cover it: step 1's scripts come from the base branch through `codeo update`, and step 5 pulls only the home container's clone. The step needs to say to run `codeo home --rebuild` from a clone that has the change (pull it first), or from outside any clone.

F60 — non-blocking, `/codeo:implement`'s; fix with F59. `docs/setting-up.md` step 1 says right after the older-launcher sentence that codeo's own `codeo update` downloads "from the newest release tag, never from `main`". The `v1.0.14` launcher's `raw_base` is the `main` branch, so that first update downloads from `main`, and `ensure_home` also fetches missing scripts from `main`. The end state is fine; the sentence is not true for the reader the previous sentence addresses. Also, the second `codeo update` is not strictly needed, since `codeo serve install` reaches `ensure_home`.

F61 — non-blocking, `/codeo:implement`'s; fix with F59. `docs/quickstart.md` says "the last step of *Running on the host* says how" to refresh the `init.md` seed. Since 5ea5a57 the refresh is step 4 and the last step is step 5, the pull. The quick start also lacks the older-launcher note and the pull "in every project".

F62 — non-blocking: the `sshd` requirement and `ssh-keygen` are stated after the numbered list that says "in this order", while `codeo serve install` (step 3) already stops without the host key (`codeo-serve.sh:555`). The message says what to do.

F63 — non-blocking: `docs/updating.md` credits the launcher with writing the image's Dockerfile hash; the label is written by `codeo-container.sh` (`codeo-container.sh:601`), which the same update downloads and the launcher runs.

F64 — non-blocking: the "What stays on the host" list in `docs/uninstalling.md` omits the containers (`codeo-<owner>-home`, `codeo-<owner>-<N>`), the `codeo-dev:*` images and the volumes (`codeo-gh-<owner>`, `codeo-git-<owner>`, each issue's volume), so a reader takes it as complete.

F65 — non-blocking: the example transcript in `docs/setting-up.md` shows "28 written, 1 kept" next to `plugin pin v1.0.14` and `this plugin is 1.0.14`, which no single run produces. It is labelled an example (F42, F51).

F66 — non-blocking, outside this diff, ships in v1.1.0: `.devcontainer/codeo` help text (lines 262 to 263) and the man page (line 2802) say a pool host needs `codeo update` run on it and not `codeo serve install`, which `docs/setting-up.md` now says the other way round and `cmd_authorize` agrees with. `.devcontainer/README.md` "What `add` needs" also omits the pool host's `codeo serve install`. Both are for `/codeo:triage`, or a change the engineer chooses to put in this release.

F67 — non-blocking, outside this diff: the man page at `.devcontainer/codeo:2884` still lists `pool` among the commands that print the identity error.

F68 — non-blocking: `Config schema: 1 (adds …)` does not match the regex at `tools/changelog.sh:126`, so the release after v1.1.0 needs a fragment that states the schema; `tests/release.test.sh:176` anticipates it.

F11 and the stale owner sentence in `changelog.d/199.md` remain the engineer's call before `prepare`.

No issue was filed in this pass.

**Verdict: back to `/codeo:implement`.**

### Round 11 — 2026-12-06

Graded base: 8dfaa96c896dc85f28e893fcbb973db1447fa0a3

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). `overlap.sh 286`: no output, exit 0. `overlap.sh --outside 286`: `tests/readme.test.sh`, exit 0 (the recorded, justified deviation; non-blocking). `scope.sh origin/main HEAD`: `suite.shell=true`; no `deploy=` line and no environment configured.

**Build.** Suite `shell`, `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh`, whole: `all cases passed`, `exit=0`.

**Prerequisites.** `gh issue view`: #194 CLOSED 2026-12-05T22:55:28Z, #267 CLOSED 2026-12-05T01:33:47Z, #268 CLOSED 2026-12-05T16:45:49Z.

**Independent review** (`QC review:`, opus; criteria and SHA range only, at cbbfc7c, told to walk each changed procedure for each reader, now including a project whose base branch requires a pull request). It reported no Critical and no Important defect. In a scratch worktree it ran `tools/changelog.sh assemble v1.1.0 2026-12-06`: it succeeded, produced `Config schema: 1 (adds the optional …)`, deleted the fragments, and `CHANGELOG.md` names `#268` five times. `tests/host-launch.test.sh` passes with the fragments present and after the assembly, and fails with `changelog.d/268.md does not name #268` when the fragment lacks the number; `tests/readme.test.sh` passes after the assembly too. It confirmed the 12 identical `Config schema:` lines, that `lib/config-keys.tsv` adds exactly `tools`, `plugin.sha` and `plugin.allow` since `v1.0.14`, the counts (a scratch `containers.sh` run wrote 29 files with the Dockerfile skipped; the 29-line block; 23 entries), the exact messages against the scripts, the host-service order (`serve install` needs the home image, so step 2 precedes step 3), that `codeo home --rebuild` builds from the local checkout whatever branch it is on, that `ensure_clone` keeps an existing clone and nothing else pulls it (so step 5 is needed), the port-change order and the uninstall order. It ran no full suite of its own; the full suite result above is this pass's.

#### Criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | #194, #267 and #268 closed before the release PR opens | met | `gh issue view` this round; no release PR exists yet |
| 2 | Release PR merged, versions, `## v1.1.0 — <date>` section, fragments removed | not yet checkable — Part 2. Groundwork holds: the reviewer's scratch `assemble` exits 0 and the touched tests pass on it | reviewer's scratch run |
| 3 | The README and `docs/` match what v1.1.0 does | met for this branch's changes: no changed procedure ends in a broken or unsafe state for any reader the reviewer walked, and F59 to F61 hold. Non-blocking wording gaps remain (F69 to F77) | `docs/setting-up.md` steps 1 to 5, `docs/quickstart.md`, `.devcontainer/codeo:1205`, `.devcontainer/codeo-container.sh:421`; `tests/run.sh` |
| 4 | `publish v1.1.0` completes | not yet checkable — the engineer's action in Part 2. The obstacle is cleared: the touched tests pass on an assembled release state | `tests/host-launch.test.sh` |
| 5 | `git ls-remote --tags origin` lists `v1.1.0` | not yet checkable — Part 2 | — |
| 6 | `gh release view v1.1.0` shows the release with `SHA256SUMS` | not yet checkable — Part 2 | — |
| 7 | After a rebuild the plugin reports v1.1.0 | not yet checkable — Part 2 | — |

#### Documentation check

The lines this diff adds or changes were read against the code and the reviewer walked each changed procedure. F59 (blocking in round 10) is fixed by 096bcab, and F60 and F61 (non-blocking in round 10) by the same commit. Version-history phrasing remains in two places (F74).

#### Findings

F59 (blocking in round 10) — fixed by 096bcab: step 2 says to pull the pushed Dockerfile change in the clone `codeo` is run from and to run `codeo home --rebuild` there. The reviewer confirmed it against `choose_context`.

F60 and F61 (non-blocking in round 10) — fixed by 096bcab.

F69 — non-blocking, `/codeo:implement`'s: step 1 of "Running on the host" says the older launcher's first `codeo update` replaces the launcher "from `main`". That holds in codeo's own repository; an older launcher in an adopted project downloads from the project's base branch (the template's `raw_base`), so it is false for a project whose base branch is `develop`. The next sentence partly corrects it.

F70 — non-blocking: steps 1, 2 and 4, the quick start paragraph and the `updating.md` paragraph say to commit and push to the base branch. A base branch that requires a pull request (the state `/codeo:doctor` `ruleset-base` asks for) refuses the push, and the later steps work only after the merge: `codeo update` downloads from the base branch and step 5 pulls it. The pages never say to merge before the next step, so a reader who opens a pull request and carries on gets the old launcher or an image without `ssh`. Recoverable, not unsafe.

F71 — non-blocking: `docs/updating.md` credits the launcher with writing the image's Dockerfile hash; `codeo-container.sh` writes the label. This repeats F63 of round 10.

F72 — non-blocking: `<plugin>` in steps 1 and 4 must be a plugin that has the host service; with a `v1.0.14` plugin `containers.sh` writes an `init.md` without the "Try the host service first" paragraph. Implied by context, not stated.

F73 — non-blocking: the `sshd` requirement and the host key come after the numbered list, while step 3 needs them. This repeats F62.

F74 — non-blocking: "not verified on real machines yet" (`docs/setting-up.md`, `docs/quickstart.md`) and "files from before the stamp" (`docs/updating.md`) are version-history wording.

F75 — non-blocking: the "What stays on the host" list in `docs/uninstalling.md` omits the containers, images and volumes, and says "after removing the home container" without saying how. This repeats F64.

F76 — non-blocking: in `tests/readme.test.sh`, the comment "README.md links the quick start … and its adoption transcript counts the 28 files" reads as if the transcript were in the README; it is in `docs/setting-up.md`. The header line was fixed.

F77 — non-blocking, for a later release: after v1.1.0's section says `Config schema: 1 (adds …)`, the next `assemble` whose fragments name no schema fails with `cannot read Config schema from CHANGELOG.md`, because the regex at `tools/changelog.sh:126` accepts only `N` or `N (unchanged)`. This repeats F68; changing the tool is out of scope.

F62 to F68 (round 10) and F49 to F58 (round 9) stand as recorded, non-blocking. F11 and the stale owner sentence in `changelog.d/199.md` remain the engineer's call before `prepare`.

No issue was filed in this pass.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-06 — round 1: suite green, review run, two blocking doc findings, back to implement · cost: codeo 1.0.14 · 6m · opus-5-5 254k in + 8.8M cached / 27k out · sonnet-5-5 100k in + 263k cached / 904 out
- 2026-12-06 — round 2: suite green, review run, F1-F5 fixed, one new blocking doc finding (F6), back to implement · cost: codeo 1.0.14 · 11m · opus-5-5 301k in + 7.7M cached / 27k out · sonnet-5-5 33k in + 1.2M cached / 4k out
- 2026-12-06 — round 3: suite green, review run, F6-F8 fixed, one new blocking doc finding (F12), back to implement · cost: codeo 1.0.14 · 11m · opus-5-5 349k in + 6.5M cached / 25k out · sonnet-5-5 27k in + 1.1M cached / 5k out
- 2026-12-06 — round 4 graded, Q1 raised (pool host prerequisite: docs against code), verdict held · cost: codeo 1.0.14 · 11m · opus-5-5 417k in + 9.2M cached / 29k out · sonnet-5-5 32k in + 2.2M cached / 4k out
- 2026-12-06 — round 4: Q1 answered (a), suite green, one blocking doc finding (F17), back to implement · cost: codeo 1.0.14 · 8m · opus-5-5 280k in + 932k cached / 5k out
- 2026-12-06 — round 5: suite green, review run, F17-F22 fixed, no blocking finding, clear · cost: codeo 1.0.14 · 11m · opus-5-5 205k in + 8.1M cached / 29k out · sonnet-5-5 26k in + 1M cached / 4k out
- 2026-12-06 — round 6: suite green, review run, one blocking finding (F31), back to implement · cost: codeo 1.0.14 · 9m · opus-5-5 296k in + 7.5M cached / 34k out · sonnet-5-5 27k in + 631k cached / 4k out
- 2026-12-06 — round 7: suite green, review run, one blocking finding (F37), back to implement · cost: codeo 1.0.14 · 7m · opus-5-5 350k in + 7.8M cached / 34k out · sonnet-5-5 27k in + 396k cached / 5k out
- 2026-12-06 — round 8: suite green, review run, two blocking findings (F45, F46), back to implement · cost: codeo 1.0.14 · 11m · opus-5-5 389k in + 9.1M cached / 36k out · sonnet-5-5 30k in + 1.5M cached / 6k out
- 2026-12-06 — round 9: suite green, review run, F45-F47 fixed, no blocking finding, clear · cost: codeo 1.0.14 · 7m · opus-5-5 441k in + 7.3M cached / 30k out · sonnet-5-5 25k in + 919k cached / 4k out
- 2026-12-06 — round 10: suite green, review run, F48 and F50 fixed, one blocking finding (F59), back to implement · cost: codeo 1.0.14 · 9m · opus-5-5 522k in + 10.9M cached / 45k out · sonnet-5-5 28k in + 1.4M cached / 5k out
- 2026-12-06 — round 11: suite green, review run, F59 to F61 fixed, no blocking finding, clear · cost: codeo 1.0.14 · 11m · opus-5-5 356k in + 12.2M cached / 45k out · sonnet-5-5 156k in + 369k cached / 4k out
