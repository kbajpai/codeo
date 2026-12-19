# Issue #489 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/489 |
| Branch | `feat/489-support-reversible-per-user-switch` |
| Updated | 2026-12-19 |

## Where this stands

Round 1 graded at `38e6557`: clear. No blocking finding. Nine non-blocking findings are recorded and routed below. Next is `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-19 — will be filed as its own issue, from the home checkout with `/codeo:issue` (the role check refuses it in this container): `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails here (wants exit 15, gets 127) on the base `7751f36` as well as on this branch, so `bash tests/run.sh` exits 1 in this container whatever the change.
- 2026-12-19 — will be filed as its own issue, from the home checkout with `/codeo:issue`: hardening of the per-user file: a relative `XDG_CONFIG_HOME` is used as given instead of ignored, `config set` replaces a symlinked `gate.json` with a regular file, a hand-edited bad user value is reported without naming the user file, and a running `codeo gate watch` keeps its mode until restarted.

## Outcome

### Round 1 — 2026-12-19

Graded base: 03884071aa6407e1eec1001e3cdcd2ad646c3c7a

**Commands run in this pass**

- `bash scripts/sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0). No `also changed on main:` lines, no `Behind:` line.
- `overlap.sh 489` → no output, exit 0.
- `scope.sh origin/main HEAD` → `suite.shell=true` (exit 0), "needed for unclassified paths": `CONTRIBUTING.md`, `changelog.d/489.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1` and the three dossier files. No `deploy=` line: no environment is configured.
- Build: the `shell` suite's `build` is `true` → exit 0.
- Suite: `bash tests/run.sh` (the `shell` suite, run whole because the diff changes `scripts/gate.sh`, `scripts/doctor.sh` and the tests a criterion rests on) → exit 1. Output:

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: review.test.sh
```

  Every other test file passed. That one case fails the same way on `7751f36`, the commit before any work on #489 (run in a detached worktree during implement), so it is not caused by this change; see F1.
- Independent review: opus reviewer (below). It ran `bash tests/gate-user.test.sh` and `bash tests/doctor-3.test.sh` in a detached worktree at `38e6557`; both printed `all cases passed`.

**Criteria**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Switch to local and back without touching `.github/workflows/` or committed shared config | met | `config set\|unset` writes only `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json` (`lib/gate-user.sh`); `t_switching_back_restores_the_repository_default`, and the `.codeo` diff and `git status` checks in `t_two_users_coexist_on_one_repository`; the diff touches no `.github/` file |
| 2 | Two users at once in different modes, no conflicts | met | `t_two_users_coexist_on_one_repository` (alice local, bob github and refused); doctor cases `doctor_gate_user_local_over_a_github_repository`, `doctor_gate_user_github_over_a_local_repository` |
| 3 | `settings`, `status`, `run\|next\|watch` and doctor reflect the user's mode and macOS settings | met | `gate_settings`/`gate_layer` in `scripts/gate.sh`; doctor reads `gate.sh config get mode` and `gate.sh settings`; `t_user_layer_beats_the_repository_per_key`, `t_status_shows_the_source_beside_each_value`, `t_a_user_local_checkout_can_merge_where_the_repository_says_github`, `doctor_gate_row_takes_macmode_and_host_from_the_user_layer` |
| 4 | Repo-level `gate.*` stays backward compatible as defaults | met | `t_no_user_file_changes_nothing`, `doctor_gate_without_a_user_file_changes_nothing`; `settings` without a flag prints its five lines as before |
| 5 | Docs cover switching, switching back and concurrent use | met | `docs/gate.md` "Switching modes, per user" with "Several people on one repository" (flowchart and sequence diagram), `docs/configuration.md`, `docs/troubleshooting.md` |
| 6 | Automated tests cover switching, switching back, coexistence, backward compatibility | met | `tests/gate-user.test.sh` (25 cases), `tests/doctor-3.test.sh` (5 new), `tests/codeo-help.test.sh` (1 new); some assertions are weak (F5) |

**Documentation check.** The pages the diff changes (`docs/gate.md`, `docs/configuration.md`, `docs/troubleshooting.md`, `docs/skills.md`, `docs/release-checklist.md`, `docs/setting-up.md`, `CONTRIBUTING.md`, `.devcontainer/README.md`, the `codeo gate` help and man page) describe the system, not the issue: a scan of the added lines for `now`, `no longer`, `used to`, `previously` and issue numbers found none. Two Mermaid diagrams were read and are valid; they could not be rendered here (no renderer, no overlay rules), which is said, not assumed. Inaccuracies found are F3, F4, F6 and F7.

**Footprint.** `overlap.sh --outside 489` prints `docs/setting-up.md`: changed by task 5, absent from the plan's footprint. This is a first-round plan, so not blocking by rule (F8).

#### Review

Reviewer: opus, no issues Critical or Important. Verdict: "With fixes. None of the fixes block the merge."

**Findings** (all non-blocking; "whose" is the routing owner)

- F1 — non-blocking, owned by neither skill (pre-existing, out of scope): `review.test.sh` fails in this container (exit 127 from the `rm` shim) on the base as well; the whole suite therefore exits 1 here. Promised under `## Notes`. Root cause: the case puts an `rm` shim first on `PATH`, and 127 means a command was not found; independent of this diff. A run where `review.test.sh` passes is needed before relying on the suite's exit code for merge.
- F2 — non-blocking, `/codeo:implement`'s: `lib/gate-user.sh` `gate_user_file` uses a relative `XDG_CONFIG_HOME` as given (the XDG spec says to ignore it). `XDG_CONFIG_HOME=rel gate.sh config set mode local` created `./rel/codeo/gate.json` inside the checkout. Same for `config set` replacing a symlinked `gate.json` with a regular file, and for the docs' "0700 directory", which holds only when `codeo/` was newly created. Promised under `## Notes`.
- F3 — non-blocking, `/codeo:implement`'s: `docs/gate.md` line 51 and `docs/configuration.md` line 102 say that with an effective `local` mode the doctor reads no rulesets, so nothing server-side protects the base branch. With one person local over a repository whose default is `github`, the rulesets still exist; the gate section on several people says the same elsewhere.
- F4 — non-blocking, `/codeo:implement`'s: `CONTRIBUTING.md` says a non-gatekeeper checkout can run `codeo gate config set mode github` to stop `fail gate`, then says every macOS host checkout gets `fail gate`; the second no longer holds for one that switched.
- F5 — non-blocking, `/codeo:implement`'s: weak assertions: in `t_two_users_coexist_on_one_repository`, `alice run 7 --dry-run` never refuses on mode and its `rc` is not checked; `doctor_gate_row_takes_macmode_and_host_from_the_user_layer` puts only `macMode` in the user layer, though its name says host too. (Earlier parked minors: `null`/`false`/empty root reported as invalid JSON, GNU-only `stat -c %a`, no test for `config unset colour`, no doctor test for a user `"mode":"bogus"`, `2>&1` merging stderr into `config get mode`'s value.)
- F6 — non-blocking, `/codeo:implement`'s: an invalid hand-edited user value (`"mode":"bogus"`) is reported as `gate.mode must be "github" or "local", not "bogus"` without naming the user file, so the person looks in `.codeo/config.json`. `config set` validates, so only a hand edit reaches it.
- F7 — non-blocking, `/codeo:implement`'s: `docs/troubleshooting.md` line 436 gives `invalid JSON` as the message for both bad JSON and the wrong shape (`expected an object`); the man page synopsis `next|status|settings [--sources]` reads as if `next --sources` were accepted.
- F8 — non-blocking, `/codeo:plan`'s: `docs/setting-up.md` is changed (its doctor-row paragraph contradicted `docs/gate.md`) but is in neither the plan's documentation list nor its footprint. Add it to the `files:` line of the footprint in `.codeo/489/plan.md`; this round does not edit it. A later round makes this blocking.
- F9 — non-blocking, `/codeo:implement`'s: a running `codeo gate watch` reads its settings once, so after `config unset mode` it keeps merging in local mode until restarted; `docs/gate.md` presents `config unset mode` as the way back and does not mention restarting `watch`. A `.codeo/config.json` edit behaved the same.

No issue was filed by this pass: the project's role check refuses `/codeo:issue` in this container, so the two follow-ups are the promise lines under `## Notes`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-19 — graded round 1: clear, 9 non-blocking findings, whole suite exit 1 on the pre-existing `review.test.sh` case · cost: codeo 1.4.0 · 11m · opus-5-5 297k in + 4M cached / 22k out · sonnet-5-5 197k in + 666k cached / 5k out · time: model 10m28s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m32s · on linux-x86_64
