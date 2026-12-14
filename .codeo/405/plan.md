# Issue #405 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/405 |
| Branch | `feat/405-make-codeo-home-single-home` |
| Updated | 2026-12-14 |

## Where this stands

Round 1. Q1-Q9 are answered and the plan is approved and written to `docs/plans/2026-12-14-home-container-single-home-405.md` (unstaged, for your review). The footprint check found two overlaps with #417 (`docs/troubleshooting.md`, `tests/readme.test.sh`); Q10 and Q11 ask how to handle them. Both are answered (proceed and coordinate), the footprint records it, and the outcome below is written.

## Questions

### Q1 — Which home do `codeo go` and `codeo done` use when more than one is available?

**Why it matters:** it is the first branch in both commands and every test fixture is built around it. The fourth acceptance criterion says a host clone still works "with an explicit `$CODEO_HOME_CLONE` (or inside a host `codeo-home` checkout without a home container)", which leaves one case open: you are standing in a host home checkout *and* `codeo-<owner>-home` exists.

**Options:**
- **(a) recommended** — in this order: `CODEO_HOME_CLONE` set → that host clone (explicit always wins); else the home container exists → the container (started first when it is stopped); else the current directory's role is `home` → that host clone; else stop with one `go: home:` line naming `codeo home`.
- (b) the current directory wins over the container whenever its role is `home` (today's behaviour is kept wherever a host clone is in use, and the container is used only from elsewhere).

**Answer:**
(a). Precedence: explicit `CODEO_HOME_CLONE` → home container (auto-started if stopped) → current dir if its role is `home` → error naming `codeo home`.

### Q2 — When there is no home container at all and no host clone, does `codeo go` build one or stop?

**Why it matters:** the issue says "starting it if stopped, or prompting/running `codeo home` as appropriate". A first `codeo home` builds an image for minutes, and the new container's `claude` is signed out (its config lives on its own volume), so a `go` that built it could still not run init.

**Options:**
- **(a) recommended** — a stopped home container is started without asking; a missing one stops `go` and `done` with one line: `no home container; run codeo home, then sign in to claude there (codeo shell home)`.
- (b) a missing one is built by `go` itself (`codeo home`), and `go` then stops at `init` with the sign-in message.

**Answer:**
(a). Auto-start a stopped home container; if missing, fail fast with the one-line message pointing to `codeo home` and `codeo shell home`.

### Q3 — In the home-container path, who starts the issue's container: init, or `codeo go` itself?

**Why it matters:** inside the home container, `/codeo:init`'s overlay already runs `home-launch.sh start <N> <branch>` when the host service is installed. If `go` simply runs init there, three things go wrong: (1) a first image build outlasts the headless run's 10-minute tool limit, init reports "not started" and `go` would then start a second container locally while the first is still building; (2) `codeo go <N> --sandbox` would get a dev container from init *and* a sandbox from `go`; (3) the host name the third criterion asks `go` to print would have to be scraped from Claude's prose.

**Options:**
- (a) init starts it, as in `codeo shell home`; `go` afterwards asks the pool which host holds it (`codeo-pool.sh holder`). Least new code; the three problems above stay and need guards.
- **(b) recommended** — `go` starts it. `go` runs the headless init in the home container with one environment variable set (`CODEO_LAUNCH=caller`), which makes `home-launch.sh start` answer "left to the caller" (exit 3, the existing no-service status) so init starts nothing. Then `go` itself runs `home-launch.sh start <N> <branch>` in the home container, with no time limit, and reads the host from its `home-launch: started on <name>` line. Exit 3 there (no host service) falls back to `codeo issue <N> <branch>` on this machine, as today; a sandbox kind skips the service and goes straight to `codeo issue --sandbox`. Same pool path and same round-robin as init's; changes `home-launch.sh` (a template file) and not the init skill.
- (c) as (b), but init is told through a new `--no-launch` argument. Changes `skills/init/SKILL.md`, so the launcher would depend on a plugin release newer than the pinned one.

**Answer:**
(b). `codeo go` sets `CODEO_LAUNCH=caller` for the headless init so `home-launch.sh` skips the launch, then `go` runs `home-launch.sh start` itself.

### Q4 — How does `codeo go` show the leases other issues hold? (open at intake)

**Why it matters:** init prints `#<M> holds <resource>` / `#<M> waits for <resource>`, but only inside the headless run's result text, which a successful `go` discards. stdout has to stay `container:` / `branch:` lines only.

**Options:**
- **(a) recommended** — `go` reads them itself: a new `leases` step after `board` runs `intake.sh lease list --tsv` in the home (container or clone) and prints one `codeo: note: #<M> holds <resource>` or `… waits for <resource>` line per other issue on stderr. Deterministic, never blocks, and a failed read is one `note:` line, as in init.
- (b) on success, print init's whole result text on stderr, indented, as the failures already do. Nothing is parsed, but every `go` prints a paragraph of prose.
- (c) pick the `holds` / `waits for` lines out of the result text. Depends on Claude's wording.

**Answer:**
(a). `go` runs `intake.sh lease list --tsv` itself and prints deterministic `codeo: note:` lines on stderr.

### Q5 — Does `codeo issue <N>` send the container to a pool host? (open at intake)

**Why it matters:** `codeo issue` always starts on the machine it runs on, even on a controller with a pool. Making it pool-aware duplicates what `codeo go` and `/codeo:init` do through the home container; leaving it silent keeps the surprise the issue complains about.

**Options:**
- **(a) recommended** — it stays local, and says so: on a controller whose `pool.conf` names other hosts it prints `codeo: note: starting on this machine; codeo go <N> or /codeo:init schedules on the pool` on stderr, and it refuses with the holder's name when a pool host already holds `#<N>`'s container (the same `holder` lookup `shell` and `rm` use), so it can no longer create a duplicate. No new flag. Documented as the container-only escape hatch.
- (b) pool-aware by default with a `--local` flag: it asks the home container to schedule the start, and `--local` keeps today's behaviour. Needs a running home container for a command that today needs none.
- (c) stays local with the note only, no holder check (no network call added to `codeo issue`).

**Answer:**
(a). `codeo issue` stays local with a stderr note pointing to `codeo go` / `/codeo:init` on pool controllers, and refuses via the `holder` lookup if a pool host already holds #<N>.

### Q6 — What does `codeo go` print on stdout once the host is known?

**Why it matters:** the third criterion says it "prints the host and container name"; scripts read stdout by its `container:` and `branch:` keys today.

**Options:**
- **(a) recommended** — a third line, always, after the two that exist: `host: <name>`, with `local` when the container is on this machine. Keyed readers are unaffected and the output has one shape.
- (b) the `host:` line only when the container is on another machine.
- (c) the host goes to stderr as a `note:` and stdout stays two lines.

**Answer:**
(a). Always print `host: <name>` (`local` when local) as a third stdout line after `container:` and `branch:`.

### Q7 — The close overlay prints no removal command for an owner-named container. Fix it here?

**Why it matters:** `.codeo/overlays/close.md` prints its command only when the lock's `volume:` line is exactly `codeo-<N>`. Containers have been named `codeo-<owner>-<N>` for some time; this checkout's own lock reads `volume: codeo-kbajpai-405`, so after a merge `/codeo:close` would say "find the container with `docker ps`" and name no command. Swapping `codeo rm <N>` for `codeo done <N>` in that sentence (the fifth criterion) changes nothing an engineer sees unless the rule also accepts the owner-named volume.

**Options:**
- **(a) recommended** — fix it here: the finished-close paragraph prints `codeo done <N>` when `volume:` is `codeo-<N>` or `codeo-<slug>-<N>` with `<N>` the lock's issue (the slug rule is the one `container_name` uses), for the container and the sandbox paragraphs alike; stash and abandon keep `codeo rm <N>`. Same change in `templates/containers/.codeo/overlays/close.md`, pinned in `tests/close-removal.test.sh`.
- (b) only swap the command name here and file the volume rule as its own issue through `/codeo:issue`.

**Answer:**
(a). Fix the owner-named volume rule (`codeo-<N>` or `codeo-<slug>-<N>`) in both `.codeo/overlays/close.md` and `templates/containers/.codeo/overlays/close.md` here.

### Q8 — How far does the quick start drop the host's `claude` and plugin steps?

**Why it matters:** `docs/quickstart.md` lists `claude` as a prerequisite, signs it in on the host in step 2 and installs the plugins on the host in step 3. With `go` and `done` running in the home container, none of that is needed on the host; the first criterion says "no host `claude` install". The sixth asks for "one clear home-container-first setup".

**Options:**
- **(a) recommended** — the main path becomes: prerequisites (no `claude`) → `gh auth login` → install the `codeo` command → `codeo home` → sign in to `claude` once inside `codeo shell home` → first issue with `codeo go <N>` … `codeo done <N>`. The host `claude`, the host plugin install and the `~/codeo-home` clone move to one optional section at the end, "A home checkout on the host instead", which links to `docs/home-checkout.md`. `docs/first-workflow.md`, `docs/home-checkout.md`, `.devcontainer/README.md`, `codeo.1` (and its embedded copy) and `lib/issue-start.md`'s path 3 are brought in line.
- (b) keep steps 2 and 3 as they are and only remove the mandatory clone from step 6.

**Answer:**
(a). Make `docs/quickstart.md` home-container-first; host `claude`, plugin install and `~/codeo-home` move to an optional section at the end.

### Q9 — One pull request, or two?

**Why it matters:** the change touches the launcher and its template copy, `home-launch.sh`, two overlays, six pages and the tests. `tests/quickstart.test.sh`, `tests/codeo-help.test.sh` and `tools/man-embed.sh --check` tie the pages and the man page to the launcher's text, so a split leaves one half failing its own checks unless the docs half lands second and quickly.

**Options:**
- **(a) recommended** — one pull request; the plan orders the tasks launcher → overlays → pages, each proved by its own test.
- (b) two: behaviour and tests first, pages and the man page second.

**Answer:**
(a). One pull request.

### Q10 — Overlap with #417 on `docs/troubleshooting.md`

**Why it matters:** #417 (`fix/417-fix-codeo-doctor-bugs-claude`, assignee kbajpai, at plan, waiting for `/codeo:implement`) lists `docs/troubleshooting.md` in its footprint, and this plan edits it too (Task 8 rewrites the two `codeo go` entries and adds a `no home container` entry). Two branches changing one file merge cleanly only when the edits sit in different places; neither branch has changed a file yet, so nothing can be diffed. Printed by `overlap.sh` as `417<TAB>glob:docs/troubleshooting.md`.
**Options:** proceed and coordinate · sequence after #417 · re-scope.
My pick: proceed and coordinate: the edits are in different sections (#417 is about `/codeo:doctor`), so a merge conflict is unlikely and only needs whoever merges second to rebase.

**Answer:**
Proceed and coordinate. #405's edits (`## During a workflow` and `host-command-go-done`) and #417's edits (`## Checks from /codeo:doctor` and `doctor_checks`) are in disjoint sections, so whichever merges second can rebase cleanly.

### Q11 — Overlap with #417 on `tests/readme.test.sh`

**Why it matters:** #417 (`fix/417-fix-codeo-doctor-bugs-claude`, assignee kbajpai, at plan, waiting for `/codeo:implement`) lists `tests/readme.test.sh` in its footprint, and this plan edits it too (Task 8 adds assertions about the one-command README section and the troubleshooting wording). Two branches changing one file merge cleanly only when the edits sit in different places; neither branch has changed a file yet, so nothing can be diffed. Printed by `overlap.sh` as `417<TAB>glob:tests/readme.test.sh`.
**Options:** proceed and coordinate · sequence after #417 · re-scope.
My pick: proceed and coordinate: the edits are in different sections (#417 is about `/codeo:doctor`), so a merge conflict is unlikely and only needs whoever merges second to rebase.

**Answer:**
Proceed and coordinate. #405's edits (`## During a workflow` and `host-command-go-done`) and #417's edits (`## Checks from /codeo:doctor` and `doctor_checks`) are in disjoint sections, so whichever merges second can rebase cleanly.

## Notes

- 2026-12-14 — `superpowers:brainstorming` ran before the questions; under `/codeo:plan` its questions are the numbered ones above.
- 2026-12-14 — Answers Q1-Q9 were given in chat (all the recommended options) and copied into the Answer fields above.
- 2026-12-14 — Decided without asking, because the issue or the code settles them: the Ready gate applies in both paths (host clone and home container), so the `Backlog` promotion and its `--from backlog` call are removed outright; `codeo done` proves and records in the home (`cleanup.sh prove`, `cleanup.sh record`, `intake.sh commit cleanup`) and removes on the host or the pool host, as it does now; a home container whose `claude` is signed out stops `go` at `init` with a line naming `codeo shell home`; `codeo list` (#383), `codeo open` (#379) and sign-in persistence (#358) stay out.
- 2026-12-14 — Other workflows in flight (`inflight.sh --except 405`): #391 `feat/391-close-pin-check-image-verification` (the pin-check and image-verification gaps left by #344), #417 `fix/417-fix-codeo-doctor-bugs-claude` and #427 `fix/427-fix-red-macos-ci-job`, all kbajpai's and at init or plan. None has a footprint or a changed file, so there is nothing to compare, which is not the same as touching nothing. An earlier note here said #391 concerned `/codeo:close`; that was a misreading of its branch name, and the engineer corrected it.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-14-home-container-single-home-405.md` (unstaged, awaiting the engineer's commit) |
| Shape | a plan under `docs/plans/` of nine tasks; no reference doc (the issue and Q1-Q9 are the design) |
| Approved | 2026-12-14 |

**Decisions.**
- *The home.* `home_pick` (explicit `CODEO_HOME_CLONE`, then the home container, then the current directory when it is a home checkout; a stopped container is started, none at all stops the command) and `home_exec`, which runs a command in the clone or through a new `codeo-container.sh exec home <cmd>`; `go` and `done` call `home_exec` instead of `cd "$clone"`, so there is one code path (Q1, Q2).
- *Launch.* `go` runs init with `CODEO_LAUNCH=caller`, which makes `home-launch.sh start` exit 3 with `left to the caller`, then starts the container itself with `home-launch.sh start`, which owns the pool round-robin, and reads the host from `home-launch: started on <name>`; exit 3 falls back to a local `codeo issue`, a sandbox never calls it (Q3).
- *Board.* Ready is the only gate: the Backlog promotion and the `--from backlog` call are deleted, and `Backlog`, `none` and `unset` stop `go` at `board` with `/codeo:triage` named.
- *Intake questions resolved here.* Lease warnings: `go` reads `intake.sh lease list --tsv` itself and prints `codeo: note:` lines on stderr (Q4). `codeo issue`: stays local, notes it on a controller with a pool, and refuses when a pool host already holds the issue (Q5). Output: a third stdout line, `host: <name>` or `local` (Q6).
- *Close overlay.* Finished closes print `codeo done <N>` (stash and abandon keep `codeo rm <N>`), and the volume rule accepts `codeo-<slug>-<N>` as well as `codeo-<N>`, in both the project and the template overlay (Q7).
- *Pages.* The quick start becomes home-container-first, with host `claude`, plugin install and the `~/codeo-home` clone in one optional last section (Q8). One pull request (Q9). Overlaps with #417 on `docs/troubleshooting.md` and `tests/readme.test.sh`: proceed and coordinate (Q10, Q11).

**Options rejected.** The current directory beating the container (Q1 b); building a missing home container inside `go` (Q2 b); init starting the container, or a new `--no-launch` argument that would tie the launcher to a newer plugin (Q3 a, c); parsing lease lines out of init's prose (Q4 c); a pool-aware `codeo issue` with `--local` (Q5 b); a `host:` line only for remote hosts (Q6 b); two pull requests (Q9 b).

**Documentation the plan changes.** `docs/quickstart.md`, `docs/first-workflow.md`, `docs/home-checkout.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, `.devcontainer/README.md`, the man page and `codeo help`, `lib/issue-start.md`, and the close and init overlays. No wiki module is configured.

**Left out, for later.** `/codeo:cleanup`'s removal command (`codeo rm {N}` in `.codeo/overlays/cleanup.md`) records nothing in the ledger either; changing it touches `tests/cleanup-skill.test.sh` (the `skill` exclusive resource), so it is listed under "Not in this plan" and not filed yet, on the engineer's say-so.

### Footprint

```
files:      .devcontainer/codeo, .devcontainer/codeo-container.sh, .devcontainer/codeo.1, .devcontainer/scripts/home-launch.sh, .devcontainer/README.md, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo.1, templates/containers/.codeo/overlays/close.md, templates/containers/.codeo/overlays/init.md, templates/containers.manifest, .codeo/overlays/close.md, .codeo/overlays/init.md, lib/issue-start.md, docs/quickstart.md, docs/first-workflow.md, docs/home-checkout.md, docs/setting-up.md, docs/troubleshooting.md, docs/plans/2026-12-14-home-container-single-home-405.md, changelog.d/405.md, tests/cmd-mode.test.sh, tests/home-launch.test.sh, tests/codeo-command-go-done-serve.test.sh, tests/codeo-command.test.sh, tests/codeo-help.test.sh, tests/close-removal.test.sh, tests/init-overlay.test.sh, tests/quickstart.test.sh, tests/issue-start.test.sh, tests/readme.test.sh, tests/fixtures/codeo-command-lib.sh
wiki:       none
exclusive:  none
sequenced:  beside #417 — docs/troubleshooting.md and tests/readme.test.sh are in both footprints, edits in disjoint sections (Q10, Q11)
```

## Log

- 2026-12-14 — Q1-Q9 raised · cost: codeo 1.1.1 · 3m · fable-5-2 141k in + 1.7M cached / 15k out · time: model 2m43s · tools 0m09s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m52s · on linux-x86_64
- 2026-12-14 — Q1-Q9 answered; draft written to .codeo/405/plan-draft.md and presented for approval (engineering skills unavailable: structure applied directly) · cost: codeo 1.1.1 · 12m · fable-5-2 147k in + 1.9M cached / 16k out · sonnet-5-5 208k in + 2M cached / 35k out · time: model 7m50s · tools 0m20s · network 0m00s · engineer 3m31s · idle 0m00s · wall 11m41s · on linux-x86_64
- 2026-12-14 — plan approved and written to docs/plans/2026-12-14-home-container-single-home-405.md; Q10-Q11 raised (overlap with #417) · cost: codeo 1.1.1 · 106m · fable-5-2 147k in + 1.9M cached / 16k out · sonnet-5-5 431k in + 3.2M cached / 42k out · time: model 8m50s · tools 0m32s · network 0m00s · engineer 96m10s · idle 0m00s · wall 105m32s · on linux-x86_64
- 2026-12-14 — planned: docs/plans/2026-12-14-home-container-single-home-405.md; Q10-Q11 answered (beside #417); no issue filed; engineering skills unavailable, structure applied directly · cost: codeo 1.1.1 · 115m · fable-5-2 147k in + 1.9M cached / 16k out · sonnet-5-5 435k in + 3.9M cached / 46k out · time: model 9m30s · tools 0m39s · network 0m00s · engineer 104m37s · idle 0m00s · wall 114m46s · on linux-x86_64
