# Issue #194 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/194 |
| Branch | `feat/194-make-codeo-safe-several-engineers` |
| Updated | 2026-12-05 |

## Where this stands

Round 1 is graded: back to `/codeo:plan`. Three blocking findings (F1-F3) come from decisions the plan made: a hosted session cannot finish `/codeo:close`, `doctor` requires a branch prefix codeo never cuts, and `codeo serve` reads the GitHub login where macOS cannot unlock it. The fix for F4, and the non-blocking findings, go to `/codeo:implement` after the plan round.

## Questions

None open.

## Notes

- A correction to `implement.md`'s Notes, which this skill does not edit. The claim that `codeo`'s `local -A found=()` "breaks macOS bash 3.2" is wrong. The `codeo` command needs bash 4.3 or later (docs/home-checkout.md:22); only the role guard and `codeo-container.sh` run on 3.2. That promised work should be dropped rather than filed.
- The reviewer's "declined to judge" list is in the round, for the engineer to rule on.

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

## Log

- 2026-12-05 — round 1: back to plan (F1-F3 blocking, plan's) · cost: codeo 1.0.14 · 7m · opus-5-5 226k in + 9M cached / 33k out
