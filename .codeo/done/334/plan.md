# Issue #334 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/334 |
| Branch | `fix/334-tests-serve-live-sh-readme` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Round 1 done: Q1-Q4 answered, the plan was approved on 2026-12-12 and written to `docs/plans/2026-12-12-serve-live-pool-wording-334.md` (unstaged, awaiting the engineer's commit). Nothing is open; the next step is `/codeo:implement`.

What exploration found:

- **Both wordings are correct; which one a host gives depends on whether it has a pool.** `home-launch.sh` takes the pool path only when the serve volume holds `pool.conf` (`.devcontainer/scripts/home-launch.sh:330`), and `codeo-pool.sh` writes that file, with a `local` line for this machine, only when the pool has at least one other host ("A pool of this machine alone is the single-host path", `.devcontainer/codeo-pool.sh:267`). So:

  | | host with no pool | host with a pool |
  |---|---|---|
  | `ping` | `serve: ok` | `<name>: serve: ok` per host (`local: serve: ok` for this machine) |
  | second `start` of one issue | `serve: failed: … already exists`, exit 1 (from `codeo-container.sh`, relayed by the service) | `home-launch: refused: #<N> is already on <name> (<container> <state>)`, exit 1, from the client, before any start is sent (`home-launch.sh:274`) |

  The issue's "every `ping` answer is prefixed" holds on the hosts that ran the script, all of which have a pool; a host that never ran `codeo serve add` still gets the bare answers.
- **The script.** Without `--pool`, `tests/serve-live.sh:361` accepts only `^serve: ok`, and `:495` accepts only `serve: failed:` for the second start. Run without `--pool` on a host that already has a pool, both fail on correct behaviour. With `--pool`, the ping check (`:353-360`) already expects the prefixed form and the real-start block is skipped (`:470-471`), so only the no-`--pool` branch is wrong.
- **The README.** `.devcontainer/README.md:404` ("An existing container … is not a refusal: `codeo-container.sh` stops with 'already exists' and the host answers `serve: failed: <reason>`") sits in the section that describes the service's own protocol and is true of what the service answers. `:475` (in *Rotation*) is true of what the client prints when there is a pool. Neither says which setup it speaks for, so together they read as a contradiction. The protocol table's `ping` → `serve: ok` (`:394`) is the service's answer and `:473` already gives the pool form.
- **The suite.** `tests/host-launch.test.sh:539` (`sl_run`) runs the live script under `env -i` with stub `docker`, `gh` and `codeo`; today's cases stop at the preconditions. A new case can give the stub `docker` canned `exec` answers (`local: serve: ok`; `serve: started …`; then `home-launch: refused: #5 is already on local (codeo-tester-5 running)`) and assert the two `ok` lines, and a second case the bare single-host answers.
- **Other workflows.** #355, #365 and #368 are at `init` with no footprint and no changed paths, so there is nothing to compare yet.
- **Shape.** One pull request; a plan under `docs/plans/`, no reference document; no invariants document, no shared environment and no `wiki` module are configured.

## Questions

### Q1 — "The README states one answer": one answer per setup, or one answer outright?

**Why it matters:** the acceptance criterion says the README states one answer for a second start, but the system really gives two, by setup (table above), and changing what the service answers is out of scope. I would rewrite `.devcontainer/README.md:404` to say it describes the service's own answer, which is what a home machine *without a pool* shows, and add that with a pool the client refuses first, quoting the line and linking to *Rotation* (`:475`); `:475` gains the matching half-sentence ("without a pool, see *What is refused*"). The README then gives exactly one answer for each setup and no pair of sentences disagrees. If you instead want a single answer everywhere, that needs the single-host path to refuse like the pool path, which is a behaviour change and a different issue.
**Options:** one answer per setup, each sentence naming its setup and pointing at the other (recommended: it is the only reading that is true without changing behaviour) · one answer outright; this issue then only fixes the script, and the behaviour change is filed through `/codeo:issue`.

**Answer:**
One answer per setup, each sentence naming its setup and pointing at the other (the recommended option; "go with your picks", 2026-12-12).

### Q2 — Should the script hold each setup to its own wording, or accept either wording anywhere?

**Why it matters:** it decides what the two checks can still catch. *Strict:* the script learns the setup from the ping answer (lines of the form `<name>: serve: ok` mean a pool) and then requires, with a pool, `local: serve: ok` and a second start that exits 1 with `home-launch: refused: #<N> is already on <name> (codeo-<owner>-<N> running)`; without one, the bare `serve: ok` and `serve: failed:` as today. A pool host that answered a second start with `serve: failed:` (the pre-check missed the container) would be a FAIL. *Loose:* one pattern, `(serve: failed:|home-launch: refused: #<N> is already on )`, on any host; shorter, and it would pass that regression. Either way the "did not rebuild the container" check stays.
**Options:** strict, by setup (recommended: a live check exists to catch the wrong answer, and the setup is readable from the ping line the script already has) · loose, either wording on any host.

**Answer:**
Strict, by setup (the recommended option; "go with your picks", 2026-12-12).

### Q3 — Without `--pool` on a host that has a pool, the "real start" can land on another machine. Fix here, file it, or leave it?

**Why it matters:** found while reading, not in the issue. In that setup `start` goes to the next host in rotation (`home-launch.sh:296-306`), which need not be this machine; the script then runs `docker ps` and `docker inspect` on this machine (`tests/serve-live.sh:481`, `:492`) and reports `FAIL docker ps shows codeo-<owner>-<N> running` for a container that is running, elsewhere, and it never removes that container. The run in the issue happened to land on `local`. It is the same kind of false FAIL, but a different check and a larger change (read `home-launch: started on <name>`, skip or redirect the local `docker` checks when the name is not `local`), so I would not widen this plan to absorb it.
**Options:** file it as its own issue through `/codeo:issue` (recommended: the issue's two checks stay the whole scope here) · fix it in this plan: when the start lands on a host other than `local`, the local `docker` checks become a `skip` naming that host · leave it, the second issue is not worth having.

**Answer:**
File it as its own issue through `/codeo:issue`; the issue's two checks stay the whole scope here (the recommended option; "go with your picks", 2026-12-12).

### Q4 — Is a stubbed suite case the proof, or do you also want the live run on a pool host?

**Why it matters:** the first acceptance criterion is literally a live run (`bash tests/serve-live.sh --issue <N> --branch <branch>` on a host with a pool). Two stubbed cases in `tests/host-launch.test.sh` replay the exact outputs the issue quotes (and the bare single-host ones) and let `/codeo:qc` grade it from `bash tests/run.sh` in this container. A live run adds a last task marked `Runs on: the engineer's host`: `/codeo:implement` stops there until you run it on a pool host and paste the output; it needs an issue number and a branch on origin that holds `.codeo/<N>/init.md`, and it starts that issue's real container, which you remove afterwards with `codeo rm <N>`. The command is one any shell passes through unchanged, so I do not need to know your shell.
**Options:** the stubbed suite cases only (recommended: same call as #335's Q2; the stubs feed the checks the very lines the hosts printed) · also one host task at the end; name the issue number and branch to use, or say "pick at run time".

**Answer:**
The stubbed suite cases only, no host task (the recommended option; "go with your picks", 2026-12-12).

## Notes

- 2026-12-12 — calls made without asking, to correct at the draft if wrong: only the no-`--pool` branch of the ping check and the real-start block's second-start check change, plus the script's header comment (`tests/serve-live.sh:34-38`) so it names both wordings; the `--pool` path, `home-launch.sh`, `codeo-serve.sh` and `codeo-pool.sh` are not touched. The protocol table (`README.md:394`) stays, since it is the service's answer. A `changelog.d/334.md` entry follows the existing convention. `.devcontainer/README.md` is the only documentation page that moves.
- 2026-12-12 — the `engineering` skills are not needed: no new component, data flow or technology choice.

- 2026-12-12 — a later issue is promised: without `--pool` on a host that has a pool, `tests/serve-live.sh`'s real start can land on another host, so its local `docker ps`/`docker inspect` checks report a false FAIL and the container is never removed (Q3). `/codeo:issue` was refused here by the role check (`/codeo:issue runs in a home checkout … but this checkout's role is issue:334`); file it with `/codeo:issue` in the home checkout.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-12-serve-live-pool-wording-334.md` (unstaged, awaiting the engineer's commit) |
| Shape | a plan under `docs/plans/`, no reference document: three tasks, one pull request |

**Decisions.** Q1: the README gives one answer per setup, each sentence naming its setup and pointing at the other. Q2: the script is strict by setup: the ping answer (`serve: ok` or `local: serve: ok`) tells it which wording the second start must have. Q3: the false FAIL when the real start lands on another pool host is not fixed here; it is a promised later issue (see Notes), `/codeo:issue` being refused by the role check in this checkout. Q4: the proof is stubbed suite cases in `tests/host-launch.test.sh` (`bash tests/host-launch.test.sh`, then `bash tests/run.sh`); no task runs on the engineer's host. The two judgements become pure functions in `tests/fixtures/serve-live-answers.sh`, so the suite can replay the issue's quoted lines without a container.

**Rejected.** One wording for both setups (needs a behaviour change, out of scope); accepting either wording on any host (would pass a pool host whose pre-check missed the container); widening this plan to the Q3 false FAIL; a real-host task.

**Documentation.** `.devcontainer/README.md` lines 404 and 475 move (Task 3), plus `changelog.d/334.md`. No intake question was resolved. No `/codeo:issue` filed (refused by the role check); the `engineering` skills were not needed. agy did not run (not asked for).

### Footprint

```
files:      tests/serve-live.sh, tests/fixtures/serve-live-answers.sh, tests/host-launch.test.sh, .devcontainer/README.md, changelog.d/334.md, docs/plans/2026-12-12-serve-live-pool-wording-334.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-12 — Q1-Q4 raised · cost: codeo 1.1.1 · 2m · fable-5-2 92k in + 1M cached / 12k out · time: model 1m58s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m05s · on linux-x86_64
- 2026-12-12 — Q1-Q4 answered; plan approved and written: docs/plans/2026-12-12-serve-live-pool-wording-334.md · cost: codeo 1.1.1 · 17m · fable-5-2 97k in + 1.1M cached / 13k out · sonnet-5-5 129k in + 1.2M cached / 13k out · time: model 3m52s · tools 0m27s · network 0m00s · engineer 12m20s · idle 0m00s · wall 16m39s · on linux-x86_64
