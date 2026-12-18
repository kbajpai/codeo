# Issue #483 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/483 |
| Branch | `feat/483-release-v1-4-0-enable` |
| Updated | 2026-12-18 |

## Where this stands

Round 2 is planned (send-back from `qc.md` round 1): `docs/plans/2026-12-18-release-v1-4-0-local-gate-483-round-2.md`, approved by the engineer, nothing open. Round 1 (Q1-Q8) stands. Next is `/codeo:implement`.

## Questions

### Q1 — How is the work split into pull requests, and in what order?

**Why it matters:** it decides the plan's parts, and whether the `gate` block is on the commit that `v1.4.0` tags. The issue asks for the live proof "using the released `v1.4.0` setup", so the config has to be on `main` before the proof, and the release PR must stay dossier-free.
**Options:**
- **Two pull requests, as #467 did (recommended).** Part 1 is this branch: the `gate` block in `.codeo/config.json`, the documentation fixes, the fragment header fixes (Notes) and the dossier; `/codeo:close` opens it with `Refs #483`, so the issue stays open. Part 2, once it merges: pins, `release/v1.4.0` from `origin/main` with only what `prepare` writes, your merge, your `publish`, your update and rebuild, then the live validation (Q5), then the proofs are commented on #483 and it is closed.
- **Three pull requests:** as above, but the `gate` block goes in its own pull request after `v1.4.0` is published. The tag then carries no gate config, and one more pull request needs your merge.
- **One pull request:** not possible; the release branch carries no dossier.

**Answer:**
Two pull requests (the recommended option).

### Q2 — `gate.macMode`: `advisory` or `required`?

**Why it matters:** `.codeo/config.json` is shared by every checkout, not only the gatekeeper's. With `gate.mode: "local"`, `/codeo:doctor` prints its `gate` row everywhere and probes `ssh studio.lan` from wherever it runs (`scripts/doctor.sh:926`). In an issue container, the home container and any machine that cannot reach `studio.lan`, `required` makes that row `fail` (doctor exits 1); `advisory` makes it `unverified`, which prints as `ok` and exits 0. On the gatekeeper, `required` blocks a merge on a Mac failure and retries on an unreachable Mac; `advisory` notes either and merges.
**Options:**
- **`advisory` (recommended for now).** Doctor stays green in the containers, a sleeping Mac Studio never blocks the queue, and CI's `macos` job is still there as the blocking check while the workflows stay. The live validation then has to read the Mac result from the run's output, not from exit 0 alone, since an advisory Mac failure still exits 0; the plan's proof does that. Move to `required` in the issue that turns CI's `macos` job off.
- **`required`.** The Mac blocks from day one, and exit 0 alone proves the Mac passed. Every container's `/codeo:doctor` then fails its `gate` row unless `CODEO_GATE_MAC_HOST` is overridden there, which I do not recommend building around.

**Answer:**
`advisory`, with `gate.macHost` set to `studio.lan`.

### Q3 — `gate.prReview`: `off`, `advisory` or `required`?

**Why it matters:** `advisory` or `required` is your standing consent to send every validated trial tree to Google, and `--dry-run` runs the review too, so it changes what the live validation does and how long it takes. The issue leaves it to this step.
**Options:**
- **`off` (recommended).** The issue is about the Mac worker; the proof stays deterministic and nothing is sent anywhere. `/codeo:qc` already offers the agy review per pull request on request.
- **`advisory`.** Every gate run also asks agy; a finding is noted, never blocks. An agy outage is noted too.
- **`required`.** A validated blocking finding fails the pull request, and an agy outage holds it (exit 4).

**Answer:**
`off` (the recommended option).

### Q4 — `gate.queueLabel`: keep `ready-to-merge`, and who creates the label?

**Why it matters:** the repository has no `ready-to-merge` label today (`gh label list`: the nine defaults, four `priority:` labels and `agy`). `codeo gate run <PR#>` does not need it, but `next`, `watch` and `status`'s queue read it, and a failed run tries to take it off.
**Options:**
- **Keep the default and create the label in Part 1 (recommended).** The config writes `"queueLabel": "ready-to-merge"` explicitly, so the block reads as a whole, and `/codeo:implement` runs `gh label create ready-to-merge` with a one-line description (a GitHub write, done only on this answer).
- **Keep the default, you create the label yourself.**
- **Another name:** say which.

**Answer:**
Keep `ready-to-merge`; the plan creates the label (the recommended option).

### Q5 — Which pull request is the live validation run against?

**Why it matters:** the criterion wants `codeo gate run <PR#> --dry-run` and `--no-merge` on a real pull request, after `v1.4.0` is installed. By then this branch's pull request and the release pull request are both merged, and no other pull request is open today. `--no-merge` writes one "validated, not merged" proof comment on the pull request; `--dry-run` writes nothing. The gate's `qc-verdict` step passes a pull request that carries no dossier (`no archived dossier in this PR`).
**Options:**
- **A throwaway pull request (recommended).** After the rebuild I open a one-line pull request from a `chore/483-gate-proof` branch (a comment-only change, no dossier); you run the two commands against it on the gatekeeper; I record the output and the proof comment on #483, close the pull request unmerged and delete its branch. #483 closes the same day.
- **The next real pull request to open** (#476's or #482's, say). No throwaway, but #483 stays open until one exists and its author's run may be mixed up with the proof.
- **A real small pull request that then merges through the gate** (`codeo gate run <PR#>` without flags, after the two proofs). It proves the merging path too, which the criteria do not ask for; say what it should change if you want this.

**Answer:**
A throwaway pull request (the recommended option).

### Q6 — Does this issue stop at the proof, or also start the queue?

**Why it matters:** scope. "Enable local `codeo gate`" could mean only that the config and the proof exist, or also that pull requests are merged by the gate from now on (`codeo gate watch`, or the systemd timer in `docs/gate.md`). While the workflows and the `main-checks` ruleset stay, GitHub still requires `tests` and `qc-verdict` from Actions on every pull request either way.
**Options:**
- **Stop at the proof (recommended).** This branch's pull request and the release pull request are merged by you by hand, as today. No `watch`, no timer. Using the queue day to day, and turning CI's `macos` job off, are later issues.
- **Also start the queue:** the plan adds a host task that installs the user timer on the gatekeeper and a first labelled pull request merged by `next`. I would file this as its own issue rather than widen this one.

**Answer:**
Stop at the proof (the recommended option).

### Q7 — Where does "reflect local Mac testing setup" go in the documentation?

**Why it matters:** `docs/` describes codeo for any project; this repository's own setup (`studio.lan`, `advisory`, CI kept) is a fact about `kbajpai/codeo`, not about the product. The criterion asks that `README.md` and `docs/` (including `docs/gate.md`) "reflect local Mac testing setup".
**Options:**
- **Product pages say how, `CONTRIBUTING.md` says what this repository does (recommended).** `docs/gate.md`: "First run" stops saying the Mac path has not been run on a real Mac (it has: #481's dry-run on the Linux gatekeeper and the Mac Studio, exit 0) and says what has been proven and what has not (the merging path, `watch`); "The Mac" gains a short "Setting up the Mac" list (Homebrew bash 4.3 or later, the gatekeeper's key, `ssh -o BatchMode=yes <host> true` answers, what `tests/mac-check.sh` runs). `CONTRIBUTING.md` gains a paragraph: this repository runs `gate.mode: "local"` with a Mac worker, CI's `macos` job still runs, and under `local` `/codeo:doctor` does not read the rulesets, so `bash tools/rulesets.sh check` is the ruleset check here. No host name of yours is written into a product page; the README keeps its one line linking `docs/gate.md`.
- **Everything in `docs/gate.md`,** including a "How this repository runs it" section naming `studio.lan`.
- **`docs/gate.md` "First run" only:** the smallest change; the setup list and the `CONTRIBUTING.md` paragraph are left out.

**Answer:**
Product pages say how, `CONTRIBUTING.md` says what this repository does (the recommended option).

### Q8 — How much of the documentation drift the audit found is fixed in this issue?

**Why it matters:** the criterion says `README.md` and `docs/` "match what `v1.4.0` does". A read-only audit of the six fragments against the code at `8ffdbbc` found pages that are wrong or incomplete (every finding was checked against the scripts, not the fragments); `docs/gate.md` "First run" is Q7's. Each fixed page is a task with its own proof, so the answer sets the size of Part 1. #467 faced the same choice (its Q2) and fixed the wrong statements and left the rest as promises.
**Options:**
- **A: the wrong statements and the incomplete lists (recommended).** (1) `docs/setting-up.md:102` says nothing but the home setup step pulls the clone, which #403 made false: entering the home container fast-forwards it when the clone holds `.devcontainer/scripts/home-sync.sh`. (2) `docs/container-templates.md:58` says "every file under `.devcontainer/scripts/`" and omits `home-sync.sh`. (3) `docs/home-checkout.md:212` and `.devcontainer/README.md:780` list what `codeo-track.sh` redacts without #433's new forms. (4) `docs/skills.md:377` describes the doctor `gate` row without the shellcheck-pin failure, which `docs/gate.md` and `docs/troubleshooting.md` already say. (5) `docs/review-engine.md:218` omits the hyphen spellings `secret-key` and `secret-access-key`. (6) `docs/clock.md:265` says `--since <ISO-8601 UTC>` although an offset is accepted.
- **B: A, and the missing installer messages too.** `docs/installing.md` gains the two undocumented `install.sh` lines (the replaced-launcher line after `--replace-command`, and the part-way failure line), and `docs/setting-up.md:101` and `.devcontainer/README.md:422` say that the `triage`, `cleanup` and `issue` overlays need #403's sentence copied by hand.
- **C: only Q7's pages**, and the findings above become promises under `## Notes` for `/codeo:triage`. Smallest; the release then ships pages the code contradicts.

**Answer:**
Option A: the wrong statements and the incomplete lists.

## Notes

- 2026-12-18 — **Version confirmed (criterion 1).** `changelog.d/` on `main` at `dd60da4` holds six fragments: #403 (new behaviour: the home checkout fast-forwards; new `CODEO_HOME_SYNC*` variables and `sync home`), #452 (new `install.sh --replace-command`), and fixes or internals #421, #433, #451, #473. New behaviour and no breaking change, so the minor bump `v1.4.0` is right. `git ls-remote --tags origin v1.4.0` is empty.
- 2026-12-18 — **`prepare v1.4.0` rehearsed** in a scratch clone of `origin/main` on `release/v1.4.0`: exit 0, `containers.sh --check` green, `sha256sum -c SHA256SUMS` all `OK`. The assembled section opens `Config schema: unchanged`, then `Shared state: unchanged; unchanged; unchanged` (451, 452 and 473 each say `unchanged`; `assemble` drops only `none`). My call, not a question: Part 1 edits those three fragments' `Shared state:` lines to `none` so the section reads `Shared state: none`, as #467's Tasks 1-2 did for v1.3.0. The `Safe to bump mid-workflow:` line carries #433's step (`containers.sh --force` in each project, then `codeo update` on every host), which the rebuild task follows.
- 2026-12-18 — **Finding the issue does not mention: `gate.mode: "local"` turns the ruleset checks off in `/codeo:doctor`** for this repository (`scripts/doctor.sh:213`, `:662`): the seven `ruleset` rows print `not checked, gate.mode is local`, although the four rulesets stay active on GitHub while the workflows stay. The criterion stands (it names `gate.mode`), so this is a note, not a question: `bash tools/rulesets.sh check` remains the ruleset check, and Q7's `CONTRIBUTING.md` paragraph says so. `docs/release-checklist.md` step 5 still says `doctor` includes the ruleset checks; that page is out of scope by the issue, so the mismatch is a promise for later work: under `gate.mode` `local` the release checklist's step 5 should name `tools/rulesets.sh check` as the only ruleset check.
- 2026-12-18 — **The Mac path has already run on real hardware.** PR #481's comment records `gate.sh run 481 --dry-run` on the Linux gatekeeper with `CODEO_GATE_MAC_HOST=studio.lan`: exit 0, twice. What is not yet proven is the Mac host read from the config instead of the environment, the `--no-merge` path and its proof comment, and the installed `v1.4.0` copy. From #473's Q4: the gatekeeper's shell is `/bin/bash` 5.3.9, `TZ` unset, shellcheck 0.11.0 equals the pin.
- 2026-12-18 — **Documentation audit** (read-only, by a subagent; claims checked against the scripts): the wrong or incomplete pages are Q8 option A's six items; option B's two items are gaps, not errors. Found correct: the doctor counts (`docs/setting-up.md` "Eight more checks", `docs/troubleshooting.md` "(29 entries)"), the `home-sync` reasons and exit behaviour in `docs/home-checkout.md`, the installer pages, the gate's UTC, `SIGINT`, `CODEO_*` and shellcheck-pin text, and the `--since` error line. No page outside `CHANGELOG.md`, `docs/plans/` and the example-version pages names `1.3.0`. No test reads `changelog.d/403`, `421`, `433`, `451`, `452` or `473.md`; the tests that read a fragment fall back to `CHANGELOG.md` when it is gone. Left as promises, not tasks: the `usage.sh: the agy runs could not be read` line is documented nowhere, and the `clock.sh:5` header still says `ISO-8601 UTC`.
- 2026-12-18 — **The suite on the rehearsed release commit** (`bash tests/run.sh` on the scratch clone after `prepare v1.4.0`) had not finished when this was written; its result is read on resume, and a failure there becomes a task in Part 1 (as #467's Task 3 was).
- 2026-12-18 — **Host tasks.** The lock's `host` is `container`, so `publish`, the update and rebuild, `bash scripts/doctor.sh` and `codeo gate status` on the gatekeeper, and the two `codeo gate run` commands are marked `Runs on: the engineer's host`. Each is one neutral command, so no shell question is needed.
- 2026-12-18 — `inflight.sh --except 483`: `no other workflow in flight`. No invariants document, no shared environment and no `wiki` module are configured; the plan overlay has no `plan-shape`, `proof-of-done` or `wiki-rules` section (exit 3 each), so the generic shape and the existing pages' conventions apply.

## Outcome

Plan saved to `docs/plans/2026-12-18-release-v1-4-0-local-gate-483.md` (unstaged, approved by the engineer). Shape: a plan under `docs/plans/` with checkbox tasks, in two parts (Q1: two pull requests): Part 1 on this branch (Tasks 1-11), Part 2 after it merges (Tasks 12-19).

**Decisions (Q1-Q8, all the recommended option):**
- `gate` block: `mode` `local`, `macHost` `studio.lan` (engineer's), `macMode` `advisory` (keeps `/codeo:doctor` green where `studio.lan` does not answer), `prReview` `off`, `queueLabel` `ready-to-merge`, label created by the plan.
- Live validation on a throwaway comment-only pull request closed unmerged; the issue stops at the proof (no `watch`, no timer).
- Docs: product pages say how (`docs/gate.md` First run and Setting up the Mac), `CONTRIBUTING.md` says what this repository does; the six wrong or incomplete statements the audit found are fixed (Q8 A).
- Version v1.4.0 confirmed against the six fragments; the three `Shared state: unchanged` lines become `none`.

**Options rejected:** a third pull request for the config; `macMode` `required`; `prReview` `advisory` or `required`; the next real pull request or a gate-merged one as the proof; starting the queue; everything in `docs/gate.md`; fixing only Q7's pages; also fixing the installer-message gaps.

**Documentation pages the plan changes:** `docs/setting-up.md`, `docs/container-templates.md`, `docs/home-checkout.md`, `.devcontainer/README.md`, `docs/skills.md`, `docs/review-engine.md`, `docs/clock.md`, `docs/gate.md`, `CONTRIBUTING.md`. No wiki module. Promises for `/codeo:triage` (in `implement.md` Notes): the two undocumented installer lines, the overlay-sentence pointers, the `usage.sh` agy line, the `clock.sh:5` comment, and `docs/release-checklist.md` step 5 naming `doctor` for the ruleset check under `gate.mode: local`.

**Intake questions resolved:** `gate.prReview` and `gate.queueLabel` (Q3, Q4); the version (Task 1). No `/codeo:issue` filed; the `engineering` skills were not needed (no new components or technology choice).

### Round 2 — 2026-12-18
(send-back from qc.md round 1)

Plan saved to `docs/plans/2026-12-18-release-v1-4-0-local-gate-483-round-2.md` (committed, approved by the engineer). Shape: a short round-2 plan under `docs/plans/` with four checkbox tasks; round 1's plan stands and was amended in two places (its Task 12 Step 5 and Task 15 Step 1 expect `Config schema: 1 (unchanged)`).

**What round 1 got wrong, and the decisions (no new question; the engineer's Q2 answer, `gate.macMode` `advisory`, stands):**
- F1 (blocking): `Config schema: unchanged` in four fragments is read back as unreadable by `tools/changelog.sh`; the fix is `Config schema: 1 (unchanged)` in `changelog.d/421.md`, `451.md`, `452.md`, `473.md` (Task 1). Deleting the lines would not work, because v1.3.0's `1 (adds …` does not match the reader either.
- F2 (blocking): `CONTRIBUTING.md` said CI's `macos` job still decides a merge; it is not required, so with `advisory` no Mac result blocks a merge. The text now says so (Task 2). The plan's earlier reasoning for `advisory` ("CI's `macos` job is the blocking check") was wrong and is withdrawn; the engineer was told and chose to keep `advisory`.
- F3-F6 (non-blocking, riding the round): `docs/gate.md` says four things have not run (`--no-merge` added), gains a Remote Login bullet and the real reason for `jq` (Task 3); `CONTRIBUTING.md` gains one sentence on what `doctor` does in every checkout under `local` (Task 2).
- Task 4 reruns the suite and the release rehearsal and proves that the next `assemble` can read the new section.

**Options rejected:** deleting the fragments' schema lines; `gate.macMode` `required` (offered to the engineer, who kept `advisory`); making CI's `macos` job required (out of scope: the workflows stay as they are).

**Documentation pages changed:** `CONTRIBUTING.md`, `docs/gate.md`. No wiki module. No `/codeo:issue` filed; no intake question resolved.

### Footprint

```
files:      changelog.d/451.md, changelog.d/452.md, changelog.d/473.md, .codeo/config.json, docs/setting-up.md, docs/container-templates.md, docs/home-checkout.md, .devcontainer/README.md, docs/skills.md, docs/review-engine.md, docs/clock.md, docs/gate.md, CONTRIBUTING.md, docs/plans/2026-12-18-release-v1-4-0-local-gate-483.md, changelog.d/421.md, docs/plans/2026-12-18-release-v1-4-0-local-gate-483-round-2.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-18 — Q1-Q8 raised · cost: codeo 1.3.0 · 6m · fable-5-2 124k in + 1.6M cached / 18k out · sonnet-5-5 276k in + 5.1M cached / 25k out · time: model 6m03s · tools 0m07s · network 0m05s · engineer 0m00s · idle 0m00s · wall 6m15s · on linux-x86_64
- 2026-12-18 — planned: docs/plans/2026-12-18-release-v1-4-0-local-gate-483.md · cost: codeo 1.3.0 · 15m · fable-5-2 124k in + 1.6M cached / 18k out · sonnet-5-5 306k in + 7.5M cached / 50k out · time: model 12m36s · tools 0m14s · network 0m13s · engineer 1m48s · idle 0m00s · wall 14m51s · on linux-x86_64
- 2026-12-18 — planned (round 2, send-back from qc round 1): docs/plans/2026-12-18-release-v1-4-0-local-gate-483-round-2.md · cost: codeo 1.3.0 · 2m · fable-5-2 306k in + 667k cached / 7k out · sonnet-5-5 29k in + 951k cached / 4k out · time: model 1m34s · tools 0m04s · network 0m01s · engineer 0m07s · idle 0m00s · wall 1m46s · on linux-x86_64
