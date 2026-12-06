# Issue #286 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/286 |
| Branch | `chore/286-release-v1-1-0-once` |
| Owner | kbajpai |
| Updated | 2026-12-06 |

## Where this stands

Round 2 graded the round-1 fixes: all five hold, the suite is green, and one new blocking documentation finding (F6, the host-side uninstall order) sends the change back to `/codeo:implement`. Part 2 (release PR, `publish`, tag, Release, rebuild) is not graded here: it runs after this branch merges.

## Questions

None.

## Notes

- Non-blocking, to fix in the same send-back round if cheap, else left to `/codeo:triage`: F3, F4, F5 below.
- Promised later work with no issue number (the implementer's own list in `implement.md` stands; the reviewer also noted `changelog.d/199.md` says the owner is `CODEO_OWNER`, else `id -un`, which `changelog.d/194.md` in the same release corrects).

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

## Log

- 2026-12-06 — round 1: suite green, review run, two blocking doc findings, back to implement · cost: codeo 1.0.14 · 6m · opus-5-5 254k in + 8.8M cached / 27k out · sonnet-5-5 100k in + 263k cached / 904 out
- 2026-12-06 — round 2: suite green, review run, F1-F5 fixed, one new blocking doc finding (F6), back to implement · cost: codeo 1.0.14 · 11m · opus-5-5 301k in + 7.7M cached / 27k out · sonnet-5-5 33k in + 1.2M cached / 4k out
