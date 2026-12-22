# Issue #555 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/555 |
| Branch | `fix/555-only-require-unlocked-macos-login` |
| Updated | 2026-12-22 |

## Where this stands

Round 3 is planned and approved; the plan file is written and unstaged. Next: commit it, then `/codeo:implement`.

## Questions

### Q1 — Does `codeo done` in clone mode (`CODEO_HOME_CLONE`, or the current directory as the home) still stop on a locked keychain?

**Why it matters:** it decides whether `cmd_done` keeps a `keychain_check` call at all, and one test and one doc sentence with it. In clone mode `done` runs `git fetch`, `cleanup.sh prove` (which calls `gh`), `codeo rm` and `intake.sh commit` on the host. It runs no `claude` and pulls no image. `git` and `gh` read the keychain only when the engineer's own setup keeps their credentials there (`gh`'s default store on macOS, git's `osxkeychain` helper); with `gh auth login --insecure-storage`, which an SSH host needs anyway, they do not.
**Options:**
- **No check in `done`, in either mode (recommended).** Nothing `done` runs is known to need the keychain. If `gh` or `git` cannot read a credential, `done` stops at its `prove` step with that tool's first line (`done: could not fetch …; nothing removed` or `done: could not prove #N finished: …`), before anything is removed.
- **Keep the check in clone mode.** The rule becomes "clone mode checks, container mode does not" for both commands. Simpler to state, but it blocks a clone-mode `done` over SSH that would have worked, which is the kind of refusal this issue removes.

**Answer:**
No check in `done`, in either mode. _(The engineer's words, given in the conversation on 2026-12-22 and copied here.)_

### Q2 — In container mode, when does `codeo go` count host Docker as needing the keychain?

**Why it matters:** this is the condition the issue asks the plan to settle, and it sets how much code and how many tests the change is. What I found: in container mode the only host Docker call of `go` that can read a credential is the image build of the `container` step, and only when that step falls back to this machine (`home-launch.sh start` exits 3 or 127, then `codeo issue <N> <branch>` runs here). `docker ps -a`, starting the stopped home container and `docker exec` read none. A start through the host service or a pool host runs under `sshd` with the credential-free `docker-config/config.json` from #381.
**Options:**
- **A: a precise check before `init`, worked out only when the keychain is locked (recommended).** An unlocked keychain costs nothing extra. When it is locked, in container mode, `go` refuses at the `home` step only when both hold: (1) the start will be on this machine, which it learns from `home-launch.sh ping` in the home container (exit 3 or a missing script means no service answers); and (2) Docker's active config, `${DOCKER_CONFIG:-~/.docker}/config.json`, can reach the keychain: the file is missing, or `credsStore` or a `credHelpers` value is `desktop` or `osxkeychain`, or it has none of `credsStore`, `credHelpers` and `auths` (the fallback to `docker-credential-osxkeychain` that #381 documented). Otherwise it goes on. The refusal comes before the branch is cut and names Docker, not `claude`. Cost: one `ping` round on a locked run (bounded by `CODEO_POOL_TIMEOUT` per host), and a rare race (the service answers the ping and then not the start) that ends in Docker's own error at the `container` step.
- **B: no check ahead of time in container mode; a hint at the failure.** `go` runs through. When the local `codeo issue` fails at the `container` step on a Mac with a locked keychain, `go` adds one line saying the keychain is locked and Docker may have needed it, with the unlock command and the existing `retry with codeo issue <N> <branch>`. Least code and never a false refusal, but the failure comes after `init` pushed the branch and moved the card.
- **C: the config test of A without the ping.** Refuses whenever the keychain is locked and Docker's config can reach it, even when a pool host would have started the container. Fails the issue's "pool/serve path" example, so I do not recommend it.

**Answer:**
A — precise check before `init` (only when the keychain is locked): `home-launch.sh ping` + Docker `config.json` inspection. Two edge cases to handle in the config check: (1) ensure `jq` is checked before reading `config.json` and treat unreadable/invalid JSON conservatively as needing the keychain; (2) treat an empty `auths: {}` as absent (consistent with #381, require a non-empty `auths` object) and `credsStore: ""` as unset. _(The engineer's words, given in the conversation on 2026-12-22 and copied here.)_

### Q3 — Does a sandbox start (`codeo go <N> --sandbox`, or a saved sandbox default) count as needing the keychain?

**Why it matters:** a sandbox always starts on this machine through `sbx`, never through the service, so Q2's ping does not apply to it. `sbx login` saves its Docker sign-in in the login keychain (`.sbx/README.md`: over SSH it fails with `macOS Keychain denied access` until the keychain is unlocked), so `sbx` very likely reads it when it starts a sandbox. That a start fails on a locked keychain is not verified on a real Mac.
**Options:**
- **Yes: a locked keychain refuses a sandbox `go` before `init` (recommended).** The message says `sbx` reads it. Today's behaviour is kept for this one path, and the README says it is not verified.
- **No: let `sbx` fail or succeed by itself.** One branch less; when `sbx` does need the keychain the failure comes at the `container` step, after the branch is pushed.

**Answer:**
Yes — refuse a locked keychain before `init` for sandbox starts, naming `sbx`. _(The engineer's words, given in the conversation on 2026-12-22 and copied here.)_

### Q4 — Does a real Mac take part in the proof before the merge?

**Why it matters:** this workflow's container is Linux, so every locked-keychain case is proved with the test stubs (`uname`, `security`, `docker` and `home-launch.sh` are stubbed in `tests/codeo-command-go-done-serve.test.sh`). A task on your Mac would be marked `Runs on: the engineer's host` and `/codeo:implement` would stop there for you to run it. The criteria name `tests/mac-check.sh`; the CI `macos` job runs it on every pull request, but it does not run the `codeo` command suites.
**Options:**
- **A: stubs and CI only (recommended).** No host task. The README keeps saying which behaviour is not verified on a real Mac. The first real run is yours after the next release.
- **B: one host task, `bash tests/mac-check.sh` in a checkout of this branch on the Mac.** Proves the same thing as the CI `macos` job, earlier.
- **C: B, and a live run over SSH with the keychain locked.** `bash .devcontainer/codeo done <a finished N>` from the branch's checkout must get past the keychain, and `CODEO_HOME_CLONE=<a home clone> bash .devcontainer/codeo go <N>` must refuse. It needs a finished issue whose container still exists, so say which number to use.

**Answer:**
A — stubs and CI only, no manual Mac task before merge. _(The engineer's words, given in the conversation on 2026-12-22 and copied here.)_

### Q5 — #554 is in flight and touches `docs/troubleshooting.md`, `docs/setting-up.md` and `glob:changelog.d/**`. How do the two proceed?

**Why it matters:** this plan edits `docs/troubleshooting.md` (the sentence "On macOS the refusal comes before the keychain check" and the keychain entry), `docs/setting-up.md` (the `codeo go` and `codeo done` paragraph) and adds `changelog.d/555.md`. #554 (`fix/554-skip-host-only-gate-probes`, assignee kbajpai, step `plan`, waiting for `/codeo:implement`) lists `docs/troubleshooting.md`, `docs/setting-up.md` and `changelog.d/**` in its footprint. No `exclusive` resource overlaps. #556 (`feat/556-keep-codeo-progress-output-quiet`, at `init`) has no footprint yet, so there is nothing to compare; its title suggests it will touch `templates/containers/.devcontainer/codeo`, which this plan also changes.
**Options:**
- **Proceed and coordinate (recommended).** #554 edits the doctor and gate passages of the two pages and this plan edits the keychain and `go`/`done` passages; the changelog fragments are separate files. Whichever merges second rebases, and a conflict is unlikely.
- **Sequence after #554.** This plan waits for #554 to merge before `/codeo:implement`.
- **Re-scope.** Drop the two `docs/` pages from this issue; criterion 4 (the docs match the new behaviour) then cannot be met here.

**Answer:**
Proceed and coordinate (different passages from #554). Heads-up: #556 now has its plan questions up and will also touch `templates/containers/.devcontainer/codeo`, `codeo.1`, `docs/troubleshooting.md`, `.devcontainer/README.md`, and `tests/codeo-command-go-done-serve.test.sh` (plus man-embed/re-stamp), so note that overlap as well. _(The engineer's words, given in the conversation on 2026-12-22 and copied here.)_

### Q6 — #556 (`feat/556-keep-codeo-progress-output-quiet`, assignee kbajpai, step `init`/plan questions up) has no footprint yet, but the engineer says it touches the same files. How do the two proceed?

**Why it matters:** #556 has no pushed footprint, so `overlap.sh` cannot compare it; the engineer named the overlap in the answer to Q5: `templates/containers/.devcontainer/codeo` (+ its `.devcontainer/` stamped copy), `templates/containers/.devcontainer/codeo.1`, `docs/troubleshooting.md`, `.devcontainer/README.md` and `tests/codeo-command-go-done-serve.test.sh`, plus man-embed and re-stamp. The re-stamp and the embedded man page are regenerated files, so both branches changing them conflict whatever the diff looks like; whichever merges second must re-run `tools/man-embed.sh` and `scripts/containers.sh --stamp/--force`, not hand-merge.
**Options:** proceed and coordinate (recommended, given Q5) · sequence after #556 · re-scope.

**Answer:**
Proceed and coordinate, as for Q5 ("note that overlap as well"). _(Taken from the engineer's words on Q5, given in the conversation on 2026-12-22; confirm if you meant otherwise.)_

### Q7 — The footprint overlaps #554 on `glob:docs/setting-up.md` and `glob:docs/troubleshooting.md`; confirm how the two proceed.

**Why it matters:** Q5 already answered *proceed and coordinate* for #554 in the engineer's words, but the overlap check reads the footprint's exact tokens and does not count that answer. #554 (`fix/554-skip-host-only-gate-probes`, assignee kbajpai, step `qc`, verdict clear, waits for `/codeo:close`) will probably merge first. Its `changed:` list holds both pages. This plan edits the keychain and `codeo go`/`codeo done` passages of them, which #554's doctor and gate passages do not touch, so a rebase of this branch after #554 merges should be clean.
**Options:** proceed and coordinate (recommended, as in Q5) · sequence after #554 · re-scope.

**Answer:**
Proceed and coordinate (different passages from #554; rebase cleanly after #554 merges). _(The engineer's words, given in the conversation on 2026-12-22 and copied here.)_

### Q8 — The footprint overlaps #556 on `glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:docs/troubleshooting.md`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:tests/codeo-command-go-done-serve.test.sh`, `glob:tests/codeo-command.test.sh` and `glob:tests/fixtures/codeo-command-lib.sh`; confirm how the two proceed.

**Why it matters:** #556 (`feat/556-keep-codeo-progress-output-quiet`, assignee kbajpai, step `init`, its plan waiting) has now pushed a footprint, and it is wider than the list in the answer to Q5: it also names `tests/codeo-command-lib.sh`'s fixture file `tests/fixtures/codeo-command-lib.sh` and `tests/codeo-command.test.sh`, plus `templates/containers.manifest` and `tests/host-launch.test.sh`, which this plan does not touch. Its `sequenced:` line already says *beside #555*. The generated `.devcontainer/codeo`, `.devcontainer/codeo.1` and the `codeo-template` stamps conflict whatever the diff looks like; whichever branch merges second resolves the template files and re-runs `tools/man-embed.sh`, `scripts/containers.sh --stamp` and `--force`, as the plan's Global Constraints say. In `cmd_go` this plan moves `kind` resolution and the keychain call; #556's progress-output work likely edits the same function, so expect a hand merge there.
**Options:** proceed and coordinate (recommended, as in Q6) · sequence after #556 · re-scope.

**Answer:**
Proceed and coordinate (including `tests/fixtures/codeo-command-lib.sh`; whichever of #555/#556 lands second will rebase, merge `cmd_go`, and re-run `tools/man-embed.sh` and `scripts/containers.sh --stamp --force`). _(The engineer's words, given in the conversation on 2026-12-22 and copied here.)_

### Q9 — Does round 2 close the pool race on the fallback path (qc round 1, F2)?

**Why it matters:** it decides whether round 2 changes `go_start_container` and adds tests, or only fixes the test fixture. The gate asks `home-launch.sh ping`, which exits 0 when any pool host answered, including one whose Docker is down or that timed out. `home-launch.sh start` then exits 3 when no host is usable, and `go` falls back to `codeo issue` on this machine. The same happens when the service stops answering during the `init` run, which can take minutes. In both cases the build runs with a locked keychain and ends in Docker's own keychain error, after the branch is pushed. Q2 option A named this as its cost; the independent reviewer rated it Important because criterion 2 asks for an accurate message whenever the keychain is needed.
**Options:**
- **Close it (recommended).** When `start` exits 3 or 127 and the kind is a container, `go_start_container` checks again (`keychain_locked`, then `docker_reaches_keychain`) before it runs `codeo issue` here. A locked keychain that Docker reaches stops `go` at the `container` step with one line that names `docker on this host`, the unlock command, and the existing `the branch is pushed: retry with codeo issue <N> <branch>`. It costs one more `security` call on the fallback path, on macOS only, and about four test cases. The gate before `init` stays as it is, so the common case still fails early.
- **Keep the cost.** No code change; the README says a start that falls back to this machine after the gate passed can end in Docker's own keychain error.

**Answer:**
Close it — re-check `keychain_locked` + `docker_reaches_keychain` on the local fallback in `go_start_container` and stop at the `container` step with the unlock command and retry hint. _(The engineer's words, given in the conversation on 2026-12-22 and copied here.)_

### Q10 — Which of qc round 1's non-blocking findings does round 2 take?

**Why it matters:** each one taken is a task (or a step of one) with its own proof; each one left stays as a recorded non-blocking finding that `/codeo:triage` collects later. F1 (the fixture leaks the caller's `DOCKER_CONFIG`) and F3 (`templates/containers.manifest` joins the footprint) are in round 2 whatever the answer: F1 is the blocking finding and a later plan round must cover every path the branch changes.
**Options (pick any):**
- **F5 — take (recommended).** `docs/troubleshooting.md` lists `gh auth login --insecure-storage` as a fix for the refusal; it removes none of the three causes. One sentence removed.
- **F6 — take (recommended).** The `done` help, `codeo.1` and the README say `done` needs no keychain check; they gain one sentence saying that removing a sandbox goes through `sbx`, which may itself need the keychain. No code change: whether `sbx` does is not verified on a real Mac.
- **F4 and F7 together — take (recommended, with a caveat).** The refusal keeps its wording but the `home` step is settled as failed first (`prog_step_fail`), so the progress output shows a ✗ line like every other step failure, and the step's progress line reads `checking keychain...` while the `ping` runs (up to `CODEO_POOL_TIMEOUT` per pool host). The caveat: #556 (`feat/556-keep-codeo-progress-output-quiet`, at `qc`, sent back to `/codeo:implement`) is changing the progress output in the same function, so these lines are where the two branches are most likely to need a hand merge. Leaving F4 and F7 for after #556 merges is the other reasonable call.
- **F8 — leave, and file it (recommended).** `tests/mac-check.sh` neither syntax-checks `.devcontainer/codeo` nor runs the codeo-command suites, so it gives this change no bash 3.2 coverage. That is a gap in the Mac check for every change to the host command, not this issue's: I would hand it to `/codeo:issue` as its own issue.

**Answer:**
- F5: take (remove the inaccurate `gh auth login --insecure-storage` hint).
- F6: take (add the `done --sandbox` / `sbx` sentence).
- F4 & F7: take together (`prog_step_fail` on refusal and `checking keychain...` while `ping` runs — fine to hand-merge with #556).
- F8: leave (file separately via triage/issue; out of #555's scope).
 _(The engineer's words, given in the conversation on 2026-12-22 and copied here.)_

### Q11 — Round 2's footprint adds `glob:templates/containers.manifest`, which #556 also changes; confirm how the two proceed.

**Why it matters:** the footprint check reads exact tokens, and round 1's answers (Q6, Q8) named other files, not this one. #556 (`feat/556-keep-codeo-progress-output-quiet`, assignee kbajpai, step `qc`, verdict back to `/codeo:implement`) changes `templates/containers.manifest` too, and its own `sequenced:` line already says *beside #555* with the re-stamp. The manifest holds each managed template's revision and sha, so both branches bumping `codeo` and `codeo.1` conflict whatever the diff looks like. Whichever merges second takes the other's manifest and re-runs `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `--force`, as Q8 said for the other generated files. Round 2 also edits `cmd_go` (the gate and the `container` step) near where #556 edits progress output (Q10, F4 and F7), which is the likeliest hand merge.
**Options:** proceed and coordinate (recommended, as in Q6 and Q8) · sequence after #556 · re-scope.

**Answer:**
Go with your picks. _(The engineer's words, given in the conversation on 2026-12-22 and copied here. Q11's recommended pick is *proceed and coordinate*.)_

### Q12 — Which of qc round 2's non-blocking findings does round 3 take?

**Why it matters:** round 3 exists for one blocking finding, F1: `docs/home-checkout.md` is changed on the branch and missing from the footprint, so the footprint gains that path whatever the answer. Each finding taken below is one more small task with its own proof and another implement and qc pass over it; each one left stays recorded for `/codeo:triage`.
**Options (pick any):**
- **F2 — take (recommended).** The fallback refusal at the `container` step reads `…; unlock it, then run this again: security -v unlock-keychain …; the branch is pushed: retry with codeo issue <N> <branch>`. "Run this again" would mean `codeo go`, which then stops at the `branch` step. Proposed line: `codeo: go: container: the login keychain is locked, and docker on this host reads it; unlock it with security -v unlock-keychain ~/Library/Keychains/login.keychain-db; the branch is pushed: then retry with codeo issue <N> <branch>`. The gate's line at the `home` step is unchanged. It touches the template, one test, the help, `codeo.1`, the README and troubleshooting quotes, and a re-stamp.
- **F5 and F6 — take (recommended).** The `cmd_go` header comment still lists `keychain` as a step, and `docs/troubleshooting.md` line 77 says the worker refusal "comes before the keychain check". One line each.
- **F4 — take (recommended).** The README's `codeo done` sentence "a failure stops it at `prove` with that tool's line, before anything is removed" overstates what `cmd_done` does; the plan would reword it to what the code does (the proofs remove nothing on failure; `codeo rm` and the record follow).
- **F7 — take.** Reorder the changelog bullet's clauses. Polish only.
- **F3 — leave (recommended).** The fallback check can name docker when `codeo issue` would have refused on a pool host first. It is conservative, and closing it means reproducing `codeo issue`'s pool decision in `go`.
- **Footprint only.** Take none: round 3 is the footprint and nothing else, and `/codeo:implement` has no task.

**Answer:**
- F2: take (use the proposed container-step message without "run this again").
- F4, F5, F6: take (quick one-line doc/comment fixes alongside F2).
- F3: leave (don't duplicate `codeo issue`'s pool decision into `go`).
- F7: leave (polish only).
 _(The engineer's words, given in the conversation on 2026-12-22 and copied here.)_

## Notes



- Promised later work, no issue yet (qc round 1, F8): `tests/mac-check.sh` neither syntax-checks `.devcontainer/codeo` nor runs the codeo-command suites, so it gives changes to the host command no bash 3.2 coverage; to be filed with `/codeo:issue` (the engineer: out of #555's scope).
Calls I made myself; each goes into the plan as written unless an answer corrects it.

- **Where the check runs.** `keychain_check` moves to after `home_pick` in `cmd_go`, inside the `home` step. In clone mode `go` refuses a locked keychain as today, before `claude` or any board, lease or `git` call; only the `security` and `role.sh` calls come first.
- **The message.** It keeps its opening and its unlock command, `codeo: the login keychain is locked, and <who> reads it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db`, and `<who>` names only what applies: `claude` on this host (clone mode), `docker` for the build on this machine (Q2), `sbx` (Q3).
- **`go`'s step list.** The docs and the man page list eight steps starting with `keychain`; the progress output already numbers seven (`[1/7] home`). After the change `keychain` is no longer a step of its own and the list is the seven that are numbered.
- **One pull request.** The code, its tests, the re-stamped templates, the man page and the docs go together; `scripts/containers.sh --check` fails otherwise.
- **Plan shape.** An implementation plan under `docs/plans/`, no separate reference document: the behaviour is described in `.devcontainer/README.md`, which the plan updates.
- **No shared environment** is configured, so no task carries a lease marker. The `skill` resource is not touched (no file under `skills/**` or `tests/*-skill.test.sh`).
- The engineering plugin's skills are available; none was needed for the questions.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-22-keychain-only-when-needed-555.md` (unstaged, approved by the engineer) |
| Shape | An implementation plan under `docs/plans/`, five tasks, one pull request; no separate reference document (Notes). |

**Decisions.**
- `codeo done` has no keychain check in either mode (Q1).
- `codeo go` decides after `home_pick`, only when the keychain is locked (Q2): clone mode refuses naming `claude on this host`; a sandbox start refuses naming `sbx` (Q3); a container start refuses naming `docker on this host` only when `home-launch.sh ping` exits 3 or 127 (it starts here) and the Docker config (`${DOCKER_CONFIG:-~/.docker}/config.json`) reaches the keychain. `jq` is required before reading it; unreadable or invalid JSON counts as reaching it; `auths: {}` counts as absent and `credsStore: ""` as unset.
- Proof is stubs and CI only, no task on the engineer's host (Q4).
- Overlaps with #554 and #556 proceed and coordinate (Q5-Q8); the generated files are re-run, not hand-merged.

**Rejected.** Keeping the check in clone-mode `done` (Q1); a hint after the failure instead of a check ahead of time, and a config test without the ping (Q2); leaving a sandbox start to `sbx` itself (Q3); a Mac run before merge (Q4); sequencing after #554 or #556 (Q5-Q8).

**Documentation the plan changes.** `.devcontainer/README.md` (the `go`/`done` section, its flowchart, *The keychain over SSH on macOS*), `docs/setting-up.md`, `docs/troubleshooting.md` (one new entry), the `go` and `done` help text and `codeo.1`, and `changelog.d/555.md`. No wiki module.

**Intake questions resolved here.** Clone-mode `done` needs no keychain (Q1); the exact Docker condition for `go` (Q2).

### Round 2 — 2026-12-22
(send-back from qc.md round 1)

Plan file: `docs/plans/2026-12-22-keychain-only-when-needed-555-round-2.md` (an implementation plan, five tasks; round 1's plan is unchanged). It is the engineer's to review and commit; `/codeo:implement` needs it committed.

**Decisions.**
- F1 (blocking, the plan's): a fixture-only `CM_DOCKER_CONFIG` replaces the pass-through of the caller's `DOCKER_CONFIG`; a case proves an exported one is ignored. Needed no question.
- Q9: close the pool race. `go_start_container` re-checks `keychain_locked` and `docker_reaches_keychain` before it falls back to `codeo issue` here, and stops at the `container` step. Rejected: keeping the cost and only documenting it.
- Q10: take F4 and F7 (the refusal goes through `go_fail home`, so the step settles as failed and the line reads `codeo: go: home: …`; `ping` runs under `checking keychain...`), F5 (drop the `gh auth login --insecure-storage` hint from this entry) and F6 (`done --sandbox` goes through `sbx`). Leave F8, to be filed with `/codeo:issue`.
- Q11: proceed and coordinate with #556 on `templates/containers.manifest`.

**Documentation pages the plan changes:** `.devcontainer/README.md`, `docs/troubleshooting.md`, the `go` and `done` help and `codeo.1`, `changelog.d/555.md`; `docs/setting-up.md` only if it contradicts them.

### Round 3 — 2026-12-22
(send-back from qc.md round 2)

Plan file: `docs/plans/2026-12-22-keychain-only-when-needed-555-round-3.md` (an implementation plan, three tasks; rounds 1 and 2 are unchanged). It is the engineer's to review and commit; `/codeo:implement` needs it committed.

**Decisions.**
- F1 (blocking, the plan's): `docs/home-checkout.md`, corrected on the engineer's word after round 2's implement step, joins the footprint. The page needs no further edit. Needed no question.
- Q12: take F2 (the container-step refusal reads `…unlock it with security -v unlock-keychain …; the branch is pushed: then retry with codeo issue <N> <branch>`, with no "run this again"; the `home` step's line is unchanged), F4 (the README's `codeo done` failure sentence is reworded to what `cmd_done` does), F5 (the stale `cmd_go` comment) and F6 (`docs/troubleshooting.md` line 77). Leave F3 (copying `codeo issue`'s pool decision into `go`) and F7 (changelog clause order).
- Round 1's F8 (`tests/mac-check.sh` gives the host command no bash 3.2 coverage) stays a promise line for `/codeo:issue`; no issue number yet.

**Documentation pages the plan changes:** `.devcontainer/README.md`, `docs/troubleshooting.md`, the go help in the template and `codeo.1`.


### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, tests/fixtures/codeo-command-lib.sh, tests/codeo-command-go-done-serve.test.sh, tests/codeo-command.test.sh, .devcontainer/README.md, docs/setting-up.md, docs/troubleshooting.md, changelog.d/555.md, docs/plans/2026-12-22-keychain-only-when-needed-555.md, docs/plans/2026-12-22-keychain-only-when-needed-555-round-2.md, docs/plans/2026-12-22-keychain-only-when-needed-555-round-3.md, docs/home-checkout.md
wiki:       none
exclusive:  none
sequenced:  beside #554 — docs/troubleshooting.md, docs/setting-up.md and changelog.d/** overlap, different passages (Q5, Q7), #554 has merged; beside #556 — templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, docs/troubleshooting.md, .devcontainer/README.md, tests/codeo-command-go-done-serve.test.sh overlap, generated files re-run not hand-merged (Q6, Q8); beside #556 — glob:templates/containers.manifest, stamp lines re-run by whichever merges second (Q11)
```

## Log

- 2026-12-22 — Q1-Q5 raised · cost: codeo 1.6.0 · 3m · fable-5-2 118k in + 1.1M cached / 15k out · time: model 2m38s · tools 0m04s · network 0m01s · engineer 0m00s · idle 0m00s · wall 2m43s · on macos-arm64
- 2026-12-22 — Q1-Q6 answered, draft written to plan-draft.md and presented at the review gate · cost: codeo 1.6.0 · 18m · fable-5-2 125k in + 1.2M cached / 16k out · sonnet-5-5 164k in + 1.7M cached / 27k out · time: model 6m12s · tools 0m11s · network 0m03s · engineer 11m05s · idle 0m00s · wall 17m31s · on macos-arm64
- 2026-12-22 — plan approved and written; Q7-Q8 raised by the footprint check · cost: codeo 1.6.0 · 32m · fable-5-2 125k in + 1.2M cached / 16k out · sonnet-5-5 168k in + 2.5M cached / 31k out · time: model 6m32s · tools 0m25s · network 0m08s · engineer 25m14s · idle 0m00s · wall 32m19s · on macos-arm64
- 2026-12-22 — planned: docs/plans/2026-12-22-keychain-only-when-needed-555.md · cost: codeo 1.6.0 · 36m · fable-5-2 125k in + 1.2M cached / 16k out · sonnet-5-5 173k in + 3M cached / 34k out · time: model 6m55s · tools 0m13s · network 0m26s · engineer 28m15s · idle 0m00s · wall 35m49s · on macos-arm64
- 2026-12-22 — round 2 (send-back from qc.md round 1): Q9-Q10 raised · cost: codeo 1.6.0 · 0m · fable-5-2 337k in + 375k cached / 3k out · time: model 0m32s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m36s · on macos-arm64
- 2026-12-22 — round 2: Q9-Q10 answered, footprint moved to Notes with glob:templates/containers.manifest added, Q11 raised (overlap with #556) · cost: codeo 1.6.0 · 2m · sonnet-5-5 37k in + 2.1M cached / 10k out · time: model 1m22s · tools 0m01s · network 0m09s · engineer 0m00s · idle 0m00s · wall 1m32s · on macos-arm64
- 2026-12-22 — planned round 2: docs/plans/2026-12-22-keychain-only-when-needed-555-round-2.md · cost: codeo 1.6.0 · 127m · sonnet-5-5 352k in + 3.5M cached / 29k out · time: model 3m20s · tools 0m04s · network 0m14s · engineer 122m59s · idle 0m00s · wall 126m37s · on macos-arm64
- 2026-12-22 — round 3 (send-back from qc.md round 2): Q12 raised · cost: codeo 1.6.0 · 0m · fable-5-2 291k in + 20k cached / 2k out · time: model 0m17s · tools 0m00s · network 0m03s · engineer 0m00s · idle 0m00s · wall 0m20s · on macos-arm64
- 2026-12-22 — planned round 3: docs/plans/2026-12-22-keychain-only-when-needed-555-round-3.md · cost: codeo 1.6.0 · 6m · fable-5-2 292k in + 330k cached / 2k out · sonnet-5-5 29k in + 1.2M cached / 8k out · time: model 1m17s · tools 0m00s · network 0m09s · engineer 5m02s · idle 0m00s · wall 6m28s · on macos-arm64
