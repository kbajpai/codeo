# Issue #194 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/194 |
| Branch | `feat/194-make-codeo-safe-several-engineers` |
| Updated | 2026-12-05 |

## Where this stands

Round 2 is graded: clear — forward to `/codeo:close`. Round 1's blocking findings F1-F3 are fixed. The review's findings this round are all non-blocking; those worth later work are promised under Notes, to file from the home checkout.

## Questions

None open.

## Notes

- A correction to `implement.md`'s Notes, which this skill does not edit. The claim that `codeo`'s `local -A found=()` "breaks macOS bash 3.2" is wrong. The `codeo` command needs bash 4.3 or later (docs/home-checkout.md:22); only the role guard and `codeo-container.sh` run on 3.2. That promised work should be dropped rather than filed.
- The reviewer's "declined to judge" list is in the round, for the engineer to rule on.
- Round 2 promised work, to file with `/codeo:issue` in the home checkout (the role check here refuses it), alongside `implement.md`'s Notes:
  - `codeo rm`/`shell`/`done` for a container on a pool host run `codeo … --container` there over the engineer's non-interactive ssh, which asks `gh` for the login; on a macOS host without `gh auth login --insecure-storage` that refuses with `cannot tell who you are`, which points at the wrong fix. Use the login `serve.conf` records on that path, or document it beside the tracker's same requirement.
  - `doctor`'s board row fails when a synced project other than the gate project lacks a Status option, though `board.sh set` skips such a project with a note.
  - `doctor`'s CODEOWNERS check does not model GitHub's last-match rule or an ownerless line that removes ownership.
  - Hosted sessions' `lease release`, `take` and `steal` still trust `CODEO_GITHUB_LOGIN` without `verify`; only `release-all` and `wait` are gated.
  - Remove the OS-user label fallback with the other legacy fallbacks after v1.1.0 (already promised under `implement.md` Notes (a); this adds it to that list).

## Outcome

### Round 1 — 2026-12-05

Graded base: 4f12e58e2b1f753c46f2c2e8c172e2ed311bb236

Commands run, with their output:
- `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` and exited 0.
- `overlap.sh 194` printed nothing and exited 0.
- `scope.sh origin/main HEAD` printed `suite.shell=true`. It listed `.codeo/194/*`, `changelog.d/194.md`, `templates/containers.manifest` and the `templates/containers/**` scripts as unclassified paths needing the suite. It printed no `deploy=` line, because no environment is configured.
- `overlap.sh --outside 194` printed `docs/skills.md` and `lib/identity.sh` and exited 0.
- `overlay.sh qc invariants-extra` exited 3, so there are no further rules. `overlay.sh qc wiki-rules` exited 3, so the conventions of the existing pages apply. No `invariants` file is configured.
- Build (`true`, the `shell` suite's build): exit 0.
- Suite (`bash tests/run.sh`, the `shell` suite's test, whole): `all cases passed`, exit 0, 92 test files.
- `bash scripts/containers.sh --check` (run by the reviewer): every rendered copy `ok`.
- `gh issue view` for #195-#201: all `CLOSED` (2026-11-27 to 2026-12-04).
- Changed doc pages (docs/handoff.md, docs/troubleshooting.md, docs/release-checklist.md, docs/skills.md, both container READMEs, the man page) grepped for `now`, `no longer` and issue numbers on added lines: none found.
- Independent review: opus, against the acceptance criteria only, over 4f12e58..023a0b1.

| Criterion | Verdict | Settled by |
|---|---|---|
| Every child issue is closed. | met | `gh issue view` 195-201: all `CLOSED` |
| A second engineer cannot release, take over, close, stash, abandon, delete or overwrite another engineer's in-flight workflow, lease, signal, branch or container without an explicit, recorded override. | met | tests: lease verbs and `own_issue_or_die` (intake), `claim.sh --release`, `github.sh ref put/delete`, `cleanup.sh` rows, `lock.sh verify` unverified login, owner gate and `--override` record (`owner.test.sh`, `codeo-command.test.sh`, `track.test.sh`); the sandbox has no owner (recorded ruling) |
| A failed or unreadable check refuses the action instead of reading as "all clear". | met | tests: `qc-verdict.test.sh` git shim, unreadable lease record on every verb, unreadable login and label in the owner gate, doctor's unreadable ruleset, CODEOWNERS and board reads |
| The repository settings the guards rely on are documented, checked by `codeo doctor`, and listed in the release checklist. | not met | `doctor` requires a setting no guard relies on, and fails correct projects on it, and the docs say codeo cuts that prefix (F2) |

Findings:

- **F1 — blocking — `/codeo:plan`'s.** A hosted web session cannot finish `/codeo:close`, and cannot record a lease wait.
  - What happens: `own_issue_or_die` (scripts/intake.sh:773-779) runs `lock.sh verify --no-live` with no override, and `verify` refuses every unverified login (scripts/lock.sh:316-322). So in a hosted session `lease release-all <N>` exits 1 every time, even when the issue holds no lease, because the check runs before the "no leases" return.
  - Effect: skills/close/SKILL.md:548-556 reads exit 1 as "a lease held by another checkout" and keeps the lock, so every hosted close ends wrongly. `lease wait` in `/codeo:plan` and `/codeo:implement` is refused the same way.
  - This is a regression for a single engineer, and the close skill supports hosted sessions.
  - Why it is the plan's: the code does what Task 5 says. Task 5 assumed that "the engineer's override is `lock.sh verify --override` … and the next call passes". An unverified override counts once and nothing is remembered, so that assumption is false, and the design needs a decision. The options: let `release-all` and `wait` take `--override "<words>"` and pass it to `verify`, with the skills passing it on; or check ownership only when the issue holds or waits on something.
  - Also untrue as a result: changelog.d/194.md's `Safe to bump mid-workflow: yes`, for hosted workflows.
- **F2 — blocking — `/codeo:plan`'s.** `doctor`'s `ruleset-branches` requires `issue/**` (scripts/doctor.sh:469, `+ ["chore","issue"]`).
  - codeo never cuts that prefix: `scripts/branch-name.sh` makes `<labelTypes value>/` or `chore/`, never `issue/`.
  - Effect: every project using codeo fails `ruleset-branches` unless it protects a prefix nothing creates.
  - Untrue docs: docs/troubleshooting.md:234 and docs/skills.md:320 both say "the branch prefixes codeo cuts, `chore/**`, `issue/**` …".
  - Why it is the plan's: Task 12 Step 2 says "`ruleset-branches` adds `issue/**` to its wanted prefixes". The code follows it.
  - Criterion 4 asks doctor to check the settings the guards rely on, and no guard relies on this one. Keep `issue/**` in this repository's own `issue-branches.json` if wanted.
- **F3 — blocking — `/codeo:plan`'s.** `codeo serve` reads the caller's login with `gh api user` inside sshd's forced command (templates/containers/.devcontainer/codeo-serve.sh `owner_raw`, used by `do_start`, `do_status` and `holds`).
  - Before, the request path read the owner from `serve.conf`, because sshd runs it without the engineer's environment.
  - On macOS, `gh` keeps its token in the login keychain. This repository's own docs say the login keychain is locked in an SSH session on a Mac (`.devcontainer/README.md` → *The keychain over SSH on macOS*).
  - Effect, most likely: every pool request to a macOS host fails with `cannot tell who you are` while `gh` works in the engineer's own terminal.
  - The tests stub `gh`, so they cannot show this, and it was not run on a real host here.
  - Why it is the plan's: Task 10 says "the service resolves the login at run time". The plan round decides between confirming on a macOS pool host, and keeping the login `codeo serve install` records (which already requires `gh`) as the request-mode identity, re-checked at `install` and `check`.
- **F4 — non-blocking — `/codeo:implement`'s.** scripts/cleanup.sh:216 has `for name in "${others[@]}"` under `set -u` (line 57). With an empty array, which is the common case, bash 4.3 stops with "unbound variable". codeo supports bash 4.3 (README.md:8), and board.sh and github.sh guard this pattern. Fix: `${others[@]+"${others[@]}"}`.
- **F5 — non-blocking — `/codeo:plan`'s.** The CODEOWNERS check in `ruleset-review` (scripts/doctor.sh:410-413) accepts only the literal `/.github/ @…` and `/.codeo/config.json @…` lines. A file with `* @team`, `.github/` or `/.github/**` already covers those paths but fails, and doctor tells the user to add lines. Task 12 named the literal entries.
- **F6 — non-blocking — `/codeo:plan`'s.** `ruleset-claims` (scripts/doctor.sh:499-507) has gaps both ways:
  - it matches only the exact includes `~ALL`, `refs/heads/**` and `refs/heads/codeo-{claim,live}/**`;
  - it ignores `exclude`;
  - it ignores `pull_request` and `required_signatures` rules.
  Any ruleset it misses still makes the claim push fail loudly, so this is not unsafe.
- **F7 — non-blocking — `/codeo:implement`'s.** templates/containers/.devcontainer/codeo-container.sh:3-4 still says the script "needs only Docker". It now refuses everything without a signed-in `gh` on the host.
- **F8 — non-blocking — `/codeo:implement`'s.** The `Legacy fallbacks` table in docs/handoff.md omits three fallbacks this branch leaves in place:
  - the OS-user label fallback (`owner_is_mine` accepts `id -un`);
  - deleting the two-segment `refs/codeo/live/<N>/<machine>` signal (`github.sh ref delete`);
  - the one-segment `codeo-live/<N>/<machine>` names that `cleanup` puts in its delete command.
  The .devcontainer README discloses the first.
- **F9 — non-blocking — `/codeo:plan`'s.** The plan's File Structure row for the container scripts says "owner gate: identity is the OS user". The decision (Q8) and the code use the GitHub login.
- **F10 — non-blocking — `/codeo:plan`'s.** Two files changed outside the footprint (`overlap.sh --outside`): `lib/identity.sh` (a header comment for the unverified-login rule) and `docs/skills.md` (the doctor check count). Both follow from in-scope changes, and the footprint's `files:` left them out. This is the plan's first round, so it is not blocking, but the next plan round should add them.

Documentation check:
- Every changed behaviour has a page: docs/handoff.md (identity, the unverified-login override, `Legacy fallbacks`), docs/troubleshooting.md (each new refusal and doctor row), docs/release-checklist.md (the `project` scope, the new doctor checks), docs/skills.md (the doctor row list), the man page and both container READMEs (owner by login, `--override`), and changelog.d/194.md.
- False statements: F2 (`issue/**` "codeo cuts"), F7 (the script header), and the hosted half of the changelog's `Safe to bump mid-workflow` (F1).
- Incomplete: F8.
- No page talks about the issue instead of the system.

The reviewer set these aside as outside the criteria, for the engineer to rule on:
- An overridden rebuild mounts the original owner's credential volumes, so the overriding engineer acts with the owner's token inside it. This is the chosen design, and it is recorded.
- `github.sh ref` and `cleanup` accept an unverified hosted `CODEO_GITHUB_LOGIN`. That would be deliberate impersonation, and hosted sessions cannot push branches.
- No owner gate on sandboxes, because sbx is local to one user. This is a recorded ruling.
- Every hosted `verify` needs fresh override words. That was Q3's decision; only the part with no override path is reported, as F1.
- The `repos/<repo>/rulesets` read is not paginated. This is pre-existing.
- Tasks 15 and 16 are post-merge steps by design.
- The tracking comment has no compare-and-swap. This is deferred (#197 F2).

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-05

Graded base: 4f12e58e2b1f753c46f2c2e8c172e2ed311bb236

Commands run, with their output:
- `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` and exited 0.
- `overlap.sh 194` printed nothing and exited 0.
- `scope.sh origin/main HEAD` printed `suite.shell=true`, listing `.codeo/194/*`, `changelog.d/194.md`, `templates/containers.manifest` and the `templates/containers/**` scripts as unclassified paths that need the suite. No `deploy=` line: no environment is configured.
- `overlap.sh --outside 194` printed nothing and exited 0 (the round-2 footprint, `plan.md` round 2, covers the branch).
- `overlay.sh qc invariants-extra` and `overlay.sh qc wiki-rules` exited 3; no `invariants` file is configured.
- Build (`true`, the `shell` suite's build): exit 0.
- `bash scripts/containers.sh --check`: every rendered copy `ok`, exit 0.
- Suite (`bash tests/run.sh`, the `shell` suite's test, whole): `all cases passed`, exit 0, 92 test files.
- `gh issue view` for #195-#201: all `CLOSED`.
- `grep -n 'issue/\*\*' docs/troubleshooting.md docs/skills.md`: nothing; `scripts/doctor.sh` has no `"issue"` in its wanted prefixes.
- Added lines of the changed doc pages (docs/, both container READMEs, the man page) grepped for `now`, `no longer` and issue numbers: hits only in `docs/plans/*`, which name the issue by convention.
- Independent review: opus, against the acceptance criteria only, over 4f12e58..073fc61. It ran 13 test files itself (all exit 0) and found no bash-4 syntax in the bash-3.2 templates.

| Criterion | Verdict | Settled by |
|---|---|---|
| Every child issue is closed. | met | `gh issue view` 195-201: all `CLOSED` |
| A second engineer cannot release, take over, close, stash, abandon, delete or overwrite another engineer's in-flight workflow, lease, signal, branch or container without an explicit, recorded override. | met | tests: `lock-verify` (recorded override only for the same login, never over an owner, lock-user or version refusal), `intake-lease` (hosted `release-all`/`wait` with and without the override), `owner`, `codeo-command`, `track`, `claim`, `github`, `cleanup`, `serve` (start and authorize keep the recorded login); the legacy fallbacks are recorded decisions (Q2/Q8), documented in docs/handoff.md → Legacy fallbacks |
| A failed or unreadable check refuses the action instead of reading as "all clear". | met | tests: `qc-verdict` git shim, unreadable lease record on every verb, unreadable `init.md` refuses `--recorded-override`, unreadable owner label and login, no recorded serve login refuses with nothing run, doctor's unreadable ruleset/CODEOWNERS/board reads |
| The repository settings the guards rely on are documented, checked by `codeo doctor`, and listed in the release checklist. | met | `doctor.test.sh`: `ruleset-branches` wants only the prefixes codeo cuts (`doctor_ruleset_branches_wants_only_cut_prefixes`), `ruleset-review` accepts covering CODEOWNERS forms (`doctor_ruleset_review_accepts_covering_codeowners`, `…_patterns_are_not_glob_expanded`); docs/troubleshooting.md, docs/skills.md and docs/release-checklist.md list the same rows |

Round 1's findings:
- F1 (blocking in round 1) — fixed by 5393d6b and d7efcd4 (`verify --recorded-override`, used by `own_issue_or_die`).
- F2 (blocking in round 1) — fixed by 3fd609d; docs by 824c7fb.
- F3 (blocking in round 1) — fixed by 4e7829d and 2e6f021 (request path, `start` via `--login-from-serve`, `authorize` keeps the recorded login).
- F4 fixed by bb9f005; F5 by 567d055 and ce67612; F7 by bb9f005 and 679c276; F8 by 824c7fb; F9 by `plan.md` round 2; F10 by the round-2 footprint; F6 deferred to the follow-up issue (`plan.md` Q14).

Findings (the review's, classified):

- **G1 — non-blocking — `/codeo:plan`'s.** `codeo rm`, `shell` and `done` for a container on a pool host run `codeo … --container` on that host over the engineer's non-interactive ssh (`codeo-pool.sh run`), and the remote command asks `gh` for the login (`need_login`). On a macOS host whose `gh` token sits in the locked keychain this refuses with `cannot tell who you are: sign in with gh auth login`. It fails closed. Why non-blocking: a container `codeo serve` started on that host already needed `gh` to work under `sshd` (the tracker's confirm step; `.devcontainer/README.md`, *When docker is not found*: `gh auth login --insecure-storage`), so the setup that makes the host usable makes these verbs work too; the misleading message is the cost. Why the plan's: Q13 sent only the forced command's path to the recorded login and kept `gh` for verbs "in the engineer's terminal", and this one runs on the host over ssh. Promised under Notes.
- **G2 — non-blocking — `/codeo:plan`'s.** A container labelled with the caller's OS user counts as the caller's own (`owner_is_mine`), so engineers sharing one generic OS user can act on each other's older containers with nothing recorded. This is a recorded legacy fallback (Q2/Q8), disclosed in `.devcontainer/README.md` and docs/handoff.md → Legacy fallbacks; engineers sharing one OS user also share its `gh` login unless each sets a token. Its removal joins the promised legacy-fallback work.
- **G3 — non-blocking — `/codeo:plan`'s.** In a hosted session, `lease release`, `take` and `steal` trust `CODEO_GITHUB_LOGIN` without `verify`; only `release-all` and `wait` are gated. It needs deliberate impersonation (round 1 set the same case aside), and docs/troubleshooting.md states the asymmetry. Promised under Notes.
- **G4 — non-blocking — `/codeo:plan`'s.** `doctor`'s board row fails when a synced project other than the gate project lacks a Status option, though `board.sh set` skips such a project with a note. It fails only multi-board projects missing an option. Promised under Notes.
- **G5 — non-blocking — `/codeo:plan`'s.** `ruleset-claims` ignores `exclude`, misses wildcard includes and does not read `required_signatures` — round 1's F6, deferred by Q14.
- **G6 — non-blocking — `/codeo:plan`'s.** `codeowners_covers` does not model last-match-wins or an ownerless line that removes ownership — as the plan's Task 3 states. Promised under Notes.
- **G7 — non-blocking — `/codeo:implement`'s.** `codeo-container.sh --login-from-serve` is accepted from any local caller, who can point `CODEO_SERVE_HOME` at a crafted `serve.conf` and so choose the login. A local caller can do the same with a fake `gh` on `PATH`, so it adds no new power; it is the engineer-approved Task 4 deviation.
- Not findings (pre-existing or recorded): `github.sh ref delete` accepting the two-segment legacy form (a documented legacy fallback); `holder()` reading any `git cat-file -e` failure as "no file" (pre-existing, already in `implement.md`'s deferred minors).

Documentation check:
- Every behaviour round 2 changes has a page: docs/handoff.md (the recorded override and its flowchart edge, three `Legacy fallbacks` rows), docs/troubleshooting.md (`ruleset-branches`, `ruleset-review` forms, hosted `release-all`/`wait`, the serve login entries), docs/skills.md, docs/release-checklist.md, `.devcontainer/README.md` (the serve login, `check`), changelog.d/194.md.
- False statements: none found; the reviewer sampled the claims against the code and they match. Round 1's F2 lines and the changelog's `Safe to bump mid-workflow` for hosted sessions are corrected.
- No page talks about the issue instead of the system.

The reviewer set these aside as outside the criteria, for the engineer to rule on: sandboxes have no owner check (recorded ruling); shared `codeo-gh-<slug>` volumes for two logins with the same 24-character slug (documented); an overridden rebuild mounting the owner's credential volumes (recorded design); `lock.sh take` accepting an unverified login (`verify` still gates the actions); admins bypassing the issue-branch ruleset; a hosted `cleanup` reading `CODEO_GITHUB_LOGIN` (it only prints commands).

No issue was filed by this pass: the role check refuses `/codeo:issue` in this checkout; the follow-ups are promised under Notes.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-05 — round 1: back to plan (F1-F3 blocking, plan's) · cost: codeo 1.0.14 · 7m · opus-5-5 226k in + 9M cached / 33k out
- 2026-12-05 — round 2: clear (F1-F3 fixed; G1-G7 non-blocking) · cost: codeo 1.0.14 · 12m · opus-5-5 196k in + 8.7M cached / 32k out
