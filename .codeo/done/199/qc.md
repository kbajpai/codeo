# Issue #199 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/199 |
| Branch | `feat/199-give-containers-sandboxes-volumes-owner` |
| Updated | 2026-12-04 |

## Where this stands

Done: round 3 — the build and the whole suite pass, all five acceptance criteria are met, the documentation is checked and the independent review is in. Rounds 1 and 2's blocking findings are fixed. Verdict: clear. Next: `/codeo:close`.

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

### Round 2 — 2026-12-04

Graded base: 160e4b74cf4e15eaf83a171f21091b5f7e2b9b9f

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). No `Behind:` line. `overlap.sh 199` printed nothing; Q1 stands answered. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths). `overlap.sh --outside 199` prints `tests/cleanup-skill.test.sh`, `tests/containers.test.sh` and `tests/host-launch.test.sh`; plan.md has no `### Round 2`, so the gap is not blocking by rule (round 1's F16, unchanged).

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the `shell` suite's `test`, whole), exit 1:

```
=== FAIL: script-help.test.sh
FAIL case_every_variable_is_documented: .sbx/codeo-sandbox.sh: CODEO_OWNER is read but not in ENVIRONMENT
failed: script-help.test.sh
```

Re-run alone with `bash tests/run.sh script-help`: the same failure. Every other test file passed.

Root cause (Phase 1 only): `tests/script-help.test.sh` requires each environment variable a script reads to appear in that script's `ENVIRONMENT` help section. Round 2 copied `owner_raw` into `templates/containers/.sbx/codeo-sandbox.sh` (lines 48-52, for `track_confirm`), which reads `CODEO_OWNER`, and the script's `--help` ENVIRONMENT section (around line 120) does not list it. The round-2 task review did not run `script-help`, so nothing caught it before this pass.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| Two users and two repos on one host get distinct names and volumes. | `tests/owner.test.sh` (`two_users_two_names`, credential volume names, sanitising, `another_repos_container_is_refused`); `container_name` in `codeo-container.sh` | met for two users and for two repos with different codenames; two repositories with the same codename are refused rather than given distinct names, a limit the README states (F4 of round 1, non-blocking, the plan's). |
| `rm` of another user's container is refused without restarting it. | `tests/codeo-command.test.sh` (`rm_refuses_another_owners_container`, `rm_refuses_even_with_force`, unreadable-label cases: no start, restart, stop, exec, rm); `owner_gate` before `workspace_mount` in `cmd_rm` | met for a labelled container. An unlabelled `codeo-<N>` or `codeo-home`, such as one opened through VS Code, is treated as the caller's own (F17, non-blocking, the plan's decision, documented). |
| A leftover volume of a different owner or repo is not reused. | `tests/owner.test.sh` (`foreign_volume_is_not_reused`, `other_repo_volume_is_not_reused`, `other_branch_volume_is_not_reused`, `unreadable_volume_is_refused`, `unreadable_container_is_refused`) | met: round 1's fail-open read is fixed (`check_volume` and `container_state` die unless a succeeding listing lacks the name). |
| The fallback removal in cleanup checks for unpushed work. | `tests/close-removal.test.sh` (`fallback_checks_unpushed_work`: pull-heads fetch before `rev-list`, detached-HEAD rule, `docker stop`, `codeo.repo` read); `cleanup.md:12` | met in substance; its stderr rule can be read so that every `git fetch` stops it (F20, blocking). |
| Tests cover each case. | `tests/owner.test.sh`, `tests/codeo-command.test.sh`, `tests/sandbox.test.sh`, `tests/close-removal.test.sh` | not met as it stands: the whole suite fails on `script-help` (F18, blocking). |

**Documentation check.** The changed pages carry no issue numbers and no "now" or "no longer" about this change. They still describe the old behaviour in places, listed as F19 (blocking). F6 and F13 of round 1 (the credential-volume sentence and the legacy `--rebuild` login note) are in place.

**Independent review** (opus, `QC review:`, given the criteria and the diff only). Its assessment: *With fixes*; no Critical. It confirms that the round 1 blocking findings are fixed (fail-closed reads, the cleanup fallback passes for a squash-merged issue, the sandbox origin follows `CODEO_REPO_URL` and prints no credentials), that templates and rendered copies agree, and that the manifest bumps match.

**Findings**

- **F18 — blocking — `/codeo:implement`'s.** `bash tests/run.sh` fails: `script-help.test.sh` `case_every_variable_is_documented`, `.sbx/codeo-sandbox.sh: CODEO_OWNER is read but not in ENVIRONMENT`. The sandbox script's `--help` ENVIRONMENT section must list `CODEO_OWNER` (`templates/containers/.sbx/codeo-sandbox.sh`, the ENVIRONMENT block near line 120, and the man page or README row if the script documents it there). Restamp, re-render, and run `script-help` and every other suite the change touches.
- **F19 — blocking — `/codeo:implement`'s.** Help and page text still names the old container or quotes a message the code does not print. In `templates/containers/.devcontainer/codeo`: the `codeo issue --help` line `Start a dev container (@CODENAME@-<N>)` (~244); the `codeo go --help` line `container: @CODENAME@-<N>` (~441, and the comment at ~2207), which now prints the resolved owner name; the `codeo rm --help` EXIT STATUS `1 a refusal: unsaved work, or nothing found` (~408), which omits the ownership refusal. In `.devcontainer/README.md`: ~103, "`shell`, `open` and `rm` look at the host instead: a Docker container `codeo-<N>`" (the container is `codeo-<owner>-<N>` or the legacy name); ~94, "a key the `codeo-git` volume lacks" (on the command-line route that is `codeo-git-<owner>`). In `.sbx/README.md`: ~77, the kind found from "a container of that name" (`codeo-<N>`); ~104, which quotes the refusal as `does not hold <owner>/<name>` where the code (`codeo-sandbox.sh:431`) prints the normalised `github.com/<owner>/<name>`, and which omits that `CODEO_REPO_URL` replaces the project's repository. If the man page text changes, run `bash tools/man-embed.sh` before the stamp.
- **F20 — blocking — `/codeo:implement`'s.** The cleanup fallback says to stop on "a non-zero exit or an error on stderr" (`templates/containers/.codeo/overlays/cleanup.md:12`), but `git fetch` always writes its ref-update lines (`From ...`, `* [new ref]`, `- [deleted]`) to stderr, so a literal reader stops on every run — the failure class round 1's F3 fixed. Say "a non-zero exit" only, or that fetch's progress lines on stderr are normal. Also say that a leading or trailing `-` of the slug is dropped and that only ASCII `a-z0-9` count as letters or digits, and that the check does not vouch for `docker volume rm NAME` unless `/workspaces` is the volume `NAME` (as `codeo rm` checks). Extend `tests/close-removal.test.sh` for the stderr wording.
- **F17 — non-blocking — `/codeo:plan`'s.** A container opened through VS Code (no label, bare name `codeo-home` or `codeo-<N>`, shared credential volumes) is adopted by anyone's `codeo home`, `shell` or `rm` on a shared daemon; one engineer's `codeo rm N` can restart another's VS Code container. This is round 1's F5, documented in the README and accepted by the plan. The review rates it Important and suggests a cheap fix (a `--label=codeo.owner=${localEnv:USER}` entry in `runArgs`, or refusing to adopt a running legacy container). Recorded for `/codeo:triage`; the engineer decides whether it is a follow-up issue.
- **F21 — non-blocking — `/codeo:implement`'s.** Credentials in `CODEO_REPO_URL` (`https://user:TOKEN@github.com/o/n.git`) reach the `codeo.repo` label of the container and volume and the refusal messages, because `repo_id` (`codeo-container.sh:202-211`, `codeo:947-955`) strips only `https://github.com/` and `git@github.com:`; the sandbox's `repo_norm` already strips credentials. `repo_id` also normalises only those two URL forms, so `ssh://git@github.com/...` or `https://www.github.com/...` gives a label that a differently spelled run refuses. This is round 1's F9. Reusing `repo_norm`'s rule in both copies fixes both; the stray line break inside `printf '%s` at `codeo:952-953` goes with it.
- **F22 — non-blocking — `/codeo:implement`'s.** `codeo list` (`codeo:1307`) also lists a legacy-named `codeo-N` that carries another owner's label (a legacy `--rebuild` re-creates exactly that), so the README sentence that `list` shows no other owner's containers is not always true, and it runs `docker exec ... git branch` in it. Skip a legacy row whose `codeo.owner` is set and is not the caller's.
- **F23 — non-blocking — `/codeo:implement`'s.** `owner_slug` uses `tr` with locale-dependent classes; under a UTF-8 macOS locale BSD `tr` keeps non-ASCII lowercase letters, which Docker refuses in a name, where GNU `tr` turns them into `-`. Prefix both `tr` calls with `LC_ALL=C`.
- **F24 — non-blocking — `/codeo:implement`'s.** The sandbox's origin check runs after the sandbox is created and its start script has run (`codeo-sandbox.sh:461-465`); a host clone `./codeo-N` of another repository is made into a sandbox first and refused afterwards. Compare `remote.origin.url` in `ensure_host_clone` before `sbx create`. (Round 1's F8.)
- **F25 — non-blocking — `/codeo:implement`'s.** `codeo rm --force` removes the volume `NAME` "anyway" (`codeo:1575-1583`, when `/workspaces` is another volume or the inspect failed) without `volume_gate`; reachable only for a same-slug volume that the caller's own container does not mount.
- **F26 — non-blocking.** `volume_labels` joins three labels with `$'\001'` in the launcher, which must run on bash 3.2; no test runs the launcher under a real bash 3.2 (the portability scan is static) and I could not run one here either. (Round 1's F14.) A printable separator would avoid the question.

The remaining items the review calls known limits (unlabelled pre-owner containers are the caller's, owners with the same slug share the credential volumes, sandboxes carry no owner, a fork with the same codename is refused, `CODEO_OWNER` is not authentication) are the README's stated design and are not findings.

Round 1 recap: F1 (blocking in round 1) — fixed by 3c81839; F2 (blocking in round 1) — fixed by 3c81839; F3 (blocking in round 1) — fixed by 3c81839; F7 (blocking in round 1) — fixed by 3c81839.

**Routing.** Three blocking findings, all `/codeo:implement`'s, all small: F18 (document `CODEO_OWNER` in the sandbox script's help so the suite passes), F19 (stale help and page text) and F20 (the cleanup fallback's stderr wording). F17 is the plan's and goes to `/codeo:triage`; F21-F26 are non-blocking and recorded.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-04

Graded base: 160e4b74cf4e15eaf83a171f21091b5f7e2b9b9f

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0). No `Behind:` line. `overlap.sh 199` printed nothing; Q1 stands answered. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths). `overlap.sh --outside 199` prints `tests/cleanup-skill.test.sh`, `tests/containers.test.sh` and `tests/host-launch.test.sh`; `plan.md` has no `### Round 2`, so the gap is not a blocking one by rule (F16 of round 1, unchanged: the edits follow the new wording and behaviour).

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the `shell` suite's `test`, whole): `all cases passed`, exit 0. Round 2's failure (`script-help.test.sh`) is gone.

**Acceptance criteria**

| Criterion | Settled by | Verdict |
|---|---|---|
| Two users and two repos on one host get distinct names and volumes. | `tests/owner.test.sh` (`two_users_two_names`, credential volume names, sanitising, `another_repos_container_is_refused`); `container_name` in `codeo-container.sh` and the CLI, equal by `helper_parity` | met for two users and for two repos with different codenames. Two repositories whose names give the same codename are refused, not given distinct names; the README states this (F4 of round 1, non-blocking, the plan's). |
| `rm` of another user's container is refused without restarting it. | `tests/codeo-command.test.sh` (`rm_refuses_another_owners_container`, `rm_refuses_even_with_force`, the unreadable-label cases: no start, restart, stop, exec, rm); `owner_gate` runs before `workspace_mount` in `cmd_rm` | met for a labelled container. An unlabelled `codeo-<N>` (made before owners, or opened through VS Code) is treated as the caller's own, as the README states (F17, non-blocking, the plan's). |
| A leftover volume of a different owner or repo is not reused. | `tests/owner.test.sh` (`foreign_volume_is_not_reused`, `other_repo_volume_is_not_reused`, `other_branch_volume_is_not_reused`, `unreadable_volume_is_refused`, `unreadable_container_is_refused`); `volume_gate` tests in `tests/codeo-command.test.sh` | met. |
| The fallback removal in cleanup checks for unpushed work. | `tests/close-removal.test.sh` (`fallback_checks_unpushed_work`: the pull-request-heads fetch before `rev-list`, the detached-HEAD rule, `docker stop`, the `codeo.repo` read, a non-zero-exit stop rule, the `/workspaces` volume rule); `cleanup.md:12` | met. A reader following the text literally can pass the check for a finished, squash-merged issue and stops on any failed command. |
| Tests cover each case. | `tests/owner.test.sh` (new), `tests/codeo-command.test.sh`, `tests/sandbox.test.sh`, `tests/close-removal.test.sh`, `tests/script-help.test.sh` | met: the whole suite passes. |

**Documentation check.** The changed pages and the help text carry no issue number and no "now" or "no longer" about this change. Round 2's stale help and page text is corrected. What is left is polish, listed below (F31, F32, F33).

**Independent review** (opus, `QC review:`, given the criteria and the diff only). Its assessment: *Ready to merge with fixes*; no Critical, every acceptance criterion met and tested, the gates fail closed, templates and rendered copies agree, nothing in the launcher needs bash 4.

Round 1 recap: F1 (blocking in round 1) — fixed by 3c81839; F2 (blocking in round 1) — fixed by 3c81839; F3 (blocking in round 1) — fixed by 3c81839; F7 (blocking in round 1) — fixed by 3c81839. Round 2 recap: F18 (blocking in round 2) — fixed by e931e82; F19 (blocking in round 2) — fixed by e931e82; F20 (blocking in round 2) — fixed by e931e82.

**Findings** (every one non-blocking; each is the same kind of thing the plan or an earlier round already named as a limit, or polish; none lets another owner's container or volume be started, restarted, stopped, removed or reused)

- **F22 — non-blocking — `/codeo:implement`'s (raised in round 2, now with a second symptom).** `codeo list` (`templates/containers/.devcontainer/codeo:1306-1312`) and `host_kinds` (~1145) count a legacy-named `codeo-<N>` even when it carries another owner's label (a legacy `--rebuild` by that owner creates exactly that). `list` then shows it and runs `docker exec ... git branch` in it (read-only), contradicting the README's "not another owner's containers", and a caller with a sandbox `codeo-5` gets "both a container (codeo-<you>-5) and a sandbox exist" from `shell`, `rm` and `open`, naming a container that does not exist. Count a legacy-named container only when its `codeo.owner` is empty or the caller's, the rule `resolve_name` already applies.
- **F23 — non-blocking — `/codeo:implement`'s (round 2, restated).** `owner_slug` runs `tr` in the caller's locale in the launcher, the CLI and the sandbox script; under a UTF-8 locale BSD `tr` on macOS keeps `ünal`, which Docker then rejects at `docker build -t` or `docker run`, while GNU `tr` gives `-`. The docs promise ASCII `a-z` and `0-9`. Run both `tr` calls under `LC_ALL=C` in all three copies; `helper_parity` keeps them equal. It fails loudly and touches nothing of another owner's.
- **F24 — non-blocking — `/codeo:implement`'s (round 1's F8, round 2's F24).** The sandbox's repository check runs after the sandbox is created and its start script has run (`templates/containers/.sbx/codeo-sandbox.sh:463-468`); an existing `./codeo-<N>` of another repository with the same codename gets a running sandbox and a lock before the refusal. Compare `remote.origin.url` with `repo_norm` in `ensure_host_clone` first.
- **F27 — non-blocking — `/codeo:plan`'s.** The image `codeo-dev:codeo-<owner>-<N>` carries no owner or repo label and is not checked when the container is missing (`codeo-container.sh:480`), so a leftover image of a fork with the same codename, or of a same-slug owner, is reused; the volume check catches most of these cases but not one whose volume was already removed. Label the image and rebuild on a mismatch, or state the limit.
- **F28 — non-blocking — `/codeo:implement`'s.** The refusal for another owner's volume (`codeo-container.sh:442`) ends "docker volume rm X once nothing in it is needed", which invites deleting someone else's data, and says "belongs to <you>" when only the branch differs. Recommend the removal only when owner and repo match; otherwise say to ask the owner.
- **F29 — non-blocking — `/codeo:implement`'s.** The cleanup fallback's "stop and remove nothing else if /workspaces is another volume" (`cleanup.md:12`) leaves a bind mount or no mount unsaid and is ambiguous ("nothing else"); `codeo rm` keeps the volume in those cases. Say "if /workspaces is anything but the volume NAME (another volume, a bind mount, or none), do not run docker volume rm NAME". The fallback refuses everything in that case, the safe direction.
- **F30 — non-blocking — `/codeo:implement`'s.** `codeo rm --force` with `/workspaces` mounted from another volume or an unreadable mount removes the volume `NAME` without `volume_gate` (`codeo:1580-1590`); two same-slug owners could race on `docker volume create` after `check_volume` (`codeo-container.sh:503-504`), which keeps the other volume's labels. Low impact.
- **F31 — non-blocking — `/codeo:implement`'s.** `CODEO_OWNER` help is partly untrue or missing: `codeo-container.sh:24` and `:103-104` say names carry it "lowercased" (they carry a slug, cut to 24 characters); `codeo-sandbox.sh:12` and its help say "who your containers and sandboxes belong to" (sandboxes carry no owner); the per-command help of `home`, `issue`, `shell`, `list`, `rm` and `go` in `codeo` omits it though each reads it; the `rm` help describes `CODEO_REPO_URL` only as what codeo clones and records removals against, though it also decides the repository gate.
- **F32 — non-blocking — `/codeo:implement`'s.** `list`'s description (`codeo:378`) and the man page (`codeo.1:61`) still say "one row per issue container" where it shows the caller's and pre-owner ones; the man page (`codeo.1:44`) says containers made before owners are "treated as the caller's own", though one labelled for another owner is not adopted.
- **F33 — non-blocking — `/codeo:implement`'s.** The docs never say that every newly created container starts with empty `codeo-gh-<owner>` and `codeo-git-<owner>` volumes, so the `gh` login and git identity are set up again; the README says it only for a legacy container rebuilt. One line in `changelog.d/199.md` and the README.
- **F34 — non-blocking — `/codeo:implement`'s.** `codeo go` can exit 1 after the container was started, when `find_container` dies on a failed legacy label read (`codeo:2316`); the stray line break inside `printf '%s` in the CLI's `repo_id` (`codeo:~950`).
- **F17, F21, F25, F26 — non-blocking, carried from round 2 (F17 the plan's, the rest `/codeo:implement`'s).** A container opened through VS Code is adopted by anyone on a shared daemon (documented, accepted by the plan; the engineer decides whether to file a fix such as a `codeo.owner` label in `runArgs`); credentials in `CODEO_REPO_URL` reach labels and messages through `repo_id`; `codeo rm --force` removes a volume without `volume_gate` in an edge case (see F30); the `$'\001'` delimiter in `volume_labels` is untested under a real bash 3.2.

The review's list of known design limits (unlabelled pre-owner containers are the caller's, same-slug owners share the credential volumes, same-codename repositories are refused, a reused unlabelled volume stays unlabelled, sandboxes carry no owner) is the README's stated design and not a finding.

**Routing.** No finding stops the change: the build and the whole suite pass, all five criteria are met with a test each, and the findings above are polish or limits the plan accepted. They are recorded here for `/codeo:triage`; F17 is the one the engineer may want decided before merging.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-04 — Q1 raised (overlap with #267) · cost: codeo 1.0.14 · 1m · opus-5-5 174k in + 790k cached / 4k out
- 2026-12-04 — round 1: back to /codeo:implement (4 blocking: F1, F2, F3, F7) · suite passed, independent review in · cost: 9m · opus-5-5 129k in + 2.5M cached / 23k out · sonnet-5-5 204k in + 4.2M cached / 13k out
- 2026-12-04 — round 2: back to /codeo:implement (3 blocking: F18 script-help, F19 stale help and pages, F20 cleanup fallback wording) · suite failed 1 test, independent review in · cost: 10m · opus-5-5 407k in + 4.2M cached / 35k out · sonnet-5-5 38k in + 2.6M cached / 10k out
- 2026-12-04 — round 3: clear, forward to /codeo:close (no blocking finding; build and whole suite pass) · cost: 7m · opus-5-5 470k in + 4.5M cached / 34k out · sonnet-5-5 33k in + 2.5M cached / 7k out
