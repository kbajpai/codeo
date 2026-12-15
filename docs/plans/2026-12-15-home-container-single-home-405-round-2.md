# One home environment, round 2: make the pool fallback and the docs true — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Correct what `/codeo:qc` round 1 found in the home-container change (#405): `codeo go`'s local fallback and every page that describes it say the same true thing when a pool host does not answer; no page says `go` "needs only the codeo command and Docker"; `docs/setting-up.md` states the home order the code uses; and the smaller, answered findings (F5, F6, F8, F9, F10, F12) are fixed.

**Architecture:** No new mechanism. `go_start_container` (the launcher) learns to say *why* its local fallback failed when the pool lookup `codeo issue` makes (`codeo-pool.sh holder`, exit 5) found a host that did not answer, and to treat a missing `home-launch.sh` as "no service". The rest is wording: pages, help and man text, and the tests that pin them. Round 1's plan (`docs/plans/2026-12-14-home-container-single-home-405.md`) and its Global Constraints still hold; this file lists only what round 2 changes.

**Tech Stack:** bash 3.2/4.3, roff (man page), Markdown, bash tests (`bash tests/run.sh [pattern]`).

**Spec:** none beyond the issue's acceptance criteria (`.codeo/405/init.md`), round 1's plan, and the answers to Q12-Q14 in `.codeo/405/plan.md`: Q12 (a) keep the refusal and say so, naming `codeo serve remove <name>` (not `codeo serve hosts`, which only lists) as the command that drops an unreachable host; Q13 (a) say what `go` does not need, linking the quick start's prerequisites; Q14 (a) take F5, F6, F8 (docs), F9, part of F10 and F12, and leave F4, F7 and F11.

```mermaid
flowchart TD
    P["home-launch.sh start N branch"] -- "exit 0: started on H" --> O["container, branch, host: H"]
    P -- "exit 127: script not in the home" --> N["note, then codeo issue (F6)"]
    P -- "exit 3: no service / no host answered" --> I["codeo issue N branch (local)"]
    N --> I
    I -- "pool lookup: a host did not answer (exit 5)" --> H["stop at container: names the host and codeo serve remove (F1)"]
    I -- "ok" --> L["container, branch, host: local"]
    I -- "other failure" --> R["stop at container: retry with codeo issue"]
    P -- "exit 1" --> S["stop at container: reason"]
```

## Global Constraints

- **Round 1 still binds:** managed files (`codeo`, `codeo-container.sh`, `codeo.1`) are edited in `templates/containers/.devcontainer/` only and rendered with `bash scripts/containers.sh --force`; `tests/pipefail-safe` (no statement ends in `grep -q` after a pipe); bash 3.2/BSD in `codeo-container.sh`; documentation in present tense with no issue numbers, "now" or "no longer"; staging by name; stamping (`bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, then `--force`) only in the last task, so `template-manifest` fails on stale hashes until then.
- **Messages, exactly** (new in this round; `<N>`, `<branch>` as in round 1; `<names>` is the list the lookup printed after `did not answer:`, `<first>` its first name):
  - `go` container step, the fallback's `codeo issue` failed and the lookup said a host did not answer: `codeo: go: container: codeo issue <N> <branch> failed; the branch is pushed: a pool host did not answer (<names>): retry with codeo issue <N> <branch> once it does, or drop it from the pool with codeo serve remove <first>`.
  - `go` container step, any other `codeo issue` failure: unchanged (`… failed; the branch is pushed: retry with codeo issue <N> <branch>`).
  - `home-launch.sh` exit 127 (the script is not in the home): one stderr note `codeo: note: go: container: home-launch.sh is not in the home; starting on this machine`, then the same local `codeo issue` as exit 3.
- **`host:` is** the pool host's name; for a single-host service, the address the service answers on (what `home-launch: started on <x>` prints, for example `host.docker.internal`); `local` when the container or sandbox started here without a service. Every page that says what `host:` is says all three.
- **What `go` needs on the host,** in every page that says it: it needs no host clone and no host `claude`; the prerequisites (bash 4.3, `flock`, `jq`, `git`, `curl`, `gh`, Docker) are the quick start's *1. Prerequisites*. No page says "needs only the codeo command and Docker".
- **The local fallback,** in every page that describes it: `go` starts the container on this machine when `home-launch.sh` has no service (exit 3) and no pool is configured, or when the pool lookup `codeo issue` makes finds that no host holds the container; when a pool is configured and a host did not answer, `codeo issue` refuses (a second container here could duplicate the one on that host), and `go` says so and names `codeo serve remove <name>`, the command that drops an unreachable host from the pool.
- **Out of scope** (Q14): F4 (load-dependent failures in `cmd-mode` and `wiki-fingerprint`; `/codeo:qc` re-runs the suite), F7 (pool-start progress hidden while `go` captures it), F11 (the close overlay's manual `docker rm -f codeo-<N>` name, and `codeo done` refusing while the branch still exists on origin); these join the cleanup-overlay item under *Not in this plan*.
- **Documentation moved:** `lib/issue-start.md`, `docs/first-workflow.md`, `docs/home-checkout.md`, `docs/quickstart.md`, `docs/setting-up.md`, `docs/troubleshooting.md`, `.devcontainer/README.md`, the man page and the in-script help.

## File Structure

| File | Change |
|---|---|
| `templates/containers/.devcontainer/codeo` (+ rendered `.devcontainer/codeo`) | `go_start_container` (F1 message, F6 exit 127); `done`, `go` and `issue` help (F9, F8, F1) |
| `templates/containers/.devcontainer/codeo.1` (+ rendered) | the same man text |
| `lib/issue-start.md`, `docs/first-workflow.md`, `docs/home-checkout.md`, `docs/quickstart.md`, `.devcontainer/README.md` | "needs no host clone and no host claude" (F2); `host:` meaning (F8); fallback wording (F1); container name `codeo-<owner>-<N>` (F12) |
| `docs/setting-up.md` | the home order (F3) |
| `docs/troubleshooting.md` | the `jq` parenthetical (F5); the pool-down entry (F1) |
| `changelog.d/405.md`, `templates/containers.manifest` | the fallback sentence; the stamp |
| `tests/codeo-command-go-done-serve.test.sh` | F1, F6 and F10 cases |
| `tests/issue-start.test.sh`, `tests/readme.test.sh`, `tests/codeo-help.test.sh`, `tests/quickstart.test.sh` | the new needles |

## Task 1: `go` says why its fallback failed (F1)

**Files:** Modify `templates/containers/.devcontainer/codeo` (`go_start_container`); Test `tests/codeo-command-go-done-serve.test.sh`.

**Interfaces:** Consumes `go_fail <step> <text>`, the fallback call `CODEO_ISSUE_QUIET_POOL_NOTE=1 "$BASH" … issue …`, and `codeo-pool.sh holder`'s exit-5 text `no pool host holds #<N> (it may be on a host that did not answer: <names>); …`. Produces nothing later tasks call.

- [ ] **Step 1: tests first.** `t_go_fallback_names_an_unanswering_pool_host`: `hl_rc` 3 with `home-launch: no host answered`, a `pool.conf`, and the `pool_stub` answering `holder` with exit 5 and that text for one host `b`; `go 5` exits 1 and stderr ends with exactly the first message in Global Constraints (`<names>` = `b`, `<first>` = `b`). `t_go_fallback_failure_without_a_host_that_did_not_answer_is_unchanged`: the fallback fails for another reason (the issue stub exits 1 printing nothing about a host); the line is the old `… failed; the branch is pushed: retry with codeo issue 5 feat/5-x`. Run: `bash tests/run.sh codeo-command-go-done-serve`; expected: the first fails with the old line in stderr.
- [ ] **Step 2: implement.** In `go_start_container`, capture the fallback's stderr (relay it to stderr as today), and on failure pick the message above when the captured text has a line matching `it may be on a host that did not answer:`; take `<names>` from that line.
- [ ] **Step 3: proof.** `bash scripts/containers.sh --force && bash tests/run.sh codeo-command` exits 0, and the two cases pass.

## Task 2: a home without `home-launch.sh` starts locally, and `go`'s routing is proved (F6, F10)

**Files:** Modify `templates/containers/.devcontainer/codeo` (`go_start_container`); Test `tests/codeo-command-go-done-serve.test.sh`.

- [ ] **Step 1: tests first.** `t_go_missing_home_launch_script_falls_back_to_codeo_issue`: `hl_rc` 127 (the stub's `bash` reports the script missing), stderr has the F6 note line exactly, the call list ends with `codeo-container.sh issue 5 feat/5-x`, stdout is `container: codeo-alice-5`, `branch: feat/5-x`, `host: local`. `t_go_with_the_current_directory_as_the_home`: no `CODEO_HOME_CLONE`, no container, the current directory a home checkout; `go 5` runs the steps there (the `exec home` call list is empty, the stub calls ran in the checkout). `t_go_uses_the_claude_in_the_home_not_the_host`: the host `PATH` has no `claude`, the home's exec environment has one; `go 5` exits 0 and the `claude` call is made through `exec home`. Run the suite; expected: the first fails with exit 1 and `home-launch.sh exited 127`.
- [ ] **Step 2: implement** the 127 branch in `go_start_container`, beside exit 3.
- [ ] **Step 3: proof.** `bash scripts/containers.sh --force && bash tests/run.sh codeo-command` exits 0.

## Task 3: what `go` needs on the host (F2, F12)

**Files:** Modify `lib/issue-start.md`, `docs/first-workflow.md`, `docs/home-checkout.md`, `docs/quickstart.md`, `.devcontainer/README.md` (edited in place; it has no template copy); Test `tests/issue-start.test.sh`, `tests/readme.test.sh`, `tests/quickstart.test.sh`.

- [ ] **Step 1: tests first.** In `tests/issue-start.test.sh` replace the needle `needs only the codeo command and Docker` with `needs no host clone and no host`, and assert the path-3 line links `https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites`. In `tests/readme.test.sh` and `tests/quickstart.test.sh` assert that none of the touched pages contains `needs only the` and that each says `no host clone` and `no host` `claude`. In `tests/readme.test.sh` assert the README's `container:` example reads `codeo-<owner>-<N>`. Run the three suites; expected: failures naming each page.
- [ ] **Step 2: pages.** `lib/issue-start.md` path 3 becomes: `**One command from the host.** Run codeo go <N>. It needs no host clone and no host claude (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.` `docs/first-workflow.md` (the `/codeo:init` Run bullet) says the same in its own words; the README sentence at the `go` section, the quick start's one-command paragraph and `docs/home-checkout.md`'s opening sentence use "no host clone and no host `claude`" with a link to the quick start's prerequisites (relative links in the docs, the absolute one only in `lib/issue-start.md`). The README's `container:` example and its Mermaid diagram read `codeo-<owner>-<N>`.
- [ ] **Step 3: proof.** `bash tests/run.sh issue-start && bash tests/run.sh readme && bash tests/run.sh quickstart && bash tests/run.sh links` exits 0.

## Task 4: the home order, the fallback, `host:` and the `jq` line in the pages (F3, F5, F8, F1)

**Files:** Modify `docs/setting-up.md`, `docs/troubleshooting.md`, `docs/quickstart.md`, `.devcontainer/README.md`; Test `tests/readme.test.sh`.

- [ ] **Step 1: tests first.** `tests/readme.test.sh`: `docs/setting-up.md` has no sentence putting the container before `CODEO_HOME_CLONE` (assert the new sentence, which starts `Both use `CODEO_HOME_CLONE` when it is set`); the README `go` section and `docs/quickstart.md` say `host:` is the pool host's name, the service's address, or `local` (assert the three words `service`, `pool host` and `local` appear in the sentence); the README fallback sentence says `a pool host did not answer` and names `codeo serve remove`; `docs/troubleshooting.md` has an entry whose symptom is that line and whose fix names `codeo serve remove <name>`, and its `jq` parenthetical says it holds only for a clone home. Run `bash tests/run.sh readme`; expected: the five assertions fail.
- [ ] **Step 2: pages.** `docs/setting-up.md` (the `codeo go`/`done` paragraph): "Both use `CODEO_HOME_CLONE` when it is set, else the home container, else the current directory when its role is `home`." `docs/troubleshooting.md`: fix the `jq` parenthetical (F5: it holds only when the home is a clone: with a home container `codeo-root.sh` runs in the container and `jq is not installed` is the first line), and add an entry to *During a workflow* for the new `go` container line (symptom, cause: a pool host did not answer and a second container here could duplicate the one on it, fix: wait or `codeo serve remove <name>`, then `codeo issue <N> <branch>`); bump the section's `(<n> entries)` count to match, as `tests/review-docs.test.sh` counts it. README and quick start: the fallback sentence ("With no service it exits 3 and `go` runs `codeo issue <N> <branch>` on this machine") gains "unless a pool host did not answer: `codeo issue` then refuses, and `go` names the host and `codeo serve remove <name>`", and `host:` gets the three-way meaning.
- [ ] **Step 3: proof.** `bash tests/run.sh readme && bash tests/run.sh review-docs && bash tests/run.sh quickstart && bash tests/run.sh links` exits 0.

## Task 5: help and man text (F9, F8, F1)

**Files:** Modify `templates/containers/.devcontainer/codeo` (the `go`, `done` and `issue` help), `templates/containers/.devcontainer/codeo.1`; Test `tests/codeo-help.test.sh`.

- [ ] **Step 1: tests first.** Extend `case_single_home_wording`: `done` help names the current-directory fallback ("the current directory when it is a home checkout and there is no home container"); `go` help says that the leases and the container start also run in the home, that `host:` is the pool host's name, the service's address or `local`, and that a pool host that did not answer stops the local fallback and `codeo serve remove` drops it; `issue` help says it refuses when a pool host holds the container *or does not answer*. Mirror each in the man page assertions. Run `bash tests/run.sh codeo-help`; expected: the new assertions fail.
- [ ] **Step 2: implement** the help text and the man text.
- [ ] **Step 3: proof.** `bash scripts/containers.sh --force && bash tests/run.sh codeo-help` exits 0.

## Task 6: changelog, stamp and the suite

**Files:** Modify `changelog.d/405.md`; regenerate `templates/containers.manifest` and the embedded man page.

- [ ] **Step 1:** `changelog.d/405.md` says `go` names a pool host that did not answer and the `codeo serve remove` command, and that a home without `home-launch.sh` starts locally. Edit the help and man text of Task 5 first, then run `bash scripts/containers.sh --force`, `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`.
- [ ] **Step 2: proof.** `bash tests/run.sh`, `bash scripts/containers.sh --check`, `bash tools/man-embed.sh --check` and `bash tools/shellcheck.sh` all exit 0 (stage by name, never `git add -A`).

## Acceptance → tasks

| qc finding | Task |
|---|---|
| F1 the fallback fails when a pool host is down | 1, 3 (wording), 4, 5, 6 |
| F2 "needs only the codeo command and Docker" | 3 |
| F3 home order in `docs/setting-up.md` | 4 |
| F5 `jq` parenthetical | 4 |
| F6 a home without `home-launch.sh` | 2 |
| F8 `host:` meaning | 4, 5 |
| F9 help and man gaps | 5 |
| F10 (part) `go` in the current directory; host without `claude` | 2 |
| F12 README container name | 3 |

## Not in this plan

- F4, F7 and F11 (Q14).
- `.codeo/overlays/cleanup.md` still prints `codeo rm {N}`.
- `codeo list` pool-aware (#383), `codeo open` (#379), `agy` and `claude` sign-in persistence (#358).
