# Issue #199 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/199 |
| Branch | `feat/199-give-containers-sandboxes-volumes-owner` |
| Updated | 2026-12-04 |

## Where this stands

Done: round 1 — build and the whole suite pass, the criteria and the documentation are checked and the independent review is in. Verdict: back to `/codeo:implement` for F1, F2, F3 and F7. Next: `/codeo:implement`, then `/codeo:qc` again.

## Questions

### Q1 — New overlap with #267 since the plan step

**Why it matters:** `overlap.sh 199` reports pairs with #267 (`feat/267-host-service-that-starts-issue`, assignee kbajpai, step: plan (working)) that no dossier names yet. #267's branch now also changes these files that this branch's footprint covers:

```
267	templates/containers/.codeo/overlays/cleanup.md
267	templates/containers/.devcontainer/Dockerfile
267	templates/containers/.devcontainer/codeo
267	templates/containers/.devcontainer/codeo-container.sh
267	templates/containers/.devcontainer/codeo-serve.sh
267	templates/containers/.devcontainer/codeo.1
267	templates/containers/.sbx/codeo-sandbox.sh
267	tests/cmd-mode.test.sh
267	tests/containers.test.sh
267	tests/host-launch.test.sh
```

Plan Q7 already settled *proceed and coordinate* with #267 for `templates/containers/**`, `tests/codeo-command.test.sh` and the rendered copies. Of these files, this branch changes `codeo`, `codeo-container.sh`, `codeo.1`, `codeo-sandbox.sh`, `cleanup.md` and the three tests. It does not change `Dockerfile` or `codeo-serve.sh`, which only fall under its `templates/containers/.devcontainer/**` glob.

**Options:**
- (a) proceed and coordinate: the same as Q7. Whoever merges second merges the base branch, resolves the conflicts in the launcher, the CLI and the three tests, and re-runs `bash scripts/containers.sh --stamp`.
- (b) sequence after #267
- (c) re-scope

**Recommendation:** (a). #267 is still at the plan step, this branch is built, and Q7 already chose to proceed for the same workflow.

**Answer:**
Proceed and coordinate (a). ("Proceed & Coordinate", 2026-12-04)

## Notes

- `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths). No shared environment, no invariants file, no wiki module, and no overlay rules (`invariants-extra` and `wiki-rules` exit 3).
- `overlap.sh --outside 199` prints `tests/cleanup-skill.test.sh`, `tests/containers.test.sh` and `tests/host-launch.test.sh`: files outside the plan's footprint. This is a first-round plan, so the gap is not blocking by rule. It will be classified in the round.

## Outcome

### Round 1 — 2026-12-04

Graded base: 160e4b74cf4e15eaf83a171f21091b5f7e2b9b9f

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). No `Behind:` line. Q1 (overlap with #267) answered *proceed and coordinate*; `overlap.sh 199` then printed nothing new.

`scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the dossiers, `changelog.d/199.md`, `templates/containers.manifest` and the five template files). Only one suite is configured.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the `shell` suite's `test`, whole): `all cases passed`, exit 0, 0 lines mentioning a failure.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| Two users and two repos on one host get distinct names and volumes. | `tests/owner.test.sh` (`two_users_two_names`, credential volume names, sanitising, `another_repos_container_is_refused`); `container_name` in `codeo-container.sh` | met for two users and for two repos with different codenames. Two repos whose names give the same codename get the same names; the repo label refuses reuse, but a second repo cannot have its own issue N container (F4, non-blocking). |
| `rm` of another user's container is refused without restarting it. | `tests/codeo-command.test.sh` (`rm_refuses_another_owners_container`, `rm_refuses_even_with_force`, unreadable-label cases: no start, restart, stop, exec, rm); `owner_gate` runs before `workspace_mount` in `cmd_rm` | met for containers carrying a label. An unlabelled `codeo-<N>` (made before owners, or through VS Code) is treated as the caller's own (F5, non-blocking: documented, the plan's decision). |
| A leftover volume of a different owner or repo is not reused. | `tests/owner.test.sh` (`foreign_volume_is_not_reused`, `other_repo_volume_is_not_reused`, `other_branch_volume_is_not_reused`); `codeo rm --force` volume gate tests | not met as written: `check_volume` in `codeo-container.sh` (~line 423) reads a failed `docker volume inspect` as "no such volume" and falls through to `docker volume create`, which succeeds on an existing volume, so a daemon error skips the check (F1, blocking). The labelled-mismatch cases are met. |
| The fallback removal in cleanup checks for unpushed work. | `tests/close-removal.test.sh` (`fallback_checks_unpushed_work`); `cleanup.md` `fallback:` | not met as written: the check cannot pass for a squash-merged issue, which is the only kind `/codeo:cleanup` lists, because it never fetches the pull-request heads that `codeo rm` fetches (F3, blocking). The check exists and the test passes. |
| Tests cover each case. | `tests/owner.test.sh` (new), `tests/codeo-command.test.sh`, `tests/sandbox.test.sh`, `tests/close-removal.test.sh` | met for the cases above; the full suite passes. The three blocking findings below are not covered by a test: that is part of each. |

**Documentation check.** The changed pages (`.devcontainer/README.md`, `.sbx/README.md`, `docs/troubleshooting.md`, `.devcontainer/codeo.1`) are in the present tense, name no issue number and use no "now" or "no longer" for this change; the plan's diagrams are in the README. The pages that are untrue: `.sbx/README.md` line 70 says the sandbox warns when "a container `codeo-<N>` exists here", which stops being true once F2 stands (F2); the README sentence that owners whose names make the same slug are "told apart by the raw label, and the second is refused" is true of the container and `/workspaces` volume, not of the `gh` and `git` credential volumes (F6); and "Containers made before owners" does not say that a legacy container re-created with `--rebuild` moves to `codeo-gh-<owner>` and `codeo-git-<owner>`, so its `gh` login and git identity must be set up again (F13).

**Independent review** (opus, `QC review:`, given the criteria and the diff only). Its assessment: *With fixes* — the core gate is sound and tested; templates and rendered copies agree; `bash tests/run.sh owner` passes. I checked findings 1, 2, 3 and 6 against the code; they hold.

**Findings**

- **F1 — blocking — `/codeo:implement`'s.** `check_volume` fails open on a docker error (`templates/containers/.devcontainer/codeo-container.sh` ~423), and so does `container_state` (~163: any failed `docker inspect` is "missing", which skips `owner_gate`). The CLI's `volume_gate` already does it right (a `docker volume ls` that succeeds and lacks the name is "missing"; any other failure dies). The same hole in `volume_labels` was fixed in Task 2; this one was left. Fix both to fail closed, with a test where `docker volume inspect` and `docker inspect` fail.
- **F2 — blocking — `/codeo:implement`'s.** The sandbox's duplicate-container warning never fires for a container made by this change: `track_confirm` (`templates/containers/.sbx/codeo-sandbox.sh:54-57`) matches only `@CODENAME@-$1`, and containers are now `@CODENAME@-<owner>-<N>`. Match both names (the same `owner_raw` and `owner_slug` rule as the launcher), update `.sbx/README.md` line 70, add a test.
- **F3 — blocking — `/codeo:implement`'s.** The cleanup fallback (`templates/containers/.codeo/overlays/cleanup.md:12` and the rendered `.codeo/overlays/cleanup.md`) runs `fetch --prune origin` but not the pull-request-heads fetch that `codeo rm` runs (`fetch origin '+refs/pull/*/head:refs/remotes/origin/pr/*'`), so for a squash-merged branch `rev-list --branches --not --remotes=origin` always prints commits and the check can never pass. It also omits the detached-HEAD rule that `codeo rm` applies (`branch -r --contains HEAD`) and does not say to stop a container it started when it refuses. The plan said the fallback "runs the three reads `codeo rm` makes", so the code follows the plan's words; the fix is the same file and needs no new plan. Extend `tests/close-removal.test.sh` to require the pull-heads fetch.
- **F4 — non-blocking — `/codeo:plan`'s.** Two repositories whose names give the same codename (`alice/api`, `bob-org/api`, or a fork used through `CODEO_REPO_URL`) get the same container, volume, image and credential volume names; the repo label stops reuse but the second repository cannot have its own container number. The plan chose names `<codename>-<owner>-<N>` and did not add the repository. Document the limit or file a follow-up.
- **F5 — non-blocking — `/codeo:plan`'s.** A container opened through VS Code (no label, bare name, shared credential volumes) is "the caller's own" to anyone's `codeo rm` or `shell`, so on a shared daemon one engineer can remove another's VS Code container. Documented in the README; the plan accepted it. Route to `/codeo:triage`.
- **F6 — non-blocking — `/codeo:implement`'s.** The `gh` and `git` credential volumes have no label and no check, so owners whose slugs collide (`Alice` and `alice`) share a GitHub login, while the README says the second is refused. Either label and gate them, or limit the README sentence to the container and the `/workspaces` volume.
- **F7 — blocking — `/codeo:implement`'s.** The sandbox's `repo_matches` compares the clone's origin only with `@REPO_SLUG@` (`templates/containers/.sbx/codeo-sandbox.sh:369`), but the same script clones from `CODEO_REPO_URL` when it is set (line 238). With `CODEO_REPO_URL` set, every `issue <N>` creates the sandbox, runs the start script, then exits 1 with "does not hold <slug>". The review rated this Important; it is blocking because a fork or a non-default URL, both supported by this script, can no longer open a sandbox. Fix: derive the expected slug from `CODEO_REPO_URL` with the same normalisation, and add a test.
- **F8 — non-blocking — `/codeo:implement`'s.** The sandbox's `check_name` runs after `run_start`, so a sandbox with a wrong origin has already run its start script when it is refused. (Known: the lock the start script takes is what `check_name` reads for the lock, but the origin could be checked first.)
- **F9 — non-blocking — `/codeo:implement`'s.** `repo_id` strips only `https://github.com/` and `git@github.com:`, so a `CODEO_REPO_URL` with credentials (`https://user:token@github.com/o/n.git`) lands in the `codeo.repo` label and in "belongs to repo" messages; the sandbox's normalisation strips credentials. (Also `printf '%s` followed by a line break instead of `\n` in the CLI's `repo_id`.)
- **F10 — non-blocking — `/codeo:implement`'s.** With no container listed, `codeo rm <N> --force` always names the owner form, so a leftover legacy `codeo-<N>` volume and image can no longer be removed that way; and the image removal is not gated on the owner.
- **F11 — non-blocking — `/codeo:implement`'s.** `codeo list` can print two rows for one issue (`codeo-N` and `codeo-<you>-N`) and applies no repo filter.
- **F12 — non-blocking — `/codeo:implement`'s.** The cleanup fallback says `<you>` where the name carries the lowercase slug of the login or `CODEO_OWNER`, and checks only `codeo.owner`, not `codeo.repo`. (Fix together with F3.)
- **F13 — non-blocking — `/codeo:implement`'s.** The README does not say a legacy container re-created with `--rebuild` loses its shared `gh` login and git identity (it moves to the per-owner volumes).
- **F14 — non-blocking — `/codeo:implement`'s.** `volume_labels` joins three labels with `$'\001'`; the reviewer could not test bash 3.2 and flags older bash pattern-expansion bugs around that byte. Unverified here as well; a printable separator would avoid the question.
- **F15 — non-blocking — `/codeo:plan`'s.** The `rm` restart race for the caller's own container (C12's other half) is narrowed, not closed; the README says so. Record it as a deviation, or close it.
- **F16 — non-blocking.** `overlap.sh --outside 199` prints `tests/cleanup-skill.test.sh`, `tests/containers.test.sh` and `tests/host-launch.test.sh`: files outside the plan's footprint. First-round plan, so not blocking by rule; the edits only follow the new wording and behaviour. `/codeo:implement` recorded the gap, and `tests/cleanup-skill.test.sh` falls under the exclusive resource `skill:cleanup`, which no other workflow held.

Items the plan itself deferred to the final review (the sandbox explicit-port origin, `host_kinds` counting a legacy container, `cmd_go`'s missing retry hint, and the rest in `implement.md`'s Notes) are not raised again.

**Routing.** Four blocking findings, all `/codeo:implement`'s and all inside the plan's footprint: F1 (fail-open reads), F2 (stale duplicate-container check), F3 (the cleanup fallback can never pass), F7 (the sandbox origin ignores `CODEO_REPO_URL`). F4, F5 and F15 are the plan's decisions; they are recorded, not sent back, and `/codeo:triage` can collect them.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-04 — Q1 raised (overlap with #267) · cost: codeo 1.0.14 · 1m · opus-5-5 174k in + 790k cached / 4k out
- 2026-12-04 — round 1: back to /codeo:implement (4 blocking: F1, F2, F3, F7) · suite passed, independent review in · cost: 9m · opus-5-5 129k in + 2.5M cached / 23k out · sonnet-5-5 204k in + 4.2M cached / 13k out
